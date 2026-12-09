//
//  DraftsView.swift
//  wonni
//
//  The one drafts screen on the Sell tab (2026-10-10). It replaces two screens that
//  showed the same drafts with different toolbars: the "drafts drawer" (photo strips,
//  per-draft "+", drag-and-drop between drafts) and the post-Proceed "overview"
//  (title/price fields, Process). Reached from both carousels' stack icon, Proceed on
//  the camera and the picker, Profile › "Open drafts" and the list importer — all push
//  `CameraRoute.drafts`.
//
//  Per draft: an inline title, an optional price under it, the photo strip (drag to
//  reorder within the draft), a "+" that pushes the picker for that draft, and a
//  pencil that opens the full edit sheet. Select mode selects photos (a draft's circle
//  selects all of its photos); the selection is moved with "Move to…" or deleted, and
//  whole drafts can be bulk-edited or set to skip AI. Dragging photos between drafts
//  and onto a trash target is gone on purpose: the user found it easy to delete when
//  meaning to reorder, and the four drop delegates behind it were the most fragile
//  part of the old drawer.
//

import SwiftUI
import SwiftData
import FirebaseAuth

struct DraftsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var uploadManager: UploadManager
    @Query(filter: #Predicate<Item> { $0.isDraft == true }, sort: \Item.createdAt, order: .reverse)
    private var allItems: [Item]
    /// The Sell tab's one PhotoCollection; only its thumbnail cache is used here.
    @ObservedObject var photoCollection: PhotoCollection
    /// "+" on a draft: the host pushes a picker for that draft on top of this screen.
    let onAddPhotos: (UUID) -> Void
    /// Pencil on a draft: the host pushes the Edit screen (`CameraRoute.edit`), so the
    /// Sell flow's bottom bar stays on screen with Cancel · Save.
    let onEdit: (UUID) -> Void
    /// Continue: the host pushes the Processing step (`CameraRoute.processing`).
    let onProcessing: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var isSelectMode = false
    /// Selected photos as "draftID|assetID". A draft is "fully selected" when every one
    /// of its photos is in here; the whole-draft actions act on those.
    @State private var selectedPhotos = Set<String>()
    @FocusState private var focusedField: DraftFocusField?
    @State private var lastFocusMoveDelta = 1
    /// ⋯ › Fields on rows (mock: Wonni Mocks › Row fields + remove background).
    @AppStorage("draftRowShowTitle") private var showRowTitle = true
    @AppStorage("draftRowShowPrice") private var showRowPrice = true
    @AppStorage("draftRowShowCondition") private var showRowCondition = true
    @State private var showRowFieldsSheet = false
    @State private var showDraftBulkEdit = false
    /// The PC button: list only drafts made on the web (see PCDrafts.swift).
    @State private var pcOnly = false
    /// Settings › Drafts › "Show PC drafts" (account-wide, off by default).
    @State private var showPcDrafts = false
    /// PC drafts on the server (`isDraft`, not made on iOS); the ones with no local copy
    /// are the cloud rows.
    @State private var remotePcDrafts: [(id: String, data: [String: Any])] = []
    /// PC drafts being downloaded right now.
    @State private var downloadingIds = Set<String>()
    /// PC drafts ticked in select mode (cloud rows; photos are in `selectedPhotos`).
    @State private var selectedCloud = Set<String>()
    @State private var showBulkTextDrafts = false
    @State private var showMoveTarget = false
    @State private var showDeleteConfirm = false
    @State private var skipAIMessage: String?
    @State private var choosingPhotosFor: Item?

    /// Every unpublished draft with photos. `deletedDraftIDs` drops a row the instant a
    /// delete starts (the SwiftData delete is deferred a tick); `publishedAt == nil`
    /// keeps a listing that is only still local for a queued cross-post job out of the
    /// bulk delete (see UploadManager.deleteDraftLocallyAndCloud).
    private var drafts: [Item] {
        allItems.filter {
            !$0.sourceAssetIdentifiers.isEmpty && !$0.pendingPublish && $0.publishedAt == nil
                && !uploadManager.deletedDraftIDs.contains($0.id)
                && !uploadManager.hiddenDraftIDs.contains($0.id)
                && DraftOrigin.showsLocal(isMadeOnPC: $0.isMadeOnPC, pcOnly: pcOnly, showPcDrafts: showPcDrafts)
        }
    }

    /// PC drafts not downloaded to this phone yet (network rows with a cloud).
    private var cloudDrafts: [(id: String, data: [String: Any])] {
        guard pcOnly || showPcDrafts else { return [] }
        // A local copy with no photos is hidden from the list above, so it must not
        // hide the cloud row either (photo-less copies were left by downloads that
        // couldn't read dropship/ photos before 2026-11-25).
        let local = Set(allItems.filter { !$0.sourceAssetIdentifiers.isEmpty }.compactMap(\.firestoreListingId))
        let ids = Set(DraftOrigin.cloudOnly(remoteIds: remotePcDrafts.map(\.id), localProductIds: local))
            .subtracting(uploadManager.hiddenCloudDraftIDs)
        return remotePcDrafts.filter { ids.contains($0.id) }
    }

    /// The tag only means something while phone and PC drafts are mixed.
    private var showsOriginTag: Bool { showPcDrafts && !pcOnly }

    private func compositeIDs(_ draft: Item) -> [String] {
        draft.sourceAssetIdentifiers.map { "\(draft.id.uuidString)|\($0)" }
    }

    private var fullySelectedDrafts: [Item] {
        drafts.filter { draft in
            let ids = Set(compositeIDs(draft))
            return !ids.isEmpty && ids.isSubset(of: selectedPhotos)
        }
    }

    private var selectionToolbar: DraftSelectionToolbar {
        DraftSelectionToolbar(
            totalDrafts: drafts.count,
            fullySelectedDrafts: fullySelectedDrafts.count,
            hasAnySelection: !selectedPhotos.isEmpty
        )
    }

    /// Every local draft and every cloud row is selected.
    private var everythingSelected: Bool {
        let total = drafts.count + cloudDrafts.count
        return total > 0 && fullySelectedDrafts.count == drafts.count
            && Set(cloudDrafts.map(\.id)).isSubset(of: selectedCloud)
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            if uploadManager.isProcessing { processingBanner }
            if drafts.isEmpty && cloudDrafts.isEmpty {
                emptyState
            } else {
                draftList
            }
        }
        .overlay(alignment: .bottom) {
            DraftDeletedToast()
                .padding(.bottom, 12)
                .animation(.easeOut(duration: 0.2), value: uploadManager.pendingDraftDelete)
        }
        .bottomActionBar { bottomLeading } trailing: { processButton }
        .navigationTitle(pcOnly ? "PC drafts" : "Drafts")
        .navigationBarTitleDisplayMode(.inline)
        // Back lives in the bottom bar (and turns into Cancel while selecting).
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .toolbar { toolbarContent }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button { moveFocus(by: -1) } label: { Image(systemName: "chevron.up") }
                    .disabled(focusedIndex == nil || focusedIndex == 0)
                    .accessibilityIdentifier("draftsFocusUpButton")
                Button { moveFocus(by: 1) } label: { Image(systemName: "chevron.down") }
                    .disabled(focusedIndex == nil || focusedIndex == drafts.count * rowFields.count - 1)
                    .accessibilityIdentifier("draftsFocusDownButton")
                Spacer()
                Button("Done") { focusedField = nil }
            }
        }
        .onChange(of: focusedField) { _, _ in
            try? modelContext.save()
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isSelectMode)
        .sheet(isPresented: $showRowFieldsSheet) {
            NavigationStack {
                Form {
                    Section {
                        Toggle("Title", isOn: $showRowTitle)
                        Toggle("Price", isOn: $showRowPrice)
                        Toggle("Condition", isOn: $showRowCondition)
                    } footer: {
                        Text("Every field is still in Edit.")
                    }
                }
                .navigationTitle("Fields on rows")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showRowFieldsSheet = false } } }
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showDraftBulkEdit) {
            DraftBulkEditSheet(items: fullySelectedDrafts) { exitSelectMode() }
                .environmentObject(uploadManager)
        }
        .task { await loadPcDrafts() }
        .onChange(of: pcOnly) { _, _ in
            exitSelectMode()
            Task { await loadPcDrafts() }
        }
        .sheet(isPresented: $showBulkTextDrafts) {
            BulkTextDraftsSheet()
                .environmentObject(uploadManager)
        }
        .sheet(isPresented: $showMoveTarget) {
            MoveToDraftSheet(
                targets: drafts.filter { !fullySelectedDrafts.contains($0) },
                photoCount: selectedPhotos.count
            ) { target in
                moveSelectedPhotos(to: target)
            }
        }
        .sheet(item: $choosingPhotosFor) { draft in
            DraftPhotoChooserSheet(item: draft)
                .environmentObject(uploadManager)
        }
        .alert("Delete Selected?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { deleteSelectedPhotos() }
        } message: {
            Text(deleteSummary)
        }
        .alert("Skip AI", isPresented: Binding(get: { skipAIMessage != nil }, set: { if !$0 { skipAIMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(skipAIMessage ?? "")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 60))
                .foregroundStyle(.tertiary)
            Text(pcOnly ? "No PC drafts" : "No drafts yet")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var draftList: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(drafts) { draft in
                    DraftCard(
                        draft: draft,
                        isSelectMode: isSelectMode,
                        selectedPhotos: selectedPhotos,
                        focusedField: $focusedField,
                        onToggleDraft: { toggleDraft(draft) },
                        onTogglePhoto: { assetId in togglePhoto(draft, assetId: assetId) },
                        onAddPhotos: { onAddPhotos(draft.id) },
                        onEdit: { onEdit(draft.id) },
                        onChoosePhotos: { choosingPhotosFor = draft },
                        originTag: showsOriginTag ? draft.isMadeOnPC : nil,
                        fields: DraftRowFields(title: showRowTitle, price: showRowPrice, condition: showRowCondition)
                    )
                    .id(draft.id)
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                    .listRowSeparator(.hidden)
                    // A downloaded PC draft swipes off this phone only; it is still on the
                    // PC and comes back as a cloud row (user, 2026-11-26).
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        if !isSelectMode {
                            if draft.isMadeOnPC {
                                Button(role: .destructive) {
                                    uploadManager.removeLocalCopy(draft: draft, modelContext: modelContext)
                                } label: {
                                    Label("Remove", systemImage: "iphone.slash")
                                }
                                .accessibilityIdentifier("draftRemoveLocalCopyButton")
                            } else {
                                Button(role: .destructive) {
                                    uploadManager.deletePhoneDraftWithUndo(draft: draft, modelContext: modelContext)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                ForEach(cloudDrafts, id: \.id) { remote in
                    CloudDraftCard(
                        data: remote.data,
                        showTag: showsOriginTag,
                        isDownloading: downloadingIds.contains(remote.id),
                        isSelectMode: isSelectMode,
                        isSelected: selectedCloud.contains(remote.id)
                    ) {
                        if isSelectMode {
                            if selectedCloud.contains(remote.id) { selectedCloud.remove(remote.id) } else { selectedCloud.insert(remote.id) }
                        } else {
                            download([remote.id])
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                    .listRowSeparator(.hidden)
                    // Deletes it from the cloud, so from the PC and every phone, after a
                    // 5 s Undo window (user, 2026-11-26).
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        if !isSelectMode {
                            Button(role: .destructive) {
                                selectedCloud.remove(remote.id)
                                uploadManager.deleteCloudDraftWithUndo(
                                    productId: remote.id,
                                    title: (remote.data["title"] as? String) ?? "",
                                    modelContext: modelContext
                                )
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .accessibilityIdentifier("cloudDraftDeleteButton")
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focusedField) { oldValue, newValue in
                if let focus = newValue, focus.itemID != oldValue?.itemID {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(focus.itemID, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var processingBanner: some View {
        VStack(spacing: 4) {
            ProgressView(value: uploadManager.processProgress)
                .tint(.purple)
                .padding(.horizontal)
            HStack(spacing: 4) {
                Image(systemName: "sparkles").font(.caption2).foregroundStyle(.purple)
                Text("Processing \(uploadManager.processCurrentIndex) of \(uploadManager.processTotalCount)…")
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("View") { onProcessing() }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.purple)
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(Divider(), alignment: .bottom)
    }

    // MARK: - Toolbar

    /// Top bar: (Select) · title · (⋯), user layout 2026-11-19. Select turns into Select
    /// All / Deselect All; ⋯ holds the import actions, or the selection actions once
    /// anything is selected.
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            if isSelectMode {
                if everythingSelected {
                    Button("Deselect All") { selectedPhotos.removeAll(); selectedCloud.removeAll() }
                        .accessibilityIdentifier("draftHistoryDeselectAllButton")
                } else {
                    Button("Select All") { selectAll() }
                        .accessibilityIdentifier("draftHistorySelectAllButton")
                }
            } else {
                Button("Select") { isSelectMode = true }
                    .disabled(drafts.isEmpty && cloudDrafts.isEmpty)
                    .accessibilityIdentifier("draftHistorySelectButton")
            }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            if isSelectMode {
                if !selectedPhotos.isEmpty || !selectedCloud.isEmpty { selectionActionsMenu }
            } else {
                HStack(spacing: 12) {
                if !pcOnly {
                    Button {
                        pcOnly = true
                    } label: {
                        Label("PC", systemImage: "desktopcomputer").labelStyle(.titleAndIcon)
                    }
                    .accessibilityIdentifier("pcDraftsButton")
                }
                Menu {
                    Button {
                        showBulkTextDrafts = true
                    } label: {
                        Label("Drafts from a List", systemImage: "text.badge.plus")
                    }
                    .accessibilityIdentifier("draftsFromTextButton")
                    Button {
                        showRowFieldsSheet = true
                    } label: {
                        Label("Fields on rows", systemImage: "list.bullet.rectangle")
                    }
                    .accessibilityIdentifier("draftsRowFieldsButton")
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("draftsImportMenu")
                }
            }
        }
    }

    /// One explicit Menu for the whole-selection actions. Loose trailing buttons get
    /// collapsed by iOS 26 into a system "…" overflow that did nothing when tapped.
    private var selectionActionsMenu: some View {
        let toolbar = selectionToolbar
        return Menu {
            if !selectedCloud.isEmpty {
                Button {
                    let ids = cloudDrafts.map(\.id).filter(selectedCloud.contains)
                    exitSelectMode()
                    download(ids)
                } label: {
                    Label("Download \(selectedCloud.count) PC draft\(selectedCloud.count == 1 ? "" : "s")", systemImage: "icloud.and.arrow.down")
                }
                .accessibilityIdentifier("draftsDownloadSelectedButton")
            }
            Button {
                showDraftBulkEdit = true
            } label: {
                Label("Bulk Edit \(fullySelectedDrafts.count) drafts", systemImage: "slider.horizontal.3")
            }
            .disabled(!toolbar.canBulkEdit)
            .accessibilityIdentifier("draftHistoryBulkEditButton")
            Button {
                skipAI()
            } label: {
                Label("Skip AI", systemImage: "sparkles.slash")
            }
            .disabled(fullySelectedDrafts.isEmpty)
            .accessibilityIdentifier("draftsSkipAIButton")
            Button {
                showMoveTarget = true
            } label: {
                Label("Move to…", systemImage: "folder")
            }
            .disabled(!toolbar.canDelete)
            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .disabled(!toolbar.canDelete)
            .accessibilityIdentifier("draftHistoryDeleteButton")
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityIdentifier("draftHistorySelectionMenu")
    }

    // MARK: - Bottom bar

    /// ‹ Back, or a red Cancel that leaves select mode. The bar never hides.
    @ViewBuilder private var bottomLeading: some View {
        if isSelectMode {
            Button("Cancel") { exitSelectMode() }
                .buttonStyle(BottomBarButtonStyle(kind: .destructive))
                .accessibilityIdentifier("draftHistoryCancelButton")
        } else {
            // In PC mode Back goes to the drafts list, one step back like everywhere else.
            BackBarButton { if pcOnly { pcOnly = false } else { dismiss() } }
                .accessibilityIdentifier(pcOnly ? "pcDraftsBackButton" : "draftsBackButton")
        }
    }

    /// Continue starts processing and pushes the Processing step. While a run is going,
    /// it just opens that step again.
    private var processButton: some View {
        let processing = uploadManager.isProcessing
        return PrimaryBarButton(isBusy: processing) {
            focusedField = nil
            if !processing {
                guard !drafts.isEmpty else { return }
                // Start AI right away — Gemini reads the on-device photos, so it never waits
                // for the Storage upload; publish re-uploads anything that didn't finish.
                uploadManager.processDrafts(drafts: drafts, modelContext: modelContext)
            }
            onProcessing()
        }
        .disabled((!processing && drafts.isEmpty) || isSelectMode)
        .accessibilityIdentifier("draftsProcessButton")
    }

    // MARK: - Selection

    private var deleteSummary: String {
        let whole = fullySelectedDrafts.count
        let photos = selectedPhotos.count
        if whole > 0 {
            return "\(whole) whole draft\(whole == 1 ? "" : "s") and any other selected photos will be deleted."
        }
        return "\(photos) photo\(photos == 1 ? "" : "s") will be removed."
    }

    // MARK: - PC drafts

    /// Downloaded drafts whose photos never arrived (see `cloudDrafts`): fetch them again,
    /// so they show up in the list instead of staying invisible. Once per launch.
    @MainActor private static var repairedThisLaunch = false
    private func repairPhotolessDownloads() async {
        guard !Self.repairedThisLaunch else { return }
        Self.repairedThisLaunch = true
        let broken = allItems.filter {
            $0.sourceAssetIdentifiers.isEmpty && $0.publishedAt == nil && !$0.pendingPublish
                && ($0.firestoreListingId ?? "").isEmpty == false
        }
        for item in broken {
            guard let productId = item.firestoreListingId else { continue }
            _ = await uploadManager.adoptProduct(productId: productId, modelContext: modelContext)
        }
        // Downloaded PC drafts that came down without their other-bucket photos.
        let partial = allItems.filter {
            $0.isMadeOnPC && !$0.sourceAssetIdentifiers.isEmpty && $0.publishedAt == nil && !$0.pendingPublish
        }
        for item in partial { await uploadManager.pullMissingDownloadData(item, modelContext: modelContext) }
    }

    private func loadPcDrafts() async {
        await repairPhotolessDownloads()
        showPcDrafts = await DraftsSettings.loadShowPcDrafts()
        guard pcOnly || showPcDrafts, let uid = Auth.auth().currentUser?.uid else { return }
        if let remote = try? await ProductRepository.shared.fetchDesktopDrafts(userId: uid) {
            remotePcDrafts = remote
        }
    }

    /// Downloads PC drafts, one after another. A downloaded draft becomes a normal row in
    /// place of its cloud row; nothing opens (user, 2026-11-26).
    private func download(_ productIds: [String]) {
        let ids = productIds.filter { !downloadingIds.contains($0) }
        guard !ids.isEmpty else { return }
        downloadingIds.formUnion(ids)
        Task {
            for id in ids {
                _ = await uploadManager.adoptProduct(productId: id, modelContext: modelContext)
                downloadingIds.remove(id)
            }
        }
    }

    private func toggleDraft(_ draft: Item) {
        let ids = compositeIDs(draft)
        if Set(ids).isSubset(of: selectedPhotos) {
            for id in ids { selectedPhotos.remove(id) }
        } else {
            for id in ids { selectedPhotos.insert(id) }
        }
    }

    private func togglePhoto(_ draft: Item, assetId: String) {
        let id = "\(draft.id.uuidString)|\(assetId)"
        if selectedPhotos.contains(id) { selectedPhotos.remove(id) } else { selectedPhotos.insert(id) }
    }

    private func selectAll() {
        selectedCloud.formUnion(cloudDrafts.map(\.id))
        for draft in drafts { for id in compositeIDs(draft) { selectedPhotos.insert(id) } }
    }

    private func exitSelectMode() {
        isSelectMode = false
        selectedPhotos.removeAll()
        selectedCloud.removeAll()
    }

    private func skipAI() {
        let chosen = fullySelectedDrafts
        let result = uploadManager.skipAIProcessing(for: chosen, modelContext: modelContext)
        var lines: [String] = []
        if result.marked > 0 {
            lines.append("\(result.marked) draft\(result.marked == 1 ? "" : "s") will skip AI processing.")
        }
        if result.incomplete > 0 {
            lines.append("\(result.incomplete) \(result.incomplete == 1 ? "is" : "are") missing \(result.missing.formatted(.list(type: .or))), so AI will still process \(result.incomplete == 1 ? "it" : "them").")
        }
        skipAIMessage = lines.joined(separator: " ")
        exitSelectMode()
    }

    /// Whole drafts (every photo selected) are deleted outright; a partial selection
    /// removes just those photos, locally and from Storage.
    private func deleteSelectedPhotos() {
        for draft in drafts {
            let ids = compositeIDs(draft)
            let chosen = ids.filter { selectedPhotos.contains($0) }
            guard !chosen.isEmpty else { continue }
            if chosen.count == ids.count {
                uploadManager.deleteDraftLocallyAndCloud(draft: draft, modelContext: modelContext)
            } else {
                for assetId in draft.sourceAssetIdentifiers where selectedPhotos.contains("\(draft.id.uuidString)|\(assetId)") {
                    let removed = draft.removePhoto(assetId: assetId)
                    if let path = removed.firebasePhotoPath { deletePhotoFromStorage(path: path) }
                }
                uploadManager.syncProductData(draft)
            }
        }
        try? modelContext.save()
        exitSelectMode()
    }

    /// Moves every selected photo to `target` (nil = a new draft), appended in order.
    /// Sources left empty are deleted. A new draft is uploaded and synced like a
    /// committed one; the photos' existing Storage paths belong to their old listing
    /// ids, so a full upload is the correct thing.
    private func moveSelectedPhotos(to target: Item?) {
        let destination: Item
        let isNew: Bool
        if let target {
            destination = target
            isNew = false
        } else {
            destination = Item(firestoreListingId: UUID().uuidString)
            modelContext.insert(destination)
            isNew = true
        }
        var touched: [Item] = []
        for draft in drafts where draft.id != destination.id {
            let moving = draft.sourceAssetIdentifiers.filter { selectedPhotos.contains("\(draft.id.uuidString)|\($0)") }
            guard !moving.isEmpty else { continue }
            for assetId in moving {
                let removed = draft.removePhoto(assetId: assetId)
                destination.insertPhoto(
                    assetId: assetId,
                    data: removed.data,
                    at: destination.sourceAssetIdentifiers.count,
                    firebasePhotoPath: isNew ? nil : removed.firebasePhotoPath
                )
            }
            touched.append(draft)
        }
        try? modelContext.save()
        for draft in touched {
            if draft.sourceAssetIdentifiers.isEmpty {
                uploadManager.deleteDraftLocallyAndCloud(draft: draft, modelContext: modelContext)
            } else {
                uploadManager.syncProductData(draft)
            }
        }
        if isNew {
            uploadManager.startBackgroundUpload(draft: destination, modelContext: modelContext)
        }
        uploadManager.syncProductData(destination)
        exitSelectMode()
    }

    /// Best-effort delete of one already-uploaded photo (not a whole-draft wipe).
    private func deletePhotoFromStorage(path: String) {
        guard let userId = Auth.auth().currentUser?.uid else { return }
        Task {
            do {
                try await StorageService.shared.deletePhoto(path: path, userId: userId)
            } catch {
                print("[DraftsView] Failed to delete photo at \(path): \(error)")
                uploadManager.cleanupError = "Couldn't fully delete a removed photo. It may still be using storage."
            }
        }
    }

    // MARK: - Keyboard focus (title → price → next draft's title …, hidden fields skipped)

    private var rowFields: [DraftFocusSubfield] {
        (showRowTitle ? [.title] : []) + (showRowPrice ? [.price] : [])
    }

    private var focusedIndex: Int? {
        guard let focus = focusedField, let row = drafts.firstIndex(where: { $0.id == focus.itemID }),
              let offset = rowFields.firstIndex(of: focus.field) else { return nil }
        return row * rowFields.count + offset
    }

    private func moveFocus(by delta: Int) {
        lastFocusMoveDelta = delta
        guard let current = focusedIndex else { return }
        let next = current + delta
        let perRow = rowFields.count
        guard perRow > 0, next >= 0, next < drafts.count * perRow else { return }
        focusedField = DraftFocusField(itemID: drafts[next / perRow].id, field: rowFields[next % perRow])
    }
}

// MARK: - DraftCard

/// One draft: title, optional price (and a Qty label when more than 1), photo strip
/// with "+", pencil, and a "Choose photos" badge when the list importer's photo match
/// was weak or empty. Equatable on the
/// inputs that change its look so the List doesn't rebuild every card on each
/// UploadManager tick while the user is typing.
struct DraftCard: View {
    let draft: Item
    let isSelectMode: Bool
    let selectedPhotos: Set<String>
    var focusedField: FocusState<DraftFocusField?>.Binding
    let onToggleDraft: () -> Void
    let onTogglePhoto: (String) -> Void
    let onAddPhotos: () -> Void
    let onEdit: () -> Void
    /// The "Choose photos" badge (list-made drafts with a weak or empty photo match).
    var onChoosePhotos: () -> Void = {}
    /// Phone / PC tag next to the title; nil = don't show (see DraftsView.showsOriginTag).
    var originTag: Bool?
    /// Which inline fields the row shows (⋯ › Fields on rows).
    var fields = DraftRowFields()

    @Environment(\.modelContext) private var modelContext
    @State private var localTitle = ""
    @State private var localPrice = ""
    @State private var draggedAssetId: String?

    private var compositeIDs: [String] { draft.sourceAssetIdentifiers.map { "\(draft.id.uuidString)|\($0)" } }
    private var selectedCount: Int { compositeIDs.filter { selectedPhotos.contains($0) }.count }
    private var isFullySelected: Bool { selectedCount > 0 && selectedCount == compositeIDs.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                if isSelectMode {
                    Button(action: onToggleDraft) {
                        Image(systemName: isFullySelected ? "checkmark.circle.fill" : (selectedCount > 0 ? "minus.circle.fill" : "circle"))
                            .font(.title3)
                            .foregroundStyle(selectedCount > 0 ? Color.accentColor : .secondary)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    .accessibilityIdentifier("draftFullSelectToggle")
                }

                VStack(alignment: .leading, spacing: 2) {
                    if fields.title {
                    TextField("Add title…", text: $localTitle, axis: .vertical)
                        .lineLimit(1...2)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(draft.userEditedTitle != nil ? .primary : .secondary)
                        .focused(focusedField, equals: DraftFocusField(itemID: draft.id, field: .title))
                        .submitLabel(.next)
                        .onSubmit { if fields.price { focusedField.wrappedValue = DraftFocusField(itemID: draft.id, field: .price) } }
                        .disabled(isSelectMode)
                        .accessibilityIdentifier("draftRowTitleField")
                    }
                    if fields.price {
                    HStack(spacing: 3) {
                        Text("$").font(.subheadline).foregroundStyle(localPrice.isEmpty ? .tertiary : .secondary)
                        TextField("Price (Optional)", text: $localPrice)
                            .font(.subheadline)
                            .keyboardType(.decimalPad)
                            .focused(focusedField, equals: DraftFocusField(itemID: draft.id, field: .price))
                            .disabled(isSelectMode)
                            .accessibilityIdentifier("draftRowPriceField")
                        if let quantity = draft.quantity, quantity > 1 {
                            Spacer(minLength: 6)
                            DraftQuantityLabel(quantity: quantity)
                        }
                    }
                    }
                    if fields.condition && !isSelectMode {
                        // Set right away; a chip you tap is never replaced by AI
                        // (UploadManager only fills a nil condition).
                        ConditionChips(raw: Binding(
                            get: { draft.condition },
                            set: { draft.condition = $0; try? modelContext.save(); UploadManager.shared.syncProductData(draft) }
                        ))
                        .padding(.top, 4)
                    }
                    if let vision = draft.visionTitle, !vision.isEmpty, draft.processedAt == nil, localTitle.isEmpty {
                        VisionTitleSuggestionChip(suggestion: vision) {
                            localTitle = vision
                            draft.userEditedTitle = vision
                            draft.visionTitleAccepted = true
                            try? modelContext.save()
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let originTag {
                    DraftOriginTag(isMadeOnPC: originTag).padding(.top, 2)
                }

                if !isSelectMode {
                    Button(action: onEdit) {
                        Image(systemName: "pencil.circle")
                            .font(.title2)
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("draftEditButton")
                }
            }

            photoStrip
            // The "AI identified" / "Skips AI" captions that sat here were removed
            // 2026-10-13 (user: extraneous text). The only caption is the photo badge,
            // and only when the list importer's photo match was weak or empty.
            if !isSelectMode, let badge = BulkTextDraftMapper.photoBadgeText(photoMatch: draft.photoMatch) {
                DraftPhotoBadge(text: badge, action: onChoosePhotos)
            }
        }
        .onAppear {
            localTitle = draft.userEditedTitle ?? draft.aiSuggestedTitle ?? ""
            localPrice = draft.userEditedPrice.map { String(format: "%.2f", $0) } ?? ""
        }
        .onChange(of: focusedField.wrappedValue) { oldFocus, newFocus in
            if oldFocus?.itemID == draft.id && newFocus?.itemID != draft.id { save() }
        }
        .onChange(of: draft.userEditedTitle) { _, newVal in
            localTitle = newVal ?? draft.aiSuggestedTitle ?? ""
        }
        .onChange(of: draft.userEditedPrice) { _, newVal in
            localPrice = newVal.map { String(format: "%.2f", $0) } ?? ""
        }
        .onDisappear { save() }
    }

    private var photoStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            // LazyHStack: only visible cells decode (a draft can hold 20+ photos).
            LazyHStack(spacing: 10) {
                ForEach(draft.sourceAssetIdentifiers, id: \.self) { assetId in
                    photoCell(assetId)
                }
                if !isSelectMode {
                    Button(action: onAddPhotos) {
                        RoundedRectangle(cornerRadius: Radius.medium)
                            .fill(Color(.systemGray5))
                            .frame(width: 80, height: 80)
                            .overlay(
                                Image(systemName: "plus")
                                    .font(.system(size: 22, weight: .medium))
                                    .foregroundStyle(.secondary)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("draftAddPhotosButton")
                }
            }
        }
        // LazyHStack is greedy on the cross axis — pin the row to its 80pt cells.
        .frame(height: 80)
    }

    @ViewBuilder
    private func photoCell(_ assetId: String) -> some View {
        let composite = "\(draft.id.uuidString)|\(assetId)"
        let isSelected = selectedPhotos.contains(composite)
        let isDragged = draggedAssetId == assetId
        DraftThumbnailView(item: draft, assetId: assetId)
            .frame(width: 80, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: Radius.medium))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.medium)
                    .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
            )
            .overlay(alignment: .topTrailing) {
                if isSelectMode {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.accentColor : .white)
                        .shadow(color: .black.opacity(0.4), radius: 2)
                        .padding(5)
                }
            }
            .opacity(isDragged ? 0.4 : 1)
            .contentShape(Rectangle())
            .onTapGesture {
                if isSelectMode { onTogglePhoto(assetId) }
            }
            .onDrag {
                draggedAssetId = assetId
                return NSItemProvider(object: assetId as NSString)
            }
            .onDrop(of: [.text], delegate: ActiveDraftPhotoDropDelegate(
                targetAssetId: assetId,
                draft: draft,
                draggedAssetId: $draggedAssetId,
                modelContext: modelContext
            ))
            .accessibilityIdentifier("draftPhotoCell")
    }

    /// Writes the inline fields back. Guarded against a draft deleted while this card
    /// was still on screen (onDisappear runs during the removal animation).
    private func save() {
        guard !Item.deletedIDs.contains(draft.id) else { return }
        let title = String(localTitle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140))
        let placeholder = draft.aiSuggestedTitle ?? ""
        if title.isEmpty {
            if draft.userEditedTitle != nil { draft.userEditedTitle = nil }
        } else if title != placeholder || draft.userEditedTitle != nil {
            if draft.userEditedTitle != title { draft.userEditedTitle = title }
        }
        let cleaned = localPrice.filter { $0.isNumber || $0 == "." }
        let price = cleaned.isEmpty ? nil : Double(cleaned)
        if draft.userEditedPrice != price { draft.userEditedPrice = price }
    }
}

// MARK: - Move to…

/// Target picker for "Move to…": every other draft, or a new one.
struct MoveToDraftSheet: View {
    let targets: [Item]
    let photoCount: Int
    let onPick: (Item?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        dismiss()
                        onPick(nil)
                    } label: {
                        Label("New draft", systemImage: "plus.square.on.square")
                    }
                    .accessibilityIdentifier("moveToNewDraftButton")
                }
                if !targets.isEmpty {
                    Section("Existing drafts") {
                        ForEach(targets) { draft in
                            Button {
                                dismiss()
                                onPick(draft)
                            } label: {
                                HStack(spacing: 12) {
                                    if let assetId = draft.sourceAssetIdentifiers.first {
                                        DraftThumbnailView(item: draft, assetId: assetId)
                                            .frame(width: 44, height: 44)
                                            .clipShape(RoundedRectangle(cornerRadius: Radius.small))
                                    }
                                    let title = draft.userEditedTitle ?? draft.aiSuggestedTitle ?? draft.visionTitle ?? ""
                                    Text(title.isEmpty ? "Untitled draft" : title)
                                        .lineLimit(1)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text("\(draft.sourceAssetIdentifiers.count)")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Move \(photoCount) photo\(photoCount == 1 ? "" : "s") to")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - DraftQuantityLabel

/// Read-only "Qty N" chip shown on a draft tile only when the quantity is more than 1
/// (user decision 2026-10-14: not a top-level field like title/price; edited in the
/// pencil sheet). Shared by the drafts screen and the Review & Publish rows.
struct DraftQuantityLabel: View {
    let quantity: Int
    var body: some View {
        TagLabel(text: "Qty \(quantity)", style: .neutral, size: .regular)
            .accessibilityIdentifier("draftRowQuantityLabel")
    }
}

/// Which inline fields a Drafts row shows (⋯ › Fields on rows, per device).
struct DraftRowFields: Equatable {
    var title = true
    var price = true
    var condition = true
}
