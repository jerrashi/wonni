//
//  MercariFormJSTests.swift
//  wonniTests
//
//  Runs the exact production script (MercariFormJS.disableSmartPricing) against the
//  Smart Pricing markup captured from mercari.com/sell on 2026-10-12, in a real
//  WKWebView. When Mercari changes the markup, capture the new shape as another
//  fixture here before touching the script.
//

import XCTest
import WebKit
@testable import wonni

@MainActor
final class MercariFormJSTests: XCTestCase {

    // MARK: resolveSmartPricing (account → Post menu → listing; under $10 always off)

    func test_resolve_under10_isAlwaysOff() {
        XCTAssertFalse(MercariFormJS.resolveSmartPricing(price: 9.99, account: true, posting: true, listing: true))
    }

    func test_resolve_listingValueWinsOverPostingAndAccount() {
        XCTAssertFalse(MercariFormJS.resolveSmartPricing(price: 20, account: true, posting: true, listing: false))
        XCTAssertTrue(MercariFormJS.resolveSmartPricing(price: 20, account: false, posting: false, listing: true))
    }

    func test_resolve_postingValueWinsOverAccountWhenListingUnset() {
        XCTAssertTrue(MercariFormJS.resolveSmartPricing(price: 20, account: false, posting: true, listing: nil))
        XCTAssertFalse(MercariFormJS.resolveSmartPricing(price: 20, account: true, posting: false, listing: nil))
    }

    func test_resolve_accountIsTheFallback() {
        XCTAssertTrue(MercariFormJS.resolveSmartPricing(price: 20, account: true, posting: nil, listing: nil))
        XCTAssertFalse(MercariFormJS.resolveSmartPricing(price: 20, account: false, posting: nil, listing: nil))
    }
    private var window: UIWindow!
    private var webView: WKWebView!

    override func setUp() async throws {
        // Detached webviews throttle callAsyncJavaScript — keep it in a key window.
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        webView = WKWebView(frame: window.bounds)
        window.rootViewController!.view.addSubview(webView)
    }

    override func tearDown() async throws {
        webView.removeFromSuperview()
        window.isHidden = true
        webView = nil
        window = nil
    }

    // MARK: Auto-lower price

    func test_setPriceOnly_changesThePriceAndNothingElse() async throws {
        webView.loadHTMLString("""
        <input data-testid="Title" value="Tee"><textarea data-testid="Description">Nice</textarea>
        <input data-testid="Price" value="$40"><script>window.events = [];
        document.addEventListener('input', function(e) { window.events.push(e.target.dataset.testid + '=' + e.target.value); });</script>
        """, baseURL: nil)
        while webView.isLoading { try await Task.sleep(nanoseconds: 50_000_000) }
        let first = try await webView.callJS(MercariFormJS.setPriceOnly, args: ["price": "38"]) as? String
        XCTAssertEqual(first, "ok")
        let state = try await webView.callJS("""
        return [window.events.join(), document.querySelector('[data-testid="Title"]').value,
                document.querySelector('[data-testid="Description"]').value].join('|');
        """) as? String
        XCTAssertEqual(state, "Price=38|Tee|Nice")
        let again = try await webView.callJS(MercariFormJS.setPriceOnly, args: ["price": "38"]) as? String
        XCTAssertEqual(again, "unchanged")
    }

    // MARK: - Fixture

    /// The real Smart Pricing block (styled-components hashes included, since the script
    /// must not depend on them). `expanded` / `on` set the initial state; `confirmDialog`
    /// makes the first click open a "Turn off Smart Pricing?" dialog, as Mercari does on
    /// some accounts. A small script stands in for React: it flips `aria-pressed` + the
    /// label on click, and toggles the accordion's `aria-expanded`.
    private func fixture(expanded: Bool = true, on: Bool = true, confirmDialog: Bool = false, present: Bool = true) -> String {
        let block = present ? """
        <div class="Flex-sc-3da62de4-0 Space-sc-42894f7-0 Container-sc-cedcd252-0 Accordion__BorderedContainer-sc-85979cd2-4 dqTTWg dOTGOM gtOjBT eQHxuX">
          <button data-testid="SmartPricingAccordion" aria-expanded="\(expanded)" class="Button-sc-3e5b0e03-0 Accordion__ButtonWrapper-sc-85979cd2-2 ldNowU kYWHrS">
            <div class="Flex-sc-3da62de4-0"><div display="flex" width="100%" class="Container-sc-beaovl hwycDA"><div display="flex" class="Container-sc-beaovl fOiDVA">
              <h3 color="gray-dark" class="H3-sc-ctcfao cXBVeo">Smart pricing</h3>
              <p class="T2-sc-1um8956 components__DescText-sc-75d85332-3 eSPIXM hbsGpF">Increase your chances of a sale by gradually lowering your price.</p>
            </div></div></div>
          </button>
          <div id="body" class="Accordion__FadeInDiv-sc-85979cd2-1 ixpzCn" \(expanded ? "" : "hidden")>
            <div class="Flex-sc-3da62de4-0 Space-sc-42894f7-0 Container-sc-cedcd252-0 ijmEFU dOTGOM gtOjBT">
              <div class="Flex-sc-3da62de4-0"><h5 class="H5-sc-dphgz5">Adjusts price automatically&nbsp;</h5>
                <p class="T2-sc-1um8956 iamnBA">It lowers your price over time, boosts search visibility with each price change.</p></div>
              <button data-testid="SmartPricingButton" role="button" aria-pressed="\(on)" class="BaseButton-sc-1y14cqd eUcznm">\(on ? "ON" : "OFF")</button>
            </div>
            <div display="flex" class="Container-sc-beaovl bIZUci"><p color="gray-dark" class="T2-sc-1um8956 jtxPMF">Minimum price</p></div>
            <div width="120px" class="Container-sc-beaovl jazylz"><div class="FieldWrapper-sc-1t72wbn gzvNDO">
              <input inputmode="decimal" placeholder="0.00" data-testid="SmartPricingFloorPrice" id="sellMinPriceForAutoPriceDrop" class="TextInput-sc-14etqcw edtCTM" type="text" value="9.00" name="sellMinPriceForAutoPriceDrop">
            </div></div>
            <p data-testid="SmartPricingRecommendedPrice" class="T3-sc-7hzl3c">Recommended: $9</p>
          </div>
        </div>
        """ : ""
        return """
        <html><body>
        <input data-testid="Price" value="5">
        \(block)
        <div id="dialogHost"></div>
        <script>
        window.__clicks = 0;
        var acc = document.querySelector('[data-testid="SmartPricingAccordion"]');
        if (acc) acc.addEventListener('click', function() {
            var open = acc.getAttribute('aria-expanded') === 'true';
            acc.setAttribute('aria-expanded', open ? 'false' : 'true');
            document.getElementById('body').hidden = open;
        });
        function flip(btn) {
            var on = btn.getAttribute('aria-pressed') === 'true';
            btn.setAttribute('aria-pressed', on ? 'false' : 'true');
            btn.textContent = on ? 'OFF' : 'ON';
        }
        var btn = document.querySelector('[data-testid="SmartPricingButton"]');
        if (btn) btn.addEventListener('click', function() {
            window.__clicks++;
            if (\(confirmDialog) && btn.getAttribute('aria-pressed') === 'true') {
                var d = document.createElement('div');
                d.setAttribute('role', 'dialog');
                d.innerHTML = '<p>Turn off Smart Pricing?</p><button id="cancel">Cancel</button><button id="ok">Turn off</button>';
                document.getElementById('dialogHost').appendChild(d);
                d.querySelector('#ok').addEventListener('click', function() { flip(btn); d.remove(); });
                d.querySelector('#cancel').addEventListener('click', function() { d.remove(); });
                return;
            }
            flip(btn);
        });
        </script>
        </body></html>
        """
    }

    private func loadFixture(_ html: String) async throws {
        webView.loadHTMLString(html, baseURL: URL(string: "https://www.mercari.com/sell/")!)
        for _ in 0..<300 {
            if let probe = try? await webView.callJS("return window.location.href + '|' + document.readyState;") as? String,
               probe.contains("mercari.com"), probe.hasSuffix("complete") { return }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTFail("Fixture never finished loading")
    }

    private func run() async throws -> String {
        let raw = try await webView.callJS(MercariFormJS.disableSmartPricing)
        return try XCTUnwrap(raw as? String)
    }

    private func toggleState() async throws -> String {
        let raw = try await webView.callJS("""
            var b = document.querySelector('[data-testid="SmartPricingButton"]');
            return b ? (b.getAttribute('aria-pressed') + '|' + b.textContent.trim()) : 'none';
        """)
        return try XCTUnwrap(raw as? String)
    }

    // MARK: - Script

    func test_onToggle_isTurnedOffAndVerified() async throws {
        try await loadFixture(fixture(on: true))
        let result = try await run()
        XCTAssertEqual(result, "disabled")
        let state = try await toggleState()
        XCTAssertEqual(state, "false|OFF")
    }

    func test_offToggle_isLeftAlone() async throws {
        try await loadFixture(fixture(on: false))
        let result = try await run()
        XCTAssertEqual(result, "was-off")
        let state = try await toggleState()
        XCTAssertEqual(state, "false|OFF")
        let clicks = try await webView.callJS("return window.__clicks;") as? Int
        XCTAssertEqual(clicks, 0, "must not click an OFF toggle (that would turn it ON)")
    }

    func test_collapsedAccordion_isExpandedFirst() async throws {
        try await loadFixture(fixture(expanded: false, on: true))
        let result = try await run()
        XCTAssertEqual(result, "disabled")
        let state = try await toggleState()
        XCTAssertEqual(state, "false|OFF")
    }

    func test_confirmDialog_isAccepted() async throws {
        try await loadFixture(fixture(on: true, confirmDialog: true))
        let result = try await run()
        XCTAssertEqual(result, "disabled")
        let state = try await toggleState()
        XCTAssertEqual(state, "false|OFF")
    }

    func test_sectionAbsent_reportsHidden() async throws {
        // Desktop Mercari removes the whole block for prices ≤ $9 — nothing to do.
        try await loadFixture(fixture(present: false))
        let result = try await run()
        XCTAssertEqual(result, "hidden")
    }

    func test_accordionHeaderIsNotMistakenForTheToggle() async throws {
        // The old script matched [data-testid*="SmartPricing"], whose first hit is the
        // accordion header (no pressed state) → it reported "was-off" and never clicked.
        try await loadFixture(fixture(on: true))
        let result = try await run()
        XCTAssertNotEqual(result, "was-off")
        XCTAssertEqual(result, "disabled")
    }

    // MARK: - Policy

    func test_policy_under10_alwaysRequiresOff() {
        XCTAssertTrue(MercariFormJS.mustDisableSmartPricing(price: 5, keepSmartPricing: true))
        XCTAssertTrue(MercariFormJS.mustDisableSmartPricing(price: 9.99, keepSmartPricing: true))
        XCTAssertTrue(MercariFormJS.mustDisableSmartPricing(price: 5, keepSmartPricing: false))
    }

    func test_policy_10AndUp_followsPreference() {
        XCTAssertFalse(MercariFormJS.mustDisableSmartPricing(price: 10, keepSmartPricing: true))
        XCTAssertTrue(MercariFormJS.mustDisableSmartPricing(price: 10, keepSmartPricing: false))
        XCTAssertFalse(MercariFormJS.mustDisableSmartPricing(price: 250, keepSmartPricing: true))
    }

    func test_resultClassification() {
        for ok in ["hidden", "was-off", "disabled"] { XCTAssertTrue(MercariFormJS.smartPricingIsOff(ok), ok) }
        for bad in ["still-on", "no-toggle", "error"] { XCTAssertFalse(MercariFormJS.smartPricingIsOff(bad), bad) }
    }
}

/// The sold-out step's page scripts. The status shapes come from the item-page reader that
/// was already in production; the Deactivate / Delete markup is ASSUMED (not captured from
/// Mercari's seller pages yet), so these pin the safety rules rather than Mercari's markup.
@MainActor
final class MercariListingControlJSTests: XCTestCase {
    private var window: UIWindow!
    private var webView: WKWebView!

    override func setUp() async throws {
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        webView = WKWebView(frame: window.bounds)
        window.rootViewController!.view.addSubview(webView)
    }

    override func tearDown() async throws {
        webView.removeFromSuperview()
        window.isHidden = true
        webView = nil
        window = nil
    }

    private final class LoadWaiter: NSObject, WKNavigationDelegate {
        var continuation: CheckedContinuation<Void, Never>?
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            continuation?.resume()
            continuation = nil
        }
    }

    private func load(_ body: String) async {
        let waiter = LoadWaiter()
        webView.navigationDelegate = waiter
        await withCheckedContinuation { continuation in
            waiter.continuation = continuation
            webView.loadHTMLString("<html><body>\(body)</body></html>", baseURL: URL(string: "https://www.mercari.com/us/item/m1/"))
        }
    }

    private func status(_ body: String) async throws -> MercariListingState {
        await load(body)
        let raw = try await webView.callJS(MercariFormJS.readItemStatus, args: ["itemId": "m1"]) as? String
        return MercariFormJS.listingState(raw: raw)
    }

    private func nextData(_ json: String) -> String {
        "<script id=\"__NEXT_DATA__\" type=\"application/json\">\(json)</script>"
    }

    func test_status_readsTheItemsOwnStatus() async throws {
        let active = try await status(nextData(#"{"props":{"pageProps":{"item":{"id":"m1","status":"on_sale"}}}}"#))
        XCTAssertEqual(active, .active)
        let inactive = try await status(nextData(#"{"props":{"pageProps":{"data":{"item":{"id":"m1","status":"inactive"}}}}}"#))
        XCTAssertEqual(inactive, .inactive)
        let sold = try await status(nextData(#"{"props":{"pageProps":{"item":{"id":"m1","status":"sold_out"}}}}"#))
        XCTAssertEqual(sold, .sold)
    }

    func test_status_ignoresTheSellersStatusAndOtherItems() async throws {
        let seller = try await status(nextData(#"{"props":{"pageProps":{"seller":{"status":"active"}}}}"#))
        XCTAssertEqual(seller, .unknown)
        let other = try await status(nextData(#"{"props":{"pageProps":{"item":{"id":"m2","status":"on_sale"}}}}"#))
        XCTAssertEqual(other, .unknown)
    }

    func test_status_pageFallbacks() async throws {
        let ribbon = try await status(#"<div class="Ribbon__RibbonTitle-abc">Inactive</div>"#)
        XCTAssertEqual(ribbon, .inactive)
        let viewOrder = try await status("<button>View order</button>")
        XCTAssertEqual(viewOrder, .sold)
        let gone = try await status("<p>This item is no longer for sale</p>")
        XCTAssertEqual(gone, .unavailable)
    }

    func test_status_unrecognisedValueIsUnknown() {
        XCTAssertEqual(MercariFormJS.listingState(raw: "suspended"), .unknown)
        XCTAssertEqual(MercariFormJS.listingState(raw: nil), .unknown)
    }

    private func press(_ verb: String) async throws -> (result: String?, clicked: String?) {
        let result = try await webView.callJS(MercariFormJS.pressListingControl, args: ["verb": verb]) as? String
        let clicked = try await webView.callJS("return window.clicked || null") as? String
        return (result, clicked)
    }

    private let recorder = "<script>document.addEventListener('click',function(e){e.preventDefault();window.clicked=e.target.id;},true);</script>"

    func test_press_clicksTheExactControl() async throws {
        await load(recorder + #"<button id="other">Delete my account</button><button id="target">Delete listing</button>"#)
        let pressed = try await press("delete")
        XCTAssertEqual(pressed.result, "clicked")
        XCTAssertEqual(pressed.clicked, "target")
    }

    func test_press_neverClicksAPhotoDeleteButton() async throws {
        await load(recorder + #"<div data-testid="SellPhotoPreview"><button id="a">Delete</button></div><button id="b" aria-label="Delete photo">Delete</button>"#)
        let pressed = try await press("delete")
        XCTAssertEqual(pressed.result, "none")
        XCTAssertNil(pressed.clicked)
    }

    func test_press_skipsHiddenAndDisabledControls() async throws {
        await load(recorder + #"<button id="a" style="display:none">Deactivate</button><button id="b" disabled>Deactivate</button>"#)
        let pressed = try await press("deactivate")
        XCTAssertEqual(pressed.result, "none")
    }

    func test_confirm_onlyPressesInsideADialog() async throws {
        await load(recorder + #"<button id="page">Delete</button>"#)
        let none = try await webView.callJS(MercariFormJS.confirmListingDialog, args: ["verb": "delete"]) as? String
        XCTAssertEqual(none, "no-dialog")
        let clicked = try await webView.callJS("return window.clicked || null") as? String
        XCTAssertNil(clicked)
    }

    func test_confirm_pressesTheConfirmButtonNotCancel() async throws {
        await load(recorder + #"<div role="dialog"><button id="no">Cancel</button><button id="yes">Yes, delete</button></div>"#)
        let result = try await webView.callJS(MercariFormJS.confirmListingDialog, args: ["verb": "delete"]) as? String
        XCTAssertEqual(result, "confirmed")
        let clicked = try await webView.callJS("return window.clicked || null") as? String
        XCTAssertEqual(clicked, "yes")
    }
}

/// MercariFormJS.selectSize against small stand-in forms.
@MainActor
final class MercariSizeJSTests: XCTestCase {
    private var window: UIWindow!
    private var webView: WKWebView!

    override func setUp() async throws {
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        webView = WKWebView(frame: window.bounds)
        window.rootViewController!.view.addSubview(webView)
    }

    override func tearDown() async throws {
        webView.removeFromSuperview()
        window.isHidden = true
        webView = nil
        window = nil
    }

    private func loadFixture(_ html: String) async throws {
        webView.loadHTMLString(html, baseURL: URL(string: "https://www.mercari.com/sell/")!)
        for _ in 0..<300 {
            if let probe = try? await webView.callJS("return window.location.href + '|' + document.readyState;") as? String,
               probe.contains("mercari.com"), probe.hasSuffix("complete") { return }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTFail("Fixture never finished loading")
    }

    // MARK: - Size (markup not captured from Mercari yet: these pin the three shapes the
    // script handles, so a real capture can replace one without breaking the others)

    private func sizeResult() async throws -> String {
        try await webView.callJS(MercariFormJS.selectSize, args: ["size": "M"]) as? String ?? "nil"
    }

    func test_size_plainSelect_picksMedium() async throws {
        try await loadFixture("""
        <html><body><div class="Field"><label>Size</label>
        <select id="s"><option value="">Select</option><option value="1">S</option><option value="2">Medium</option><option value="3">L</option></select>
        </div></body></html>
        """)
        let result = try await sizeResult()
        XCTAssertEqual(result, "selected:Medium")
        let value = try await webView.callJS("return document.getElementById('s').value") as? String
        XCTAssertEqual(value, "2")
    }

    func test_size_chips_clickTheExactOne() async throws {
        try await loadFixture("""
        <html><body><div data-testid="SizeSection"><button>XS</button><button>S</button><button onclick="window.picked='M'">M</button><button>XL</button></div></body></html>
        """)
        let result = try await sizeResult()
        XCTAssertEqual(result, "selected:M")
        let picked = try await webView.callJS("return window.picked || null") as? String
        XCTAssertEqual(picked, "M")
    }

    func test_size_dropdown_opensAndPicks() async throws {
        try await loadFixture("""
        <html><body><div class="Field"><p>Size</p><button id="t" onclick="document.getElementById('l').hidden=false">Select size</button></div>
        <ul id="l" hidden><li onclick="window.picked='S'">S (4-6)</li><li onclick="window.picked='M'">M (8-10)</li></ul></body></html>
        """)
        let result = try await sizeResult()
        XCTAssertEqual(result, "selected:M (8-10)")
        let picked = try await webView.callJS("return window.picked || null") as? String
        XCTAssertEqual(picked, "M")
    }
}
