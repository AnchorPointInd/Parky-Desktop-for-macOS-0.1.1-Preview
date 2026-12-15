import AppKit
import WebKit

final class Desktop: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandlerWithReply, URLSessionTaskDelegate {
    private var window: NSWindow!
    private var page: URL!
    private var web: WKWebView!
    private var escapeMonitor: Any?
    private var requestedFullscreen: Bool?
    private var transitioningFullscreen = false
    private lazy var session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        return URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }()
    private let serviceHosts: Set<String> = [
        "api.parky.mov", "api.parky.watch", "parky.mov", "parky.watch",
        "api.themoviedb.org", "api.trakt.tv"
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        let configuration = WKWebViewConfiguration()
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let controller = configuration.userContentController
        controller.addScriptMessageHandler(self, contentWorld: .page, name: "desktop")
        let directory = Bundle.main.resourceURL!
        if let icon = NSImage(contentsOf: directory.appendingPathComponent("Parky.icns")), icon.isValid {
            NSApp.applicationIconImage = icon
        }
        let bridge = try! String(contentsOf: directory.appendingPathComponent("Bridge.js"), encoding: .utf8)
        controller.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = self
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1160, height: 740),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Parky Desktop"
        window.delegate = self
        window.collectionBehavior.insert(.fullScreenPrimary)
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.keyCode == 53, event.window === self.window,
                  self.window.styleMask.contains(.fullScreen) || self.requestedFullscreen == true else { return event }
            if !event.isARepeat { self.exitFullscreen() }
            return nil
        }
        window.minSize = NSSize(width: 760, height: 530)
        window.contentView = web
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        let assets = directory.appendingPathComponent("web", isDirectory: true)
        page = assets.appendingPathComponent("index.html")
        web.loadFileURL(page, allowingReadAccessTo: assets)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard CommandLine.arguments.contains("--verify-playback") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            webView.evaluateJavaScript("""
                (() => {
                    const mounted = !!document.querySelector('#root')?.childElementCount;
                    const screen = document.body.innerText.includes('Terms of use') ? 'terms' : 'other';
                    parkyShell.on('mpv', event => {
                        if (event.name === 'time-pos' && event.value > 1 && !window.playbackVerified) {
                            window.playbackVerified = true;
                            webkit.messageHandlers.desktop.postMessage({method: 'playback.diagnostic',
                                args: ['Sample played for one second']});
                            parkyShell.call('mpv.command', ['stop']);
                        }
                    });
                    parkyShell.call('mpv.command', ['loadfile',
                        'https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8']);
                    return JSON.stringify({mounted, screen, crypto: !!crypto.subtle});
                })()
                """) { value, error in
                NSLog("Parky verification %@ %@", value as? String ?? "unavailable", error?.localizedDescription ?? "")
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
    }

    private func setFullscreen(_ enabled: Bool) {
        requestedFullscreen = enabled
        applyFullscreenRequest()
    }

    private func applyFullscreenRequest() {
        guard !transitioningFullscreen, let requestedFullscreen else { return }
        self.requestedFullscreen = nil
        guard requestedFullscreen != window.styleMask.contains(.fullScreen) else { return }
        transitioningFullscreen = true
        window.toggleFullScreen(nil)
    }

    private func exitFullscreen() {
        // Use Parky's fullscreen shortcut so its button state follows Escape.
        web.evaluateJavaScript("window.parkyShell?.exitFullscreen()") { [weak self] _, _ in
            self?.setFullscreen(false)
        }
    }

    func windowWillEnterFullScreen(_ notification: Notification) { transitioningFullscreen = true }
    func windowWillExitFullScreen(_ notification: Notification) { transitioningFullscreen = true }
    func windowDidEnterFullScreen(_ notification: Notification) { finishFullscreenTransition() }
    func windowDidExitFullScreen(_ notification: Notification) { finishFullscreenTransition() }

    func windowDidFailToEnterFullScreen(_ window: NSWindow) { finishFullscreenTransition() }
    func windowDidFailToExitFullScreen(_ window: NSWindow) { finishFullscreenTransition() }

    private func finishFullscreenTransition() {
        transitioningFullscreen = false
        applyFullscreenRequest()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.request.url?.standardizedFileURL == page?.standardizedFileURL ? .allow : .cancel)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame,
              message.frameInfo.request.url?.standardizedFileURL == page?.standardizedFileURL,
              let body = message.body as? [String: Any],
              let method = body["method"] as? String else {
            replyHandler(nil, "Invalid bridge message")
            return
        }
        let args = body["args"] as? [Any] ?? []
        switch method {
        case "http.request":
            request(args.first as? [String: Any] ?? [:], reply: replyHandler)
        case "window.fullscreen":
            setFullscreen(args.first as? Bool ?? true)
            replyHandler(NSNull(), nil)
        case "shell.info":
            replyHandler(["version": "1.0.12", "shellApi": 0, "dataDir": ""], nil)
        case "shell.identity":
            replyHandler([:], nil)
        case "playback.diagnostic":
            NSLog("%@", args.first as? String ?? "Playback error")
            replyHandler(NSNull(), nil)
        case "shell.log":
            if args.first as? String == "onerror" || args.first as? String == "rejection" {
                NSLog("%@", String(describing: args))
            }
            replyHandler(NSNull(), nil)
        default:
            replyHandler(nil, "Unavailable desktop method: \(method)")
        }
    }

    private func request(_ spec: [String: Any], reply: @escaping (Any?, String?) -> Void) {
        guard let address = spec["url"] as? String, let url = URL(string: address),
              url.scheme == "https", url.user == nil, url.password == nil, url.port == nil,
              let host = url.host(), serviceHosts.contains(host) else {
            reply(nil, "This request must use the browser network stack")
            return
        }
        let method = (spec["method"] as? String ?? "GET").uppercased()
        guard ["GET", "HEAD", "POST", "PUT", "DELETE", "PATCH"].contains(method),
              !url.path.hasPrefix("/api/provision") else {
            reply(nil, "Unsupported service request")
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = min(45, max(1, (spec["timeoutMs"] as? Double ?? 15_000) / 1000))
        for (header, value) in spec["headers"] as? [String: String] ?? [:] {
            if !["host", "cookie", "content-length"].contains(header.lowercased()) {
                request.setValue(value, forHTTPHeaderField: header)
            }
        }
        if let body = spec["body"] as? String {
            request.httpBody = Data(body.utf8)
        }
        session.dataTask(with: request) { data, response, error in
            let result: [String: Any]?
            if let http = response as? HTTPURLResponse, let data,
               http.url?.scheme == "https", let host = http.url?.host(), self.serviceHosts.contains(host),
               data.count <= 8_000_000 {
                let headers = Dictionary(http.allHeaderFields.compactMap { key, value in
                    (key as? String).map { ($0.lowercased(), String(describing: value)) }
                }, uniquingKeysWith: { _, last in last })
                result = ["status": http.statusCode, "url": http.url!.absoluteString,
                          "headers": headers, "body": String(decoding: data, as: UTF8.self)]
            } else {
                result = nil
            }
            DispatchQueue.main.async {
                reply(result, result == nil ? (error?.localizedDescription ?? "Invalid service response") : nil)
            }
        }.resume()
    }
}

let app = NSApplication.shared
let desktop = Desktop()
app.delegate = desktop
app.setActivationPolicy(.regular)
app.run()
