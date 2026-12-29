import SwiftUI
import UIKit
import WebKit

struct YouTubeAutoplayEmbedView: View {
    let videoKey: String
    let isMuted: Bool

    @State private var isPlaying: Bool = false

    var body: some View {
        YouTubeIFrameWebView(
            videoKey: videoKey,
            isMuted: isMuted,
            onPlaybackStarted: {
                withAnimation(.easeInOut(duration: 0.45)) {
                    isPlaying = true
                }
            }
        )
        .opacity(isPlaying ? 1 : 0)
        .onChange(of: videoKey) { _, _ in
            isPlaying = false
        }
    }
}

private struct YouTubeIFrameWebView: UIViewRepresentable {
    let videoKey: String
    let isMuted: Bool
    let onPlaybackStarted: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPlaybackStarted: onPlaybackStarted)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "ytState")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.isUserInteractionEnabled = false
        loadVideo(in: webView, context: context)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.lastKey != videoKey {
            loadVideo(in: uiView, context: context)
        } else if context.coordinator.lastMuted != isMuted {
            context.coordinator.lastMuted = isMuted
            let funcName = isMuted ? "mute" : "unMute"
            let js = """
            var f = document.getElementById('ytframe');
            if (f && f.contentWindow) {
                f.contentWindow.postMessage(JSON.stringify({event:'command',func:'\(funcName)',args:[]}), '*');
            }
            """
            uiView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.cancelRevealTimer()
        let stopJS = """
        var f = document.getElementById('ytframe');
        if (f && f.contentWindow) {
            f.contentWindow.postMessage(JSON.stringify({event:'command',func:'mute',args:[]}), '*');
            f.contentWindow.postMessage(JSON.stringify({event:'command',func:'stopVideo',args:[]}), '*');
            f.src = 'about:blank';
        }
        """
        uiView.evaluateJavaScript(stopJS, completionHandler: nil)
        uiView.stopLoading()
        uiView.loadHTMLString("", baseURL: nil)
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "ytState")
    }

    private func loadVideo(in webView: WKWebView, context: Context) {
        context.coordinator.cancelRevealTimer()
        context.coordinator.hasReportedPlaying = false
        context.coordinator.lastKey = videoKey
        context.coordinator.lastMuted = isMuted

        let unmuteAfterLoad = isMuted ? "false" : "true"
        let safeKey = videoKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? videoKey
        let embedURL = "https://www.youtube-nocookie.com/embed/\(safeKey)?autoplay=1&mute=1&playsinline=1&controls=0&loop=1&playlist=\(safeKey)&modestbranding=1&rel=0&iv_load_policy=3&enablejsapi=1&fs=0&disablekb=1"
        let html = """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
        <meta name="referrer" content="strict-origin-when-cross-origin">
        <style>
        html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: transparent; overflow: hidden; }
        #ytframe { position: absolute; top: 50%; left: 50%; width: 177.78vh; height: 100vh; min-width: 100%; min-height: 56.25vw; transform: translate(-50%, -50%); border: 0; pointer-events: none; }
        </style>
        </head>
        <body>
        <iframe id="ytframe" src="\(embedURL)" referrerpolicy="strict-origin-when-cross-origin" allow="autoplay; encrypted-media; picture-in-picture" allowfullscreen></iframe>
        <script>
        (function() {
            var frame = document.getElementById('ytframe');
            var notified = false;
            function sendCmd(func) {
                if (!frame || !frame.contentWindow) return;
                frame.contentWindow.postMessage(JSON.stringify({event:'command', func:func, args:[]}), '*');
            }
            function notifyPlaying() {
                if (notified) return;
                notified = true;
                if (\(unmuteAfterLoad)) { sendCmd('unMute'); }
                try { window.webkit.messageHandlers.ytState.postMessage('playing'); } catch(e) {}
            }
            window.addEventListener('message', function(e) {
                try {
                    var data = typeof e.data === 'string' ? JSON.parse(e.data) : e.data;
                    if (!data) return;
                    if (data.event === 'onReady') {
                        sendCmd('mute');
                        sendCmd('playVideo');
                    } else if (data.event === 'onStateChange' && data.info === 1) {
                        notifyPlaying();
                    } else if (data.event === 'infoDelivery' && data.info && data.info.playerState === 1) {
                        notifyPlaying();
                    }
                } catch(err) {}
            });
            frame.addEventListener('load', function() {
                if (frame.contentWindow) {
                    frame.contentWindow.postMessage(JSON.stringify({event:'listening', id:1}), '*');
                }
                setTimeout(function() { sendCmd('playVideo'); }, 250);
                setTimeout(function() { sendCmd('playVideo'); }, 900);
            });
        })();
        </script>
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: URL(string: "https://www.youtube-nocookie.com"))
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var lastKey: String = ""
        var lastMuted: Bool = true
        var hasReportedPlaying: Bool = false
        private var revealWorkItem: DispatchWorkItem?
        let onPlaybackStarted: () -> Void

        init(onPlaybackStarted: @escaping () -> Void) {
            self.onPlaybackStarted = onPlaybackStarted
        }

        func cancelRevealTimer() {
            revealWorkItem?.cancel()
            revealWorkItem = nil
        }

        private func markPlaying() {
            guard !hasReportedPlaying else { return }
            hasReportedPlaying = true
            cancelRevealTimer()
            DispatchQueue.main.async {
                self.onPlaybackStarted()
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if let body = message.body as? String, body == "playing" {
                markPlaying()
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            cancelRevealTimer()
            let item = DispatchWorkItem { [weak self] in
                self?.markPlaying()
            }
            revealWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: item)
        }
    }
}
