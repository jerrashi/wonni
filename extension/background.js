// Manifest V3 service worker
// Relays IMPORT_PRODUCT messages from content.js to the Cloud Function using a stored Firebase ID token.

const DEFAULT_DASHBOARD_URL = "https://wonni-app.web.app/web";
const FUNCTIONS_BASE = "https://us-central1-wonni-app.cloudfunctions.net";
const IMPORT_FUNCTIONS = {
  aliexpress: `${FUNCTIONS_BASE}/aliexpressImportProduct`,
  weverse: `${FUNCTIONS_BASE}/weverseImportProduct`,
};

// The dashboard SPA is always served at <origin>/web (Phase B merge, sharing
// wonni-app's Hosting site) — normalize to that regardless of what path the
// caller happened to be on when it sent its origin.
function normalizeDashboardUrl(rawUrl) {
  try {
    return new URL(rawUrl).origin + "/web";
  } catch {
    return DEFAULT_DASHBOARD_URL;
  }
}

// Origins the dashboard bridge content script runs on (manifest content_scripts).
const DASHBOARD_ORIGINS = new Set([
  "https://wonni-app.web.app",
  "http://localhost:5173", "http://localhost:5174", "http://localhost:5175", "http://localhost:5176",
]);
function isDashboardOrigin(raw) {
  try { return DASHBOARD_ORIGINS.has(new URL(raw).origin); } catch { return false; }
}

async function getDashboardUrl() {
  const { dashboardBaseUrl } = await chrome.storage.local.get(["dashboardBaseUrl"]);
  return normalizeDashboardUrl(dashboardBaseUrl);
}

// Receive token + fee rate updates from the web app
chrome.runtime.onMessageExternal.addListener((message, _sender, sendResponse) => {
  if (message.type === "SET_TOKEN") {
    chrome.storage.local.set({ idToken: message.idToken, userEmail: message.email });
    sendResponse({ ok: true });
  }
  if (message.type === "SET_DASHBOARD_URL") {
    chrome.storage.local.set({ dashboardBaseUrl: normalizeDashboardUrl(message.dashboardBaseUrl) });
    sendResponse({ ok: true });
  }
  if (message.type === "SET_FEE_RATE") {
    chrome.storage.local.set({ tiktokFeeRate: message.feeRate });
    sendResponse({ ok: true });
  }
  if (message.type === "START_MERCARI_CROSS_POST") {
    handleStartMercariCrossPost(message.payload)
      .then(sendResponse)
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "START_MERCARI_EDIT") {
    handleStartMercariEdit(message.payload)
      .then(sendResponse)
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "CHECK_MERCARI_PULL_SYNC") {
    handleCheckMercariPullSync(message.mercariItemId)
      .then(sendResponse)
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  return true;
});

chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
  // Sales refresh. Only from this extension's own dashboard bridge content script,
  // running in a Wonni dashboard tab: the answer carries the user's Mercari sales.
  if (message.type === "SCAN_MERCARI_SALES") {
    if (sender.id !== chrome.runtime.id || !isDashboardOrigin(sender.origin ?? sender.tab?.url)) {
      sendResponse({ error: "Not allowed." });
      return false;
    }
    handleScanMercariSales(message.knownIds, message.openIds)
      .then(sendResponse)
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  // The sold-list scanner (a content script on mercari.com) asks for one order page to be
  // read in a real background tab, because its date / take-home / stage are client-rendered.
  if (message.type === "MERCARI_READ_ORDER_TAB") {
    if (sender.id !== chrome.runtime.id || !/^https:\/\/(www\.)?mercari\.com$/.test(sender.origin ?? "")
        || !/^m\d+$/.test(String(message.id ?? ""))) {
      sendResponse({ error: "Not allowed." });
      return false;
    }
    readMercariOrderTab(message.id).then(sendResponse).catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "IMPORT_PRODUCT") {
    handleImport(message.data, message.source ?? "aliexpress")
      .then(sendResponse)
      .catch((e) => sendResponse({ error: e.message }));
    return true; // keep channel open for async response
  }
  if (message.type === "BULK_IMPORT_PRODUCTS") {
    handleBulkImport(message.items, message.source ?? "weverse")
      .then(sendResponse)
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "START_MERCARI_CROSS_POST") {
    handleStartMercariCrossPost(message.payload)
      .then(sendResponse)
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "GET_MERCARI_PAYLOAD") {
    chrome.storage.local.get(["pendingMercariPayload"], (res) => {
      sendResponse({ payload: res.pendingMercariPayload ?? null });
    });
    return true;
  }
  if (message.type === "GET_MERCARI_EDIT_PAYLOAD") {
    chrome.storage.local.get(["pendingMercariEditPayload"], (res) => {
      sendResponse({ payload: res.pendingMercariEditPayload ?? null });
    });
    return true;
  }
  if (message.type === "MERCARI_CROSS_POST_RESULT") {
    handleMercariCrossPostResult(message, sender.tab?.id)
      .then(() => sendResponse({ ok: true }))
      .catch(() => sendResponse({ ok: true })); // best-effort; content script doesn't retry on this response
    return true;
  }
  if (message.type === "MERCARI_EDIT_RESULT") {
    handleMercariEditResult(message, sender.tab?.id)
      .then(() => sendResponse({ ok: true }))
      .catch(() => sendResponse({ ok: true }));
    return true;
  }
  if (message.type === "FETCH_MERCARI_IMAGE") {
    fetchImageAsBase64(message.url)
      .then((base64) => sendResponse({ base64 }))
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "LIST_WEVERSE_ORDER_TASKS") {
    handleListWeverseOrderTasks(message.status)
      .then((result) => sendResponse(result))
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "RECORD_WEVERSE_ORDER_PLACED") {
    handleRecordWeverseOrderPlaced(message.payload)
      .then((result) => sendResponse(result))
      .catch((e) => sendResponse({ error: e.message }));
    return true;
  }
  if (message.type === "OPEN_WEVERSE_ORDER_URL") {
    if (message.url) chrome.tabs.create({ url: message.url, active: true });
    sendResponse({ ok: true });
    return true;
  }
  if (message.type === "ESTIMATE_SHIPPING_COST") {
    handleEstimateShippingCost(message.productUrl)
      .then((result) => sendResponse(result))
      .catch((e) => sendResponse({ shippingCost: null, error: e.message, errorCode: "UNKNOWN" }));
    return true;
  }
  if (message.type === "OPEN_WEVERSE_ADDRESS_PAGE") {
    // Guessed URL — shop.weverse.io's account/shipping-address settings page
    // isn't documented, so this is a best-effort deep link (same caveat as
    // weverse_content.js's probe endpoints). If it's wrong, the user still
    // lands on the Weverse site and can navigate to their address settings
    // by hand from there.
    chrome.tabs.create({ url: "https://shop.weverse.io/en/my/delivery-address", active: true });
    sendResponse({ ok: true });
    return true;
  }
});

// Content scripts' own fetch()/XHR calls are still subject to the PAGE's CORS policy
// in Manifest V3 — host_permissions only exempts requests made from a non-page
// context like this service worker. Mercari's page can't fetch our Storage-hosted
// product images directly (no Access-Control-Allow-Origin), so the background
// script fetches them here and hands the content script base64 bytes instead.
async function fetchImageAsBase64(url) {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`Image fetch failed (${res.status})`);
  const buffer = await res.arrayBuffer();
  const bytes = new Uint8Array(buffer);
  let binary = "";
  const chunkSize = 0x8000;
  for (let i = 0; i < bytes.length; i += chunkSize) {
    binary += String.fromCharCode.apply(null, bytes.subarray(i, i + chunkSize));
  }
  return btoa(binary);
}

// The content script reports its final outcome (success or timeout) here after
// driving the sell form. This is the only place that advances Firestore's
// listingStatus.mercari past "posting" — without it a cross-post looks stuck
// forever regardless of whether it actually succeeded.
async function handleMercariCrossPostResult(message, tabId) {
  const { idToken, pendingMercariPayload } = await chrome.storage.local.get(["idToken", "pendingMercariPayload"]);
  // Only clear the pending payload if it's still the one THIS report is about — a
  // stale/leftover tab from an earlier attempt (e.g. one that sat polling for its
  // full 3-minute timeout) can report long after a newer cross-post has already
  // stored its own payload; clearing unconditionally would wipe that newer attempt
  // out from under it before its content script ever reads it. Checking variantId
  // too matters now that multiple variants of the same product post sequentially.
  if (pendingMercariPayload?.productId === message.productId
    && pendingMercariPayload?.variantId === message.variantId) {
    await chrome.storage.local.remove(["pendingMercariPayload"]);
  }

  // Close the tab once the listing is confirmed live — speeds up bulk listing by
  // not leaving a trail of "done" tabs open. Only on success; leave failed/timed-out
  // tabs open so the form is there to finish or debug by hand. A success that carries
  // a warning (Smart Pricing left on) also stays open so the banner is seen.
  if (message.success && !message.warning && tabId != null) {
    chrome.tabs.remove(tabId).catch(() => {});
  }

  if (!idToken || !message.productId) return;

  await reportMercariStatus(idToken, message.productId, {
    variantId: message.variantId,
    status: message.success ? "active" : "failed",
    listingId: message.mercariItemId ?? null,
    url: message.mercariUrl ?? null,
    error: message.success ? null : (message.error ?? "Cross-post did not complete."),
    syncedTitle: message.syncedTitle,
    syncedDescription: message.syncedDescription,
    syncedPrice: message.syncedPrice,
    syncedImages: message.syncedImages,
  });
}

async function handleStartMercariCrossPost(payload) {
  if (!payload || !payload.title) {
    throw new Error("Invalid cross-post payload.");
  }
  await chrome.storage.local.set({ pendingMercariPayload: payload });
  const tab = await chrome.tabs.create({ url: "https://www.mercari.com/sell/", active: true });
  return { ok: true, tabId: tab.id };
}

// Pushes an edit payload (full desired state + diff of what changed) to an
// already-live Mercari listing by opening its edit page and letting
// mercari_content.js's runMercariEditFlow pick it up.
async function handleStartMercariEdit(payload) {
  if (!payload || !payload.productId || !payload.mercariItemId) {
    throw new Error("Invalid edit payload — missing productId or mercariItemId.");
  }
  await chrome.storage.local.set({ pendingMercariEditPayload: payload });
  const tab = await chrome.tabs.create({
    url: `https://www.mercari.com/sell/edit/${payload.mercariItemId}/`,
    active: true,
  });
  return { ok: true, tabId: tab.id };
}

// Mirrors handleMercariCrossPostResult, but for a sync-to-Mercari push: doesn't
// touch listingId/listingUrl (those don't change on an edit) and reports the
// new mercariSynced* baseline on success so the next push diffs against it.
async function handleMercariEditResult(message, tabId) {
  const { idToken, pendingMercariEditPayload } = await chrome.storage.local.get([
    "idToken", "pendingMercariEditPayload",
  ]);
  if (pendingMercariEditPayload?.productId === message.productId
    && pendingMercariEditPayload?.variantId === message.variantId) {
    await chrome.storage.local.remove(["pendingMercariEditPayload"]);
  }

  if (message.success && tabId != null) {
    chrome.tabs.remove(tabId).catch(() => {});
  }

  if (!idToken || !message.productId) return;

  await reportMercariStatus(idToken, message.productId, {
    variantId: message.variantId,
    status: message.success ? "active" : "failed",
    error: message.success ? null : (message.error ?? "Sync to Mercari did not complete."),
    syncedTitle: message.syncedTitle,
    syncedDescription: message.syncedDescription,
    syncedPrice: message.syncedPrice,
    syncedImages: message.syncedImages,
  });
}

async function handleImport(productData, source) {
  const { idToken } = await chrome.storage.local.get(["idToken"]);
  const dashboardUrl = await getDashboardUrl();
  if (!idToken) {
    // Open dashboard so user can sign in; token is saved by popup.js after login
    chrome.tabs.create({ url: `${dashboardUrl}/login` });
    throw new Error("Sign in to Wonni Drop first.");
  }

  // Weverse: server re-scrapes from the URL (plus an optional client-probed
  // shipping estimate — see weverse_content.js's probeShippingCost). AliExpress:
  // send scraped page data.
  const payload = source === "weverse"
    ? { productUrl: productData.productUrl, shippingCost: productData.shippingCost ?? null }
    : { scrapedData: productData };

  const response = await fetch(IMPORT_FUNCTIONS[source] ?? IMPORT_FUNCTIONS.aliexpress, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${idToken}`,
    },
    body: JSON.stringify({ data: payload }),
  });

  if (!response.ok) {
    const body = await response.text();
    throw new Error(`Import failed (${response.status}): ${body}`);
  }

  const json = await response.json();
  const productId = json?.result?.productId;
  chrome.tabs.create({ url: `${dashboardUrl}/?imported=${productId}` });
  return { productId };
}

async function handleBulkImport(items, source) {
  const { idToken } = await chrome.storage.local.get(["idToken"]);
  const dashboardUrl = await getDashboardUrl();
  if (!idToken) {
    chrome.tabs.create({ url: `${dashboardUrl}/login` });
    throw new Error("Sign in to Wonni Drop first.");
  }

  const endpoint = `${FUNCTIONS_BASE}/weverseBulkImportProducts`;
  const response = await fetch(endpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${idToken}`,
    },
    body: JSON.stringify({ data: { items } }),
  });

  if (!response.ok) {
    const body = await response.text();
    throw new Error(`Bulk import failed (${response.status}): ${body}`);
  }

  const json = await response.json();
  return json?.result ?? { importedCount: 0 };
}

// Reports a Mercari cross-post outcome to Firestore via updateMercariListingStatus.
// Best-effort — a failed status write shouldn't throw back into the content script.
async function reportMercariStatus(idToken, productId, outcome) {
  await fetch(`${FUNCTIONS_BASE}/updateMercariListingStatus`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${idToken}` },
    body: JSON.stringify({
      data: {
        productId,
        variantId: outcome.variantId ?? null,
        status: outcome.status,
        listingId: outcome.listingId ?? null,
        url: outcome.url ?? null,
        category: outcome.category ?? null,
        error: outcome.error ?? null,
        syncedTitle: outcome.syncedTitle ?? null,
        syncedDescription: outcome.syncedDescription ?? null,
        syncedPrice: outcome.syncedPrice ?? null,
        syncedImages: outcome.syncedImages ?? null,
      },
    }),
  }).catch(() => {});
}

// Sales refresh from the web dashboard: reads Mercari's "in progress" then
// "complete" list (sortBy=7 = Last updated) in a background tab each, skipping
// already-known ids and stopping after 10 in a row, and returns the new rows. Records nothing — the
// dashboard sends the rows to reviewMercariSales. (Replaced the old auto-record
// on every visit to the in-progress page, 2026-11-14.)
async function handleScanMercariSales(knownIds = [], openIds = []) {
  const rows = [];
  const seen = new Set();
  // `openIds` = recorded sales that are not finished (pending / shipped / delivered): the
  // first tab also re-reads their order pages so a cancellation / return / delivery shows.
  let first = true;
  for (const tab of ["in_progress", "complete"]) {
    const result = await scanMercariTab(tab, knownIds, first ? openIds : []);
    first = false;
    if (result.needsLogin) return { needsLogin: true, rows: [] };
    if (result.error) return { error: result.error, rows };
    for (const r of result.rows ?? []) {
      if (!seen.has(r.mercariItemId)) { seen.add(r.mercariItemId); rows.push(r); }
    }
  }
  return { rows };
}

/** Reads one order-status page in a background tab (see mercari_order_content.js). */
async function readMercariOrderTab(id) {
  const tab = await chrome.tabs.create({ url: `https://www.mercari.com/transaction/order_status/${id}/`, active: false });
  try {
    const deadline = Date.now() + 25000;
    while (Date.now() < deadline) {
      const info = await chrome.tabs.get(tab.id).catch(() => null);
      if (info?.url && /\/login|\/signup/.test(info.url)) return { needsLogin: true };
      const res = await new Promise((resolve) => {
        chrome.tabs.sendMessage(tab.id, { type: "MERCARI_READ_ORDER" }, (r) => {
          resolve(chrome.runtime.lastError ? null : r);
        });
      });
      if (res) return res;
      await new Promise((r) => setTimeout(r, 800));
    }
    return { error: "Order page did not load." };
  } finally {
    chrome.tabs.remove(tab.id).catch(() => {});
  }
}

async function scanMercariTab(tabName, knownIds, openIds = []) {
  const tab = await chrome.tabs.create({
    url: `https://www.mercari.com/mypage/listings/${tabName}/?sortBy=7`,
    active: false,
  });
  const close = () => chrome.tabs.remove(tab.id).catch(() => {});
  try {
    // The content script loads with the page; retry until it answers. Each list
    // can take a while (scrolling + one item/order fetch per new sale).
    const deadline = Date.now() + 25000;
    while (Date.now() < deadline) {
      const info = await chrome.tabs.get(tab.id).catch(() => null);
      if (info?.url && /\/login|\/signup/.test(info.url)) return { needsLogin: true };
      const res = await new Promise((resolve) => {
        chrome.tabs.sendMessage(tab.id, { type: "MERCARI_SCAN_TAB", knownIds, openIds }, (r) => {
          resolve(chrome.runtime.lastError ? null : r);
        });
      });
      if (res) return res;
      await new Promise((r) => setTimeout(r, 1000));
    }
    return { error: "Mercari did not load. Check that you are signed in to mercari.com." };
  } finally {
    close();
  }
}

// Opens a live Mercari item page and scrapes its current title/description/photos
// for pull-sync (importing changes made directly on Mercari).
async function handleCheckMercariPullSync(mercariItemId) {
  if (!mercariItemId) {
    throw new Error("Missing mercariItemId");
  }

  const itemUrl = `https://www.mercari.com/us/item/${mercariItemId}/`;

  // Open item page in background tab
  const tab = await chrome.tabs.create({ url: itemUrl, active: false });

  // Wait a moment for page to load, then send PULL_SYNC_CHECK to content script
  return new Promise((resolve, reject) => {
    const timeout = setTimeout(() => {
      chrome.tabs.remove(tab.id).catch(() => {});
      reject(new Error("Pull sync scrape timeout"));
    }, 15000); // 15 second timeout

    const checkContent = setInterval(async () => {
      try {
        chrome.tabs.sendMessage(tab.id, { type: "PULL_SYNC_CHECK" }, (response) => {
          if (chrome.runtime.lastError) {
            // Page not ready yet, wait a bit more
            return;
          }

          if (response?.success) {
            clearInterval(checkContent);
            clearTimeout(timeout);
            chrome.tabs.remove(tab.id).catch(() => {});
            resolve({ ok: true, data: response.data });
          }
        });
      } catch (err) {
        // Tab might have closed or message failed
      }
    }, 1000); // check every second
  });
}

// ── Weverse re-order tasks ──────────────────────────────────────────────
// Surfacing-only, per the product decision recorded in
// weverse_order_fill.js: the extension deep-links the user to the original
// Weverse sale page and lets them confirm "Mark as ordered" by hand once
// they've actually placed the order themselves. Nothing here fills a cart,
// checks out, or pays — see that file's header for the full explanation and
// the follow-up scope.

// Lists this user's pending (or `status`-filtered) weverseOrderTasks, same
// auth/call pattern as every other extension→callable request (idToken
// bearer token, POST { data: {...} } to <FUNCTIONS_BASE>/<callableName>).
async function handleListWeverseOrderTasks(status) {
  const { idToken } = await chrome.storage.local.get(["idToken"]);
  if (!idToken) return { error: "Not signed in." };

  const response = await fetch(`${FUNCTIONS_BASE}/listWeverseOrderTasks`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${idToken}` },
    body: JSON.stringify({ data: { status: status ?? "pending" } }),
  });

  if (!response.ok) {
    const body = await response.text();
    return { error: `listWeverseOrderTasks failed (${response.status}): ${body}` };
  }

  const json = await response.json();
  return json?.result ?? { tasks: [], nextCursor: null };
}

// The human has manually re-ordered the item on Weverse and confirmed it in
// the popup ("Mark as ordered"). Records the order number + what they paid;
// never called from anywhere that isn't a direct user confirmation.
async function handleRecordWeverseOrderPlaced(payload) {
  if (!payload?.taskId || !payload?.orderNumber || payload?.costPaid == null) {
    return { error: "Missing taskId, orderNumber, or costPaid." };
  }

  const { idToken } = await chrome.storage.local.get(["idToken"]);
  if (!idToken) return { error: "Not signed in." };

  const response = await fetch(`${FUNCTIONS_BASE}/recordWeverseOrderPlaced`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${idToken}` },
    body: JSON.stringify({
      data: {
        taskId: payload.taskId,
        orderNumber: payload.orderNumber,
        costPaid: payload.costPaid,
      },
    }),
  });

  if (!response.ok) {
    const body = await response.text();
    return { error: `recordWeverseOrderPlaced failed (${response.status}): ${body}` };
  }

  return await response.json();
}

// Opens a Weverse sale page in a background tab so weverse_content.js's
// probeShippingCost() can run there (it needs the user's real, authenticated
// shop.weverse.io session — a bare service-worker fetch() doesn't get that),
// then relays the result back to the dashboard page via
// dashboard_bridge_content.js. Mirrors handleCheckMercariPullSync's
// open-tab-and-poll pattern; see weverse_content.js for the probe's own
// unverified-API caveat.
async function handleEstimateShippingCost(productUrl) {
  const saleMatch = String(productUrl ?? "").match(/\/artists\/(\d+)\/sales\/(\d+)/);
  if (!saleMatch) {
    return { shippingCost: null, error: "Not a recognizable Weverse sale URL.", errorCode: "UNKNOWN" };
  }
  const saleId = saleMatch[2];

  const tab = await chrome.tabs.create({ url: productUrl, active: false });

  return new Promise((resolve) => {
    const cleanupAndResolve = (result) => {
      clearInterval(pollId);
      clearTimeout(timeoutId);
      chrome.tabs.remove(tab.id).catch(() => {});
      resolve(result);
    };

    // Generous timeout: page load + weverse_content.js's own two network
    // round trips (add-to-cart, order-sheet preview) can take a while.
    const timeoutId = setTimeout(() => {
      cleanupAndResolve({ shippingCost: null, error: "Shipping probe timed out.", errorCode: "UNKNOWN" });
    }, 30000);

    const pollId = setInterval(() => {
      chrome.tabs.sendMessage(tab.id, { type: "PROBE_SHIPPING_COST", saleId }, (response) => {
        if (chrome.runtime.lastError || !response) {
          // Content script not ready yet on this tab — keep polling.
          return;
        }
        cleanupAndResolve(response);
      });
    }, 1000);
  });
}
