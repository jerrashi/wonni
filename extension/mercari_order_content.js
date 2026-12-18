// Mercari order-status page reader. Runs on /transaction/order_status/<id>/ and answers
// MERCARI_READ_ORDER with what the RENDERED page shows: sold date, take-home, stage.
//
// Why a real page and not fetch(): the sold date, "You made" and the timeline are drawn
// by the client app, so the HTML a fetch() gets back does not have them (completed sales
// came back with no date). The iOS app reads the same data-testids from a WKWebView
// (CrossPostWebView.swift) — keep them in step.

(function () {
  if (window.__wonniMercariOrderInjected) return;
  window.__wonniMercariOrderInjected = true;

  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

  /** Timeline step -> sale status (same map as the iOS app). null = not a stage we track. */
  function stageToStatus(step) {
    const s = String(step || "").trim().toLowerCase();
    if (s === "complete") return "complete";
    if (s === "delivery") return "delivered";
    if (s === "in transit") return "shipped";
    if (s.includes("cancel")) return "cancelled";
    if (s.includes("return")) return "returned";
    return null;
  }

  function readOnce() {
    const money = document.querySelector('[data-testid="You-made-value"]')?.textContent.match(/\$\s*([0-9,]+(?:\.[0-9]{1,2})?)/);
    const date = document.querySelector('[data-testid="ItemSoldTime"]')?.textContent.match(/(\d{1,2}\/\d{1,2}\/\d{2,4})/);
    const steps = Array.from(document.querySelectorAll('[data-testid="TimelineStepName"]'));
    // The current step is the first one the page lists (iOS reads the first match too).
    const status = stageToStatus(steps[0]?.innerText);
    return {
      takeHome: money ? parseFloat(money[1].replace(/,/g, "")) : null,
      soldDate: date ? date[1] : null,
      status,
    };
  }

  /** Wait for the client render: done once the date is there (what we were missing),
   *  else give whatever showed up at the deadline. */
  async function readOrder(timeoutMs = 12000) {
    if (/\/login|\/signup/.test(location.href)) return { needsLogin: true };
    const end = Date.now() + timeoutMs;
    let out = readOnce();
    while (Date.now() < end && !out.soldDate) {
      await sleep(500);
      out = readOnce();
    }
    return out;
  }

  chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
    if (message?.type !== "MERCARI_READ_ORDER") return;
    readOrder().then(sendResponse).catch((e) => sendResponse({ error: e.message }));
    return true;
  });
})();
