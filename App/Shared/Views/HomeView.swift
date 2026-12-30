import BestBlockCore
import SwiftUI

/// Protection: the main key, one key per category, and the sites that are allowed.
struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { window in
            ScrollView {
                VStack(spacing: 28) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 56) {
                            MasterSection().frame(width: 280)
                            KeysSection().frame(minWidth: 480)
                        }
                        VStack(spacing: 32) {
                            MasterSection()
                            KeysSection()
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 36)
                .frame(maxWidth: 980)
                .frame(maxWidth: .infinity, minHeight: window.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .keycapBackground()
        .navigationTitle("Protection")
        #if os(iOS)
        .toolbarVisibility(.hidden, for: .navigationBar)
        #endif
    }
}

/// The main key and what it means right now.
private struct MasterSection: View {
    @Environment(AppModel.self) private var model

    private var allOn: Bool { FilterCategory.allCases.allSatisfy(model.isOn) }

    private var title: String {
        if !model.isEnabled { return "Protection is off" }
        // First launch: Safari has no rules yet.
        if model.isCompiling { return "Getting ready" }
        return allOn ? "Fully protected" : "Protected"
    }

    /// What to say instead of the readout, when there's nothing to count yet or protection is off.
    private var message: String? {
        // Nothing is blocked until this is done, so leaving early matters more than in an update.
        if model.isCompiling { return "Preparing filters for the first time.\n\(KeepOpen.untilDone)" }
        if !model.isEnabled { return "Press to block ads and trackers again" }
        if model.stats.totalRules == 0 { return "Filters are getting ready" }
        return nil
    }

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            MasterKey(isOn: $model.isEnabled, level: model.backlight)
            // Fixed line counts: the column never changes height, so nothing shifts when it toggles.
            Text(title)
                .font(.title2.weight(.bold))
                .lineLimit(1)
                .padding(.top, 30)
                .contentTransition(.opacity)
            // The readout and the message share one fixed-height slot: nothing below moves.
            ZStack {
                if let message {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .transition(.opacity)
                } else {
                    RuleReadout(active: model.activeRules, total: model.stats.totalRules, youTubeOn: model.isOn(.youtube))
                        .transition(.opacity)
                }
            }
            .frame(height: 44)
            .padding(.top, 6)
            BacklightMeter(level: model.backlight)
                .padding(.top, 8)
            // With protection off nothing is blocked whatever Safari is doing, and the main key
            // already says so: only a refused reload is worth a word.
            RulesLoadingStatus(progress: model.isEnabled ? model.rulesProgress : nil,
                               isChecking: model.isEnabled && model.isCheckingFilters,
                               // On first launch the message above already asks.
                               keepOpen: model.needsAppOpen && !model.isCompiling,
                               outcome: model.isEnabled || model.rulesOutcome == .refused ? model.rulesOutcome : nil,
                               compileDeadline: model.compileDeadline)
                .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .animation(.easeOut(duration: 0.25), value: model.isEnabled)
    }
}

/// Asks people to stay until new rules are in. Closing the Mac's window is fine, quitting isn't.
private enum KeepOpen {
    #if os(macOS)
    static let untilDone = "Don't quit Best Block until it's done."
    static let short = "Don't quit Best Block yet."
    #else
    static let untilDone = "Keep Best Block open until it's done."
    static let short = "Keep Best Block open."
    #endif
}

/// Says when Safari is still loading new rules, so nobody judges the blocking before it's in,
/// then for a few seconds that it's done, or that Safari refused them. Always takes its two
/// lines, so nothing moves around it.
private struct RulesLoadingStatus: View {
    let progress: RulesProgress?
    let isChecking: Bool
    let keepOpen: Bool
    let outcome: RulesOutcome?
    let compileDeadline: ContinuousClock.Instant?

    var body: some View {
        // Ticks only while Safari compiles, for the countdown.
        if case .compiling = progress {
            TimelineView(.periodic(from: .now, by: 1)) { _ in lines }
        } else {
            lines
        }
    }

    private var secondsLeft: Int {
        guard let compileDeadline else { return 0 }
        let left = (compileDeadline - .now) / .seconds(1)
        return max(1, Int(left.rounded(.up)))
    }

    private var text: String? {
        switch (progress, outcome) {
        case let (.converting(done, total), _): "Converting lists, \(done) of \(total)"
        case let (.loading(done, total), _): "Loading rules into Safari, \(done) of \(total)"
        case (.compiling, _): "Safari is applying the rules, about \(secondsLeft) s"
        case (nil, .loaded): "Rules loaded. Reload open pages."
        // Not recorded as applied, so the next launch or change tries again.
        case (nil, .refused): "Safari didn't take the rules. Reopen Best Block."
        default: isChecking ? "Checking for new filters…" : nil
        }
    }

    private var isBusy: Bool { progress != nil || (outcome == nil && isChecking) }

    private var lines: some View {
        VStack(spacing: 2) {
            line
            Text(KeepOpen.short)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .opacity(showsKeepOpen ? 1 : 0)
                .animation(KeyMotion.light, value: showsKeepOpen)
                .accessibilityHidden(!showsKeepOpen)
        }
    }

    private var showsKeepOpen: Bool { progress != nil && keepOpen }

    private var line: some View {
        HStack(spacing: 6) {
            if isBusy {
                ProgressView().controlSize(.small)
                    #if os(macOS)
                    .scaleEffect(0.8)
                    #endif
            } else if outcome == .loaded {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Keycap.accent)
                    .accessibilityHidden(true)
            } else if outcome == .refused {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Keycap.attention)
                    .accessibilityHidden(true)
            }
            if let text {
                Text(text)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(height: 20)
        .animation(KeyMotion.light, value: text)
        .accessibilityElement(children: .combine)
    }
}

/// A thin bar showing how bright the main key is.
private struct BacklightMeter: View {
    let level: Double
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Capsule()
            .fill(KeyTheme.of(scheme).ledOff.opacity(0.5))
            .frame(width: 200, height: 4)
            .overlay(alignment: .leading) {
                Capsule().fill(Keycap.glow).frame(width: 200 * level)
            }
            .animation(.easeOut(duration: 0.35), value: level)
            .accessibilityElement()
            .accessibilityLabel("Protection level")
            .accessibilityValue("\(Int((level * 100).rounded())) percent")
    }
}

/// The category keys in a recessed tray, setup reminder and allowed sites.
private struct KeysSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    // A phone's tray is about 290 pt wide: 140-pt keys would sit one per row. An iPad has the
    // Mac's room, and with 120-pt keys it would fit four cramped ones that cut their labels off.
    private var columns: [GridItem] {
        sizeClass == .regular
            ? [GridItem(.adaptive(minimum: 140), spacing: 16)]
            : [GridItem(.adaptive(minimum: 120), spacing: 12)]
    }
    #else
    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 16)]
    #endif

    private func detail(_ category: FilterCategory) -> String {
        if category == .youtube { return "On youtube.com" }
        let rules = model.rules(for: category)
        return rules > 0 ? "\(rules.formatted()) rules" : category.subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if model.blockersMissing > 0 { SetupBanner() }

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(FilterCategory.allCases) { category in
                    CategoryKey(title: category.keyTitle, detail: detail(category), symbol: category.symbol,
                                isOn: Binding(get: { model.isOn(category) }, set: { model.set(category, on: $0) }))
                }
                DashedKey(title: "Allow a site", detail: "example.com or localhost") { model.sheet = .addSite }
            }
            .opacity(model.isEnabled ? 1 : 0.45)
            .disabled(!model.isEnabled)
            .padding(18)
            .background(KeyTheme.of(scheme).tray.shadow(.inner(color: .black.opacity(KeyTheme.of(scheme).trayShadow), radius: 4, y: 2)),
                        in: .rect(cornerRadius: 26, style: .continuous))

            if !model.state.siteRules.isEmpty { AllowedSites() }
        }
    }
}

/// Sites with exceptions, as small keys that open the site.
///
/// Shows as many as fit on two lines and links the rest to Sites. It reports no width of its own,
/// so long domains can't push Protection into its stacked layout.
///
/// How many fit is worked out from widths measured once, not with `ViewThatFits`: that lays out
/// every candidate on every pass, and the keys' animations re-run layout on each frame. With two
/// lines of candidates nested in Protection's own `ViewThatFits`, that was hundreds of chip rows a
/// frame, enough to hold the main thread for seconds after each key press on the Mac.
private struct AllowedSites: View {
    @Environment(AppModel.self) private var model
    /// Most chips tried per line; more than this never fits the Mac window or an iPhone.
    private let perLine = 6
    private let labelSpacing: CGFloat = 12
    private let chipSpacing: CGFloat = 8

    @State private var widths = Widths()

    private struct Widths: Equatable {
        var available: CGFloat = 0
        var label: CGFloat = 0
        /// The widest "and N more" link this list can need.
        var more: CGFloat = 0
        var chips: [String: CGFloat] = [:]
    }

    var body: some View {
        let domains = model.state.siteRules.map(\.domain)
        let (first, second) = fit(domains)
        HStack(alignment: .firstTextBaseline, spacing: labelSpacing) {
            label
            if first == 0 {
                more(shown: 0)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    chips(from: 0, count: first)
                    if domains.count > first {
                        HStack(spacing: chipSpacing) {
                            chips(from: first, count: second)
                            if domains.count > first + second { more(shown: first + second) }
                        }
                    }
                }
            }
        }
        .fixedSize()
        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widths.available = $0 }
        .background(alignment: .topLeading) { measurements(domains) }
    }

    /// Chips on the first and second line. Like the `ViewThatFits` it replaces, the first line is
    /// filled before the second, and with no room for a single chip only the link shows.
    private func fit(_ domains: [String]) -> (first: Int, second: Int) {
        guard widths.available > 0, !domains.isEmpty else { return (0, 0) }
        func width(_ slice: ArraySlice<String>) -> CGFloat {
            slice.reduce(0) { $0 + (widths.chips[$1] ?? .infinity) } + chipSpacing * CGFloat(max(0, slice.count - 1))
        }
        let room = widths.available - widths.label - labelSpacing
        guard let first = (1...min(perLine, domains.count)).reversed()
            .first(where: { width(domains.prefix($0)) <= room }) else { return (0, 0) }
        let left = domains.count - first
        let second = (0...min(perLine, left)).reversed().first { count in
            let link = left > count ? widths.more + (count > 0 ? chipSpacing : 0) : 0
            return width(domains.dropFirst(first).prefix(count)) + link <= room
        } ?? 0
        return (first, second)
    }

    /// The label, link and every chip that could show, at their natural widths. Hidden; they only
    /// lay out again when the sites change.
    private func measurements(_ domains: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            label.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widths.label = $0 }
            link("and \(domains.count) more")
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widths.more = $0 }
            ForEach(domains.prefix(perLine * 2), id: \.self) { domain in
                SiteChip(domain: domain) {}
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widths.chips[domain] = $0 }
            }
        }
        .fixedSize()
        .hidden()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var label: some View {
        Text("Allowed sites")
            .font(.callout.weight(.semibold))
            .fixedSize()
    }

    private func chips(from start: Int, count: Int) -> some View {
        let rules = model.state.siteRules.dropFirst(start).prefix(count)
        return HStack(spacing: chipSpacing) {
            ForEach(rules) { rule in
                SiteChip(domain: rule.domain) { model.showSite(rule.domain) }
            }
        }
    }

    private func more(shown: Int) -> some View {
        let rest = model.state.siteRules.count - shown
        if shown == 0 { return link("\(rest) \(rest == 1 ? "site" : "sites")") }
        return link("and \(rest) more")
    }

    private func link(_ title: LocalizedStringKey) -> some View {
        Button(title) {
            model.screen = .sites
            model.sitePath = []
        }
        .buttonStyle(.plain)
        .font(.callout)
        .foregroundStyle(Keycap.accent)
    }
}

private struct SiteChip: View {
    @Environment(\.colorScheme) private var scheme
    let domain: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(domain)
                .font(.callout)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(KeyTheme.of(scheme).chip, in: .capsule)
                .background(KeyTheme.of(scheme).chipSide, in: Capsule().offset(y: 2))
        }
        .buttonStyle(.plain)
    }
}

private struct SetupBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: Metrics.rowSpacing) {
            RowLabel(title: "Finish setup in Safari",
                     subtitle: "\(model.blockersMissing) of \(ContentBlocker.allCases.count) blockers \(model.blockersMissing == 1 ? "is" : "are") switched off") {
                IconBadge(symbol: "exclamationmark.triangle.fill", tint: .orange)
            }
            Spacer()
            Button("Set Up…") { model.sheet = .setup }
        }
        .padding(14)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 16, style: .continuous))
    }
}
