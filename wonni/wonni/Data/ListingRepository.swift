//
//  ListingRepository.swift
//  wonni
//
//  Created by Antigravity on 5/7/25.
//

import Foundation
import FirebaseFirestore
import FirebaseAuth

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
    
    /// Partial update for photo paths.
    func updateListingPaths(listingId: String, paths: [String]) async throws {
        print("[ListingRepository] Updating photoPaths for \(listingId) with \(paths.count) paths")
        try await db.collection(listingsCollection).document(listingId).updateData([
            "photoPaths": paths,
            "coverPhotoPath": paths.first as Any,
            "updatedAt": Timestamp(date: Date())
        ])
    }
    
    /// Updates the status of a listing (e.g. to .active).
    func updateListingStatus(listingId: String, status: ListingStatus) async throws {
        print("[ListingRepository] Updating status for \(listingId) to \(status.rawValue)")
        try await updateListingData(listingId: listingId, data: [
            "status": status.rawValue,
            "publishedAt": status == .active ? Timestamp(date: Date()) : FieldValue.delete(),
            "updatedAt": Timestamp(date: Date())
        ])
    }
    
    /// Generic update for listing fields.
    func updateListingData(listingId: String, data: [String: Any]) async throws {
        try await db.collection(listingsCollection).document(listingId).updateData(data)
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

    /// Product-doc state wins for the API platforms; everything the listing doc already
    /// says about the web platforms (Mercari/Facebook, written by iOS) is kept. The
    /// product doc's Mercari state (extension / web posts) fills in only where the
    /// listing doc is silent — a listing's own "posted" / "pending" is never overridden.
    static func applyingAPIPlatformStatus(_ api: ProductRepository.APIPlatformStatus?, to listing: UserListing) -> UserListing {
        guard let api else { return listing }
        var merged = listing
        var status = merged.crossPostStatus ?? [:]
        var ids = merged.crossPostListingIds ?? [:]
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

    /// Restocks a sold-out listing: sets quantity and status back to active.
    /// Cross-platform quantity update is handled by the restockAndCascade cloud function.
    func restockListing(id: String, quantity: Int) async throws {
        var data: [String: Any] = [
            "quantity": quantity,
            "status": ListingStatus.active.rawValue,
            "updatedAt": Timestamp(date: Date())
        ]
        data["soldAt"] = FieldValue.delete()
        data["pendingMercariDeactivation"] = FieldValue.delete()
        data["pendingMercariRelist"] = FieldValue.delete()
        try await db.collection(listingsCollection).document(id).updateData(data)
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
    
    /// Publishes a draft listing by setting its status to active.
    func publishListing(id: String) async throws {
        try await db.collection(listingsCollection).document(id).updateData([
            "status": ListingStatus.active.rawValue,
            "publishedAt": Timestamp(date: Date()),
            "updatedAt": Timestamp(date: Date())
        ])
    }
    
    func updateFields(
        id: String,
        title: String?,
        price: Double?,
        description: String? = nil,
        condition: ItemCondition? = nil,
        brand: String? = nil,
        category: String? = nil,
        quantity: Int? = nil,
        weightLbs: Double? = nil,
        packageDimensions: PackageDimensions? = nil,
        buyerPaysShipping: Bool? = nil,
        handlingTimeDays: Int? = nil,
        resetHandlingTimeDays: Bool = false,
        photoPaths: [String]? = nil,
        coverPhotoPath: String? = nil,
        tags: [String]? = nil,
        personalNote: String? = nil,
        handlingFee: Double? = nil,
        estimatedShippingDays: Int? = nil
    ) async throws {
        var data: [String: Any] = ["updatedAt": Timestamp(date: Date())]
        if let title { data["customTitle"] = title }
        if let price { data["price"] = price }
        if let description { data["customDescription"] = description }
        if let condition { data["condition"] = condition.rawValue }
        if let brand { data["brand"] = brand }
        if let category { data["category"] = category }
        if let quantity { data["quantity"] = quantity }
        if let photoPaths { data["photoPaths"] = photoPaths }
        if let coverPhotoPath { data["coverPhotoPath"] = coverPhotoPath }
        if let tags { data["tags"] = tags }
        // "" clears the note.
        if let personalNote { data["personalNote"] = personalNote.isEmpty ? FieldValue.delete() : personalNote }

        if buyerPaysShipping != nil || weightLbs != nil || packageDimensions != nil || handlingTimeDays != nil || resetHandlingTimeDays
            || handlingFee != nil || estimatedShippingDays != nil {
            let doc = try await db.collection(listingsCollection).document(id).getDocument()
            let listing = try? doc.data(as: UserListing.self)
            var shipping = listing?.shippingInfo ?? ShippingInfo(buyerPaysShipping: true, handlingFee: 0, estimatedShippingDays: 3, weightLbs: nil, packageDimensions: nil)

            if let bp = buyerPaysShipping { shipping.buyerPaysShipping = bp }
            if let w = weightLbs { shipping.weightLbs = w }
            if let pd = packageDimensions { shipping.packageDimensions = pd }
            if let fee = handlingFee { shipping.handlingFee = fee }
            if let days = estimatedShippingDays { shipping.estimatedShippingDays = days }
            if resetHandlingTimeDays {
                // Clears the per-listing override so it goes back to inheriting the
                // account default. Firestore's encoder omits nil optionals, and this
                // whole shippingInfo map replaces the stored one wholesale below, so
                // this is enough to drop the field rather than leaving a stale value.
                shipping.handlingTimeDays = nil
            } else if let h = handlingTimeDays {
                shipping.handlingTimeDays = h
            }

            if let encoded = try? Firestore.Encoder().encode(shipping) {
                data["shippingInfo"] = encoded
            }
        }

        try await db.collection(listingsCollection).document(id).updateData(data)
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

    /// Deletes a listing's photos from Storage, then the Firestore document. Storage runs
    /// first and is allowed to throw — if it fails, the document is left in place instead
    /// of being deleted anyway, so a failed cleanup has a retry marker instead of turning
    /// into a permanently orphaned set of files.
    func deleteListing(id: String) async throws {
        if let uid = Auth.auth().currentUser?.uid {
            do {
                try await StorageService.shared.deleteListingImages(userId: uid, listingId: id)
            } catch {
                print("[ListingRepository] deleteListing(\(id)): Storage cleanup failed, leaving Firestore doc in place — \(error)")
                throw error
            }
        } else {
            print("[ListingRepository] deleteListing(\(id)): no authenticated user — skipping Storage cleanup")
        }
        do {
            try await db.collection(listingsCollection).document(id).delete()
        } catch {
            print("[ListingRepository] deleteListing(\(id)): Firestore doc delete failed — \(error)")
            throw error
        }
    }
    
    /// Updates a listing with data received from Gemini identification.
    func updateListingWithGeminiData(id: String, data: GeminiIdentificationResponse) async throws {
        try await db.collection(listingsCollection).document(id).updateData([
            "customTitle": data.name as Any,
            "customDescription": data.description as Any,
            "price": data.suggestedPrice as Any,
            "geminiIdentificationConfirmed": true,
            "updatedAt": Timestamp(date: Date())
        ])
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
    
    /// Bulk deletes multiple listings. Deletes each listing's Storage photos first; only
    /// listings whose Storage cleanup succeeds get their Firestore document deleted, so a
    /// failure leaves that one document in place as a retry marker instead of silently
    /// orphaning its photos.
    func bulkDelete(listingIds: [String]) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "ListingRepository", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
        }

        var succeededIds: [String] = []
        var failures: [String: Error] = [:]
        for id in listingIds {
            do {
                try await StorageService.shared.deleteListingImages(userId: userId, listingId: id)
                succeededIds.append(id)
            } catch {
                failures[id] = error
            }
        }

        if !succeededIds.isEmpty {
            let batch = db.batch()
            for id in succeededIds {
                batch.deleteDocument(db.collection(listingsCollection).document(id))
            }
            try await batch.commit()
        }

        if !failures.isEmpty {
            throw NSError(domain: "ListingRepository", code: 500, userInfo: [
                NSLocalizedDescriptionKey: "\(failures.count) of \(listingIds.count) listings' photos couldn't be fully deleted; those were left in place for retry."
            ])
        }
    }
    
    /// Bulk updates listings with relative/appended values.
    func bulkUpdate(
        listingIds: [String],
        priceAdjustment: Double? = nil,
        isPercentage: Bool = false,
        isPriceSet: Bool = false,
        minimumPrice: Double = 0.01,
        maximumPrice: Double? = nil,
        titlePrepend: String? = nil,
        titleAppend: String? = nil,
        descriptionPrepend: String? = nil,
        descriptionAppend: String? = nil,
        condition: ItemCondition? = nil,
        buyerPaysShipping: Bool? = nil,
        setWeightLbs: Double? = nil,
        setPackageDimensions: (Double, Double, Double)? = nil,
        setHandlingTimeDays: Int? = nil,
        resetHandlingTimeDays: Bool = false
    ) async throws -> [String] {
        // Returns the ids that changed; the caller pushes those to products/{id}
        // and every live platform (pushProductEdits, 2026-11-24).
        var updates: [String: [String: Any]] = [:]

        // Fetch current states to compute new values
        for id in listingIds {
            let doc = try await db.collection(listingsCollection).document(id).getDocument()
            guard let listing = try? doc.data(as: UserListing.self) else { continue }

            var data: [String: Any] = [:]
            
            if let adj = priceAdjustment {
                var newPrice = listing.price ?? minimumPrice
                
                if isPriceSet {
                    newPrice = adj
                } else if isPercentage {
                    newPrice = newPrice * (1.0 + (adj / 100.0))
                } else {
                    newPrice = newPrice + adj
                }
                
                newPrice = max(newPrice, minimumPrice)
                if let maxP = maximumPrice {
                    newPrice = min(newPrice, maxP)
                }
                data["price"] = newPrice
            }
            
            let currentTitle = listing.customTitle ?? ""
            var newTitle = currentTitle
            if let pre = titlePrepend, !pre.isEmpty { newTitle = "\(pre) \(newTitle)".trimmingCharacters(in: .whitespaces) }
            if let app = titleAppend, !app.isEmpty { newTitle = "\(newTitle) \(app)".trimmingCharacters(in: .whitespaces) }
            if newTitle != currentTitle { data["customTitle"] = newTitle }
            
            let currentDesc = listing.customDescription ?? ""
            var newDesc = currentDesc
            if let pre = descriptionPrepend, !pre.isEmpty { newDesc = "\(pre)\n\n\(newDesc)".trimmingCharacters(in: .whitespaces) }
            if let app = descriptionAppend, !app.isEmpty { newDesc = "\(newDesc)\n\n\(app)".trimmingCharacters(in: .whitespaces) }
            if newDesc != currentDesc { data["customDescription"] = newDesc }
            
            if let newCondition = condition {
                data["condition"] = newCondition.rawValue
            }
            
            if buyerPaysShipping != nil || setWeightLbs != nil || setPackageDimensions != nil || setHandlingTimeDays != nil || resetHandlingTimeDays {
                var info = listing.shippingInfo ?? ShippingInfo(buyerPaysShipping: true, handlingFee: 0, estimatedShippingDays: 3)
                if let buyerPays = buyerPaysShipping { info.buyerPaysShipping = buyerPays }
                if let w = setWeightLbs { info.weightLbs = w }
                if let (l, w, h) = setPackageDimensions {
                    info.packageDimensions = PackageDimensions(lengthIn: l, widthIn: w, heightIn: h)
                }
                if resetHandlingTimeDays {
                    info.handlingTimeDays = nil
                } else if let h = setHandlingTimeDays {
                    info.handlingTimeDays = h
                }
                data["shippingInfo"] = try? Firestore.Encoder().encode(info)
            }
            
            if !data.isEmpty {
                data["updatedAt"] = FieldValue.serverTimestamp()
                updates[id] = data
            }
        }
        
        guard !updates.isEmpty else { return [] }
        
        // Apply computed updates in a batch
        let batch = db.batch()
        for (id, data) in updates {
            let ref = db.collection(listingsCollection).document(id)
            batch.updateData(data, forDocument: ref)
        }
        try await batch.commit()
        return Array(updates.keys)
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
