//
//  UploadManager.swift
//  wonni
//

import Foundation
import SwiftUI
import SwiftData
import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import UIKit
import UserNotifications
import Vision

// MARK: - Status Enum

enum DraftUploadStatus: Equatable {
    case pending
    case uploading(Double)
    case done
    case failed
}

// MARK: - UploadManager

@MainActor
class UploadManager: ObservableObject {
    static let shared = UploadManager()

    // ── Tab / Navigation ────────────────────────────────────────────────────
    @Published var selectedTab = 0
    @Published var shouldReturnToRoot = false
    /// One-shot: pushes the camera tab's NavigationStack straight to the drafts
    /// overview. Set by BulkTextDraftsSheet's "Open drafts" when it was opened from
    /// Profile › Import (i.e. not already on the camera stack); observed and reset by
    /// CameraView.
    @Published var openDraftsOverview = false
    @Published var pendingAutofillJobsCount = 0
    @Published var sessionDraftIDs: [UUID] = []
    /// IDs of drafts marked for deletion. Populated synchronously by
    /// `deleteDraftLocallyAndCloud`, before the underlying SwiftData delete actually runs
    /// (deferred by one run loop tick — see that function). Two things depend on this:
    /// 1. Any in-flight background upload/recognition Task for the draft (which captures
    ///    the `Item` directly and `await`s across suspension points) re-checks this set
    ///    after each `await` and bails out rather than touching a model that may now be
    ///    detached from its context.
    /// 2. Draft-list views (`BulkListingOverviewView.drafts`, `ProcessResultsOverviewView`)
    ///    filter it out of their next render immediately, so SwiftUI never re-renders a row
    ///    against an `Item` whose backing store the deferred delete is about to invalidate.
    @Published private(set) var deletedDraftIDs: Set<UUID> = []
    /// Set when something (a saved-search notification row, a deep link) wants Search
    /// to run a specific query, alongside switching selectedTab to Search.
    /// SearchView observes this to pre-fill and run the query, then clears it.
    @Published var pendingSearchQuery: String? = nil
    /// Set by the Home search bar on tap, alongside switching selectedTab to Search.
    /// SearchView observes this to focus its text field, then clears it.
    @Published var pendingSearchFocus = false

    // ── Active Draft (shared between camera and picker) ──────────────────────
    /// The UUID of the Item currently being built by the user.
    /// Both camera (photo capture) and picker (photo selection) write to this
    /// same Item. Persists across navigation and app restarts.
    @Published var activeDraftID: UUID? = nil

    // ── Photo Upload Phase ─────────────────────────────────────────────────
    @Published var isUploadingPhotos = false
    // uploadProgress/uploadStatuses tick once per photo (often several times a second
    // across a batch). Screens like BulkListingOverviewView hold this object via
    // @EnvironmentObject to call its methods, which means SwiftUI's whole-object
    // ObservableObject invalidation re-runs their entire body — reconstructing the drafts
    // List — on every single tick, even though that screen doesn't display upload progress
    // at all. Backed by plain vars with a throttled objectWillChange (below) instead of
    // @Published, so internal reads stay perfectly current but external re-renders are
    // capped at a sane rate instead of firing dozens of times a second.
    var uploadProgress: Double {
        get { _uploadProgress }
        set { _uploadProgress = newValue; scheduleThrottledChangeNotify() }
    }
    private var _uploadProgress: Double = 0
    var uploadStatuses: [UUID: DraftUploadStatus] {
        get { _uploadStatuses }
        set { _uploadStatuses = newValue; scheduleThrottledChangeNotify() }
    }
    private var _uploadStatuses: [UUID: DraftUploadStatus] = [:]
    @Published var uploadedAssetIDs: [String] = []
    @Published var showDeletePhotosPrompt = false
    @Published var uploadStartTime: Date? = nil

    // ── AI Processing Phase ─────────────────────────────────────────────────
    @Published var isProcessing = false
    // Same throttling rationale as uploadProgress/uploadStatuses above — these tick
    // several times per draft as it moves through identify/analyze/describe.
    var processProgress: Double {
        get { _processProgress }
        set { _processProgress = newValue; scheduleThrottledChangeNotify() }
    }
    private var _processProgress: Double = 0
    var processStatuses: [UUID: DraftUploadStatus] {
        get { _processStatuses }
        set { _processStatuses = newValue; scheduleThrottledChangeNotify() }
    }
    private var _processStatuses: [UUID: DraftUploadStatus] = [:]
    var processCurrentIndex: Int {
        get { _processCurrentIndex }
        set { _processCurrentIndex = newValue; scheduleThrottledChangeNotify() }
    }
    private var _processCurrentIndex = 0
    @Published var processTotalCount = 0
    @Published var processedItemIDs: [UUID] = []
    @Published var processingFailedIDs: Set<UUID> = []
    @Published var processQueuedIDs: [UUID] = []
    /// Why identification failed, in user terms — set from the first failure of a run.
    /// Before this (2026-10-01) every failure was a bare "Couldn't identify", so a Gemini
    /// billing outage (402, prepaid credits depleted) looked identical to a bad photo.
    @Published var processingFailureReason: String?

    /// Maps a Cloud Function / network error onto something the user can act on.
    nonisolated static func processingFailureReason(for error: Error) -> String {
        let message = (error as NSError).localizedDescription
        let lower = message.lowercased()
        if lower.contains("402") || lower.contains("credits are depleted") || lower.contains("payment required") {
            return "AI identification is paused: the Gemini API credits are used up. Top up at ai.studio/projects, then retry."
        }
        if lower.contains("429") || lower.contains("resource exhausted") || lower.contains("quota") {
            return "The AI service is rate-limited right now. Wait a minute and retry."
        }
        if lower.contains("unauthenticated") || lower.contains("permission") {
            return "Not signed in to the AI service. Sign out and back in, then retry."
        }
        if lower.contains("network") || lower.contains("offline") || lower.contains("internet") {
            return "No connection to the AI service. Check your network and retry."
        }
        // Strip the Cloud Function's prefix; keep the rest short.
        let stripped = message.replacingOccurrences(of: "Identification failed: ", with: "")
        return "AI identification failed: " + String(stripped.prefix(140))
    }

    // ── Publish Phase ───────────────────────────────────────────────────────
    @Published var isPublishing = false
    @Published var publishError: String? = nil
    @Published var publishedPendingDeletionIDs: Set<UUID> = []
    @Published var crossPostStatusPending = false
    /// Owned here (not as local @State on ProcessResultsOverviewView) because the eBay/Etsy
    /// API cross-post Task that sets this can complete well after that view has already been
    /// left (the Publish step goes to Profile the moment Publish is tapped).
    /// A local @State there would silently discard the error into a torn-down view. Surfaced
    /// from CrossPostStatusView, which is reliably the next screen shown after any publish.
    @Published var crossPostError: String? = nil

    // ── Publish Progress Phase (mirrors AI processing progress tracking) ────
    /// Per-item publish status — drives CrossPostStatusView's live "Wonni" row. Throttled
    /// like processStatuses so BulkListingOverviewView doesn't reconstruct on every tick.
    var publishStatuses: [UUID: DraftUploadStatus] {
        get { _publishStatuses }
        set { _publishStatuses = newValue; scheduleThrottledChangeNotify() }
    }
    private var _publishStatuses: [UUID: DraftUploadStatus] = [:]
    @Published var publishTotalCount = 0
    /// Drafts whose publish is running right now. Review leaves them out so the same
    /// draft can't be published twice (see SellDraftState.isReviewable).
    var publishingIDs: Set<UUID> {
        Set(publishStatuses.compactMap { id, status in
            switch status {
            case .pending, .uploading: return id
            case .done, .failed: return nil
            }
        })
    }
    var publishCurrentIndex: Int {
        get { _publishCurrentIndex }
        set { _publishCurrentIndex = newValue; scheduleThrottledChangeNotify() }
    }
    private var _publishCurrentIndex = 0
    /// Items found by `sweepFailedPublishDrafts` on launch (pendingPublish=true,
    /// publishedAt=nil). Cleared when the user taps Retry or Dismiss in the alert.
    /// In-memory only — persisted state lives on the Item's pendingPublish flag.
    @Published var failedPublishDrafts: [Item] = []
    /// Set in publishDrafts when a listing published (and any cross-post proceeded) with fewer
    /// photos than the user selected — a photo silently failed every upload retry. Previously
    /// this was invisible: the publish guard only checked photoPaths wasn't *empty*, so a
    /// partial photo set went out with no error, matching github issue #56's "photos are not
    /// properly posting with the listing" report. Surfaced the same way as crossPostError.
    @Published var photoUploadWarning: String? = nil
    /// Set when Storage/Firestore cleanup fails during `deleteDraftLocallyAndCloud` —
    /// surfaced as a toast from MainView instead of being silently swallowed, mirroring
    /// `crossPostError` above.
    @Published var cleanupError: String? = nil
    /// Populated just before publishDrafts is called (by ProcessResultsOverviewView).
    /// Kept in UploadManager so MainView can show CrossPostStatusView globally.
    @Published var sessionCrossPostItems: [CrossPostSessionItem] = []
    /// Drives the global CrossPostStatusView sheet in MainView.
    @Published var showCrossPostStatus = false

    // ── Publish continuation (post-publish cross-post handoff) ──────────────
    // Owned here — NOT as @State on ProcessResultsOverviewView — because the publish
    // can outlive that view: if Review & Publish was dismissed while Firestore writes
    // were still in flight, the continuation died with the view's state, so deferred
    // eBay/Etsy triggers never fired, web autofill jobs were never built, and drafts
    // kept alive for those jobs were never deleted (github issue #44).

    /// One deferred eBay/Etsy cross-post trigger, captured at publish confirmation.
    /// Stores the title for error messages since the SwiftData Item may be deleted
    /// by the time the trigger runs.
    struct PendingAPITrigger {
        let listingId: String
        let title: String
        let platforms: [String]
    }
    private var pendingAPITriggers: [PendingAPITrigger] = []
    /// Web platforms selected at publish confirmation; jobs are built from these in
    /// runPublishContinuationIfReady once firestoreListingId + Storage paths are final.
    private var pendingWebPlatforms: [String] = []
    private var pendingWebJobItems: [Item] = []
    /// The Post menu's Smart Pricing toggle for the run being published (nil = account
    /// setting). Set by CreateListingView right before `beginPublish`; a draft's own
    /// `mercariSmartPricing` wins over it.
    var pendingMercariSmartPricing: Bool?
    /// Set when the publish task finishes; the continuation (API cross-post triggers, web
    /// autofill jobs) runs once. It used to also wait for the publish confirmation SHEET
    /// to finish dismissing; Publish is a pushed step now (2026-11-20), so there is no
    /// presentation to race.
    private var pendingPublishContinuation = false

    // ── Legacy / Pill visibility ─────────────────────────────────────────────
    @Published var isPillVisible = false
    @Published var isProcessPillVisible = false

    // ── Global Mercari cross-post job (runs headlessly; surfaced via AppTaskQueue's
    // one shared pill — Q1/Q2 — rather than its own pill) ──
    @Published var globalMercariJob: CrossPostJob? = nil
    /// Called by MainView's MercariAutoPosterView onDismiss to advance the queue in the originating view.
    var onMercariJobComplete: (() -> Void)? = nil
    /// One-shot: set true when the AppTaskQueue pill for the active Mercari job is tapped.
    /// Observed by MercariAutoPosterView to expand its full-screen WebView.
    @Published var mercariPillExpandRequested = false
    /// One-shot callback fired when the web autofill queue drains. Set by the flow that
    /// enqueued the jobs (e.g. ProfileView reloads its listings); cleared after firing.
    var onWebQueueDrained: (() -> Void)? = nil

    // ── Web autofill queue (Mercari headless + Facebook visible sheet) ─────────
    /// Owned here (not view @State) so dismissing Review & Publish mid-queue doesn't
    /// strand remaining jobs or leave held drafts undeleted (github issue #45).
    @Published var webAutofillQueue: [CrossPostJob] = []
    /// Facebook requires a visible sheet (unlike Mercari's headless pill). Presented from
    /// MainView, mirroring globalMercariJob, so it isn't torn down with Review & Publish.
    @Published var activeAutofillJob: CrossPostJob? = nil

    // ── Internal tracking ───────────────────────────────────────────────────
    private var activeUploadCount = 0
    private var processTask: Task<Void, Never>?
    private var processingTaskId = UUID()
    private var publishTaskId = UUID()

    // ── Throttled change notifications (perf) ───────────────────────────────
    private var lastChangeNotify: Date = .distantPast
    private var pendingChangeNotify: Task<Void, Never>?
    private let changeNotifyInterval: TimeInterval = 0.15

    /// Shared by uploadProgress/uploadStatuses/processProgress/processStatuses/
    /// processCurrentIndex's setters. Coalesces however many ticks land within the window
    /// into a single objectWillChange, so views like BulkListingOverviewView — which hold
    /// this object just to call its methods, not to display these properties — don't
    /// reconstruct their whole body (and the drafts List inside it) on every single tick.
    private func scheduleThrottledChangeNotify() {
        guard pendingChangeNotify == nil else { return }
        let elapsed = Date().timeIntervalSince(lastChangeNotify)
        let delay = max(0, changeNotifyInterval - elapsed)
        pendingChangeNotify = Task { @MainActor [weak self] in
            if delay > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            guard let self else { return }
            self.lastChangeNotify = Date()
            self.objectWillChange.send()
            self.pendingChangeNotify = nil
        }
    }

    // ── ETA helper ─────────────────────────────────────────────────────────
    var uploadEtaString: String? {
        guard let start = uploadStartTime, uploadProgress > 0.05 else { return nil }
        let elapsed = Date().timeIntervalSince(start)
        let remaining = elapsed * (1 - uploadProgress) / uploadProgress
        if remaining < 60 { return "~\(max(1, Int(remaining)))s" }
        return "~\(Int((remaining / 60).rounded(.up))) min"
    }

    // MARK: – Active Draft Management

    /// Adds a photo to the current active draft, creating one if needed.
    /// Called by camera (after capture) and picker (on photo tap).
    func addPhotoToActiveDraft(assetId: String, imageData: Data?, modelContext: ModelContext) {
        let draft: Item
        if let existingID = activeDraftID,
           let existing = fetchItem(id: existingID, modelContext: modelContext) {
            draft = existing
        } else {
            draft = Item(firestoreListingId: UUID().uuidString)
            modelContext.insert(draft)
            activeDraftID = draft.id
        }

        if let data = imageData {
            // Before the carousel learns about the photo (the append below), so its
            // cell joins this decode instead of reading the bytes back out of SwiftData.
            Item.prewarmThumbnail(itemID: draft.id, assetId: assetId, data: data)
        }
        draft.sourceAssetIdentifiers.append(assetId)
        if let data = imageData {
            draft.setLocalPhoto(data, for: assetId)
        }
        try? modelContext.save()
    }

    /// The draft the camera is building, created empty when there is none. The picker
    /// is pushed keyed by this id (`CameraRoute.picker`), so a brand-new listing and a
    /// reopened draft go through the same screen. An empty draft that is never given a
    /// photo is deleted again in `pickerDidClose`.
    @discardableResult
    func ensureActiveDraft(modelContext: ModelContext) -> UUID {
        if let id = activeDraftID, !deletedDraftIDs.contains(id),
           fetchItem(id: id, modelContext: modelContext) != nil {
            return id
        }
        let draft = Item(firestoreListingId: UUID().uuidString)
        modelContext.insert(draft)
        try? modelContext.save()
        activeDraftID = draft.id
        return draft.id
    }

    /// A picker screen for `draftID` left the navigation path (Back, swipe-back, or a
    /// pop to root). Three cases:
    /// - no photos: the draft was only ever a placeholder — delete it;
    /// - already committed (reopened from the drawer with "+"): the user is done
    ///   editing, so re-upload and re-sync without a second "+" tap;
    /// - never committed, has photos: leave it alone — it stays the active draft and the
    ///   camera keeps adding to it; Proceed or the carousel "+" commits it.
    func pickerDidClose(draftID: UUID, modelContext: ModelContext) {
        guard !deletedDraftIDs.contains(draftID),
              let draft = fetchItem(id: draftID, modelContext: modelContext) else { return }
        if draft.sourceAssetIdentifiers.isEmpty {
            if activeDraftID == draftID { activeDraftID = nil }
            deleteDraftLocallyAndCloud(draft: draft, modelContext: modelContext)
            return
        }
        let paths = draft.firebasePhotoPathsByAsset ?? [:]
        let wasCommitted = sessionDraftIDs.contains(draftID) || !paths.isEmpty
        guard wasCommitted else { return }
        let uploadedAll = draft.sourceAssetIdentifiers.allSatisfy { paths[$0] != nil }
        if !uploadedAll {
            startBackgroundUpload(draft: draft, modelContext: modelContext)
        }
        syncProductData(draft)
    }

    /// Picker tap: adds the photo to the active draft, or removes it if it's already
    /// there. Decided here against the live draft rather than by the caller, so a grid
    /// cell holding an older tap closure (cells skip re-rendering when their own
    /// inputs are unchanged) can never act on stale selection state.
    func togglePhotoInActiveDraft(assetId: String, modelContext: ModelContext) {
        if let id = activeDraftID,
           let draft = fetchItem(id: id, modelContext: modelContext),
           draft.sourceAssetIdentifiers.contains(assetId) {
            removePhotoFromActiveDraft(assetId: assetId, modelContext: modelContext)
        } else {
            addPhotoToActiveDraft(assetId: assetId, imageData: nil, modelContext: modelContext)
        }
    }

    /// Single-row lookup. The active-draft paths run on every photo tap / shutter press,
    /// and used to fetch EVERY Item just to find one by id.
    private func fetchItem(id: UUID, modelContext: ModelContext) -> Item? {
        var descriptor = FetchDescriptor<Item>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first
    }

    /// A photo just removed from the carousel with its "X", kept so the toast's Undo can
    /// put it back exactly where it was. Cleared after `removedPhotoUndoWindow`, on Undo,
    /// or when the toast is swiped away.
    struct RemovedPhoto: Equatable {
        let draftID: UUID
        let assetId: String
        let index: Int
        let data: Data?
        let firebasePhotoPath: String?
    }
    @Published private(set) var removedPhoto: RemovedPhoto?
    private var removedPhotoExpiry: Task<Void, Never>?
    static let removedPhotoUndoWindow: Duration = .seconds(5)

    /// Carousel "X" (2026-10-10, replaces drag-to-trash: the user kept deleting when
    /// meaning to reorder). Removes the photo at once and offers Undo for a few seconds.
    /// A draft left empty stays — the camera keeps adding to it, and `pickerDidClose`
    /// deletes it if the picker is popped with nothing in it.
    func removePhotoFromActiveDraftWithUndo(assetId: String, modelContext: ModelContext) {
        guard let id = activeDraftID,
              let draft = fetchItem(id: id, modelContext: modelContext),
              let index = draft.sourceAssetIdentifiers.firstIndex(of: assetId) else { return }
        // A previous removal still waiting for Undo is now final.
        finalizeRemovedPhoto()
        let removed = draft.removePhoto(assetId: assetId)
        try? modelContext.save()
        removedPhoto = RemovedPhoto(draftID: id, assetId: assetId, index: index, data: removed.data, firebasePhotoPath: removed.firebasePhotoPath)
        removedPhotoExpiry?.cancel()
        removedPhotoExpiry = Task { [weak self] in
            try? await Task.sleep(for: Self.removedPhotoUndoWindow)
            guard !Task.isCancelled else { return }
            await MainActor.run { self?.finalizeRemovedPhoto() }
        }
    }

    func undoRemovePhoto(modelContext: ModelContext) {
        guard let removed = removedPhoto else { return }
        removedPhotoExpiry?.cancel()
        removedPhoto = nil
        guard !deletedDraftIDs.contains(removed.draftID),
              let draft = fetchItem(id: removed.draftID, modelContext: modelContext),
              !draft.sourceAssetIdentifiers.contains(removed.assetId) else { return }
        let position = min(removed.index, draft.sourceAssetIdentifiers.count)
        draft.insertPhoto(assetId: removed.assetId, data: removed.data, at: position, firebasePhotoPath: removed.firebasePhotoPath)
        try? modelContext.save()
    }

    /// Swipe on the toast, or the window ran out: the removal is final. A reopened
    /// committed draft's photo may already be in Storage — best-effort delete.
    func finalizeRemovedPhoto() {
        removedPhotoExpiry?.cancel()
        guard let removed = removedPhoto else { return }
        removedPhoto = nil
        if let path = removed.firebasePhotoPath, let userId = Auth.auth().currentUser?.uid {
            Task {
                do {
                    try await StorageService.shared.deletePhoto(path: path, userId: userId)
                } catch {
                    print("[UploadManager] Failed to delete removed photo at \(path): \(error)")
                }
            }
        }
    }

    /// Removes a photo from the active draft (deselect in picker). No undo: tapping the
    /// grid cell again re-adds it.
    func removePhotoFromActiveDraft(assetId: String, modelContext: ModelContext) {
        guard let id = activeDraftID,
              let draft = fetchItem(id: id, modelContext: modelContext) else { return }
        draft.removePhoto(assetId: assetId)
        if draft.sourceAssetIdentifiers.isEmpty {
            deleteDraftLocallyAndCloud(draft: draft, modelContext: modelContext)
            activeDraftID = nil
        }
        try? modelContext.save()
    }
    
    /// One-time startup sweep for `Item`s left behind by a bug where `publishDrafts` set
    /// `publishedAt` but never flipped `isDraft` to false — so every "show me the drafts"
    /// view (camera carousel, picker grid) kept rendering an already-published listing as
    /// an in-progress draft forever. Safe to call unconditionally on every launch: it only
    /// touches items that are already confirmed published (`publishedAt != nil`) and no
    /// longer tracked by any in-memory cross-post queue (that queue is `@Published` state
    /// on this object, so a fresh launch always starts empty — nothing here races it).
    /// New publishes are unaffected; publishDrafts now sets `isDraft = false` itself.
    func cleanupOrphanedPublishedDrafts(modelContext: ModelContext) {
        // Launch-time only in practice, but never while a queue in THIS process may
        // still be holding these items alive on purpose.
        guard !hasLiveCrossPostWork else { return }
        // Also catches items publishDrafts kept alive (isDraft already false) for a
        // web cross-post queue that then died with the process — those jobs are replayed
        // from CrossPostRunStore using Storage paths, so the local copy is not needed.
        let orphaned = (try? modelContext.fetch(FetchDescriptor<Item>()))?
            .filter { $0.publishedAt != nil } ?? []
        guard !orphaned.isEmpty else { return }
        print("[UploadManager] Cleaning up \(orphaned.count) orphaned published draft(s) from a previous launch")
        for item in orphaned {
            Item.deletedIDs.insert(item.id)
            item.sourceAssetIdentifiers = []
            item.discardLocalPhotos()
            modelContext.delete(item)
        }
        try? modelContext.save()
    }

    /// Launch sweep for the move of local photo bytes out of SwiftData into per-photo
    /// files (see DraftPhotoStore.swift). Migrates any draft still carrying the legacy
    /// `photosData` array — a one-time cost per draft, a cheap no-op check afterwards —
    /// then removes photo folders whose draft no longer exists. Run after
    /// `cleanupOrphanedPublishedDrafts` so the items it deletes are swept too.
    func migrateDraftPhotoStorage(modelContext: ModelContext) {
        // A failed fetch must not reach the orphan sweep: an empty "live" set would
        // delete every draft's photos.
        guard let items = try? modelContext.fetch(FetchDescriptor<Item>()) else { return }
        var migrated = 0
        for item in items where !Item.deletedIDs.contains(item.id) {
            if item.migrateLegacyPhotosIfNeeded() { migrated += 1 }
        }
        if migrated > 0 {
            print("[UploadManager] Moved local photos of \(migrated) draft(s) out of SwiftData into files")
            try? modelContext.save()
        }
        let live = Set(items.filter { !Item.deletedIDs.contains($0.id) }.map(\.id))
        let swept = DraftPhotoStore.sweepOrphans(keeping: live.union(DraftPhotoEdit.openCopyIDs))
        if swept > 0 {
            print("[UploadManager] Removed \(swept) orphaned draft photo folder(s)")
        }
    }

    /// One-time launch pass (2026-11-28, user: "remove all the AI generated tags"): drop
    /// the AI's tags from local drafts so the next sync can't write them back to
    /// products/{id}. Same rule as functions/scripts/remove_ai_tags.js: the AI always
    /// wrote lowercase, so an all-lowercase tag is the AI's; anything with a capital
    /// letter the seller typed. Runs once per install.
    func removeLegacyAITags(modelContext: ModelContext) {
        let key = "removedLegacyAITags.2026-11-28"
        guard !UserDefaults.standard.bool(forKey: key),
              let items = try? modelContext.fetch(FetchDescriptor<Item>()) else { return }
        var changed = 0
        for item in items where !Item.deletedIDs.contains(item.id) {
            let kept = Item.tagsWithoutLegacyAI(item.tags)
            if kept != item.tags { item.tags = kept; changed += 1 }
        }
        if changed > 0 { try? modelContext.save() }
        UserDefaults.standard.set(true, forKey: key)
        print("[UploadManager] Removed AI tags from \(changed) local draft(s)")
    }

    /// Finds items where `pendingPublish == true` but `publishedAt == nil` — these were
    /// mid-publish when the app died, or whose Firestore write failed last session.
    /// Populates `failedPublishDrafts` for the modal alert shown on sell-tab entry.
    func sweepFailedPublishDrafts(modelContext: ModelContext) {
        let all = (try? modelContext.fetch(FetchDescriptor<Item>())) ?? []
        failedPublishDrafts = all.filter { $0.isDraft && $0.pendingPublish && $0.publishedAt == nil }
        if !failedPublishDrafts.isEmpty {
            print("[UploadManager] Found \(failedPublishDrafts.count) failed-to-publish draft(s) from a previous session")
        }
    }

    /// Re-runs publish for items whose `publishStatuses[id] == .failed` (in-session retry)
    /// or for items passed explicitly (cross-session retry from the sell-tab alert).
    func retryFailedPublish(drafts: [Item], modelContext: ModelContext) {
        guard !drafts.isEmpty else { return }
        print("[UploadManager] Retrying publish for \(drafts.count) failed item(s)")
        for draft in drafts {
            publishStatuses[draft.id] = .pending
            // Ensure pendingPublish is set in case this is a cross-session retry
            draft.pendingPublish = true
        }
        try? modelContext.save()
        publishDrafts(drafts: drafts, modelContext: modelContext) { [weak self] in
            self?.pendingPublishContinuation = true
            self?.runPublishContinuationIfReady(modelContext: modelContext)
        }
    }

    /// Deletes a draft from the local database, Firestore, and deletes uploaded images from Storage.
    /// Only ever safe to call on an item that hasn't been published — see the guard below.
    func deleteDraftLocallyAndCloud(draft: Item, modelContext: ModelContext) {
        // CRITICAL: never let a draft-discard action touch a listing that's already live.
        // draft.firestoreListingId is the SAME id as the published Firestore document, and
        // Firestore rules only check ownership on delete (not status) — nothing server-side
        // stops this from hard-deleting a real, active listing (+ its Storage photos) while
        // leaving it posted on eBay/Mercari untouched. This function is meant for discarding
        // an unpublished draft; once publishDrafts sets publishedAt, this item is a live
        // listing masquerading as a leftover local draft (kept alive so a queued cross-post
        // job can read its photos) and must be left alone — checkAndStartNextWebJob() owns
        // cleaning it up once the cross-post queue drains. Deleting a real listing has to go
        // through ProfileView.deleteListing, which also tears down cross-posted platforms.
        guard draft.publishedAt == nil else {
            print("[UploadManager] Refusing to delete \(draft.id) — already published at \(draft.publishedAt!). It's cleaned up automatically once cross-posting finishes.")
            return
        }
        let listingId = draft.firestoreListingId
        let userId = Auth.auth().currentUser?.uid
        cleanupError = nil
        removeLocalCopy(draft: draft, modelContext: modelContext)

        guard userId != nil else { return }

        // Perform background cleanups if uploaded. deleteListing itself deletes Storage
        // photos first, then the Firestore document — so a failed Storage cleanup leaves
        // the document in place as a retry marker instead of orphaning the photos for good.
        if let listingId = listingId, let userId {
            Task { [weak self] in
                print("[UploadManager] Cleaning up Cloud files for discarded draft \(listingId)")
                do {
                    // Storage only: an unpublished draft has no listings/{id}, and its
                    // products/{id} is kept on purpose (see removeLocalCopy).
                    try await StorageService.shared.deleteListingImages(userId: userId, listingId: listingId)
                } catch {
                    // Verbose on purpose (2026-09-29): TestFlight reported a "Delete
                    // Failed" alert with no way to see which step actually threw or why —
                    // StorageService/ListingRepository now log each step, this is the
                    // final rollup with the full NSError so the next occurrence's device
                    // console has enough to root-cause instead of just "some error".
                    let nsError = error as NSError
                    print("""
                    [UploadManager] ⚠️ Cleanup failed for \(listingId):
                      domain: \(nsError.domain)
                      code: \(nsError.code)
                      localizedDescription: \(nsError.localizedDescription)
                      userInfo: \(nsError.userInfo)
                    """)
                    self?.cleanupError = "Couldn't fully delete this draft's photos. It may still be using storage — please try deleting it again."
                }
            }
        }
    }

    /// Removes a draft from this phone only: Firestore and Storage are untouched. Swipe on
    /// a downloaded PC draft (user, 2026-11-26) — the draft is still on the PC and comes
    /// back as a cloud row. Same published-listing guard as `deleteDraftLocallyAndCloud`.
    func removeLocalCopy(draft: Item, modelContext: ModelContext) {
        guard draft.publishedAt == nil else { return }
        // Mark immediately (synchronously) so any in-flight background upload/recognition
        // Task for this draft (which may be suspended mid-`await` right now) bails out on
        // its next check instead of touching the model after it's deleted below, and so
        // list views can exclude it from their next render.
        deletedDraftIDs.insert(draft.id)
        Item.deletedIDs.insert(draft.id)

        // Wipe the photo data on the object itself WHILE it's still fully valid — i.e.
        // before it's actually deleted from the context below. SwiftData's @Model macro
        // backs property access with Swift's Observation framework, so this mutation is
        // picked up synchronously by any view reading these properties. That matters
        // because tracking "this draft is deleted" in an external set (Item.deletedIDs,
        // above) turned out not to be sufficient on its own: a SwiftUI row can still hold
        // a stale reference to this exact object (e.g. mid removal-animation) and re-read
        // ITS properties directly, bypassing any lookup keyed by `id` — and once an object
        // is truly detached from its context, EVERY property on it becomes unreadable, not
        // just the externally-stored photosData that was actually crashing (confirmed by
        // even `id` itself faulting once detached). Clearing sourceAssetIdentifiers here
        // means every current photo-rendering call site — which all gate on
        // sourceAssetIdentifiers being non-empty before ever calling image(for:) — simply
        // has nothing to iterate, so photosData is never touched again for this object,
        // regardless of whether some other reference to it is still floating around a view.
        draft.sourceAssetIdentifiers = []
        draft.discardLocalPhotos()

        // Defer the actual SwiftData delete + save by one run loop tick — belt-and-braces
        // on top of the clearing above, so nothing else races the removal animation either.
        DispatchQueue.main.async { [weak modelContext] in
            guard let modelContext else { return }
            modelContext.delete(draft)
            try? modelContext.save()
        }
    }

    // MARK: - Swipe-delete a draft, with Undo

    /// A draft swiped away on the Drafts screen (user, 2026-11-26). Nothing is deleted
    /// until the Undo window ends: the row is only hidden, so Undo is just unhiding.
    /// - `cloudPC`: a PC draft not on this phone → deleted from the cloud (PC + phones).
    /// - `phone`: a phone draft → the local copy, plus products/{id} and its photos when
    ///   it was ever uploaded (`firestoreListingId` set).
    struct PendingDraftDelete: Equatable {
        enum Target: Equatable {
            case cloudPC(productId: String)
            case phone(draftID: UUID)
        }
        let target: Target
        let title: String
    }
    @Published private(set) var pendingDraftDelete: PendingDraftDelete?
    /// Cloud rows to leave out of the Drafts list: waiting for Undo, or already deleted.
    @Published private(set) var hiddenCloudDraftIDs: Set<String> = []
    /// Local drafts waiting for Undo.
    @Published private(set) var hiddenDraftIDs: Set<UUID> = []
    private var pendingDraftDeleteTask: Task<Void, Never>?

    func deleteCloudDraftWithUndo(productId: String, title: String, modelContext: ModelContext) {
        startPendingDelete(PendingDraftDelete(target: .cloudPC(productId: productId), title: title), modelContext: modelContext)
    }

    func deletePhoneDraftWithUndo(draft: Item, modelContext: ModelContext) {
        guard draft.publishedAt == nil else { return }
        startPendingDelete(PendingDraftDelete(target: .phone(draftID: draft.id), title: draft.userEditedTitle ?? draft.aiSuggestedTitle ?? ""), modelContext: modelContext)
    }

    private func startPendingDelete(_ pending: PendingDraftDelete, modelContext: ModelContext) {
        // A previous delete still waiting for Undo is now final.
        commitPendingDraftDelete(modelContext: modelContext)
        switch pending.target {
        case .cloudPC(let productId): hiddenCloudDraftIDs.insert(productId)
        case .phone(let draftID): hiddenDraftIDs.insert(draftID)
        }
        pendingDraftDelete = pending
        pendingDraftDeleteTask = Task { [weak self] in
            try? await Task.sleep(for: Self.removedPhotoUndoWindow)
            guard !Task.isCancelled else { return }
            self?.commitPendingDraftDelete(modelContext: modelContext)
        }
    }

    func undoDraftDelete() {
        pendingDraftDeleteTask?.cancel()
        guard let pending = pendingDraftDelete else { return }
        pendingDraftDelete = nil
        switch pending.target {
        case .cloudPC(let productId): hiddenCloudDraftIDs.remove(productId)
        case .phone(let draftID): hiddenDraftIDs.remove(draftID)
        }
    }

    func commitPendingDraftDelete(modelContext: ModelContext) {
        pendingDraftDeleteTask?.cancel()
        guard let pending = pendingDraftDelete else { return }
        pendingDraftDelete = nil
        switch pending.target {
        case .cloudPC(let productId):
            // A photo-less local copy left by an old download goes too.
            let copies = (try? modelContext.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.firestoreListingId == productId }))) ?? []
            for copy in copies { removeLocalCopy(draft: copy, modelContext: modelContext) }
            deleteProductAndPhotos(productId: productId, title: pending.title) { [weak self] in
                self?.hiddenCloudDraftIDs.remove(productId)
            }
        case .phone(let draftID):
            hiddenDraftIDs.remove(draftID)
            guard let draft = fetchItem(id: draftID, modelContext: modelContext),
                  draft.publishedAt == nil, !draft.pendingPublish else { return }
            let productId = draft.firestoreListingId
            removeLocalCopy(draft: draft, modelContext: modelContext)
            // Ever uploaded → the cloud copy goes too. On failure the web keeps it and the
            // alert says so.
            if let productId {
                deleteProductAndPhotos(productId: productId, title: pending.title, onFailure: nil)
            }
        }
    }

    /// Deletes `products/{id}` (what the web and every phone list), then best-effort the
    /// photos this app uploaded under users/{uid}/{id} and any legacy listings/{id}.
    private func deleteProductAndPhotos(productId: String, title: String, onFailure: (() -> Void)?) {
        Task { [weak self] in
            do {
                // The server deletes products/{id} and any legacy listings/{id} together.
                try await callCloudFunction("deleteProductEverywhere", ["productId": productId])
            } catch {
                print("[UploadManager] Deleting draft \(productId) from the cloud failed: \(error)")
                onFailure?()
                let name = title.isEmpty ? "this draft" : "\"\(title)\""
                self?.cleanupError = "Couldn't delete \(name) from the cloud. Check your connection and try again."
                return
            }
            await ListingRepository.shared.deleteListingPhotos(id: productId)
        }
    }

    /// Commits the active draft: starts background upload, resets activeDraftID.
    /// "Starting a new stack" in either view calls this.
    func commitActiveDraft(modelContext: ModelContext) {
        guard let id = activeDraftID,
              let draft = fetchItem(id: id, modelContext: modelContext),
              !draft.sourceAssetIdentifiers.isEmpty else {
            activeDraftID = nil
            return
        }
        // A draft reopened from history ("+" add-photos flow) is already in the session
        // set — appending again would make the discard path delete it twice.
        if !sessionDraftIDs.contains(draft.id) {
            sessionDraftIDs.append(draft.id)
        }
        startBackgroundUpload(draft: draft, modelContext: modelContext)
        runLocalRecognition(draft: draft, modelContext: modelContext)
        activeDraftID = nil
        try? modelContext.save()
        // Creates the shared products/{id} doc the moment a real draft exists (first
        // photo committed) rather than waiting for the user to type a title — so it's
        // visible cross-platform as early as possible. images/isDraft/userId land here;
        // startBackgroundUpload's own completion re-syncs once photo paths finish
        // uploading, since they aren't known yet at this exact point.
        syncProductData(draft)
    }

    // MARK: – Phase 1: Background Photo Upload

    /// Called immediately when the user adds a draft. Uploads photos to Storage
    /// using the pre-generated listing ID — no Firestore round-trip needed.
    func startBackgroundUpload(draft: Item, modelContext: ModelContext) {
        print("[UploadManager] startBackgroundUpload called for draft \(draft.id) with \(draft.sourceAssetIdentifiers.count) photos")

        guard let userId = Auth.auth().currentUser?.uid else {
            print("[UploadManager] ERROR: No authenticated user")
            return
        }
        guard !draft.sourceAssetIdentifiers.isEmpty else {
            print("[UploadManager] ERROR: No photos for draft \(draft.id)")
            return
        }

        // Listing ID must be set at draft creation time. If somehow missing, generate one now.
        if draft.firestoreListingId == nil {
            draft.firestoreListingId = UUID().uuidString
            try? modelContext.save()
        }
        let listingId = draft.firestoreListingId!

        if !isUploadingPhotos {
            isUploadingPhotos = true
            uploadStartTime = Date()
            uploadProgress = 0
        }
        activeUploadCount += 1
        uploadStatuses[draft.id] = .pending

        // At most `maxConcurrentUploads` drafts upload at once. Each running upload holds
        // its draft's decoded photos in memory, and a list import can commit 100+ drafts
        // in a couple of minutes — unbounded, that was hundreds of images in memory at
        // once. Anything still waiting when the user publishes is uploaded inline by
        // publishDrafts, so a queued upload never blocks a listing.
        if runningUploadTasks >= maxConcurrentUploads {
            uploadWaitlist.append(PendingUpload(draftID: draft.id, draft: draft, modelContext: modelContext, userId: userId, listingId: listingId))
            return
        }
        runUpload(draft: draft, modelContext: modelContext, userId: userId, listingId: listingId)
    }

    private struct PendingUpload {
        /// Captured up front: a deleted SwiftData object can't even be asked for its id.
        let draftID: UUID
        let draft: Item
        let modelContext: ModelContext
        let userId: String
        let listingId: String
    }
    private var uploadWaitlist: [PendingUpload] = []
    private var runningUploadTasks = 0
    private let maxConcurrentUploads = 4

    /// Bookkeeping for an upload that ended — finished, failed, or abandoned because the
    /// draft was deleted. Always runs (the deleted-mid-upload exits used to return without
    /// it, leaving `isUploadingPhotos` stuck true and Publish disabled), then starts the
    /// next waiting upload.
    private func uploadDidEnd() {
        runningUploadTasks -= 1
        activeUploadCount -= 1
        if activeUploadCount <= 0 {
            activeUploadCount = 0
            isUploadingPhotos = false
        }
        while runningUploadTasks < maxConcurrentUploads, !uploadWaitlist.isEmpty {
            let next = uploadWaitlist.removeFirst()
            let gone = deletedDraftIDs.contains(next.draftID) || Item.deletedIDs.contains(next.draftID)
            // Published while waiting: publishDrafts already uploaded its photos inline.
            // (Checked second — a deleted item's properties must not be read.)
            if gone || next.draft.orderedFirebasePhotoPaths.count >= next.draft.sourceAssetIdentifiers.count {
                // Never started, so only the pending count unwinds.
                uploadStatuses[next.draftID] = gone ? nil : .done
                activeUploadCount -= 1
                if activeUploadCount <= 0 {
                    activeUploadCount = 0
                    isUploadingPhotos = false
                }
                continue
            }
            runUpload(draft: next.draft, modelContext: next.modelContext, userId: next.userId, listingId: next.listingId)
        }
    }

    private func runUpload(draft: Item, modelContext: ModelContext, userId: String, listingId: String) {
        runningUploadTasks += 1
        let draftID = draft.id
        let assetIdentifiers = draft.sourceAssetIdentifiers
        Task {
            defer { uploadDidEnd() }
            uploadStatuses[draftID] = .uploading(0)

            print("[UploadManager] Fetching \(assetIdentifiers.count) images for \(draftID)...")
            // Paired with assetId (not a bare [UIImage]) so a fetch failure partway through
            // doesn't shift later images out of sync with the assetId they belong to.
            var images: [(assetId: String, image: UIImage)] = []
            // Snapshot the draft's local photo bytes up front, before any suspension
            // point — the draft can be deleted mid-upload.
            let localPhotos = deletedDraftIDs.contains(draftID) ? [:] : draft.localPhotoDataByAsset()
            for assetId in assetIdentifiers {
                guard !deletedDraftIDs.contains(draftID) else {
                    print("[UploadManager] Draft \(draftID) deleted mid-upload — aborting")
                    return
                }
                if let data = localPhotos[assetId], let img = UIImage(data: data) {
                    images.append((assetId, img))
                } else if let img = await PhotoAsset(identifier: assetId).fullResolutionImage() {
                    images.append((assetId, img))
                } else {
                    print("[UploadManager] WARNING: Could not fetch image for asset \(assetId)")
                }
            }
            guard !deletedDraftIDs.contains(draftID) else {
                print("[UploadManager] Draft \(draftID) deleted mid-upload — aborting before network upload")
                return
            }
            print("[UploadManager] Fetched \(images.count)/\(assetIdentifiers.count) images")

            var photoPathsByAsset: [String: String] = [:]
            for (imgIdx, entry) in images.enumerated() {
                var success = false
                var attempts = 0
                let maxAttempts = 5
                var delaySeconds = 2.0

                while !success && attempts < maxAttempts && !Task.isCancelled {
                    attempts += 1
                    do {
                        print("[UploadManager] Uploading image \(imgIdx+1)/\(images.count) for \(draftID) (attempt \(attempts))...")
                        let path = try await StorageService.shared.uploadListingImage(
                            image: entry.image, index: imgIdx, userId: userId, listingId: listingId
                        )
                        photoPathsByAsset[entry.assetId] = path
                        // draftID, never draft.id: past the awaits above the draft may have
                        // been deleted, and a detached SwiftData object faults on any read.
                        uploadStatuses[draftID] = .uploading(Double(imgIdx + 1) / Double(images.count))
                        recalcUploadProgress()
                        success = true
                    } catch {
                        print("[UploadManager] Upload error for \(draftID) index \(imgIdx) (attempt \(attempts)): \(error)")
                        if attempts < maxAttempts {
                            print("[UploadManager] Retrying in \(delaySeconds) seconds...")
                            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
                            delaySeconds *= 2.0 // Exponential backoff
                        }
                    }
                }
            }

            let failed = photoPathsByAsset.count < images.count
            if !deletedDraftIDs.contains(draftID) {
                draft.firebasePhotoPathsByAsset = photoPathsByAsset
                try? modelContext.save()
                print("[UploadManager] Upload complete for \(draftID): \(photoPathsByAsset.count) paths saved")
                syncProductData(draft)
            } else {
                print("[UploadManager] Draft \(draftID) deleted mid-upload — discarding \(photoPathsByAsset.count) uploaded paths")
            }
            uploadStatuses[draftID] = failed ? .failed : .done
        }
    }

    private func recalcUploadProgress() {
        let statuses = uploadStatuses.values
        guard !statuses.isEmpty else { uploadProgress = 0; return }
        var sum: Double = 0
        for s in statuses {
            switch s {
            case .done: sum += 1.0
            case .uploading(let p): sum += p
            default: break
            }
        }
        uploadProgress = sum / Double(statuses.count)
    }

    func areAllUploadsFinished() -> Bool {
        guard !uploadStatuses.isEmpty else { return true }
        return !isUploadingPhotos
    }

    // MARK: – Phase 2: AI Processing

    /// Runs Gemini on each draft. Skips drafts that have already been processed
    /// (processedAt is set) with an unchanged photo set (processedPhotoIDs), so
    /// re-tapping "Process" never re-bills the AI unless photos were added/removed.
    func processDrafts(drafts: [Item], modelContext: ModelContext) {
        guard !drafts.isEmpty else { return }

        processTask?.cancel()
        isProcessing = true
        isProcessPillVisible = true
        processProgress = 0
        processCurrentIndex = 0
        processTotalCount = drafts.count
        // A previous run's "Ready to review" row gives way to this run's.
        AppTaskQueue.shared.complete(id: processingTaskId)
        processingTaskId = UUID()
        AppTaskQueue.shared.begin(
            id: processingTaskId,
            label: "Processing with AI",
            detail: "0 of \(drafts.count)",
            progress: 0,
            accentColor: Color(red: 0.1, green: 0, blue: 0.35),
            onTap: { SellRouter.shared.openProcessing() }
        )
        processStatuses = [:]
        processedItemIDs = []
        processingFailedIDs = []
        processingFailureReason = nil
        processQueuedIDs = drafts.map { $0.id }

        for draft in drafts { processStatuses[draft.id] = .pending }

        processTask = Task {
            for (index, draft) in drafts.enumerated() {
                guard !Task.isCancelled else { break }

                processCurrentIndex = index + 1
                AppTaskQueue.shared.update(
                    id: processingTaskId,
                    detail: "\(index + 1) of \(processTotalCount)"
                )

                // Skip Gemini if this draft was already processed in a prior run AND its
                // photo set is unchanged — see DraftAIProcessingPolicy.shouldSkip for the
                // exact semantics (set comparison, nil-snapshot handling).
                let skipAI = DraftAIProcessingPolicy.shouldSkip(
                    processedAt: draft.processedAt,
                    processedPhotoIDs: draft.processedPhotoIDs,
                    currentPhotoIDs: draft.sourceAssetIdentifiers,
                    skipRequested: draft.skipAIProcessing == true,
                    isComplete: DraftAIProcessingPolicy.missingFields(for: draft).isEmpty
                )
                if draft.processedAt != nil && !skipAI {
                    print("[UploadManager] Re-processing \(draft.id) — photos changed since last AI run")
                }
                if skipAI {
                    print("[UploadManager] Skipping Gemini for \(draft.id) — already processed")
                    processedItemIDs.append(draft.id)
                    processStatuses[draft.id] = .done
                    processProgress = Double(index + 1) / Double(processTotalCount)
                    AppTaskQueue.shared.update(id: processingTaskId, progress: processProgress)
                    await MainActor.run { try? modelContext.save() }
                    continue
                }

                processStatuses[draft.id] = .uploading(0)  // Identifying...

                var images: [UIImage] = []
                for assetId in draft.sourceAssetIdentifiers {
                    if let img = draft.image(for: assetId) {
                        images.append(img)
                    } else if let img = await PhotoAsset(identifier: assetId).fullResolutionImage() {
                        images.append(img)
                    }
                }

                processStatuses[draft.id] = .uploading(0.35)  // Analyzing with AI...

                do {
                    // Any non-empty userEditedTitle is a deliberate user signal now: vision
                    // output is never prefilled into the field (it's an explicit-accept chip),
                    // so the old `!= visionTitle` exclusion — which guarded against the prefill
                    // leaking through as a fake user title — no longer applies. An unaccepted
                    // vision suggestion simply leaves the title empty here (no hint sent).
                    let hasUserTitle = draft.userEditedTitle != nil && !draft.userEditedTitle!.isEmpty
                    let hasUserDesc = draft.userEditedDescription != nil && !draft.userEditedDescription!.isEmpty

                    print("[UploadManager] Running Gemini for draft \(draft.id)...")
                    let gemini = try await GeminiService.shared.identifyItem(
                        images: Array(images.prefix(3)),
                        userTitle: hasUserTitle ? draft.userEditedTitle : nil,
                        userPrice: draft.userEditedPrice,
                        userDescription: draft.userEditedDescription
                    )
                    print("[UploadManager] Gemini success for \(draft.id): \(gemini.name ?? "Untitled")")
                    processStatuses[draft.id] = .uploading(0.7)  // Generating description...

                    // Snapshot the user's pre-AI text now that Gemini has actually succeeded and
                    // is about to overwrite it — taking this snapshot before the (possibly-throwing)
                    // call above left originalUser*BeforeAI set (and the Undo button showing) even
                    // when Gemini failed and nothing was ever overwritten, since the catch block
                    // below never rolled it back (found 2026-09-15, alongside the Gemini outage
                    // that made it obvious: every draft showed an Undo with no AI edit to undo).
                    if hasUserTitle {
                        draft.originalUserTitleBeforeAI = draft.userEditedTitle
                    }
                    if hasUserDesc {
                        draft.originalUserDescriptionBeforeAI = draft.userEditedDescription
                    }

                    // Use Gemini's shortTitle (≤80 chars) as the primary listing title —
                    // it already incorporates the user's title hints from the prompt.
                    // Fall back to name if shortTitle wasn't returned.
                    let primaryTitle = (gemini.shortTitle?.isEmpty == false) ? gemini.shortTitle : gemini.name
                    // ALWAYS keep the raw AI output in aiSuggestedTitle, even when it also
                    // replaces the user's title below — before this, the user-title path
                    // overwrote userEditedTitle in place and the AI's output became
                    // unrecoverable, making "AI vs. final" tracking impossible (spec T2).
                    draft.aiSuggestedTitle = primaryTitle
                    if hasUserTitle {
                        draft.userEditedTitle = primaryTitle
                    } else {
                        draft.userEditedTitle = nil
                    }

                    // Condition from AI if user hasn't set one
                    if draft.condition == nil {
                        draft.condition = gemini.condition
                    }

                    if draft.aiSuggestedPrice == nil { draft.aiSuggestedPrice = gemini.suggestedPrice }

                    // Raw AI description always recorded (same T2 rationale as the title);
                    // the merge below only decides what the user-facing field shows.
                    draft.aiSuggestedDescription = gemini.description

                    // Description merging
                    if hasUserDesc, let userDesc = draft.userEditedDescription, !userDesc.isEmpty, let geminiDesc = gemini.description, !geminiDesc.isEmpty {
                        let cleanString: (String) -> String = { s in
                            s.lowercased().filter { $0.isLetter || $0.isNumber }
                        }
                        let cu = cleanString(userDesc)
                        let cg = cleanString(geminiDesc)
                        if cg.contains(cu) {
                            draft.userEditedDescription = geminiDesc
                        } else {
                            draft.userEditedDescription = "\(userDesc)\n\n\(geminiDesc)"
                        }
                    } else if !hasUserDesc {
                        // No user description: clear so the AI suggestion shows via fallback.
                        // (hasUserDesc + empty Gemini description keeps the user's text —
                        // the old unconditional nil here silently wiped it.)
                        draft.userEditedDescription = nil
                    }

                    // Which model/prompt produced this output — stamped by the Cloud
                    // Function; captured on the draft so publishing days later still
                    // records the model that actually wrote the text.
                    draft.aiModel = gemini.aiModel
                    draft.aiPromptVersion = gemini.promptVersion

                    draft.weightLbs = draft.weightLbs ?? gemini.weightLbs
                    draft.lengthIn  = draft.lengthIn  ?? gemini.lengthIn
                    draft.widthIn   = draft.widthIn   ?? gemini.widthIn
                    draft.heightIn  = draft.heightIn  ?? gemini.heightIn
                    draft.aiSuggestedCategory = draft.aiSuggestedCategory ?? gemini.category
                    draft.aiSuggestedBrand = draft.aiSuggestedBrand ?? gemini.brand
                    draft.processedAt = Date()
                    draft.processedPhotoIDs = draft.sourceAssetIdentifiers
                    processedItemIDs.append(draft.id)
                    processStatuses[draft.id] = .done
                } catch {
                    print("[UploadManager] Gemini error for \(draft.id): \(error)")
                    processingFailedIDs.insert(draft.id)
                    if processingFailureReason == nil {
                        processingFailureReason = Self.processingFailureReason(for: error)
                    }
                    processStatuses[draft.id] = .failed
                }

                processProgress = Double(index + 1) / Double(processTotalCount)
                AppTaskQueue.shared.update(id: processingTaskId, progress: processProgress)
                await MainActor.run { try? modelContext.save() }
            }

            isProcessing = false
            isProcessPillVisible = false
            // Nothing pops up when processing ends (2026-11-20): the task row turns into
            // "Ready to review" until Review is opened, from the row, from Processing's
            // Continue, or by the Sell tab resuming there.
            let ready = processedItemIDs.count + processingFailedIDs.count
            AppTaskQueue.shared.update(
                id: processingTaskId,
                label: "Ready to review",
                detail: "\(ready) draft\(ready == 1 ? "" : "s")",
                progress: 1,
                onTap: { SellRouter.shared.openReview() }
            )
        }
    }

    /// Review is on screen: the "Ready to review" task row has done its job.
    func reviewDidAppear() {
        guard !isProcessing else { return }
        AppTaskQueue.shared.complete(id: processingTaskId)
    }

    /// The drafts overview's "Skip AI" action: marks drafts that already have everything
    /// listing needs (title, description, price, shipping weight and box size, category)
    /// as ready, so Process passes them straight to Review & Publish without a Gemini
    /// call. Drafts missing any of it are left alone and processed normally — one
    /// enrichment path, nothing half-filled. Returns how many were marked, how many
    /// were not, and what the incomplete ones lack (deduplicated, in a stable order).
    struct SkipAIResult {
        let marked: Int
        let incomplete: Int
        let missing: [String]
    }

    @discardableResult
    func skipAIProcessing(for drafts: [Item], modelContext: ModelContext) -> SkipAIResult {
        var marked = 0
        var incomplete = 0
        var missing: [String] = []
        for draft in drafts {
            let lacks = DraftAIProcessingPolicy.missingFields(for: draft)
            guard lacks.isEmpty else {
                incomplete += 1
                for field in lacks where !missing.contains(field) { missing.append(field) }
                continue
            }
            draft.skipAIProcessing = true
            draft.processedAt = draft.processedAt ?? Date()
            draft.processedPhotoIDs = draft.sourceAssetIdentifiers
            marked += 1
        }
        try? modelContext.save()
        return SkipAIResult(marked: marked, incomplete: incomplete, missing: missing)
    }

    /// Syncs a draft's fields into the shared `products/{id}` doc — see
    /// `ProductRepository` for why this is a distinct collection from `listings`.
    /// Fire-and-forget — failures are logged but not surfaced. Safe to call the moment
    /// a draft exists (first photo committed); creates the doc if it doesn't exist yet.
    func syncProductData(_ draft: Item) {
        guard !Item.deletedIDs.contains(draft.id) else { return }
        Task { await syncProductDataAwaiting(draft) }
    }

    // ── Draft Edit save → productUpdate (One Edit screen step 2, 2026-12-10) ──────
    // A draft is products/{id} with isDraft true, so its Edit screen saves through the
    // same `productUpdate` call as a live listing (and the web). The local `Item` is
    // the phone's copy (offline, photos not uploaded yet) and is written first.
    // A callable has no offline queue (a Firestore write did), so a save that can't
    // reach the server is kept and resent on the next launch / return to the app.

    private static let pendingDraftSavesKey = "pendingDraftProductSaves"

    /// productId → JSON of the patch. A newer save for the same draft replaces the older.
    private var pendingDraftSaves: [String: Data] {
        get { (UserDefaults.standard.dictionary(forKey: Self.pendingDraftSavesKey) as? [String: Data]) ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Self.pendingDraftSavesKey) }
    }

    /// Draft Edit's Save, after the form and photos are applied to `draft`. Fire-and-forget:
    /// the draft has nothing live to push to, so there is no result to show.
    /// `variations`: Manage Variations' staged copy of products/{id}. In order: the product
    /// save, variation photos onto the phone's draft, new photos up, removed ones deleted.
    func saveDraftEdits(_ draft: Item, variations: StagedProductEdit?, photosChanged: Bool,
                        removedPhotoPaths: [String], modelContext: ModelContext) {
        guard !Item.deletedIDs.contains(draft.id) else { return }
        draft.updatedAt = Date()
        let staged = variations?.changedFields ?? [:]
        let patch = staged.merging(ProductRepository.draftEditPatch(from: draft)) { _, form in form }
        if let variations, let uid = Auth.auth().currentUser?.uid {
            variations.discardUnused(keeping: Set((variations.staged["images"] as? [String]) ?? []), userId: uid)
        }
        Task {
            if let productId = draft.firestoreListingId {
                await sendDraftSave(productId: productId, patch: patch, draft: draft, variations: staged)
            }
            guard !Item.deletedIDs.contains(draft.id) else { return }
            if let variations, let images = staged["images"] as? [String] {
                await takeVariationPhotos(into: draft, before: (variations.original["images"] as? [String]) ?? [], after: images)
                guard !Item.deletedIDs.contains(draft.id) else { return }
                try? modelContext.save()
            }
            guard photosChanged else { return }
            startBackgroundUpload(draft: draft, modelContext: modelContext)
            await syncProductDataAwaiting(draft)
            guard let uid = Auth.auth().currentUser?.uid else { return }
            for path in removedPhotoPaths { try? await StorageService.shared.deletePhoto(path: path, userId: uid) }
        }
    }

    /// Photos added or deleted in Manage Variations, on the phone's copy of the draft too:
    /// its next sync writes the whole photo list.
    private func takeVariationPhotos(into draft: Item, before: [String], after: [String]) async {
        let gone = Set(before).subtracting(after)
        for (assetId, path) in draft.firebasePhotoPathsByAsset ?? [:]
        where gone.contains(StorageService.shared.publicURL(forPath: path)) {
            draft.removePhoto(assetId: assetId)
        }
        let known = Set(before)
        await pullNewPhotos(draft, remoteImages: after.filter { !known.contains($0) })
    }

    /// Resends saves that couldn't reach the server. Called when the app becomes active.
    func retryPendingDraftSaves() async {
        for (productId, json) in pendingDraftSaves {
            guard let patch = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else {
                pendingDraftSaves[productId] = nil
                continue
            }
            await sendDraftSave(productId: productId, patch: patch, draft: nil, variations: [:])
        }
    }

    private func sendDraftSave(productId: String, patch: [String: Any], draft: Item?, variations: [String: Any]) async {
        do {
            _ = try await ProductOps.update(productId: productId, fields: patch)
            pendingDraftSaves[productId] = nil
        } catch {
            switch DraftSaveFailure(error) {
            case .noProductYet, .refused:
                // No products/{id} yet (first sync never landed), or the server refused
                // the patch: write the whole draft directly as before, so the edit is
                // never lost. Only possible while the draft is on this phone.
                pendingDraftSaves[productId] = nil
                if let draft {
                    await syncProductDataAwaiting(draft)
                    if !variations.isEmpty { try? await ProductRepository.shared.syncProduct(productId: productId, data: variations) }
                }
                print("[UploadManager] draft save via productUpdate fell back to a direct write for \(productId): \(error)")
            case .retryLater:
                // JSONSerialization traps on a non-JSON value (a stored Timestamp).
                if JSONSerialization.isValidJSONObject(patch), let json = try? JSONSerialization.data(withJSONObject: patch) {
                    pendingDraftSaves[productId] = json
                }
                print("[UploadManager] draft save for \(productId) queued for retry: \(error)")
            }
        }
    }

    /// Core of `syncProductData`, awaitable — `publishDrafts` calls this directly
    /// (rather than the fire-and-forget wrapper) so `postToWonni` is guaranteed to see
    /// fresh data instead of racing an in-flight fire-and-forget write.
    @discardableResult
    func syncProductDataAwaiting(_ draft: Item, isDraftOverride: Bool? = nil) async -> Bool {
        guard let productId = draft.firestoreListingId,
              let userId = Auth.auth().currentUser?.uid,
              !Item.deletedIDs.contains(draft.id) else { return false }

        // Snapshot every attribute NOW, before any suspension point. The draft can be
        // deleted mid-await (publish cleanup, swipe delete, undo-toast delete) — reading
        // any attribute on a detached SwiftData object then traps with "backing data was
        // detached from a context without resolving attribute faults" (seen in the wild
        // on \Item.tags).
        let now = Date()
        draft.updatedAt = now

        var data: [String: Any] = [:]
        data["userId"] = userId
        // A PC draft downloaded to the phone keeps its own `source` (weverse, text, …) and
        // its PC tag; only drafts made here are "ios". Before 2026-11-25 every sync wrote
        // "ios", which re-tagged edited web drafts as phone drafts (see PCDrafts.swift).
        // An imported product (Weverse / AliExpress link pasted on the phone) keeps its
        // importer's source too (`importSource`); the daily source checks key off it.
        let madeOnPC = draft.isMadeOnPC
        if let importSource = draft.importSource, importSource != "ios" {
            data["source"] = importSource
        } else if !madeOnPC {
            data["source"] = "ios"
        }
        data["madeOn"] = madeOnPC ? "pc" : "phone"
        // When the draft was made: the web's products list sorts on it (newest first).
        // Phone drafts never wrote it before 2026-11-25. A PC draft or an import keeps
        // the server's own value (its local createdAt is only the download time).
        if !madeOnPC, draft.importSource == nil {
            data["importedAt"] = Timestamp(date: draft.createdAt)
        }
        data["isDraft"] = isDraftOverride ?? draft.isDraft
        data["title"] = draft.userEditedTitle ?? draft.aiSuggestedTitle
        data["description"] = draft.userEditedDescription ?? draft.aiSuggestedDescription
        data["listingPrice"] = draft.userEditedPrice ?? draft.aiSuggestedPrice
        data["quantity"] = draft.quantity ?? 1
        // products/{id} holds the canonical value both apps read (likenew, not likeNew).
        data["condition"] = draft.condition.flatMap(ItemCondition.init(rawValue:)).map(ProductRepository.webCondition(for:)) ?? draft.condition
        data["category"] = draft.aiSuggestedCategory
        data["brand"] = draft.aiSuggestedBrand
        data["tags"] = draft.tags
        data["suggestedTags"] = draft.suggestedTags
        data["personalNote"] = draft.personalNote
        data["weightLbs"] = draft.weightLbs
        data["lengthIn"] = draft.lengthIn
        data["widthIn"] = draft.widthIn
        data["heightIn"] = draft.heightIn
        // Raw AI suggestions, kept separate from the final title/description/
        // listingPrice above — this is what lets postToWonni (and web's own
        // "AI suggested" chip) show "AI suggested X, you kept Y" regardless of
        // which client the suggestion came from.
        data["aiSuggestedTitle"] = draft.aiSuggestedTitle
        data["aiSuggestedDescription"] = draft.aiSuggestedDescription
        data["aiSuggestedPrice"] = draft.aiSuggestedPrice
        data["aiModel"] = draft.aiModel
        data["aiPromptVersion"] = draft.aiPromptVersion
        // Shared shipping-config fields — postToWonni builds the nested
        // ShippingInfo struct from these directly at graduation time.
        data["buyerPaysShipping"] = draft.buyerPaysShipping
        data["handlingFee"] = draft.handlingFee
        data["estimatedShippingDays"] = draft.estimatedShippingDays
        data["handlingTimeDays"] = draft.handlingTimeDays
        data["facebookOfferShipping"] = draft.facebookOfferShipping
        data["facebookHideFromFriends"] = draft.facebookHideFromFriends
        // "Sell similar" fields (pasted-list drafts only) — the keys ebayCreateListing
        // already reads: `geminiItemSpecifics` feeds buildProductAspects, `ebayCategoryId`
        // is preferred over the taxonomy suggestion (resolveCategoryId).
        data["ebayCategoryId"] = draft.ebayCategoryId
        data["geminiItemSpecifics"] = draft.itemSpecifics
        // A pasted product link (textToListings): the page and what the seller paid.
        // `sourcePrice` is the ONE cost field on products/{id} (never a price fallback).
        if let sourceUrl = draft.sourceUrl { data["sourceUrl"] = sourceUrl }
        if let sourcePrice = draft.sourcePrice { data["sourcePrice"] = sourcePrice }
        if let autoLower = draft.autoLower { data["autoLower"] = autoLower.dictionary }
        data["images"] = draft.orderedFirebasePhotoPaths.map { StorageService.shared.publicURL(forPath: $0) }
        data["updatedAt"] = Timestamp(date: now)

        do {
            try await ProductRepository.shared.syncProduct(productId: productId, data: data)
            return true
        } catch {
            print("[UploadManager] syncProductDataAwaiting failed for \(productId): \(error)")
            return false
        }
    }

    /// Compares the shared `products/{id}` doc's `updatedAt` against this draft's own
    /// local `updatedAt` and pulls remote fields down if Firestore is newer — the other
    /// half of last-write-wins (the push half is `syncProductData`). Call before a draft
    /// is opened for editing so a web-made change isn't silently clobbered by the next
    /// local edit's push. Best-effort: network failures leave the local draft untouched.
    func pullProductIfNewer(_ draft: Item, modelContext: ModelContext) async {
        guard let productId = draft.firestoreListingId,
              !Item.deletedIDs.contains(draft.id) else { return }

        guard let data = try? await ProductRepository.shared.fetchProduct(productId: productId) else { return }
        guard let remoteUpdatedAt = (data["updatedAt"] as? Timestamp)?.dateValue() else { return }
        guard remoteUpdatedAt > draft.updatedAt else { return }

        guard !Item.deletedIDs.contains(draft.id) else { return }
        await applyRemoteProductFields(data, to: draft)
        draft.updatedAt = remoteUpdatedAt
        try? modelContext.save()
    }

    /// Field-by-field hydration from a `products/{id}` raw dict onto a local `Item` —
    /// shared by `pullProductIfNewer` (only when remote is newer) and `adoptProduct`
    /// (unconditional, since the local `Item` there is brand new and has nothing to
    /// compare against). Does not touch `draft.updatedAt` or persist — callers decide
    /// that, since the two callers want different values there (the remote timestamp
    /// vs. "now", respectively... see adoptProduct's own comment).
    private func applyRemoteProductFields(_ data: [String: Any], to draft: Item) async {
        if let title = data["title"] as? String { draft.userEditedTitle = title.isEmpty ? nil : title }
        if let description = data["description"] as? String { draft.userEditedDescription = description.isEmpty ? nil : description }
        if let price = data["listingPrice"] as? Double { draft.userEditedPrice = price }
        // Same field the web calls "Source price (cost)" and the phone calls "Paid"
        // (`syncProductData` writes it back). Downloads never read it before 2026-11-26.
        if let sourcePrice = data["sourcePrice"] as? Double { draft.sourcePrice = sourcePrice }
        if let raw = data["autoLower"] { draft.autoLower = AutoLowerSchedule(raw) }
        if let sourceUrl = data["sourceUrl"] as? String, !sourceUrl.isEmpty { draft.sourceUrl = sourceUrl }
        if let quantity = data["quantity"] as? Int { draft.quantity = quantity > 1 ? quantity : nil }
        if let condition = data["condition"] as? String { draft.condition = GeminiService.canonicalToItemCondition(condition) }
        if let category = data["category"] as? String { draft.aiSuggestedCategory = category }
        if let brand = data["brand"] as? String { draft.aiSuggestedBrand = brand }
        if let tags = data["tags"] as? [String] { draft.tags = tags }
        if let suggested = data["suggestedTags"] as? [String] { draft.suggestedTags = suggested }
        if let personalNote = data["personalNote"] as? String { draft.personalNote = personalNote.isEmpty ? nil : personalNote }
        // Raw AI suggestions (distinct from the final values above) — e.g. a
        // dropship-originated product's gemini_identify.js suggestion, so it
        // shows up as a real "AI suggested" chip if this draft is later opened
        // on iOS too, not just on web.
        if let aiSuggestedTitle = data["aiSuggestedTitle"] as? String { draft.aiSuggestedTitle = aiSuggestedTitle }
        if let aiSuggestedDescription = data["aiSuggestedDescription"] as? String { draft.aiSuggestedDescription = aiSuggestedDescription }
        if let aiSuggestedPrice = data["aiSuggestedPrice"] as? Double { draft.aiSuggestedPrice = aiSuggestedPrice }
        if let aiModel = data["aiModel"] as? String { draft.aiModel = aiModel }
        if let aiPromptVersion = data["aiPromptVersion"] as? String { draft.aiPromptVersion = aiPromptVersion }
        if let buyerPaysShipping = data["buyerPaysShipping"] as? Bool { draft.buyerPaysShipping = buyerPaysShipping }
        if let handlingFee = data["handlingFee"] as? Double { draft.handlingFee = handlingFee }
        if let estimatedShippingDays = data["estimatedShippingDays"] as? Int { draft.estimatedShippingDays = estimatedShippingDays }
        if let handlingTimeDays = data["handlingTimeDays"] as? Int { draft.handlingTimeDays = handlingTimeDays }
        if let offerShipping = data["facebookOfferShipping"] as? Bool { draft.facebookOfferShipping = offerShipping }
        if let hideFromFriends = data["facebookHideFromFriends"] as? Bool { draft.facebookHideFromFriends = hideFromFriends }
        if let ebayCategoryId = data["ebayCategoryId"] as? String { draft.ebayCategoryId = ebayCategoryId }
        if let itemSpecifics = data["geminiItemSpecifics"] as? [String: String] { draft.itemSpecifics = itemSpecifics }
        if let weightLbs = data["weightLbs"] as? Double { draft.weightLbs = weightLbs }
        if let lengthIn = data["lengthIn"] as? Double { draft.lengthIn = lengthIn }
        if let widthIn = data["widthIn"] as? Double { draft.widthIn = widthIn }
        if let heightIn = data["heightIn"] as? Double { draft.heightIn = heightIn }
        await pullNewPhotos(draft, remoteImages: data["images"] as? [String] ?? [])
    }

    /// "Adopts" a dropship-originated `products/{id}` doc (a web-started draft) as a new
    /// local `Item`, so the user can continue editing it on iOS the same way as any
    /// locally-created draft — the "download" step for a PC draft (see `PCDrafts.swift`).
    /// Unlike `pullProductIfNewer`, there's no "is remote newer" question here: the local
    /// `Item` is brand new and has nothing to compare against, so hydration is
    /// unconditional. Returns nil (and does nothing) if the product can't be fetched.
    func adoptProduct(productId: String, modelContext: ModelContext) async -> Item? {
        guard let data = try? await ProductRepository.shared.fetchProduct(productId: productId) else { return nil }

        // Reuse a local copy if there is one. Downloads used to always insert a new Item,
        // and until 2026-11-25 every photo under dropship/ (web + Weverse/AliExpress
        // imports) failed to download, so a reopened PC draft left behind a photo-less
        // Item that hid it from both the drafts list and the PC list.
        let existing = (try? modelContext.fetch(FetchDescriptor<Item>()))?
            .first { $0.firestoreListingId == productId && $0.publishedAt == nil }
        let draft = existing ?? Item(firestoreListingId: productId)
        if let source = data["source"] as? String, source != "ios" { draft.importSource = source }
        if existing == nil { modelContext.insert(draft) }
        await applyRemoteProductFields(data, to: draft)
        // Remote's own updatedAt if present, else "now" — either way this becomes the
        // baseline pullProductIfNewer/syncProductData compare against from this point on.
        draft.updatedAt = (data["updatedAt"] as? Timestamp)?.dateValue() ?? Date()
        try? modelContext.save()
        // Photos that came from another bucket: upload the draft so they move into this
        // one and products/{id}.images points here (the upload ends in syncProductData).
        if hasUnuploadedPhotos(draft) { startBackgroundUpload(draft: draft, modelContext: modelContext) }
        return draft
    }

    /// Downloads any remote `images` URL not already represented locally and appends it
    /// as a new local photo. Deliberately additive-only, never removes a local photo
    /// absent from `remoteImages` — photo upload is progressive/async, so a photo can be
    /// local-only for a real stretch of time before its upload finishes and it lands in
    /// the next pushed `images` array; a destructive full-mirror here could delete a
    /// photo that's simply mid-upload. Skips any URL outside this app's own bucket (see
    /// `StorageService.path(fromPublicURL:)`) — e.g. wonni_dropship's pre-merge photos,
    /// still hosted on the old `wonni-dropship` bucket.
    private func pullNewPhotos(_ draft: Item, remoteImages: [String]) async {
        guard !remoteImages.isEmpty else { return }
        let localURLs = Set((draft.firebasePhotoPathsByAsset ?? [:]).values.map { StorageService.shared.publicURL(forPath: $0) })
        let newURLs = remoteImages.filter { !localURLs.contains($0) }
        guard !newURLs.isEmpty else { return }

        // Photos from another bucket (95 on PC drafts on 2026-11-26, the old
        // wonni-dropship project's, still public) used to be skipped, so drafts came down
        // missing photos. They are fetched as-is and kept with no Storage path, which makes
        // the next upload copy them into this bucket (see `adoptProduct`). Until that
        // upload lands they can't be told apart from the remote URLs, so a draft that
        // still has unuploaded photos doesn't fetch outside URLs again.
        let hasUnuploaded = draft.sourceAssetIdentifiers.contains { draft.firebasePhotoPathsByAsset?[$0] == nil }
        for url in newURLs {
            guard !Item.deletedIDs.contains(draft.id) else { return }
            let path = StorageService.shared.path(fromPublicURL: url)
            if path == nil && hasUnuploaded { continue }
            guard let bytes = try? await StorageService.shared.downloadImageData(path: path ?? url) else { continue }
            let assetId = UUID().uuidString
            draft.sourceAssetIdentifiers.append(assetId)
            draft.setLocalPhoto(bytes, for: assetId)
            guard let path else { continue }
            if draft.firebasePhotoPathsByAsset == nil { draft.firebasePhotoPathsByAsset = [:] }
            draft.firebasePhotoPathsByAsset?[assetId] = path
        }
    }

    /// Adds what a downloaded draft is missing: photos, and Paid / source link (local edits
    /// are left alone; only empty fields are filled). For PC drafts downloaded before
    /// 2026-11-26, when photos from another bucket were skipped and downloads never read
    /// `sourcePrice` / `sourceUrl`.
    func pullMissingDownloadData(_ draft: Item, modelContext: ModelContext) async {
        guard let productId = draft.firestoreListingId,
              let data = try? await ProductRepository.shared.fetchProduct(productId: productId) else { return }
        var filledFields = false
        if draft.sourcePrice == nil, let sourcePrice = data["sourcePrice"] as? Double {
            draft.sourcePrice = sourcePrice
            filledFields = true
        }
        if draft.sourceUrl == nil, let sourceUrl = data["sourceUrl"] as? String, !sourceUrl.isEmpty {
            draft.sourceUrl = sourceUrl
            filledFields = true
        }
        let before = draft.sourceAssetIdentifiers.count
        await pullNewPhotos(draft, remoteImages: data["images"] as? [String] ?? [])
        if filledFields && draft.sourceAssetIdentifiers.count == before { try? modelContext.save() }
        guard draft.sourceAssetIdentifiers.count != before else { return }
        try? modelContext.save()
        if hasUnuploadedPhotos(draft) { startBackgroundUpload(draft: draft, modelContext: modelContext) }
    }

    /// A photo pulled from outside this app's bucket has no Storage path yet.
    func hasUnuploadedPhotos(_ draft: Item) -> Bool {
        draft.sourceAssetIdentifiers.contains { draft.firebasePhotoPathsByAsset?[$0] == nil }
    }

    // MARK: – Phase 2.5: Inline photo upload (fallback for app-restart scenario)

    /// Uploads photos for a draft that missed the background upload (e.g. after app restart).
    /// Uses the pre-generated listing UUID — no Firestore round-trip needed.
    @discardableResult
    private func uploadPhotosForDraft(_ draft: Item, userId: String, modelContext: ModelContext) async -> [String] {
        if draft.firestoreListingId == nil {
            draft.firestoreListingId = UUID().uuidString
            try? modelContext.save()
        }
        let listingId = draft.firestoreListingId!
        print("[UploadManager] Inline upload starting for \(draft.id) → listing \(listingId)")

        var pathsByAsset: [String: String] = draft.firebasePhotoPathsByAsset ?? [:]
        for (idx, assetId) in draft.sourceAssetIdentifiers.enumerated() {
            if pathsByAsset[assetId] != nil { continue } // already uploaded
            let img: UIImage
            if let localImg = draft.image(for: assetId) {
                img = localImg
            } else if let phImg = await PhotoAsset(identifier: assetId).fullResolutionImage() {
                img = phImg
            } else {
                print("[UploadManager] Could not load photo \(idx) for \(draft.id)")
                continue
            }
            do {
                let path = try await StorageService.shared.uploadListingImage(
                    image: img, index: idx, userId: userId, listingId: listingId
                )
                pathsByAsset[assetId] = path
                print("[UploadManager] Inline uploaded photo \(idx): \(path)")
            } catch {
                print("[UploadManager] Inline upload failed for photo \(idx): \(error)")
            }
        }

        draft.firebasePhotoPathsByAsset = pathsByAsset
        try? modelContext.save()
        return draft.orderedFirebasePhotoPaths
    }

    // MARK: – Phase 3: Publish to Firestore

    /// Publish entry point for Review & Publish. Records the post-publish continuation
    /// (deferred API cross-post triggers, which web autofill jobs to build) and starts
    /// the publish. The continuation is armed from publishDrafts' completion — manager
    /// state, not view state — so it survives Review & Publish being dismissed mid-flight.
    func beginPublish(drafts: [Item], webPlatforms: [String], apiTriggers: [PendingAPITrigger], modelContext: ModelContext) {
        // Mark intent immediately — before any network work. This removes items from
        // the draft list / carousel / AI processing flow the instant the user confirms.
        // Items stay pendingPublish=true if publish fails or the app is killed; cleared
        // only on Firestore success (inside publishDrafts).
        for draft in drafts {
            draft.pendingPublish = true
        }
        try? modelContext.save()

        // Init publish progress state — drives the AppTaskQueue pill label and
        // CrossPostStatusView's live "Wonni" row.
        publishTotalCount = drafts.count
        publishCurrentIndex = 0
        for draft in drafts {
            publishStatuses[draft.id] = .pending
        }

        pendingWebPlatforms = webPlatforms
        pendingWebJobItems = webPlatforms.isEmpty ? [] : drafts
        // publishDrafts reads this count to keep the drafts' SwiftData items alive
        // until the web queue has snapshotted their photos (see its keep-alive branch).
        pendingAutofillJobsCount = webPlatforms.count * drafts.count
        pendingAPITriggers = apiTriggers
        publishDrafts(drafts: drafts, modelContext: modelContext) { [weak self] in
            self?.pendingPublishContinuation = true
            self?.runPublishContinuationIfReady(modelContext: modelContext)
        }
    }

    /// Posts finished drafts as active listings. Uploads photos first if they
    /// weren't already uploaded (e.g. app was restarted between phases).
    /// `onComplete` fires on the main actor after the publish task finishes (success or
    /// failure). Callers must use it — not `.onChange(of: isPublishing)` — to sequence
    /// post-publish work: when photos are already uploaded the task completes in
    /// milliseconds, so `isPublishing` can flip true→false before SwiftUI renders and
    /// an `.onChange` observer never sees the transition.
    func publishDrafts(drafts: [Item], modelContext: ModelContext, onComplete: (() -> Void)? = nil) {
        guard !drafts.isEmpty else { return }
        print("[UploadManager] publishDrafts called for \(drafts.count) items")
        isPublishing = true
        publishError = nil
        publishTaskId = UUID()
        let taskId = publishTaskId
        AppTaskQueue.shared.begin(
            id: taskId,
            label: "Publishing 0/\(drafts.count) listings",
            progress: 0,
            accentColor: .blue,
            onTap: { [weak self] in self?.showCrossPostStatus = true }
        )

        Task {
            defer {
                isPublishing = false
                AppTaskQueue.shared.complete(id: taskId)
                onComplete?()
            }

            guard let userId = Auth.auth().currentUser?.uid else {
                print("[UploadManager] Publish aborted: No authenticated user")
                publishError = "Not signed in. Please sign in and try again."
                return
            }

            var publishedCount = 0
            var failedCount = 0

            for draft in drafts {
                print("[UploadManager] Publishing draft \(draft.id)")
                publishCurrentIndex += 1
                publishStatuses[draft.id] = .uploading(0.1)
                AppTaskQueue.shared.update(
                    id: taskId,
                    label: "Publishing \(publishCurrentIndex)/\(publishTotalCount) listings",
                    progress: Double(publishCurrentIndex - 1) / Double(max(1, publishTotalCount))
                )

                // Upload photos if background upload didn't complete fully
                var photoPaths = draft.orderedFirebasePhotoPaths
                if photoPaths.count < draft.sourceAssetIdentifiers.count {
                    print("[UploadManager] Incomplete photo paths (\(photoPaths.count)/\(draft.sourceAssetIdentifiers.count)) for \(draft.id) — uploading now")
                    publishStatuses[draft.id] = .uploading(0.25)
                    photoPaths = await uploadPhotosForDraft(draft, userId: userId, modelContext: modelContext)
                }

                guard !photoPaths.isEmpty else {
                    print("[UploadManager] Skipping \(draft.id) — photo upload failed")
                    publishStatuses[draft.id] = .failed
                    failedCount += 1
                    continue
                }

                // Publishing proceeds with whatever subset uploaded (never zero, per the guard
                // above), but the user should know some photos silently failed rather than
                // finding out only by noticing a thin listing later (github issue #56).
                if photoPaths.count < draft.sourceAssetIdentifiers.count {
                    let title = draft.userEditedTitle ?? draft.aiSuggestedTitle ?? "Untitled"
                    let msg = "\"\(title.prefix(40))\" published with \(photoPaths.count) of \(draft.sourceAssetIdentifiers.count) photos — one or more failed to upload."
                    photoUploadWarning = photoUploadWarning.map { "\($0)\n\n\(msg)" } ?? msg
                }

                // Ensure the shared products/{id} doc reflects the final draft state —
                // awaited (not the fire-and-forget syncProductData) so postToWonni below
                // is guaranteed to read this write, not a stale or still-in-flight one.
                // isDraftOverride: false here, ahead of the graduation call itself, since
                // postToWonni's own Firestore write only flips it after everything else
                // succeeds — this keeps the two in sync regardless of ordering.
                _ = await syncProductDataAwaiting(draft, isDraftOverride: false)

                print("[UploadManager] Calling postToWonni for \(draft.firestoreListingId ?? "nil"), \(photoPaths.count) photos")
                publishStatuses[draft.id] = .uploading(0.75)

                // Graduates the product into a real Wonni listing — the same explicit
                // "Post to Wonni" path a dropship-originated product uses
                // (wonni_dropship/functions/wonni_listing.js's postToWonni), rather than
                // iOS writing a `listings` doc directly. Handles userId/customTitle/
                // customDescription/photoPaths/variations/condition/category/brand/
                // status="active"/crossPostStatus.wonni.
                var firestoreError: Error? = nil
                var docID: String? = nil
                for attempt in 1...2 {
                    do {
                        // The phone's own AI tracking rides along; postToWonni writes it on
                        // listings/{id} (the app no longer writes that doc).
                        _ = try await Functions.functions().httpsCallable("postToWonni")
                            .call(["productId": draft.firestoreListingId as Any,
                                   "aiTracking": [
                                       "visionTitle": draft.visionTitle ?? NSNull(),
                                       "visionTitleAccepted": draft.visionTitleAccepted,
                                       "undoCount": draft.aiUndoCount
                                   ] as [String: Any]])
                        docID = draft.firestoreListingId
                        firestoreError = nil
                        break
                    } catch {
                        firestoreError = error
                        print("[UploadManager] postToWonni failed for \(draft.id) (attempt \(attempt)): \(error)")
                        if attempt == 1 {
                            // Brief pause before the auto-retry
                            try? await Task.sleep(nanoseconds: 1_500_000_000)
                        }
                    }
                }

                if let firestoreError {
                    print("[UploadManager] postToWonni failed after retry for \(draft.id): \(firestoreError)")
                    publishStatuses[draft.id] = .failed
                    failedCount += 1
                    // pendingPublish stays true — item is recoverable on next launch
                    continue
                }

                print("[UploadManager] Published listing \(docID ?? "nil")")
                // Marks this Item as a live listing everywhere delete flows check it — see
                // deleteDraftLocallyAndCloud's guard. Set before branching so it's true even
                // in the kept-alive-for-cross-post case below, which can leave the Item
                // sitting in SwiftData (still full of photos) for as long as the
                // web-autofill queue takes to drain.
                draft.publishedAt = Date()
                // isDraft is the single field every "show me the drafts" @Query/filter in
                // the app keys off — camera carousel, picker grid, draft history. Flipping
                // it here (rather than relying on every call site to also check
                // publishedAt) is what keeps a just-published item from still rendering as
                // an in-progress draft while it's kept alive for cross-posting below.
                draft.isDraft = false
                // Clear the publish intent flag — this item is now a confirmed live listing.
                draft.pendingPublish = false
                publishStatuses[draft.id] = .done
                if pendingAutofillJobsCount > 0 {
                        // Web cross-post jobs were selected — keep the SwiftData item alive
                        // until runPublishContinuationIfReady has snapshotted its metadata +
                        // Storage photo paths into plain-value CrossPostJobs (the jobs
                        // themselves no longer reference the item).
                        // checkAndStartNextWebJob() deletes these when the queue empties.
                        publishedPendingDeletionIDs.insert(draft.id)
                    } else {
                        // See deleteDraftLocallyAndCloud — mark and clear before deleting so
                        // no stale view reference can read photosData after this point. Only
                        // safe here because this is the branch where nothing else (no
                        // pending cross-post job) still needs the photos.
                        Item.deletedIDs.insert(draft.id)
                        draft.sourceAssetIdentifiers = []
                        draft.discardLocalPhotos()
                        modelContext.delete(draft)
                    }
                    // This draft is now a live listing — drop it from the session set so the
                    // discard-on-exit path doesn't even attempt deleteDraftLocallyAndCloud on it
                    // (that function's own publishedAt guard is the actual backstop; Firestore
                    // rules do NOT check status on delete, only ownership, so nothing server-side
                    // protects a published listing from this path).
                    sessionDraftIDs.removeAll { $0 == draft.id }
                    publishedCount += 1
            }

            try? modelContext.save()
            print("[UploadManager] Publish complete: \(publishedCount) published, \(failedCount) failed")

            // Update the pill to reflect outcome
            if failedCount > 0 && publishedCount == 0 {
                // Total failure — leave pill in error state so the user can tap Retry
                AppTaskQueue.shared.update(
                    id: taskId,
                    label: "\(failedCount) listing\(failedCount == 1 ? "" : "s") failed to publish",
                    progress: 1,
                    isError: true
                )
                publishError = "Could not publish listings. Check your connection and try again."
            } else if failedCount > 0 {
                // Partial failure — mark pill error, cross-post can still proceed for successes
                AppTaskQueue.shared.update(
                    id: taskId,
                    label: "\(failedCount) listing\(failedCount == 1 ? "" : "s") failed",
                    progress: 1,
                    isError: true
                )
            }
            // All succeeded: the pill completes normally (moved to recentlyCompleted).
        }
    }

    // MARK: – Publish continuation

    /// Runs post-publish work (deferred API cross-posts, web autofill jobs) once
    /// publishing has finished. Called from publishDrafts' completion (via beginPublish
    /// and retryFailedPublish).
    func runPublishContinuationIfReady(modelContext: ModelContext) {
        guard pendingPublishContinuation else { return }
        pendingPublishContinuation = false
        // Total publish failure: none of the listings were written to Firestore, so
        // cross-posting them (API or web autofill) would only produce confusing secondary
        // errors. Drop the queued jobs and leave the results screen up so its
        // "Publish Failed" alert can present and the user can retry.
        if publishError != nil {
            pendingAPITriggers = []
            pendingWebPlatforms = []
            pendingWebJobItems = []
            webAutofillQueue = []
            pendingAutofillJobsCount = 0
            crossPostStatusPending = false
            return
        }
        // Fire deferred API cross-posts now that the Firestore write has completed.
        let apiTriggers = pendingAPITriggers
        if !apiTriggers.isEmpty {
            pendingAPITriggers = []
            runAPICrossPosts(apiTriggers)
        }
        // Build web autofill jobs NOW — publish has completed, so every item has its
        // firestoreListingId and uploaded Storage photo paths. Jobs carry those plain
        // values (item: nil), so they survive draft deletion and never touch SwiftData:
        // the same shape as ProfileView's reliable one-by-one cross-post jobs.
        var jobs: [CrossPostJob] = []
        for item in pendingWebJobItems where !Item.deletedIDs.contains(item.id) {
            for platform in pendingWebPlatforms {
                jobs.append(CrossPostJob(
                    platform: platform,
                    title: item.userEditedTitle ?? item.aiSuggestedTitle ?? "Untitled",
                    description: item.userEditedDescription ?? item.aiSuggestedDescription ?? "",
                    price: item.userEditedPrice ?? item.aiSuggestedPrice ?? 0.0,
                    listingId: item.firestoreListingId,
                    photoFirebasePaths: item.orderedFirebasePhotoPaths,
                    buyerPaysShipping: item.buyerPaysShipping,
                    condition: item.condition ?? ItemCondition.good.rawValue,
                    suggestedCategory: item.aiSuggestedCategory,
                    suggestedBrand: item.aiSuggestedBrand,
                    weightLbs: item.weightLbs,
                    lengthIn: item.lengthIn,
                    widthIn: item.widthIn,
                    heightIn: item.heightIn,
                    facebookLocation: platform == "facebook" ? CrossPostJob.facebookLocationFromSettings() : nil,
                    smartPricing: platform == "mercari" ? (item.mercariSmartPricing ?? pendingMercariSmartPricing) : nil
                ))
            }
        }
        pendingWebPlatforms = []
        pendingWebJobItems = []
        pendingMercariSmartPricing = nil
        // A product with sizes posts to Mercari as one listing per size (reads each
        // Mercari job's product first, so the queue starts a moment later).
        Task { @MainActor in
            startPublishWebJobs(await Self.expandingMercariVariants(jobs), apiTriggers: apiTriggers, modelContext: modelContext)
        }
    }

    private func startPublishWebJobs(_ jobs: [CrossPostJob], apiTriggers: [PendingAPITrigger], modelContext: ModelContext) {
        webAutofillQueue = jobs
        pendingAutofillJobsCount = jobs.count
        // Write the whole run to disk before any of it starts, so leaving the app
        // mid-run can be reported and resumed (see CrossPostRunStore).
        trackCrossPostJobs(web: jobs, api: apiTriggers)
        // Start web autofill jobs (Mercari, Facebook) after publish completes. Either way
        // the user goes straight back to their listings: the pill tracks the cross-posts
        // and opens CrossPostStatusView only when tapped. It used to pop up by itself here
        // and on queue drain, which just put a screen between the user and the next thing
        // (removed 2026-10-13 at the user's request).
        if !webAutofillQueue.isEmpty {
            checkAndStartNextWebJob(modelContext: modelContext)
        }
        // No navigation here: the Publish step already took the seller to Profile the
        // moment they tapped Publish (SellRouter.finishPublish). Moving them again now,
        // seconds later, would pull them off whatever tab they had gone to since.
    }

    /// Maps raw cross-post trigger errors to actionable user-facing messages.
    private nonisolated static func formatCrossPostError(_ error: Error, title: String) -> String {
        let nsError = error as NSError
        let serverMsg = nsError.userInfo["NSLocalizedDescription"] as? String ?? ""

        // Title-too-long: eBay max is 80 chars
        if serverMsg.lowercased().contains("title") && (serverMsg.lowercased().contains("long") || serverMsg.lowercased().contains("80") || serverMsg.lowercased().contains("character")) {
            let count = title.count
            return "eBay cross-post failed for \"\(title.prefix(40))…\"\n\nYour title is \(count) characters. eBay requires 80 or fewer. Edit the title and try again."
        }
        // Business policy / setup issue
        if serverMsg.contains("bizpolicy") || serverMsg.contains("Business Policies") || serverMsg.contains("bp/manage") {
            return "eBay cross-post failed: Your eBay Business Policies aren't configured yet. Visit your eBay Seller Hub → Business Policies to set up Payment, Return, and Shipping policies."
        }
        // Missing permissions / reconnect
        if serverMsg.contains("missing required permissions") || serverMsg.contains("invalid_scope") {
            return "eBay cross-post failed: Missing eBay permissions. Please disconnect and reconnect your eBay account in Settings."
        }
        // Generic fallback with raw message
        if !serverMsg.isEmpty && serverMsg != "INTERNAL" {
            return "Cross-post failed for \"\(title.prefix(40))\": \(serverMsg)"
        }
        return "Cross-post failed for \"\(title.prefix(40))\". Check your connection and integration settings, then try again."
    }

    // MARK: – eBay / Etsy runs

    /// Posts listings to eBay / Etsy one after another with one task-bar row:
    /// "Posting to eBay · 2 of 5", tap → the status list. Failures leave a red
    /// "2/5 Listings failed" row (eBay logo) with Retry, which re-runs only the
    /// failed ones, and Dismiss. The functions record each failure's reason on
    /// products/{id}, which the status list shows. Mock
    /// https://claude.ai/artifact/9ijgbKfDxPgafAbkfCKtUi v2 (approved 2026-11-26);
    /// before this an eBay post had no row and failures were one alert.
    func runAPICrossPosts(_ triggers: [PendingAPITrigger], onFinish: (() async -> Void)? = nil) {
        guard !triggers.isEmpty else { return }
        let taskId = UUID()
        let platforms = Array(Set(triggers.flatMap(\.platforms))).sorted()
        let names = platforms.map { $0 == "ebay" ? "eBay" : $0.capitalized }.joined(separator: ", ")
        let total = triggers.count
        AppTaskQueue.shared.begin(
            id: taskId,
            label: "Posting to \(names) · 0 of \(total)",
            detail: triggers.first?.title,
            progress: 0,
            platform: platforms.count == 1 ? platforms.first : nil,
            onTap: { [weak self] in self?.showCrossPostStatus = true }
        )
        apiTriggersInFlight += 1
        Task {
            defer { apiTriggersInFlight -= 1 }
            var failed: [PendingAPITrigger] = []
            for (index, trigger) in triggers.enumerated() {
                AppTaskQueue.shared.update(
                    id: taskId,
                    label: "Posting to \(names) · \(index + 1) of \(total)",
                    detail: trigger.title,
                    progress: Double(index) / Double(total)
                )
                do {
                    try await IntegrationRepository.shared.triggerCrossPost(listingId: trigger.listingId, platforms: trigger.platforms)
                } catch {
                    failed.append(trigger)
                }
                markCrossPostEnded { $0.kind == .api && $0.listingId == trigger.listingId }
            }
            if failed.isEmpty {
                AppTaskQueue.shared.complete(id: taskId)
            } else {
                AppTaskQueue.shared.update(
                    id: taskId,
                    label: "\(failed.count)/\(total) Listings failed",
                    detail: "",
                    progress: 1,
                    isError: true,
                    onTap: { [weak self] in self?.runAPICrossPosts(failed, onFinish: onFinish) }
                )
            }
            await onFinish?()
        }
    }

    // MARK: – Web autofill queue

    /// Starts the next queued web-autofill cross-post job (Mercari's headless pill, or
    /// Facebook's visible sheet), or — once the queue is empty — deletes drafts that were
    /// kept alive so the jobs could read their photos, and hands off to CrossPostStatusView.
    /// Called from MainView (both on Mercari pill completion and Facebook sheet dismissal),
    /// so the queue keeps advancing even if Review & Publish has already been dismissed.
    /// Mercari jobs already checked for sizes (a job that stays one listing keeps its id).
    private var splitCheckedJobIDs: Set<UUID> = []
    /// True while a Mercari job's product is being read for sizes; the queue waits.
    private var isSplittingMercariJob = false

    func checkAndStartNextWebJob(modelContext: ModelContext) {
        guard activeAutofillJob == nil, globalMercariJob == nil else { return }
        // The visible-sheet job (Facebook) that was up has been dismissed: its attempt is over.
        if let finished = presentedAutofillJobID {
            presentedAutofillJobID = nil
            markCrossPostEnded { $0.id == finished }
        }
        guard !isSplittingMercariJob else { return }
        if !webAutofillQueue.isEmpty {
            let nextJob = webAutofillQueue.removeFirst()
            pendingAutofillJobsCount = webAutofillQueue.count + 1
            // Every Mercari job passes here, whichever screen queued it: a product with
            // sizes becomes one job per size before anything posts (MercariVariantSplit).
            if nextJob.platform == "mercari", nextJob.variantId == nil, !splitCheckedJobIDs.contains(nextJob.id) {
                splitCheckedJobIDs.insert(nextJob.id)
                isSplittingMercariJob = true
                Task { @MainActor [weak self] in
                    let expanded = await Self.expandingMercariVariants([nextJob])
                    guard let self else { return }
                    if expanded.map(\.id) != [nextJob.id] {
                        self.markCrossPostEnded { $0.id == nextJob.id }
                        self.trackCrossPostJobs(web: expanded)
                    }
                    self.webAutofillQueue.insert(contentsOf: expanded, at: 0)
                    self.pendingAutofillJobsCount = self.webAutofillQueue.count
                    self.isSplittingMercariJob = false
                    self.checkAndStartNextWebJob(modelContext: modelContext)
                }
                return
            }
            if nextJob.platform == "mercari" {
                // Mercari runs headlessly — folded into the one global AppTaskQueue pill
                // (Q1/Q2) instead of its own separate pill. Tapping it requests the
                // full-screen WebView via mercariPillExpandRequested.
                globalMercariJob = nextJob
                onMercariJobComplete = { [weak self] in
                    self?.markCrossPostEnded { $0.id == nextJob.id }
                    self?.checkAndStartNextWebJob(modelContext: modelContext)
                }
                AppTaskQueue.shared.begin(
                    id: nextJob.id,
                    label: "Posting to Mercari…",
                    detail: nextJob.title,
                    accentColor: Color(red: 0.1, green: 0.0, blue: 0.35),
                    onTap: { [weak self] in self?.mercariPillExpandRequested = true }
                )
            } else {
                // Facebook and other web platforms require a visible sheet.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                    self?.activeAutofillJob = nextJob
                    self?.presentedAutofillJobID = nextJob.id
                }
            }
        } else {
            pendingAutofillJobsCount = 0
            // All web cross-posting jobs finished — now safe to delete SwiftData items
            // that were held alive so startPosting() could read their photos.
            let pendingIDs = publishedPendingDeletionIDs
            if !pendingIDs.isEmpty {
                let items = (try? modelContext.fetch(FetchDescriptor<Item>()))?
                    .filter { pendingIDs.contains($0.id) } ?? []
                for item in items {
                    // Mark and clear before deleting — see deleteDraftLocallyAndCloud. This
                    // delete didn't go through that function (these items were kept alive
                    // deliberately for the cross-post jobs, which have now all finished), so
                    // nothing else marks or clears them.
                    Item.deletedIDs.insert(item.id)
                    item.sourceAssetIdentifiers = []
                    item.discardLocalPhotos()
                    modelContext.delete(item)
                }
                try? modelContext.save()
                publishedPendingDeletionIDs.removeAll()
            }
            // Publish-flow runs used to pop CrossPostStatusView here once the web queue
            // drained; now the pill's completion is the signal and the status list stays
            // reachable from the Activity sheet / pill tap (crossPostStatusPending keeps
            // the session items alive until the user taps Done there).
            let drained = onWebQueueDrained
            onWebQueueDrained = nil
            drained?()
        }
    }

    // MARK: – Interrupted cross-post runs

    /// Set when a previous run was cut off (app closed mid-queue) and something is still
    /// unposted. MainView shows it as "17 of 40 listings posted to Mercari" + Retry.
    @Published var interruptedCrossPost: InterruptedCrossPostSummary?
    /// eBay/Etsy trigger loops currently running in this process.
    private var apiTriggersInFlight = 0
    /// The web job currently shown in the visible autofill sheet (Facebook).
    private var presentedAutofillJobID: UUID?
    private var crossPostBackgroundTask: UIBackgroundTaskIdentifier = .invalid
    private static let crossPostPausedNotificationID = "crossPostPaused"

    /// True while this process is still working through a run — the queue is alive, so
    /// a stored unfinished run is NOT an interruption (yet).
    var hasLiveCrossPostWork: Bool {
        !webAutofillQueue.isEmpty || globalMercariJob != nil || activeAutofillJob != nil
            || presentedAutofillJobID != nil || apiTriggersInFlight > 0 || isPublishing
    }

    /// Records queued cross-post jobs durably. Call for every job handed to the web
    /// queue or fired as an API trigger, whichever screen it came from.
    func trackCrossPostJobs(web: [CrossPostJob], api: [PendingAPITrigger] = []) {
        guard let userId = Auth.auth().currentUser?.uid else { return }
        var jobs = web.map(PersistedCrossPostJob.init)
        for trigger in api {
            for platform in trigger.platforms {
                jobs.append(PersistedCrossPostJob(id: UUID(), kind: .api, platform: platform, title: trigger.title, listingId: trigger.listingId))
            }
        }
        guard !jobs.isEmpty else { return }
        CrossPostRunStore.add(jobs, userId: userId)
        // Quiet (provisional) permission: no prompt, and the "posting paused" notice
        // lands in Notification Center if the user leaves mid-run.
        if jobs.count > 1 {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .provisional]) { _, _ in }
        }
    }

    private func markCrossPostEnded(where matches: (PersistedCrossPostJob) -> Bool) {
        let run = CrossPostRunStore.markEnded(where: matches)
        // Finished one while in the background: keep the pending notice's count current.
        if UIApplication.shared.applicationState != .active {
            schedulePausedNotification(for: run)
            // The run finished in the background: give the grace period back now.
            if run == nil { endCrossPostBackgroundTask() }
        }
    }

    /// App left the foreground. iOS will suspend the web view within seconds, so ask for
    /// the short grace period (enough to finish the listing in flight) and line up a
    /// notice in case the user doesn't come back.
    func appDidEnterBackground() {
        guard hasLiveCrossPostWork, let run = CrossPostRunStore.load(), run.hasUnfinishedJobs else { return }
        if crossPostBackgroundTask == .invalid {
            // The expiration handler MUST end the task before it returns. Deferring it with
            // `Task { @MainActor in … }` let the handler return first, and iOS terminates an
            // app whose background task outlives its grace period — the crash seen mid-Mercari
            // post while backgrounded (2026-11-28). iOS calls this on the main thread.
            crossPostBackgroundTask = UIApplication.shared.beginBackgroundTask(withName: "crossPostQueue") { [weak self] in
                MainActor.assumeIsolated { self?.endCrossPostBackgroundTask() }
            }
        }
        schedulePausedNotification(for: run)
    }

    private func endCrossPostBackgroundTask() {
        guard crossPostBackgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(crossPostBackgroundTask)
        crossPostBackgroundTask = .invalid
    }

    /// (Re)schedules the "posting paused" notice, or cancels it when nothing is left.
    /// Delayed so a quick app switch and return never produces one.
    private func schedulePausedNotification(for run: CrossPostRun?) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.crossPostPausedNotificationID])
        guard let run, run.hasUnfinishedJobs,
              let summary = InterruptedCrossPostSummary.make(run: run, isPosted: { _ in nil }) else { return }
        let content = UNMutableNotificationContent()
        content.title = "Cross-posting paused"
        content.body = summary.message.replacingOccurrences(of: "\n", with: " ") + " Open Wonni to finish the rest."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 30, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.crossPostPausedNotificationID, content: content, trigger: trigger))
    }

    /// App is active again (launch, or back from the background).
    func appDidBecomeActive() {
        endCrossPostBackgroundTask()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.crossPostPausedNotificationID])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.crossPostPausedNotificationID])
        Task { await checkInterruptedCrossPosts() }
        Task { await retryPendingDraftSaves() }
        Task { await MercariPriceRunner.shared.checkQueue() }
    }

    /// If a stored run has unfinished jobs and nothing in this process is working on it,
    /// it was interrupted. Firestore's `crossPostStatus` decides what actually posted
    /// (a job cut off just after submitting counts; one that ended in failure doesn't).
    func checkInterruptedCrossPosts() async {
        guard !hasLiveCrossPostWork, interruptedCrossPost == nil,
              let run = CrossPostRunStore.load(), run.hasUnfinishedJobs else { return }
        guard run.userId == Auth.auth().currentUser?.uid else { return }

        var statusByListing: [String: [String: String]] = [:]
        let listingIds = Set(run.jobs.compactMap(\.listingId))
        await withTaskGroup(of: (String, [String: String]?).self) { group in
            for id in listingIds {
                group.addTask {
                    let snapshot = try? await Firestore.firestore().collection("listings").document(id).getDocument()
                    return (id, snapshot?.data()?["crossPostStatus"] as? [String: String])
                }
            }
            for await (id, status) in group {
                if let status { statusByListing[id] = status }
            }
        }
        // The queue may have come back to life while we were asking.
        guard !hasLiveCrossPostWork else { return }

        let summary = InterruptedCrossPostSummary.make(run: run) { job in
            // Per-variant Mercari jobs record their status on the product's variant, not
            // the listing doc — no answer here, so the local flag decides.
            guard job.variantId == nil, let id = job.listingId, let status = statusByListing[id] else { return nil }
            return status[job.platform] == "posted" || status[job.platform] == "active"
        }
        if let summary {
            interruptedCrossPost = summary
        } else {
            // Everything turned out to be posted: nothing to report.
            CrossPostRunStore.clear()
        }
    }

    /// Replays everything the interrupted run left unposted, as a fresh tracked run.
    func retryInterruptedCrossPosts(modelContext: ModelContext) {
        guard let summary = interruptedCrossPost else { return }
        interruptedCrossPost = nil
        CrossPostRunStore.clear()

        let webJobs = summary.remaining.filter { $0.kind == .web }.map(\.replayJob)
        var apiPlatforms: [String: (title: String, platforms: [String])] = [:]
        for job in summary.remaining where job.kind == .api {
            guard let listingId = job.listingId else { continue }
            apiPlatforms[listingId, default: (job.title, [])].platforms.append(job.platform)
        }
        let triggers = apiPlatforms.map { PendingAPITrigger(listingId: $0.key, title: $0.value.title, platforms: $0.value.platforms) }
        trackCrossPostJobs(web: webJobs, api: triggers)

        runAPICrossPosts(triggers)
        if !webJobs.isEmpty {
            webAutofillQueue.append(contentsOf: webJobs)
            pendingAutofillJobsCount = webAutofillQueue.count
            checkAndStartNextWebJob(modelContext: modelContext)
        }
    }

    func dismissInterruptedCrossPosts() {
        interruptedCrossPost = nil
        CrossPostRunStore.clear()
    }

    // MARK: – Cancel / Reset

    func cancelProcessing() {
        processTask?.cancel()
        processTask = nil
        isProcessing = false
        isProcessPillVisible = false
        AppTaskQueue.shared.complete(id: processingTaskId)
        processStatuses.removeAll()
        processedItemIDs.removeAll()
        processingFailedIDs.removeAll()
        processingFailureReason = nil
    }

    func resetAll() {
        processTask?.cancel()
        processTask = nil
        isUploadingPhotos = false
        isPillVisible = false
        isProcessPillVisible = false
        AppTaskQueue.shared.complete(id: processingTaskId)
        isProcessing = false
        isPublishing = false
        sessionCrossPostItems = []
        showCrossPostStatus = false
        publishError = nil
        crossPostError = nil
        uploadProgress = 0
        uploadStatuses.removeAll()
        uploadedAssetIDs.removeAll()
        processStatuses.removeAll()
        processedItemIDs.removeAll()
        processingFailedIDs.removeAll()
        processingFailureReason = nil
        shouldReturnToRoot = false
        uploadStartTime = nil
        activeUploadCount = 0
        uploadWaitlist.removeAll()
        sessionDraftIDs.removeAll()
        activeDraftID = nil
        crossPostStatusPending = false
        if let job = globalMercariJob { AppTaskQueue.shared.complete(id: job.id) }
        globalMercariJob = nil
        onMercariJobComplete = nil
        mercariPillExpandRequested = false
    }

    // MARK: – On-device Vision Recognition

    func runLocalRecognition(draft: Item, modelContext: ModelContext) {
        guard let assetId = draft.sourceAssetIdentifiers.first else { return }
        let draftRef = draft
        let draftID = draft.id
        Task {
            let image: UIImage
            if let localImg = draftRef.image(for: assetId) {
                image = localImg
            } else if let phImg = await PhotoAsset(identifier: assetId).fullResolutionImage() {
                image = phImg
            } else {
                return
            }
            guard let cgImage = image.cgImage else { return }
            let title = await Task.detached(priority: .userInitiated) {
                UploadManager.generateVisionTitle(cgImage: cgImage)
            }.value
            guard !deletedDraftIDs.contains(draftID) else {
                print("[UploadManager] Draft \(draftID) deleted mid-recognition — discarding vision title")
                return
            }
            draftRef.visionTitle = title
            try? modelContext.save()
        }
    }

    private nonisolated static func generateVisionTitle(cgImage: CGImage) -> String? {
        let textReq = VNRecognizeTextRequest()
        textReq.recognitionLevel = .fast
        textReq.usesLanguageCorrection = false

        let classifyReq = VNClassifyImageRequest()

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try? handler.perform([textReq, classifyReq])

        let candidates = (classifyReq.results ?? []).map {
            VisionTitlePolicy.Candidate(
                identifier: $0.identifier,
                confidence: $0.confidence,
                passesPrecisionFilter: $0.hasMinimumRecall(0.01, forPrecision: 0.9)
            )
        }
        let ocrText = textReq.results?
            .compactMap { $0.topCandidates(1).first }
            .filter { $0.confidence > 0.7 && $0.string.count > 2 }
            .first?.string
        return VisionTitlePolicy.suggestion(classifications: candidates, ocrText: ocrText)
    }
}

/// Pure selection policy for the on-device vision title suggestion. Factored out of
/// `UploadManager.generateVisionTitle` so it's unit-testable (VisionTitlePolicyTests)
/// without constructing Vision framework observation objects.
///
/// Order: specific classification → OCR text → nil. A confident, specific label
/// ("Compact Disc") is the best suggestion; OCR text (brand names, model numbers) is a
/// solid second; and no suggestion beats a vague one — "Structure" helps nobody.
enum VisionTitlePolicy {
    /// Classification labels below this confidence produce no classification suggestion.
    /// Tunable: raise for fewer/safer suggestions, lower for more coverage.
    static let minClassificationConfidence: Float = 0.6

    /// Broad taxonomy ancestors that are never useful as a listing title. Vision's
    /// taxonomy is hierarchical, so confidence is systematically highest at generic
    /// nodes ("Structure" always outscores "Compact Disc" on confidence) — these are
    /// excluded outright rather than threshold-tuned away. Extend freely; identifiers
    /// are compared lowercased.
    static let genericLabelDenylist: Set<String> = [
        "structure", "material", "object", "objects", "indoor", "outdoor",
        "furniture", "container", "art", "design", "pattern", "texture",
        "still_life", "machine", "device", "instrument", "equipment", "tool",
        "product", "decoration", "adult", "person", "people", "room", "wall",
        "floor", "table", "text", "document", "rectangle", "circle", "line",
    ]

    /// Words that describe materials, surfaces, or photo composition rather than a
    /// sellable subject. An identifier whose tokens are ALL from this set is rejected
    /// even when compound — "wood_processed" (a photo's wooden background, reported
    /// 2026-07-14) is exactly as useless as "structure", and the compound-identifier
    /// preference below would otherwise actively favor it. Token-level so future
    /// taxonomy variants ("metal_brushed", "fabric_woven") are covered without
    /// enumerating every combination; "compact_disc" survives because "compact" and
    /// "disc" aren't material words.
    static let genericTokens: Set<String> = [
        "wood", "processed", "material", "metal", "plastic", "fabric", "paper",
        "cardboard", "glass", "stone", "concrete", "brick", "leather", "textile",
        "surface", "background", "texture", "pattern", "grain", "brushed",
        "woven", "polished", "painted", "abstract", "closeup", "macro", "blur",
        "light", "dark", "shadow",
    ]

    /// A Vision classification observation reduced to what the policy needs.
    struct Candidate {
        /// Raw Vision taxonomy identifier, e.g. "compact_disc".
        let identifier: String
        let confidence: Float
        /// Result of `hasMinimumRecall(0.01, forPrecision: 0.9)` — Apple's recommended
        /// filter for this hierarchical taxonomy.
        let passesPrecisionFilter: Bool
    }

    /// True when the identifier names a sellable subject rather than a generic
    /// concept, material, or photo-composition term.
    static func isDescriptiveIdentifier(_ identifier: String) -> Bool {
        let id = identifier.lowercased()
        guard !genericLabelDenylist.contains(id) else { return false }
        let tokens = id.split(separator: "_").map(String.init)
        guard !tokens.isEmpty else { return false }
        return !tokens.allSatisfy { genericTokens.contains($0) }
    }

    static func suggestion(classifications: [Candidate], ocrText: String?) -> String? {
        let eligible = classifications.filter {
            $0.passesPrecisionFilter
                && $0.confidence >= minClassificationConfidence
                && isDescriptiveIdentifier($0.identifier)
        }
        // Compound identifiers ("hot_air_balloon") outrank single words: in a
        // hierarchical taxonomy, multi-word identifiers are almost always leaves —
        // i.e. the descriptive answer. Confidence breaks ties within each group.
        if let best = eligible.max(by: { lhs, rhs in
            let lCompound = lhs.identifier.contains("_")
            let rCompound = rhs.identifier.contains("_")
            if lCompound != rCompound { return rCompound }
            return lhs.confidence < rhs.confidence
        }) {
            return humanReadableLabel(best.identifier)
        }
        if let ocr = ocrText?.trimmingCharacters(in: .whitespacesAndNewlines), !ocr.isEmpty {
            return ocr.capitalized
        }
        return nil
    }

    /// Turns a Vision taxonomy identifier (lowercase, often underscore-delimited, e.g.
    /// "hot_air_balloon") into a clean title-cased phrase ("Hot Air Balloon").
    static func humanReadableLabel(_ identifier: String) -> String {
        identifier
            .replacingOccurrences(of: "_", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }
}
