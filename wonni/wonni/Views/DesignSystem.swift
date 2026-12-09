import SwiftUI

// One place for the app's look. Screens use these values and components rather than
// literals, so changing a value here restyles every screen that uses it.
//
// The web dashboard has the same pieces: `web/src/index.css` tokens, `web/src/lib/platforms.js`
// and `web/src/components/ui/`. Keep platform names and colors identical on both.

// MARK: - Corner radius

enum Radius {
    /// Small chips, photo thumbnails in tight strips.
    static let small: CGFloat = 6
    /// Thumbnails, text fields, inline buttons.
    static let medium: CGFloat = 8
    /// Photo tiles, cards in grids.
    static let large: CGFloat = 10
    /// Grouped cards and sheets' inner panels.
    static let card: CGFloat = 12
}

// MARK: - Platforms

/// Display name, short name and brand color for a platform id ("ebay", "mercari", …).
/// The ids are the ones stored in Firestore (`crossPostStatus.<id>`, `sales/{id}.platform`).
enum PlatformBrand {
    static func name(_ id: String) -> String {
        switch id {
        case "wonni": return "Wonni"
        case "ebay": return "eBay"
        case "etsy": return "Etsy"
        case "mercari": return "Mercari"
        case "tiktok": return "TikTok Shop"
        case "facebook": return "Facebook Marketplace"
        case "poshmark": return "Poshmark"
        case "depop": return "Depop"
        case "manual": return "In Person"
        default: return id.capitalized
        }
    }

    /// For tight spaces: badges, task-row labels.
    static func shortName(_ id: String) -> String {
        switch id {
        case "tiktok": return "TikTok"
        case "facebook": return "FB"
        default: return name(id)
        }
    }

    /// Same values as `PLATFORMS` in web/src/lib/platforms.js.
    static func color(_ id: String) -> Color {
        switch id {
        case "ebay": return Color(red: 0x00 / 255, green: 0x64 / 255, blue: 0xD2 / 255)
        case "mercari": return Color(red: 0xE1 / 255, green: 0x1D / 255, blue: 0x48 / 255)
        case "etsy": return Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255)
        case "tiktok": return .primary
        case "facebook": return Color(red: 0x18 / 255, green: 0x77 / 255, blue: 0xF2 / 255)
        case "wonni": return Color(red: 0x8B / 255, green: 0x5C / 255, blue: 0xF6 / 255)
        default: return .gray
        }
    }
}

// MARK: - Tag

/// A small capsule label: a condition, a status, "Offer", "Qty 2", a platform.
/// `.tinted` = colored text on a light wash of the same color; `.filled` = white text
/// on the solid color; `.neutral` = secondary text on the system fill.
struct TagLabel: View {
    enum Style { case tinted, filled, neutral }
    enum Size { case small, regular }

    let text: String
    var systemImage: String?
    var tint: Color = .secondary
    var style: Style = .tinted
    var size: Size = .small

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text)
        }
        .font(size == .small ? .caption2.weight(.semibold) : .caption.weight(.semibold))
        .padding(.horizontal, size == .small ? 6 : 8)
        .padding(.vertical, size == .small ? 2 : 3)
        .foregroundStyle(foreground)
        .background(background, in: Capsule())
    }

    private var foreground: Color {
        switch style {
        case .tinted: tint
        case .filled: .white
        case .neutral: .secondary
        }
    }

    private var background: Color {
        switch style {
        case .tinted: tint.opacity(0.14)
        case .filled: tint
        case .neutral: Color(.tertiarySystemFill)
        }
    }
}

// MARK: - Condition chips

/// The one condition control (mock: Wonni Mocks › Row fields + remove background):
/// New · Like new · Good · Fair · For parts, scrolling sideways. Tapping the selected
/// chip clears it (nil = not set: AI picks it for a draft, "Unchanged" in bulk edit).
/// Used on Drafts rows, draft Edit, Edit Listing, bulk edit and templates.
struct ConditionChips: View {
    @Binding var selection: ItemCondition?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ItemCondition.choices, id: \.self) { choice in
                    let isOn = selection?.merged == choice
                    Button {
                        selection = isOn ? nil : choice
                    } label: {
                        Text(choice.chipLabel)
                            .font(.subheadline.weight(isOn ? .semibold : .regular))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(isOn ? Color.accentColor : Color(.tertiarySystemFill), in: Capsule())
                            .foregroundStyle(isOn ? Color.white : Color.primary)
                    }
                    // Borderless so each chip is its own target inside a Form / List row.
                    .buttonStyle(.borderless)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .accessibilityIdentifier("conditionChip-\(choice.rawValue)")
                }
            }
            .padding(.vertical, 1)
        }
        .accessibilityIdentifier("conditionChips")
    }
}

extension ConditionChips {
    /// For models that store the raw value (`Item.condition`, templates).
    init(raw: Binding<String?>) {
        self.init(selection: Binding(
            get: { raw.wrappedValue.flatMap(ItemCondition.init(rawValue:)) },
            set: { raw.wrappedValue = $0?.rawValue }
        ))
    }
}

// MARK: - Undo toast

/// "Photo removed · Undo" style toast floating over a screen. Swipe down or sideways
/// to dismiss early (`onDismiss`), tap the action to undo. The host decides when it shows.
struct UndoToast: View {
    let message: String
    var actionTitle: String = "Undo"
    var actionIdentifier = "undoToastButton"
    let onAction: () -> Void
    let onDismiss: () -> Void

    @State private var dragOffset: CGSize = .zero

    var body: some View {
        HStack(spacing: 14) {
            Text(message)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
            Button(actionTitle, action: onAction)
                .font(.subheadline.weight(.semibold))
                .accessibilityIdentifier(actionIdentifier)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
        .offset(dragOffset)
        // High priority so the swipe is ours even when a scrolling grid sits underneath.
        .highPriorityGesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    // Only follow the finger away from the content (down / sideways).
                    dragOffset = CGSize(width: value.translation.width, height: max(0, value.translation.height))
                }
                .onEnded { value in
                    if value.translation.height > 30 || abs(value.translation.width) > 60 {
                        onDismiss()
                    } else {
                        withAnimation(.spring(response: 0.3)) { dragOffset = .zero }
                    }
                }
        )
        .onDisappear { dragOffset = .zero }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        // No identifier on the container: SwiftUI would push it down onto the button and
        // hide the button's own identifier from the UI tests.
    }
}

// MARK: - Listing grid card

/// Square photo, price, title and condition: the feed tile on Home and Search.
struct ListingGridCard: View {
    let listing: UserListing

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let path = listing.coverPhotoPath {
                        StorageImage(path: path).scaledToFill()
                    } else {
                        Rectangle().fill(Color.secondary.opacity(0.12))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Radius.large, style: .continuous))

            if let price = listing.price {
                Text(String(format: "$%.0f", price))
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
            }

            Text(listing.customTitle ?? "Untitled")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            TagLabel(text: listing.condition.displayName, style: .neutral)
        }
    }
}
