//
//  PhotoToolsView.swift
//  wonni
//
//  The web's photo tools on iOS (2026-11-25, mock https://claude.ai/artifact/1L7JKHqXkmPP5MAkJLn6Eu):
//  tap a photo in Edit → full screen with Cover · Crop · Split · Identify · Delete.
//  - Crop replaces the photo with the cropped one (Free / Square / 4:3).
//  - Split (no AI) cuts it into pieces: Boxes you draw, an even Grid, or Rows.
//  - Identify asks `identifyProductsInImage` (local bytes, so it works before upload)
//    for one box per item; boxes can be moved, resized or tapped away.
//  Split and Identify REPLACE the photo with the pieces, in its place — same as the
//  web (user rule). Like the rest of Edit, photo changes write to the draft at once
//  (not to PendingDraftEdit); the last change can be undone from the toast. Storage
//  copies of replaced photos are deleted when the viewer closes, so Undo stays cheap.
//

import SwiftUI
import SwiftData
import FirebaseAuth
import FirebaseFunctions

// MARK: - Pure geometry (unit-tested in PickerCloseoutTests.swift › PhotoToolsGeometryTests)

enum PhotoToolsGeometry {
    /// Rects are normalized to the image: 0...1 on both axes, origin top-left.
    static let full = CGRect(x: 0, y: 0, width: 1, height: 1)
    static let minSide: CGFloat = 0.05

    static func grid(rows: Int, cols: Int) -> [CGRect] {
        grid(rowCuts: evenCuts(rows), colCuts: evenCuts(cols))
    }

    /// An even rows × cols grid inside `frame` (Split › Grid: the frame moves and resizes
    /// like the crop box; the cells stay evenly spaced in it).
    static func grid(rows: Int, cols: Int, in frame: CGRect) -> [CGRect] {
        grid(rows: rows, cols: cols).map {
            CGRect(x: frame.minX + $0.minX * frame.width, y: frame.minY + $0.minY * frame.height,
                   width: $0.width * frame.width, height: $0.height * frame.height)
        }
    }

    /// Split › Grid: one grid. A photo can carry several (Duplicate grid, 2026-11-30, mock
    /// https://claude.ai/artifact/YK9C2cndEmMvc23XccoUrZ: two photocard sheets in one photo).
    struct GridSpec: Equatable {
        var frame: CGRect
        var rows: Int
        var cols: Int
    }

    /// Every grid's cells, grid by grid, each row-major.
    static func cells(_ grids: [GridSpec]) -> [CGRect] {
        grids.flatMap { grid(rows: $0.rows, cols: $0.cols, in: $0.frame) }
    }

    /// Where a copy of `rect` goes: beside it on the right, else below, else left, else
    /// above, with a small gap; if none fits, nudged down-right inside the image.
    static func duplicated(_ rect: CGRect) -> CGRect {
        let gap: CGFloat = 0.02
        let candidates = [
            rect.offsetBy(dx: rect.width + gap, dy: 0),
            rect.offsetBy(dx: 0, dy: rect.height + gap),
            rect.offsetBy(dx: -(rect.width + gap), dy: 0),
            rect.offsetBy(dx: 0, dy: -(rect.height + gap))
        ]
        if let fits = candidates.first(where: { full.contains($0) }) { return fits }
        return clamp(rect.offsetBy(dx: 0.05, dy: 0.05))
    }

    static func rows(_ count: Int) -> [CGRect] { grid(rows: count, cols: 1) }

    /// Inner cut positions (0–1) that split one axis into `pieces` equal parts.
    static func evenCuts(_ pieces: Int) -> [CGFloat] {
        let count = max(1, pieces)
        return (1..<count).map { CGFloat($0) / CGFloat(count) }
    }

    /// Pieces between the cut lines, row-major. Cuts are sorted inner positions (0–1).
    static func grid(rowCuts: [CGFloat], colCuts: [CGFloat]) -> [CGRect] {
        let ys = [0] + rowCuts + [1], xs = [0] + colCuts + [1]
        return (0..<(ys.count - 1)).flatMap { i in
            (0..<(xs.count - 1)).map { j in
                CGRect(x: xs[j], y: ys[i], width: xs[j + 1] - xs[j], height: ys[i + 1] - ys[i])
            }
        }
    }

    /// Cut `index` dragged to `position`, kept at least `minSide` from its neighbours
    /// (and the edges) so no piece collapses or two cuts cross.
    static func movedCut(_ cuts: [CGFloat], index: Int, to position: CGFloat) -> [CGFloat] {
        guard cuts.indices.contains(index) else { return cuts }
        let lower = (index == 0 ? 0 : cuts[index - 1]) + minSide
        let upper = (index == cuts.count - 1 ? 1 : cuts[index + 1]) - minSide
        guard lower <= upper else { return cuts }
        var out = cuts
        out[index] = min(max(position, lower), upper)
        return out
    }

    /// Gemini's `[ymin, xmin, ymax, xmax]`, 0–1000, to a normalized rect. nil if unusable.
    static func rect(fromGeminiBox box: [Double]) -> CGRect? {
        guard box.count == 4 else { return nil }
        let (y0, x0, y1, x1) = (box[0] / 1000, box[1] / 1000, box[2] / 1000, box[3] / 1000)
        let rect = CGRect(x: min(x0, x1), y: min(y0, y1), width: abs(x1 - x0), height: abs(y1 - y0))
        // Size check BEFORE clamp: clamp grows tiny boxes to minSide, which would keep junk.
        guard rect.width >= 0.01, rect.height >= 0.01 else { return nil }
        return clamp(rect)
    }

    /// Keeps a rect inside the image and at least `minSide` wide/tall.
    static func clamp(_ rect: CGRect) -> CGRect {
        let w = min(max(rect.width, minSide), 1), h = min(max(rect.height, minSide), 1)
        let x = min(max(rect.minX, 0), 1 - w), y = min(max(rect.minY, 0), 1 - h)
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// Normalized rect → pixel rect, rounded to whole pixels and kept inside the image.
    static func pixelRect(_ rect: CGRect, imageSize: CGSize) -> CGRect {
        let px = CGRect(x: rect.minX * imageSize.width, y: rect.minY * imageSize.height,
                        width: rect.width * imageSize.width, height: rect.height * imageSize.height).integral
        return px.intersection(CGRect(origin: .zero, size: imageSize))
    }

    /// Resizes from the bottom-right corner; `aspect` (width / height in PIXELS) locks the shape.
    static func resized(_ rect: CGRect, by delta: CGSize, aspect: CGFloat?, imageSize: CGSize) -> CGRect {
        var w = rect.width + delta.width, h = rect.height + delta.height
        if let aspect, imageSize.width > 0, imageSize.height > 0 {
            // height in normalized units for a given normalized width at this pixel aspect
            h = w * imageSize.width / imageSize.height / aspect
        }
        w = min(max(w, minSide), 1 - rect.minX)
        h = min(max(h, minSide), 1 - rect.minY)
        if let aspect, imageSize.width > 0 { w = min(w, h * imageSize.height * aspect / imageSize.width) }
        return CGRect(x: rect.minX, y: rect.minY, width: w, height: h)
    }

    /// The photo order after replacing `assetId` with `pieces`, in its place.
    static func replacing(_ assetId: String, with pieces: [String], in order: [String]) -> [String] {
        guard let i = order.firstIndex(of: assetId) else { return order + pieces }
        var out = order
        out.replaceSubrange(i...i, with: pieces)
        return out
    }
}

// MARK: - Image helpers

private extension UIImage {
    /// Draws the image upright so pixel crops match what's on screen.
    func uprighted() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: size.width * scale, height: size.height * scale), format: format)
            .image { _ in draw(in: CGRect(origin: .zero, size: CGSize(width: size.width * scale, height: size.height * scale))) }
    }

    func scaledToFit(maxSide: CGFloat) -> UIImage {
        let px = pixelSize, longest = max(px.width, px.height)
        guard longest > maxSide else { return self }
        let k = maxSide / longest
        let format = UIGraphicsImageRendererFormat.default(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: px.width * k, height: px.height * k), format: format)
            .image { _ in draw(in: CGRect(origin: .zero, size: CGSize(width: px.width * k, height: px.height * k))) }
    }

    var pixelSize: CGSize { cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? size }

    func cropped(to normalized: CGRect) -> Data? {
        guard let cg = cgImage else { return nil }
        let rect = PhotoToolsGeometry.pixelRect(normalized, imageSize: pixelSize)
        guard rect.width >= 1, rect.height >= 1, let piece = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: piece).jpegData(compressionQuality: 0.9)
    }
}

// MARK: - View

/// Which photo the tools open on (fullScreenCover(item:) needs Identifiable).
struct PhotoToolsTarget: Identifiable { let id: String }

struct PhotoToolsView: View {
    let item: Item
    @State var assetId: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var uploadManager: UploadManager

    enum Mode: Equatable { case menu, crop, split, identify }
    enum SplitKind: String, CaseIterable { case boxes = "Boxes", grid = "Grid", rows = "Rows" }
    enum CropShape: String, CaseIterable { case free = "Free", square = "Square", fourThree = "4:3"
        var aspect: CGFloat? { self == .square ? 1 : self == .fourThree ? 4.0 / 3.0 : nil }
    }

    @State private var image: UIImage?
    @State private var mode: Mode = .menu
    @State private var boxes: [CGRect] = []
    @State private var labels: [String] = []
    @State private var splitKind: SplitKind = .grid
    /// Split › Rows: how many pieces.
    @State private var gridRows = 2
    /// Split › Grid / Rows: where the cut lines are (0–1). In Rows a line can be dragged;
    /// the stepper resets them to even spacing (user, 2026-11-26: rows couldn't be moved).
    @State private var rowCuts: [CGFloat] = []
    @State private var colCuts: [CGFloat] = []
    @State private var cutDragStart: CGFloat?
    /// Split › Grid: the grids on this photo, each moved and resized like the crop box;
    /// the steppers and Delete act on `selectedGrid`.
    @State private var grids = [PhotoToolsView.defaultGrid]
    @State private var selectedGrid = 0
    @State private var gridFrameDragStart: CGRect?
    /// Split › Boxes: the box Duplicate / Delete act on (tap a box to select it).
    @State private var selectedBox: Int?
    private static let defaultGrid = PhotoToolsGeometry.GridSpec(frame: PhotoToolsGeometry.full, rows: 2, cols: 2)
    @State private var cropShape: CropShape = .free
    @State private var drawing: CGRect?
    @State private var isWorking = false
    @State private var errorText: String?
    @State private var toast: String?
    @State private var undo: UndoStep?
    /// Storage paths of photos replaced/deleted this session; deleted on close.
    @State private var pathsToDelete: [String] = []

    /// One step back: restore these photos (bytes + uploaded path) in this order.
    struct UndoStep {
        let order: [String]
        let removed: [(assetId: String, data: Data?, path: String?)] // swiftlint:disable:this large_tuple
        let added: [String]
        let focus: String
    }

    /// Local bytes first; a camera-roll draft may only hold the PhotoKit id.
    private func loadImage(_ id: String) async -> UIImage? {
        if let local = item.image(for: id) { return local.uprighted() }
        return await PhotoAsset(identifier: id).fullResolutionImage()?.uprighted()
    }

    private var index: Int { item.sourceAssetIdentifiers.firstIndex(of: assetId) ?? 0 }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Color.black.ignoresSafeArea()
                VStack(spacing: 0) {
                    canvas.padding(12)
                    bottomBar
                }
                if let toast { toastView(toast) }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(mode == .menu ? "Done" : "Cancel") {
                        if mode == .menu { close() } else { leaveTool() }
                    }
                    .accessibilityIdentifier("photoToolsDoneButton")
                }
                if mode != .menu {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }
                            .disabled(!canSave || isWorking)
                            .accessibilityIdentifier("photoToolsSaveButton")
                    }
                }
            }
            .alert("Couldn't do that", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorText ?? "") }
        }
        .task(id: assetId) { image = await loadImage(assetId) }
    }

    private var title: String {
        switch mode {
        case .menu: return "\(index + 1) of \(item.sourceAssetIdentifiers.count)"
        case .crop: return "Crop"
        case .split: return "Crop"
        case .identify: return "Identify"
        }
    }

    private var canSave: Bool {
        switch mode {
        case .menu: return false
        case .crop: return boxes.count == 1
        case .split, .identify: return !boxes.isEmpty
        }
    }

    // MARK: Canvas

    private var canvas: some View {
        GeometryReader { geo in
            if let image {
                let fit = fittedRect(image.pixelSize, in: geo.size)
                ZStack(alignment: .topLeading) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(width: fit.width, height: fit.height)
                        .offset(x: fit.minX, y: fit.minY)
                    if mode == .crop, let box = boxes.first {
                        CropDim(box: box, fit: fit).allowsHitTesting(false)
                    }
                    ForEach(boxes.indices, id: \.self) { i in
                        boxView(i, fit: fit)
                    }
                    if showsCutLines { cutHandles(fit: fit) }
                    if mode == .split && splitKind == .grid { gridFrameHandles(fit: fit) }
                    if let drawing { boxShape(drawing, fit: fit, label: nil, color: .orange.opacity(0.7)) }
                    if isWorking {
                        ProgressView().tint(.white).frame(width: geo.size.width, height: geo.size.height)
                    }
                }
                .contentShape(Rectangle())
                .gesture(drawGesture(fit: fit))
            } else {
                ProgressView().tint(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func fittedRect(_ size: CGSize, in bounds: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        let w = size.width * scale, h = size.height * scale
        return CGRect(x: (bounds.width - w) / 2, y: (bounds.height - h) / 2, width: w, height: h)
    }

    private func onScreen(_ rect: CGRect, fit: CGRect) -> CGRect {
        CGRect(x: fit.minX + rect.minX * fit.width, y: fit.minY + rect.minY * fit.height, width: rect.width * fit.width, height: rect.height * fit.height)
    }

    private var boxesEditable: Bool { mode == .crop || mode == .identify || (mode == .split && splitKind == .boxes) }

    @ViewBuilder
    private func boxView(_ i: Int, fit: CGRect) -> some View {
        let rect = boxes[i]
        let isSelectedBox = mode == .split && splitKind == .boxes && selectedBox == i
        let color: Color = mode == .crop || isSelectedBox ? .white : .orange
        let label = mode == .identify ? (i < labels.count ? labels[i] : nil) : (mode == .split && splitKind == .boxes ? "\(i + 1)" : nil)
        boxShape(rect, fit: fit, label: label, color: color)
            .gesture(boxesEditable ? moveGesture(i, fit: fit) : nil)
            .onTapGesture {
                // Split › Boxes: tap selects (Duplicate / Delete below). Identify: tap removes.
                if mode == .split && splitKind == .boxes {
                    selectedBox = i
                    return
                }
                guard mode == .identify else { return }
                boxes.remove(at: i)
                if i < labels.count { labels.remove(at: i) }
            }
        if boxesEditable {
            let frame = onScreen(rect, fit: fit)
            Circle().fill(color).frame(width: 22, height: 22)
                .position(x: frame.maxX, y: frame.maxY)
                .gesture(resizeGesture(i, fit: fit))
                .accessibilityLabel("Resize")
        }
    }

    private func boxShape(_ rect: CGRect, fit: CGRect, label: String?, color: Color) -> some View {
        let frame = onScreen(rect, fit: fit)
        return ZStack(alignment: .topLeading) {
            Rectangle().strokeBorder(color, lineWidth: 2)
                .background(Color.white.opacity(0.001))
            if let label, !label.isEmpty {
                Text(label).font(.caption2.weight(.bold)).lineLimit(1)
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(color).foregroundStyle(.black)
            }
        }
        .frame(width: frame.width, height: frame.height)
        .position(x: frame.midX, y: frame.midY)
    }

    @State private var dragStart: CGRect?

    private func moveGesture(_ i: Int, fit: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard i < boxes.count else { return }
                if mode == .split && splitKind == .boxes { selectedBox = i }
                if dragStart == nil { dragStart = boxes[i] }
                guard let start = dragStart else { return }
                boxes[i] = PhotoToolsGeometry.clamp(start.offsetBy(dx: value.translation.width / fit.width, dy: value.translation.height / fit.height))
            }
            .onEnded { _ in dragStart = nil }
    }

    private func resizeGesture(_ i: Int, fit: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                guard i < boxes.count, let image else { return }
                if dragStart == nil { dragStart = boxes[i] }
                guard let start = dragStart else { return }
                boxes[i] = PhotoToolsGeometry.resized(start, by: CGSize(width: value.translation.width / fit.width, height: value.translation.height / fit.height),
                                                      aspect: mode == .crop ? cropShape.aspect : nil, imageSize: image.pixelSize)
            }
            .onEnded { _ in dragStart = nil }
    }

    /// Split › Boxes: drag on empty space to draw a new box.
    private func drawGesture(fit: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard mode == .split, splitKind == .boxes, fit.width > 0 else { return }
                let from = CGPoint(x: (value.startLocation.x - fit.minX) / fit.width, y: (value.startLocation.y - fit.minY) / fit.height)
                let end = CGPoint(x: (value.location.x - fit.minX) / fit.width, y: (value.location.y - fit.minY) / fit.height)
                drawing = CGRect(x: min(from.x, end.x), y: min(from.y, end.y), width: abs(end.x - from.x), height: abs(end.y - from.y))
            }
            .onEnded { _ in
                if let rect = drawing, rect.width > 0.03, rect.height > 0.03 {
                    boxes.append(PhotoToolsGeometry.clamp(rect))
                    selectedBox = boxes.count - 1
                }
                drawing = nil
            }
    }

    // MARK: Bottom bar

    @ViewBuilder
    private var bottomBar: some View {
        Group {
            switch mode {
            case .menu: toolRow
            case .crop:
                VStack(spacing: 10) {
                    cropKindPicker
                    Picker("Shape", selection: $cropShape) {
                        ForEach(CropShape.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: cropShape) { _, shape in
                        guard let first = boxes.first, let image else { return }
                        boxes = [PhotoToolsGeometry.resized(first, by: .zero, aspect: shape.aspect, imageSize: image.pixelSize)]
                    }
                }
            case .split:
                VStack(spacing: 10) {
                    cropKindPicker
                    HStack {
                        switch splitKind {
                        case .boxes:
                            Text("Drag to draw a box. Tap one to select it.")
                        case .grid:
                            Stepper("Rows \(currentGrid.rows)", value: gridValue(\.rows), in: 1...6)
                            Stepper("Cols \(currentGrid.cols)", value: gridValue(\.cols), in: 1...6)
                        case .rows:
                            Stepper("Pieces \(gridRows)", value: $gridRows, in: 2...8).onChange(of: gridRows) { _, _ in layoutSplit() }
                        }
                    }
                    .font(.footnote)
                    if splitKind != .rows { duplicateRow }
                    Text(splitKind == .rows ? "Drag the lines to move the cuts. Replaces this photo with \(boxes.count)"
                         : splitKind == .grid ? "Drag a grid to move it, the corner to resize. Replaces this photo with \(boxes.count)"
                         : "Replaces this photo with \(boxes.count)")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            case .identify:
                VStack(spacing: 6) {
                    Text(isWorking ? "Finding items…" : boxes.isEmpty ? "No items found." : "Found \(boxes.count). Drag to adjust, tap to remove.")
                    if !boxes.isEmpty { Text("Replaces this photo with \(boxes.count)").foregroundStyle(.secondary) }
                }
                .font(.footnote)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background(Color(white: 0.07))
        .environment(\.colorScheme, .dark)
    }

    /// Three tools (user, 2026-12-10: the five-tool row was cluttered). Split lives in
    /// Crop (Grid / Rows / Boxes); the cover is set by dragging a photo to the front and a
    /// photo is deleted from the photo grid (Edit › pencil).
    private var toolRow: some View {
        HStack {
            tool("Crop", "crop") { enter(.crop) }
            tool("Identify", "sparkles") { enter(.identify) }
            tool("Remove BG", "person.and.background.dotted") { removeBackground() }
        }
    }

    /// Crop's kinds: one crop, or one of the split layouts (each piece replaces the photo).
    private enum CropKind: String, CaseIterable { case one = "One", grid = "Grid", rows = "Rows", boxes = "Boxes" }

    private var cropKind: Binding<CropKind> {
        Binding(
            get: {
                guard mode == .split else { return .one }
                switch splitKind {
                case .grid: return .grid
                case .rows: return .rows
                case .boxes: return .boxes
                }
            },
            set: { kind in
                switch kind {
                case .one: enter(.crop)
                case .grid, .rows, .boxes:
                    if mode != .split { enter(.split) }
                    splitKind = kind == .grid ? .grid : kind == .rows ? .rows : .boxes
                    layoutSplit()
                }
            }
        )
    }

    private var cropKindPicker: some View {
        Picker("Crop", selection: cropKind) {
            ForEach(CropKind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("photoToolsCropKind")
    }

    private func tool(_ label: String, _ icon: String, role: ButtonRole? = nil, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(role: role, action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title3)
                Text(label).font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(role == .destructive ? .red : .white)
            .opacity(disabled ? 0.35 : 1)
        }
        .disabled(disabled || image == nil)
        .accessibilityIdentifier("photoTool\(label)")
    }

    private func toastView(_ text: String) -> some View {
        HStack {
            Text(text)
            Spacer()
            if undo != nil { Button("Undo") { performUndo() }.fontWeight(.semibold) }
        }
        .font(.subheadline)
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: Radius.card))
        .padding(.horizontal, 12).padding(.bottom, 90)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: Actions

    private func enter(_ newMode: Mode) {
        mode = newMode
        labels = []
        switch newMode {
        case .crop: boxes = [CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8)]; cropShape = .free
        case .split:
            splitKind = .grid
            gridRows = 2
            grids = [Self.defaultGrid]
            selectedGrid = 0
            selectedBox = nil
            layoutSplit()
        case .identify: boxes = []; identify()
        case .menu: boxes = []
        }
    }

    private func leaveTool() { mode = .menu; boxes = []; labels = [] }

    private func layoutSplit() {
        switch splitKind {
        case .boxes:
            boxes = []
            selectedBox = nil
        case .grid:
            rowCuts = []
            colCuts = []
            boxes = PhotoToolsGeometry.cells(grids)
        case .rows:
            if gridRows < 2 { gridRows = 2 }
            rowCuts = PhotoToolsGeometry.evenCuts(gridRows)
            colCuts = []
            boxes = PhotoToolsGeometry.grid(rowCuts: rowCuts, colCuts: colCuts)
        }
    }

    // MARK: Split cut lines

    /// Only Rows has movable cuts; Grid stays even (user, 2026-11-26).
    private var showsCutLines: Bool { mode == .split && splitKind == .rows }

    // MARK: Grid frame

    /// Split › Grid: each grid's frame. Drag inside to move it, the corner dot to resize
    /// it; a tap or a drag selects it (blue).
    @ViewBuilder
    private func gridFrameHandles(fit: CGRect) -> some View {
        ForEach(grids.indices, id: \.self) { index in
            let frame = onScreen(grids[index].frame, fit: fit)
            let isSelected = index == selectedGrid && grids.count > 1
            Rectangle().strokeBorder(isSelected ? Color.accentColor : Color.white, lineWidth: isSelected ? 3 : 2)
                .background(Color.white.opacity(0.001))
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
                .onTapGesture { selectedGrid = index }
                .gesture(gridFrameGesture(index, fit: fit, resize: false))
                .accessibilityLabel("Grid \(index + 1)")
            Circle().fill(Color.white).frame(width: 22, height: 22)
                .position(x: frame.maxX, y: frame.maxY)
                .gesture(gridFrameGesture(index, fit: fit, resize: true))
                .accessibilityLabel("Resize grid \(index + 1)")
        }
    }

    private func gridFrameGesture(_ index: Int, fit: CGRect, resize: Bool) -> some Gesture {
        DragGesture(minimumDistance: resize ? 1 : 4)
            .onChanged { value in
                guard fit.width > 0, fit.height > 0, let image, grids.indices.contains(index) else { return }
                selectedGrid = index
                if gridFrameDragStart == nil { gridFrameDragStart = grids[index].frame }
                guard let start = gridFrameDragStart else { return }
                let delta = CGSize(width: value.translation.width / fit.width, height: value.translation.height / fit.height)
                grids[index].frame = resize
                    ? PhotoToolsGeometry.resized(start, by: delta, aspect: nil, imageSize: image.pixelSize)
                    : PhotoToolsGeometry.clamp(start.offsetBy(dx: delta.width, dy: delta.height))
                boxes = PhotoToolsGeometry.cells(grids)
            }
            .onEnded { _ in gridFrameDragStart = nil }
    }

    private var currentGrid: PhotoToolsGeometry.GridSpec {
        grids.indices.contains(selectedGrid) ? grids[selectedGrid] : Self.defaultGrid
    }

    /// The selected grid's rows / cols; a change re-lays its cells.
    private func gridValue(_ keyPath: WritableKeyPath<PhotoToolsGeometry.GridSpec, Int>) -> Binding<Int> {
        Binding(
            get: { currentGrid[keyPath: keyPath] },
            set: { value in
                guard grids.indices.contains(selectedGrid) else { return }
                grids[selectedGrid][keyPath: keyPath] = value
                boxes = PhotoToolsGeometry.cells(grids)
            }
        )
    }

    /// Duplicate / Delete for the selected grid (Grid) or box (Boxes).
    private var duplicateRow: some View {
        HStack(spacing: 10) {
            Button(splitKind == .grid ? "Duplicate grid" : "Duplicate") { duplicateSelection() }
                .disabled(splitKind == .boxes && selectedBox == nil)
                .accessibilityIdentifier("photoToolsDuplicate")
            Button("Delete", role: .destructive) { deleteSelection() }
                .disabled(splitKind == .grid ? grids.count < 2 : selectedBox == nil)
                .accessibilityIdentifier("photoToolsDeleteSelection")
            Spacer()
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .font(.footnote.weight(.semibold))
    }

    private func duplicateSelection() {
        switch splitKind {
        case .grid:
            var copy = currentGrid
            copy.frame = PhotoToolsGeometry.duplicated(copy.frame)
            grids.append(copy)
            selectedGrid = grids.count - 1
            boxes = PhotoToolsGeometry.cells(grids)
        case .boxes:
            guard let index = selectedBox, boxes.indices.contains(index) else { return }
            boxes.append(PhotoToolsGeometry.duplicated(boxes[index]))
            selectedBox = boxes.count - 1
        case .rows:
            break
        }
    }

    private func deleteSelection() {
        switch splitKind {
        case .grid:
            guard grids.count > 1, grids.indices.contains(selectedGrid) else { return }
            grids.remove(at: selectedGrid)
            selectedGrid = grids.count - 1
            boxes = PhotoToolsGeometry.cells(grids)
        case .boxes:
            guard let index = selectedBox, boxes.indices.contains(index) else { return }
            boxes.remove(at: index)
            selectedBox = nil
        case .rows:
            break
        }
    }

    /// A draggable line per row cut. The visible line is thin; the hit area is 44 pt.
    @ViewBuilder
    private func cutHandles(fit: CGRect) -> some View {
        ForEach(rowCuts.indices, id: \.self) { i in
            cutHandle(horizontal: true, fit: fit, position: rowCuts[i])
                .gesture(cutGesture(horizontal: true, index: i, fit: fit))
                .accessibilityLabel("Row cut \(i + 1)")
        }
    }

    private func cutHandle(horizontal: Bool, fit: CGRect, position: CGFloat) -> some View {
        ZStack {
            Rectangle().fill(Color.orange)
                .frame(width: horizontal ? fit.width : 3, height: horizontal ? 3 : fit.height)
            Capsule().fill(Color.orange)
                .frame(width: horizontal ? 44 : 14, height: horizontal ? 14 : 44)
                .overlay(
                    Image(systemName: horizontal ? "arrow.up.and.down" : "arrow.left.and.right")
                        .font(.system(size: 9, weight: .bold)).foregroundStyle(.black)
                )
        }
        .frame(width: horizontal ? fit.width : 44, height: horizontal ? 44 : fit.height)
        .contentShape(Rectangle())
        .position(
            x: horizontal ? fit.midX : fit.minX + position * fit.width,
            y: horizontal ? fit.minY + position * fit.height : fit.midY
        )
    }

    private func cutGesture(horizontal: Bool, index: Int, fit: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let cuts = horizontal ? rowCuts : colCuts
                guard cuts.indices.contains(index), fit.width > 0, fit.height > 0 else { return }
                if cutDragStart == nil { cutDragStart = cuts[index] }
                guard let start = cutDragStart else { return }
                let delta = horizontal ? value.translation.height / fit.height : value.translation.width / fit.width
                let moved = PhotoToolsGeometry.movedCut(cuts, index: index, to: start + delta)
                if horizontal { rowCuts = moved } else { colCuts = moved }
                boxes = PhotoToolsGeometry.grid(rowCuts: rowCuts, colCuts: colCuts)
            }
            .onEnded { _ in cutDragStart = nil }
    }

    private func identify() {
        // A scaled copy is plenty for finding boxes (they're 0–1000 normalized) and keeps
        // the request well under the callable size limit.
        guard let data = image?.scaledToFit(maxSide: 1600).jpegData(compressionQuality: 0.85) else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let result = try await Functions.functions().httpsCallable("identifyProductsInImage")
                    .call(["imageBase64": data.base64EncodedString()])
                let objects = ((result.data as? [String: Any])?["objects"] as? [[String: Any]]) ?? []
                var found: [CGRect] = [], names: [String] = []
                for object in objects {
                    let raw = (object["box"] as? [Any])?.compactMap { ($0 as? NSNumber)?.doubleValue } ?? []
                    if let rect = PhotoToolsGeometry.rect(fromGeminiBox: raw) {
                        found.append(rect)
                        names.append(object["label"] as? String ?? "")
                    }
                }
                guard mode == .identify else { return }
                boxes = found; labels = names
            } catch {
                errorText = "Identify failed: \(error.localizedDescription)"
                leaveTool()
            }
        }
    }

    private func save() {
        guard let image else { return }
        let pieces = boxes.compactMap { image.cropped(to: $0) }
        guard !pieces.isEmpty else { errorText = "Couldn't cut the photo."; return }
        replaceCurrent(with: pieces, message: mode == .crop ? "Cropped" : "Replaced with \(pieces.count) photos")
        leaveTool()
    }

    /// Replaces the shown photo with `pieces` in its place (crop = 1 piece).
    private func replaceCurrent(with pieces: [Data], message: String) {
        let before = item.sourceAssetIdentifiers
        let removed = item.removePhoto(assetId: assetId)
        let newIds = pieces.map { _ in UUID().uuidString }
        let insertAt = before.firstIndex(of: assetId) ?? before.count
        for (k, data) in pieces.enumerated() { item.insertPhoto(assetId: newIds[k], data: data, at: insertAt + k) }
        commit(UndoStep(order: before, removed: [(assetId, removed.data, removed.firebasePhotoPath)], added: newIds, focus: assetId), message: message)
        assetId = newIds[0]
    }

    /// Gemini redraws the photo on plain white (functions/remove_background.js). The
    /// draft may not be uploaded yet, so the bytes go up and come back; the result
    /// replaces the photo with one Undo, like Crop.
    private func removeBackground() {
        guard let image else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let jpeg = try await BackgroundRemover.whiteBackground(image)
                replaceCurrent(with: [jpeg], message: "Background removed")
                self.image = UIImage(data: jpeg)
            } catch {
                errorText = error.localizedDescription
            }
        }
    }

    private func commit(_ step: UndoStep, message: String) {
        // The previous step can no longer be undone: its replaced photos are gone for good.
        if let old = undo { pathsToDelete += old.removed.compactMap(\.path) }
        undo = step
        try? modelContext.save()
        uploadManager.startBackgroundUpload(draft: item, modelContext: modelContext)
        uploadManager.syncProductData(item)
        withAnimation { toast = message }
        let shown = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            if toast == shown { withAnimation { toast = nil } }
        }
    }

    private func performUndo() {
        guard let step = undo else { return }
        for id in step.added { _ = item.removePhoto(assetId: id) }
        for photo in step.removed { item.insertPhoto(assetId: photo.assetId, data: photo.data, at: item.sourceAssetIdentifiers.count, firebasePhotoPath: photo.path) }
        item.reorderPhotos(to: step.order.filter { item.sourceAssetIdentifiers.contains($0) })
        undo = nil
        try? modelContext.save()
        uploadManager.syncProductData(item)
        assetId = step.focus
        withAnimation { toast = nil }
    }

    /// Deletes the uploaded copies of photos that were replaced or deleted (and not undone).
    private func close() {
        if let step = undo { pathsToDelete += step.removed.compactMap(\.path) }
        let paths = pathsToDelete
        dismiss()
        guard !paths.isEmpty, let uid = Auth.auth().currentUser?.uid else { return }
        Task {
            for path in paths { try? await StorageService.shared.deletePhoto(path: path, userId: uid) }
        }
    }
}

/// "Remove BG" for a photo on this phone (functions/remove_background.js). The draft
/// may not be uploaded yet, so the bytes go up and come back.
enum BackgroundRemover {
    struct Failed: LocalizedError {
        var errorDescription: String? { "Couldn't remove the background. Try again." }
    }

    /// The photo on plain white, as JPEG.
    static func whiteBackground(_ image: UIImage) async throws -> Data {
        guard let data = image.scaledToFit(maxSide: 2048).jpegData(compressionQuality: 0.9) else { throw Failed() }
        let callable = Functions.functions().httpsCallable("removePhotoBackground")
        callable.timeoutInterval = 120
        let result = try await callable.call(["imageBase64": data.base64EncodedString(), "mimeType": "image/jpeg"])
        guard let b64 = (result.data as? [String: Any])?["imageBase64"] as? String,
              let bytes = Data(base64Encoded: b64),
              let jpeg = UIImage(data: bytes)?.jpegData(compressionQuality: 0.9) else { throw Failed() }
        return jpeg
    }

    /// Drafts bulk edit: the cover (or every) photo of each draft, as a task-row job.
    @MainActor
    static func run(drafts: [Item], coverOnly: Bool, modelContext: ModelContext) {
        let queue = AppTaskQueue.shared
        let taskId = UUID()
        let total = drafts.count
        queue.begin(id: taskId, label: "Removing backgrounds · 0 of \(total)", progress: 0)
        Task { @MainActor in
            var failed = 0
            var oldPaths: [String] = []
            for (i, draft) in drafts.enumerated() {
                let targets = coverOnly ? Array(draft.sourceAssetIdentifiers.prefix(1)) : draft.sourceAssetIdentifiers
                for assetId in targets {
                    guard let index = draft.sourceAssetIdentifiers.firstIndex(of: assetId) else { continue }
                    let source: UIImage?
                    if let local = draft.image(for: assetId) {
                        source = local.uprighted()
                    } else {
                        source = await PhotoAsset(identifier: assetId).fullResolutionImage()?.uprighted()
                    }
                    guard let source, let jpeg = try? await whiteBackground(source) else { failed += 1; continue }
                    let removed = draft.removePhoto(assetId: assetId)
                    if let path = removed.firebasePhotoPath { oldPaths.append(path) }
                    draft.insertPhoto(assetId: UUID().uuidString, data: jpeg, at: index)
                }
                try? modelContext.save()
                UploadManager.shared.startBackgroundUpload(draft: draft, modelContext: modelContext)
                UploadManager.shared.syncProductData(draft)
                queue.update(id: taskId, label: "Removing backgrounds · \(i + 1) of \(total)", progress: Double(i + 1) / Double(total))
            }
            if let uid = Auth.auth().currentUser?.uid {
                for path in oldPaths { try? await StorageService.shared.deletePhoto(path: path, userId: uid) }
            }
            if failed > 0 {
                queue.update(id: taskId, label: "Backgrounds: \(failed) photo\(failed == 1 ? "" : "s") failed", isError: true, onTap: { queue.dismiss(id: taskId) })
            } else {
                queue.complete(id: taskId)
            }
        }
    }
}

/// Darkens everything outside the crop box.
private struct CropDim: View {
    let box: CGRect
    let fit: CGRect

    var body: some View {
        Canvas { ctx, size in
            var path = Path(CGRect(origin: .zero, size: size))
            path.addRect(CGRect(x: fit.minX + box.minX * fit.width, y: fit.minY + box.minY * fit.height,
                             width: box.width * fit.width, height: box.height * fit.height))
            ctx.fill(path, with: .color(.black.opacity(0.55)), style: FillStyle(eoFill: true))
        }
    }
}
