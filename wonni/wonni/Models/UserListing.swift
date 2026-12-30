//
//  UserListing.swift
//  wonni
//
//  A seller's offer to sell one or more InventoryUnits.
//  - Single item:  inventoryUnitIds = [unitId]
//  - Bundle:       inventoryUnitIds = [bucketId, cupId]
//
//  When a listing sells, ALL referenced InventoryUnits are decremented by 1.
//  This means selling the combo auto-marks individual units as unavailable.
//

import Foundation
import FirebaseFirestore

// MARK: - Supporting Types

enum ItemCondition: String, Codable, CaseIterable {
    case new            = "new"
    case newWithoutTags = "newWithoutTags"
    case likeNew        = "likeNew"
    case good           = "good"
    case fair           = "fair"
    case poor           = "poor"
    case forParts       = "forParts"

    var displayName: String {
        switch self {
        case .new:            return "New"
        case .newWithoutTags: return "New without tags"
        case .likeNew:        return "Used - Like New"
        case .good:           return "Used - Good"
        case .fair:           return "Used - Fair"
        case .poor:           return "Used - Poor"
        case .forParts:       return "For Parts"
        }
    }

    /// The five conditions the app offers (user rule 2026-12-10, functions/conditions.js):
    /// New without tags is Like new and Poor is Fair. The two extra cases stay only so
    /// stored drafts and listings still decode; `merged` reads them as their twin.
    static let choices: [ItemCondition] = [.new, .likeNew, .good, .fair, .forParts]

    /// Reads the app's spelling AND the canonical one products/{id} uses ("likenew",
    /// "forparts", functions/conditions.js). A value this can't read used to fail the
    /// whole listing's decode, which drops it from the feed with no error.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        if let exact = ItemCondition(rawValue: raw) { self = exact; return }
        switch raw.lowercased().filter(\.isLetter) {
        case "new":                             self = .new
        case "likenew", "newwithouttags", "mint": self = .likeNew
        case "good":                            self = .good
        case "fair", "poor":                    self = .fair
        case "forparts", "forpartsornotworking": self = .forParts
        default:                                self = .good
        }
    }

    var merged: ItemCondition {
        switch self {
        case .newWithoutTags: return .likeNew
        case .poor:           return .fair
        default:              return self
        }
    }

    /// Short label for the chip row (`ConditionChips`).
    var chipLabel: String {
        switch merged {
        case .new:      return "New"
        case .likeNew:  return "Like new"
        case .good:     return "Good"
        case .forParts: return "For parts"
        default:        return "Fair"
        }
    }
}

enum ListingStatus: String, Codable {
    case draft      = "draft"
    case active     = "active"
    case sold       = "sold"
    case cancelled  = "cancelled"
    case archived   = "archived"
}

struct ShippingInfo: Codable {
    var buyerPaysShipping: Bool
    var handlingFee: Double
    var estimatedShippingDays: Int
    var weightLbs: Double?
    var packageDimensions: PackageDimensions?
    // eBay handling time override for this listing only. nil = inherit the
    // account's default handling time (SellingSettings.handlingTimeDays);
    // set = this listing ships on its own schedule regardless of future
    // changes to the account default.
    var handlingTimeDays: Int?
}

/// Shared preset options for handling-time pickers (account default, per-listing
/// override, bulk edit) so the choices stay identical across every surface.
enum HandlingTimeOptions {
    static let days: [Int] = [1, 2, 3, 4, 5, 7, 10, 14, 21, 30]

    static func label(for days: Int) -> String {
        "\(days) \(days == 1 ? "day" : "days")"
    }
}

struct PackageDimensions: Codable {
    var lengthIn: Double
    var widthIn: Double
    var heightIn: Double
}

// MARK: - AI quality tracking

/// Model-quality telemetry captured when a draft is published: what the AI (and the
/// on-device vision model) produced vs. what the user actually shipped. Enables the
/// offline analyses agreed in the 2026-07-14 spec — "% similar to final output by
/// model", "% of vision suggestions shown/accepted" (accidental-tap cleaning happens
/// offline via token overlap; the client logs raw signals only).
struct AIQualityTracking: Codable {
    var aiSuggestedTitle: String?
    var aiSuggestedDescription: String?
    var aiSuggestedPrice: Double?
    var visionTitle: String?
    var visionTitleAccepted: Bool
    var aiModel: String?
    var promptVersion: String?
    /// Final differs from the AI's output. Only meaningful (and only true) when the
    /// AI actually produced a value for the field.
    var titleEdited: Bool
    var descriptionEdited: Bool
    var priceEdited: Bool
    /// Undo actions taken (title or description; toast-Restore retracts one).
    var undoCount: Int

    /// Pure publish-time snapshot builder — unit-tested in AIQualityTrackingTests.
    static func from(
        aiSuggestedTitle: String?,
        aiSuggestedDescription: String?,
        aiSuggestedPrice: Double?,
        userEditedTitle: String?,
        userEditedDescription: String?,
        userEditedPrice: Double?,
        visionTitle: String?,
        visionTitleAccepted: Bool,
        aiModel: String?,
        promptVersion: String?,
        undoCount: Int
    ) -> AIQualityTracking {
        AIQualityTracking(
            aiSuggestedTitle: aiSuggestedTitle,
            aiSuggestedDescription: aiSuggestedDescription,
            aiSuggestedPrice: aiSuggestedPrice,
            visionTitle: visionTitle,
            visionTitleAccepted: visionTitleAccepted,
            aiModel: aiModel,
            promptVersion: promptVersion,
            titleEdited: aiSuggestedTitle != nil
                && userEditedTitle != nil && userEditedTitle != aiSuggestedTitle,
            descriptionEdited: aiSuggestedDescription != nil
                && userEditedDescription != nil && userEditedDescription != aiSuggestedDescription,
            priceEdited: aiSuggestedPrice != nil
                && userEditedPrice != nil && userEditedPrice != aiSuggestedPrice,
            undoCount: undoCount
        )
    }
}

// MARK: - UserListing

/// One seller's offer. References InventoryUnits for quantity tracking.
/// References a CatalogItem for shared product data.
struct UserListing: Identifiable, Codable {

    // ── Identity ──────────────────────────────────────────────────────────────
    @DocumentID var id: String?
    var userId: String              // FK → /users/{userId}
    /// The planned price drop, filled in from products/{id} for the seller's own list.
    /// Never on listings/{id}: buyers can read that.
    var autoLowerTileText: String?
    var catalogItemId: String       // FK → /catalog/{catalogItemId}

    // ── Inventory references ──────────────────────────────────────────────────
    // Selling this listing decrements ALL referenced units by 1.
    var inventoryUnitIds: [String]  // FK → /inventory/{id}

    // ── Bundle metadata ───────────────────────────────────────────────────────
    var isBundleListing: Bool
    var bundleLabel: String?        // e.g. "Popcorn Bucket + Cup Combo"

    // ── User-customizable fields (override catalog defaults if set) ────────────
    var customTitle: String?
    var customDescription: String?
    
    // ── Platform / Market fields ──────────────────────────────────────────────
    var brand: String?
    var category: String?
    var tags: [String]?
    var personalNote: String?

    // ── Pricing ───────────────────────────────────────────────────────────────
    var price: Double?
    var currency: String            // "USD"
    var quantity: Int?              // nil = 1 (default for single-item listings)
    /// Stock just before "Mark as sold out" zeroed it (server, 2026-11-28). The restock
    /// sheet starts from it; it used to start at 1, which left a 15-unit item at 1.
    var quantityBeforeSoldOut: Int?

    // ── Condition ─────────────────────────────────────────────────────────────
    var condition: ItemCondition
    var conditionNotes: String?     // e.g. "Minor scratch on back"

    // ── Photos (paths in Firebase Storage: /listings/{userId}/{listingId}/) ───
    var photoPaths: [String]
    var coverPhotoPath: String?     // First photo shown in browse view

    // ── Shipping ──────────────────────────────────────────────────────────────
    var shippingInfo: ShippingInfo?

    // ── Status & lifecycle ────────────────────────────────────────────────────
    var status: ListingStatus
    var createdAt: Timestamp?
    var updatedAt: Timestamp?
    var publishedAt: Timestamp?
    var soldAt: Timestamp?

    // Denormalized from users/{userId}.deletionPending — set/cleared in a batch by
    // requestAccountDeletion/cancelAccountDeletion (#62) so listing reads (feed/search,
    // firestore.rules) don't need a per-doc get() join to check the seller's account.
    var sellerDeletionPending: Bool?

    // ── Engagement ────────────────────────────────────────────────────────────
    var likesCount: Int?

    // ── Source assets (PHAsset identifiers, used during draft flow) ───────────
    // Cleared once photos are uploaded to Storage and photoPaths is populated.
    var sourceAssetIdentifiers: [String]

    // ── Gemini identification ─────────────────────────────────────────────────
    var geminiIdentificationConfirmed: Bool
    var geminiRawResponse: String?   // Raw JSON from Gemini for debugging

    // ── AI quality tracking (spec T1) ─────────────────────────────────────────
    // Snapshot taken at publish: what the AI produced vs. what actually shipped.
    // Nested map (`aiTracking.aiModel`, …) so analysis queries stay tidy and the
    // fields can't be confused with the listing's real content fields.
    var aiTracking: AIQualityTracking? = nil

    // ── Cross-Posting ─────────────────────────────────────────────────────────
    var sellingProfileId: String?
    var crossPostStatus: [String: String]?          // e.g. ["ebay": "posted", "mercari": "pending"]
    var crossPostListingIds: [String: String]?       // e.g. ["ebay": "123456789"]
    var ebayCategory: Int?                           // pre-resolved eBay category ID

    // Mercari pending actions (set by decrementAndCascade Cloud Function)
    // iOS clears these after the user completes the headless action.
    var pendingMercariDeactivation: Bool?  // qty hit 0; Mercari listing needs deactivating
    var pendingMercariRelist: Bool?        // Mercari sold while qty>0; needs re-listing
    /// Posted to Mercari with Smart Pricing still on although the seller wanted it off
    /// (toggle couldn't be switched; $10+ items post anyway). Highlighted on the Mercari row.
    var mercariSmartPricingOn: Bool?
    /// The seller's own Smart Pricing choice for this listing (EditListingSheet / draft
    /// pencil sheet); nil = Post menu or account setting decides.
    var mercariSmartPricing: Bool?

    // MARK: - Convenience

    var isDraft: Bool { status == .draft }
    var isActive: Bool { status == .active }

    // MARK: - Init (for creating new draft listings)

    static func newDraft(
        userId: String,
        catalogItemId: String = "",
        sourceAssetIdentifiers: [String] = []
    ) -> UserListing {
        UserListing(
            userId: userId,
            catalogItemId: catalogItemId,
            inventoryUnitIds: [],
            isBundleListing: false,
            currency: "USD",
            condition: .good,
            photoPaths: [],
            status: .draft,
            sourceAssetIdentifiers: sourceAssetIdentifiers,
            geminiIdentificationConfirmed: false
        )
    }

    // Memberwise init (Codable synthesizes decode/encode, but we need a manual
    // init for newDraft convenience since some fields are optional).
    init(
        id: String? = nil,
        userId: String,
        catalogItemId: String,
        inventoryUnitIds: [String] = [],
        isBundleListing: Bool = false,
        bundleLabel: String? = nil,
        customTitle: String? = nil,
        customDescription: String? = nil,
        price: Double? = nil,
        currency: String = "USD",
        quantity: Int? = nil,
        condition: ItemCondition = .good,
        conditionNotes: String? = nil,
        photoPaths: [String] = [],
        coverPhotoPath: String? = nil,
        shippingInfo: ShippingInfo? = nil,
        status: ListingStatus = .draft,
        createdAt: Timestamp? = nil,
        updatedAt: Timestamp? = nil,
        publishedAt: Timestamp? = nil,
        soldAt: Timestamp? = nil,
        sourceAssetIdentifiers: [String] = [],
        geminiIdentificationConfirmed: Bool = false,
        geminiRawResponse: String? = nil,
        sellingProfileId: String? = nil,
        crossPostStatus: [String: String]? = nil,
        crossPostListingIds: [String: String]? = nil,
        ebayCategory: Int? = nil,
        pendingMercariDeactivation: Bool? = nil,
        pendingMercariRelist: Bool? = nil,
        mercariSmartPricingOn: Bool? = nil
    ) {
        self.id = id
        self.userId = userId
        self.catalogItemId = catalogItemId
        self.inventoryUnitIds = inventoryUnitIds
        self.isBundleListing = isBundleListing
        self.bundleLabel = bundleLabel
        self.customTitle = customTitle
        self.customDescription = customDescription
        self.price = price
        self.currency = currency
        self.quantity = quantity
        self.condition = condition
        self.conditionNotes = conditionNotes
        self.photoPaths = photoPaths
        self.coverPhotoPath = coverPhotoPath
        self.shippingInfo = shippingInfo
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.publishedAt = publishedAt
        self.soldAt = soldAt
        self.sourceAssetIdentifiers = sourceAssetIdentifiers
        self.geminiIdentificationConfirmed = geminiIdentificationConfirmed
        self.geminiRawResponse = geminiRawResponse
        self.sellingProfileId = sellingProfileId
        self.crossPostStatus = crossPostStatus
        self.crossPostListingIds = crossPostListingIds
        self.ebayCategory = ebayCategory
        self.pendingMercariDeactivation = pendingMercariDeactivation
        self.pendingMercariRelist = pendingMercariRelist
        self.mercariSmartPricingOn = mercariSmartPricingOn
    }
}
