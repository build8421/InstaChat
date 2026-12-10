import SwiftUI
import WebKit
import UIKit

/// A dedicated WKWebView container for Instagram Direct Inbox.
struct InstagramWebView: UIViewRepresentable {
    @Binding var isLoading: Bool
    @Binding var progress: Double
    @Binding var reloadTrigger: Bool

    func makeUIView(context: Context) -> WKWebView {
        context.coordinator.makeWebView()
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.update(webView: uiView, reloadTrigger: $reloadTrigger)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    // MARK: - Coordinator
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: InstagramWebView
        private var webView: WKWebView?
        private var progressObservation: NSKeyValueObservation?
        private var urlObservation: NSKeyValueObservation?

        init(_ parent: InstagramWebView) {
            self.parent = parent
            super.init()
        }

        deinit {
            progressObservation?.invalidate()
            urlObservation?.invalidate()
        }

        func makeWebView() -> WKWebView {
            let configuration = WKWebViewConfiguration()
            configuration.websiteDataStore = WKWebsiteDataStore.default()
            configuration.allowsInlineMediaPlayback = true

            // Add early navigation/SPA guard at document start and DOM scripts at document end
            let userContentController = configuration.userContentController
            userContentController.addUserScript(DistractionFreeScripts.makeDocumentStartScript())
            userContentController.addUserScript(DistractionFreeScripts.makeUserScript())

            let webView = WKWebView(frame: .zero, configuration: configuration)
            webView.navigationDelegate = self
            webView.uiDelegate = self
            webView.allowsBackForwardNavigationGestures = true

            // Set clean modern mobile Safari user agent
            webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

            // Track loading progress
            progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                DispatchQueue.main.async {
                    self?.parent.progress = view.estimatedProgress
                }
            }

            // Catch client-side SPA route changes (pushState/replaceState) to feed/reels/explore
            urlObservation = webView.observe(\.url, options: [.new]) { view, change in
                guard let currentURL = change.newValue ?? view.url,
                      DirectChatConfig.isBlockedDistractionURL(currentURL) else { return }
                DispatchQueue.main.async {
                    view.load(URLRequest(url: DirectChatConfig.inboxURL))
                }
            }

            self.webView = webView
            let request = URLRequest(url: DirectChatConfig.inboxURL)
            webView.load(request)

            return webView
        }

        func update(webView: WKWebView, reloadTrigger: Binding<Bool>) {
            if reloadTrigger.wrappedValue {
                DispatchQueue.main.async {
                    reloadTrigger.wrappedValue = false
                }
                webView.reload()
            }
        }

        // MARK: - WKNavigationDelegate Lockdown

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            let urlString = url.absoluteString.lowercased()
            let host = url.host?.lowercased() ?? ""
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true

            // Allow embedded subframes (such as reCAPTCHA / Meta captcha iframes) unless user clicked a link
            if !isMainFrame && navigationAction.navigationType != .linkActivated {
                decisionHandler(.allow)
                return
            }

            // 1. Block feeds, explore, reels, and notification feeds -> redirect back to Direct Inbox
            if isMainFrame && DirectChatConfig.isBlockedDistractionURL(url) {
                decisionHandler(.cancel)
                webView.load(URLRequest(url: DirectChatConfig.inboxURL))
                return
            }

            // 2. Open external non-Meta/non-captcha links in default mobile browser
            if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                let isMetaDomain = host.contains("instagram.com") ||
                                   host.contains("facebook.com") ||
                                   host.contains("meta.com") ||
                                   host.contains("accountscenter") ||
                                   host.contains("cdninstagram.com") ||
                                   host.contains("fbcdn.net") ||
                                   host.contains("fbsbx.com")

                let isCaptchaDomain = host.contains("recaptcha.net") ||
                                      host.contains("gstatic.com") ||
                                      (host.contains("google.com") && urlString.contains("/recaptcha"))

                if !isMetaDomain && !isCaptchaDomain {
                    decisionHandler(.cancel)
                    UIApplication.shared.open(url)
                    return
                }
            }

            // 3. Allow everything else (direct messaging, auth/2FA, captcha, static assets, internal schemes)
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = true
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
            }
            if let currentURL = webView.url, DirectChatConfig.isBlockedDistractionURL(currentURL) {
                webView.load(URLRequest(url: DirectChatConfig.inboxURL))
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
            }
        }

        // Support target="_blank" / popups by routing them through the main navigation flow
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }
    }
}
