import BestBlockCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(AppAppearance.storageKey, store: .appSettings) private var appearance = AppAppearance.dark

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Appearance") {
                #if os(macOS)
                // The Mac's segmented control sits on the label's baseline, low in the row, and
                // draws its own grey segments; this one is centred and drawn like the keys.
                HStack {
                    Text("Theme")
                    Spacer()
                    AppearancePicker(selection: $appearance)
                }
                #else
                Picker("Theme", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .tint(Keycap.magenta)
                #endif
            }

            Section {
                HStack {
                    RowLabel(title: "Safari Extensions", subtitle: extensionsSummary) {
                        IconBadge(symbol: "safari.fill", tint: .blue)
                    }
                    Spacer()
                    Button("Set Up…") { model.sheet = .setup }
                }
            } header: {
                Text("Safari")
            }

            Section {
                Toggle("Update filters automatically", isOn: $model.autoUpdate).toggleStyle(.switch).tint(Keycap.magenta)
                LabeledContent("Last updated") {
                    if let date = model.state.lastFilterUpdate {
                        Text(date, format: .relative(presentation: .named))
                    } else {
                        Text("Built-in filters")
                    }
                }
                LabeledContent {
                    if model.isUpdating {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Update Now") { Task { await model.updateFilters() } }
                    }
                } label: {
                    Text("Check for new filters")
                }
            } header: {
                Text("Filters")
            } footer: {
                Text("Checked once a day. Only lists that changed are downloaded, over an encrypted connection with no cookies or identifiers.")
            }

            Section("Rules") {
                ForEach(ContentBlocker.allCases) { blocker in
                    LabeledContent(blocker.displayName) {
                        Text(model.stats.rules(in: blocker).formatted()).monospacedDigit()
                    }
                }
                LabeledContent("Total") {
                    Text(model.stats.totalRules.formatted()).monospacedDigit().fontWeight(.semibold)
                }
            }

            Section {
                LabeledContent("Version", value: Bundle.main.versionString)
                Text("BestBlock is free software (GPL-3.0). It uses AdGuard's SafariConverterLib and filter lists by AdGuard, EasyList, Peter Lowe, malware-filter (URLhaus, Phishing), uBlock Origin and Dandelion Sprout. Thank you to their maintainers.")
                    .font(.callout).foregroundStyle(.secondary)
            } header: {
                Text("About")
            }
        }
        .formStyle(.grouped)
        .keycapBackground()
        .navigationTitle("Settings")
    }

    private var extensionsSummary: String {
        let items = model.setupItems
        let known = items.compactMap(\.isEnabled)
        guard known.count == items.count else { return "Check that every BestBlock extension is on" }
        let on = known.filter { $0 }.count
        return on == items.count ? "All \(on) are on" : "\(on) of \(items.count) are on"
    }
}

extension Bundle {
    var versionString: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }
}

#if os(macOS)
/// Dark, Light, Match System as a recessed track with the chosen one lit, like a key that's on.
private struct AppearancePicker: View {
    @Binding var selection: AppAppearance
    @Environment(\.colorScheme) private var scheme
    @Namespace private var lit

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppAppearance.allCases) { option in
                let isSelected = option == selection
                Button { selection = option } label: {
                    Text(option.title)
                        .fontWeight(.medium)
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 14)
                        .frame(height: 26)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Keycap.magenta)
                                    .matchedGeometryEffect(id: "lit", in: lit)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(KeyTheme.of(scheme).tray))
        .animation(KeyMotion.release, value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Theme")
    }
}
#endif
