//
//  ManageVariationsView.swift
//  wonni
//
//  Manage variations (mock: Wonni Mocks › Variation photos v12.5). One screen for each
//  variation's name, price, quantity and photos:
//    • "Variations have different" Prices / Quantities / Photos, and (when there are
//      sub-variations) "Sub-variations have different" for the ones that are on.
//      Sub-variation photos on a grid are Mercari only: caption + a one-time alert.
//    • Each variation: name, price, quantity (or "N in stock"), its own photos with a
//      fixed "+" (photo picker), and a pencil that selects photos to delete. Its
//      sub-variations below with their own fields.
//    • Mercari photos (only when the listing posts to Mercari): one order for every
//      Mercari listing; the size's / variation's photos are blocks, listing photos can be
//      dragged or left out.
//  Every change goes to `store` at once: products/{id}, or Edit Listing's staged copy that
//  only its Save sends. Rules: Data/VariationsEditor.swift.
//

import FirebaseAuth
import PhotosUI
import SwiftUI

struct ManageVariationsList: View {
    let productId: String
    /// Where every change goes (VariantsEditorView: products/{id}, or Edit Listing's staged copy).
    let store: ProductEditStore
    let userId: String?
    /// A variation to scroll to once the list is up.
    var focusVariation: String?
    /// Bumped by the parent after a structural edit, so the list reloads.
    var reloadToken: Int = 0
    /// Storage paths just uploaded / urls just deleted, so Edit Listing's own photo list
    /// stays in step with the doc when it saves.
    var onPhotosAdded: ([String]) -> Void = { _ in }
    var onPhotosDeleted: ([String]) -> Void = { _ in }
    /// The trailing Mercari batch-post control, from VariantsEditorView.
    var footer: AnyView?

    @AppStorage("subVariationMercariAlertHidden") private var mercariAlertHidden = false
    @State private var editor: VariationsEditor?
    @State private var loadFailed = false
    @State private var errorText: String?
    @State private var showMercariAlert = false
    @State private var selecting: String?
    @State private var selected: Set<String> = []
    @State private var addingSubTo: String?
    @State private var newSubName = ""
    @State private var newSubType = ""
    @State private var confirmDeleteVariation: String?

    var body: some View {
        Group {
            if let editor {
                list(editor)
            } else if loadFailed {
                VStack(spacing: 12) {
                    Text("Could not load this product's variations.").foregroundStyle(.secondary)
                    Button("Retry") { Task { await reload() } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: reloadToken) { await reload() }
        .alert("Mercari only", isPresented: $showMercariAlert) {
            Button("OK", role: .cancel) {}
            Button("Don't show again") { mercariAlertHidden = true }
        } message: {
            Text("eBay & Etsy do not allow different photos for sub-variations. Any changes will only apply to Mercari listing(s).")
        }
        .alert("Add \(editor?.secondary?.lowercased() ?? "sub-variation")", isPresented: Binding(
            get: { addingSubTo != nil }, set: { if !$0 { addingSubTo = nil } }
        )) {
            // No sub-variation type yet: the first one names it (e.g. Size) for every variation.
            if editor?.secondary == nil {
                TextField("Type, e.g. Size", text: $newSubType)
                    .accessibilityIdentifier("variationNewSubType")
            }
            TextField(editor?.secondary == nil ? "Name, e.g. S" : "Name", text: $newSubName)
            Button("Add") {
                let value = addingSubTo
                Task { await addSub(to: value) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete \(confirmDeleteVariation ?? "")?", isPresented: Binding(
            get: { confirmDeleteVariation != nil }, set: { if !$0 { confirmDeleteVariation = nil } }
        ), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                let value = confirmDeleteVariation
                Task { await deleteVariation(value) }
            }
        } message: {
            Text("Its sizes, prices and quantities are deleted. Its photos stay on the listing.")
        }
    }

    // MARK: Sections

    private func list(_ editor: VariationsEditor) -> some View {
        ScrollViewReader { proxy in
        List {
            settingsSections(editor)
            let rows = editor.rows()
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Section {
                    variationSection(row, editor: editor)
                } header: {
                    if index == 0, let primary = editor.primary { Text("\(primary)s") }
                }
                .id(Self.anchorId(row.value))
            }
            if postsToMercari(editor), editor.photosVary || !editor.mercariListingPhotos.isEmpty {
                MercariPhotoOrderSection(editor: editor) { patch in await write { _ in patch } }
            }
            if let errorText {
                Section { Text(errorText).foregroundStyle(.red) }
            }
            if let footer { footer }
        }
        .listStyle(.insetGrouped)
        .task {
            guard let focusVariation else { return }
            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation { proxy.scrollTo(Self.anchorId(focusVariation), anchor: .top) }
        }
        }
    }

    private static func anchorId(_ variation: String) -> String { "variation-\(variation)" }

    @ViewBuilder
    private func settingsSections(_ editor: VariationsEditor) -> some View {
        Section("Variations have different") {
            toggle("Prices", editor.priceVaries, .price)
            toggle("Quantities", editor.quantityVaries, .quantity)
            if !editor.quantityVaries {
                HStack {
                    Text("Quantity").padding(.leading, 16)
                    Spacer()
                    NumberField(value: Double(editor.sharedQuantity), integer: true, label: "Quantity") { value in
                        await write { $0.settingSharedQuantity(Int(value ?? 0)) }
                    }
                }
            }
            toggle("Photos", editor.photosVary, .photos)
        }
        if editor.hasSubVariations, editor.priceVaries || editor.quantityVaries || editor.photosVary {
            Section("Sub-variations have different") {
                if editor.priceVaries { toggle("Prices", editor.subPriceVaries, .subPrice) }
                if editor.quantityVaries { toggle("Quantities", editor.subQuantityVaries, .subQuantity) }
                if editor.photosVary {
                    Toggle(isOn: binding(editor.subPhotosVary, .subPhotos)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Photos")
                            if editor.shape == .grid {
                                Text("Mercari only").font(.caption).foregroundStyle(.orange)
                            }
                        }
                    }
                    .accessibilityIdentifier("variationsSubPhotosToggle")
                }
            }
        }
    }

    private func toggle(_ title: String, _ isOn: Bool, _ flag: VariationsEditor.Flag) -> some View {
        Toggle(title, isOn: binding(isOn, flag))
            .accessibilityIdentifier("variationsToggle_\(flag.rawValue)")
    }

    private func binding(_ isOn: Bool, _ flag: VariationsEditor.Flag) -> Binding<Bool> {
        Binding(get: { isOn }, set: { next in
            Task {
                await write { $0.setting(flag, next) }
                if flag == .subPhotos, next, editor?.shape == .grid, !mercariAlertHidden { showMercariAlert = true }
                if flag == .photos, !next { selecting = nil; selected = [] }
            }
        })
    }

    @ViewBuilder
    private func variationSection(_ row: VariationsEditor.Row, editor: VariationsEditor) -> some View {
        let isSelecting = selecting == row.value
        HStack(spacing: 8) {
            CommitTextField(text: row.value, placeholder: editor.primary ?? "Name", bold: true) { name in
                await rename(row.value, to: name)
            }
            if editor.priceVaries {
                NumberField(value: row.price, placeholder: editor.listingPrice.map(Self.money),
                            label: "\(row.value) price") { value in
                    await write { $0.settingVariationPrice(row.value, value) }
                }
            }
            if editor.quantityVaries {
                if row.subs.isEmpty || editor.pooled {
                    Text("Qty").font(.caption).foregroundStyle(.secondary)
                    NumberField(value: Double(row.quantity), integer: true, label: "\(row.value) quantity") { value in
                        await write { $0.settingVariationQuantity(row.value, Int(value ?? 0)) }
                    }
                } else {
                    Text("\(row.quantity) in stock").font(.caption).foregroundStyle(.secondary).fixedSize()
                }
            }
            if editor.photosVary {
                if isSelecting {
                    Button("Done") { selecting = nil; selected = [] }
                        .fontWeight(.semibold).buttonStyle(.borderless)
                } else {
                    Button {
                        selecting = row.value
                        selected = []
                    } label: {
                        Image(systemName: "pencil").frame(width: 30, height: 30)
                            .background(Color(.tertiarySystemFill), in: Circle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Edit \(row.value) photos")
                    .accessibilityIdentifier("variationEditPhotos")
                }
            }
        }
        if editor.photosVary {
            PhotoRow(photos: row.photos, selecting: isSelecting, selected: $selected,
                     addLabel: "Add photos to \(row.value)") { images in
                await upload(images, tags: editor.photos.tags(variation: row.value))
            }
        }
        ForEach(row.subs) { sub in
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    CommitTextField(text: sub.name, placeholder: editor.secondary ?? "Name") { name in
                        await renameSub(sub, to: name, parent: row.value)
                    }
                    .padding(.leading, 12)
                    if editor.priceVaries, editor.subPriceVaries {
                        NumberField(value: sub.ownPrice, placeholder: (row.price ?? editor.listingPrice).map(Self.money),
                                    label: "\(row.value) \(sub.name) price") { value in
                            await write { $0.settingSubPrice(variantId: sub.variantId, value) }
                        }
                    }
                    if editor.quantityVaries, editor.subQuantityVaries {
                        Text("Qty").font(.caption).foregroundStyle(.secondary)
                        NumberField(value: Double(sub.quantity), integer: true, label: "\(row.value) \(sub.name) quantity") { value in
                            await write { $0.settingSubQuantity(variantId: sub.variantId, Int(value ?? 0)) }
                        }
                    }
                }
                if editor.photosVary, editor.subPhotosVary {
                    PhotoRow(photos: sub.photos, selecting: isSelecting, selected: $selected,
                             addLabel: "Add photos to \(row.value) \(sub.name)") { images in
                        await upload(images, tags: editor.photos.tags(variation: row.value, sub: sub.name))
                    }
                    .padding(.leading, 12)
                }
            }
            .swipeActions {
                Button("Delete", role: .destructive) { Task { await deleteSub(sub) } }
            }
        }
        if isSelecting {
            HStack {
                Button("Delete \(row.value)", role: .destructive) { confirmDeleteVariation = row.value }
                    .buttonStyle(.borderless)
                Spacer()
                Button(selected.isEmpty ? "Delete" : "Delete \(selected.count) photo\(selected.count == 1 ? "" : "s")",
                       role: .destructive) { Task { await deleteSelected() } }
                    .fontWeight(.semibold)
                    .buttonStyle(.borderless)
                    .disabled(selected.isEmpty)
                    .accessibilityIdentifier("variationDeletePhotos")
            }
        } else {
            Button(editor.secondary.map { "+ Add \($0.lowercased())" } ?? "+ Add sub-variation") {
                newSubName = ""
                newSubType = ""
                addingSubTo = row.value
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("variationAddSub")
        }
    }

    private func postsToMercari(_ editor: VariationsEditor) -> Bool {
        let product = editor.product
        if (product["crossPostStatus"] as? [String: Any])?["mercari"] != nil { return true }
        if ((product["crossPostListingIds"] as? [String: Any])?["mercari"] as? String)?.isEmpty == false { return true }
        if VariationPhotos.variants(product).contains(where: MercariVariantSplit.isOnMercari) { return true }
        return CrossPostDefaults.stored?.contains("mercari") ?? false
    }

    static func money(_ value: Double) -> String {
        value.formatted(.currency(code: "USD"))
    }

    // MARK: Writes

    private func reload() async {
        do {
            if let product = try await store.product() {
                let before = editor?.shape
                let next = VariationsEditor(product: product)
                editor = next
                loadFailed = false
                // An edit that turned a menu back into a grid with sub-variation photos on:
                // those photos just became Mercari only.
                if before == .menu, next.shape == .grid, next.photosVary, next.subPhotosVary, !mercariAlertHidden {
                    showMercariAlert = true
                }
            } else {
                loadFailed = true
            }
        } catch {
            loadFailed = editor == nil
        }
    }

    private func write(_ build: @escaping (VariationsEditor) -> [String: Any]?) async {
        do {
            try await store.update { product in
                build(VariationsEditor(product: product))
            }
            errorText = nil
        } catch {
            errorText = "Couldn't save. Check your connection and try again."
        }
        await reload()
    }

    private func writeResult(_ build: @escaping (VariationsEditor) -> Result<[String: Any], VariationsEditor.EditError>) async {
        var failure: VariationsEditor.EditError?
        await write { editor in
            switch build(editor) {
            case .success(let patch): return patch
            case .failure(let error): failure = error; return nil
            }
        }
        if let failure { errorText = message(failure) }
    }

    private func message(_ error: VariationsEditor.EditError) -> String {
        switch error {
        case .emptyName: "Name can't be empty."
        case .nameTaken(let name): "\(name) is already used."
        case .notFound: "This changed somewhere else. Close and try again."
        case .noSubOption: "Give the sub-variation a type, e.g. Size."
        case .lastVariation: "A product needs at least one variation."
        }
    }

    private func rename(_ old: String, to name: String) async {
        await writeResult { $0.renamingVariation(old, to: name) }
        if selecting == old { selecting = name.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    private func renameSub(_ sub: VariationsEditor.SubRow, to name: String, parent: String) async {
        await writeResult { editor in
            editor.photos.renamingSub(variantId: sub.variantId, to: name).mapError { error in
                switch error {
                case .emptyName: .emptyName
                case .nameTaken(let taken): .nameTaken(taken)
                case .notFound: .notFound
                }
            }
        }
    }

    private func addSub(to value: String?) async {
        guard let value else { return }
        let name = newSubName
        let type = newSubType
        await writeResult { $0.addingSub(to: value, name: name, productId: productId, typeName: type) }
    }

    private func deleteSub(_ sub: VariationsEditor.SubRow) async {
        await writeResult { $0.deletingSub(variantId: sub.variantId) }
    }

    private func deleteVariation(_ value: String?) async {
        guard let value else { return }
        selecting = nil
        selected = []
        await writeResult { $0.deletingVariation(value) }
    }

    private func deleteSelected() async {
        let ids = selected
        var removed: [String] = []
        do {
            removed = try await store.deleteVariationPhotos(ids: ids)
            selected = []
            errorText = nil
        } catch {
            errorText = "Couldn't delete. Check your connection and try again."
        }
        if !removed.isEmpty { onPhotosDeleted(removed) }
        await reload()
    }

    private func upload(_ images: [UIImage], tags: [String: String]) async {
        guard let uid = userId ?? Auth.auth().currentUser?.uid else {
            errorText = "Sign in again to add photos."
            return
        }
        do {
            let paths = try await store.addVariationPhotos(images, userId: uid, tags: tags)
            onPhotosAdded(paths)
            errorText = nil
        } catch {
            errorText = "Couldn't upload photos. Check your connection and try again."
        }
        await reload()
    }
}

// MARK: - Photo row: scrolling strip that fades at a clipped edge + a fixed "+"

struct PhotoRow: View {
    let photos: [VariationPhoto]
    let selecting: Bool
    @Binding var selected: Set<String>
    let addLabel: String
    let onAdd: ([UIImage]) async -> Void

    @State private var offset: CGFloat = 0
    @State private var contentWidth: CGFloat = 0
    @State private var viewWidth: CGFloat = 0

    private let size: CGFloat = 52

    var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if photos.isEmpty {
                        Text("No photos yet").font(.footnote).foregroundStyle(.secondary).frame(height: size)
                    }
                    ForEach(photos) { photo in tile(photo) }
                }
                .background(GeometryReader { geo in
                    Color.clear
                        .onAppear { contentWidth = geo.size.width }
                        .onChange(of: geo.size.width) { _, width in contentWidth = width }
                        .preference(key: PhotoRowOffsetKey.self, value: -geo.frame(in: .named("photoRow")).minX)
                })
            }
            .coordinateSpace(name: "photoRow")
            .onPreferenceChange(PhotoRowOffsetKey.self) { offset = $0 }
            .background(GeometryReader { geo in
                Color.clear
                    .onAppear { viewWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, width in viewWidth = width }
            })
            .mask(fadeMask)
            if !selecting {
                AddPhotoSquare(label: addLabel, size: size, onPicked: onAdd)
            }
        }
        .frame(height: size + 4)
    }

    /// Fades the edge that has photos past it.
    private var fadeMask: some View {
        let fadeLeft = offset > 1
        let fadeRight = offset + viewWidth < contentWidth - 1
        return HStack(spacing: 0) {
            LinearGradient(colors: [fadeLeft ? .clear : .black, .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: 24)
            Color.black
            LinearGradient(colors: [.black, fadeRight ? .clear : .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: 24)
        }
    }

    @ViewBuilder
    private func tile(_ photo: VariationPhoto) -> some View {
        let isOn = selected.contains(photo.id)
        if selecting {
            Button {
                if isOn { selected.remove(photo.id) } else { selected.insert(photo.id) }
            } label: {
                PhotoThumb(url: photo.url, size: size)
                    .overlay(RoundedRectangle(cornerRadius: Radius.small).stroke(isOn ? Color.accentColor : .clear, lineWidth: 3))
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isOn ? Color.accentColor : .white)
                            .background(Circle().fill(.black.opacity(isOn ? 0 : 0.25)))
                            .padding(3)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? .isSelected : [])
        } else {
            PhotoThumb(url: photo.url, size: size)
        }
    }
}

private struct PhotoRowOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// "+" = the system photo picker; picked photos are handed over as images.
struct AddPhotoSquare: View {
    let label: String
    var size: CGFloat = 52
    let onPicked: ([UIImage]) async -> Void

    @State private var items: [PhotosPickerItem] = []
    @State private var busy = false

    var body: some View {
        PhotosPicker(selection: $items, maxSelectionCount: 0, matching: .images) {
            Group {
                if busy { ProgressView() } else { Image(systemName: "plus").font(.title3.weight(.semibold)) }
            }
            .frame(width: size, height: size)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: Radius.medium))
        }
        .buttonStyle(.borderless)
        .disabled(busy)
        .accessibilityLabel(label)
        .accessibilityIdentifier("variationPhotosAdd")
        .onChange(of: items) { _, picked in
            guard !picked.isEmpty else { return }
            busy = true
            Task {
                var images: [UIImage] = []
                for item in picked {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        images.append(image)
                    }
                }
                items = []
                await onPicked(images)
                busy = false
            }
        }
    }
}

struct PhotoThumb: View {
    let url: String
    let size: CGFloat

    var body: some View {
        AsyncImage(url: URL(string: url)) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Color(.systemGray5)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: Radius.small))
    }
}

// MARK: - Mercari photo order

private struct MercariPhotoOrderSection: View {
    let editor: VariationsEditor
    let save: ([String: Any]) async -> Void

    @State private var order: [MercariPhotoToken] = []

    var body: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(visible) { token in
                        tile(token)
                            .draggable(token.raw)
                            .dropDestination(for: String.self) { items, _ in
                                guard let raw = items.first else { return false }
                                move(MercariPhotoToken(raw: raw), before: token)
                                return true
                            }
                    }
                }
                .padding(.vertical, 2)
            }
            if let sample {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(sample.name) gets:").font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 4) {
                        ForEach(sample.photos) { PhotoThumb(url: $0.url, size: 26) }
                    }
                }
            }
        } header: {
            Text("Mercari photos")
        } footer: {
            Text("Every Mercari listing uses this order. Drag to reorder; tap a listing photo to leave it out.")
        }
        .onAppear { order = editor.mercariOrder() }
        .onChange(of: editor.mercariOrder()) { _, next in order = next }
    }

    /// Blocks only show when that kind of photo is on.
    private var visible: [MercariPhotoToken] {
        order.filter { token in
            switch token {
            case .sub: editor.photosVary && editor.subPhotosVary && editor.hasSubVariations
            case .variation: editor.photosVary
            case .photo: true
            }
        }
    }

    @ViewBuilder
    private func tile(_ token: MercariPhotoToken) -> some View {
        switch token {
        case .sub, .variation:
            let name = token == .sub ? editor.secondary ?? "Size" : editor.primary ?? "Variation"
            VStack(spacing: 0) {
                Text(name).font(.caption.weight(.semibold)).lineLimit(1)
                Text("photos").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .frame(minWidth: 52, minHeight: 52)
            .overlay(RoundedRectangle(cornerRadius: Radius.medium).stroke(.red, lineWidth: 1.5))
            .accessibilityLabel("\(name) photos")
        case .photo(let url):
            let excluded = editor.mercariExcluded.contains(url)
            Button {
                Task { await save(editor.togglingMercariExcluded(url)) }
            } label: {
                PhotoThumb(url: url, size: 52)
                    .opacity(excluded ? 0.3 : 1)
                    .overlay {
                        if excluded { Image(systemName: "slash.circle").font(.title2).foregroundStyle(.white) }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(excluded ? "Listing photo, left out" : "Listing photo, included")
        }
    }

    private func move(_ token: MercariPhotoToken, before target: MercariPhotoToken) {
        guard token != target else { return }
        var next = order.filter { $0 != token }
        let index = next.firstIndex(of: target) ?? next.count
        next.insert(token, at: index)
        order = next
        Task { await save(editor.settingMercariOrder(next)) }
    }

    /// The first item that has photos of its own, else the first one.
    private var sample: (name: String, photos: [VariationPhoto])? {
        let rows = editor.rows()
        let pick = rows.first { !$0.subs.isEmpty && $0.subs.contains { !$0.photos.isEmpty } }
            ?? rows.first { !$0.subs.isEmpty } ?? rows.first
        guard let row = pick, let primary = editor.primary else { return nil }
        if let sub = row.subs.first {
            return ("\(row.value) - \(sub.name)", editor.mercariPhotos(values: sub.values))
        }
        return (row.value, editor.mercariPhotos(values: [primary: row.value]))
    }
}

// MARK: - Fields that save when you leave them

struct CommitTextField: View {
    let text: String
    let placeholder: String
    var bold = false
    let onCommit: (String) async -> Void

    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $draft)
            .fontWeight(bold ? .semibold : .regular)
            .focused($focused)
            .submitLabel(.done)
            .onAppear { draft = text }
            .onChange(of: text) { _, next in if !focused { draft = next } }
            .onSubmit { commit() }
            .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
    }

    private func commit() {
        let next = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard next != text else { return }
        if next.isEmpty { draft = text; return }
        Task { await onCommit(next) }
    }
}

/// A price (dollars) or whole-number field; blank = nil. The placeholder shows the value
/// it follows (a size's price follows its variation's).
struct NumberField: View {
    let value: Double?
    var integer = false
    var placeholder: String?
    let label: String
    let onCommit: (Double?) async -> Void

    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 2) {
            if !integer { Text("$").foregroundStyle(.secondary) }
            TextField(placeholder.map { $0.replacingOccurrences(of: "$", with: "") } ?? "", text: $draft)
                .keyboardType(integer ? .numberPad : .decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .focused($focused)
        }
        .frame(width: integer ? 44 : 70)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .onAppear { draft = format(value) }
        .onChange(of: value) { _, next in if !focused { draft = format(next) } }
        .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
    }

    private func format(_ value: Double?) -> String {
        guard let value else { return "" }
        if integer { return String(Int(value)) }
        return value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value)
    }

    private func commit() {
        let trimmed = draft.trimmingCharacters(in: .whitespaces)
        let next = trimmed.isEmpty ? nil : Double(trimmed.replacingOccurrences(of: ",", with: "."))
        if trimmed.isEmpty == false, next == nil { draft = format(value); return }
        guard next != value else { return }
        Task { await onCommit(next) }
    }
}
