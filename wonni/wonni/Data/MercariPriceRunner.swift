//
//  MercariPriceRunner.swift
//  wonni
//
//  Auto-lower price on Mercari. Mercari has no API, so the server queues each new price on
//  products/{id}.mercariPrice and this applies them when the app is open: it loads the
//  listing's edit page in a hidden web view with the seller's own Mercari sign-in, changes
//  only the price, saves, and reports it (`mercariListingState` priceUpdated), which takes
//  it off the queue. A failure waits `retryDelay` before the next automatic try; tapping
//  the red task row shows the page so the seller can finish it (or sign in).
//

import FirebaseAuth
import FirebaseFirestore
import SwiftUI
import WebKit

struct MercariPriceJob: Equatable {
    let productId: String
    let title: String
    let mercariId: String
    let price: Double
    let smartPricing: Bool?

    /// The queued prices on one product.
    static func jobs(productId: String, product: [String: Any]) -> [MercariPriceJob] {
        let items = (product["mercariPrice"] as? [String: Any])?["items"] as? [[String: Any]] ?? []
        return items.compactMap { item in
            guard let mercariId = item["mercariId"] as? String,
                  mercariId.range(of: "^m[0-9]+$", options: .regularExpression) != nil, // goes into the page address
                  let price = (item["price"] as? NSNumber)?.doubleValue, price > 0 else { return nil }
            return MercariPriceJob(productId: productId, title: product["title"] as? String ?? "Untitled",
                                   mercariId: mercariId, price: price, smartPricing: product["mercariSmartPricing"] as? Bool)
        }
    }
}

@MainActor
final class MercariPriceRunner: ObservableObject {
    static let shared = MercariPriceRunner()
    private init() {}

    struct Failure: Identifiable {
        let id = UUID()
        let job: MercariPriceJob
        let reason: String
        let webView: WKWebView
    }

    /// MainView shows this page while it is set.
    @Published var shownFailure: Failure?

    private static let retryKey = "mercariPriceRetryAfter"
    private static let retryDelay: TimeInterval = 6 * 3600
    private var isRunning = false
    private var failureTaskId: UUID?

    /// App active: apply whatever is queued. Waits its turn behind other Mercari work.
    func checkQueue() async {
        guard !isRunning, shownFailure == nil, let uid = Auth.auth().currentUser?.uid,
              Date().timeIntervalSince1970 >= UserDefaults.standard.double(forKey: Self.retryKey),
              !SoldOutRunner.shared.isRunning, !UploadManager.shared.hasLiveCrossPostWork else { return }
        isRunning = true
        defer { isRunning = false }
        guard let snapshot = try? await Firestore.firestore().collection("products")
            .whereField("userId", isEqualTo: uid)
            .whereField("mercariPrice.pending", isEqualTo: true)
            .getDocuments() else { return }
        let jobs = snapshot.documents.flatMap { MercariPriceJob.jobs(productId: $0.documentID, product: $0.data()) }
        guard !jobs.isEmpty else { return }
        await run(jobs)
    }

    private func run(_ jobs: [MercariPriceJob]) async {
        if let failureTaskId { AppTaskQueue.shared.dismiss(id: failureTaskId) }
        let taskId = UUID()
        AppTaskQueue.shared.begin(id: taskId, label: "Updating Mercari prices", platform: "mercari")
        var failures: [Failure] = []
        for (index, job) in jobs.enumerated() {
            // Posting or selling out started meanwhile: the rest stays queued.
            if SoldOutRunner.shared.isRunning || UploadManager.shared.hasLiveCrossPostWork { break }
            AppTaskQueue.shared.update(id: taskId, label: "Updating Mercari prices · \(index + 1) of \(jobs.count)",
                                       detail: job.title, progress: Double(index) / Double(jobs.count))
            let editor = MercariAutoEditState(priceOnly: job.price, mercariItemId: job.mercariId, smartPricing: job.smartPricing)
            // In the window, behind the app: WebKit slows down scripts in a detached page.
            let page = editor.webView
            if let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first {
                page.frame = window.bounds
                page.accessibilityElementsHidden = true
                window.insertSubview(page, at: 0)
            }
            let result = await editor.run()
            page.removeFromSuperview()
            page.accessibilityElementsHidden = false
            if case .success = result {
                try? await ProductRepository.shared.setMercariState(
                    productId: job.productId, .priceUpdated, mercariId: job.mercariId, price: job.price)
                if editor.smartPricingLeftOn {
                    try? await ProductRepository.shared.setMercariState(productId: job.productId, .smartPricing, smartPricingLeftOn: true)
                }
            } else {
                var reason = "Mercari didn't finish"
                if case .manualFallback(let text) = result { reason = text }
                failures.append(Failure(job: job, reason: reason, webView: editor.webView))
                // Every other listing would stop at the same sign-in page.
                if reason == MercariAutoEditState.signInReason { break }
            }
        }
        guard let first = failures.first else {
            AppTaskQueue.shared.complete(id: taskId)
            return
        }
        UserDefaults.standard.set(Date().timeIntervalSince1970 + Self.retryDelay, forKey: Self.retryKey)
        failureTaskId = taskId
        AppTaskQueue.shared.update(
            id: taskId,
            label: failures.count == 1 ? "Mercari price not updated" : "\(failures.count) Mercari prices not updated",
            detail: "\(first.reason). Tap to open.", progress: 1, isError: true,
            onTap: { [weak self] in
                AppTaskQueue.shared.dismiss(id: taskId)
                self?.shownFailure = first
            }
        )
    }

    /// The page was closed: whatever the seller did there, try the queue again now. A price
    /// they already set by hand is recognised and just taken off it.
    func failureClosed() {
        shownFailure = nil
        UserDefaults.standard.removeObject(forKey: Self.retryKey)
        Task { await checkQueue() }
    }
}

struct MercariPriceFailureSheet: View {
    let failure: MercariPriceRunner.Failure
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text("\(failure.reason). New price for \(failure.job.title): \(AutoLowerText.money(failure.job.price))")
                    .font(.footnote)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                MercariSheetWebView(webView: failure.webView)
            }
            .navigationTitle("Update Mercari Price")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }
}
