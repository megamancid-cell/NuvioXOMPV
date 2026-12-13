import Foundation
import JavaScriptCore

final class PluginRuntimeService: @unchecked Sendable {
    static let shared = PluginRuntimeService()

    private let session: URLSession
    private let scriptCache = NSCache<NSString, NSString>()

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 9
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
        ]
        self.session = URLSession(configuration: config)
    }

    // MARK: - Repository Manifest Fetching

    func fetchRepositoryManifest(from rawURL: String) async throws -> PluginRepository {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.cannotDecodeContentData)
        }

        let baseDirURL = url.deletingLastPathComponent()
        let repoName = (json["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? url.host
            ?? "Plugin Repository"
        let repoVersion = (json["version"] as? String) ?? "1.0.0"
        let repoDesc = json["description"] as? String
        let repoId = trimmed

        let rawEntries = (json["scrapers"] as? [[String: Any]])
            ?? (json["providers"] as? [[String: Any]])
            ?? (json["plugins"] as? [[String: Any]])
            ?? []

        var providers: [PluginProvider] = []
        for entry in rawEntries {
            let pid = (entry["id"] as? String)
                ?? (entry["name"] as? String)?.lowercased().replacingOccurrences(of: " ", with: "-")
                ?? UUID().uuidString
            let pname = (entry["name"] as? String) ?? pid
            let pdesc = (entry["description"] as? String) ?? "Nuvio scraper provider"
            let pver = (entry["version"] as? String) ?? repoVersion
            let types = (entry["supportedTypes"] as? [String])
                ?? (entry["types"] as? [String])
                ?? ["movie", "tv"]
            let icon = entry["icon"] as? String ?? entry["logo"] as? String
            let disabled = (entry["disabled"] as? Bool) ?? false

            let rawScriptPath = (entry["filename"] as? String)
                ?? (entry["url"] as? String)
                ?? (entry["scriptUrl"] as? String)
                ?? (entry["file"] as? String)
                ?? "\(pid).js"

            let resolvedScriptURL: String
            if rawScriptPath.hasPrefix("http://") || rawScriptPath.hasPrefix("https://") {
                resolvedScriptURL = rawScriptPath
            } else {
                let cleanRel = rawScriptPath.hasPrefix("./") ? String(rawScriptPath.dropFirst(2)) : rawScriptPath
                resolvedScriptURL = baseDirURL.appendingPathComponent(cleanRel).absoluteString
            }

            providers.append(
                PluginProvider(
                    id: "\(repoId)::\(pid)",
                    providerId: pid,
                    repoId: repoId,
                    repoName: repoName,
                    name: pname,
                    description: pdesc,
                    version: pver,
                    supportedTypes: types,
                    scriptURL: resolvedScriptURL,
                    iconURL: icon,
                    enabled: !disabled
                )
            )
        }

        return PluginRepository(
            id: repoId,
            name: repoName,
            version: repoVersion,
            manifestURL: trimmed,
            description: repoDesc,
            providers: providers,
            updatedAt: Date()
        )
    }

    // MARK: - Script Fetching & Caching

    func clearScriptCache() {
        scriptCache.removeAllObjects()
    }

    private func fetchScript(urlString: String) async -> String? {
        if let cached = scriptCache.object(forKey: urlString as NSString) {
            return cached as String
        }

        guard let url = URL(string: urlString) else { return nil }
        guard let (data, resp) = try? await session.data(from: url),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let text = String(data: data, encoding: .utf8),
              !text.isEmpty else {
            return nil
        }

        scriptCache.setObject(text as NSString, forKey: urlString as NSString)
        return text
    }

    // MARK: - JavaScriptCore Execution

    func executeProvider(
        _ provider: PluginProvider,
        tmdbId: String,
        mediaType: String,
        season: Int?,
        episode: Int?
    ) async -> [StreamItem] {
        guard let script = await fetchScript(urlString: provider.scriptURL) else {
            return []
        }

        let lower = mediaType.lowercased()
        let normalizedType = (lower == "series" || lower == "tv" || (lower == "anime" && (season != nil || episode != nil))) ? "tv" : "movie"
        let cleanTMDB = tmdbId.replacingOccurrences(of: "tmdb:", with: "")

        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let items = self.runJSSync(
                    script: script,
                    provider: provider,
                    tmdbId: cleanTMDB,
                    mediaType: normalizedType,
                    season: season,
                    episode: episode
                )
                continuation.resume(returning: items)
            }
        }
    }

    private func runJSSync(
        script: String,
        provider: PluginProvider,
        tmdbId: String,
        mediaType: String,
        season: Int?,
        episode: Int?
    ) -> [StreamItem] {
        guard let vm = JSVirtualMachine(),
              let ctx = JSContext(virtualMachine: vm) else {
            return []
        }

        ctx.exceptionHandler = { _, _ in }

        // Native HTTP bridge for fetch() / axios (supports GET/POST + body + response headers)
        let nativeFetch: @convention(block) (String, String?, JSValue?, String?) -> [String: Any] = { urlStr, method, headersVal, bodyStrArg in
            guard let url = URL(string: urlStr) else {
                return ["ok": false, "status": 0, "body": "", "url": urlStr, "headers": [String: String](), "error": "Invalid URL"]
            }
            var req = URLRequest(url: url, timeoutInterval: 8)
            req.httpMethod = method ?? "GET"
            if let hdrDict = headersVal?.toDictionary() as? [String: Any] {
                for (k, v) in hdrDict {
                    if let sv = v as? String {
                        req.setValue(sv, forHTTPHeaderField: k)
                    }
                }
            }
            if let bodyStrArg, !bodyStrArg.isEmpty, req.httpMethod != "GET", req.httpMethod != "HEAD" {
                req.httpBody = bodyStrArg.data(using: .utf8)
            }
            if req.value(forHTTPHeaderField: "User-Agent") == nil {
                req.setValue(
                    "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148",
                    forHTTPHeaderField: "User-Agent"
                )
            }

            let sem = DispatchSemaphore(value: 0)
            var statusCode = 0
            var bodyStr = ""
            var errStr = ""
            var finalURL = urlStr
            var respHeaders: [String: String] = [:]

            let task = self.session.dataTask(with: req) { data, resp, err in
                if let err { errStr = err.localizedDescription }
                if let http = resp as? HTTPURLResponse {
                    statusCode = http.statusCode
                    finalURL = http.url?.absoluteString ?? urlStr
                    for (k, v) in http.allHeaderFields {
                        if let ks = k as? String, let vs = v as? String {
                            respHeaders[ks.lowercased()] = vs
                        }
                    }
                }
                if let data {
                    bodyStr = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
                }
                sem.signal()
            }
            task.resume()
            _ = sem.wait(timeout: .now() + 8)

            return [
                "ok": (200...299).contains(statusCode),
                "status": statusCode,
                "body": bodyStr,
                "url": finalURL,
                "headers": respHeaders,
                "error": errStr
            ]
        }

        ctx.setObject(nativeFetch, forKeyedSubscript: "__nuvioNativeFetch" as NSString)

        let semaphore = DispatchSemaphore(value: 0)
        var collectedRaw: [[String: Any]] = []

        let finishCallback: @convention(block) (JSValue?) -> Void = { val in
            if let arr = val?.toArray() as? [[String: Any]] {
                collectedRaw = arr
            } else if let dict = val?.toDictionary() as? [String: Any],
                      let streams = dict["streams"] as? [[String: Any]] {
                collectedRaw = streams
            }
            semaphore.signal()
        }
        ctx.setObject(finishCallback, forKeyedSubscript: "__nuvioFinish" as NSString)

        let atobBlock: @convention(block) (String) -> String = { input in
            var clean = input
                .replacingOccurrences(of: "-", with: "+")
                .replacingOccurrences(of: "_", with: "/")
                .components(separatedBy: .whitespacesAndNewlines)
                .joined()
            let rem = clean.count % 4
            if rem > 0 { clean += String(repeating: "=", count: 4 - rem) }
            guard let data = Data(base64Encoded: clean),
                  let str = String(data: data, encoding: .utf8) else { return "" }
            return str
        }
        let btoaBlock: @convention(block) (String) -> String = { input in
            Data(input.utf8).base64EncodedString()
        }
        ctx.setObject(atobBlock, forKeyedSubscript: "atob" as NSString)
        ctx.setObject(btoaBlock, forKeyedSubscript: "btoa" as NSString)

        let preamble = """
        var global = this;
        var globalThis = this;
        var module = { exports: {} };
        var exports = module.exports;
        var console = { log: function(){}, warn: function(){}, error: function(){}, info: function(){} };
        function setTimeout(fn, ms) { try { fn(); } catch(e) {} return 0; }
        function clearTimeout(id) {}
        function URLSearchParams(init) {
            this._pairs = [];
            if (typeof init === 'string') {
                var s = init.charAt(0) === '?' ? init.slice(1) : init;
                if (s) {
                    var parts = s.split('&');
                    for (var i = 0; i < parts.length; i++) {
                        var kv = parts[i].split('=');
                        this._pairs.push([decodeURIComponent(kv[0] || ''), decodeURIComponent((kv.slice(1).join('=')) || '')]);
                    }
                }
            } else if (init && typeof init === 'object') {
                var keys = Object.keys(init);
                for (var j = 0; j < keys.length; j++) {
                    this._pairs.push([keys[j], String(init[keys[j]])]);
                }
            }
        }
        URLSearchParams.prototype.get = function(k) {
            for (var i = 0; i < this._pairs.length; i++) { if (this._pairs[i][0] === k) return this._pairs[i][1]; }
            return null;
        };
        URLSearchParams.prototype.set = function(k, v) {
            for (var i = 0; i < this._pairs.length; i++) { if (this._pairs[i][0] === k) { this._pairs[i][1] = String(v); return; } }
            this._pairs.push([k, String(v)]);
        };
        URLSearchParams.prototype.append = function(k, v) { this._pairs.push([k, String(v)]); };
        URLSearchParams.prototype.toString = function() {
            return this._pairs.map(function(p) { return encodeURIComponent(p[0]) + '=' + encodeURIComponent(p[1]); }).join('&');
        };
        function URL(str, base) {
            var full = String(str || '');
            if (base && !/^[a-zA-Z][a-zA-Z0-9+.-]*:\\/\\//.test(full)) {
                var b = String(base);
                if (full.charAt(0) === '/') {
                    var mB = b.match(/^([a-zA-Z]+:\\/\\/[^\\/]+)/);
                    full = (mB ? mB[1] : '') + full;
                } else {
                    full = b.replace(/\\/[^\\/]*$/, '/') + full;
                }
            }
            var m = full.match(/^([a-zA-Z]+:)?\\/\\/([^\\/?#]+)([^?#]*)(\\?[^#]*)?(#.*)?$/);
            this.href = full;
            this.protocol = (m && m[1]) || 'https:';
            this.host = (m && m[2]) || '';
            this.hostname = this.host.split(':')[0];
            this.port = this.host.split(':')[1] || '';
            this.origin = this.protocol + '//' + this.host;
            this.pathname = (m && m[3]) || '/';
            this.search = (m && m[4]) || '';
            this.hash = (m && m[5]) || '';
            this.searchParams = new URLSearchParams(this.search);
        }
        URL.prototype.toString = function() { return this.href; };
        function TextEncoder() {}
        TextEncoder.prototype.encode = function(str) {
            var s = unescape(encodeURIComponent(String(str || '')));
            var arr = [];
            for (var i = 0; i < s.length; i++) arr.push(s.charCodeAt(i));
            return arr;
        };
        function TextDecoder() {}
        TextDecoder.prototype.decode = function(arr) {
            if (!arr) return '';
            var s = '';
            for (var i = 0; i < arr.length; i++) s += String.fromCharCode(arr[i]);
            try { return decodeURIComponent(escape(s)); } catch(e) { return s; }
        };
        var Buffer = {
            from: function(str, enc) {
                if (enc === 'base64' || enc === 'base64url') {
                    return { toString: function() { return atob(String(str)); } };
                }
                return { toString: function(outEnc) { return (outEnc === 'base64' || outEnc === 'base64url') ? btoa(String(str)) : String(str); } };
            }
        };
        function fetch(url, opts) {
            opts = opts || {};
            var bodyStr = '';
            if (opts.body !== undefined && opts.body !== null) {
                bodyStr = (typeof opts.body === 'string') ? opts.body : String(opts.body);
            }
            var res = __nuvioNativeFetch(String(url), opts.method || 'GET', opts.headers || {}, bodyStr);
            var hdrs = res.headers || {};
            var respObj = {
                ok: !!res.ok,
                status: res.status || 0,
                url: res.url || String(url),
                headers: {
                    get: function(k) { return hdrs[String(k || '').toLowerCase()] || null; }
                },
                text: function() { return Promise.resolve(res.body || ''); },
                json: function() {
                    try { return Promise.resolve(JSON.parse(res.body || '{}')); }
                    catch(e) { return Promise.reject(e); }
                }
            };
            return Promise.resolve(respObj);
        }
        function __nuvioAxiosCall(cfg) {
            cfg = cfg || {};
            var method = String(cfg.method || 'GET').toUpperCase();
            var url = String(cfg.url || '');
            if (cfg.params && typeof cfg.params === 'object') {
                var qs = new URLSearchParams(cfg.params).toString();
                if (qs) url += (url.indexOf('?') >= 0 ? '&' : '?') + qs;
            }
            var bodyStr = '';
            if (cfg.data !== undefined && cfg.data !== null) {
                bodyStr = (typeof cfg.data === 'string') ? cfg.data : JSON.stringify(cfg.data);
            }
            var res = __nuvioNativeFetch(url, method, cfg.headers || {}, bodyStr);
            var parsed = res.body || '';
            try { parsed = JSON.parse(parsed); } catch(e) {}
            return Promise.resolve({ status: res.status, data: parsed, headers: res.headers || {} });
        }
        var axios = function(cfg) { return __nuvioAxiosCall(cfg); };
        axios.request = function(cfg) { return __nuvioAxiosCall(cfg); };
        axios.get = function(url, cfg) {
            cfg = cfg || {};
            cfg.url = url;
            cfg.method = 'GET';
            return __nuvioAxiosCall(cfg);
        };
        axios.post = function(url, data, cfg) {
            cfg = cfg || {};
            cfg.url = url;
            cfg.data = data;
            cfg.method = 'POST';
            return __nuvioAxiosCall(cfg);
        };
        axios.create = function() { return axios; };
        var cheerio = {
            load: function(html) {
                var raw = String(html || '');
                function queryRaw(source, sel) {
                    if (!sel) return [];
                    var s = String(sel).trim();
                    var parts = s.split(/\\s+/);
                    var last = parts[parts.length - 1] || '';
                    var tagMatch = last.match(/^([a-zA-Z0-9]+)/);
                    var tag = tagMatch ? tagMatch[1] : '[a-zA-Z0-9]+';
                    var clsMatch = last.match(/\\.([a-zA-Z0-9_-]+)/);
                    var idMatch = last.match(/#([a-zA-Z0-9_-]+)/);
                    var re = new RegExp('<' + tag + '([^>]*)>([\\\\s\\\\S]*?)<\\/' + tag + '>', 'gi');
                    var out = [];
                    var m;
                    while ((m = re.exec(source)) !== null) {
                        var attrs = m[1] || '';
                        if (clsMatch && attrs.indexOf(clsMatch[1]) === -1) continue;
                        if (idMatch && attrs.indexOf(idMatch[1]) === -1) continue;
                        out.push(m[0]);
                    }
                    return out;
                }
                function makeSelection(items) {
                    return {
                        length: items.length,
                        each: function(fn) { for (var i = 0; i < items.length; i++) fn(i, items[i]); return this; },
                        map: function(fn) { var out = []; for (var i = 0; i < items.length; i++) out.push(fn(i, items[i])); return { get: function(){ return out; } }; },
                        find: function(sel) {
                            var found = [];
                            for (var i = 0; i < items.length; i++) found = found.concat(queryRaw(items[i], sel));
                            return makeSelection(found);
                        },
                        first: function() { return makeSelection(items.slice(0, 1)); },
                        last: function() { return makeSelection(items.length ? [items[items.length - 1]] : []); },
                        eq: function(i) { return makeSelection(items[i] ? [items[i]] : []); },
                        text: function() { return items.map(function(s){ return String(s).replace(/<[^>]+>/g, ''); }).join(' ').trim(); },
                        html: function() { return items[0] ? String(items[0]).replace(/^<[^>]+>|<\\/[^>]+>$/g, '') : ''; },
                        val: function() { return this.attr('value') || ''; },
                        attr: function(name) {
                            if (!items[0]) return undefined;
                            var m = String(items[0]).match(new RegExp(name + '=[\"\\']([^\"\\']*)[\"\\']', 'i'));
                            return m ? m[1] : undefined;
                        }
                    };
                }
                return function(sel) {
                    if (!sel) return makeSelection([]);
                    if (typeof sel === 'string' && sel.trim().charAt(0) === '<') return makeSelection([sel]);
                    if (Array.isArray(sel)) return makeSelection(sel);
                    return makeSelection(queryRaw(raw, sel));
                };
            }
        };
        function require(name) {
            if (name === 'cheerio') return cheerio;
            if (name === 'axios') return axios;
            return {};
        }
        """

        ctx.evaluateScript(preamble)
        ctx.evaluateScript(script)

        let seasonArg = season.map { String($0) } ?? "null"
        let episodeArg = episode.map { String($0) } ?? "null"
        let invokeJS = """
        (function() {
            var fn = (typeof module !== 'undefined' && module.exports && typeof module.exports.getStreams === 'function')
                ? module.exports.getStreams
                : ((typeof module !== 'undefined' && module.exports && module.exports.default && typeof module.exports.default.getStreams === 'function')
                    ? module.exports.default.getStreams
                    : (typeof getStreams === 'function' ? getStreams : null));
            if (!fn) { __nuvioFinish([]); return; }
            try {
                var result = fn('\(tmdbId)', '\(mediaType)', \(seasonArg), \(episodeArg));
                if (result && typeof result.then === 'function') {
                    result.then(function(res) { __nuvioFinish(res || []); })
                          .catch(function() { __nuvioFinish([]); });
                } else {
                    __nuvioFinish(result || []);
                }
            } catch(e) {
                __nuvioFinish([]);
            }
        })();
        """
        ctx.evaluateScript(invokeJS)
        _ = semaphore.wait(timeout: .now() + 14)

        return collectedRaw.compactMap { raw -> StreamItem? in
            let urlStr = (raw["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let urlStr, !urlStr.isEmpty else { return nil }

            let title = (raw["title"] as? String) ?? (raw["name"] as? String) ?? provider.name
            let quality = (raw["quality"] as? String) ?? ""
            let size = (raw["size"] as? String) ?? ""
            let descParts = [raw["name"] as? String, quality, size].compactMap { $0?.isEmpty == false ? $0 : nil }
            let desc = descParts.isEmpty ? nil : descParts.joined(separator: " • ")

            var hints: StreamBehaviorHints? = nil
            if let rawHdrs = raw["headers"] as? [String: Any], !rawHdrs.isEmpty {
                var hdrs: [String: String] = [:]
                for (k, v) in rawHdrs { hdrs[k] = "\(v)" }
                hints = StreamBehaviorHints(proxyHeaders: StreamBehaviorHints.ProxyHeaders(request: hdrs), headers: hdrs)
            }

            var subs: [StreamSubtitle]? = nil
            if let rawSubs = raw["subtitles"] as? [[String: Any]] {
                let parsed = rawSubs.compactMap { s -> StreamSubtitle? in
                    guard let su = s["url"] as? String, !su.isEmpty else { return nil }
                    return StreamSubtitle(url: su, lang: s["lang"] as? String ?? "eng")
                }
                if !parsed.isEmpty { subs = parsed }
            }

            return StreamItem(
                name: "\(provider.name)\(quality.isEmpty ? "" : " • \(quality)")",
                title: title,
                description: desc,
                url: urlStr,
                subtitles: subs,
                behaviorHints: hints,
                addonName: provider.name,
                sourceTag: provider.name,
                repoName: provider.repoName
            )
        }
    }
}
