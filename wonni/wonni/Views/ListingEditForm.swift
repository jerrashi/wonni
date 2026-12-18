import SwiftUI

/// Draft or posted item: the only difference in the One Edit screen is what the host
/// adds around the form (Post to + Mark as sold out for a posted item) and a few
/// fields only a draft stores (Facebook defaults, Mercari Smart Pricing, which a posted
/// item changes from its Mercari row because that runs the Mercari edit flow).
enum ListingEditKind { case draft, posted }

/// The One Edit screen's form (mock: Wonni Mocks › Selling flow & drafts › One Edit
/// screen, 2026-12-10). Used by `DraftEditSheet` (drafts) and `EditListingSheet`
/// (posted items) so a field is added once. Short layout on top (photos, title, price,
/// paid, quantity, condition, description); everything else under More details.
/// The host owns loading and saving; this only edits `fields`.
struct ListingEditForm<Photos: View, Variations: View, Trailing: View>: View {
    @Binding var fields: DraftEditFields
    let kind: ListingEditKind
    /// False when quantity is edited per size (the variations row says so instead).
    var showsQuantity = true
    /// The account default, shown in the handling-time picker's "Default" option.
    let accountHandlingTimeDays: Int
    let onApplyTemplate: () -> Void
    @ViewBuilder var photos: () -> Photos
    /// False when `variations` draws nothing, so no empty section shows.
    var showsVariations = true
    /// Row(s) for the Variations section (its own section under More details); EmptyView when none apply.
    @ViewBuilder var variations: () -> Variations
    /// After the form (posted: Post to, Mark as sold out).
    @ViewBuilder var trailing: () -> Trailing

    @State private var showMore = false
    @AppStorage("mercariKeepSmartPricing") private var accountSmartPricing = false

    var body: some View {
        Form {
            photos()

            Section {
                TextField("Title", text: $fields.title, axis: .vertical)
                    .font(.body.weight(.medium))
                    .onChange(of: fields.title) { _, newTitle in
                        if newTitle.count > 140 { fields.title = String(newTitle.prefix(140)) }
                    }
                    .accessibilityIdentifier("editTitleField")
                TitleCharCountView(count: fields.title.count, showPlatformMessage: false)
                moneyRow("Price", text: $fields.priceText, id: "editPriceField")
                moneyRow("Paid", text: $fields.paidText, placeholder: "Optional", id: "draftEditPaidField")
                if showsQuantity {
                    // Typed AND stepped: 100 units is a number to type, not 99 taps.
                    HStack {
                        Text("Quantity")
                        TextField("1", text: $fields.quantityText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("draftEditQuantityField")
                        Stepper("", value: Binding(
                            get: { fields.quantity },
                            set: { fields.quantityText = String($0) }
                        ), in: 1...9999)
                        .labelsHidden()
                        .accessibilityIdentifier("draftEditQuantityStepper")
                    }
                }
            }

            Section("Condition") {
                ConditionChips(selection: $fields.condition)
            }

            Section("Description") {
                TextEditor(text: $fields.description)
                    .frame(minHeight: 80)
            }

            Section {
                Button {
                    withAnimation { showMore.toggle() }
                } label: {
                    HStack {
                        Text("More details")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .rotationEffect(.degrees(showMore ? 90 : 0))
                    }
                }
                .accessibilityIdentifier("editMoreDetailsButton")
            }

            if showMore { moreDetails }

            trailing()
        }
    }

    // MARK: More details

    @ViewBuilder private var moreDetails: some View {
        Section {
            textRow("Brand", text: optionalText(\.brand))
            textRow("Category", text: optionalText(\.category))
            TextField("Tags, e.g. photocard, kpop, sealed", text: $fields.tagsText)
            if !fields.visibleSuggestedTags.isEmpty {
                SuggestedTagsRow(
                    tags: fields.visibleSuggestedTags,
                    onKeep: { fields.keepSuggestedTag($0) },
                    onDrop: { fields.dropSuggestedTag($0) }
                )
            }
        }

        if showsVariations {
            Section("Variations") { variations() }
        }

        Section("Shipping") {
            Toggle("Buyer pays shipping", isOn: $fields.buyerPaysShipping)
            if !fields.buyerPaysShipping {
                moneyRow("Handling fee", text: $fields.handlingFee)
            }
            HStack {
                Text("Weight (lbs)")
                Spacer()
                TextField("0.0", text: $fields.weightText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
            }
            HStack(spacing: 8) {
                Text("Box (in)")
                Spacer()
                dimensionField("L", text: $fields.lengthText)
                Text("×").foregroundStyle(.secondary)
                dimensionField("W", text: $fields.widthText)
                Text("×").foregroundStyle(.secondary)
                dimensionField("H", text: $fields.heightText)
            }
            Picker("Handling time", selection: $fields.handlingTimeDays) {
                Text("Default (\(HandlingTimeOptions.label(for: accountHandlingTimeDays)))").tag(Int?.none)
                ForEach(handlingOptions, id: \.self) { days in
                    Text(HandlingTimeOptions.label(for: days)).tag(Int?.some(days))
                }
            }
            .pickerStyle(.menu)
            HStack {
                Text("Est. shipping days")
                Spacer()
                TextField("3", text: $fields.estimatedDays)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
            }
        }

        if kind == .draft {
            Section("Mercari") {
                Toggle("Smart Pricing", isOn: Binding(
                    get: { fields.mercariSmartPricing ?? accountSmartPricing },
                    set: { fields.mercariSmartPricing = $0 }
                ))
                .accessibilityIdentifier("draftEditSmartPricingToggle")
            }
            Section {
                Picker("Offer shipping", selection: $fields.facebookOfferShipping) {
                    Text("Default").tag(Bool?.none)
                    Text("On").tag(Bool?.some(true))
                    Text("Off").tag(Bool?.some(false))
                }
                Picker("Hide from friends", selection: $fields.facebookHideFromFriends) {
                    Text("Default").tag(Bool?.none)
                    Text("On").tag(Bool?.some(true))
                    Text("Off").tag(Bool?.some(false))
                }
            } header: {
                Text("Facebook Marketplace")
            }
        }

        Section("Note (hidden from buyer)") {
            TextField("e.g. stored in basement", text: $fields.personalNote)
        }

        Section {
            Button(action: onApplyTemplate) {
                Label("Apply a Template…", systemImage: "doc.on.doc")
            }
            .accessibilityIdentifier("draftEditTemplatesButton")
        }
    }

    // MARK: Rows

    /// Presets plus a stored value that isn't one of them, so it doesn't vanish.
    private var handlingOptions: [Int] {
        guard let days = fields.handlingTimeDays, !HandlingTimeOptions.days.contains(days) else { return HandlingTimeOptions.days }
        return (HandlingTimeOptions.days + [days]).sorted()
    }

    private func optionalText(_ key: WritableKeyPath<DraftEditFields, String?>) -> Binding<String> {
        Binding(get: { fields[keyPath: key] ?? "" }, set: { fields[keyPath: key] = $0 })
    }

    private func textRow(_ label: String, text: Binding<String>) -> some View {
        HStack {
            Text(label)
            TextField("Optional", text: text)
                .multilineTextAlignment(.trailing)
        }
    }

    private func moneyRow(_ label: String, text: Binding<String>, placeholder: String = "0.00", id: String? = nil) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text("$").foregroundStyle(.secondary)
            TextField(placeholder, text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 110)
                .accessibilityIdentifier(id ?? "")
        }
    }

    private func dimensionField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .frame(width: 44)
    }
}
