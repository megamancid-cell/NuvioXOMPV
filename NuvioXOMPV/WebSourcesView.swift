import SwiftUI
import UIKit
import WebKit

struct WebSourcesView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var initialQuery: String? = nil
    var targetMeta: MetaPreview? = nil

    @State private var showAddSheet: Bool = false
    @State private var newName: String = ""
    @State private var newBaseURL: String = ""
    @State private var newSearchTemplate: String = ""
    @State private var quickURL: String = ""
    @State private var activeBrowserSite: WebSourceSite?

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            List {
                if let query = initialQuery, !query.isEmpty {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(store.theme.accent)
                            Text("Searching for: \(query)")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                    }
                    .listRowBackground(store.theme.elevated)
                }

                Section("Open Any Site URL") {
                    HStack(spacing: 10) {
                        TextField("https://example.com", text: $quickURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        Button("Go") {
                            let cleaned = normalizeURL(quickURL)
                            guard !cleaned.isEmpty else { return }
                            let host = URL(string: cleaned)?.host ?? "Web Browser"
                            activeBrowserSite = WebSourceSite(
                                id: "quick:\(cleaned)",
                                name: host,
                                baseURL: cleaned,
                                searchURLTemplate: nil
                            )
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(store.theme.accent)
                        .disabled(quickURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .listRowBackground(store.theme.elevated)
                }

                Section {
                    if store.webSources.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "globe")
                                .font(.system(size: 32))
                                .foregroundStyle(store.theme.accent)
                            Text("No Saved Web Sources")
                                .font(.headline)
                            Text("Save any streaming site (and an optional {query} search URL) to browse in-app and auto-capture .m3u8 or .mp4 streams.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button {
                                newName = ""
                                newBaseURL = ""
                                newSearchTemplate = ""
                                showAddSheet = true
                            } label: {
                                Label("Add Web Source", systemImage: "plus")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(store.theme.accent)
                            .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .listRowBackground(store.theme.elevated)
                    } else {
                        ForEach(store.webSources) { site in
                            Button {
                                activeBrowserSite = site
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "globe")
                                        .font(.title3)
                                        .foregroundStyle(store.theme.accent)
                                        .frame(width: 34, height: 34)
                                        .background(store.theme.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(site.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                        Text(site.baseURL)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                        if let tmpl = site.searchURLTemplate, !tmpl.isEmpty {
                                            Text("Search shortcut enabled")
                                                .font(.caption2.weight(.medium))
                                                .foregroundStyle(store.theme.accent)
                                        }
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    store.removeWebSource(site.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .listRowBackground(store.theme.elevated)
                        }
                    }
                } header: {
                    Text("Saved Web Sources (\(store.webSources.count))")
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Web Sources")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    newName = ""
                    newBaseURL = ""
                    newSearchTemplate = ""
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Section("Site Info") {
                        TextField("Site Name (e.g. MovieSite)", text: $newName)
                        TextField("https://example.com", text: $newBaseURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                    }
                    Section {
                        TextField("https://example.com/search?q={query}", text: $newSearchTemplate)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                    } header: {
                        Text("Optional Search URL Shortcut")
                    } footer: {
                        Text("Use {query} where the movie or show title should be inserted when launching from a Streams sheet.")
                    }
                }
                .navigationTitle("Add Web Source")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showAddSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            let url = normalizeURL(newBaseURL)
                            guard !url.isEmpty else { return }
                            let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                            let tmpl = newSearchTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
                            store.addWebSource(
                                name: name.isEmpty ? (URL(string: url)?.host ?? "Web Source") : name,
                                baseURL: url,
                                searchTemplate: tmpl.isEmpty ? nil : normalizeURL(tmpl)
                            )
                            showAddSheet = false
                        }
                        .disabled(newBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .fullScreenCover(item: $activeBrowserSite) { site in
            WebSourceBrowserView(
                site: site,
                initialQuery: initialQuery,
                targetMeta: targetMeta
            )
            .environmentObject(store)
        }
    }

    private func normalizeURL(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return trimmed
        }
        return "https://\(trimmed)"
    }
}

private struct WebSourceBrowserView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    let site: WebSourceSite
    let initialQuery: String?
    let targetMeta: MetaPreview?

    @State private var currentURLString: String = ""
    @State private var pageTitle: String = ""
    @State private var canGoBack: Bool = false
    @State private var canGoForward: Bool = false
    @State private var isLoadingPage: Bool = true
    @State private var detectedStreams: [DetectedWebStream] = []
    @State private var showStreamsPicker: Bool = false
    @State private var savedLiveToast: String?
    @State private var reloadTrigger: Int = 0
    @State private var backTrigger: Int = 0
    @State private var forwardTrigger: Int = 0

    private var initialURL: URL? {
        if let q = initialQuery, !q.isEmpty,
           let tmpl = site.searchURLTemplate, !tmpl.isEmpty {
            let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q
            let resolved = tmpl.replacingOccurrences(of: "{query}", with: encoded)
            if let u = URL(string: resolved) { return u }
        }
        return URL(string: site.baseURL)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                if isLoadingPage {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(store.theme.accent)
                }

                if let startURL = initialURL {
                    SniffingWKWebView(
                        initialURL: startURL,
                        reloadTrigger: reloadTrigger,
                        backTrigger: backTrigger,
                        forwardTrigger: forwardTrigger,
                        onURLChanged: { urlStr, title, back, forward, loading in
                            currentURLString = urlStr
                            if !title.isEmpty { pageTitle = title }
                            canGoBack = back
                            canGoForward = forward
                            isLoadingPage = loading
                        },
                        onStreamDetected: { stream in
                            if !detectedStreams.contains(where: { $0.url == stream.url }) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    detectedStreams.insert(stream, at: 0)
                                }
                            }
                        }
                    )
                }
            }

            if let toast = savedLiveToast {
                Text(toast)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .xoLiquidGlass(enabled: true, style: store.glassStyle, cornerRadius: 99)
                    .padding(.bottom, detectedStreams.isEmpty ? 28 : 108)
                    .transition(.opacity)
            }

            if let primary = detectedStreams.first {
                detectedStreamsPill(primary: primary)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showStreamsPicker) {
            NavigationStack {
                List(detectedStreams) { stream in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(stream.kind)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(store.theme.accent, in: Capsule())
                            Spacer()
                            Button("Save to Live TV") {
                                store.saveCapturedStreamToLiveTV(
                                    name: pageTitle.isEmpty ? site.name : pageTitle,
                                    url: stream.url,
                                    headers: stream.headers
                                )
                                showStreamsPicker = false
                                showToast("Saved to Live TV (Web Captures)")
                            }
                            .font(.caption.weight(.semibold))
                        }

                        Text(stream.url)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(2)

                        Button {
                            showStreamsPicker = false
                            playDetectedStream(stream)
                        } label: {
                            Label("Play in NuvioXO", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(store.theme.accent)
                    }
                    .padding(.vertical, 4)
                }
                .navigationTitle("Detected Streams (\(detectedStreams.count))")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showStreamsPicker = false }
                    }
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.white.opacity(0.12), in: Circle())
            }

            Button {
                backTrigger += 1
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(canGoBack ? .white : .white.opacity(0.3))
            }
            .disabled(!canGoBack)

            Button {
                forwardTrigger += 1
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(canGoForward ? .white : .white.opacity(0.3))
            }
            .disabled(!canGoForward)

            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(URL(string: currentURLString)?.host ?? site.name)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Button {
                    reloadTrigger += 1
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.10), in: Capsule())

            if !store.webSources.contains(where: { $0.baseURL == site.baseURL }) {
                Button {
                    let saveURL = currentURLString.isEmpty ? site.baseURL : currentURLString
                    store.addWebSource(name: pageTitle.isEmpty ? site.name : pageTitle, baseURL: saveURL, searchTemplate: nil)
                    showToast("Saved Site to Web Sources")
                } label: {
                    Image(systemName: "bookmark.fill")
                        .font(.subheadline)
                        .foregroundStyle(store.theme.accent)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(red: 0.08, green: 0.09, blue: 0.12))
    }

    private func detectedStreamsPill(primary: DetectedWebStream) -> some View {
        HStack(spacing: 12) {
            Button {
                playDetectedStream(primary)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.black)
                        .frame(width: 36, height: 36)
                        .background(store.theme.accent, in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(detectedStreams.count) Stream\(detectedStreams.count == 1 ? "" : "s") Detected · Play")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text(primary.kind)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(store.theme.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(store.theme.accent.opacity(0.16), in: Capsule())
                        }
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                store.saveCapturedStreamToLiveTV(
                    name: pageTitle.isEmpty ? site.name : pageTitle,
                    url: primary.url,
                    headers: primary.headers
                )
                showToast("Saved to Live TV")
            } label: {
                Image(systemName: "tv.badge.wifi")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(8)
                    .background(Color.white.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)

            if detectedStreams.count > 1 {
                Button {
                    showStreamsPicker = true
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(Color.white.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .xoLiquidGlass(enabled: true, style: store.glassStyle, cornerRadius: 24)
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
    }

    private func playDetectedStream(_ stream: DetectedWebStream) {
        let cleaned = stream.url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: cleaned) ?? cleaned.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed).flatMap({ URL(string: $0) }) else {
            return
        }
        let title = targetMeta?.name ?? (pageTitle.isEmpty ? site.name : pageTitle)
        let fallbacks = detectedStreams
            .map { $0.url.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0 != cleaned }
            .compactMap { URL(string: $0) }

        var enrichedHeaders = stream.headers
        if let ref = enrichedHeaders["Referer"], let refURL = URL(string: ref),
           let scheme = refURL.scheme, let host = refURL.host {
            let portSuffix = refURL.port.map { ":\($0)" } ?? ""
            enrichedHeaders["Origin"] = "\(scheme)://\(host)\(portSuffix)"
        }
        enrichedHeaders["Accept"] = "*/*"

        dismiss()
        Task {
            let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies()
            if let host = url.host?.lowercased() {
                let matching = cookies.filter { host.hasSuffix($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")).lowercased()) }
                if !matching.isEmpty {
                    enrichedHeaders["Cookie"] = matching.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
                }
            }
            try? await Task.sleep(nanoseconds: 320_000_000)
            await MainActor.run {
                store.startPlayback(
                    title: title,
                    subtitle: site.name,
                    url: url,
                    headers: enrichedHeaders,
                    fallbackURLs: Array(fallbacks.prefix(3)),
                    qualityBadges: [stream.kind],
                    meta: targetMeta,
                    videoId: targetMeta?.id,
                    season: nil,
                    episode: nil,
                    resumePosition: 0
                )
            }
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeOut(duration: 0.2)) { savedLiveToast = text }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            withAnimation(.easeIn(duration: 0.2)) { savedLiveToast = nil }
        }
    }
}

private struct SniffingWKWebView: UIViewRepresentable {
    let initialURL: URL
    let reloadTrigger: Int
    let backTrigger: Int
    let forwardTrigger: Int
    let onURLChanged: (String, String, Bool, Bool, Bool) -> Void
    let onStreamDetected: (DetectedWebStream) -> Void

    private static let snifferJS = """
    (function() {
        if (window.__nuvioSnifferInstalled) return;
        window.__nuvioSnifferInstalled = true;

        function looksLikeStream(u) {
            if (!u || typeof u !== 'string') return false;
            var low = u.toLowerCase();
            if (low.indexOf('blob:') === 0) return false;
            return low.indexOf('.m3u8') !== -1 || low.indexOf('.mp4') !== -1 || low.indexOf('.m4v') !== -1 || low.indexOf('master.txt') !== -1;
        }

        function report(u) {
            if (!looksLikeStream(u)) return;
            try {
                var abs = new URL(u, window.location.href).href;
                window.webkit.messageHandlers.streamSniffer.postMessage({
                    url: abs,
                    referer: window.location.href,
                    ua: navigator.userAgent
                });
            } catch(e) {}
        }

        var origFetch = window.fetch;
        window.fetch = function(input, init) {
            try {
                var u = (typeof input === 'string') ? input : (input && input.url);
                report(u);
            } catch(e) {}
            return origFetch.apply(this, arguments);
        };

        var origOpen = XMLHttpRequest.prototype.open;
        XMLHttpRequest.prototype.open = function(method, url) {
            try { report(url); } catch(e) {}
            return origOpen.apply(this, arguments);
        };

        setInterval(function() {
            try {
                var vids = document.querySelectorAll('video, source');
                for (var i = 0; i < vids.length; i++) {
                    report(vids[i].currentSrc || vids[i].src || vids[i].getAttribute('src'));
                }
            } catch(e) {}
        }, 1200);
    })();
    """

    func makeCoordinator() -> Coordinator {
        Coordinator(onURLChanged: onURLChanged, onStreamDetected: onStreamDetected)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let script = WKUserScript(source: Self.snifferJS, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        config.userContentController.addUserScript(script)
        config.userContentController.add(context.coordinator, name: "streamSniffer")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.load(URLRequest(url: initialURL))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.lastReload != reloadTrigger {
            context.coordinator.lastReload = reloadTrigger
            uiView.reload()
        }
        if context.coordinator.lastBack != backTrigger {
            context.coordinator.lastBack = backTrigger
            if uiView.canGoBack { uiView.goBack() }
        }
        if context.coordinator.lastForward != forwardTrigger {
            context.coordinator.lastForward = forwardTrigger
            if uiView.canGoForward { uiView.goForward() }
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let onURLChanged: (String, String, Bool, Bool, Bool) -> Void
        let onStreamDetected: (DetectedWebStream) -> Void
        var lastReload: Int = 0
        var lastBack: Int = 0
        var lastForward: Int = 0

        init(
            onURLChanged: @escaping (String, String, Bool, Bool, Bool) -> Void,
            onStreamDetected: @escaping (DetectedWebStream) -> Void
        ) {
            self.onURLChanged = onURLChanged
            self.onStreamDetected = onStreamDetected
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let dict = message.body as? [String: Any],
                  let url = dict["url"] as? String else { return }
            let referer = dict["referer"] as? String ?? ""
            let ua = dict["ua"] as? String ?? ""
            let low = url.lowercased()
            let kind = low.contains(".m3u8") ? "HLS (.m3u8)" : (low.contains(".mp4") ? "MP4" : "Video")
            var headers: [String: String] = [:]
            if !referer.isEmpty { headers["Referer"] = referer }
            if !ua.isEmpty { headers["User-Agent"] = ua }
            let stream = DetectedWebStream(id: url, url: url, title: kind, kind: kind, headers: headers)
            Task { @MainActor in
                self.onStreamDetected(stream)
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            let urlStr = webView.url?.absoluteString ?? ""
            let title = webView.title ?? ""
            let back = webView.canGoBack
            let fwd = webView.canGoForward
            Task { @MainActor in
                self.onURLChanged(urlStr, title, back, fwd, true)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let urlStr = webView.url?.absoluteString ?? ""
            let title = webView.title ?? ""
            let back = webView.canGoBack
            let fwd = webView.canGoForward
            Task { @MainActor in
                self.onURLChanged(urlStr, title, back, fwd, false)
            }
        }
    }
}
