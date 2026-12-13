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
            let js = isMuted ? "if(window.ytp){ytp.mute();}" : "if(window.ytp){ytp.unMute();}"
            uiView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func loadVideo(in webView: WKWebView, context: Context) {
        context.coordinator.lastKey = videoKey
        context.coordinator.lastMuted = isMuted
        let unmuteAfterPlay = isMuted ? "false" : "true"
        let html = """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
        <style>
        html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: transparent; overflow: hidden; }
        #player { position: absolute; top: 50%; left: 50%; width: 177.78vh; height: 100vh; min-width: 100%; min-height: 56.25vw; transform: translate(-50%, -50%); border: 0; pointer-events: none; }
        </style>
        </head>
        <body>
        <div id="player"></div>
        <script src="https://www.youtube.com/iframe_api"></script>
        <script>
        var ytp;
        function onYouTubeIframeAPIReady() {
            ytp = new YT.Player('player', {
                videoId: '\(videoKey)',
                playerVars: {
                    autoplay: 1,
                    mute: 1,
                    controls: 0,
                    playsinline: 1,
                    loop: 1,
                    playlist: '\(videoKey)',
                    modestbranding: 1,
                    rel: 0,
                    iv_load_policy: 3,
                    fs: 0,
                    origin: 'https://www.youtube.com'
                },
                events: {
                    onReady: function(e) {
                        e.target.mute();
                        e.target.playVideo();
                        setTimeout(function() {
                            if (ytp && ytp.getPlayerState && ytp.getPlayerState() !== 1) {
                                ytp.mute();
                                ytp.playVideo();
                            }
                        }, 650);
                    },
                    onStateChange: function(e) {
                        if (e.data === 1) {
                            if (\(unmuteAfterPlay)) { try { e.target.unMute(); } catch(err) {} }
                            window.webkit.messageHandlers.ytState.postMessage('playing');
                        }
                    }
                }
            });
        }
        </script>
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: URL(string: "https://www.youtube.com"))
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        var lastKey: String = ""
        var lastMuted: Bool = true
        let onPlaybackStarted: () -> Void

        init(onPlaybackStarted: @escaping () -> Void) {
            self.onPlaybackStarted = onPlaybackStarted
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if let body = message.body as? String, body == "playing" {
                DispatchQueue.main.async {
                    self.onPlaybackStarted()
                }
            }
        }
    }
}
