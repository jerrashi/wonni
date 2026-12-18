//
//  SalesMetrics.swift
//  wonni
//
//  Sales-dashboard profit/aggregation math — mirrors the backend source of
//  truth in `functions/sales_metrics.js` (and its web mirror,
//  `web/src/lib/salesMetrics.js`). Keep the three in sync by hand — this is
//  compute logic, not a wire contract, so it isn't codegen'd.
//
//  Decision (2026-09-11, phase-3 sales-dashboard spec): takeHome should
//  almost always be real — eBay/Etsy come from the API, Mercari from a page
//  scrape. feeRates is only a backstop for the rare sale with no real
//  take-home. Hard-coded on purpose, not a remote config doc.
//
//  Cost lookup: there is no `Product`/`sourcePrice` Swift model yet (tracked
//  as open work), so callers pass a `costLookup: (String) -> Double?` keyed
//  by productId. Until that model exists, pass `{ _ in nil }` — cost (and
//  therefore the fee-% fallback branch of `net`) is simply 0, which is safe:
//  real `takeHome` already nets fees on its own.
//
//  Decision (2026-09-11, docs/specs/2026-09-11-stage-board-and-revenue-
//  accounting.md): excludedStatuses only gates the top-line `revenue` total
//  now, not `net`/`cost`/`units`/`count` — those always reflect every
//  non-deleted sale, so a cancelled/returned sale's real (possibly negative)
//  takeHome still shows as a loss instead of being zeroed out. See
//  isCounted vs isRevenueCounted below. NOTE: `sale.status` here is still
//  typed `SaleStatus` (the fixed 6-case enum) — the backend now accepts any
//  string (open, user-editable stage-board buckets), so this Swift model
//  will need a decode-fallback (e.g. an `.other(String)` case) before iOS
//  can round-trip a sale sitting in a custom bucket. Deferred to the iOS
//  step of that spec — not needed for excludedStatuses to keep working on
//  the 6 built-ins, which are permanent.
//

import Foundation

enum SalesMetrics {

    /// Estimated marketplace take-rate, applied to (item + shipping) revenue.
    /// Backstop only — real `sale.takeHome` always wins when present.
    static let feeRates: [String: Double] = [
        "ebay": 0.1325,
        "etsy": 0.095,
        "mercari": 0.10,
        "tiktok": 0.08,
        "wonni": 0,
        "manual": 0,
    ]

    /// Sale statuses excluded from revenue/net totals by default.
    static let excludedStatuses: Set<SaleStatus> = [.cancelled, .returned]

    static func feeEstimate(platform: String, revenue: Double) -> Double {
        round2(revenue * (feeRates[platform] ?? 0))
    }

    struct Financials {
        var revenue: Double
        var cost: Double
        var feesEstimate: Double?
        var net: Double
        var margin: Double?
        var netIsEstimate: Bool
    }

    /// Per-sale financials. `cost` is looked up via `costLookup(productId)`,
    /// defaulting to 0 when there's no id or no match.
    static func saleFinancials(_ sale: Sale, costLookup: (String) -> Double? = { _ in nil }) -> Financials {
        let quantity = max(sale.quantity ?? 1, 1)
        let itemRevenue = sale.priceSoldFor * Double(quantity)
        let shippingRevenue = sale.shippingRevenue ?? 0
        let revenue = round2(itemRevenue + shippingRevenue)

        // `actualCostPaid` (set via recordWeverseOrderPlaced) is the real
        // total spent to fulfill THIS sale — not a per-unit price, so it's
        // used as-is rather than multiplied by quantity. Falls back to the
        // estimated per-unit cost (costLookup(productId) * quantity) when
        // not present (the common case — most sales don't go through the
        // Weverse re-order flow).
        // A returned item came back to the seller: what it cost is not lost, only the money
        // the sale cost (fees, the label out, a return charge) — which is what takeHome holds.
        let isReturned = sale.status == .returned
        let cost: Double
        if isReturned {
            cost = 0
        } else if let actualCostPaid = sale.actualCostPaid {
            cost = round2(actualCostPaid)
        } else {
            let unitCost = sale.linkedProductId.flatMap(costLookup) ?? 0
            cost = round2(unitCost * Double(quantity))
        }

        let feesEstimate: Double?
        let net: Double
        let netIsEstimate: Bool

        if let takeHome = sale.takeHome {
            feesEstimate = nil
            net = round2(takeHome - cost)
            netIsEstimate = false
        } else if isReturned {
            // No real take-home on a returned sale: the loss is the original shipping label.
            feesEstimate = nil
            net = round2(-(sale.shippingLabelCost ?? 0))
            netIsEstimate = true
        } else {
            let shippingLabelCost = sale.shippingLabelCost ?? 0
            let fee = feeEstimate(platform: sale.platform, revenue: revenue)
            feesEstimate = fee
            net = round2(revenue - fee - shippingLabelCost - cost)
            netIsEstimate = true
        }

        let margin: Double? = revenue > 0 ? round2(net / revenue) : nil

        return Financials(revenue: revenue, cost: cost, feesEstimate: feesEstimate, net: net, margin: margin, netIsEstimate: netIsEstimate)
    }

    /// Every non-deleted sale is "real" — its actual `takeHome` (may be
    /// negative on a return) always counts toward `net`/`cost`/`units`/`count`.
    /// A cancelled order never happened: no money, no units, no count (it stays findable in
    /// its own bucket). A returned one did happen and may have cost something — it counts.
    static func isCounted(_ sale: Sale) -> Bool {
        sale.isDeleted != true && sale.status != .cancelled
    }

    /// Whether a counted sale's gross price counts toward the top-line
    /// `revenue` total. Excludes cancelled/returned by default (deferred:
    /// per-status configurability, wonni#70).
    static func isRevenueCounted(_ sale: Sale) -> Bool {
        !excludedStatuses.contains(sale.status)
    }

    struct GroupTotals {
        var count: Int = 0
        var units: Int = 0
        var revenue: Double = 0
        /// Sales counted toward `revenue`/`avgOrderValue` — excludes cancelled/returned.
        var revenueCount: Int = 0
        var net: Double = 0
        var cost: Double = 0
        var avgOrderValue: Double = 0
        var netIsEstimate: Bool = false
    }

    enum GroupBy {
        case platform
        case tag
    }

    struct AggregateResult {
        var totals: GroupTotals
        var groups: [(key: String, totals: GroupTotals)]
    }

    private static func groupKeys(for sale: Sale, groupBy: GroupBy) -> [String] {
        switch groupBy {
        case .platform:
            return [sale.platform.isEmpty ? "manual" : sale.platform]
        case .tag:
            let tags = sale.productTags ?? []
            return tags.isEmpty ? ["untagged"] : tags
        }
    }

    static func aggregate(_ sales: [Sale], costLookup: (String) -> Double? = { _ in nil }, groupBy: GroupBy? = nil) -> AggregateResult {
        let counted = sales.filter(isCounted)

        var totals = GroupTotals()
        var groupMap: [String: GroupTotals] = [:]
        var groupOrder: [String] = []

        for sale in counted {
            let fin = saleFinancials(sale, costLookup: costLookup)
            let quantity = max(sale.quantity ?? 1, 1)
            let revenueCounted = isRevenueCounted(sale)

            totals.count += 1
            totals.units += quantity
            totals.net = round2(totals.net + fin.net)
            totals.cost = round2(totals.cost + fin.cost)
            if fin.netIsEstimate { totals.netIsEstimate = true }
            if revenueCounted {
                totals.revenue = round2(totals.revenue + fin.revenue)
                totals.revenueCount += 1
            }

            if let groupBy {
                for key in groupKeys(for: sale, groupBy: groupBy) {
                    if groupMap[key] == nil {
                        groupMap[key] = GroupTotals()
                        groupOrder.append(key)
                    }
                    groupMap[key]!.count += 1
                    groupMap[key]!.units += quantity
                    groupMap[key]!.net = round2(groupMap[key]!.net + fin.net)
                    groupMap[key]!.cost = round2(groupMap[key]!.cost + fin.cost)
                    if fin.netIsEstimate { groupMap[key]!.netIsEstimate = true }
                    if revenueCounted {
                        groupMap[key]!.revenue = round2(groupMap[key]!.revenue + fin.revenue)
                        groupMap[key]!.revenueCount += 1
                    }
                }
            }
        }

        totals.avgOrderValue = totals.revenueCount > 0 ? round2(totals.revenue / Double(totals.revenueCount)) : 0
        let groups = groupOrder.map { key -> (key: String, totals: GroupTotals) in
            var g = groupMap[key]!
            g.avgOrderValue = g.revenueCount > 0 ? round2(g.revenue / Double(g.revenueCount)) : 0
            return (key: key, totals: g)
        }.sorted { $0.totals.revenue > $1.totals.revenue }

        return AggregateResult(totals: totals, groups: groups)
    }

    enum Bucket {
        case day, week, month
    }

    struct TrendPoint {
        var periodStart: Date
        var revenue: Double
        var net: Double
        var count: Int
    }

    private static func bucketStart(_ date: Date, bucket: Bucket) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let dayStart = cal.startOfDay(for: date)
        switch bucket {
        case .day:
            return dayStart
        case .month:
            let comps = cal.dateComponents([.year, .month], from: dayStart)
            return cal.date(from: comps)!
        case .week:
            // Monday-start, matching the JS mirrors.
            let weekday = cal.component(.weekday, from: dayStart) // 1=Sun..7=Sat
            let daysSinceMonday = (weekday + 5) % 7
            return cal.date(byAdding: .day, value: -daysSinceMonday, to: dayStart)!
        }
    }

    /// Bucket sales into a revenue/net trend over time, sorted ascending.
    static func trend(_ sales: [Sale], bucket: Bucket = .week, costLookup: (String) -> Double? = { _ in nil }) -> [TrendPoint] {
        let counted = sales.filter(isCounted)

        var buckets: [Date: TrendPoint] = [:]
        var order: [Date] = []

        for sale in counted {
            let periodStart = bucketStart(sale.soldAt.dateValue(), bucket: bucket)
            let fin = saleFinancials(sale, costLookup: costLookup)
            if buckets[periodStart] == nil {
                buckets[periodStart] = TrendPoint(periodStart: periodStart, revenue: 0, net: 0, count: 0)
                order.append(periodStart)
            }
            if isRevenueCounted(sale) {
                buckets[periodStart]!.revenue = round2(buckets[periodStart]!.revenue + fin.revenue)
            }
            buckets[periodStart]!.net = round2(buckets[periodStart]!.net + fin.net)
            buckets[periodStart]!.count += 1
        }

        return order.sorted().map { buckets[$0]! }
    }

    private static func round2(_ n: Double) -> Double {
        (n * 100).rounded() / 100
    }
}
