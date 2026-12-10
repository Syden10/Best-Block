import BestBlockCore
import Foundation

/// Shared by every content-blocker target. Each target names its blocker in
/// Info.plist (`BestBlockBlocker`) and serves the JSON the app assembled for it.
final class ContentBlockerRequestHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let name = Bundle.main.object(forInfoDictionaryKey: "BestBlockBlocker") as? String
        let item = NSExtensionItem()

        if let name, let blocker = ContentBlocker(rawValue: name),
           FileManager.default.fileExists(atPath: blocker.activeRulesURL.path),
           let attachment = NSItemProvider(contentsOf: blocker.activeRulesURL) {
            item.attachments = [attachment]
        } else {
            // Not compiled yet (app never opened): serve a harmless rule so Safari stays happy.
            item.attachments = [NSItemProvider(item: Data(RuleAssembler.noOpRulesJSON.utf8) as NSData,
                                               typeIdentifier: "public.json")]
        }
        context.completeRequest(returningItems: [item], completionHandler: nil)
    }
}
