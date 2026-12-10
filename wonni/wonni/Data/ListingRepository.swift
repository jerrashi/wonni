//
//  ListingRepository.swift
//  wonni
//
//  Created by Antigravity on 5/7/25.
//

import Foundation
import FirebaseFirestore
import FirebaseAuth
import FirebaseFunctions

class ListingRepository: ObservableObject {
    static let shared = ListingRepository()
    
    private let db = Firestore.firestore()
    private let listingsCollection = "listings"
    
    /// Saves a draft listing to Firestore.
    /// If the listing already has an ID, it updates the existing document.
    /// Otherwise, it creates a new document.
    func saveDraft(_ listing: UserListing) async throws -> String {
        print("[ListingRepository] saveDraft called for listing \(listing.id ?? "new")")
        guard let userId = Auth.auth().currentUser?.uid else {
            print("[ListingRepository] ERROR: User not authenticated")
            throw NSError(domain: "ListingRepository", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
        }

        var listingToSave = listing
        listingToSave.userId = userId
        listingToSave.updatedAt = Timestamp(date: Date())

        if listingToSave.createdAt == nil {
            listingToSave.createdAt = Timestamp(date: Date())
        }

        // Ensure active listings always have publishedAt set
        if listingToSave.status == .active && listingToSave.publishedAt == nil {
            listingToSave.publishedAt = Timestamp(date: Date())
        }

        do {
            if let id = listing.id {
                print("[ListingRepository] Updating existing document: \(id)")
                try db.collection(listingsCollection).document(id).setData(from: listingToSave)
                print("[ListingRepository] Update successful for \(id)")
                return id
            } else {
                print("[ListingRepository] Creating new document in collection: \(listingsCollection)")
                let docRef = db.collection(listingsCollection).document()
                try docRef.setData(from: listingToSave)
                print("[ListingRepository] Creation successful: \(docRef.documentID)")
                return docRef.documentID
            }
        } catch {
            print("[ListingRepository] Firestore error: \(error)")
            throw error
        }
    }
    
    
    
    
    /// Fetches all active listings for the current user, sorted by most recently updated.
    func fetchActiveListings() async throws -> [UserListing] {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "ListingRepository", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
        }

        async let listingSnapshot = db.collection(listingsCollection)
            .whereField("userId", isEqualTo: userId)
            .getDocuments()
        // eBay/Etsy state lives on products/{id}, not here — see
        // ProductRepository.fetchAPIPlatformStatuses. Best-effort: a products read
        // failing must not blank the whole listings screen.
        async let apiStatuses = (try? ProductRepository.shared.fetchAPIPlatformStatuses(userId: userId)) ?? [:]

        let (snapshot, overlay) = try await (listingSnapshot, apiStatuses)
        return snapshot.documents
            .compactMap { try? $0.data(as: UserListing.self) }
            .filter { $0.status == .active }
            .map { Self.applyingAPIPlatformStatus(overlay[$0.id ?? ""], to: $0) }
            .sorted { ($0.updatedAt?.dateValue() ?? .distantPast) > ($1.updatedAt?.dateValue() ?? .distantPast) }
    }

    /// Product-doc state is the only state for the API platforms (eBay, Etsy, TikTok);
    /// a listing whose product says nothing about one is not on it. Everything the listing doc already
    /// says about the web platforms (Mercari/Facebook, written by iOS) is kept. The
    /// product doc's Mercari state (extension / web posts) fills in only where the
    /// listing doc is silent — a listing's own "posted" / "pending" is never overridden.
    static func applyingAPIPlatformStatus(_ api: ProductRepository.APIPlatformStatus?, to listing: UserListing) -> UserListing {
        guard let api else { return listing }
        var merged = listing
        var status = merged.crossPostStatus ?? [:]
        var ids = merged.crossPostListingIds ?? [:]
        // The product doc owns these: the listing's copy is dropped, not just overridden.
        for platform in ProductRepository.apiPlatforms {
            status.removeValue(forKey: platform)
            ids.removeValue(forKey: platform)
        }
        for (platform, value) in api.status { status[platform] = value }
        for (platform, id) in api.listingIds { ids[platform] = id }
        for (platform, value) in api.fallbackStatus where status[platform] == nil { status[platform] = value }
        for (platform, id) in api.fallbackListingIds where ids[platform] == nil { ids[platform] = id }
        merged.crossPostStatus = status
        merged.crossPostListingIds = ids
        return merged
    }

    /// Fetches all sold-out listings (status == .sold) for the current user, sorted by soldAt desc.
    func fetchSoldListings() async throws -> [UserListing] {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "ListingRepository", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
        }
        let snapshot = try await db.collection(listingsCollection)
            .whereField("userId", isEqualTo: userId)
            .whereField("status", isEqualTo: ListingStatus.sold.rawValue)
            .getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: UserListing.self) }
            .sorted { ($0.soldAt?.dateValue() ?? .distantPast) > ($1.soldAt?.dateValue() ?? .distantPast) }
    }

    /// Fetches all draft listings for the current user.
    func fetchDrafts() async throws -> [UserListing] {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "ListingRepository", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
        }
        
        let snapshot = try await db.collection(listingsCollection)
            .whereField("userId", isEqualTo: userId)
            .whereField("status", isEqualTo: ListingStatus.draft.rawValue)
            .order(by: "updatedAt", descending: true)
            .getDocuments()
        
        return snapshot.documents.compactMap { document in
            try? document.data(as: UserListing.self)
        }
    }
    
    
    // MARK: - Feed Pagination

    /// A single page of feed results with a cursor for the next page.
    struct FeedPage {
        let listings: [UserListing]
        let lastDocument: DocumentSnapshot?
        let hasMore: Bool
    }

    /// Fetches one page of the public feed (all active listings, newest published first).
    /// Pass `after` the DocumentSnapshot from the previous page to paginate.
    /// Requires composite index: status ASC + publishedAt DESC (see firestore.indexes.json).
    func fetchFeedPage(after lastDoc: DocumentSnapshot? = nil, limit: Int = 20) async throws -> FeedPage {
        var query: Query = db.collection(listingsCollection)
            .whereField("status", isEqualTo: ListingStatus.active.rawValue)
            .order(by: "publishedAt", descending: true)
            .limit(to: limit + 1)

        if let lastDoc {
            query = query.start(afterDocument: lastDoc)
        }

        let snapshot = try await query.getDocuments()
        let docs = snapshot.documents
        let hasMore = docs.count > limit
        let page = Array(docs.prefix(limit))

        return FeedPage(
            listings: page.compactMap { try? $0.data(as: UserListing.self) },
            lastDocument: page.last,
            hasMore: hasMore
        )
    }

    func fetchActiveListings(forUserId userId: String) async throws -> [UserListing] {
        let snapshot = try await db.collection(listingsCollection)
            .whereField("userId", isEqualTo: userId)
            .whereField("status", isEqualTo: ListingStatus.active.rawValue)
            .order(by: "publishedAt", descending: true)
            .limit(to: 20)
            .getDocuments()
        return snapshot.documents.compactMap { try? $0.data(as: UserListing.self) }
    }

    /// Fetches active listings for discovery, excluding the given listing ID.
    /// Query is intentionally simple (single-field) to avoid composite index requirements.
    /// When catalog items exist, filter by catalogItemId instead.
    func fetchSuggestedListings(excluding listingId: String, limit: Int = 8) async throws -> [UserListing] {
        let snapshot = try await db.collection(listingsCollection)
            .whereField("status", isEqualTo: ListingStatus.active.rawValue)
            .limit(to: limit + 1)
            .getDocuments()

        return snapshot.documents
            .compactMap { try? $0.data(as: UserListing.self) }
            .filter { $0.id != listingId }
            .prefix(limit)
            .map { $0 }
    }

    /// Fetches a single listing by its Firestore document ID.
    func fetchListing(id: String) async throws -> UserListing? {
        let doc = try await db.collection(listingsCollection).document(id).getDocument()
        return try? doc.data(as: UserListing.self)
    }

    /// What `deleteProductEverywhere` reported for one listing.
    struct DeleteOutcome: Equatable {
        var deleted: Bool
        /// "eBay: <reason>" per marketplace that refused; the listing was kept.
        var failed: [String]
        /// Marketplaces with no API (Mercari): the seller removes it there.
        var manualRemoval: [String]

        static func from(_ data: Any?) -> DeleteOutcome {
            let raw = data as? [String: Any] ?? [:]
            let failed = (raw["failed"] as? [[String: Any]] ?? []).map { row in
                "\(PlatformBrand.shortName(row["platform"] as? String ?? "")): \(row["error"] as? String ?? "failed")"
            }
            return DeleteOutcome(deleted: raw["deleted"] as? Bool ?? false, failed: failed,
                                 manualRemoval: raw["manualRemoval"] as? [String] ?? [])
        }
    }

    /// Deletes a listing everywhere through the server (2026-12-11): every live eBay / Etsy /
    /// TikTok listing, then products/{id} and the app's listings/{id}. A marketplace refusing
    /// keeps both docs. Before this the app deleted only listings/{id}, so the item stayed on
    /// the web and on the marketplaces. Photos are cleaned up after a delete (best effort).
    func deleteEverywhere(id: String) async throws -> DeleteOutcome {
        let result = try await Functions.functions().httpsCallable("deleteProductEverywhere").call(["productId": id])
        let outcome = DeleteOutcome.from(result.data)
        if outcome.deleted { await deleteListingPhotos(id: id) }
        return outcome
    }

    /// The photos this app uploaded under users/{uid}/{id} (skips any a sale or a
    /// conversation still shows). Storage only: the documents are the server's to delete.
    func deleteListingPhotos(id: String) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        do {
            try await StorageService.shared.deleteListingImages(userId: uid, listingId: id)
        } catch {
            print("[ListingRepository] deleteListingPhotos(\(id)): Storage cleanup failed — \(error)")
        }
    }

    /// Listens for real-time updates to draft listings.
    func draftsPublisher(completion: @escaping (Result<[UserListing], Error>) -> Void) -> ListenerRegistration? {
        guard let userId = Auth.auth().currentUser?.uid else {
            completion(.failure(NSError(domain: "ListingRepository", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])))
            return nil
        }
        
        return db.collection(listingsCollection)
            .whereField("userId", isEqualTo: userId)
            .whereField("status", isEqualTo: ListingStatus.draft.rawValue)
            .order(by: "updatedAt", descending: true)
            .addSnapshotListener { querySnapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                let drafts = querySnapshot?.documents.compactMap { document in
                    try? document.data(as: UserListing.self)
                } ?? []
                
                completion(.success(drafts))
            }
    }
    

    // MARK: - Bulk Operations
    
    /// Bulk delete: `deleteEverywhere` for each. Throws a summary when any was kept.
    func bulkDelete(listingIds: [String]) async throws {
        var kept: [String] = []
        for id in listingIds {
            do {
                let outcome = try await deleteEverywhere(id: id)
                if !outcome.deleted { kept.append(outcome.failed.first ?? "a marketplace refused") }
            } catch {
                kept.append(error.localizedDescription)
            }
        }
        if !kept.isEmpty {
            throw NSError(domain: "ListingRepository", code: 500, userInfo: [
                NSLocalizedDescriptionKey: "\(kept.count) of \(listingIds.count) listings were kept: \(kept.first!)"
            ])
        }
    }

    /// Bulk edit's products/{id} patches, one per listing that changes (read-only: the
    /// caller saves each through productUpdate, which also updates listings/{id}).
    func bulkEditPatches(listingIds: [String], edit: BulkListingEdit) async throws -> [String: [String: Any]] {
        var patches: [String: [String: Any]] = [:]
        for id in listingIds {
            let doc = try await db.collection(listingsCollection).document(id).getDocument()
            guard let listing = try? doc.data(as: UserListing.self) else { continue }
            let patch = edit.productPatch(for: listing)
            if !patch.isEmpty { patches[id] = patch }
        }
        return patches
    }

    func findListingByMercariId(_ mercariId: String) async -> (listingId: String, coverPhotoPath: String?)? {
        let snap = try? await db.collection(listingsCollection)
            .whereField("crossPostListingIds.mercari", isEqualTo: mercariId)
            .limit(to: 1)
            .getDocuments()
        guard let doc = snap?.documents.first,
              let listing = try? doc.data(as: UserListing.self),
              let id = listing.id else { return nil }
        return (listingId: id, coverPhotoPath: listing.coverPhotoPath)
    }
}

/// One Bulk edit, applied to each selected listing. The result is a products/{id} patch
/// in productUpdate's field names (2026-12-11: the app no longer writes listings/{id}
/// here; the server copies the saved fields onto it).
struct BulkListingEdit {
    var priceAdjustment: Double? = nil
    var isPercentage = false
    var isPriceSet = false
    var minimumPrice: Double = 0.01
    var maximumPrice: Double? = nil
    var titlePrepend: String? = nil
    var titleAppend: String? = nil
    var descriptionPrepend: String? = nil
    var descriptionAppend: String? = nil
    var condition: ItemCondition? = nil
    var buyerPaysShipping: Bool? = nil
    var setWeightLbs: Double? = nil
    var setPackageDimensions: (Double, Double, Double)? = nil
    var setHandlingTimeDays: Int? = nil
    var resetHandlingTimeDays = false

    func productPatch(for listing: UserListing) -> [String: Any] {
        var patch: [String: Any] = [:]

        if let adj = priceAdjustment {
            var newPrice = listing.price ?? minimumPrice
            if isPriceSet { newPrice = adj }
            else if isPercentage { newPrice *= 1.0 + adj / 100.0 }
            else { newPrice += adj }
            newPrice = max(newPrice, minimumPrice)
            if let maxP = maximumPrice { newPrice = min(newPrice, maxP) }
            if abs(newPrice - (listing.price ?? -1)) >= 0.005 { patch["listingPrice"] = newPrice }
        }

        let currentTitle = listing.customTitle ?? ""
        var newTitle = currentTitle
        if let pre = titlePrepend, !pre.isEmpty { newTitle = "\(pre) \(newTitle)".trimmingCharacters(in: .whitespaces) }
        if let app = titleAppend, !app.isEmpty { newTitle = "\(newTitle) \(app)".trimmingCharacters(in: .whitespaces) }
        if newTitle != currentTitle, !newTitle.isEmpty { patch["title"] = newTitle }

        let currentDesc = listing.customDescription ?? ""
        var newDesc = currentDesc
        if let pre = descriptionPrepend, !pre.isEmpty { newDesc = "\(pre)\n\n\(newDesc)".trimmingCharacters(in: .whitespaces) }
        if let app = descriptionAppend, !app.isEmpty { newDesc = "\(newDesc)\n\n\(app)".trimmingCharacters(in: .whitespaces) }
        if newDesc != currentDesc { patch["description"] = newDesc }

        if let c = condition { patch["condition"] = ProductRepository.webCondition(for: c) }

        if let b = buyerPaysShipping { patch["buyerPaysShipping"] = b }
        if let w = setWeightLbs { patch["weightLbs"] = w }
        if let (l, w, h) = setPackageDimensions {
            patch["lengthIn"] = l; patch["widthIn"] = w; patch["heightIn"] = h
        }
        if resetHandlingTimeDays { patch["handlingTimeDays"] = NSNull() }
        else if let h = setHandlingTimeDays { patch["handlingTimeDays"] = h }
        return patch
    }
}
