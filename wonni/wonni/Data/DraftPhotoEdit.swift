//
//  DraftPhotoEdit.swift
//  wonni
//
//  Draft Edit's unsaved photos (user, 2026-12-30: nothing saves before Save). The Edit
//  screen, its photo tools and its photo grid all work on `copy`, a throwaway Item that is
//  never inserted in SwiftData and never uploads. Save applies the differences to the
//  draft; Cancel deletes the copy. If the app closes first, the launch sweep
//  (`DraftPhotoStore.sweepOrphans`) removes the copy's files and the draft is untouched.
//

import Foundation

@MainActor
final class DraftPhotoEdit {
    let copy: Item
    /// The draft's photos when Edit opened.
    private let baseline: [String]
    /// Copies in use, so the launch sweep doesn't take them for a deleted draft's folder.
    private(set) static var openCopyIDs: Set<UUID> = []

    init(item: Item) {
        item.migrateLegacyPhotosIfNeeded()
        baseline = item.sourceAssetIdentifiers
        copy = Item(sourceAssetIdentifiers: baseline)
        Self.openCopyIDs.insert(copy.id)
        var files: [String: String] = [:]
        for (assetId, fileName) in item.localPhotoFilesByAsset ?? [:] {
            files[assetId] = try? DraftPhotoStore.copy(fileName: fileName, from: item.id, to: copy.id)
        }
        copy.localPhotoFilesByAsset = files
        copy.isLocalPhotoOnly = !files.isEmpty
        // Bytes still in the old in-database array (its move to files failed).
        for (assetId, data) in item.localPhotoDataByAsset() where files[assetId] == nil {
            copy.setLocalPhoto(data, for: assetId)
        }
    }

    var hasChanges: Bool { copy.sourceAssetIdentifiers != baseline }

    /// Save: gives the draft this photo list. Returns the Storage paths of photos it no
    /// longer has, to delete once the save has landed.
    func apply(to item: Item) -> [String] {
        let plan = Self.plan(baseline: baseline, edited: copy.sourceAssetIdentifiers, current: item.sourceAssetIdentifiers)
        let paths = plan.removed.compactMap { item.removePhoto(assetId: $0).firebasePhotoPath }
        for assetId in plan.added {
            item.insertPhoto(assetId: assetId, data: copy.photoData(for: assetId), at: item.sourceAssetIdentifiers.count)
        }
        item.reorderPhotos(to: plan.order)
        return paths
    }

    /// Deletes the copy's files.
    func discard() {
        copy.discardLocalPhotos()
        Self.openCopyIDs.remove(copy.id)
    }

    struct Plan: Equatable {
        var removed: [String]
        var added: [String]
        var order: [String]
    }

    /// What Save changes on a draft holding `current`. Photos that reached the draft while
    /// Edit was open (a web edit pulled in) are kept, at the end; ones that left it stay gone.
    nonisolated static func plan(baseline: [String], edited: [String], current: [String]) -> Plan {
        let kept = Set(edited), known = Set(baseline), present = Set(current)
        let added = edited.filter { !known.contains($0) && !present.contains($0) }
        let arrived = current.filter { !known.contains($0) && !kept.contains($0) }
        return Plan(
            removed: baseline.filter { !kept.contains($0) && present.contains($0) },
            added: added,
            order: edited.filter { present.contains($0) || added.contains($0) } + arrived
        )
    }
}
