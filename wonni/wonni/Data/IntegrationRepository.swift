//
//  IntegrationRepository.swift
//  wonni
//
//  Manages API integration states (Etsy, eBay, etc.) in Firestore.
//

import Foundation
import FirebaseFirestore
import FirebaseAuth
import FirebaseFunctions

public struct PlatformIntegration: Codable, Identifiable {
    public var id: String { platform }
    public var platform: String          // "ebay", "etsy", "mercari", "facebook"
    public var isConnected: Bool
    public var connectedUsername: String?
    public var connectedAt: Date?
    public var oauthCode: String?
    
    public init(platform: String, isConnected: Bool, connectedUsername: String? = nil, connectedAt: Date? = nil, oauthCode: String? = nil) {
        self.platform = platform
        self.isConnected = isConnected
        self.connectedUsername = connectedUsername
        self.connectedAt = connectedAt
        self.oauthCode = oauthCode
    }
}

@MainActor
public class IntegrationRepository: ObservableObject {
    public static let shared = IntegrationRepository()
    private let db = Firestore.firestore()
    private let usersCollection = "users"
    private let integrationsSubcollection = "integrations"

    // Mercari + eBay + Etsy enabled (Etsy re-enabled 2026-09-26 after aligning with the v3 API docs).
    // Facebook added 2026-10-01: it was left out as "web autofill, not an integration",
    // but this list is ALSO what the Publish Listings sheet and the per-listing cross-post
    // menu offer — so Facebook Marketplace (fully wired through CrossPostJob /
    // CrossPostWebView, same as Mercari) was never selectable at publish time.
    public static let supportedPlatforms = ["ebay", "mercari", "etsy", "facebook"]
    /// Platforms that post through the in-app browser and need no linked account here —
    /// the user signs in inside the web view the first time a post runs.
    public static let browserOnlyPlatforms: Set<String> = ["facebook"]
    
    @Published public var integrations: [PlatformIntegration] = []
    @Published public var isLoading = false
    
    private init() {}
    
    private var userId: String? {
        Auth.auth().currentUser?.uid
    }
    
    /// Loads all integrations for the current user from Firestore.
    /// If documents don't exist, returns default disconnected states.
    public func loadIntegrations() async {
        guard let uid = userId else {
            let platforms = IntegrationRepository.supportedPlatforms
            self.integrations = platforms.map { PlatformIntegration(platform: $0, isConnected: false) }
            return
        }
        
        self.isLoading = true
        
        do {
            let snapshot = try await db.collection(usersCollection)
                .document(uid)
                .collection(integrationsSubcollection)
                .getDocuments()
            
            var loaded: [String: PlatformIntegration] = [:]
            for doc in snapshot.documents {
                if let platform = doc.data()["platform"] as? String {
                    let isConnected = doc.data()["isConnected"] as? Bool ?? false
                    let username = doc.data()["connectedUsername"] as? String
                    let date = (doc.data()["connectedAt"] as? Timestamp)?.dateValue()
                    let oauthCode = doc.data()["oauthCode"] as? String
                    
                    loaded[platform] = PlatformIntegration(
                        platform: platform,
                        isConnected: isConnected,
                        connectedUsername: username,
                        connectedAt: date,
                        oauthCode: oauthCode
                    )
                }
            }
            
            // Build full list with defaults for missing integrations
            let platforms = IntegrationRepository.supportedPlatforms
            let finalIntegrations = platforms.map { p in
                loaded[p] ?? PlatformIntegration(platform: p, isConnected: false)
            }
            
            self.integrations = finalIntegrations
            self.isLoading = false
        } catch {
            print("[IntegrationRepository] Error loading integrations: \(error)")
            let platforms = IntegrationRepository.supportedPlatforms
            self.integrations = platforms.map { PlatformIntegration(platform: $0, isConnected: false) }
            self.isLoading = false
        }
    }
    
    /// Unlinks an active platform connection.
    public func unlinkPlatform(platform: String) async throws {
        guard let uid = userId else { return }
        
        try await db.collection(usersCollection)
            .document(uid)
            .collection(integrationsSubcollection)
            .document(platform)
            .delete()
        
        await loadIntegrations()
    }
    
    /// Stub function to link a platform by writing a connection state document directly to Firestore.
    /// In production, this would call your Firebase Cloud Function backend to perform OAuth exchange.
    public func linkPlatformWithMock(platform: String, username: String, oauthCode: String? = nil) async throws {
        print("[IntegrationRepository] linkPlatformWithMock platform: \(platform), username: \(username)")
        guard let uid = userId else {
            print("[IntegrationRepository] linkPlatformWithMock failed: userId is nil")
            return
        }
        
        var data: [String: Any] = [
            "platform": platform,
            "isConnected": true,
            "connectedUsername": username,
            "connectedAt": FieldValue.serverTimestamp()
        ]
        
        if let code = oauthCode {
            data["oauthCode"] = code
        }
        
        do {
            try await db.collection(usersCollection)
                .document(uid)
                .collection(integrationsSubcollection)
                .document(platform)
                .setData(data, merge: true)
            print("[IntegrationRepository] linkPlatformWithMock successfully wrote to Firestore")
        } catch {
            print("[IntegrationRepository] linkPlatformWithMock write error: \(error)")
            throw error
        }
        
        await loadIntegrations()
    }
    
    /// Exchanges the OAuth authorization code for a real eBay access token
    /// via the `ebayExchangeToken` Cloud Function, then reloads integrations.
    public func linkPlatformWithCode(platform: String, code: String) async throws {
        print("[IntegrationRepository] linkPlatformWithCode platform: \(platform), code: \(code.prefix(12))...")
        guard userId != nil else {
            print("[IntegrationRepository] linkPlatformWithCode failed: userId is nil")
            return
        }

        self.isLoading = true
        defer { self.isLoading = false }

        guard platform == "ebay",
              let ruName = Bundle.main.object(forInfoDictionaryKey: "EbayRuName") as? String,
              !ruName.isEmpty else {
            // Non-eBay platforms fall back to mock linking
            let mockUsername = "\(platform.capitalized)User_\(code.prefix(6))"
            try await linkPlatformWithMock(platform: platform, username: mockUsername, oauthCode: code)
            return
        }

        let isSandbox = ruName.lowercased().contains("sbx") || ruName.lowercased().contains("sandbox")

        let functions = Functions.functions()
        let result = try await functions.httpsCallable("ebayExchangeToken").call([
            "code":      code,
            "ruName":    ruName,
            "isSandbox": isSandbox,
        ])

        if let data = result.data as? [String: Any] {
            print("[IntegrationRepository] ebayExchangeToken succeeded: \(data)")
        }

        await loadIntegrations()
    }
    
    // MARK: - Mercari Shipping Preferences

    /// Loads the seller's saved Mercari shipping preferences from Firestore so they sync across
    /// devices. Returns nil if the user has never configured them (caller should collect them).
    /// Stored at `users/{uid}/settings/mercariShipping`.
    public func loadMercariShippingPreferences() async -> (acceptSuggestions: Bool, mode: String, carriers: [String], keepSmartPricing: Bool, soldOutAction: String)? { // swiftlint:disable:this large_tuple
        guard let uid = userId else { return nil }
        do {
            let doc = try await db.collection(usersCollection)
                .document(uid)
                .collection("settings")
                .document("mercariShipping")
                .getDocument()
            // `mode` marks a completed setup: the web / Settings › When sold out can create
            // this doc holding only `soldOutAction`, which must not skip first-time setup.
            guard doc.exists, let data = doc.data(), data["mode"] != nil else { return nil }
            let accept = data["acceptSuggestions"] as? Bool ?? true
            let mode = data["mode"] as? String ?? "cheapestPrepaid"
            let carriers = data["carriers"] as? [String] ?? ["usps"]
            // Smart Pricing: off by default (we switch it off before listing). See
            // MercariFormJS.mustDisableSmartPricing for the under-$10 rule that overrides this.
            let keepSmartPricing = data["keepSmartPricing"] as? Bool ?? false
            // What "sold out" does on Mercari (deactivate | delete); see MercariSoldOutAction.
            let soldOutAction = data["soldOutAction"] as? String ?? MercariSoldOutAction.deactivate.rawValue
            return (accept, mode, carriers, keepSmartPricing, soldOutAction)
        } catch {
            print("[IntegrationRepository] loadMercariShippingPreferences error: \(error)")
            return nil
        }
    }

    /// Persists the seller's Mercari shipping preferences to Firestore for cross-device sync.
    public func saveMercariShippingPreferences(acceptSuggestions: Bool, mode: String, carriers: [String], keepSmartPricing: Bool = false, soldOutAction: String = "deactivate") async {
        guard let uid = userId else { return }
        do {
            try await db.collection(usersCollection)
                .document(uid)
                .collection("settings")
                .document("mercariShipping")
                .setData([
                    "acceptSuggestions": acceptSuggestions,
                    "mode": mode,
                    "carriers": carriers,
                    "keepSmartPricing": keepSmartPricing,
                    "soldOutAction": soldOutAction,
                    "updatedAt": FieldValue.serverTimestamp()
                ], merge: true)
        } catch {
            print("[IntegrationRepository] saveMercariShippingPreferences error: \(error)")
        }
    }

    /// Account-level Facebook Marketplace posting defaults (`users/{uid}/settings/
    /// facebookPosting`). nil = never saved on any device → FacebookAutoPosterView
    /// collects them before the first post.
    public struct FacebookPostingPreferences {
        public var offerShipping: Bool
        public var hideFromFriends: Bool
        public var location: String
    }

    public func loadFacebookPostingPreferences() async -> FacebookPostingPreferences? {
        guard let uid = userId else { return nil }
        do {
            let doc = try await db.collection(usersCollection)
                .document(uid)
                .collection("settings")
                .document("facebookPosting")
                .getDocument()
            guard doc.exists, let data = doc.data() else { return nil }
            return FacebookPostingPreferences(
                offerShipping: data["offerShipping"] as? Bool ?? false,
                hideFromFriends: data["hideFromFriends"] as? Bool ?? false,
                location: data["location"] as? String ?? ""
            )
        } catch {
            print("[IntegrationRepository] loadFacebookPostingPreferences error: \(error)")
            return nil
        }
    }

    public func saveFacebookPostingPreferences(offerShipping: Bool, hideFromFriends: Bool, location: String) async {
        guard let uid = userId else { return }
        do {
            try await db.collection(usersCollection)
                .document(uid)
                .collection("settings")
                .document("facebookPosting")
                .setData([
                    "offerShipping": offerShipping,
                    "hideFromFriends": hideFromFriends,
                    "location": location,
                    "updatedAt": FieldValue.serverTimestamp()
                ], merge: true)
        } catch {
            print("[IntegrationRepository] saveFacebookPostingPreferences error: \(error)")
        }
    }

    /// Loads sales dashboard settings from Firestore. Returns defaults if not yet saved.
    /// Stored at `users/{uid}/settings/salesDashboard`.
    public func loadSalesDashboardSettings() async -> Bool {
        guard let uid = userId else { return true }
        do {
            let doc = try await db.collection(usersCollection)
                .document(uid)
                .collection("settings")
                .document("salesDashboard")
                .getDocument()
            guard doc.exists, let data = doc.data() else { return true }
            return data["mercariAutoImport"] as? Bool ?? true
        } catch {
            print("[IntegrationRepository] loadSalesDashboardSettings error: \(error)")
            return true
        }
    }

    /// Persists sales dashboard settings to Firestore for cross-device sync.
    public func saveSalesDashboardSettings(mercariAutoImport: Bool) async {
        guard let uid = userId else { return }
        do {
            try await db.collection(usersCollection)
                .document(uid)
                .collection("settings")
                .document("salesDashboard")
                .setData([
                    "mercariAutoImport": mercariAutoImport,
                    "updatedAt": FieldValue.serverTimestamp()
                ], merge: true)
        } catch {
            print("[IntegrationRepository] saveSalesDashboardSettings error: \(error)")
        }
    }

    /// Submits a cross-post event to the backend.
    /// Deletes a listing from API-based platforms (eBay, Etsy). Best-effort — never throws;
    /// failures are logged so the Wonni-side deletion always proceeds.
    /// Web-only platforms (Mercari, Facebook) cannot be deleted via API and are skipped.
    public func triggerCrossDelete(listingId: String, platforms: [String]) async {
        let functions = Functions.functions()
        for platform in platforms {
            let fn: String
            switch platform {
            case "ebay": fn = "ebayDeleteListing"
            case "etsy": fn = "etsyDeleteListing"
            default: continue
            }
            do {
                _ = try await functions.httpsCallable(fn).call(["productId": listingId])
                print("[IntegrationRepository] \(fn) delete succeeded for \(listingId)")
            } catch {
                print("[IntegrationRepository] \(fn) delete failed for \(listingId): \(error.localizedDescription)")
            }
        }
    }

    public func triggerCrossPost(listingId: String, platforms: [String]) async throws {
        print("[IntegrationRepository] Triggering cross-post for listing \(listingId) to \(platforms)")
        
        let functions = Functions.functions()
        for platform in platforms {
            // Map each API-based platform to its Cloud Function. Mercari/Facebook are not
            // API-driven (they post via in-app web autofill), so they're skipped here.
            let fn: String
            switch platform {
            case "ebay": fn = "ebayCreateListing"
            case "etsy": fn = "etsyCreateListing"
            default:
                print("[IntegrationRepository] Stub trigger for platform: \(platform)")
                continue
            }
            do {
                let result = try await functions.httpsCallable(fn).call(["productId": listingId])
                print("[IntegrationRepository] \(fn) succeeded: \(result.data)")
            } catch {
                print("[IntegrationRepository] \(fn) failed: \(error.localizedDescription)")
                throw error
            }
        }
    }
}

/// Fire-and-forget invocation of a Firebase callable function.
///
/// `HTTPSCallableResult` is not `Sendable`, so awaiting `.call(...)` and bringing
/// the result back into an actor-isolated context (e.g. a `Task {}` on the main
/// actor) is an error in Swift 6. This `nonisolated` helper consumes the result
/// locally and only ever exposes `Sendable` types (`[String: String]` in, `Bool`
/// out), so the non-Sendable value never crosses an isolation boundary.
@discardableResult
func callCloudFunction(_ name: String, _ data: [String: String] = [:]) async throws -> Bool {
    _ = try await Functions.functions().httpsCallable(name).call(data)
    return true
}

@discardableResult
func callCloudFunction(_ name: String, _ data: [String: Any]) async throws -> Bool {
    _ = try await Functions.functions().httpsCallable(name).call(data)
    return true
}
