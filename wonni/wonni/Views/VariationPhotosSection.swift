//
//  VariationPhotosSection.swift
//  wonni
//
//  Edit Listing › Sizes rows with photos (mock https://claude.ai/artifact/6T6E6mBrYPdSb5eAWZcx3k
//  v6). Variation rows: photos + "+" (every platform). Sub-variation rows: their own photos +
//  pencil → SubVariationEditSheet (name, draggable photo blocks, add photos, delete; Mercari
//  only). Rules and writes are in Data/VariationPhotos.swift.
//

import SwiftUI

/// The rows only; the caller wraps them in its Section (with quantity, Edit sizes…).
struct VariationPhotoRows: View {
    let productId: String
    let photos: VariationPhotos
    let fallbackPrice: Double?
    let onChanged: () async -> Void

    @State private var pickingVariation: String?
    @State private var editingSub: EditTarget?
    @State private var errorText: String?

    struct EditTarget: Identifiable {
        let parent: String
        let sub: SubVariationRow
        var id: String { sub.variantId }
    }

    var body: some View {
        Group {
            ForEach(photos.groups()) { group in
                if photos.hasSubVariations {
                    variationRow(group)
                    ForEach(group.subs) { sub in subRow(sub, parent: group.value) }
                } else {
                    variationRow(group)
                }
            }
            if let errorText {
                Text(errorText).font(.caption).foregroundStyle(.red)
            }
        }
        .sheet(item: Binding(
            get: { pickingVariation.map(PickTarget.init) },
            set: { pickingVariation = $0?.value }
        )) { target in
            PhotoChoiceSheet(
                title: "Photos for \(target.value)",
                photos: photos,
                initiallySelected: Set(photos.variationPhotos(target.value).map(\.id))
            ) { selected in
                await save { VariationPhotos(product: $0).settingVariationPhotos(target.value, selected: selected) }
            }
        }
        .sheet(item: $editingSub) { target in
            SubVariationEditSheet(productId: productId, parent: target.parent, sub: target.sub,
                                  photos: photos, onChanged: onChanged)
        }
    }

    private struct PickTarget: Identifiable {
        let value: String
        var id: String { value }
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
            PhotoStrip(photos: photos.variationPhotos(group.value))
            Spacer(minLength: 0)
            Button {
                pickingVariation = group.value
            } label: {
                Image(systemName: "plus").font(.body.weight(.semibold)).frame(width: 36, height: 36)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Photos for \(group.value)")
            .accessibilityIdentifier("variationPhotosAdd")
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
            PhotoStrip(photos: photos.subPhotos(sub.values))
            Spacer(minLength: 0)
            Button {
                editingSub = EditTarget(parent: parent, sub: sub)
            } label: {
                Image(systemName: "pencil").frame(width: 36, height: 36)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Edit \(parent) \(sub.name)")
            .accessibilityIdentifier("subVariationEdit")
        }
    }

    private func save(_ change: @escaping ([String: Any]) -> [String: Any]?) async {
        do {
            try await ProductRepository.shared.updateProductFields(productId: productId, change)
            errorText = nil
            await onChanged()
        } catch {
            errorText = "Couldn't save photos. Check your connection and try again."
        }
    }
}

// MARK: - Photo strip

struct PhotoStrip: View {
    let photos: [VariationPhoto]
    var size: CGFloat = 36

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(photos) { photo in
                    PhotoThumb(url: photo.url, size: size)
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

// MARK: - Choose photos

/// Every photo on the listing; tap to select. The caption says where a photo is now
/// (Product, or the variation / size it belongs to) — choosing it moves it here.
struct PhotoChoiceSheet: View {
    let title: String
    let photos: VariationPhotos
    let initiallySelected: Set<String>
    let onSave: (Set<String>) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selected: Set<String> = []
    @State private var saving = false

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 8)]

    var body: some View {
        NavigationStack {
            Group {
                if photos.photos.isEmpty {
                    ContentUnavailableView("No photos yet", systemImage: "photo",
                                           description: Text("Add photos to the listing first."))
                } else {
                    ScrollView {
                        Text("Add photos to the listing in Photos above, then choose them here.")
                            .font(.footnote).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(photos.photos) { cell($0) }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saving = true
                        Task {
                            await onSave(selected)
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(saving)
                }
            }
            .onAppear { selected = initiallySelected }
        }
    }

    private func cell(_ photo: VariationPhoto) -> some View {
        let isOn = selected.contains(photo.id)
        return VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                PhotoThumb(url: photo.url, size: 96)
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .stroke(isOn ? Color.accentColor : .clear, lineWidth: 3))
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isOn ? Color.accentColor : .white)
                    .background(Circle().fill(isOn ? Color.white : Color.black.opacity(0.3)))
                    .padding(4)
            }
            Text(photos.assignmentLabel(photo) ?? "Product")
                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                .frame(width: 96)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if isOn { selected.remove(photo.id) } else { selected.insert(photo.id) }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// MARK: - Edit sub-variation

struct SubVariationEditSheet: View {
    let productId: String
    let parent: String
    let sub: SubVariationRow
    let photos: VariationPhotos
    let onChanged: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage("subVariationMercariAlertHidden") private var alertHidden = false
    @State private var showAlert = false
    @State private var name = ""
    @State private var blocks: [PhotoBlock] = []
    @State private var subSelected: Set<String> = []
    @State private var choosingPhotos = false
    @State private var confirmDelete = false
    @State private var saving = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Name", text: $name)
                        .accessibilityIdentifier("subVariationName")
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
                    Text("Drag to reorder. The Mercari listing for \(parent) / \(sub.name) uses these blocks in this order; empty blocks are skipped.")
                }
                .environment(\.editMode, .constant(.active))
                let missing = PhotoBlock.allCases.filter { !blocks.contains($0) }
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
                Section {
                    Button("Delete \(sub.name)", role: .destructive) { confirmDelete = true }
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("subVariationDelete")
                } footer: {
                    if let errorText { Text(errorText).foregroundStyle(.red) }
                }
            }
            .navigationTitle("\(parent) / \(sub.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .fontWeight(.semibold)
                        .disabled(saving)
                        .accessibilityIdentifier("subVariationSave")
                }
            }
            .sheet(isPresented: $choosingPhotos) {
                PhotoChoiceSheet(title: "Photos for \(sub.name)", photos: photos, initiallySelected: subSelected) {
                    subSelected = $0
                }
            }
            .confirmationDialog("Delete \(parent) / \(sub.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { Task { await delete() } }
            } message: {
                Text(sub.isOnMercari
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
                name = sub.name
                blocks = photos.blocks(variantId: sub.variantId)
                subSelected = Set(photos.subPhotos(sub.values).map(\.id))
                if !alertHidden { showAlert = true }
            }
        }
    }

    private func blockName(_ block: PhotoBlock) -> String {
        switch block {
        case .sub: sub.name
        case .variation: parent
        case .product: "Product"
        }
    }

    private func blockPhotos(_ block: PhotoBlock) -> [VariationPhoto] {
        block == .sub ? photos.photos.filter { subSelected.contains($0.id) } : photos.photos(in: block, values: sub.values)
    }

    private func blockRow(_ block: PhotoBlock) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(blockName(block)).font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                let list = blockPhotos(block)
                if list.isEmpty {
                    Text("No photos").font(.caption).foregroundStyle(.secondary)
                } else {
                    PhotoStrip(photos: list, size: 44)
                }
                if block == .sub {
                    Spacer(minLength: 0)
                    Button {
                        choosingPhotos = true
                    } label: {
                        Image(systemName: "plus").font(.body.weight(.semibold)).frame(width: 36, height: 36)
                            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Add photos to \(sub.name)")
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let repo = ProductRepository.shared
        let originalPhotos = Set(photos.subPhotos(sub.values).map(\.id))
        do {
            try await repo.updateProductFields(productId: productId) { product in
                let model = VariationPhotos(product: product)
                var patch: [String: Any] = [:]
                if subSelected != originalPhotos {
                    patch.merge(model.settingSubPhotos(values: sub.values, selected: subSelected)) { _, new in new }
                }
                if blocks != model.blocks(variantId: sub.variantId) {
                    patch.merge(model.settingOrder(variantId: sub.variantId, blocks: blocks)) { _, new in new }
                }
                return patch
            }
            var renameError: VariationPhotos.EditError?
            if name.trimmingCharacters(in: .whitespacesAndNewlines) != sub.name {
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
