//
//  AutoLower.swift
//  wonni
//
//  "Auto-lower price": take an amount off the price every few days until a minimum.
//  The server does the lowering (functions/auto_lower.js) on every marketplace; Mercari's
//  part runs here (MercariPriceRunner). Same rules and wording as web/src/lib/autoLower.js.
//

import Foundation

struct AutoLowerSchedule: Equatable {
    var amount: Double
    var everyDays: Int
    var minPrice: Double

    static let intervals = [3, 5, 7, 14, 30]

    var dictionary: [String: Any] { ["amount": amount, "everyDays": everyDays, "minPrice": minPrice] }

    init(amount: Double, everyDays: Int, minPrice: Double) {
        self.amount = amount
        self.everyDays = everyDays
        self.minPrice = minPrice
    }

    /// products/{id}.autoLower; nil when it is off.
    init?(_ raw: Any?) {
        guard let raw = raw as? [String: Any],
              let amount = (raw["amount"] as? NSNumber)?.doubleValue,
              let days = (raw["everyDays"] as? NSNumber)?.intValue,
              let minPrice = (raw["minPrice"] as? NSNumber)?.doubleValue else { return nil }
        self.init(amount: amount, everyDays: days, minPrice: minPrice)
    }
}

/// The three rows as typed. nil on the form = off.
struct AutoLowerFields: Codable, Equatable {
    var amountText = ""
    var everyDays = 3
    var minText = ""

    init() {}
    init(_ schedule: AutoLowerSchedule) {
        amountText = Self.text(schedule.amount)
        everyDays = schedule.everyDays
        minText = Self.text(schedule.minPrice)
    }

    private static func text(_ value: Double) -> String { String(format: "%.2f", value) }

    /// nil until both numbers are there.
    var schedule: AutoLowerSchedule? {
        guard let amount = DraftEditFields.money(amountText), amount > 0,
              let minPrice = DraftEditFields.money(minText), minPrice > 0 else { return nil }
        return AutoLowerSchedule(amount: amount, everyDays: everyDays, minPrice: minPrice)
    }

    /// Why this can't be saved, or nil.
    func error(price: Double?) -> String? {
        guard (DraftEditFields.money(amountText) ?? 0) > 0 else { return "Enter how much to lower the price by." }
        guard let minPrice = DraftEditFields.money(minText), minPrice > 0 else { return "Enter a minimum price." }
        if let price, price > 0, minPrice > price { return "The minimum must be below the price." }
        return nil
    }
}

/// What the server has planned for a posted item (products/{id}.autoLowerState).
struct AutoLowerStatus: Equatable {
    var nextAt: Date?
    var nextPrice: Double?
    /// What the seller should know: a marketplace that refused, Mercari still waiting.
    var problems: [String] = []
    /// The price and interval `nextAt` was planned for.
    var price: Double?
    var everyDays: Int?

    init?(product: [String: Any]) {
        guard let schedule = AutoLowerSchedule(product["autoLower"]) else { return nil }
        let state = product["autoLowerState"] as? [String: Any] ?? [:]
        nextAt = (state["nextAt"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
        nextPrice = (state["nextPrice"] as? NSNumber)?.doubleValue
        price = (product["listingPrice"] as? NSNumber)?.doubleValue
        everyDays = schedule.everyDays
        if let error = state["error"] as? String, !error.isEmpty {
            problems.append("Last drop not updated everywhere, trying again within a day. \(error)")
        }
        if !((product["mercariPrice"] as? [String: Any])?["items"] as? [Any] ?? []).isEmpty {
            problems.append("The Mercari price is still being updated.")
        }
    }

    /// " · $38 on Jan 2" after a tile's price, or "".
    var tileText: String {
        guard let nextAt, let nextPrice else { return "" }
        return " · \(AutoLowerText.money(nextPrice)) on \(AutoLowerText.day(nextAt))"
    }
}

enum AutoLowerText {
    static func money(_ value: Double) -> String {
        value == value.rounded() ? "$\(Int(value))" : String(format: "$%.2f", value)
    }

    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    /// The line under the rows. `status` is the stored plan (nil for a draft or a new schedule).
    static func summary(
        _ fields: AutoLowerFields, price: Double?, paid: Double?, isDraft: Bool,
        status: AutoLowerStatus? = nil, now: Date = Date()
    ) -> (text: String, warn: Bool) {
        if let error = fields.error(price: price) { return (error, true) }
        guard let schedule = fields.schedule, let price, price > 0 else { return ("Set a price first.", true) }

        var text: String
        if price <= schedule.minPrice {
            text = "At your minimum price."
        } else {
            let drops = Int(((price - schedule.minPrice) / schedule.amount - 1e-9).rounded(.up))
            let next = money(max(schedule.minPrice, ((price - schedule.amount) * 100).rounded() / 100))
            if isDraft {
                text = "Drops to \(next) \(schedule.everyDays) days after you post it, "
                    + "down to \(money(schedule.minPrice)) after \(drops * schedule.everyDays) days."
            } else {
                let interval = Double(schedule.everyDays) * 86_400
                let unchanged = status?.price == price && status?.everyDays == schedule.everyDays
                let first = (unchanged ? status?.nextAt : nil) ?? now.addingTimeInterval(interval)
                text = "Next drop \(day(first)) to \(next)."
                if drops > 1 {
                    text += " Reaches \(money(schedule.minPrice)) on \(day(first.addingTimeInterval(Double(drops - 1) * interval)))."
                }
            }
        }
        if let paid, paid > 0, schedule.minPrice < paid {
            return (text + " The minimum is below the \(money(paid)) you paid.", true)
        }
        return (text, false)
    }
}
