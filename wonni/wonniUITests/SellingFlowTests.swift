//
//  SellingFlowTests.swift
//  wonniUITests
//
//  Tests the critical end-to-end selling flow: camera → process → publish
//

import XCTest

final class SellingFlowTests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        app.launch()
    }

    /// Waits for the picker's photo grid to populate; if it doesn't, closes and
    /// reopens the picker once and waits again, instead of just waiting longer.
    ///
    /// Root cause (found 2026-09-25, after two rounds of CI-side sleep tuning
    /// made zero-to-negative difference): CustomPhotoPickerView's
    /// `PhotoCollection` (see PhotoCollection.swift) does a one-shot
    /// `PHFetchResult` query in its `.task { load() }` and only refreshes
    /// reactively via `PHPhotoLibraryChangeObserver` on a *subsequent*
    /// library change. The CI-seeded photo is added via `simctl addmedia`
    /// before the app ever launches, so that "change" already happened
    /// before this observer registers — no later change event will ever
    /// fire to trigger a refresh. Waiting longer than the first fetch's
    /// snapshot therefore cannot help; only a fresh fetch can. Closing the
    /// picker (`pickerBackButton`, always present regardless of selection
    /// state) and reopening it recreates the view's `@StateObject
    /// photoCollection` and re-runs `.task { load() }`, giving PhotoKit's
    /// indexing another, later window to have finished by.
    @discardableResult
    private func waitForPhotoGridItem(reopeningVia galleryButton: XCUIElement, timeout: TimeInterval = 45) -> XCUIElement {
        let firstPhoto = app.descendants(matching: .any).matching(identifier: "photoGridItem").firstMatch
        if firstPhoto.waitForExistence(timeout: timeout) {
            return firstPhoto
        }

        let backButton = app.buttons["pickerBackButton"]
        if backButton.waitForExistence(timeout: 5) {
            backButton.tap()
        }
        XCTAssert(galleryButton.waitForExistence(timeout: 5), "Camera view should reappear after picker retry")
        galleryButton.tap()
        app.tap() // flush the permission-alert interruption monitor if it fires again

        XCTAssert(firstPhoto.waitForExistence(timeout: timeout), "At least one photo grid item should load (after one reopen retry)")
        return firstPhoto
    }

    /// Test the complete selling flow from camera to publish
    func testPublishSingleListing() throws {
        // End-to-end against the LIVE backend: a real Gemini call via `enrichListing`,
        // a real publish. That can't pass on CI (placeholder Secrets.xcconfig) and it
        // turns the merge gate red whenever Gemini is down or out of credits — both
        // happened on 2026-10-01. Opt in locally with
        //   WONNI_LIVE_BACKEND_TESTS=1 xcodebuild test … -testPlan SellingFlow
        // Everything below the AI step is covered by the other tests in this file.
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["WONNI_LIVE_BACKEND_TESTS"] != nil,
            "Needs the live backend (Gemini + publish); set WONNI_LIVE_BACKEND_TESTS=1 to run"
        )

        // Photos permission alert may appear the first time the picker touches the
        // library — auto-allow it so the flow isn't blocked.
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 {
                allowButtons.firstMatch.tap()
                return true
            }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        // 1. Navigate to Sell tab (camera)
        app.tabBars.buttons["Sell"].tap()

        // 2. Verify the camera view appears. CameraView's own capture UI has no
        // accessible title text (was previously checked via a nonexistent
        // staticTexts["Camera"] — that label actually belongs to a *different*
        // screen's back button, see pickerBackButton below) — cameraGalleryButton
        // is the one stable, always-present element on this screen.
        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5), "Camera view should appear")

        // 3. Add a photo via the gallery picker. iOS Simulator has no camera
        // hardware — AVCaptureSession's shutter button (no accessibility
        // identifier, and inert on Simulator either way) can't produce a real
        // photo, so this goes through the same picker route already proven out
        // in testDraftsCarouselStaysPinnedToBottomAfterPickerRoundTrip below.
        galleryButton.tap()
        app.tap() // flush the permission-alert interruption monitor if it fired

        let firstPhoto = waitForPhotoGridItem(reopeningVia: galleryButton)
        firstPhoto.tap()

        let commitButton = app.buttons.matching(identifier: "draftsCarousel").firstMatch
        XCTAssert(commitButton.waitForExistence(timeout: 5), "Commit ('+') button should appear once a photo is selected")
        commitButton.tap()

        let backButton = app.buttons["pickerBackButton"]
        XCTAssert(backButton.waitForExistence(timeout: 5), "Back-to-camera button should appear")
        backButton.tap()

        // 4. Proceed to drafts
        let proceedButton = app.buttons["cameraProceedButton"]
        XCTAssert(proceedButton.waitForExistence(timeout: 5), "Proceed button should exist")
        proceedButton.tap()

        // 5. Verify BulkListingOverviewView (draft list) appears. That screen sets no
        // .navigationTitle and renders no static text at all until processing actually
        // starts — the "Processing N of M…" banner (uploadManager.isProcessing) — so the
        // real, always-present signal that we landed here is the draft row itself (was
        // previously checked via a staticTexts CONTAINS 'draft'/'Process' match that never
        // existed on this screen, silently never passing — found 2026-09-15).
        let draftCell = app.cells.firstMatch
        XCTAssert(draftCell.waitForExistence(timeout: 5), "At least one draft cell should exist")

        // 6. Tap Process button
        let processButton = app.buttons["draftsProcessButton"]
        XCTAssert(processButton.exists, "Process button should exist")
        processButton.tap()

        // 7. Processing is pushed onto the Sell stack (a cover until 2026-11-20).
        let processingTitle = app.navigationBars["Processing"]
        XCTAssert(processingTitle.waitForExistence(timeout: 5), "Processing step should appear")

        // 8-10. Nothing auto-advances any more: Continue enables once every draft is done
        // and opens Review.
        let processingContinue = app.buttons["processingContinueButton"]
        XCTAssert(processingContinue.waitForExistence(timeout: 5), "Processing has Continue in its bottom bar")
        let enabled = NSPredicate(format: "isEnabled == true")
        expectation(for: enabled, evaluatedWith: processingContinue)
        waitForExpectations(timeout: 60)
        processingContinue.tap()

        let reviewTitle = app.navigationBars["Review"]
        XCTAssert(reviewTitle.waitForExistence(timeout: 10), "Review screen should appear")

        // 11. Verify Continue (opens the publish sheet) is enabled
        let publishButton = app.buttons["reviewContinueButton"]
        XCTAssert(publishButton.exists && publishButton.isEnabled, "Continue should be enabled")

        // 12. Tap Continue
        publishButton.tap()

        // 13. The Publish step (pushed, not a sheet) with platform toggles
        let publishConfirmTitle = app.navigationBars["Publish"]
        XCTAssert(publishConfirmTitle.waitForExistence(timeout: 5), "Publish step should appear")

        // 14. Verify platform toggles exist and respond
        let mercariToggle = app.switches.matching(NSPredicate(format: "label CONTAINS 'Mercari'")).firstMatch
        XCTAssert(mercariToggle.exists, "Mercari toggle should exist")

        // 15. Tap Mercari toggle to select it
        mercariToggle.tap()

        // 16. Verify toggle is now ON. A Switch's accessibility `.value` comes back
        // as a String ("0"/"1"), not NSNumber, on the iOS 18+ simulators this CI
        // runs against — casting straight to NSNumber always returned nil here,
        // failing the assertion regardless of the toggle's actual (correct) state.
        XCTAssertEqual(switchIsOn(mercariToggle), true, "Mercari toggle should be ON after tapping")

        // 17. Tap Publish button in confirmation sheet
        let confirmPublishButton = app.buttons["crossPostConfirmButton"]
        XCTAssert(confirmPublishButton.exists, "Publish confirmation button should exist")
        confirmPublishButton.tap()

        // 18. Deliberately NOT asserting on the transient "Publishing…" button
        // label here. UploadManager.publishDrafts's own doc comment (see
        // UploadManager.swift, ~line 1002) warns that when a publish finishes
        // fast — e.g. photos already uploaded, exactly this test's single-item
        // case — `isPublishing` can flip true -> false before an observer ever
        // catches the true state. That's precisely what made this assertion
        // flaky here (confirmed: it failed even after two earlier fixes to the
        // *selector*, because the real problem was never the selector — the
        // state genuinely might never be observable within the wait window).
        // Fixing the selector twice for a state that isn't reliably there to
        // find would just be re-raising a timeout on the wrong problem, same
        // mistake as re-raising firstPhoto's timeout for what was actually a
        // permission race (see that fix above). The real, stable signal that
        // publish happened is CrossPostStatusView appearing next — that's
        // already asserted below with a generous timeout, so this step just
        // proceeds straight to it.

        // 19. Wait for CrossPostStatusView to appear (final status screen)
        let statusTitle = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Status' OR label CONTAINS 'published'")).firstMatch
        XCTAssert(statusTitle.waitForExistence(timeout: 60), "Cross-post status should appear after publishing")
    }

    /// Test that platform toggles work correctly
    func testPlatformToggles() throws {
        // Navigate to Sell tab
        app.tabBars.buttons["Sell"].tap()

        // Skip to publish confirmation (simplified version)
        // In a real test, you'd go through the full flow, but for this focused test:

        // We'll test the toggle behavior in isolation if the sheet appears
        let publishConfirmTitle = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Publishing'")).firstMatch

        if publishConfirmTitle.exists {
            // Test Mercari toggle
            let mercariToggle = app.switches.matching(NSPredicate(format: "label CONTAINS 'Mercari'")).firstMatch
            if mercariToggle.exists {
                let initialState = switchIsOn(mercariToggle)
                mercariToggle.tap()
                let newState = switchIsOn(mercariToggle)
                XCTAssertNotEqual(initialState, newState, "Toggle should change state")
            }

            // Test eBay toggle
            let ebayToggle = app.switches.matching(NSPredicate(format: "label CONTAINS 'eBay'")).firstMatch
            if ebayToggle.exists {
                let initialState = switchIsOn(ebayToggle)
                ebayToggle.tap()
                let newState = switchIsOn(ebayToggle)
                XCTAssertNotEqual(initialState, newState, "eBay toggle should change state")
            }
        }
    }

    /// Repro for the "drafts carousel renders mid-screen instead of pinned to the
    /// bottom" bug: after a draft is committed and the user bounces camera -> picker
    /// -> camera -> picker (repeatedly), ActiveDraftCarouselView must stay pinned to
    /// the true screen bottom in both hosts, never floating mid-screen or overlapping
    /// the photo grid.
    func testDraftsCarouselStaysPinnedToBottomAfterPickerRoundTrip() throws {
        // Photos permission alert may appear the first time the picker touches the
        // library — auto-allow it so the flow isn't blocked.
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 {
                allowButtons.firstMatch.tap()
                return true
            }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        app.tabBars.buttons["Sell"].tap()

        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5), "Camera gallery button should appear")

        // Build one committed draft so hasContent is true for the rest of the test.
        galleryButton.tap()
        app.tap() // flush the permission-alert interruption monitor if it fired

        // SwiftUI exposes SelectablePhotoGridItem as an Image-typed AX element (since
        // its overlay image becomes the combined accessibility trait), not "Other" —
        // match by identifier across all element types rather than assuming a type.
        let firstPhoto = waitForPhotoGridItem(reopeningVia: galleryButton)
        firstPhoto.tap()

        // The Button's own "commitDraftButton" identifier gets clobbered by the
        // ancestor HStack's "draftsCarousel" identifier (same override behavior noted
        // above) — disambiguate from the carousel's ScrollView by element type instead.
        let commitButton = app.buttons.matching(identifier: "draftsCarousel").firstMatch
        XCTAssert(commitButton.waitForExistence(timeout: 5), "Commit ('+') button should appear once a photo is selected")
        commitButton.tap()

        let backButton = app.buttons["pickerBackButton"]
        XCTAssert(backButton.waitForExistence(timeout: 5))
        backButton.tap()

        // Round-trip camera <-> picker a few times — the reported glitch "persists"
        // across repeated visits, not just the first.
        for iteration in 1...3 {
            XCTAssert(galleryButton.waitForExistence(timeout: 5), "Camera view should reappear (iteration \(iteration))")

            let screenHeight = app.windows.firstMatch.frame.height
            // Camera's bottom-pinned row has no single container identifier (nesting
            // one broke the leaf buttons' own identifiers — see draftsCarousel note
            // below), so use the gallery button itself as a proxy for "did the whole
            // bottom-pinned block render where it should."
            XCTAssertGreaterThan(
                galleryButton.frame.minY, screenHeight * 0.5,
                "Camera bottom controls rendered mid-screen instead of pinned to the bottom (iteration \(iteration)): \(galleryButton.frame) vs screen height \(screenHeight)"
            )

            galleryButton.tap()

            // ActiveDraftCarouselView is the single shared component used identically
            // by both hosts, tagged "draftsCarousel" once at its own root — no extra
            // per-host wrapper identifier, since SwiftUI applies an ancestor's
            // accessibilityIdentifier to descendants and clobbers their own explicit
            // identifiers (confirmed via the accessibility hierarchy dump). It's exposed
            // as a ScrollView-typed element — the commit button below shares the same
            // clobbered identifier, so scope by type to get the carousel specifically.
            let pickerCarousel = app.scrollViews.matching(identifier: "draftsCarousel").firstMatch
            XCTAssert(pickerCarousel.waitForExistence(timeout: 5), "Picker drafts carousel should exist (iteration \(iteration))")
            XCTAssertGreaterThan(
                pickerCarousel.frame.minY, screenHeight * 0.5,
                "Picker drafts carousel rendered mid-grid instead of pinned to the bottom (iteration \(iteration)): \(pickerCarousel.frame) vs screen height \(screenHeight)"
            )

            // Pinned isn't enough — it must also stay one thumbnail row tall. The
            // HStack→LazyHStack swap made it greedy (it took half the picker) while
            // still passing the minY check above.
            XCTAssertLessThan(
                pickerCarousel.frame.height, 120,
                "Picker drafts carousel is taller than its thumbnail row (iteration \(iteration)): \(pickerCarousel.frame)"
            )

            // The carousel must sit BELOW every currently-visible grid cell, never
            // overlapping/embedded among them.
            let gridItems = app.descendants(matching: .any).matching(identifier: "photoGridItem")
            let visibleGridItemCount = min(gridItems.count, 6)
            for i in 0..<visibleGridItemCount {
                let cell = gridItems.element(boundBy: i)
                guard cell.exists, cell.frame.height > 0 else { continue }
                XCTAssertGreaterThanOrEqual(
                    pickerCarousel.frame.minY, cell.frame.maxY,
                    "Drafts carousel overlaps grid cell \(i) (iteration \(iteration)): carousel \(pickerCarousel.frame) vs cell \(cell.frame)"
                )
            }

            backButton.tap()
        }
    }

    /// Draft history selection mode end to end. Originally a repro for "no way to
    /// delete drafts" (iOS 26 collapsed the nav-bar Delete into a dead "..." overflow);
    /// now also covers the fixed-position layout that replaced it.
    func testDeleteDraftFromHistoryModal() throws {
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 {
                allowButtons.firstMatch.tap()
                return true
            }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        app.tabBars.buttons["Sell"].tap()

        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5), "Camera gallery button should appear")

        // Build two committed drafts.
        for _ in 0..<2 {
            galleryButton.tap()
            app.tap()

            let firstPhoto = waitForPhotoGridItem(reopeningVia: galleryButton)
            firstPhoto.tap()

            let commitButton = app.buttons.matching(identifier: "draftsCarousel").firstMatch
            XCTAssert(commitButton.waitForExistence(timeout: 5))
            commitButton.tap()

            let backButton = app.buttons["pickerBackButton"]
            XCTAssert(backButton.waitForExistence(timeout: 5))
            backButton.tap()
        }

        let stackIcon = app.descendants(matching: .any).matching(identifier: "draftsStackIcon").firstMatch
        XCTAssert(stackIcon.waitForExistence(timeout: 5), "Drafts stack icon should appear")
        stackIcon.tap()

        let selectButton = app.buttons["draftHistorySelectButton"]
        XCTAssert(selectButton.waitForExistence(timeout: 5), "Select button should appear")
        selectButton.tap()

        // Selection mode layout (2026-11-19): Select All ⇄ Deselect All top-left, the "⋯"
        // actions menu top-right only once something is selected, and Back turned into
        // Cancel in the bottom bar, which never hides.
        let cancelButton = app.buttons["draftHistoryCancelButton"]
        let selectAllButton = app.buttons["draftHistorySelectAllButton"]
        let selectionMenu = app.buttons["draftHistorySelectionMenu"]
        XCTAssert(cancelButton.waitForExistence(timeout: 5), "Cancel should appear in selection mode")
        XCTAssert(selectAllButton.exists, "Select All should appear in selection mode")
        XCTAssertFalse(selectionMenu.exists, "Actions menu should be hidden with nothing selected")
        XCTAssertGreaterThan(
            cancelButton.frame.minY, selectAllButton.frame.maxY,
            "Cancel lives in the bottom bar: cancel \(cancelButton.frame) vs select all \(selectAllButton.frame)"
        )
        XCTAssert(app.buttons["draftsProcessButton"].exists, "The bottom bar stays while selecting")

        // Select All -> menu appears, leading flips.
        selectAllButton.tap()
        let deselectAllButton = app.buttons["draftHistoryDeselectAllButton"]
        XCTAssert(deselectAllButton.waitForExistence(timeout: 5), "Select All should become Deselect All once everything is selected")
        XCTAssert(selectionMenu.waitForExistence(timeout: 5), "Actions menu should appear with a selection")

        // Deselect All -> back to the empty state, still in selection mode.
        deselectAllButton.tap()
        XCTAssert(selectAllButton.waitForExistence(timeout: 5), "Deselect All should flip back to Select All")
        XCTAssertFalse(selectionMenu.waitForExistence(timeout: 1), "Actions menu should hide again after Deselect All")

        // One whole draft -> Delete available, Bulk Edit not (needs two or more).
        let fullSelectToggle = app.descendants(matching: .any).matching(identifier: "draftFullSelectToggle").firstMatch
        XCTAssert(fullSelectToggle.waitForExistence(timeout: 5), "Full-select toggle should appear")
        fullSelectToggle.tap()

        XCTAssert(selectionMenu.waitForExistence(timeout: 5), "Actions menu should appear with one draft selected")
        XCTAssert(selectionMenu.isHittable, "Actions menu should be directly tappable: \(app.debugDescription)")
        selectionMenu.tap()

        let deleteButton = app.buttons["draftHistoryDeleteButton"]
        XCTAssert(deleteButton.waitForExistence(timeout: 5), "Delete should be in the actions menu: \(app.debugDescription)")
        let bulkEditButton = app.buttons["draftHistoryBulkEditButton"]
        XCTAssert(bulkEditButton.exists, "Bulk Edit should be listed in the actions menu")
        XCTAssertFalse(bulkEditButton.isEnabled, "Bulk Edit needs two or more whole drafts")

        // Snapshot the open menu.
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "selection-menu-open"
        attachment.lifetime = .keepAlways
        add(attachment)

        deleteButton.tap()

        let confirmDelete = app.alerts.buttons["Delete"]
        XCTAssert(confirmDelete.waitForExistence(timeout: 5), "Delete confirmation alert should appear")
        confirmDelete.tap()
    }

    /// Drafts screen (2026-10-10): title and price are inline fields, and the keyboard
    /// toolbar's down arrow steps from the title into the price. Title text typed
    /// before the arrow must land in the title, text typed after it in the price.
    func testInlineTitleAndPriceWithKeyboardArrows() throws {
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 { allowButtons.firstMatch.tap(); return true }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        app.tabBars.buttons["Sell"].tap()
        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5), "Camera gallery button should appear")
        galleryButton.tap()
        app.tap()

        let firstPhoto = waitForPhotoGridItem(reopeningVia: galleryButton)
        firstPhoto.tap()
        let commitButton = app.buttons.matching(identifier: "draftsCarousel").firstMatch
        XCTAssert(commitButton.waitForExistence(timeout: 5))
        commitButton.tap()

        let backButton = app.buttons["pickerBackButton"]
        XCTAssert(backButton.waitForExistence(timeout: 5))
        backButton.tap()

        let proceedButton = app.buttons["cameraProceedButton"]
        XCTAssert(proceedButton.waitForExistence(timeout: 5), "Proceed button should exist")
        proceedButton.tap()

        let titleField = app.descendants(matching: .any).matching(identifier: "draftRowTitleField").firstMatch
        XCTAssert(titleField.waitForExistence(timeout: 10), "Inline title field should appear on the Drafts screen")
        titleField.tap()
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Keyboard should come up for the title")
        titleField.typeText("Wii Game")

        let downArrow = app.buttons["draftsFocusDownButton"]
        XCTAssert(downArrow.waitForExistence(timeout: 5), "Keyboard toolbar should offer a down arrow")
        downArrow.tap()
        app.typeText("12.50")
        app.buttons["Done"].firstMatch.tap()

        let priceField = app.descendants(matching: .any).matching(identifier: "draftRowPriceField").firstMatch
        XCTAssertEqual(priceField.value as? String, "12.50", "Text typed after the down arrow belongs to the price")
        XCTAssertEqual(titleField.value as? String, "Wii Game", "Title keeps what was typed before the arrow")
    }

    func testEditingDraftFieldsSaves() throws {
        // Navigate to Sell tab
        app.tabBars.buttons["Sell"].tap()

        // Go through flow to reach Review & Publish sheet
        // (abbreviated - full flow would be testPublishSingleListing)

        let reviewTitle = app.navigationBars["Review"]
        if reviewTitle.waitForExistence(timeout: 20) {
            // Find a title field
            let titleField = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS 'title' OR placeholderValue CONTAINS 'Title'")).firstMatch

            if titleField.exists {
                // Clear and edit
                titleField.tap()
                titleField.typeText("Test Product Name")

                // Move focus away (should trigger save)
                app.staticTexts.firstMatch.tap()

                // Verify no errors appear
                let errorAlert = app.alerts.firstMatch
                XCTAssert(!errorAlert.exists, "No error should appear after editing fields")
            }
        }
    }

    /// A Switch's accessibility `.value` is documented as "0"/"1"/"mixed", exposed
    /// as a String on the iOS 18+ simulators this CI runs against — casting it
    /// straight to NSNumber (as this file previously did) silently returns nil
    /// regardless of the switch's actual state. Handles both representations so a
    /// future OS/XCTest revision that reports NSNumber again keeps working too.
    private func switchIsOn(_ element: XCUIElement) -> Bool? {
        if let number = element.value as? NSNumber { return number.boolValue }
        if let string = element.value as? String { return string == "1" }
        return nil
    }
}

extension SellingFlowTests {
    /// The 2026-10-10 crash sequence: picker → commit a draft → drafts drawer from the
    /// carousel → "+" on that draft → Back. With the path-based stack, Back from the
    /// draft's picker lands on the drawer, Back again on the first picker, then the camera.
    func testAddPhotosFromDraftsDrawerThenBackReturnsToDrawer() throws {
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 { allowButtons.firstMatch.tap(); return true }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        app.tabBars.buttons["Sell"].tap()
        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5))
        galleryButton.tap()
        app.tap()

        let firstPhoto = waitForPhotoGridItem(reopeningVia: galleryButton)
        firstPhoto.tap()
        let commitButton = app.buttons.matching(identifier: "draftsCarousel").firstMatch
        XCTAssert(commitButton.waitForExistence(timeout: 5))
        commitButton.tap()

        let stackIcon = app.descendants(matching: .any).matching(identifier: "draftsStackIcon").firstMatch
        XCTAssert(stackIcon.waitForExistence(timeout: 5), "Drafts stack icon should appear in the picker")
        stackIcon.tap()

        let selectButton = app.buttons["draftHistorySelectButton"]
        XCTAssert(selectButton.waitForExistence(timeout: 10), "Drafts drawer should be pushed")

        let addPhotos = app.descendants(matching: .any).matching(identifier: "draftAddPhotosButton").firstMatch
        XCTAssert(addPhotos.waitForExistence(timeout: 5), "+ tile should appear")
        addPhotos.tap()

        let backButton = app.buttons["pickerBackButton"]
        XCTAssert(backButton.waitForExistence(timeout: 10), "A picker for the draft should be pushed")
        backButton.tap()

        XCTAssert(selectButton.waitForExistence(timeout: 10), "Back from the draft's picker should land on the drawer")
        XCTAssertEqual(app.state, .runningForeground)

        app.buttons["draftsBackButton"].tap()
        XCTAssert(backButton.waitForExistence(timeout: 10), "Back from the drawer should land on the first picker")
        backButton.tap()
        XCTAssert(galleryButton.waitForExistence(timeout: 10), "Back from the first picker should land on the camera")
        XCTAssertEqual(app.state, .runningForeground, "App crashed on the way back")
    }
}

extension SellingFlowTests {
    /// Regression (2026-11-19): the old floating pill covered the Photos screen's
    /// Proceed button. The task row is now the top row of each screen's bottom toolbar
    /// (above the tab bar, above Back · Continue), so Continue must be tappable and
    /// start below the task row.
    func testTaskBarNeverCoversPickerProceed() throws {
        app.terminate()
        app.launchArguments += ["-uiTestingTaskBar"]
        app.launch()

        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 { allowButtons.firstMatch.tap(); return true }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        let bar = app.descendants(matching: .any).matching(identifier: "appTaskBar").firstMatch
        XCTAssert(bar.waitForExistence(timeout: 10), "The fake task should show the task bar")
        XCTAssertLessThanOrEqual(bar.frame.maxY, app.tabBars.firstMatch.frame.minY + 1, "Task bar sits above the tab bar")
        let shotTab = XCTAttachment(screenshot: app.screenshot())
        shotTab.name = "task-bar-tab"; shotTab.lifetime = .keepAlways; add(shotTab)

        app.tabBars.buttons["Sell"].tap()
        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5))
        galleryButton.tap()
        app.tap()
        waitForPhotoGridItem(reopeningVia: galleryButton).tap()

        let proceed = app.buttons["pickerProceedButton"]
        XCTAssert(proceed.waitForExistence(timeout: 5))
        XCTAssert(bar.exists, "The task bar stays on the Photos screen")
        XCTAssert(proceed.isHittable, "Proceed must not be covered by the task bar")
        XCTAssertLessThanOrEqual(bar.frame.maxY, proceed.frame.minY + 1, "Task row sits above Continue")
        let shotPicker = XCTAttachment(screenshot: app.screenshot())
        shotPicker.name = "task-bar-picker"; shotPicker.lifetime = .keepAlways; add(shotPicker)
    }

    /// Carousel "X" removes a photo and the toast's Undo puts it back (2026-10-10,
    /// replaces drag-to-trash). Also snapshots the camera and picker bottom bars.
    func testCarouselRemovePhotoThenUndo() throws {
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 { allowButtons.firstMatch.tap(); return true }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        app.tabBars.buttons["Sell"].tap()
        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5))
        galleryButton.tap()
        app.tap()

        let firstPhoto = waitForPhotoGridItem(reopeningVia: galleryButton)
        firstPhoto.tap()

        let removeButton = app.buttons["carouselRemovePhotoButton"].firstMatch
        XCTAssert(removeButton.waitForExistence(timeout: 5), "Each carousel photo should have an X")
        let proceed = app.buttons["pickerProceedButton"]
        XCTAssert(proceed.waitForExistence(timeout: 5), "Proceed should sit in the picker's bottom bar")
        XCTAssert(proceed.isEnabled)

        let shot1 = XCTAttachment(screenshot: app.screenshot())
        shot1.name = "picker-bottom-bar"; shot1.lifetime = .keepAlways; add(shot1)

        // The active draft may hold photos left by an earlier test on this simulator,
        // so count X buttons instead of assuming there is exactly one.
        let removeButtons = app.buttons.matching(identifier: "carouselRemovePhotoButton")
        let before = removeButtons.count
        removeButton.tap()
        let undo = app.buttons["undoRemovePhotoButton"]
        XCTAssert(undo.waitForExistence(timeout: 3), "Toast with Undo should appear")
        XCTAssertEqual(removeButtons.count, before - 1, "The photo is gone from the carousel")
        undo.tap()
        XCTAssertFalse(undo.waitForExistence(timeout: 2), "Toast goes away after Undo")
        XCTAssertEqual(removeButtons.count, before, "Undo restores the photo")

        removeButton.tap()
        XCTAssert(undo.waitForExistence(timeout: 3))
        // Swipe on the label, not the Undo button: a swipe that starts on the button
        // counts as a tap on it.
        let label = app.staticTexts["Photo removed"].firstMatch
        let start = label.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 90)))
        XCTAssertFalse(undo.waitForExistence(timeout: 2), "Swiping the toast dismisses it")
        XCTAssertEqual(removeButtons.count, before - 1, "A dismissed toast makes the removal final")

        // Back to the camera with a photo in the draft: Proceed is in its own bottom row.
        if removeButtons.count == 0 { firstPhoto.tap() }
        app.buttons["pickerBackButton"].tap()
        let cameraProceed = app.buttons["cameraProceedButton"]
        XCTAssert(cameraProceed.waitForExistence(timeout: 5), "Camera should show Proceed at the bottom")
        let shot2 = XCTAttachment(screenshot: app.screenshot())
        shot2.name = "camera-bottom-bar"; shot2.lifetime = .keepAlways; add(shot2)
    }
}

extension SellingFlowTests {
    /// The Sell flow is one stack (2026-11-20): Drafts → Processing → Review → Publish,
    /// every step with ‹ Back · Continue at the bottom, and Back always one step back.
    /// Runs without the backend: unsigned-in AI processing fails fast, which still
    /// finishes the run (failed drafts go to Review to be filled in by hand).
    func testSellFlowIsOneStackWithBackOneStepAtATime() throws {
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 { allowButtons.firstMatch.tap(); return true }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }

        app.tabBars.buttons["Sell"].tap()
        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5))
        galleryButton.tap()
        app.tap()
        waitForPhotoGridItem(reopeningVia: galleryButton).tap()

        let pickerContinue = app.buttons["pickerProceedButton"]
        XCTAssert(pickerContinue.waitForExistence(timeout: 5))
        pickerContinue.tap()

        // Drafts → Processing
        let draftsContinue = app.buttons["draftsProcessButton"]
        XCTAssert(draftsContinue.waitForExistence(timeout: 10), "Drafts should be pushed")
        draftsContinue.tap()
        XCTAssert(app.navigationBars["Processing"].waitForExistence(timeout: 5), "Processing is a pushed step")
        XCTAssert(app.buttons["processingBackButton"].exists, "Processing has ‹ Back in the bottom bar")

        // Processing → Review once the run ends
        let processingContinue = app.buttons["processingContinueButton"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: processingContinue)
        waitForExpectations(timeout: 90)
        processingContinue.tap()
        XCTAssert(app.navigationBars["Review"].waitForExistence(timeout: 10), "Continue opens Review")

        // Review → Publish, and Back from Publish lands on Review
        let reviewContinue = app.buttons["reviewContinueButton"]
        XCTAssert(reviewContinue.waitForExistence(timeout: 5))
        if reviewContinue.isEnabled {
            reviewContinue.tap()
            XCTAssert(app.navigationBars["Publish"].waitForExistence(timeout: 5), "Publish is a pushed step")
            XCTAssert(app.buttons["crossPostConfirmButton"].exists, "Publish sits where Continue does")
            app.buttons["publishBackButton"].tap()
            XCTAssert(app.navigationBars["Review"].waitForExistence(timeout: 5), "Back from Publish lands on Review")
        }

        // Back from Review lands on Drafts (it used to jump to the camera).
        app.buttons["reviewBackButton"].tap()
        XCTAssert(app.buttons["draftHistorySelectButton"].waitForExistence(timeout: 5),
                  "Back from Review should land on Drafts")
        XCTAssertEqual(app.state, .runningForeground)
    }
}

extension SellingFlowTests {
    /// Auto-lower price on Edit: Save waits for a whole schedule, and the draft keeps it.
    func testAutoLowerPriceOnDraftEdit() throws {
        // Without this, a first run on a fresh simulator answers the Photos prompt with
        // Don't Allow, and every later test finds an empty photo grid.
        let photosInterruption = addUIInterruptionMonitor(withDescription: "Photos permission") { alert in
            let allowButtons = alert.buttons.matching(
                NSPredicate(format: "label CONTAINS 'Allow' OR label CONTAINS 'OK'")
            )
            if allowButtons.count > 0 { allowButtons.firstMatch.tap(); return true }
            return false
        }
        defer { removeUIInterruptionMonitor(photosInterruption) }
        // Unsaved edits reopen on the next launch, so a failure here would also fail the retry.
        addTeardownBlock { @MainActor [app] in
            if let cancel = app?.buttons["draftEditCancelButton"], cancel.exists { cancel.tap() }
        }

        app.tabBars.buttons["Sell"].tap()
        let galleryButton = app.buttons["cameraGalleryButton"]
        XCTAssert(galleryButton.waitForExistence(timeout: 5))
        galleryButton.tap()
        app.tap()
        waitForPhotoGridItem(reopeningVia: galleryButton).tap()
        app.buttons.matching(identifier: "draftsCarousel").firstMatch.tap()
        let backButton = app.buttons["pickerBackButton"]
        XCTAssert(backButton.waitForExistence(timeout: 5))
        backButton.tap()
        app.buttons["cameraProceedButton"].tap()

        let pencil = app.buttons.matching(identifier: "draftEditButton").firstMatch
        XCTAssert(pencil.waitForExistence(timeout: 10))
        pencil.tap()
        let price = app.textFields["editPriceField"]
        XCTAssert(price.waitForExistence(timeout: 10))
        price.tap()
        price.typeText("40")

        // Slow drags that stop dead: after a swipe the list is still moving, and a tap then
        // only stops it.
        let toggle = app.switches["autoLowerToggle"].switches.firstMatch
        let save = app.buttons["draftEditSaveButton"]
        for _ in 0..<6 where !(toggle.exists && toggle.frame.maxY < save.frame.minY - 20) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
                .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        toggle.tap()
        XCTAssert(app.textFields["autoLowerAmountField"].waitForExistence(timeout: 5), "The switch should open its rows")
        XCTAssertFalse(save.isEnabled, "A schedule with no amounts can't be saved")
        app.textFields["autoLowerAmountField"].tap()
        app.textFields["autoLowerAmountField"].typeText("2")
        app.textFields["autoLowerMinField"].tap()
        app.textFields["autoLowerMinField"].typeText("27")
        let summary = app.staticTexts["Drops to $38 3 days after you post it, down to $27 after 21 days."]
        XCTAssert(summary.waitForExistence(timeout: 5))
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "auto-lower"
        shot.lifetime = .keepAlways
        add(shot)
        save.tap()

        // Edit has to be gone first: a tap while it slides away is lost.
        XCTAssert(save.waitForNonExistence(timeout: 10))
        XCTAssert(pencil.waitForExistence(timeout: 10))
        pencil.tap()
        XCTAssert(price.waitForExistence(timeout: 10))
        for _ in 0..<4 where !summary.exists { app.swipeUp() }
        XCTAssert(summary.exists, "The saved draft keeps its schedule")
    }
}
