import BestBlockCore
import BestBlockKit
import Foundation

// How brightly the main key is lit: follows how much protection is on.

extension AppModel {
    /// Safari rules a category adds (YouTube is a script, so it has none).
    func rules(for category: FilterCategory) -> Int {
        RuleSection.allCases.filter { $0.category == category }
            .reduce(0) { $0 + (stats.sectionRules[$1.rawValue] ?? 0) }
    }

    /// Rules Safari is applying right now.
    var activeRules: Int {
        guard isEnabled else { return 0 }
        return FilterCategory.allCases.filter(isOn).reduce(0) { $0 + rules(for: $1) }
    }

    /// How much one category lights the main key. Rule lists share 80% by size; YouTube,
    /// which has no rules, is the last 20%. Before the first compile the lists share equally.
    func backlightShare(_ category: FilterCategory) -> Double {
        if category == .youtube { return 0.2 }
        let total = stats.totalRules
        guard total > 0 else { return 0.2 }
        return 0.8 * Double(rules(for: category)) / Double(total)
    }

    /// 0 with protection off, 1 with every category on.
    var backlight: Double {
        guard isEnabled else { return 0 }
        return min(1, FilterCategory.allCases.filter(isOn).reduce(0) { $0 + backlightShare($1) })
    }
}
