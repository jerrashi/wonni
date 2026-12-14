//
//  PostToSection.swift
//  wonni
//
//  The one "Post to" block (rules in Data/PostToPlan.swift, mock
//  https://claude.ai/artifact/RWG2rejvxo7fL2fo4nU1Wh v2). Rows only — the host wraps
//  it in a Form Section, so it can sit in Edit Listing, the Publish step or the
//  Cross-Post sheet.
//   - A platform in `platformsListed` (only passed after a listing is posted, never in
//     the selling flow's Publish step) shows a status chip and a trash can.
//   - Every other platform shows a toggle bound to `selected`.
//   - Mercari ids (when `mercariIds` is set): one row per size, or one row for a listing
//     without sizes. "+" when blank opens a paste field; an id has edit and unlink.
//   - "Connect more platforms" ends the list.
//

import SwiftUI

struct PostToChip: Equatable {
    /// live = green; partial = yellow (some sizes posted, not all); busy / warning = orange.
    enum Tint: Equatable { case live, partial, busy, warning }
    let text: String
    let tint: Tint
}

/// What the Mercari ID rows need from the host (Edit Listing only).
struct PostToMercariIds {
    /// Per-size rows; empty = a listing without sizes (one id, `listingId`).
    var sizes: [PostToSizeRow]
    var listingId: String?
    /// Links (non-empty input) or unlinks (nil) a size's id (`variantId` nil = the
    /// listing's own). Returns an error to show, or nil when it saved.
    var save: (_ variantId: String?, _ input: String?) async -> String?
}

struct PostToSection: View {
    /// Platforms to show, in order.
    let platforms: [String]
    let platformsListed: Set<String>
    @Binding var selected: Set<String>
    var chip: (String) -> PostToChip? = { _ in PostToChip(text: "Live", tint: .live) }
    /// Tapping a chip (e.g. Disconnected → reconnect, Live → open the listing).
    var onChipTap: ((String) -> Void)?
    /// Asked before a toggle turns on; false keeps it off (the host shows a setup sheet).
    var canTurnOn: (String) -> Bool = { _ in true }
    var onRemove: ((String) -> Void)?
    var mercariIds: PostToMercariIds?
    /// Extra rows shown right under Mercari's id rows (Edit Listing: Smart Pricing).
    var mercariDetail: AnyView?
    var onConnectMore: (() -> Void)?

    @State private var showUnpostedMercariIds = false
    @State private var editingKey: String?
    @State private var draft = ""
    @State private var error: String?
    @State private var isSaving = false
    @State private var unlinkKey: String?

    private static let listingKey = "__listing__"

    var body: some View {
        ForEach(platforms, id: \.self) { platform in
            platformRow(platform)
            if platform == "mercari", let ids = mercariIds,
               platformsListed.contains("mercari") || showUnpostedMercariIds {
                mercariIdRows(ids)
            }
            if platform == "mercari", let mercariDetail {
                mercariDetail
            }
        }
        if let onConnectMore {
            Button(action: onConnectMore) {
                Label("Connect more platforms", systemImage: "plus")
            }
            .accessibilityIdentifier("postToConnectMore")
        }
    }

    // MARK: Platform rows

    @ViewBuilder private func platformRow(_ platform: String) -> some View {
        HStack(spacing: 10) {
            Text(PostToPlan.displayName(platform))
            Spacer(minLength: 8)
            if platformsListed.contains(platform) {
                if let chip = chip(platform) {
                    Button { onChipTap?(platform) } label: { chipView(chip) }
                        .buttonStyle(.plain)
                        .disabled(onChipTap == nil)
                }
                if let onRemove {
                    Button { onRemove(platform) } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                            .frame(width: 32, height: 32)
                            .background(Color(.tertiarySystemFill), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove from \(PostToPlan.displayName(platform))")
                    .accessibilityIdentifier("postToRemove_\(platform)")
                }
            } else {
                if platform == "mercari", mercariIds != nil, !showUnpostedMercariIds {
                    circleButton("plus", label: "Link a Mercari ID") { showUnpostedMercariIds = true }
                }
                Toggle(PostToPlan.displayName(platform), isOn: Binding(
                    get: { selected.contains(platform) },
                    set: { isOn in
                        if !isOn { selected.remove(platform) } else if canTurnOn(platform) { selected.insert(platform) }
                    }
                ))
                .labelsHidden()
                .accessibilityIdentifier("postToToggle_\(platform)")
            }
        }
    }

    private func chipView(_ chip: PostToChip) -> some View {
        let color: Color = switch chip.tint {
        case .live: .green
        case .partial: .yellow
        case .busy: .orange
        case .warning: .orange
        }
        return TagLabel(text: chip.text, tint: color, size: .regular)
    }

    private func circleButton(_ systemImage: String, label: String, tint: Color = .accentColor,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Color(.tertiarySystemFill), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Mercari ids

    @ViewBuilder private func mercariIdRows(_ ids: PostToMercariIds) -> some View {
        if ids.sizes.isEmpty {
            idRow(key: Self.listingKey, label: nil, mercariId: ids.listingId, ids: ids)
        } else {
            ForEach(ids.sizes) { size in
                idRow(key: size.variantId, label: size.label, mercariId: size.mercariId, ids: ids)
            }
        }
        if let error {
            Text(error).font(.caption).foregroundStyle(.red).padding(.leading, 16)
        }
    }

    @ViewBuilder private func idRow(key: String, label: String?, mercariId: String?, ids: PostToMercariIds) -> some View {
        HStack(spacing: 8) {
            if let label {
                Text(label).font(.subheadline).frame(minWidth: 28, alignment: .leading)
            }
            if editingKey == key {
                TextField("Paste ID or link", text: $draft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .font(.subheadline)
                    .accessibilityIdentifier("postToMercariIdField")
                // The field's edit menu only offers AutoFill on device (2026-11-28), and
                // Mercari's Copy Link puts a URL on the clipboard: accept both.
                PasteButton(supportedContentTypes: [.url, .plainText]) { providers in
                    Task { @MainActor in
                        guard let text = await Self.pastedText(providers) else { return }
                        draft = text
                        await save(key: key, input: text, ids: ids)
                    }
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.circle)
                if isSaving {
                    ProgressView()
                } else {
                    Button("Save") { Task { await save(key: key, input: draft, ids: ids) } }
                        .font(.subheadline.weight(.semibold))
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                        .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } else if let mercariId {
                Text(mercariId).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                circleButton("pencil", label: "Edit Mercari ID") { startEditing(key, current: mercariId) }
                circleButton("minus", label: "Unlink Mercari ID", tint: .red) { unlinkKey = key }
            } else {
                // Blank on purpose: unposted sizes stand out at a glance (user, 2026-11-30).
                Text("—").font(.subheadline).foregroundStyle(.tertiary)
                    .accessibilityLabel("Not on Mercari")
                Spacer()
                circleButton("plus", label: "Add Mercari ID") { startEditing(key, current: "") }
            }
        }
        .padding(.leading, 16)
        .confirmationDialog("Unlink this Mercari ID?", isPresented: Binding(
            get: { unlinkKey == key }, set: { if !$0 { unlinkKey = nil } }
        ), titleVisibility: .visible) {
            Button("Unlink", role: .destructive) { Task { await save(key: key, input: nil, ids: ids) } }
        } message: {
            Text("Stays on Mercari, just not tracked here.")
        }
    }

    private func startEditing(_ key: String, current: String) {
        error = nil
        draft = current
        editingKey = key
    }

    private func save(key: String, input: String?, ids: PostToMercariIds) async {
        isSaving = true
        defer { isSaving = false }
        let variantId = key == Self.listingKey ? nil : key
        if let message = await ids.save(variantId, input) {
            error = message
            return
        }
        error = nil
        editingKey = nil
        draft = ""
    }

    /// First URL or text among pasted items.
    static func pastedText(_ providers: [NSItemProvider]) async -> String? {
        for provider in providers {
            if provider.canLoadObject(ofClass: URL.self) {
                let url: URL? = await withCheckedContinuation { done in
                    _ = provider.loadObject(ofClass: URL.self) { value, _ in done.resume(returning: value) }
                }
                if let url { return url.absoluteString }
            }
            if provider.canLoadObject(ofClass: String.self) {
                let text: String? = await withCheckedContinuation { done in
                    _ = provider.loadObject(ofClass: String.self) { value, _ in done.resume(returning: value) }
                }
                if let text { return text }
            }
        }
        return nil
    }
}
