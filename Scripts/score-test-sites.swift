// Loads adblock test sites in a WKWebView (Safari's engine) with Best Block's compiled
// content-blocker rules applied, then prints the page's score text and saves a snapshot.
//
// usage: swift Scripts/score-test-sites.swift <dir with *.json rule lists> <output dir> [url ...]
import AppKit
import WebKit

let args = CommandLine.arguments
let rulesDir = URL(fileURLWithPath: args.count > 1 ? args[1] : ".")
let outDir = URL(fileURLWithPath: args.count > 2 ? args[2] : ".")
var sites = args.count > 3 ? Array(args[3...]) : [
    "https://adblock.turtlecute.org/",
    "https://superadblocktest.com/",
    "https://adblock-tester.com/",
    "https://canyoublockit.com/extreme-test/",
]
let settleSeconds: Double = 10

@MainActor
final class Runner: NSObject, WKNavigationDelegate {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 2000), styleMask: [.titled], backing: .buffered, defer: false)
    var webView: WKWebView!
    var lists: [WKContentRuleList] = []
    let useRules: Bool

    init(useRules: Bool) { self.useRules = useRules }

    func compileRules() async throws {
        let store = WKContentRuleListStore.default()!
        let files = try FileManager.default.contentsOfDirectory(at: rulesDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }
        for file in files {
            let json = try String(contentsOf: file, encoding: .utf8)
            let id = "score-" + file.deletingPathExtension().lastPathComponent
            let list = try await store.compileContentRuleList(forIdentifier: id, encodedContentRuleList: json)!
            lists.append(list)
            print("compiled \(file.lastPathComponent)")
        }
    }

    func run(_ url: String) async {
        let config = WKWebViewConfiguration()
        if useRules { lists.forEach { config.userContentController.add($0) } }
        config.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: window.contentView!.bounds, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        window.contentView = webView
        webView.load(URLRequest(url: URL(string: url)!))
        try? await Task.sleep(for: .seconds(settleSeconds))
        // Some sites need a click to start.
        _ = try? await webView.evaluateJavaScript("""
            (function(){const b=[...document.querySelectorAll('button,a')].find(e=>/start|run test|test again|check/i.test(e.textContent||''));
            if(b && !window.__clicked){window.__clicked=1;b.click();return 'clicked '+b.textContent.trim().slice(0,30)}return 'no button'})()
        """)
        // Wait until the page's text stops changing (tests finished), up to 4 minutes.
        var text = ""
        var stable = 0
        for _ in 0..<48 {
            try? await Task.sleep(for: .seconds(5))
            let now = (try? await webView.evaluateJavaScript("document.body.innerText")) as? String ?? ""
            let running = now.range(of: "in progress|testing\\.\\.\\.|loading", options: [.regularExpression, .caseInsensitive]) != nil
            stable = (now == text && !running) ? stable + 1 : 0
            text = now
            if stable >= 3 { break }
        }
        if let dump = ProcessInfo.processInfo.environment["DUMP_JS"],
           let out = try? await webView.evaluateJavaScript(dump) {
            print("    dump:", out)
        }
        if let path = ProcessInfo.processInfo.environment["ASYNC_JS_FILE"],
           let body = try? String(contentsOfFile: path, encoding: .utf8),
           let out = try? await webView.callAsyncJavaScript(body, contentWorld: .page) {
            print("    async:", out)
        }
        let name = URL(string: url)!.host!.replacingOccurrences(of: ".", with: "_") + (useRules ? "" : "-baseline")
        try? text.write(to: outDir.appendingPathComponent("\(name).txt"), atomically: true, encoding: .utf8)
        let lines = text.split(separator: "\n").filter {
            $0.range(of: #"\d+\s*(%|points|/\s*\d+|out of)"#, options: .regularExpression) != nil
        }.prefix(12)
        print("=== \(url) \(useRules ? "" : "(no blocker)")")
        lines.forEach { print("   ", $0.trimmingCharacters(in: .whitespaces).prefix(160)) }
        let config2 = WKSnapshotConfiguration()
        if let image = try? await webView.takeSnapshot(configuration: config2),
           let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: outDir.appendingPathComponent("\(name).png"))
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let baseline = ProcessInfo.processInfo.environment["BASELINE"] == "1"
Task { @MainActor in
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    let runner = Runner(useRules: !baseline)
    do { if !baseline { try await runner.compileRules() } } catch { print("compile failed: \(error)"); exit(1) }
    for site in sites { await runner.run(site) }
    exit(0)
}
app.run()
