//
//  VariationPhotosSection.swift
//  wonni
//
//  Edit Listing › Sizes rows with photos (mock https://claude.ai/artifact/6T6E6mBrYPdSb5eAWZcx3k
//  v6). Variation rows: photos, "+" (photo picker; every platform) and a pencil for the
//  Mercari block order. Sub-variation rows: own photos + pencil → name, draggable blocks,
//  "+", delete (Mercari only). Photos picked with "+" upload at once and join the listing's
//  photos; long-press a photo to take it out of its variation. Rules: Data/VariationPhotos.swift.
//

import PhotosUI
import SwiftUI

/// The rows only; the caller wraps them in its Section (with quantity, Edit sizes…).
struct VariationPhotoRows: View {
    let productId: String
    let userId: String
    let photos: VariationPhotos
    let fallbackPrice: Double?
    let onChanged: () async -> Void
    /// Storage paths just uploaded, so Edit Listing's photo list keeps them on Save.
    let onPhotosAdded: ([String]) -> Void

    @State private var editing: PhotoEditTarget?
    @State private var errorText: String?

    var body: some View {
        Group {
            ForEach(photos.groups()) { group in
                variationRow(group)
                ForEach(group.subs) { sub in subRow(sub, parent: group.value) }
            }
            if let errorText {
                Text(errorText).font(.caption).foregroundStyle(.red)
            }
        }
        .sheet(item: $editing) { target in
            PhotoBlocksSheet(target: target, productId: productId, userId: userId,
                             initial: photos, onChanged: onChanged, onPhotosAdded: onPhotosAdded)
        }
    }

    private func variationRow(_ group: VariationGroup) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(group.value).fontWeight(photos.hasSubVariations ? .semibold : .regular)
                if !photos.hasSubVariations {
                    Text(group.price ?? fallbackPrice ?? 0, format: .currency(code: "USD"))
                        .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .frame(minWidth: 56, alignment: .leading)
            PhotoStrip(photos: photos.variationPhotos(group.value), removeLabel: "Remove from \(group.value)") { id in
                await write { VariationPhotos(product: $0).releasingPhoto(id: id) }
            }
            Spacer(minLength: 0)
            AddPhotosButton(label: "Add photos to \(group.value)") { images in
                await upload(images, tags: photos.tags(variation: group.value))
            }
            Button {
                editing = .variation(group)
            } label: {
                Image(systemName: "pencil").frame(width: 32, height: 36)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Photo order for \(group.value)")
            .accessibilityIdentifier("variationPhotoOrder")
        }
    }

    private func subRow(_ sub: SubVariationRow, parent: String) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sub.name)
                Text(sub.price ?? fallbackPrice ?? 0, format: .currency(code: "USD"))
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            .frame(minWidth: 56, alignment: .leading)
            .padding(.leading, 16)
            PhotoStrip(photos: photos.subPhotos(sub.values), removeLabel: "Remove from \(sub.name)") { id in
                await write { VariationPhotos(product: $0).releasingPhoto(id: id) }
            }
            Spacer(minLength: 0)
            Button {
                editing = .sub(parent: parent, sub: sub)
            } label: {
                Image(systemName: "pencil").frame(width: 32, height: 36)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Edit \(parent) \(sub.name)")
            .accessibilityIdentifier("subVariationEdit")
        }
    }

    private func upload(_ images: [UIImage], tags: [String: String]) async {
        do {
            let paths = try await ProductRepository.shared.addVariationPhotos(images, productId: productId,
                                                                              userId: userId, tags: tags)
            onPhotosAdded(paths)
            errorText = nil
            await onChanged()
        } catch {
            errorText = "Couldn't upload photos. Check your connection and try again."
        }
    }

    private func write(_ change: @escaping ([String: Any]) -> [String: Any]?) async {
        do {
            try await ProductRepository.shared.updateProductFields(productId: productId, change)
            errorText = nil
            await onChanged()
        } catch {
            errorText = "Couldn't save. Check your connection and try again."
        }
    }
}

enum PhotoEditTarget: Identifiable {
    case variation(VariationGroup)
    case sub(parent: String, sub: SubVariationRow)

    var id: String {
        switch self {
        case .variation(let group): "v:\(group.value)"
        case .sub(_, let sub): "s:\(sub.variantId)"
        }
    }
}

// MARK: - Photo strip + add button

struct PhotoStrip: View {
    let photos: [VariationPhoto]
    var size: CGFloat = 36
    var removeLabel: String?
    var onRemove: ((String) async -> Void)?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(photos) { photo in
                    PhotoThumb(url: photo.url, size: size)
                        .contextMenu {
                            if let onRemove, let removeLabel {
                                Button(removeLabel, systemImage: "minus.circle") {
                                    Task { await onRemove(photo.id) }
                                }
                            }
                        }
                }
            }
        }
        .frame(height: size)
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
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

/// "+" = the system photo picker; picked photos are handed over as images.
struct AddPhotosButton: View {
    let label: String
    let onPicked: ([UIImage]) async -> Void

    @State private var items: [PhotosPickerItem] = []
    @State private var busy = false

    var body: some View {
        PhotosPicker(selection: $items, maxSelectionCount: 0, matching: .images) {
            Group {
                if busy { ProgressView() } else { Image(systemName: "plus").font(.body.weight(.semibold)) }
            }
            .frame(width: 36, height: 36)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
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

// MARK: - Photo blocks sheet (variation order, or one sub-variation)

struct PhotoBlocksSheet: View {
    let target: PhotoEditTarget
    let productId: String
    let userId: String
    let initial: VariationPhotos
    let onChanged: () async -> Void
    let onPhotosAdded: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage("subVariationMercariAlertHidden") private var alertHidden = false
    @State private var showAlert = false
    @State private var model: VariationPhotos?
    @State private var name = ""
    @State private var blocks: [PhotoBlock] = []
    @State private var startBlocks: [PhotoBlock] = []
    @State private var confirmDelete = false
    @State private var saving = false
    @State private var errorText: String?

    private var photos: VariationPhotos { model ?? initial }

    private var sub: SubVariationRow? {
        if case .sub(_, let sub) = target { return sub }
        return nil
    }

    private var parent: String {
        switch target {
        case .variation(let group): group.value
        case .sub(let parent, _): parent
        }
    }

    private var title: String { sub.map { "\(parent) / \($0.name)" } ?? parent }

    /// The values a block's photos are read with: the size's, or just the variation.
    private var values: [String: String] {
        if let sub { return sub.values }
        return photos.primary.map { [$0: parent] } ?? [:]
    }

    var body: some View {
        NavigationStack {
            Form {
                if let sub {
                    Section("Name") {
                        TextField("Name", text: $name)
                            .accessibilityIdentifier("subVariationName")
                            .onAppear { if name.isEmpty { name = sub.name } }
                    }
                }
                Section {
                    ForEach(blocks) { block in blockRow(block) }
                        .onMove { blocks.move(fromOffsets: $0, toOffset: $1) }
                        .onDelete { blocks.remove(atOffsets: $0) }
                    if blocks.isEmpty {
                        Text("No photos").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Photos")
                } footer: {
                    Text(footer)
                }
                .environment(\.editMode, .constant(.active))
                let missing = photos.allBlocks.filter { !blocks.contains($0) }
                if !missing.isEmpty {
                    Section {
                        ForEach(missing) { block in
                            Button {
                                blocks.append(block)
                            } label: {
                                Label("Add \(blockName(block)) photos", systemImage: "plus.circle")
                            }
                        }
                    }
                }
                if let sub {
                    Section {
                        Button("Delete \(sub.name)", role: .destructive) { confirmDelete = true }
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("subVariationDelete")
                    }
                }
                if let errorText {
                    Section { Text(errorText).foregroundStyle(.red) }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .fontWeight(.semibold)
                        .disabled(saving)
                        .accessibilityIdentifier("photoBlocksSave")
                }
            }
            .confirmationDialog("Delete \(title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { Task { await delete() } }
            } message: {
                Text(sub?.isOnMercari == true
                     ? "Its Mercari listing stays up. Remove it from Post to first if it should come down."
                     : "Its price and quantity are deleted. Its own photos move to \(parent).")
            }
            .alert("Mercari only", isPresented: $showAlert) {
                Button("Never show again") { alertHidden = true }
                Button("Dismiss", role: .cancel) {}
            } message: {
                Text("Sub-variation edits only apply to Mercari.")
            }
            .onAppear {
                let start = currentBlocks(photos)
                blocks = start
                startBlocks = start
                if sub != nil, !alertHidden { showAlert = true }
            }
        }
    }

    private var footer: String {
        if sub != nil {
            return "Drag to reorder. The Mercari listing for \(title) uses these blocks in this order; empty blocks are skipped."
        }
        if photos.hasSubVariations {
            return "Drag to reorder. Mercari listings for every \(parent) size use this order unless a size has its own. \"+\" photos show on every platform."
        }
        return "Drag to reorder. The Mercari listing for \(parent) uses this order. \"+\" photos show on every platform."
    }

    private func currentBlocks(_ model: VariationPhotos) -> [PhotoBlock] {
        switch target {
        case .variation(let group): model.variationBlocks(group)
        case .sub(let parent, let sub): model.blocks(variantId: sub.variantId, variation: parent)
        }
    }

    private func blockName(_ block: PhotoBlock) -> String {
        switch block {
        case .sub: sub?.name ?? "Each size's own"
        case .variation: parent
        case .product: "Product"
        }
    }

    /// The block "+" adds to in this sheet: the size's own, or the variation's.
    private var ownBlock: PhotoBlock { sub == nil ? .variation : .sub }

    private func blockRow(_ block: PhotoBlock) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(blockName(block)).font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                let list = sub == nil && block == .sub ? [] : photos.photos(in: block, values: values)
                if list.isEmpty {
                    Text(sub == nil && block == .sub ? "Set per size" : "No photos")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    PhotoStrip(photos: list, size: 44,
                               removeLabel: block == ownBlock ? "Remove from \(blockName(block))" : nil) { id in
                        await apply { VariationPhotos(product: $0).releasingPhoto(id: id) }
                    }
                }
                if block == ownBlock {
                    Spacer(minLength: 0)
                    AddPhotosButton(label: "Add photos to \(blockName(block))") { images in
                        await addPhotos(images)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var ownTags: [String: String] {
        photos.tags(variation: parent, sub: sub?.name)
    }

    private func addPhotos(_ images: [UIImage]) async {
        do {
            let paths = try await ProductRepository.shared.addVariationPhotos(images, productId: productId,
                                                                              userId: userId, tags: ownTags)
            onPhotosAdded(paths)
            await refresh()
        } catch {
            errorText = "Couldn't upload photos. Check your connection and try again."
        }
    }

    private func apply(_ change: @escaping ([String: Any]) -> [String: Any]?) async {
        do {
            try await ProductRepository.shared.updateProductFields(productId: productId, change)
            await refresh()
        } catch {
            errorText = "Couldn't save. Check your connection and try again."
        }
    }

    /// Photo changes are saved at once; reload so the blocks show them, and so the list
    /// underneath is current too.
    private func refresh() async {
        if let product = try? await ProductRepository.shared.fetchProduct(productId: productId) {
            model = VariationPhotos(product: product)
        }
        await onChanged()
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let repo = ProductRepository.shared
        do {
            if blocks != startBlocks {
                let key: String = switch target {
                case .variation(let group): photos.variationOrderKey(group)
                case .sub(_, let sub): sub.variantId
                }
                try await repo.updateProductFields(productId: productId) { product in
                    VariationPhotos(product: product).settingOrder(variantId: key, blocks: blocks)
                }
            }
            var renameError: VariationPhotos.EditError?
            if let sub, name.trimmingCharacters(in: .whitespacesAndNewlines) != sub.name {
                try await repo.updateProductFields(productId: productId) { product in
                    switch VariationPhotos(product: product).renamingSub(variantId: sub.variantId, to: name) {
                    case .success(let patch): return patch
                    case .failure(let error): renameError = error; return nil
                    }
                }
            }
            await onChanged()
            if let renameError {
                errorText = switch renameError {
                case .emptyName: "Name can't be empty."
                case .nameTaken(let taken): "\(parent) already has \(taken)."
                case .notFound: "This size was changed somewhere else. Close and try again."
                }
                return
            }
            dismiss()
        } catch {
            errorText = "Couldn't save. Check your connection and try again."
        }
    }

    private func delete() async {
        guard let sub else { return }
        do {
            try await ProductRepository.shared.updateProductFields(productId: productId) { product in
                try? VariationPhotos(product: product).deletingSub(variantId: sub.variantId).get()
            }
            await onChanged()
            dismiss()
        } catch {
            errorText = "Couldn't delete. Check your connection and try again."
        }
    }
}
