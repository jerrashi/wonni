//
//  Models.swift
//  wonni
//

import Foundation
import ImageIO
import Photos
import SwiftData
import UIKit

@Model
class Item {
    var id: UUID
    var createdAt: Date
    /// LEGACY — no longer written. Local photo bytes live in per-photo files now (see
    /// `localPhotoFilesByAsset` / DraftPhotoStore.swift for why). Kept in the schema so
    /// drafts created before 2026-09-30 can be read and migrated
    /// (`migrateLegacyPhotosIfNeeded`); empty for every migrated or newer draft.
    @Attribute(.externalStorage) var photosData: [Data]
    /// assetId -> file name in DraftPhotoStore, for photos whose bytes this draft keeps
    /// locally (camera shots, photos pulled from another device). Library-picked photos
    /// have no entry — they're read from PhotoKit. Keyed by assetId (not position), so
    /// reordering never touches it. Optional so SwiftData's lightweight migration can
    /// add the column to existing databases.
    var localPhotoFilesByAsset: [String: String]?
    var blurb: String
    var aiSuggestedTitle: String?
    var aiSuggestedPrice: Double?
    var aiSuggestedDescription: String?
    var userEditedTitle: String?
    var userEditedPrice: Double?
    var userEditedDescription: String?
    var originalUserTitleBeforeAI: String?
    var originalUserDescriptionBeforeAI: String?
    var buyerPaysShipping: Bool
    var handlingFee: Double
    var estimatedShippingDays: Int
    var weightLbs: Double?
    var lengthIn: Double?
    var widthIn: Double?
    var heightIn: Double?
    /// Per-listing eBay handling time override; nil inherits the account default
    /// (SellingSettings.handlingTimeDays). See ShippingInfo.handlingTimeDays.
    var handlingTimeDays: Int?
    /// Per-listing Facebook Marketplace overrides; nil inherits the account default
    /// (AppStorage `facebookOfferShipping` / `facebookHideFromFriends`, synced from
    /// users/{uid}/settings/facebookPosting). Optional so SwiftData's lightweight
    /// migration adds the columns without a migration plan. Mirrored to products/{id}
    /// as `facebookOfferShipping` / `facebookHideFromFriends`, which is where
    /// FacebookAutoPosterView reads them (the draft is gone by cross-post time).
    var facebookOfferShipping: Bool?
    var facebookHideFromFriends: Bool?
    /// Mercari Smart Pricing for this draft; nil = follow the Post menu / account
    /// setting (`MercariFormJS.resolveSmartPricing`). Optional for lightweight migration.
    var mercariSmartPricing: Bool?
    /// "Sell similar" carry-over from a draft made out of a pasted list
    /// (BulkTextDraftService): the eBay category id and item specifics copied
    /// from the best-matching live eBay listing. Mirrored to products/{id} as
    /// `ebayCategoryId` / `geminiItemSpecifics`, which is where ebayCreateListing
    /// reads them (category pinned over a taxonomy guess, specifics merged into
    /// the offer's aspects). nil for every other draft. Optional so SwiftData's
    /// lightweight migration adds the columns without a migration plan.
    var ebayCategoryId: String?
    var itemSpecifics: [String: String]?
    /// Photo chooser state for a list-made draft (2026-10-14). `photoMatch` is the
    /// server's grade of the automatic photo pick — "strong", "weak" or "none"; the
    /// tiles show a "Choose photos" badge on anything but "strong" (nil = a draft that
    /// never went through the list importer, or one made before this field: no badge).
    /// `photoSearchQuery` / `includedState` seed the chooser's eBay search, and
    /// `photoCandidatesData` is the JSON-encoded `[PhotoCandidate]` list the server
    /// returned with the proposal, so the sheet opens without a network call. All
    /// optional so SwiftData's lightweight migration adds the columns.
    var photoMatch: String?
    var photoSearchQuery: String?
    var includedState: String?
    var photoCandidatesData: Data?
    /// Where a list-made draft came from when its entry carried a product link
    /// (2026-10-15, `textToListings`): the page URL, its store ("amazon", "ebay",
    /// "aliexpress", "weverse", "web") and the price the page sells it for — the
    /// seller's COST, mirrored to `products/{id}.sourcePrice` / `.sourceUrl`, never a
    /// fallback for the asking price. Edited as "Paid" in the pencil sheet. Optional
    /// so SwiftData's lightweight migration adds the columns.
    var sourcePrice: Double?
    /// Auto-lower price (products/{id}.autoLower). All set, or all nil = off.
    var autoLowerAmount: Double?
    var autoLowerDays: Int?
    var autoLowerMinPrice: Double?
    var autoLower: AutoLowerSchedule? {
        get {
            guard let autoLowerAmount, let autoLowerDays, let autoLowerMinPrice else { return nil }
            return AutoLowerSchedule(amount: autoLowerAmount, everyDays: autoLowerDays, minPrice: autoLowerMinPrice)
        }
        set {
            autoLowerAmount = newValue?.amount
            autoLowerDays = newValue?.everyDays
            autoLowerMinPrice = newValue?.minPrice
        }
    }
    var sourceUrl: String?
    var sourceName: String?
    /// Units for sale. nil means 1 (the canonical default everywhere else: `listings.
    /// quantity`, `listing_shape.js`). Edited inline on the drafts screen; a pasted
    /// list's "x3" lands here too. Mirrored to `products/{id}.quantity`, which is what
    /// `postToWonni` and the sales cascade read. Optional so SwiftData's lightweight
    /// migration adds the column without a migration plan.
    var quantity: Int?
    var isDraft: Bool
    /// Local last-modified time, bumped alongside every `UploadManager.syncProductData`
    /// call. Compared against the shared `products/{id}` doc's own `updatedAt` to decide
    /// sync direction (last-write-wins) when a draft may have been edited on another
    /// client — see `UploadManager.pullProductIfNewer`. Property-level default (not just
    /// the init parameter) so SwiftData's lightweight migration can add this column to
    /// existing local databases without a custom migration plan.
    var updatedAt: Date = Date()
    var sourceAssetIdentifiers: [String]
    var tags: [String]
    /// 1-3 AI-suggested tags, kept apart from the seller's `tags` (products/{id}.suggestedTags,
    /// same field as the web). Saved into `tags` only when the seller taps + (2026-11-28).
    /// Property-level default for SwiftData's lightweight migration.
    var suggestedTags: [String] = []

    /// Tags left after removing the AI's old ones: the AI always wrote lowercase, so an
    /// all-lowercase tag is the AI's (see UploadManager.removeLegacyAITags).
    static func tagsWithoutLegacyAI(_ tags: [String]) -> [String] {
        tags.filter { $0 != $0.lowercased() }
    }
    var personalNote: String?
    /// Maps a photo's local asset identifier to its uploaded Storage path. Keyed by
    /// assetId (not position) so it stays correct across `movePhoto`/`removePhoto`/
    /// `insertPhoto` — a plain positional array would silently desync from
    /// `sourceAssetIdentifiers` the moment a photo is reordered.
    var firebasePhotoPathsByAsset: [String: String]?
    var firestoreListingId: String?
    var processedAt: Date?
    /// Snapshot of `sourceAssetIdentifiers` taken when AI processing completed. The
    /// process skip compares this as a SET against the current photos: reorders never
    /// re-bill the AI, but adding/removing a photo makes the draft eligible for
    /// re-processing (the photos are the AI's actual input). nil (pre-migration drafts)
    /// is treated as unchanged so existing processed drafts aren't re-billed.
    var processedPhotoIDs: [String]?
    /// "Don't rewrite this draft with AI." Set by the pasted-list import (its fields are
    /// already AI-written, from the text) and by the drafts overview's "Skip AI" action.
    /// Unlike `processedAt`, it survives a photo change: swapping a placeholder photo on
    /// a list-made draft must not send it back through photo identification. Honoured
    /// only while the draft still has a title and a price (see DraftAIProcessingPolicy)
    /// — an incomplete draft is processed normally. Optional for lightweight migration.
    var skipAIProcessing: Bool?
    /// The `products/{id}.source` of a product this draft was downloaded from or made by
    /// a server importer (weverse, aliexpress, text, …). Synced back as `source` so
    /// editing on the phone never relabels it "ios". nil = made here (source "ios").
    /// Optional for lightweight migration (2026-11-25).
    var importSource: String?
    /// Set the moment `UploadManager.publishDrafts` successfully writes this item's
    /// Firestore listing doc. Distinguishes "still an unpublished draft" from "kept alive
    /// locally only so a queued cross-post job can read its photos" (the item survives in
    /// SwiftData until the web-autofill queue drains). Delete flows meant for discarding an
    /// unpublished draft (`deleteDraftLocallyAndCloud`) must refuse to touch Firestore/Storage
    /// once this is set — the app's copy is already live, and further deletion has to go
    /// through the real delist flow (`ProfileView.deleteListing`), which also tears down
    /// cross-posted platforms. See github issue: bulk-deleting already-published drafts
    /// deleted the live listing while leaving it posted on eBay/Mercari.
    var publishedAt: Date?
    /// Set the moment the user confirms publish (before any network work starts).
    /// Cleared when `publishedAt` is set on Firestore success. On failure or app kill,
    /// stays `true` — items with `pendingPublish == true` but `publishedAt == nil` are
    /// "failed-to-publish" drafts, recovered by `sweepFailedPublishDrafts()` on next launch.
    /// Views that show the active draft queue (carousel, picker grid, AI processing list)
    /// exclude these items; `ProcessResultsOverviewView` retains them so the user can retry.
    var pendingPublish: Bool = false
    var visionTitle: String?
    /// True once the user tapped the vision-title suggestion chip to fill the title
    /// field. Vision output is never prefilled as editable text (it polluted the
    /// "user title" hint sent to Gemini); accepting the chip is a deliberate choice,
    /// so accepted text counts as a real user title. Rides to the published listing
    /// doc for model-quality analysis ("% of vision suggestions accepted").
    var visionTitleAccepted: Bool = false
    /// Which Gemini model / prompt revision produced this draft's AI output, as
    /// stamped by the identifyItem Cloud Function at process time. Captured on the
    /// draft (not looked up at publish) so a draft published days later still
    /// records the model that actually wrote its text.
    var aiModel: String?
    var aiPromptVersion: String?
    /// Number of "Undo AI edits" actions taken on this draft (title or description;
    /// a toast-Restore retracts one). Strong negative-quality signal per model.
    var aiUndoCount: Int = 0
    var isLocalPhotoOnly: Bool
    var aiSuggestedCategory: String?
    var aiSuggestedBrand: String?
    var condition: String? // Maps to ItemCondition rawValue

    init(id: UUID = UUID(), createdAt: Date = Date(), photosData: [Data] = [], blurb: String = "", buyerPaysShipping: Bool = true, handlingFee: Double = 0.0, estimatedShippingDays: Int = 3, weightLbs: Double? = nil, lengthIn: Double? = nil, widthIn: Double? = nil, heightIn: Double? = nil, handlingTimeDays: Int? = nil, isDraft: Bool = true, updatedAt: Date = Date(), sourceAssetIdentifiers: [String] = [], tags: [String] = [], personalNote: String? = nil, firebasePhotoPathsByAsset: [String: String]? = nil, firestoreListingId: String? = nil, processedAt: Date? = nil, visionTitle: String? = nil, isLocalPhotoOnly: Bool = false, originalUserTitleBeforeAI: String? = nil, originalUserDescriptionBeforeAI: String? = nil, aiSuggestedCategory: String? = nil, aiSuggestedBrand: String? = nil, condition: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.photosData = photosData
        self.blurb = blurb
        self.buyerPaysShipping = buyerPaysShipping
        self.handlingFee = handlingFee
        self.estimatedShippingDays = estimatedShippingDays
        self.weightLbs = weightLbs
        self.lengthIn = lengthIn
        self.widthIn = widthIn
        self.heightIn = heightIn
        self.handlingTimeDays = handlingTimeDays
        self.isDraft = isDraft
        self.updatedAt = updatedAt
        self.sourceAssetIdentifiers = sourceAssetIdentifiers
        self.tags = tags
        self.personalNote = personalNote
        self.firebasePhotoPathsByAsset = firebasePhotoPathsByAsset
        self.firestoreListingId = firestoreListingId
        self.processedAt = processedAt
        self.visionTitle = visionTitle
        self.isLocalPhotoOnly = isLocalPhotoOnly
        self.originalUserTitleBeforeAI = originalUserTitleBeforeAI
        self.originalUserDescriptionBeforeAI = originalUserDescriptionBeforeAI
        self.aiSuggestedCategory = aiSuggestedCategory
        self.aiSuggestedBrand = aiSuggestedBrand
        self.condition = condition
    }

    /// Marked by `UploadManager.deleteDraftLocallyAndCloud` the instant a delete is
    /// requested — a `modelContext != nil` check turned out NOT to reliably reflect
    /// deletion in practice, so this is the one signal `image(for:)` actually trusts.
    /// `nonisolated(unsafe)` because every reader/writer is on the main thread (SwiftUI
    /// view bodies, `@MainActor` UploadManager) by construction, just not provably so to
    /// the compiler across this static/instance-method boundary.
    nonisolated(unsafe) static var deletedIDs: Set<UUID> = []

    /// Decoded-thumbnail cache for `thumbnail(for:)`. Keyed by "\(item.id)-\(assetId)":
    /// the bytes behind an assetId never change after insertion, so entries only need
    /// explicit eviction in `removePhoto`.
    /// `nonisolated(unsafe)` for the same reason as `deletedIDs`: all access is
    /// main-thread by construction (view bodies), and NSCache is thread-safe anyway.
    nonisolated(unsafe) private static let thumbnailCache = NSCache<NSString, UIImage>()

    /// Max pixel dimension for cached thumbnails: 160pt (largest on-screen use,
    /// DraftPhotoEditModal) at 3x. One tier keeps every view sharing one cache entry.
    private static let thumbnailMaxPixel = 480

    // MARK: Local photo bytes

    /// Full-resolution bytes this draft keeps locally for a photo; nil for photos that
    /// live only in the photo library.
    func photoData(for assetId: String) -> Data? {
        // A SwiftUI row can still be mid-render against a just-deleted Item — e.g. List's
        // own swipe-to-delete removal animation, or a sibling carousel/stack view driven
        // by an independent @Query, re-evaluating a row's body a beat after the underlying
        // SwiftData delete commits. Reading attributes on a detached object crashes with
        // "backing data was detached from a context without resolving attribute faults."
        // Checking `Item.deletedIDs` here is the one choke point that protects every
        // caller regardless of which view rendered it or render timing.
        guard !Item.deletedIDs.contains(id) else { return nil }
        if let fileName = localPhotoFilesByAsset?[assetId] {
            return DraftPhotoStore.read(itemID: id, fileName: fileName)
        }
        return legacyPhotoData(for: assetId)
    }

    /// Every locally-stored photo keyed by assetId.
    func localPhotoDataByAsset() -> [String: Data] {
        guard !Item.deletedIDs.contains(id) else { return [:] }
        var result: [String: Data] = [:]
        let itemID = id
        for (assetId, fileName) in localPhotoFilesByAsset ?? [:] {
            result[assetId] = DraftPhotoStore.read(itemID: itemID, fileName: fileName)
        }
        let blobs = photosData
        if !blobs.isEmpty {
            let indexes = LegacyDraftPhotos.blobIndexByAsset(assetIds: sourceAssetIdentifiers, blobCount: blobs.count)
            for (assetId, idx) in indexes where result[assetId] == nil {
                result[assetId] = blobs[idx]
            }
        }
        return result
    }

    /// Stores local bytes for a photo (one already in, or about to be added to,
    /// `sourceAssetIdentifiers`). On a write failure (disk full) the bytes are dropped
    /// and the photo falls back to the photo library like a picked one.
    func setLocalPhoto(_ data: Data, for assetId: String) {
        do {
            let fileName = try DraftPhotoStore.write(data, itemID: id)
            var files = localPhotoFilesByAsset ?? [:]
            if let replaced = files[assetId] { DraftPhotoStore.delete(itemID: id, fileName: replaced) }
            files[assetId] = fileName
            localPhotoFilesByAsset = files
            isLocalPhotoOnly = true
        } catch {
            print("[Item] Couldn't store local photo \(assetId) for draft \(id): \(error)")
        }
    }

    /// Drops everything this draft stored locally. Call wherever a draft is deleted,
    /// while the object is still attached.
    func discardLocalPhotos() {
        DraftPhotoStore.deleteAll(itemID: id)
        localPhotoFilesByAsset = nil
        photosData = []
    }

    /// Moves bytes still held in the legacy `photosData` array out to files. Returns
    /// true if this draft changed (the caller saves). No-op for migrated/new drafts.
    /// All-or-nothing: if a file write fails the legacy array is left intact, and the
    /// legacy branches in the mutators below keep it consistent.
    @discardableResult
    func migrateLegacyPhotosIfNeeded() -> Bool {
        guard !Item.deletedIDs.contains(id) else { return false }
        let blobs = photosData
        guard !blobs.isEmpty else { return false }
        let indexes = LegacyDraftPhotos.blobIndexByAsset(assetIds: sourceAssetIdentifiers, blobCount: blobs.count)
        if indexes.isEmpty {
            // Can't tell which photo each blob belongs to. Every photo with a real
            // library id is served by PhotoKit, so the blobs are dead weight — unless a
            // `local_temp_` photo is involved, whose only copy may be in there.
            guard !sourceAssetIdentifiers.contains(where: { $0.hasPrefix("local_temp_") }) else { return false }
            photosData = []
            return true
        }
        let itemID = id
        var written: [String: String] = [:]
        do {
            for (assetId, idx) in indexes {
                written[assetId] = try DraftPhotoStore.write(blobs[idx], itemID: itemID)
            }
        } catch {
            print("[Item] Legacy photo migration failed for draft \(itemID): \(error)")
            for fileName in written.values { DraftPhotoStore.delete(itemID: itemID, fileName: fileName) }
            return false
        }
        localPhotoFilesByAsset = (localPhotoFilesByAsset ?? [:]).merging(written) { current, _ in current }
        photosData = []
        return true
    }

    private func legacyPhotoData(for assetId: String) -> Data? {
        let blobs = photosData
        guard !blobs.isEmpty,
              let idx = LegacyDraftPhotos.blobIndexByAsset(assetIds: sourceAssetIdentifiers, blobCount: blobs.count)[assetId]
        else { return nil }
        return blobs[idx]
    }

    // MARK: Thumbnails

    /// Cached, downsampled thumbnail for list/grid display. Decodes synchronously on a
    /// cache miss, and only knows about locally-stored bytes (nil for library-picked
    /// photos). Views should use `DraftThumbnailView` (Views/DraftThumbnailView.swift)
    /// instead, which keeps the work off the main thread via `cachedThumbnailOnly` +
    /// `loadThumbnailAsync` and handles both photo sources — every draft screen was
    /// migrated to it 2026-09-30.
    func thumbnail(for assetId: String) -> UIImage? {
        guard !Item.deletedIDs.contains(id) else { return nil }
        let key = "\(id)-\(assetId)" as NSString
        if let cached = Item.thumbnailCache.object(forKey: key) { return cached }
        guard let data = photoData(for: assetId),
              let thumb = Item.decodeThumbnail(.data(data)) else { return nil }
        Item.thumbnailCache.setObject(thumb, forKey: key)
        return thumb
    }

    /// Cache-only read, no decode — the fast path `DraftThumbnailView` checks before
    /// falling back to a placeholder + `loadThumbnailAsync`.
    func cachedThumbnailOnly(for assetId: String) -> UIImage? {
        guard !Item.deletedIDs.contains(id) else { return nil }
        return Item.thumbnailCache.object(forKey: "\(id)-\(assetId)" as NSString)
    }

    /// Where a thumbnail's bytes come from. `.file` is read on the background queue;
    /// `.photoLibrary` means the draft holds no local bytes for the photo.
    private enum ThumbnailSource {
        case file(URL)
        case data(Data)
        case photoLibrary
    }

    /// The actual decode. No SwiftData object access here, so it's safe to call from a
    /// background queue (model properties themselves are NOT safe to touch off the main
    /// actor — `loadThumbnailAsync` resolves the source on the main actor first).
    private static func decodeThumbnail(_ source: ThumbnailSource) -> UIImage? {
        let imageSource: CGImageSource?
        switch source {
        case .file(let url): imageSource = CGImageSourceCreateWithURL(url as CFURL, nil)
        case .data(let data): imageSource = CGImageSourceCreateWithData(data as CFData, nil)
        case .photoLibrary: imageSource = nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Item.thumbnailMaxPixel
        ]
        guard let imageSource,
              let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    /// Cache-miss path for `DraftThumbnailView`: works out where the photo's bytes are
    /// on the main actor (SwiftData model properties aren't safe to touch off it), then
    /// reads and decodes on a background queue so neither the file read nor the ImageIO
    /// work blocks the main thread. Populates the same NSCache `thumbnail(for:)` reads.
    ///
    /// `@MainActor` is load-bearing: a plain `async` method on a non-actor class runs
    /// on the global executor no matter who awaits it, so without the annotation the
    /// model reads below happened OFF the main thread.
    @MainActor
    func loadThumbnailAsync(for assetId: String) async -> UIImage? {
        guard !Item.deletedIDs.contains(id) else { return nil }
        // Captured before the await — `id` itself can fault once the item is deleted.
        let itemID = id
        let key = "\(itemID)-\(assetId)"
        if let cached = Item.thumbnailCache.object(forKey: key as NSString) { return cached }

        let load: Task<UIImage?, Never>
        if let inFlight = Item.thumbnailLoads[key] {
            // Already loading (another cell, or `prewarmThumbnail` at capture time).
            load = inFlight
        } else {
            let source: ThumbnailSource
            if let fileName = localPhotoFilesByAsset?[assetId] {
                source = .file(DraftPhotoStore.url(itemID: itemID, fileName: fileName))
            } else if let legacy = legacyPhotoData(for: assetId) {
                source = .data(legacy)
            } else {
                source = .photoLibrary
            }
            load = Item.startThumbnailLoad(key: key, source: source, assetId: assetId)
        }
        let thumb = await load.value
        guard !Item.deletedIDs.contains(itemID) else { return nil } // deleted while loading
        return thumb
    }

    /// Decodes a just-captured photo's thumbnail straight from the bytes the camera
    /// handed over, before the carousel asks for it — so the new shot's cell never has
    /// to read it back from disk.
    @MainActor
    static func prewarmThumbnail(itemID: UUID, assetId: String, data: Data) {
        let key = "\(itemID)-\(assetId)"
        guard thumbnailCache.object(forKey: key as NSString) == nil, thumbnailLoads[key] == nil else { return }
        _ = startThumbnailLoad(key: key, source: .data(data), assetId: assetId)
    }

    /// In-flight loads keyed like `thumbnailCache`, so concurrent requests for the same
    /// photo share one decode.
    @MainActor private static var thumbnailLoads: [String: Task<UIImage?, Never>] = [:]

    /// Own queue rather than `Task.detached`: the PhotoKit request below is synchronous
    /// and can wait on iCloud, which must not tie up the cooperative thread pool.
    private static let thumbnailQueue = DispatchQueue(
        label: "wonni.item-thumbnails", qos: .userInitiated, attributes: .concurrent)

    @MainActor
    private static func startThumbnailLoad(key: String, source: ThumbnailSource, assetId: String) -> Task<UIImage?, Never> {
        let task = Task<UIImage?, Never> { @MainActor in
            let thumb: UIImage? = await withCheckedContinuation { continuation in
                thumbnailQueue.async {
                    // Local bytes first; the library is the fallback for photos with
                    // none (or whose bytes won't decode).
                    continuation.resume(returning: decodeThumbnail(source) ?? photoLibraryThumbnail(assetId: assetId))
                }
            }
            if let thumb { thumbnailCache.setObject(thumb, forKey: key as NSString) }
            thumbnailLoads[key] = nil
            return thumb
        }
        thumbnailLoads[key] = task
        return task
    }

    /// Thumbnail for a photo that lives only in the photo library. Blocking — call from
    /// `thumbnailQueue` only. `isSynchronous` guarantees exactly one callback.
    private static func photoLibraryThumbnail(assetId: String) -> UIImage? {
        guard !assetId.hasPrefix("local_temp_"),
              let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil).firstObject else {
            return nil
        }
        let options = PHImageRequestOptions()
        options.isSynchronous = true
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        let side = CGFloat(thumbnailMaxPixel)
        var result: UIImage?
        PHImageManager.default().requestImage(
            for: asset, targetSize: CGSize(width: side, height: side),
            contentMode: .aspectFill, options: options
        ) { image, _ in
            result = image
        }
        return result
    }

    /// Full-resolution image from the draft's local bytes (upload/publish/AI paths).
    func image(for assetId: String) -> UIImage? {
        photoData(for: assetId).flatMap { UIImage(data: $0) }
    }

    // MARK: Photo order & membership

    /// `sourceAssetIdentifiers` reflects the user's current photo order (drag-to-reorder
    /// mutates it directly); this resolves that order into Storage paths via the
    /// assetId-keyed map, so publish/cover-photo logic always matches what's on screen.
    var orderedFirebasePhotoPaths: [String] {
        sourceAssetIdentifiers.compactMap { firebasePhotoPathsByAsset?[$0] }
    }

    // The mutators below first move any legacy `photosData` out to files. The
    // `!photosData.isEmpty` branches only run if that migration failed (disk full) and
    // keep the positional legacy array in step, exactly as before.

    func movePhoto(from: Int, to: Int) {
        migrateLegacyPhotosIfNeeded()
        var ids = sourceAssetIdentifiers
        ids.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        sourceAssetIdentifiers = ids

        if isLocalPhotoOnly && from < photosData.count && to < photosData.count {
            var data = photosData
            data.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
            photosData = data
        }
        // Nothing else to do — local files and Storage paths are keyed by assetId.
    }

    /// Applies a new photo order (a permutation of the current photos).
    func reorderPhotos(to newOrder: [String]) {
        migrateLegacyPhotosIfNeeded()
        let legacy = photosData
        if !legacy.isEmpty {
            let oldOrder = sourceAssetIdentifiers
            photosData = newOrder.compactMap { assetId in
                oldOrder.firstIndex(of: assetId).flatMap { $0 < legacy.count ? legacy[$0] : nil }
            }
        }
        sourceAssetIdentifiers = newOrder
    }

    /// Removes a photo from this draft. Returns the local photo bytes (if this draft
    /// keeps them locally) and the photo's uploaded Storage path (if it had one), so
    /// callers can either re-insert both elsewhere (cross-draft move) or delete the
    /// Storage path for good (permanent removal).
    @discardableResult
    func removePhoto(assetId: String) -> (data: Data?, firebasePhotoPath: String?) {
        migrateLegacyPhotosIfNeeded()
        guard let idx = sourceAssetIdentifiers.firstIndex(of: assetId) else { return (nil, nil) }
        sourceAssetIdentifiers.remove(at: idx)
        Item.thumbnailCache.removeObject(forKey: "\(id)-\(assetId)" as NSString)
        let path = firebasePhotoPathsByAsset?.removeValue(forKey: assetId)

        if let fileName = localPhotoFilesByAsset?[assetId] {
            let data = DraftPhotoStore.read(itemID: id, fileName: fileName)
            DraftPhotoStore.delete(itemID: id, fileName: fileName)
            localPhotoFilesByAsset?.removeValue(forKey: assetId)
            return (data, path)
        }
        if isLocalPhotoOnly && idx < photosData.count {
            return (photosData.remove(at: idx), path)
        }
        return (nil, path)
    }

    /// Inserts a photo into this draft. Pass `firebasePhotoPath` when relocating an
    /// already-uploaded photo from another draft, so the map continues to resolve it —
    /// note the underlying Storage object still physically lives under the source
    /// draft's listing ID until/unless it's explicitly re-uploaded.
    func insertPhoto(assetId: String, data: Data?, at index: Int, firebasePhotoPath: String? = nil) {
        migrateLegacyPhotosIfNeeded()
        let hasLegacy = !photosData.isEmpty
        if index >= sourceAssetIdentifiers.count {
            sourceAssetIdentifiers.append(assetId)
            if hasLegacy, let data { photosData.append(data) }
        } else {
            sourceAssetIdentifiers.insert(assetId, at: index)
            if hasLegacy, let data { photosData.insert(data, at: index) }
        }
        if !hasLegacy, let data {
            setLocalPhoto(data, for: assetId)
        }
        if let firebasePhotoPath {
            if firebasePhotoPathsByAsset == nil { firebasePhotoPathsByAsset = [:] }
            firebasePhotoPathsByAsset?[assetId] = firebasePhotoPath
        }
    }
}

enum Platform: String, Codable {
    case ebay = "eBay"
    case etsy = "Etsy"
    case mercari = "Mercari"
    case facebook = "Facebook Marketplace"
}

@Model
class Listing {
    var id: UUID
    var item: Item?
    var platform: Platform
    var platformListingId: String?
    var status: String
    var listedPrice: Double
    var listedDate: Date?
    var soldDate: Date?
    var views: Int
    var likes: Int
    
    init(id: UUID = UUID(), item: Item? = nil, platform: Platform, platformListingId: String? = nil, status: String = "drafted", listedPrice: Double = 0.0, listedDate: Date? = nil, soldDate: Date? = nil, views: Int = 0, likes: Int = 0) {
        self.id = id
        self.item = item
        self.platform = platform
        self.platformListingId = platformListingId
        self.status = status
        self.listedPrice = listedPrice
        self.listedDate = listedDate
        self.soldDate = soldDate
        self.views = views
        self.likes = likes
    }
}

@Model
class Expense {
    var id: UUID
    var date: Date
    var title: String
    var amount: Double
    var category: String
    @Attribute(.externalStorage) var receiptPhotoData: Data?
    
    init(id: UUID = UUID(), date: Date = Date(), title: String, amount: Double, category: String, receiptPhotoData: Data? = nil) {
        self.id = id
        self.date = date
        self.title = title
        self.amount = amount
        self.category = category
        self.receiptPhotoData = receiptPhotoData
    }
}

@Model
class Mileage {
    var id: UUID
    var date: Date
    var title: String
    var miles: Double

    init(id: UUID = UUID(), date: Date = Date(), title: String, miles: Double) {
        self.id = id
        self.date = date
        self.title = title
        self.miles = miles
    }
}

/// Pure policy for whether a draft's AI processing can be skipped. Factored out of
/// `UploadManager.processDrafts` so the set-comparison semantics are unit-testable
/// (see DraftAIProcessingPolicyTests).
enum DraftAIProcessingPolicy {
    /// Skip when the draft was processed before AND its photo set is unchanged.
    /// Compared as a Set: reordering photos (e.g. changing the cover) never re-bills
    /// the AI, but adding, removing, or swapping a photo changes the AI's actual
    /// input, so those drafts are re-processed. A nil snapshot means the draft was
    /// processed before `processedPhotoIDs` existed — treated as unchanged so
    /// pre-migration drafts aren't re-billed.
    ///
    /// `skipRequested` (Item.skipAIProcessing — list-made drafts and the "Skip AI"
    /// action) skips regardless of photos, but only while the draft `isComplete`
    /// (`missingFields` is empty): an incomplete draft still gets the normal AI pass,
    /// so there is exactly one enrichment path and nothing publishes half-filled.
    static func shouldSkip(processedAt: Date?, processedPhotoIDs: [String]?, currentPhotoIDs: [String], skipRequested: Bool = false, isComplete: Bool = true) -> Bool {
        if skipRequested && isComplete { return true }
        guard processedAt != nil else { return false }
        guard let snapshot = processedPhotoIDs else { return true }
        return Set(snapshot) == Set(currentPhotoIDs)
    }

    /// What a draft still lacks to be listed without AI, in user terms. Empty = complete.
    /// Everything the AI pass would otherwise fill counts: title, description, price,
    /// shipping weight and box size, and a category. A title and price alone are NOT
    /// enough (decided 2026-10-03) — such a draft still gets the normal AI pass, which
    /// fills the rest and keeps the user's own text as hints.
    static func missingFields(_ fields: ListingFields) -> [String] {
        func blank(_ text: String?) -> Bool {
            (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        func unset(_ number: Double?) -> Bool { (number ?? 0) <= 0 }
        var missing: [String] = []
        if blank(fields.title) { missing.append("title") }
        if blank(fields.description) { missing.append("description") }
        if unset(fields.price) { missing.append("price") }
        if unset(fields.weightLbs) { missing.append("shipping weight") }
        if unset(fields.lengthIn) || unset(fields.widthIn) || unset(fields.heightIn) { missing.append("box size") }
        if blank(fields.category) { missing.append("category") }
        return missing
    }

    /// The values `missingFields` checks, as publishing would read them.
    struct ListingFields {
        var title: String?
        var description: String?
        var price: Double?
        var weightLbs: Double?
        var lengthIn: Double?
        var widthIn: Double?
        var heightIn: Double?
        var category: String?
    }

    /// `missingFields` for a draft, reading each value the way publishing does
    /// (the user's edit wins over the AI suggestion).
    static func missingFields(for draft: Item) -> [String] {
        missingFields(ListingFields(
            title: draft.userEditedTitle ?? draft.aiSuggestedTitle,
            description: draft.userEditedDescription ?? draft.aiSuggestedDescription,
            price: draft.userEditedPrice ?? draft.aiSuggestedPrice,
            weightLbs: draft.weightLbs, lengthIn: draft.lengthIn, widthIn: draft.widthIn, heightIn: draft.heightIn,
            category: draft.ebayCategoryId ?? draft.aiSuggestedCategory
        ))
    }
}

// MARK: - Pending draft edits (2026-11-20)

/// Everything the Edit screen (`DraftEditSheet`) lets the seller change on a draft, as
/// the strings and toggles the form shows. A plain value so it can be saved as a
/// `PendingDraftEdit` while the screen is open and compared against the draft.
/// Photos are not in here: they are files on disk, staged in `DraftPhotoEdit`.
struct DraftEditFields: Codable, Equatable {
    var title = ""
    var priceText = ""
    var paidText = ""
    var quantityText = "1"
    var description = ""
    var personalNote = ""
    var buyerPaysShipping = true
    var handlingFee = ""
    var estimatedDays = ""
    /// nil = not set: AI picks it when the draft is processed (Optional since
    /// 2026-12-10; a pending edit saved with a value still decodes).
    var condition: ItemCondition?
    var tagsText = ""
    /// Optional so a PendingDraftEdit saved by an older build still decodes.
    var suggestedTags: [String]?
    /// nil = the account's default (see Item.facebookOfferShipping).
    var facebookOfferShipping: Bool?
    var facebookHideFromFriends: Bool?
    /// nil until touched (the toggle shows the account value).
    var mercariSmartPricing: Bool?
    var weightText = ""
    var lengthText = ""
    var widthText = ""
    var heightText = ""
    /// nil = inherit the account's default handling time at publish time.
    var handlingTimeDays: Int?
    /// More details (One Edit screen, 2026-12-10). Optional so a PendingDraftEdit saved
    /// by an older build still decodes; the form treats nil as "".
    var brand: String?
    var category: String?
    /// Auto-lower price rows; nil = off.
    var autoLower: AutoLowerFields?
    /// Why the auto-lower rows can't be saved yet, or nil.
    var autoLowerError: String? { autoLower?.error(price: price) }

    init() {}

    /// The form as it reads when opened on a posted listing (Edit Listing). `paid` lives
    /// on products/{id}.sourcePrice, which the listing doc doesn't carry.
    init(listing: UserListing, paid: Double?) {
        title = listing.customTitle ?? ""
        priceText = listing.price.map { String(format: "%.2f", $0) } ?? ""
        paidText = paid.map { String(format: "%.2f", $0) } ?? ""
        quantityText = String(max(1, listing.quantity ?? 1))
        description = listing.customDescription ?? ""
        personalNote = listing.personalNote ?? ""
        condition = listing.condition
        let ship = listing.shippingInfo
        buyerPaysShipping = ship?.buyerPaysShipping ?? true
        handlingFee = (ship?.handlingFee ?? 0) > 0 ? String(format: "%.2f", ship?.handlingFee ?? 0) : ""
        estimatedDays = "\(ship?.estimatedShippingDays ?? 3)"
        handlingTimeDays = ship?.handlingTimeDays
        tagsText = (listing.tags ?? []).joined(separator: ", ")
        mercariSmartPricing = listing.mercariSmartPricing
        weightText = ship?.weightLbs.map { String(format: "%.2f", $0) } ?? ""
        lengthText = ship?.packageDimensions.map { String(format: "%.2f", $0.lengthIn) } ?? ""
        widthText = ship?.packageDimensions.map { String(format: "%.2f", $0.widthIn) } ?? ""
        heightText = ship?.packageDimensions.map { String(format: "%.2f", $0.heightIn) } ?? ""
        brand = listing.brand ?? ""
        category = listing.category ?? ""
    }

    /// The listing as it reads after Save, for the Profile list until the server's copy
    /// arrives (step 3: the app no longer writes listings/{id}; productUpdate does).
    func applied(to listing: UserListing, photoPaths: [String]) -> UserListing {
        var out = listing
        out.customTitle = title.trimmingCharacters(in: .whitespaces)
        out.customDescription = description.trimmingCharacters(in: .whitespaces)
        out.price = price.flatMap { $0 > 0 ? $0 : nil } ?? listing.price
        out.quantity = quantity
        if let condition { out.condition = condition }
        out.brand = trimmedBrand
        out.category = trimmedCategory
        out.tags = tags
        let note = personalNote.trimmingCharacters(in: .whitespaces)
        out.personalNote = note.isEmpty ? nil : note
        out.photoPaths = photoPaths
        out.coverPhotoPath = photoPaths.first
        out.shippingInfo = ShippingInfo(
            buyerPaysShipping: buyerPaysShipping,
            handlingFee: buyerPaysShipping ? 0 : (Self.money(handlingFee) ?? 0),
            estimatedShippingDays: Int(estimatedDays) ?? 3,
            weightLbs: weightLbs,
            packageDimensions: packageDimensions,
            handlingTimeDays: handlingTimeDays
        )
        return out
    }

    // Parsed values, shared by both save paths.
    var price: Double? { Self.number(priceText) }
    var paid: Double? { Self.number(paidText) }
    var quantity: Int { max(1, Int(quantityText.filter(\.isNumber)) ?? 1) }
    var tags: [String] { Self.splitTags(tagsText) }
    var weightLbs: Double? { Self.number(weightText) }
    var packageDimensions: PackageDimensions? {
        guard let length = Self.number(lengthText), let width = Self.number(widthText),
              let height = Self.number(heightText) else { return nil }
        return PackageDimensions(lengthIn: length, widthIn: width, heightIn: height)
    }
    var trimmedBrand: String? { Self.nonEmpty(brand) }
    var trimmedCategory: String? { Self.nonEmpty(category) }

    /// "$12.50" / "12.5" → 12.5; nil when there's no number.
    static func money(_ text: String) -> Double? { number(text) }

    private static func nonEmpty(_ text: String?) -> String? {
        let trimmed = (text ?? "").trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The form as it reads when opened on `item` with nothing typed yet.
    init(item: Item) {
        title = item.userEditedTitle ?? item.aiSuggestedTitle ?? ""
        priceText = item.userEditedPrice.map { String(format: "%.2f", $0) } ?? ""
        paidText = item.sourcePrice.map { String(format: "%.2f", $0) } ?? ""
        quantityText = String(max(1, item.quantity ?? 1))
        description = item.userEditedDescription ?? item.aiSuggestedDescription ?? ""
        personalNote = item.personalNote ?? ""
        condition = item.condition.flatMap(ItemCondition.init(rawValue:))
        buyerPaysShipping = item.buyerPaysShipping
        handlingFee = item.handlingFee > 0 ? String(format: "%.2f", item.handlingFee) : ""
        estimatedDays = "\(item.estimatedShippingDays)"
        handlingTimeDays = item.handlingTimeDays
        tagsText = item.tags.joined(separator: ", ")
        suggestedTags = item.suggestedTags
        facebookOfferShipping = item.facebookOfferShipping
        facebookHideFromFriends = item.facebookHideFromFriends
        mercariSmartPricing = item.mercariSmartPricing
        weightText = item.weightLbs.map { String(format: "%.2f", $0) } ?? ""
        lengthText = item.lengthIn.map { String(format: "%.2f", $0) } ?? ""
        widthText = item.widthIn.map { String(format: "%.2f", $0) } ?? ""
        heightText = item.heightIn.map { String(format: "%.2f", $0) } ?? ""
        brand = item.aiSuggestedBrand ?? ""
        category = item.aiSuggestedCategory ?? ""
        autoLower = item.autoLower.map(AutoLowerFields.init)
    }

    /// Suggestions not already among the typed tags (case-insensitive).
    var visibleSuggestedTags: [String] {
        let typed = Set(Self.splitTags(tagsText).map { $0.lowercased() })
        return (suggestedTags ?? []).filter { !typed.contains($0.lowercased()) }
    }

    /// + on a suggestion: append it to the typed tags and drop it from the suggestions.
    mutating func keepSuggestedTag(_ tag: String) {
        var typed = Self.splitTags(tagsText)
        if !typed.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) { typed.append(tag) }
        tagsText = typed.joined(separator: ", ")
        suggestedTags = (suggestedTags ?? []).filter { $0 != tag }
    }

    /// x on a suggestion: dismiss it for this draft.
    mutating func dropSuggestedTag(_ tag: String) {
        suggestedTags = (suggestedTags ?? []).filter { $0 != tag }
    }

    static func splitTags(_ text: String) -> [String] {
        text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private static func number(_ text: String) -> Double? {
        Double(text.filter { $0.isNumber || $0 == "." })
    }

    /// Writes the form into the draft (Save). Editing an AI-changed title/description
    /// counts as taking ownership, same as the inline edits on Review: a real change
    /// retires the AI word-diff.
    func apply(to item: Item) {
        if item.originalUserTitleBeforeAI != nil,
           title != (item.userEditedTitle ?? item.aiSuggestedTitle ?? "") {
            item.originalUserTitleBeforeAI = nil
        }
        if item.originalUserDescriptionBeforeAI != nil,
           description != (item.userEditedDescription ?? item.aiSuggestedDescription ?? "") {
            item.originalUserDescriptionBeforeAI = nil
        }
        item.userEditedTitle = title.isEmpty ? nil : title
        item.userEditedPrice = Self.number(priceText)
        item.sourcePrice = Self.number(paidText)
        item.autoLower = autoLower?.schedule
        let quantity = Int(quantityText.filter(\.isNumber)) ?? 1
        item.quantity = quantity > 1 ? quantity : nil   // nil = 1 everywhere else
        item.userEditedDescription = description.isEmpty ? nil : description
        item.personalNote = personalNote.isEmpty ? nil : personalNote
        item.condition = condition?.rawValue
        item.buyerPaysShipping = buyerPaysShipping
        item.handlingFee = Self.number(handlingFee) ?? 0
        item.estimatedShippingDays = Int(estimatedDays) ?? 3
        item.handlingTimeDays = handlingTimeDays
        item.facebookOfferShipping = facebookOfferShipping
        item.facebookHideFromFriends = facebookHideFromFriends
        item.mercariSmartPricing = mercariSmartPricing
        item.tags = tagsText.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        item.suggestedTags = suggestedTags ?? item.suggestedTags
        item.weightLbs = Self.number(weightText)
        item.lengthIn = Self.number(lengthText)
        item.widthIn = Self.number(widthText)
        item.heightIn = Self.number(heightText)
        // nil = an older pending edit that never showed these fields: leave the draft's.
        if brand != nil { item.aiSuggestedBrand = trimmedBrand }
        if category != nil { item.aiSuggestedCategory = trimmedCategory }
    }
}

/// The Edit screen's unsaved changes for one draft (user decision 2026-11-20): every
/// keystroke lands here, never on the draft. Save copies it into the draft and deletes
/// it; Cancel deletes it. If the app closes with the screen open, the row survives and
/// the Sell tab reopens that Edit screen with the changes loaded (`SellResume`).
@Model
final class PendingDraftEdit {
    @Attribute(.unique) var draftID: UUID
    var fieldsData: Data
    var updatedAt: Date

    init(draftID: UUID, fields: DraftEditFields) {
        self.draftID = draftID
        self.fieldsData = (try? JSONEncoder().encode(fields)) ?? Data()
        self.updatedAt = Date()
    }

    var fields: DraftEditFields? {
        try? JSONDecoder().decode(DraftEditFields.self, from: fieldsData)
    }

    /// Upserts the pending copy, or removes it when the form matches the draft again
    /// (so opening Edit and changing nothing leaves nothing to resume).
    static func record(_ fields: DraftEditFields, for item: Item, in context: ModelContext) {
        let existing = find(item.id, in: context)
        if fields == DraftEditFields(item: item) {
            if let existing { context.delete(existing) }
        } else if let existing {
            existing.fieldsData = (try? JSONEncoder().encode(fields)) ?? existing.fieldsData
            existing.updatedAt = Date()
        } else {
            context.insert(PendingDraftEdit(draftID: item.id, fields: fields))
        }
        try? context.save()
    }

    static func find(_ draftID: UUID, in context: ModelContext) -> PendingDraftEdit? {
        var descriptor = FetchDescriptor<PendingDraftEdit>(predicate: #Predicate { $0.draftID == draftID })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    static func discard(_ draftID: UUID, in context: ModelContext) {
        if let existing = find(draftID, in: context) {
            context.delete(existing)
            try? context.save()
        }
    }
}
