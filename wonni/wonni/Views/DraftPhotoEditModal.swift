import SwiftUI
import PhotosUI

struct DraftPhotoEditModal: View {
    let item: Item
    @Environment(\.dismiss) private var dismiss
    
    @State private var localAssetIds: [String] = []
    @State private var isSelectionMode = false
    @State private var selectedPhotos = Set<String>()
    @State private var draggedAssetId: String? = nil
    
    @State private var cache = CachedImageManager()

    var hasChanges: Bool {
        localAssetIds != item.sourceAssetIdentifiers
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(localAssetIds, id: \.self) { assetId in
                        ZStack(alignment: .topTrailing) {
                            DraftThumbnailView(item: item, assetId: assetId)
                            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 160, maxHeight: 160)
                            .cornerRadius(Radius.medium)
                            .clipped()
                            .opacity(selectedPhotos.contains(assetId) ? 0.6 : 1.0)
                            .onDrag({
                                draggedAssetId = assetId
                                return NSItemProvider(object: assetId as NSString)
                            }, preview: {
                                DraftThumbnailView(item: item, assetId: assetId)
                                .frame(width: 160, height: 160)
                                .cornerRadius(Radius.medium)
                                .clipped()
                            })
                            .onDrop(of: [.text], delegate: DraftPhotoEditDropDelegate(
                                assetId: assetId,
                                localAssetIds: $localAssetIds,
                                draggedAssetId: $draggedAssetId,
                                selectedPhotos: selectedPhotos
                            ))
                            
                            if isSelectionMode {
                                Image(systemName: selectedPhotos.contains(assetId) ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(selectedPhotos.contains(assetId) ? .blue : .white)
                                    .background(Circle().fill(Color.black.opacity(0.4)))
                                    .padding(8)
                            }
                        }
                        .onTapGesture {
                            if isSelectionMode {
                                if selectedPhotos.contains(assetId) {
                                    selectedPhotos.remove(assetId)
                                } else {
                                    selectedPhotos.insert(assetId)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Edit Photos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if isSelectionMode {
                        Button("Cancel") {
                            isSelectionMode = false
                            selectedPhotos.removeAll()
                        }
                    } else {
                        Button("Select") {
                            isSelectionMode = true
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        if hasChanges {
                            syncChangesToItem()
                        }
                        dismiss()
                    }
                    .disabled(!hasChanges && !isSelectionMode)
                }
                ToolbarItem(placement: .bottomBar) {
                    if isSelectionMode {
                        HStack {
                            Button(role: .destructive) {
                                localAssetIds.removeAll { selectedPhotos.contains($0) }
                                selectedPhotos.removeAll()
                                isSelectionMode = false
                            } label: {
                                Image(systemName: "trash")
                            }
                            .disabled(selectedPhotos.isEmpty)
                        }
                    }
                }
            }
            .onAppear {
                localAssetIds = item.sourceAssetIdentifiers
            }
        }
        .presentationDetents([.large])
    }

    /// `item` is Edit's unsaved copy (DraftPhotoEdit); the draft changes on Edit's Save.
    private func syncChangesToItem() {
        for assetId in Set(item.sourceAssetIdentifiers).subtracting(localAssetIds) { item.removePhoto(assetId: assetId) }
        item.reorderPhotos(to: localAssetIds)
    }
}

struct DraftPhotoEditDropDelegate: DropDelegate {
    let assetId: String
    @Binding var localAssetIds: [String]
    @Binding var draggedAssetId: String?
    let selectedPhotos: Set<String>

    func dropEntered(info: DropInfo) {
        guard let dragged = draggedAssetId, dragged != assetId else { return }
        
        let isGroupDrag = selectedPhotos.contains(dragged)
        let itemsToMove = isGroupDrag ? localAssetIds.filter { selectedPhotos.contains($0) } : [dragged]
        
        guard !itemsToMove.contains(assetId) else { return }
        guard let targetIndex = localAssetIds.firstIndex(of: assetId) else { return }
        
        withAnimation {
            for itemToMove in itemsToMove {
                if let idx = localAssetIds.firstIndex(of: itemToMove) {
                    localAssetIds.remove(at: idx)
                }
            }
            
            let adjustedTargetIndex = localAssetIds.firstIndex(of: assetId) ?? targetIndex
            localAssetIds.insert(contentsOf: itemsToMove, at: adjustedTargetIndex)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggedAssetId = nil
        return true
    }
}
