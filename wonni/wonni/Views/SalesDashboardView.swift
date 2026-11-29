//
//  SalesDashboardView.swift
//  wonni
//

import SwiftUI
import FirebaseFirestore
import FirebaseAuth
import FirebaseFunctions
import FirebaseStorage
import WebKit

private let syncCooldown: TimeInterval = 5 * 60  // 5 minutes

struct SalesDashboardView: View {
    @State private var sales: [Sale] = []
    @State private var isLoading = true
    @State private var isSyncing = false
    @State private var salesSyncTaskId = UUID()
    @State private var syncToast: String?
    @State private var selectedSale: Sale?
    @State private var filterPlatform: String? = nil
    @State private var filterTag: String? = nil
    @State private var showMercariSync = false
    @State private var showMercariLogin = false
    @AppStorage("lastSalesSyncDate") private var lastSyncTimestamp: Double = 0
    @State private var mercariAutoImport: Bool = true  // loaded from Firestore in reload()
    
    @StateObject private var mercariSaleSyncManager = MercariSaleSyncManager()

    @State private var hiddenSales: [Sale] = []
    @State private var isHiddenSectionExpanded = false
    @State private var isSelectMode = false
    @State private var selectedSaleIds: Set<String> = []
    @State private var showBulkDeleteConfirmation = false
    @State private var showAddSale = false
    // Mercari review (MercariRefresh.swift): built from the server inbox when the banner's
    // Review is tapped. The sheet never opens on its own.
    @State private var refreshPlan: MercariRefreshPlan?
    @State private var mercariInbox: MercariInbox = .empty
    /// Set by Settings › Mercari › "Rescan all Mercari sales": the next refresh reads both
    /// Mercari lists to the end instead of stopping at the first known sale.
    @AppStorage("mercariFullRescanRequested") private var fullRescanRequested = false
    @State private var showRefreshReview = false
    @State private var pendingUndoSale: Sale? = nil
    @State private var toastAction: (() -> Void)? = nil
    @State private var toastActionLabel: String = "Undo"
    @State private var saleToPurge: Sale? = nil

    // Board view (tap-to-move, no drag) — iOS step of docs/specs/2026-09-11-
    // stage-board-and-revenue-accounting.md §6, after web's board shipped.
    @AppStorage("wonni.sales.viewMode") private var viewMode: String = "list"
    @State private var saleStages: [SaleStage] = SaleStages.builtIn
    @State private var saleStagesListener: ListenerRegistration?

    private var secondsUntilNextSync: Int {
        let elapsed = Date().timeIntervalSince1970 - lastSyncTimestamp
        let remaining = syncCooldown - elapsed
        return remaining > 0 ? Int(ceil(remaining)) : 0
    }

    private var filteredSales: [Sale] {
        sales.filter { sale in
            if let p = filterPlatform, sale.platform != p { return false }
            if let t = filterTag, !(sale.productTags ?? []).contains(t) { return false }
            return true
        }
    }
    private var totalRevenue: Double { filteredSales.reduce(0) { $0 + $1.priceSoldFor } }
    private var totalTakeHome: Double { filteredSales.reduce(0) { $0 + ($1.takeHome ?? 0) } }
    private var platforms: [String] { Array(Set(sales.map { $0.platform })).sorted() }
    private var allTags: [String] { Array(Set(sales.flatMap { $0.productTags ?? [] })).sorted() }

    private var viewModePicker: some View {
        Picker("View", selection: $viewMode) {
            Text("List").tag("list")
            Text("Board").tag("board")
        }
        .pickerStyle(.segmented)
    }

    private var salesBoard: some View {
        VStack(spacing: 0) {
            viewModePicker
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            SalesBoardView(
                sales: filteredSales,
                stages: saleStages,
                onTapSale: { selectedSale = $0 },
                onMove: { sale, target in
                    guard let id = sale.id else { return }
                    Task {
                        try? await SaleRepository.shared.updateSaleStatus(id: id, status: target.key)
                        await reload()
                    }
                }
            )
            Spacer(minLength: 0)
        }
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if sales.isEmpty {
                emptySalesState
            } else if viewMode == "board" {
                salesBoard
            } else {
                salesList
            }
        }
        .background(
            MercariSheetWebView(webView: mercariSaleSyncManager.webView)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(0.01)
                .allowsHitTesting(false)
        )
        .safeAreaInset(edge: .top) {
            if !mercariInbox.pending.isEmpty {
                mercariBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .navigationTitle("Sales")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 4) {
                    syncButton
                    Button { showAddSale = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                if let toast = syncToast {
                    HStack(spacing: 12) {
                        Text(toast)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                        if let action = toastAction {
                            Spacer()
                            Button(toastActionLabel) { action() }
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color.accentColor.opacity(0.92))
                    .clipShape(Capsule())
                    .padding(.bottom, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if isSelectMode && !selectedSaleIds.isEmpty {
                    Button {
                        showBulkDeleteConfirmation = true
                    } label: {
                        let plural = selectedSaleIds.count == 1 ? "" : "s"
                        Text("Hide \(selectedSaleIds.count) sale\(plural)")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.secondary)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.3), value: syncToast)
            .animation(.spring(duration: 0.25), value: selectedSaleIds.isEmpty)
        }
            .sheet(item: $selectedSale) { sale in
                SaleDetailSheet(sale: sale, stages: saleStages) {
                    Task { await reload() }
                }
            }
            .sheet(isPresented: $showMercariSync) {
                MercariProfileSyncSheet {
                    Task { await reload() }
                }
            }
            .sheet(isPresented: $showMercariLogin) {
                MercariSyncLoginSheet(webView: mercariSaleSyncManager.webView) {
                    showMercariLogin = false
                }
            }
            .onChange(of: mercariSaleSyncManager.needsLogin) { _, needs in
                if needs { showMercariLogin = true }
            }
            .sheet(isPresented: $showRefreshReview, onDismiss: { Task { await reload() } }, content: {
                if let plan = refreshPlan {
                    MercariRefreshReviewSheet(
                        plan: plan,
                        onImported: { message in
                            showToast(message)
                            Task { await reload() }
                        },
                        onInboxChanged: { Task { await loadMercariInbox() } }
                    )
                }
            })
            .sheet(isPresented: $showAddSale, onDismiss: { Task { await reload() } }) {
                AddSaleSheet()
            }
            .confirmationDialog(
                "Delete \(selectedSaleIds.count) sale\(selectedSaleIds.count == 1 ? "" : "s")?",
                isPresented: $showBulkDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    Task { await bulkHide() }
                }
            } message: {
                Text("These sales will be removed from your dashboard. You can restore them from Deleted Sales.")
            }
            .confirmationDialog(
                "Permanently delete this sale?",
                isPresented: Binding(get: { saleToPurge != nil }, set: { if !$0 { saleToPurge = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete Permanently", role: .destructive) {
                    if let sale = saleToPurge { Task { await purgeSale(sale) } }
                }
            } message: {
                Text("This can't be undone. If it was imported from Mercari, it can be re-scanned on the next sync.")
            }
        .task { await reload() }
        .onAppear {
            // A single live listener for the life of this screen — a bucket
            // rename/add/delete in Settings shows up immediately in both the
            // board and any open SaleDetailSheet, instead of each fetching
            // its own stale one-shot snapshot.
            saleStagesListener = SaleRepository.shared.observeSaleStages { saleStages = $0 }
        }
        .onDisappear {
            saleStagesListener?.remove()
            saleStagesListener = nil
        }
    }

    private var salesList: some View {
        List {
            Section {
                viewModePicker
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            // Summary cards
            Section {
                HStack(spacing: 12) {
                    summaryCard(
                        title: "Sales",
                        value: "\(filteredSales.count)",
                        icon: "tag.fill",
                        color: .blue
                    )
                    summaryCard(
                        title: "Revenue",
                        value: String(format: "$%.0f", totalRevenue),
                        icon: "dollarsign.circle.fill",
                        color: .green
                    )
                    summaryCard(
                        title: "Take-Home",
                        value: String(format: "$%.0f", totalTakeHome),
                        icon: "banknote.fill",
                        color: .teal
                    )
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            // Net / Margin / Cost — functions/sales_metrics.js mirror via SalesMetrics.swift.
            // Reads `sales` (not filteredSales) so the totals don't shift as you tap a filter,
            // matching web (web/src/pages/Sales.jsx).
            if !sales.isEmpty {
                Section {
                    SalesMetricsRow(sales: sales)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                Section {
                    SalesTrendChart(sales: sales)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                Section {
                    SalesBreakdownCard(
                        title: "Sales by Platform",
                        icon: "globe",
                        sales: sales,
                        groupBy: .platform,
                        selectedKey: filterPlatform,
                        onSelect: { key in filterPlatform = (filterPlatform == key) ? nil : key },
                        labelFor: { Sale.platformDisplayName($0) }
                    )
                    if !allTags.isEmpty {
                        SalesBreakdownCard(
                            title: "Sales by Tag",
                            icon: "tag",
                            sales: sales,
                            groupBy: .tag,
                            selectedKey: filterTag,
                            onSelect: { key in filterTag = (filterTag == key) ? nil : key }
                        )
                    }
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            // Platform filter
            if platforms.count > 1 {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            filterChip(label: "All", selected: filterPlatform == nil) {
                                filterPlatform = nil
                            }
                            ForEach(platforms, id: \.self) { p in
                                filterChip(
                                    label: Sale.platformDisplayName(p),
                                    selected: filterPlatform == p
                                ) { filterPlatform = filterPlatform == p ? nil : p }
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }

            // Hidden sales
            if !hiddenSales.isEmpty {
                Section {
                    if isHiddenSectionExpanded {
                        ForEach(hiddenSales) { sale in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(sale.listingTitle ?? "Untitled")
                                        .font(.subheadline).lineLimit(1)
                                    HStack(spacing: 6) {
                                        Text(Sale.platformDisplayName(sale.platform))
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.secondary)
                                            .clipShape(Capsule())
                                        Text(sale.soldAt.dateValue().formatted(.dateTime.month(.abbreviated).day()))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Text(String(format: "$%.2f", sale.priceSoldFor))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Button("Restore") {
                                    Task {
                                        if let id = sale.id {
                                            try? await SaleRepository.shared.restoreSale(id: id)
                                            await reload()
                                        }
                                    }
                                }
                                .font(.caption.weight(.semibold))
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .tint(Color.accentColor)
                                Button {
                                    saleToPurge = sale
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .font(.caption.weight(.semibold))
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .tint(.red)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { isHiddenSectionExpanded.toggle() }
                    } label: {
                        HStack {
                            Text("Deleted (\(hiddenSales.count))")
                            Spacer()
                            Image(systemName: isHiddenSectionExpanded ? "chevron.up" : "chevron.down")
                                .font(.caption.weight(.bold))
                        }
                        .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .textCase(nil)
                }
            }

            // Individual sales
            Section {
                ForEach(filteredSales) { sale in
                    Button {
                        if isSelectMode {
                            guard let id = sale.id else { return }
                            if selectedSaleIds.contains(id) {
                                selectedSaleIds.remove(id)
                            } else {
                                selectedSaleIds.insert(id)
                            }
                        } else {
                            selectedSale = sale
                        }
                    } label: {
                        HStack(spacing: 12) {
                            if isSelectMode {
                                let id = sale.id ?? ""
                                Image(systemName: selectedSaleIds.contains(id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedSaleIds.contains(id) ? Color.accentColor : Color.secondary)
                                    .font(.title3)
                            }
                            SaleRow(sale: sale)
                        }
                    }
                    .foregroundStyle(.primary)
                    .swipeActions(edge: .trailing) {
                        if !isSelectMode {
                            Button {
                                deleteSale(sale)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(.red)
                        }
                    }
                }
            } header: {
                HStack {
                    Text("\(filteredSales.count) sale\(filteredSales.count == 1 ? "" : "s")")
                    Spacer()
                    Button(isSelectMode ? "Cancel" : "Select") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isSelectMode.toggle()
                            if !isSelectMode { selectedSaleIds.removeAll() }
                        }
                    }
                    .font(.subheadline.weight(.medium))
                }
                .textCase(nil)
            }
        }
        .listStyle(.plain)
        .refreshable { await syncSales() }
    }

    @ViewBuilder
    private var syncButton: some View {
        if isSyncing {
            ProgressView().scaleEffect(0.85)
        } else {
            Button {
                Task { await syncSales() }
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundStyle(secondsUntilNextSync > 0 ? .tertiary : .primary)
            }
            .simultaneousGesture(
                LongPressGesture().onEnded { _ in
                    Task { await syncSales(force: true) }
                }
            )
        }
    }

    private var emptySalesState: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("No sales yet").font(.title3.weight(.semibold))
            Text("Pull down or tap \u{21BA} to check eBay, Etsy and Mercari for new sales, or tap + to add a sale by hand.")
                .font(.subheadline).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func summaryCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.title2).foregroundStyle(color)
            Text(value).font(.title3.weight(.bold))
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func filterChip(label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? .white : .primary)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(selected ? Color.accentColor : Color(.tertiarySystemFill))
                .clipShape(Capsule())
        }
    }

    private func reload() async {
        isLoading = true
        async let fetchSales = SaleRepository.shared.fetchSales()
        async let fetchHidden = SaleRepository.shared.fetchHiddenSales()
        async let fetchSettings = IntegrationRepository.shared.loadSalesDashboardSettings()
        // De-duped defensively by id, keeping the first (server order) occurrence — a belt-
        // and-suspenders guard alongside the Undo-insert guard in deleteSale, in case some
        // other interleaving of a fire-and-forget write and a reload ever produces a repeat
        // (github issue #39).
        var seenIds = Set<String>()
        sales = ((try? await fetchSales) ?? []).filter { seenIds.insert($0.id ?? UUID().uuidString).inserted }
        hiddenSales = (try? await fetchHidden) ?? []
        mercariAutoImport = await fetchSettings
        isLoading = false
        await loadMercariInbox()
    }

    private func loadMercariInbox() async {
        guard let inbox = try? await MercariRefreshService.inbox() else { return }
        withAnimation { mercariInbox = inbox }
    }

    /// "N Mercari sales waiting for review" — floats above the list, board and empty state.
    private var mercariBanner: some View {
        let count = mercariInbox.pending.count
        return HStack(spacing: 12) {
            Text("**\(count) Mercari sale\(count == 1 ? "" : "s")** waiting for review")
                .font(.subheadline)
            Spacer()
            Button("Review") {
                refreshPlan = MercariRefreshPlan(inbox: mercariInbox)
                showRefreshReview = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .accessibilityIdentifier("mercariReviewBannerButton")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16).padding(.top, 4)
        .accessibilityIdentifier("mercariReviewBanner")
    }

    private func syncSales(force: Bool = false) async {
        if !force && secondsUntilNextSync > 0 {
            let m = secondsUntilNextSync / 60
            let s = secondsUntilNextSync % 60
            showToast("Try again in \(m > 0 ? "\(m)m \(s)s" : "\(s)s")")
            return
        }
        isSyncing = true
        let taskId = UUID()
        salesSyncTaskId = taskId
        AppTaskQueue.shared.begin(id: taskId, label: "Syncing sales")
        if !force { lastSyncTimestamp = Date().timeIntervalSince1970 }

        // Collect result messages and show exactly ONE, only after the "Syncing sales"
        // pill is gone — toasting mid-sync stacked two competing status bars.
        let apiToast = await syncAPIPlatforms(force: force)
        let fullRescan = fullRescanRequested
        let webToast = await syncWebPlatforms(fullRescan: fullRescan)
        if fullRescan { fullRescanRequested = false }

        AppTaskQueue.shared.complete(id: taskId)
        isSyncing = false

        if let webToast {
            showToast(webToast.message, actionLabel: webToast.actionLabel ?? "Undo",
                      duration: webToast.action != nil ? 8_000_000_000 : nil,
                      action: webToast.action)
        } else if let apiToast {
            showToast(apiToast)
        }
    }

    // Calls the Cloud Function which runs eBay → Etsy in sequence.
    // Returns a toast string, or nil on rate-limit (toast handled inside).
    private func syncAPIPlatforms(force: Bool) async -> String? {
        do {
            let result = try await Functions.functions()
                .httpsCallable("syncSales")
                .call(force ? ["force": true] : [:])
            let dict = result.data as? [String: Any] ?? [:]
            if dict["rateLimited"] as? Bool == true {
                return "Try again in a few minutes"
            }
            let newSales = dict["newSales"] as? Int ?? 0
            await reload()
            if dict["ebayError"] as? String == "reconnect_required" {
                return "Reconnect eBay in Settings to enable sale sync"
            }
            return newSales > 0
                ? "\(newSales) new sale\(newSales == 1 ? "" : "s") recorded"
                : "Already up to date"
        } catch {
            if !force { lastSyncTimestamp = 0 }
            return "Sync failed: \(error.localizedDescription)"
        }
    }

    // Iterates web-autofill platform managers in order.
    // Add new platforms here as: await nextPlatformSyncManager.sync(sales: sales)
    // Returns the result message to toast AFTER the sync pill clears (never toasts itself).
    /// One-shot flag for `withTimeout` (whichever of work / timer finishes first resumes).
    @MainActor private final class ResumeOnce { var done = false }

    /// Longest one Mercari sale's order / tracking / item pages may take (normally 15-60 s).
    static let saleReadTimeout: Double = 75

    /// `work`'s result, or nil once `seconds` pass. The work is not cancelled (a WebKit
    /// call can't be); the caller just stops waiting for it.
    @MainActor
    static func withTimeout<T>(_ seconds: Double, _ work: @escaping @MainActor () async -> T?) async -> T? {
        let once = ResumeOnce()
        return await withCheckedContinuation { (cont: CheckedContinuation<T?, Never>) in
            Task { @MainActor in
                let value = await work()
                if !once.done { once.done = true; cont.resume(returning: value) }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                if !once.done { once.done = true; cont.resume(returning: nil) }
            }
        }
    }

    private func syncWebPlatforms(fullRescan: Bool = false) async -> (message: String, actionLabel: String?, action: (() -> Void)?)? { // swiftlint:disable:this large_tuple
        // Include deleted (hidden) sales so restored+deleted items never resurface on sync,
        // and everything already waiting in (or hidden from) review: the scan stops at them.
        var known = Set((sales + hiddenSales).compactMap { $0.platform == "mercari" ? $0.platformOrderId : nil })
        known.formUnion(mercariInbox.knownIds)
        // Refresh reads "in progress" then "complete", newest first, and stops at the first
        // sale already seen in each list. Nothing below the stop is ever lost: rows that
        // were not imported wait in the server inbox. "Rescan all Mercari sales" (Settings ›
        // Mercari) reads both lists to the end once.
        var found: [MercariFoundSaleItem] = []
        var seenIds = Set<String>()
        var reports: [[String: Any]] = []
        let taskId = salesSyncTaskId
        for tab in MercariSaleTab.allCases {
            AppTaskQueue.shared.update(id: taskId, detail: tab == .inProgress ? "Checking Mercari · In progress" : "Checking Mercari · Completed")
            let tabItems = await mercariSaleSyncManager.scanForNewSales(
                knownOrderIds: known,
                stopBeforeDate: nil,
                tab: tab,
                stopAtKnown: !fullRescan
            )
            for item in tabItems where seenIds.insert(item.id).inserted { found.append(item) }
            if let report = mercariSaleSyncManager.lastScanReport { reports.append(report) }
        }
        // Best-effort record of what the scan saw (one doc, overwritten each Refresh).
        if let uid = Auth.auth().currentUser?.uid {
            try? await Firestore.firestore().collection("users").document(uid)
                .collection("sellingSettings").document("mercariLastScan")
                .setData(["at": Timestamp(date: Date()), "fullRescan": fullRescan,
                          "knownIds": known.count, "needsLogin": mercariSaleSyncManager.needsLogin,
                          "tabs": reports])
        }
        var result: (message: String, actionLabel: String?, action: (() -> Void)?)? = nil
        if !found.isEmpty {
            // Enrich (take-home, real sold date, item-page price: github issue #38), then the
            // server records the id-linked complete rows and parks the rest for review.
            // Park every found row in review first (no auto-record), straight from the scan.
            // The per-sale reading below takes 15-60 s a sale; if it hangs or the app is
            // closed, the sales are already waiting instead of lost (2026-11-29: 10 sales
            // were found twice and never reached the server). The enriched pass below
            // merges into these rows and auto-records the linked ones.
            let quick = found.map { item -> MercariRefreshRow in
                var row = MercariRefreshRow(id: item.id, title: item.name ?? "", price: item.price)
                row.takeHome = item.takeHome
                row.soldAt = item.soldAt
                row.thumbnailUrl = item.thumbnailUrl
                return row
            }
            if let parked = try? await MercariRefreshService.review(quick, recordLinked: false) {
                withAnimation { mercariInbox = parked.inbox }
            }
            var scraped: [MercariRefreshRow] = []
            for (index, item) in found.enumerated() {
                AppTaskQueue.shared.update(
                    id: taskId,
                    detail: "Reading Mercari sale \(index + 1) of \(found.count)",
                    progress: Double(index) / Double(found.count)
                )
                // A stuck order page must not block the rest: give up on this one's extras.
                let manager = mercariSaleSyncManager
                let enrichment = await Self.withTimeout(Self.saleReadTimeout) {
                    await manager.loadSaleData(itemId: item.id, fetchPhoto: true)
                }
                var row = MercariRefreshRow(id: item.id, title: item.name ?? "", price: enrichment?.price ?? item.price)
                row.takeHome = enrichment?.takeHome ?? item.takeHome
                row.soldAt = enrichment?.soldAt ?? item.soldAt
                row.thumbnailUrl = enrichment?.thumbnailUrl ?? item.thumbnailUrl
                row.trackingNumber = enrichment?.trackingNumber
                scraped.append(row)
            }
            AppTaskQueue.shared.update(id: taskId, detail: "Saving \(found.count) Mercari sale\(found.count == 1 ? "" : "s")", progress: 1)
            do {
                let outcome = try await MercariRefreshService.review(scraped, recordLinked: mercariAutoImport)
                withAnimation { mercariInbox = outcome.inbox }
                let auto = outcome.autoRecordedIds
                let waiting = outcome.inbox.pending.count
                if !auto.isEmpty {
                    var message = "\(auto.count) Mercari sale\(auto.count == 1 ? "" : "s") recorded"
                    if waiting > 0 { message += " · \(waiting) to review" }
                    result = (message, "Undo", {
                        Task {
                            do {
                                let inbox = try await MercariRefreshService.undoAutoImport(ids: auto)
                                withAnimation { mercariInbox = inbox }
                                await reload()
                                showToast("Moved back to review")
                            } catch {
                                showToast("Undo failed: \(error.localizedDescription)")
                            }
                        }
                    })
                } else if waiting > 0 {
                    result = ("\(waiting) Mercari sale\(waiting == 1 ? "" : "s") waiting for review", nil, nil)
                }
            } catch {
                result = ("Could not check Mercari sales: \(error.localizedDescription)", nil, nil)
            }
        }
        await mercariSaleSyncManager.sync(sales: sales)
        // Future: await facebookSaleSyncManager.scanForNewSales(...) / .sync(...)
        await reload()
        return result
    }

    private func purgeSale(_ sale: Sale) async {
        guard let id = sale.id else { return }
        withAnimation { hiddenSales.removeAll { $0.id == id } }
        try? await SaleRepository.shared.permanentlyDeleteSale(id: id)
        saleToPurge = nil
        await reload()
    }

    private func bulkHide() async {
        let ids = selectedSaleIds
        for id in ids {
            try? await SaleRepository.shared.hideSale(id: id)
        }
        selectedSaleIds.removeAll()
        isSelectMode = false
        await reload()
    }

    private func showToast(
        _ message: String,
        actionLabel: String = "Undo",
        duration: UInt64? = nil,
        action: (() -> Void)? = nil
    ) {
        withAnimation(.easeInOut) {
            syncToast = message
            toastAction = action
            toastActionLabel = actionLabel
        }
        let effectiveDuration = duration ?? (action != nil ? 5_000_000_000 : 3_000_000_000)
        Task {
            try? await Task.sleep(nanoseconds: effectiveDuration)
            withAnimation(.easeInOut) {
                if syncToast == message {
                    syncToast = nil
                    toastAction = nil
                }
            }
        }
    }

    private func deleteSale(_ sale: Sale) {
        guard let id = sale.id else { return }
        withAnimation { sales.removeAll { $0.id == id } }
        Task {
            try? await SaleRepository.shared.hideSale(id: id)
        }
        showToast("Sale deleted") {
            // If a pull-to-refresh landed between the delete and this Undo tap, the fire-and-
            // forget hideSale write may not have reached the server yet, so reload()'s fetch
            // could have already repopulated this sale — inserting again would duplicate the
            // row (github issue #39). Only insert if it isn't already present.
            withAnimation {
                if !sales.contains(where: { $0.id == id }) {
                    sales.insert(sale, at: 0)
                }
            }
            Task {
                try? await SaleRepository.shared.restoreSale(id: id)
                await reload()
            }
        }
    }
}

// MARK: - Sale Row

private struct SaleRow: View {
    let sale: Sale

    var body: some View {
        HStack(spacing: 12) {
            // Cover photo or placeholder. thumbnailUrl (a platform CDN URL) is preferred
            // over coverPhotoPath (a Firebase Storage path) — it loads directly with no
            // Storage bandwidth/read cost, and is already sized as a thumbnail.
            Group {
                if let urlStr = sale.thumbnailUrl, let url = URL(string: urlStr) {
                    AsyncExternalImage(url: url, referer: sale.platform == "mercari" ? "https://www.mercari.com" : nil)
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else if let path = sale.coverPhotoPath {
                    AsyncFirebaseImage(path: path)
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(.systemGray5))
                        .frame(width: 52, height: 52)
                        .overlay(
                            Image(systemName: "tag")
                                .foregroundStyle(.secondary)
                        )
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(sale.listingTitle ?? "Untitled").font(.subheadline.weight(.medium)).lineLimit(1)
                HStack(spacing: 6) {
                    platformBadge(sale.platform)
                    Text(sale.soldAt.dateValue().formatted(.dateTime.month(.abbreviated).day().year()))
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let addr = sale.buyerAddress?.oneLiner, !addr.isEmpty {
                    Text(addr).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(String(format: "$%.2f", sale.priceSoldFor))
                    .font(.subheadline.weight(.semibold))
                if let take = sale.takeHome {
                    Text(String(format: "≈$%.2f", take))
                        .font(.caption).foregroundStyle(.green)
                }
                statusBadge(sale.status)
            }
        }
        .padding(.vertical, 4)
    }

    private func platformBadge(_ platform: String) -> some View {
        Text(Sale.platformDisplayName(platform))
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(platformColor(platform))
            .clipShape(Capsule())
    }

    private func platformColor(_ platform: String) -> Color {
        switch platform {
        case "ebay":    return .blue
        case "mercari": return Color(red: 1, green: 0.3, blue: 0.3)
        case "etsy":    return Color(red: 0.95, green: 0.4, blue: 0.0)
        default:        return .gray
        }
    }

    private func statusBadge(_ status: SaleStatus) -> some View {
        let (label, color): (String, Color) = switch status {
        case .pending:          ("Pending", .orange)
        case .shipped:          ("Shipped", .blue)
        case .delivered:        ("Delivered", .cyan)
        case .complete:         ("Complete", .green)
        case .cancelled:        ("Cancelled", .red)
        case .returned:         ("Returned", .purple)
        case .other(let raw):   (raw.capitalized, .gray) // a custom stage-board bucket
        }
        return Text(label)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
    }
}

// MARK: - Sale Detail / Edit Sheet

struct SaleDetailSheet: View {
    let sale: Sale
    /// Live from the caller (SalesDashboardView's shared observeSaleStages
    /// listener) rather than fetched here, so a bucket rename/add/delete in
    /// Settings shows up immediately even while this sheet is already open.
    let stages: [SaleStage]
    var onUpdated: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var trackingNumber: String
    @State private var carrier: String
    @State private var statusKey: String
    @State private var priceString: String
    @State private var takeHomeString: String
    @State private var soldAt: Date
    @State private var addressText: String
    @State private var isSaving = false

    private var stageOptions: [SaleStage] { SaleStages.including(statusKey, in: stages) }

    init(sale: Sale, stages: [SaleStage] = SaleStages.builtIn, onUpdated: @escaping () -> Void) {
        self.sale = sale
        self.stages = stages
        self.onUpdated = onUpdated
        _trackingNumber = State(initialValue: sale.trackingNumber ?? "")
        _carrier = State(initialValue: sale.carrier ?? "USPS")
        _statusKey = State(initialValue: sale.status.rawValue)
        _soldAt = State(initialValue: sale.soldAt.dateValue())
        _priceString = State(initialValue: String(format: "%.2f", sale.priceSoldFor))
        _addressText = State(initialValue: sale.buyerAddress?.multiLine ?? "")
        if let take = sale.takeHome {
            _takeHomeString = State(initialValue: String(format: "%.2f", take))
        } else {
            _takeHomeString = State(initialValue: "")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Listing") {
                    LabeledContent("Title", value: sale.listingTitle ?? "—")
                    LabeledContent("Platform", value: Sale.platformDisplayName(sale.platform))
                    HStack {
                        Text("Item price")
                        Spacer()
                        TextField("Amount", text: $priceString)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    if let shipping = sale.shippingRevenue {
                        LabeledContent("Shipping charged", value: String(format: "$%.2f", shipping))
                    }
                    if let labelCost = sale.shippingLabelCost {
                        LabeledContent("Shipping label", value: String(format: "-$%.2f", labelCost))
                    }
                    HStack {
                        Text("Take-home")
                        Spacer()
                        TextField("Amount", text: $takeHomeString)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    DatePicker("Date sold", selection: $soldAt, displayedComponents: .date)
                    if let orderId = sale.platformOrderId {
                        LabeledContent("Order ID", value: orderId)
                    }
                }

                Section {
                    TextField("Paste recipient address (optional)", text: $addressText, axis: .vertical)
                        .font(.subheadline)
                        .lineLimit(2...6)
                    if !addressText.isEmpty {
                        Button {
                            UIPasteboard.general.string = addressText
                        } label: { Label("Copy", systemImage: "doc.on.doc") }
                            .font(.caption)
                    }
                } header: {
                    Text("Buyer address")
                } footer: {
                    Text("Mercari doesn't expose a shipping label with the address on it — paste it here if the buyer shared it.")
                }

                Section("Shipping") {
                    Picker("Carrier", selection: $carrier) {
                        ForEach(["USPS", "UPS", "FedEx", "Other"], id: \.self) { Text($0) }
                    }
                    HStack {
                        TextField("Tracking number", text: $trackingNumber)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !trackingNumber.isEmpty {
                            Button {
                                UIPasteboard.general.string = trackingNumber
                            } label: { Image(systemName: "doc.on.doc").foregroundStyle(.secondary) }
                        }
                    }
                    Picker("Status", selection: $statusKey) {
                        ForEach(stageOptions) { stage in
                            Text(stage.label).tag(stage.key)
                        }
                    }
                }
            }
            .navigationTitle("Sale Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") {
                            Task { await save() }
                        }
                    }
                }
            }
        }
    }

    private func save() async {
        guard let id = sale.id else { return }
        isSaving = true
        var data: [String: Any] = [:]
        // Entering a tracking number while still "pending" implies it shipped —
        // same auto-bump as before, just resolved before deciding what status
        // (if any) actually needs writing below.
        var finalStatusKey = statusKey

        if !Calendar.current.isDate(soldAt, inSameDayAs: sale.soldAt.dateValue()) {
            data["soldAt"] = Timestamp(date: soldAt)
        }

        let cleanedTh = takeHomeString.replacingOccurrences(of: "$", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let th = Double(cleanedTh) {
            data["takeHome"] = th
        }

        let cleanedPrice = priceString.replacingOccurrences(of: "$", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let price = Double(cleanedPrice), price != sale.priceSoldFor {
            data["priceSoldFor"] = price
        }

        let trimmedAddress = addressText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedAddress != (sale.buyerAddress?.multiLine ?? "") {
            // Dot-path update targets just the line1 field, preserving any structured
            // name/city/state/zip already synced from eBay/Etsy instead of clobbering them.
            data["buyerAddress.line1"] = trimmedAddress.isEmpty ? FieldValue.delete() : trimmedAddress
        }

        if !trackingNumber.isEmpty {
            data["trackingNumber"] = trackingNumber
            data["carrier"] = carrier
            if statusKey == SaleStatus.pending.rawValue {
                finalStatusKey = SaleStatus.shipped.rawValue
                data["shippedAt"] = Timestamp(date: Date())
            }
        }

        try? await SaleRepository.shared.updateSale(id: id, data: data)
        // Status specifically goes through updateSaleStatus (not updateData
        // above) — see SaleRepository.updateSaleStatus for why.
        if finalStatusKey != sale.status.rawValue {
            try? await SaleRepository.shared.updateSaleStatus(id: id, status: finalStatusKey)
        }
        onUpdated()
        dismiss()
        isSaving = false
    }
}

// MARK: - Mercari Profile Import Sheet

struct MercariFoundSaleItem: Identifiable {
    let id: String
    var name: String?
    var price: Double?
    var thumbnailUrl: String?
    var takeHome: Double?
    var soldAt: Date?
    var statusText: String?   // raw Mercari transaction status, e.g. "Awaiting rating from buyer" (display only; SaleStatus mapping is issue #18)
    var enrichFailed: Bool = false
}

// MARK: - Async external image loader with optional Referer header

private struct AsyncExternalImage: View {
    let url: URL
    var referer: String?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let img = image {
                Image(uiImage: img).resizable()
            } else {
                Color(.systemGray5)
            }
        }
        .task(id: url) {
            guard image == nil else { return }
            var req = URLRequest(url: url)
            if let ref = referer { req.setValue(ref, forHTTPHeaderField: "Referer") }
            if let (data, _) = try? await URLSession.shared.data(for: req) {
                image = UIImage(data: data)
            }
        }
    }
}

// MARK: - Mercari login sheet (shown when sync detects a login redirect)

// Not private: also presented by AddSaleSheet when its sync scan hits a login redirect.
struct MercariSyncLoginSheet: View {
    let webView: WKWebView
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            MercariSheetWebView(webView: webView)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Log in to Mercari")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { onDone() }
                    }
                }
        }
    }
}

// MARK: - Async Firebase image loader (thin wrapper for storage paths)

private struct AsyncFirebaseImage: View {
    let path: String
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let img = image {
                Image(uiImage: img).resizable()
            } else {
                Color(.systemGray5)
            }
        }
        .task {
            guard image == nil else { return }
            if let data = try? await StorageService.shared.downloadImageData(path: path, maxSize: 2 * 1024 * 1024) {
                image = UIImage(data: data)
            }
        }
    }
}


