import BestBlockCore
import Foundation
import SafariServices

/// Native side of the BestBlock web extension (YouTube ad blocking + toolbar popup).
///
/// Messages (`browser.runtime.sendNativeMessage`):
/// - `{action:"getState", domain?}` →
///   `{enabled, domain?, categories:[{id, title, enabled}], disabled:[id], youtubeActive}`
/// - `{action:"setSiteRule", domain, disabledCategories:[id]}` → `{ok}`
///
/// Inputs are validated: domains go through `Domain.normalize`, categories must be per-site ones.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let item = context.inputItems.first as? NSExtensionItem
        let message = item?.userInfo?[SFExtensionMessageKey] as? [String: Any] ?? [:]

        // NSExtensionContext and the message dictionary aren't Sendable; they're only touched here.
        let box = UncheckedBox(value: (context, message))
        Task {
            let (context, message) = box.value
            let reply = NSExtensionItem()
            reply.userInfo = [SFExtensionMessageKey: await Self.handle(message)]
            context.completeRequest(returningItems: [reply], completionHandler: nil)
        }
    }

    private static func handle(_ message: [String: Any]) async -> [String: Any] {
        let domain = (message["domain"] as? String).flatMap(Domain.normalize)

        switch message["action"] as? String {
        case "getState":
            return describe(StateStore.load(), domain: domain)

        case "setSiteRule":
            guard let domain else { return ["ok": false] }
            let categories = Set((message["disabledCategories"] as? [String] ?? [])
                .compactMap(FilterCategory.init(rawValue:))
                .filter(FilterCategory.siteCategories.contains))
            let state = StateStore.update { $0.setSiteRule(domain: domain, disabledCategories: categories) }
            await RuleAssembler.apply(state: state)
            return ["ok": true]

        default:
            return ["ok": false]
        }
    }

    private static func describe(_ state: ProtectionState, domain: String?) -> [String: Any] {
        let rule = domain.flatMap(state.rule(coveringHost:))
        var result: [String: Any] = [
            "enabled": state.isEnabled,
            "youtubeActive": state.isActive(.youtube, onHost: domain),
            "categories": FilterCategory.siteCategories.map { category in
                // A per-site switch is useful while any category it controls is on globally.
                let enabled = FilterCategory.allCases.contains { $0.siteCategory == category && state.isCategoryEnabled($0) }
                return ["id": category.rawValue, "title": category.siteTitle, "enabled": enabled] as [String: Any]
            },
            "disabled": rule?.disabledCategories.sorted().map(\.rawValue) ?? [],
        ]
        // The rule may belong to a parent domain (example.com covers news.example.com).
        if let domain { result["domain"] = rule?.domain ?? domain }
        return result
    }
}

private struct UncheckedBox<T>: @unchecked Sendable {
    let value: T
}
