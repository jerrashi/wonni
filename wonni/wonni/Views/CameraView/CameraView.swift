/*
CameraView.swift
*/

import SwiftUI
import SwiftData

/// Every screen the Sell tab can push, as a value. The tab's NavigationStack is driven
/// by an array of these (`CameraView.path`), so every move is an append or a pop and
/// "back" is always the previous element. Until 2026-10-10 the tab had one optional
/// destination slot plus a second nested slot inside the picker; the drafts drawer's
/// "+" either popped the drawer or swapped it for a new picker in place, so "<" from
/// that picker went to the camera instead of the drawer, and the in-place swap
/// crashed on the user's phone.
///
/// Since 2026-11-20 the whole Sell flow is this one stack: Camera → Photos → Drafts →
/// Processing → Review → Publish, with Edit pushed from Drafts or Review. Before that,
/// Processing and Review were full-screen covers and Publish and Edit-from-Review were
/// sheets, each with its own bar; Review's Back jumped to the camera and opening it
/// needed a 0.5 s delay so two covers never presented in one frame.
enum CameraRoute: Hashable {
    /// The photo picker editing one draft. A new listing gets an empty draft created
    /// just before the push; it is deleted again if the picker is popped with no photos.
    case picker(UUID)
    /// The one drafts screen (`DraftsView`): photo strips with "+", inline title and
    /// price, Select mode. Both the carousels' stack icon and Continue land here.
    case drafts
    /// The Edit screen for one draft (the pencil on Drafts or Review). Unsaved changes
    /// live in a `PendingDraftEdit` until Save, so the screen can be left and resumed.
    case edit(UUID)
    /// AI processing progress. Back leaves (processing keeps going in the task row);
    /// Continue opens Review once every draft is done.
    case processing
    /// Review: the processed drafts, inline title / price / description.
    case review
    /// The platform picker for the drafts chosen on Review (`CrossPostSheet`, embedded).
    case publish([UUID])
}

/// Owns the Sell tab's path, so anything can open a step of the flow (the task row,
/// the failed-publish alert, app launch) by setting it instead of presenting a cover.
@MainActor
final class SellRouter: ObservableObject {
    static let shared = SellRouter()
    @Published var path: [CameraRoute] = []
    /// The launch-time restore runs once per process (see `restoreIfNeeded`).
    private var didRestore = false

    /// Switches to the Sell tab showing `path`.
    func show(_ path: [CameraRoute]) {
        self.path = path
        UploadManager.shared.selectedTab = 2
    }

    func openReview() { show([.drafts, .review]) }
    func openProcessing() { show([.drafts, .processing]) }

    /// Review's last draft was deleted (user 2026-11-20: Back used to land on a blank
    /// Drafts screen). With other drafts still waiting, go to Drafts; with none left,
    /// start over on the photo picker, with the camera underneath it.
    func leaveEmptyReview(otherDraftsRemain: Bool, modelContext: ModelContext) {
        if otherDraftsRemain {
            path = [.drafts]
        } else {
            path = [.picker(UploadManager.shared.ensureActiveDraft(modelContext: modelContext))]
        }
    }

    /// After Publish: back to the camera underneath, and over to Profile where the new
    /// listings appear. The task row tracks the publish and any cross-posts.
    func finishPublish() {
        path.removeAll()
        UploadManager.shared.selectedTab = 4
    }

    /// Rebuilds where the seller was from the saved drafts, the first time the Sell tab
    /// appears after launch. Never touches a path the seller already navigated.
    func restoreIfNeeded(modelContext: ModelContext) {
        guard !didRestore else { return }
        didRestore = true
        guard path.isEmpty else { return }
        let items = (try? modelContext.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.isDraft == true }))) ?? []
        let pending = (try? modelContext.fetch(FetchDescriptor<PendingDraftEdit>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        ))) ?? []
        let uploads = UploadManager.shared
        path = SellResume.initialPath(
            drafts: items.map { SellDraftState($0, failedIDs: uploads.processingFailedIDs, publishingIDs: uploads.publishingIDs) },
            pendingEditDraftID: pending.first?.draftID
        )
    }
}

/// What the resume rule needs to know about one draft. A plain value so the rule is
/// testable without SwiftData.
struct SellDraftState: Equatable {
    let id: UUID
    let isDraft: Bool
    let isPublished: Bool
    let isProcessed: Bool
    let failedProcessing: Bool
    let pendingPublish: Bool
    let isPublishing: Bool

    init(id: UUID, isDraft: Bool = true, isPublished: Bool = false, isProcessed: Bool = false,
         failedProcessing: Bool = false, pendingPublish: Bool = false, isPublishing: Bool = false) {
        self.id = id
        self.isDraft = isDraft
        self.isPublished = isPublished
        self.isProcessed = isProcessed
        self.failedProcessing = failedProcessing
        self.pendingPublish = pendingPublish
        self.isPublishing = isPublishing
    }

    init(_ item: Item, failedIDs: Set<UUID>, publishingIDs: Set<UUID>) {
        self.init(
            id: item.id,
            isDraft: item.isDraft,
            isPublished: item.publishedAt != nil,
            isProcessed: item.processedAt != nil,
            failedProcessing: failedIDs.contains(item.id),
            pendingPublish: item.pendingPublish,
            isPublishing: publishingIDs.contains(item.id)
        )
    }

    /// Belongs on Review: an unpublished draft that has been through processing (or
    /// skipped it, or failed it this session and needs typing in), or a publish that
    /// failed and waits for a retry. Not one whose publish is running right now, so it
    /// can't be published twice.
    var isReviewable: Bool {
        isDraft && !isPublished && !isPublishing && (isProcessed || failedProcessing || pendingPublish)
    }
}

/// Where the Sell tab opens after a restart (user decisions 2026-11-20): on Review when
/// processed drafts are waiting, with Drafts and the camera underneath; on an Edit screen
/// that was open when the app closed, with its unsaved changes; otherwise the camera.
enum SellResume {
    static func initialPath(drafts: [SellDraftState], pendingEditDraftID: UUID?) -> [CameraRoute] {
        var path: [CameraRoute] = []
        if drafts.contains(where: \.isReviewable) {
            path = [.drafts, .review]
        }
        if let id = pendingEditDraftID,
           let draft = drafts.first(where: { $0.id == id }),
           draft.isDraft, !draft.isPublished {
            if path.isEmpty { path = [.drafts] }
            // Edit opened from Review sits on top of it; from Drafts, on top of Drafts.
            if !draft.isReviewable { path = [.drafts] }
            path.append(.edit(id))
        }
        return path
    }
}

struct CameraView: View {
    @StateObject private var model = DataModel()
    @EnvironmentObject private var uploadManager: UploadManager
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [Item]

    @State private var isFlashing = false
    /// Owned by CameraViewController's NavigationStack. See `CameraRoute`.
    @Binding var path: [CameraRoute]
    @AppStorage("showCameraGrid") private var showGrid: Bool = false
    /// "Paste a list" — drafts without photos (BulkTextDraftsSheet). Lives here, next
    /// to the shutter, because this is where every listing starts.
    @State private var showBulkTextDrafts = false

    private var hasActiveDraft: Bool {
        guard let id = uploadManager.activeDraftID else { return false }
        return allItems.first(where: { $0.id == id })?.sourceAssetIdentifiers.isEmpty == false
    }

    private var hasAnyContent: Bool {
        let activeID = uploadManager.activeDraftID
        // Exclude pendingPublish items — they are already committed to publish and should
        // not appear in the camera carousel or drive the Proceed button. They are still
        // saved drafts, just hidden until the user visits the publish overview.
        let anyCommitted = allItems.contains {
            $0.isDraft && !$0.pendingPublish && !$0.sourceAssetIdentifiers.isEmpty && $0.id != activeID
        }
        return hasActiveDraft || anyCommitted
    }

    var body: some View {
        GeometryReader { geo in
            let screenW     = geo.size.width
            let safeTop     = geo.safeAreaInsets.top
            let topBarH: CGFloat = safeTop + 56
            // Like the Camera app (mock: Wonni Mocks › Camera viewfinder): the viewfinder is
            // always full width × 4/3 — exactly the photo, which is the whole 3:4 sensor
            // frame — and sits right above the shutter row. Spare height goes above it
            // (List sits on black there); on short phones it starts at the status bar, List
            // floats over its corner and the shutter row overlaps its bottom, see-through.
            // The photo strip floats over its bottom edge on a see-through band, so every
            // part of the photo stays visible. Before, the strip and shutter row were drawn
            // on black over its lower third, and a subject centred on screen landed in the
            // top 2/3 of the photo. geo excludes the bottom controls (safeAreaInset).
            let viewfinderH = screenW * (4.0 / 3.0)
            let shutterTop = safeTop + geo.size.height
            let viewfinderY = max(safeTop, shutterTop - viewfinderH)
            let stripH = ActiveDraftCarouselView.rowHeight
            let stripY = min(viewfinderY + viewfinderH, shutterTop) - stripH

            ZStack(alignment: .top) {
                // 1. Full black background
                Color.black.ignoresSafeArea()

                // 2. Viewfinder: full width, right above the shutter row
                ViewfinderView(image: $model.viewfinderImage)
                    .frame(width: screenW, height: viewfinderH)
                    .clipped()
                    .overlay { if showGrid { CameraGridOverlay() } }
                    .offset(y: viewfinderY)

                // 3. Photo strip over the viewfinder's bottom edge, see-through.
                if hasAnyContent {
                    // No entrance transition here on purpose: the FIRST photo of a
                    // fresh draft flips hasAnyContent false→true at the exact instant
                    // takePhoto() fires, and AVCapturePhotoOutput briefly stalls the
                    // live preview while it processes the shot (expected — that's the
                    // camera-app black flash). If that stall lands mid slide-up
                    // animation, the carousel visually freezes partway up the screen
                    // instead of finishing. Appearing instantly avoids the window.
                    ActiveDraftCarouselView(
                        cache: model.photoCollection.cache,
                        onOpenDraftHistory: { path.append(.drafts) }
                    )
                    .frame(width: screenW, height: stripH)
                    .background(Color.black.opacity(0.35))
                    .offset(y: stripY)
                }

                // 4. Top bar — safe-area-aware; its List capsule has its own dark fill
                topBarView(safeTop: safeTop)
                    .frame(height: topBarH)
                    .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea()
        }
        // Bottom controls reserved via safeAreaInset — same primitive the photo picker
        // uses for its bottom bar. The previous GeometryReader + frame(maxHeight:
        // .infinity, alignment: .bottom) approach could latch onto a stale size/safe-area
        // reading across the nav-bar show/hide transition triggered by pushing/popping
        // CustomPhotoPickerView (which, unlike this view, shows a nav bar), rendering the
        // carousel and camera buttons mid-screen instead of pinned to the bottom.
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                cameraButtonsView()
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    .frame(maxWidth: .infinity)
                    // See-through: on short phones the viewfinder runs under this row, and
                    // that part is in the photo. Over plain black it still reads black.
                    .background(Color.black.opacity(0.35))
                proceedBar
            }
            .frame(maxWidth: .infinity)
        }
        .overlay(alignment: .bottom) {
            PhotoRemovedToast().padding(.bottom, 12)
        }
        .animation(.easeOut(duration: 0.2), value: uploadManager.removedPhoto)
        // #34: was scoped to ViewfinderView's own overlay, so the flash only
        // covered the viewfinder rect — not the top bar or bottom controls.
        // Applied here (top-level, after safeAreaInset) it covers the whole
        // screen instead. allowsHitTesting(false) so it can't eat a fast
        // double-tap on the shutter/gallery/switch buttons during the flash.
        .overlay {
            if isFlashing {
                Color.white.opacity(0.8)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            withAnimation(.easeOut(duration: 0.15)) { isFlashing = false }
                        }
                    }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            // Wire camera photo callback BEFORE starting the camera
            model.onPhotoAdded = { [weak uploadManager] assetId, imageData in
                guard let um = uploadManager else { return }
                um.addPhotoToActiveDraft(assetId: assetId, imageData: imageData, modelContext: modelContext)
            }
            // .task re-runs on every appear (incl. returning from another tab) — only
            // start the session when the camera itself is what's on screen.
            if path.isEmpty {
                await model.camera.start()
            }
            await model.loadPhotos()
            await model.loadThumbnail()
        }
        // The capture session runs ONLY while the camera itself is on screen. Driving
        // this off the route (instead of onAppear/onDisappear pairs on each destination)
        // also covers pushes the destinations make themselves — e.g. picker → drafts
        // overview used to fire the picker's onDisappear and resume the preview UNDER
        // the drafts screen. isPreviewPaused stops viewfinder frames instantly; stop()
        // tears the AVCaptureSession down (spec N1: no rendering or capture while hidden).
        .onChange(of: path) { oldPath, newPath in
            pathDidChange(from: oldPath, to: newPath)
            if newPath.isEmpty {
                model.camera.isPreviewPaused = false
                Task { await model.camera.start() }
            } else {
                model.camera.isPreviewPaused = true
                model.camera.stop()
            }
        }
        // Tab switched away (camera can't be visible): stop capturing. The .task above
        // restarts it on return.
        .onDisappear {
            model.camera.stop()
        }
        .sheet(isPresented: $showBulkTextDrafts) {
            // "Open drafts" sets uploadManager.openDraftsOverview, which the onChange
            // below turns into a push of the drafts screen once the sheet is gone.
            BulkTextDraftsSheet(offersOpenDrafts: true)
                .environmentObject(uploadManager)
        }
        .navigationDestination(for: CameraRoute.self) { destination in
            switch destination {
            case .picker(let draftID):
                // One PhotoCollection for the whole tab (the camera's). The picker used
                // to create its own, so every picker on screen was another photo-library
                // observer and another full fetch.
                CustomPhotoPickerView(
                    draftID: draftID,
                    photoCollection: model.photoCollection,
                    onProceed: { path.append(.drafts) },
                    onOpenDrafts: { path.append(.drafts) }
                )
            case .drafts:
                // "+" on a draft pushes a picker for THAT draft on top of this screen, so
                // "<" from it lands back here. This screen stays in the path underneath.
                DraftsView(photoCollection: model.photoCollection, onAddPhotos: { draftID in
                    path.append(.picker(draftID))
                }, onEdit: { draftID in
                    path.append(.edit(draftID))
                }, onProcessing: {
                    path.append(.processing)
                })
            case .edit(let draftID):
                DraftEditRoute(draftID: draftID)
            case .processing:
                ProcessProgressView(onContinue: { SellRouter.shared.openReview() })
            case .review:
                ProcessResultsOverviewView(
                    onEdit: { path.append(.edit($0)) },
                    onContinue: { path.append(.publish($0)) }
                )
            case .publish(let draftIDs):
                PublishStepView(draftIDs: draftIDs)
            }
        }
        .onChange(of: uploadManager.shouldReturnToRoot) { _, should in
            if should {
                path.removeAll()
                uploadManager.shouldReturnToRoot = false
                uploadManager.selectedTab = 4
            }
        }
        // "Open drafts" from BulkTextDraftsSheet when it was opened outside this stack
        // (Profile › Import). Checked on appear too: the flag is set before the tab
        // switch, so if this view wasn't alive yet the onChange never fires.
        .onChange(of: uploadManager.openDraftsOverview) { _, should in
            if should { openDraftsOverviewIfRequested() }
        }
        .onAppear { openDraftsOverviewIfRequested() }
    }

    /// Pushes the picker for the draft the camera is building, creating an empty one
    /// when there is none. The picker is keyed by that id, so the same screen serves a
    /// new listing and a reopened draft.
    private func openPicker() {
        let draftID = uploadManager.ensureActiveDraft(modelContext: modelContext)
        path.append(.picker(draftID))
    }

    /// Runs on every path change (Back chevron, swipe-back, `dismiss()` and our own
    /// pops all end up here). Pickers that left the path get their draft closed out
    /// (empty → deleted, reopened-and-changed → re-uploaded), and the topmost picker
    /// still on the path becomes the active draft again. With no picker left, the last
    /// closed picker's draft stays active when it has photos, so the camera keeps adding
    /// to it; `pickerDidClose` clears it when it was empty and deleted.
    private func pathDidChange(from oldPath: [CameraRoute], to newPath: [CameraRoute]) {
        let remaining = Set(newPath)
        for route in oldPath where !remaining.contains(route) {
            if case .picker(let draftID) = route {
                uploadManager.pickerDidClose(draftID: draftID, modelContext: modelContext)
            }
        }
        for route in newPath.reversed() {
            if case .picker(let draftID) = route {
                uploadManager.activeDraftID = draftID
                break
            }
        }
    }

    private func openDraftsOverviewIfRequested() {
        guard uploadManager.openDraftsOverview else { return }
        uploadManager.openDraftsOverview = false
        // The flag is set from inside a sheet (BulkTextDraftsSheet) that is dismissing
        // at this exact moment — defer the push past its dismiss animation so SwiftUI
        // doesn't get a sheet dismissal and a navigation push in the same frame (same
        // reason the Sell flow avoids presenting covers at all).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            path.append(.drafts)
        }
    }

    // MARK: - Top bar

    private func topBarView(safeTop: CGFloat) -> some View {
        // Back moved to the bottom bar (2026-11-19); the top keeps only List.
        HStack(alignment: .center) {
            Spacer()

            Button {
                showBulkTextDrafts = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "text.badge.plus")
                        .font(.system(size: 15, weight: .semibold))
                    Text("List")
                        .font(.body.weight(.medium))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.black.opacity(0.45))
                .clipShape(Capsule())
            }
            .accessibilityIdentifier("cameraDraftsFromListButton")
        }
        .padding(.horizontal, 20)
        .padding(.top, safeTop + 8)
    }

    // MARK: - Bottom bar

    /// The Sell flow's bottom toolbar (TaskBarView.swift): ‹ Back leaves the Sell tab,
    /// Continue commits the active draft and pushes Drafts. Flip camera stays in the
    /// shutter row. Dark-schemed so the bar material reads on the black camera.
    private var proceedBar: some View {
        BottomActionBar {
            BackBarButton {
                // Commit the active draft if it has photos (drafts save silently).
                if hasActiveDraft {
                    uploadManager.commitActiveDraft(modelContext: modelContext)
                }
                uploadManager.selectedTab = 0
            }
            .accessibilityIdentifier("cameraBackButton")
        } trailing: {
            PrimaryBarButton {
                if hasActiveDraft {
                    uploadManager.commitActiveDraft(modelContext: modelContext)
                }
                path.append(.drafts)
            }
            .disabled(!hasAnyContent)
            .accessibilityIdentifier("cameraProceedButton")
        }
        .environment(\.colorScheme, .dark)
    }

    // MARK: - Bottom camera buttons

    private func cameraButtonsView() -> some View {
        HStack(spacing: 0) {
            // Gallery button
            Button {
                openPicker()
            } label: {
                ThumbnailView(image: model.thumbnailImage)
                    .frame(width: 46, height: 46)
                    .cornerRadius(Radius.medium)
            }
            .accessibilityIdentifier("cameraGalleryButton")

            Spacer()

            // Shutter
            Button {
                model.camera.takePhoto()
                isFlashing = true
            } label: {
                ZStack {
                    Circle().strokeBorder(.white, lineWidth: 3).frame(width: 66, height: 66)
                    Circle().fill(.white).frame(width: 54, height: 54)
                }
            }

            Spacer()

            // Switch camera button
            Button {
                model.camera.switchCaptureDevice()
            } label: {
                Image(systemName: "camera.rotate")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 46, height: 46)
                    .background(Color.white.opacity(0.18))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 20)
        .buttonStyle(.plain)
    }
}

// MARK: - Camera Grid Overlay

struct CameraGridOverlay: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: w/3, y: 0));   p.addLine(to: CGPoint(x: w/3, y: h))
                    p.move(to: CGPoint(x: 2*w/3, y: 0)); p.addLine(to: CGPoint(x: 2*w/3, y: h))
                }.stroke(Color.white.opacity(0.3), lineWidth: 0.8)
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h/3));   p.addLine(to: CGPoint(x: w, y: h/3))
                    p.move(to: CGPoint(x: 0, y: 2*h/3)); p.addLine(to: CGPoint(x: w, y: 2*h/3))
                }.stroke(Color.white.opacity(0.3), lineWidth: 0.8)
            }
        }
    }
}
