import BestBlockCore
import SwiftUI

/// Adds a site exception from an address the user types.
struct AddSiteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var allowAll = true
    @FocusState private var isFocused: Bool

    private var domain: String? { Domain.normalize(input) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Website", text: $input, prompt: Text("example.com, localhost or 192.168.1.10"))
                        .autocorrectionDisabled()
                        .focused($isFocused)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        #endif
                        .onSubmit(add)
                } footer: {
                    Group {
                        if !input.isEmpty, domain == nil {
                            Text("Enter a website address, localhost or an IP address.").foregroundStyle(.red)
                        } else if let domain, domain != input.trimmingCharacters(in: .whitespaces).lowercased() {
                            Text("Will be added as \(domain)")
                        } else {
                            Text("Subdomains are included. Ports and paths are ignored.")
                        }
                    }
                }

                Section {
                    Toggle("Allow everything", isOn: $allowAll).toggleStyle(.switch).tint(Keycap.magenta)
                } footer: {
                    Text(allowAll ? "Nothing will be blocked on this site." : "Ads will be allowed. Fine-tune the rest after adding.")
                }
            }
            .formStyle(.grouped)
            .sheetTitle("Add Site")
            .keycapBackground()
            .sheetActions("Add", isEnabled: domain != nil, onConfirm: add, onCancel: { dismiss() })
        }
        .onAppear { isFocused = true }
        #if os(macOS)
        .frame(width: 440, height: 300)
        #endif
    }

    private func add() {
        guard let domain else { return }
        model.setSiteRule(domain: domain, disabled: allowAll ? Set(FilterCategory.siteCategories) : [.ads])
        dismiss()
        if !allowAll { model.sitePath = [domain] }
    }
}
