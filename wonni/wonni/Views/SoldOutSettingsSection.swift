//
//  SoldOutSettingsSection.swift
//  wonni
//
//  Settings › "When sold out": what marking a listing out of stock (or a sale taking
//  the last unit) does on eBay and on Mercari. Both are account-wide and shared with
//  the web dashboard's Settings › When sold out:
//    eBay    → users/{uid}/sellingSettings/default.ebaySoldOutAction  ("zero" | "end"),
//              read by the server's sale cascade (functions/sales.js).
//    Mercari → users/{uid}/settings/mercariShipping.soldOutAction ("deactivate" | "delete"),
//              read here by SoldOutRunner / PlatformRemovalRunner from its local copy.
//

import FirebaseAuth
import FirebaseFirestore
import SwiftUI

/// What "sold out" does on eBay. The server does the work; the app only stores the choice.
enum EbaySoldOutAction: String, CaseIterable, Identifiable {
    /// Quantity 0. Stays up as out of stock only with eBay's out-of-stock option on.
    case zero
    /// Wonni ends the listing; a restock posts it again with the same offer.
    case end
    var id: String { rawValue }

    static let storageKey = "ebaySoldOutAction"

    var label: String { self == .zero ? "Set quantity to 0" : "End listing" }
}

enum SoldOutSettings {
    private static var uid: String? { Auth.auth().currentUser?.uid }

    private static func sellingDoc(_ uid: String) -> DocumentReference {
        Firestore.firestore().collection("users").document(uid).collection("sellingSettings").document("default")
    }

    private static func mercariDoc(_ uid: String) -> DocumentReference {
        Firestore.firestore().collection("users").document(uid).collection("settings").document("mercariShipping")
    }

    /// Copies both choices from Firestore into UserDefaults, so a change made on the web
    /// reaches the next sold-out run. Called at launch and when Settings opens.
    static func refreshFromCloud() async {
        guard let uid else { return }
        async let selling = try? sellingDoc(uid).getDocument()
        async let mercari = try? mercariDoc(uid).getDocument()
        let defaults = UserDefaults.standard
        if let raw = await selling?.data()?["ebaySoldOutAction"] as? String, EbaySoldOutAction(rawValue: raw) != nil {
            defaults.set(raw, forKey: EbaySoldOutAction.storageKey)
        }
        if let raw = await mercari?.data()?["soldOutAction"] as? String, MercariSoldOutAction(rawValue: raw) != nil {
            defaults.set(raw, forKey: MercariSoldOutAction.storageKey)
        }
    }

    static func save(ebay action: EbaySoldOutAction) async {
        guard let uid else { return }
        try? await sellingDoc(uid).setData(["ebaySoldOutAction": action.rawValue], merge: true)
    }

    /// Writes only this field: the shipping preferences in the same doc are left alone.
    static func save(mercari action: MercariSoldOutAction) async {
        guard let uid else { return }
        try? await mercariDoc(uid).setData(["soldOutAction": action.rawValue], merge: true)
    }
}

struct SoldOutSettingsSection: View {
    @AppStorage(EbaySoldOutAction.storageKey) private var ebayRaw = EbaySoldOutAction.zero.rawValue
    @AppStorage(MercariSoldOutAction.storageKey) private var mercariRaw = MercariSoldOutAction.deactivate.rawValue

    private var ebay: Binding<EbaySoldOutAction> {
        Binding(
            get: { EbaySoldOutAction(rawValue: ebayRaw) ?? .zero },
            set: { value in
                ebayRaw = value.rawValue
                Task { await SoldOutSettings.save(ebay: value) }
            }
        )
    }

    private var mercari: Binding<MercariSoldOutAction> {
        Binding(
            get: { MercariSoldOutAction(rawValue: mercariRaw) ?? .deactivate },
            set: { value in
                mercariRaw = value.rawValue
                Task { await SoldOutSettings.save(mercari: value) }
            }
        )
    }

    var body: some View {
        Section {
            Picker("eBay", selection: ebay) {
                ForEach(EbaySoldOutAction.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("ebaySoldOutActionPicker")
            Picker("Mercari", selection: mercari) {
                ForEach(MercariSoldOutAction.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("mercariSoldOutActionPicker")
        } header: {
            Text("When sold out")
        } footer: {
            Text(footer)
        }
        .task { await SoldOutSettings.refreshFromCloud() }
    }

    private var footer: String {
        let ebayLine = ebay.wrappedValue == .end
            ? "eBay: the listing ends, and a restock posts it again."
            : "eBay: stays up as out of stock if eBay's out-of-stock option is on; otherwise eBay ends it."
        let mercariLine = mercari.wrappedValue == .delete
            ? "Mercari: removed, and a restock posts it again from scratch."
            : "Mercari: kept with its likes and views for a restock."
        return ebayLine + "\n" + mercariLine
    }
}
