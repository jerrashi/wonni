//
//  PlatformRemovalRunner.swift
//  wonni
//
//  The trash can in the "Post to" section (PostToPlan.swift): takes one listing off
//  one platform, every size at once, as a task-bar job.
//   - eBay / Etsy / TikTok: `<platform>DeleteListing {productId}` (one call removes the
//     whole listing, every variation).
//   - Facebook: no API; unlinked here only.
//   - Mercari: no API; `MercariListingStateAutomator` deactivates or deletes each Mercari
//     listing (one per size) per the account setting `mercariSoldOutAction`, one at a
//     time. Cancel stops the page in flight. Either way the listing is UNLINKED in
//     Wonni at the end (user rule 2026-11-30: the usual case is a seller who already
//     removed it on Mercari and is catching Wonni up), so a cancelled or failed
//     Mercari step never leaves a stale id behind.
//

import SwiftUI
import FirebaseFirestore

@MainActor
final class PlatformRemovalRunner: ObservableObject {
    static let shared = PlatformRemovalRunner()
    private init() {}

    struct Job: Equatable {
        let listingId: String
        let platform: String
        var done: Int
        let total: Int
        var key: String { PlatformRemovalRunner.key(listingId, platform) }
    }

    /// Jobs in flight, by `key(listingId, platform)`. Edit Listing shows these on the row.
    @Published private(set) var active: [String: Job] = [:]
    struct Finished: Equatable {
        let id = UUID()
        let listingId: String
        let platform: String
        let message: String
        let failed: Bool
    }

    /// The job that just ended, so an open Edit Listing and the Profile list update.
    @Published private(set) var lastFinished: Finished?

    private var tasks: [String: Task<Void, Never>] = [:]
    private var cancelled: Set<String> = []
    private static let mercariStepTimeout: TimeInterval = 90

    nonisolated static func key(_ listingId: String, _ platform: String) -> String { "\(listingId)|\(platform)" }

    func job(listingId: String, platform: String) -> Job? { active[Self.key(listingId, platform)] }

    // MARK: Control

    func remove(listingId: String, title: String, platform: String, mercariTargets: [MercariRemovalTarget] = []) {
        let key = Self.key(listingId, platform)
        guard active[key] == nil else { return }
        let total = platform == "mercari" ? max(mercariTargets.count, 1) : 1
        active[key] = Job(listingId: listingId, platform: platform, done: 0, total: total)
        let taskId = UUID()
        AppTaskQueue.shared.begin(
            id: taskId,
            label: label(platform: platform, done: 0, total: total),
            detail: title,
            progress: platform == "mercari" ? 0 : -1,
            accentColor: platform == "mercari" ? .purple : .red,
            platform: platform,
            onCancel: { [weak self] in self?.cancel(listingId: listingId, platform: platform) }
        )
        tasks[key] = Task { [weak self] in
            guard let self else { return }
            let message: String
            var failed = false
            switch platform {
            case "mercari":
                message = await self.runMercari(key: key, listingId: listingId, targets: mercariTargets, taskId: taskId)
            case "facebook":
                await self.unlinkListingDoc(listingId: listingId, platform: platform)
                message = "Unlinked from Facebook."
            default:
                do {
                    _ = try await callCloudFunction("\(platform)DeleteListing", ["productId": listingId])
                    await self.unlinkListingDoc(listingId: listingId, platform: platform)
                    message = "Removed from \(PostToPlan.displayName(platform))."
                } catch {
                    failed = true
                    message = "Couldn't remove from \(PostToPlan.displayName(platform)): \(Self.readable(error))"
                }
            }
            self.end(key: key, listingId: listingId, taskId: taskId, message: message, failed: failed)
        }
    }

    /// Stops the job. Mercari: the page in flight stops, the rest are skipped, and the
    /// listing is still unlinked. API platforms: the call already went out, so it only
    /// stops waiting.
    func cancel(listingId: String, platform: String) {
        let key = Self.key(listingId, platform)
        guard active[key] != nil else { return }
        cancelled.insert(key)
        if platform != "mercari" { tasks[key]?.cancel() }
    }

    // MARK: Mercari

    private func runMercari(key: String, listingId: String, targets: [MercariRemovalTarget], taskId: UUID) async -> String {
        let action = SoldOutRunner.mercariAction
        var failures = 0
        for target in targets {
            if cancelled.contains(key) { break }
            let automator = MercariListingStateAutomator(mercariItemId: target.mercariId, action: action, registersOwnTask: false)
            let phase = await withTaskGroup(of: MercariListingStateAutomator.Phase?.self) { group in
                group.addTask { await automator.run() }
                group.addTask { [weak self] in
                    // Timeout + Cancel watch: ends the page, never presses anything later.
                    let deadline = Date().addingTimeInterval(Self.mercariStepTimeout)
                    while Date() < deadline {
                        try? await Task.sleep(nanoseconds: 250_000_000)
                        if Task.isCancelled { return nil }
                        if await self?.cancelled.contains(key) == true { break }
                    }
                    await automator.cancel()
                    return nil
                }
                let first = await group.next() ?? nil
                group.cancelAll()
                return first
            }
            if phase != .success { failures += 1 }
            if var job = active[key] {
                job.done += 1
                active[key] = job
                AppTaskQueue.shared.update(
                    id: taskId,
                    label: label(platform: "mercari", done: job.done, total: job.total),
                    progress: Double(job.done) / Double(max(job.total, 1))
                )
            }
        }
        await unlinkMercari(listingId: listingId)
        if targets.isEmpty { return "Unlinked from Mercari." }
        if cancelled.contains(key) { return "Stopped. Unlinked from Mercari." }
        let verb = action == .delete ? "Deleted" : "Deactivated"
        if failures == 0 { return targets.count > 1 ? "\(verb) \(targets.count) Mercari listings." : "\(verb) on Mercari." }
        return "Unlinked from Mercari. \(failures) of \(targets.count) couldn't be changed on Mercari; check them there."
    }

    /// Drops every Mercari pointer: the listing doc, the product doc and every size.
    private func unlinkMercari(listingId: String) async {
        try? await Firestore.firestore().collection("listings").document(listingId).updateData([
            "crossPostStatus.mercari": FieldValue.delete(),
            "crossPostListingIds.mercari": FieldValue.delete(),
            "crossPostUrls.mercari": FieldValue.delete(),
            "mercariSmartPricingOn": FieldValue.delete(),
            "pendingMercariDeactivation": FieldValue.delete(),
            "updatedAt": Timestamp(date: Date())
        ])
        await ProductRepository.shared.clearMercariPosted(productId: listingId)
        try? await ProductRepository.shared.clearAllVariantMercariIds(productId: listingId)
    }

    private func unlinkListingDoc(listingId: String, platform: String) async {
        try? await Firestore.firestore().collection("listings").document(listingId).updateData([
            "crossPostStatus.\(platform)": FieldValue.delete(),
            "crossPostListingIds.\(platform)": FieldValue.delete(),
            "updatedAt": Timestamp(date: Date())
        ])
    }

    // MARK: Bookkeeping

    private func end(key: String, listingId: String, taskId: UUID, message: String, failed: Bool) {
        active[key] = nil
        tasks[key] = nil
        cancelled.remove(key)
        if let job = key.split(separator: "|").last.map(String.init) {
            lastFinished = Finished(listingId: listingId, platform: job, message: message, failed: failed)
        }
        if failed {
            AppTaskQueue.shared.update(id: taskId, label: message, progress: 1, isError: true)
        } else {
            AppTaskQueue.shared.update(id: taskId, label: message, progress: 1)
            AppTaskQueue.shared.complete(id: taskId)
        }
    }

    private func label(platform: String, done: Int, total: Int) -> String {
        guard platform == "mercari" else { return "Removing from \(PostToPlan.displayName(platform))" }
        let verb = SoldOutRunner.mercariAction == .delete ? "Deleting" : "Deactivating"
        return total > 1 ? "\(verb) on Mercari · \(min(done + 1, total)) of \(total)" : "\(verb) on Mercari"
    }

    private static func readable(_ error: Error) -> String {
        let nsError = error as NSError
        if let server = nsError.userInfo["NSLocalizedDescription"] as? String, !server.isEmpty, server != "INTERNAL" {
            return server
        }
        return nsError.localizedDescription
    }
}
