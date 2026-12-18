const test = require("node:test");
const assert = require("node:assert/strict");
const { feeEstimate, saleFinancials, aggregate, trend, FEE_RATES } = require("../sales_metrics");

test("feeEstimate applies the platform rate to revenue", () => {
  assert.equal(feeEstimate("ebay", 100), 13.25);
  assert.equal(feeEstimate("etsy", 100), 9.5);
  assert.equal(feeEstimate("mercari", 100), 10);
  assert.equal(feeEstimate("tiktok", 100), 8);
  assert.equal(feeEstimate("wonni", 100), 0);
  assert.equal(feeEstimate("manual", 100), 0);
  assert.equal(feeEstimate("unknown-platform", 100), 0);
});

test("saleFinancials: real takeHome wins, no fee estimate applied", () => {
  const sale = { priceSoldFor: 50, quantity: 1, platform: "ebay", takeHome: 40 };
  const product = { sourcePrice: 10 };
  const fin = saleFinancials(sale, product);
  assert.equal(fin.revenue, 50);
  assert.equal(fin.cost, 10);
  assert.equal(fin.net, 30); // 40 takeHome - 10 cost
  assert.equal(fin.netIsEstimate, false);
  assert.equal(fin.feesEstimate, null);
  assert.equal(fin.margin, 0.6);
});

test("saleFinancials: falls back to fee-% estimate when takeHome is null", () => {
  const sale = { priceSoldFor: 100, quantity: 1, platform: "ebay", takeHome: null, shippingLabelCost: 5 };
  const product = { sourcePrice: 20 };
  const fin = saleFinancials(sale, product);
  // revenue 100, fee 13.25, label 5, cost 20 -> net = 100-13.25-5-20 = 61.75
  assert.equal(fin.revenue, 100);
  assert.equal(fin.feesEstimate, 13.25);
  assert.equal(fin.net, 61.75);
  assert.equal(fin.netIsEstimate, true);
});

test("saleFinancials: quantity multiplies item price and cost, not shipping", () => {
  const sale = { priceSoldFor: 10, quantity: 3, platform: "manual", shippingRevenue: 4, takeHome: null };
  const product = { sourcePrice: 2 };
  const fin = saleFinancials(sale, product);
  assert.equal(fin.revenue, 34); // 10*3 + 4
  assert.equal(fin.cost, 6); // 2*3
  assert.equal(fin.netIsEstimate, true); // manual has 0% fee but still "estimate" since no real takeHome
  assert.equal(fin.net, 28); // 34 - 0 fee - 0 label - 6 cost
});

test("saleFinancials: actualCostPaid wins over product.sourcePrice as the cost basis", () => {
  const sale = { priceSoldFor: 50, quantity: 1, platform: "ebay", takeHome: 40, actualCostPaid: 18.5 };
  const product = { sourcePrice: 10 };
  const fin = saleFinancials(sale, product);
  assert.equal(fin.cost, 18.5);
  assert.equal(fin.net, 21.5); // 40 takeHome - 18.5 actual cost
});

test("saleFinancials: actualCostPaid is a real TOTAL for the sale, not multiplied by quantity", () => {
  const sale = { priceSoldFor: 10, quantity: 3, platform: "manual", takeHome: 20, actualCostPaid: 6 };
  const product = { sourcePrice: 2 };
  const fin = saleFinancials(sale, product);
  assert.equal(fin.cost, 6); // not 6*3
  assert.equal(fin.net, 14); // 20 - 6
});

test("saleFinancials: falls back to product.sourcePrice when actualCostPaid is absent/null", () => {
  const sale = { priceSoldFor: 50, quantity: 2, platform: "ebay", takeHome: 40, actualCostPaid: null };
  const product = { sourcePrice: 10 };
  const fin = saleFinancials(sale, product);
  assert.equal(fin.cost, 20); // 10 * 2, unaffected by null actualCostPaid
});

test("saleFinancials: missing product defaults cost to 0", () => {
  const sale = { priceSoldFor: 25, quantity: 1, platform: "manual", takeHome: 25 };
  const fin = saleFinancials(sale, null);
  assert.equal(fin.cost, 0);
  assert.equal(fin.net, 25);
});

test("saleFinancials: revenue 0 gives null margin, no divide-by-zero", () => {
  const sale = { priceSoldFor: 0, quantity: 1, platform: "manual", takeHome: 0 };
  const fin = saleFinancials(sale, null);
  assert.equal(fin.revenue, 0);
  assert.equal(fin.margin, null);
});

test("aggregate: deleted and cancelled sales are excluded from everything; returned only from revenue", () => {
  const sales = [
    { priceSoldFor: 100, platform: "ebay", takeHome: 90, status: "complete" },
    { priceSoldFor: 50, platform: "ebay", takeHome: 45, status: "cancelled" },
    { priceSoldFor: 30, platform: "ebay", takeHome: -3, status: "returned" },
    { priceSoldFor: 20, platform: "ebay", takeHome: 18, status: "complete", isDeleted: true },
  ];
  const { totals } = aggregate(sales, {});
  // A cancelled order never happened; a returned one did and its loss counts.
  assert.equal(totals.count, 2);
  assert.equal(totals.units, 2);
  assert.equal(totals.net, 90 - 3);
  assert.equal(totals.revenue, 100);
  assert.equal(totals.revenueCount, 1);
  assert.equal(totals.avgOrderValue, 100);
});

test("aggregate: a returned sale's real negative takeHome shows as a net loss, zero revenue", () => {
  // eBay/Etsy: takeHome is SALE + REFUND - label (sale_poller), so the loss is the label
  // plus any fee that was not refunded.
  const { totals } = aggregate([{ priceSoldFor: 40, platform: "ebay", takeHome: -8.4, status: "returned" }], {});
  assert.equal(totals.revenue, 0);
  assert.equal(totals.revenueCount, 0);
  assert.equal(totals.count, 1);
  assert.equal(totals.net, -8.4);
});

test("returned: the item came back, so its cost is not a loss (only the money the sale cost)", () => {
  const sale = { priceSoldFor: 40, platform: "ebay", takeHome: -8.4, status: "returned", productId: "p" };
  const fin = saleFinancials(sale, { sourcePrice: 15 });
  assert.equal(fin.cost, 0);
  assert.equal(fin.net, -8.4);
  assert.equal(saleFinancials({ ...sale, status: "complete" }, { sourcePrice: 15 }).cost, 15);
});

test("returned on Mercari: no return charge, so the loss is exactly the original shipping label", () => {
  const withLabel = saleFinancials({ priceSoldFor: 40, platform: "mercari", takeHome: null, shippingLabelCost: 6.5, status: "returned" }, { sourcePrice: 12 });
  assert.equal(withLabel.net, -6.5);
  assert.equal(withLabel.netIsEstimate, true);
  const noLabel = saleFinancials({ priceSoldFor: 40, platform: "mercari", takeHome: 0, status: "returned" }, { sourcePrice: 12 });
  assert.equal(noLabel.net, 0);
  assert.equal(saleFinancials({ priceSoldFor: 40, platform: "mercari", status: "returned" }, null).net, 0);
});

test("aggregate: a cancelled sale counts for nothing, whatever its takeHome", () => {
  for (const takeHome of [null, -5, 30]) {
    const { totals } = aggregate([{ priceSoldFor: 40, platform: "ebay", takeHome, status: "cancelled" }], {});
    assert.deepEqual([totals.count, totals.units, totals.revenue, totals.net, totals.cost], [0, 0, 0, 0, 0]);
  }
});

test("aggregate: groups by platform, sorted by revenue desc", () => {
  const sales = [
    { priceSoldFor: 100, platform: "ebay", takeHome: 90, status: "complete" },
    { priceSoldFor: 200, platform: "etsy", takeHome: 180, status: "complete" },
    { priceSoldFor: 50, platform: "ebay", takeHome: 45, status: "complete" },
  ];
  const { totals, groups } = aggregate(sales, {}, { groupBy: "platform" });
  assert.equal(totals.count, 3);
  assert.equal(totals.revenue, 350);
  assert.equal(groups.length, 2);
  assert.equal(groups[0].key, "etsy");
  assert.equal(groups[0].totals.revenue, 200);
  assert.equal(groups[1].key, "ebay");
  assert.equal(groups[1].totals.revenue, 150);
});

test("aggregate: groups by tag, untagged bucket for no productTags", () => {
  const sales = [
    { priceSoldFor: 10, platform: "manual", takeHome: 10, status: "complete", productTags: ["kpop", "photocard"] },
    { priceSoldFor: 20, platform: "manual", takeHome: 20, status: "complete" },
  ];
  const { groups } = aggregate(sales, {}, { groupBy: "tag" });
  const keys = groups.map((g) => g.key).sort();
  assert.deepEqual(keys, ["kpop", "photocard", "untagged"]);
});

test("aggregate: looks up cost via productsById", () => {
  const sales = [{ priceSoldFor: 100, platform: "ebay", takeHome: 90, status: "complete", productId: "p1" }];
  const { totals } = aggregate(sales, { p1: { sourcePrice: 15 } });
  assert.equal(totals.cost, 15);
});

test("aggregate: a sale's actualCostPaid overrides its linked product's sourcePrice", () => {
  const sales = [{ priceSoldFor: 100, platform: "ebay", takeHome: 90, status: "complete", productId: "p1", actualCostPaid: 22 }];
  const { totals } = aggregate(sales, { p1: { sourcePrice: 15 } });
  assert.equal(totals.cost, 22);
});

test("aggregate: netIsEstimate true when any counted sale used the fallback", () => {
  const sales = [
    { priceSoldFor: 100, platform: "ebay", takeHome: 90, status: "complete" },
    { priceSoldFor: 50, platform: "ebay", takeHome: null, status: "complete" },
  ];
  const { totals } = aggregate(sales, {});
  assert.equal(totals.netIsEstimate, true);
});

test("trend: buckets by day/week/month and sorts ascending", () => {
  const sales = [
    { priceSoldFor: 10, platform: "manual", takeHome: 10, status: "complete", soldAt: "2026-01-15T12:00:00Z" },
    { priceSoldFor: 20, platform: "manual", takeHome: 20, status: "complete", soldAt: "2026-01-01T00:00:00Z" },
    { priceSoldFor: 30, platform: "manual", takeHome: 30, status: "complete", soldAt: "2026-02-01T00:00:00Z" },
  ];
  const monthly = trend(sales, { bucket: "month" });
  assert.equal(monthly.length, 2);
  assert.equal(monthly[0].periodStart, "2026-01-01T00:00:00.000Z");
  assert.equal(monthly[0].revenue, 30);
  assert.equal(monthly[1].periodStart, "2026-02-01T00:00:00.000Z");
  assert.equal(monthly[1].revenue, 30);
});

test("trend: week bucket starts on Monday", () => {
  // 2026-01-15 is a Thursday
  const sales = [{ priceSoldFor: 10, platform: "manual", takeHome: 10, status: "complete", soldAt: "2026-01-15T12:00:00Z" }];
  const weekly = trend(sales, { bucket: "week" });
  assert.equal(weekly.length, 1);
  assert.equal(weekly[0].periodStart, "2026-01-12T00:00:00.000Z"); // Monday of that week
});

test("trend: excludes isDeleted, cancelled and sales with no soldAt; returned shows net but not revenue", () => {
  const sales = [
    { priceSoldFor: 10, platform: "manual", takeHome: 10, status: "returned", soldAt: "2026-01-15T00:00:00Z" },
    { priceSoldFor: 10, platform: "manual", takeHome: 10, status: "cancelled", soldAt: "2026-01-16T00:00:00Z" },
    { priceSoldFor: 10, platform: "manual", takeHome: 10, status: "complete" }, // no soldAt
    { priceSoldFor: 999, platform: "manual", takeHome: 999, status: "complete", isDeleted: true, soldAt: "2026-01-15T00:00:00Z" },
  ];
  const weekly = trend(sales, { bucket: "week" });
  assert.equal(weekly.length, 1); // only the returned sale has both isCounted + soldAt
  assert.equal(weekly[0].revenue, 0); // returned excluded from revenue
  assert.equal(weekly[0].net, 10); // real takeHome still counts
  assert.equal(weekly[0].count, 1);
});

test("trend: accepts Firestore-Timestamp-shaped soldAt (toDate())", () => {
  const fakeTimestamp = { toDate: () => new Date("2026-03-05T00:00:00Z") };
  const sales = [{ priceSoldFor: 10, platform: "manual", takeHome: 10, status: "complete", soldAt: fakeTimestamp }];
  const monthly = trend(sales, { bucket: "month" });
  assert.equal(monthly.length, 1);
  assert.equal(monthly[0].periodStart, "2026-03-01T00:00:00.000Z");
});

test("FEE_RATES table matches the documented percentages", () => {
  assert.deepEqual(FEE_RATES, { ebay: 0.1325, etsy: 0.095, mercari: 0.10, tiktok: 0.08, wonni: 0, manual: 0 });
});
