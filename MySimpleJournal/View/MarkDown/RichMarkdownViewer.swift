import SwiftUI
import WebKit
#if os(macOS)
import AppKit
#endif

struct RichMarkdownViewer: View {
    let markdownContent: String
    @State private var contentHeight: CGFloat = 120

    var body: some View {
        WebViewWrapper(
            htmlContent: generateHtml(from: markdownContent),
            dynamicHeight: $contentHeight
        )
        .frame(maxWidth: .infinity)
        .frame(height: max(contentHeight, 40))
    }

    /// バンドル内のJS/CSSファイルを文字列として直接読み込む
    private func loadBundleResource(name: String, ext: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext),
              let content = try? String(contentsOf: url, encoding: .utf8) else {
            return ""
        }
        return content
    }

    private func generateHtml(from content: String) -> String {
        let safeContent = (try? JSONEncoder().encode(content))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""

        let markedJS = loadBundleResource(name: "marked.min", ext: "js")
        let highlightJS = loadBundleResource(name: "highlight.min", ext: "js")
        let lightCSS = loadBundleResource(name: "atom-one-light.min", ext: "css")
        let darkCSS = loadBundleResource(name: "atom-one-dark.min", ext: "css")

        return """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style media="(prefers-color-scheme: light)">
            \(lightCSS)
            </style>
            <style media="(prefers-color-scheme: dark)">
            \(darkCSS)
            </style>
            <style>
                :root {
                    --text-color: #1f2328;
                    --link-color: #0969da;
                    --code-bg: #f6f8fa;
                    --border-color: #d0d7de;
                    --btn-bg: rgba(255, 255, 255, 0.9);
                    --btn-text: #1f2328;
                }
                @media (prefers-color-scheme: dark) {
                    :root {
                        --text-color: #e6edf3;
                        --link-color: #58a6ff;
                        --code-bg: #161b22;
                        --border-color: #30363d;
                        --btn-bg: rgba(48, 54, 61, 0.9);
                        --btn-text: #e6edf3;
                    }
                }
                html, body {
                    margin: 0;
                    padding: 0;
                    width: 100%;
                    background-color: transparent;
                    color: var(--text-color);
                    font-family: -apple-system, BlinkMacSystemFont, "Hiragino Sans", "Hiragino Kaku Gothic ProN", sans-serif;
                    font-size: 15px;
                    line-height: 1.65;
                    word-wrap: break-word;
                }
                #content {
                    padding: 12px;
                }
                #content > *:first-child { margin-top: 0; }
                #content > *:last-child { margin-bottom: 0; }
                h1, h2, h3, h4 { margin-top: 1.2em; margin-bottom: 0.5em; font-weight: 600; }
                h1 { font-size: 1.5em; border-bottom: 1px solid var(--border-color); padding-bottom: 0.3em; }
                h2 { font-size: 1.3em; border-bottom: 1px solid var(--border-color); padding-bottom: 0.3em; }
                a { color: var(--link-color); text-decoration: none; }
                pre {
                    position: relative;
                    background: var(--code-bg);
                    border-radius: 8px;
                    border: 1px solid var(--border-color);
                    overflow: hidden;
                    margin: 12px 0;
                }
                pre code.hljs {
                    display: block;
                    padding: 14px;
                    padding-top: 32px;
                    overflow-x: auto;
                    background: transparent;
                }
                code {
                    font-family: "SFMono-Regular", Menlo, Monaco, Consolas, monospace;
                    font-size: 0.9em;
                    background: var(--code-bg);
                    padding: 2px 5px;
                    border-radius: 4px;
                }
                pre code { background: transparent; padding: 0; }
                .copy-btn {
                    position: absolute;
                    top: 6px;
                    right: 6px;
                    padding: 3px 8px;
                    font-size: 11px;
                    color: var(--btn-text);
                    background: var(--btn-bg);
                    border: 1px solid var(--border-color);
                    border-radius: 5px;
                    cursor: pointer;
                }
                blockquote {
                    border-left: 4px solid var(--border-color);
                    color: #656d76;
                    padding-left: 14px;
                    margin: 12px 0;
                }
                ul, ol { padding-left: 1.5em; }
                img { max-width: 100%; border-radius: 6px; }
                table { border-collapse: collapse; width: 100%; margin: 12px 0; }
                th, td { border: 1px solid var(--border-color); padding: 6px 10px; }
            </style>
        </head>
        <body>
            <div id="content"></div>
            <script>\(markedJS)</script>
            <script>\(highlightJS)</script>
            <script>
                const contentEl = document.getElementById('content');
                const rawMarkdown = \(safeContent);

                try {
                    if (typeof marked !== 'undefined') {
                        const parseFn = typeof marked.parse === 'function' ? marked.parse : marked;
                        contentEl.innerHTML = parseFn(rawMarkdown);
                    } else {
                        // marked.min.js が未バンドルでもテキスト自体は必ず表示する
                        contentEl.innerText = rawMarkdown;
                    }

                    if (typeof hljs !== 'undefined') {
                        hljs.highlightAll();
                    }

                    document.querySelectorAll('pre').forEach((pre) => {
                        const codeEl = pre.querySelector('code');
                        if (!codeEl) return;
                        const btn = document.createElement('button');
                        btn.className = 'copy-btn';
                        btn.textContent = 'Copy';
                        btn.addEventListener('click', () => {
                            window.webkit?.messageHandlers?.copyCode?.postMessage(codeEl.innerText);
                            btn.textContent = 'Copied!';
                            setTimeout(() => { btn.textContent = 'Copy'; }, 1500);
                        });
                        pre.appendChild(btn);
                    });
                } catch (e) {
                    contentEl.innerText = rawMarkdown;
                }

                function notifyHeight() {
                    const h = Math.ceil(contentEl.getBoundingClientRect().height);
                    if (h > 0 && window.webkit?.messageHandlers?.sizeChanged) {
                        window.webkit.messageHandlers.sizeChanged.postMessage(h);
                    }
                }

                const ro = new ResizeObserver(() => notifyHeight());
                ro.observe(contentEl);
                window.addEventListener('load', notifyHeight);
                setTimeout(notifyHeight, 50);
                setTimeout(notifyHeight, 250);
            </script>
        </body>
        </html>
        """
    }
}

#if os(iOS)
typealias PlatformViewRepresentable = UIViewRepresentable
#elseif os(macOS)
typealias PlatformViewRepresentable = NSViewRepresentable
#endif

#if os(macOS)
final class NonScrollingWKWebView: WKWebView {
    override func scrollWheel(with event: NSEvent) {
        if abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) {
            super.scrollWheel(with: event)
        } else {
            nextResponder?.scrollWheel(with: event)
        }
    }
}
#endif

struct WebViewWrapper: PlatformViewRepresentable {
    let htmlContent: String
    @Binding var dynamicHeight: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(dynamicHeight: $dynamicHeight)
    }

    #if os(iOS)
    func makeUIView(context: Context) -> WKWebView {
        createWebView(context: context)
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        loadContentIfNeeded(webView: uiView, coordinator: context.coordinator)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: WKWebView, context: Context) -> CGSize? {
        let width = proposal.width ?? uiView.bounds.width
        return CGSize(width: max(width, 100), height: max(dynamicHeight, 40))
    }
    #endif

    #if os(macOS)
    func makeNSView(context: Context) -> WKWebView {
        createWebView(context: context)
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        loadContentIfNeeded(webView: nsView, coordinator: context.coordinator)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: WKWebView, context: Context) -> CGSize? {
        let width = proposal.width ?? nsView.bounds.width
        return CGSize(width: max(width, 100), height: max(dynamicHeight, 40))
    }
    #endif

    private func createWebView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "copyCode")
        config.userContentController.add(context.coordinator, name: "sizeChanged")

        let initialFrame = CGRect(x: 0, y: 0, width: 400, height: 120)

        #if os(iOS)
        let webView = WKWebView(frame: initialFrame, configuration: config)
        webView.backgroundColor = .clear
        webView.isOpaque = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        #else
        let webView = NonScrollingWKWebView(frame: initialFrame, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        #endif

        webView.navigationDelegate = context.coordinator
        return webView
    }

    private func loadContentIfNeeded(webView: WKWebView, coordinator: Coordinator) {
        guard coordinator.lastLoadedHtml != htmlContent else { return }
        coordinator.lastLoadedHtml = htmlContent
        webView.loadHTMLString(htmlContent, baseURL: nil)
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        @Binding var dynamicHeight: CGFloat
        var lastLoadedHtml: String?

        init(dynamicHeight: Binding<CGFloat>) {
            _dynamicHeight = dynamicHeight
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "copyCode", let code = message.body as? String {
                #if os(iOS)
                UIPasteboard.general.string = code
                #elseif os(macOS)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(code, forType: .string)
                #endif
            } else if message.name == "sizeChanged", let height = message.body as? CGFloat {
                updateHeight(height)
            }
        }

        /// HTMLロード完了時にもSwift側から直接高さを取得して確実に反映させる
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.evaluateJavaScript("Math.ceil(document.getElementById('content').getBoundingClientRect().height)") { [weak self] result, _ in
                if let height = result as? CGFloat {
                    self?.updateHeight(height)
                } else if let heightNum = result as? NSNumber {
                    self?.updateHeight(CGFloat(truncating: heightNum))
                }
            }
        }

        private func updateHeight(_ newHeight: CGFloat) {
            guard newHeight > 0, abs(dynamicHeight - newHeight) > 1.0 else { return }
            DispatchQueue.main.async {
                self.dynamicHeight = newHeight
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.navigationType == .linkActivated,
               let url = navigationAction.request.url {
                #if os(iOS)
                UIApplication.shared.open(url)
                #elseif os(macOS)
                NSWorkspace.shared.open(url)
                #endif
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
