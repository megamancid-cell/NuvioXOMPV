import Foundation

actor StremioAddonClient {
    static let shared = StremioAddonClient()

    private let session: URLSession
    private let decoder: JSONDecoder

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 7
        config.timeoutIntervalForResource = 11
        config.waitsForConnectivity = false
        config.httpAdditionalHeaders = [
            "Accept": "application/json",
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
        ]
        self.session = URLSession(configuration: config)
        self.decoder = JSONDecoder()
    }

    static func normalizeManifestURL(_ raw: String) -> String? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("stremio://") {
            trimmed = "https://" + trimmed.dropFirst("stremio://".count)
        } else if !trimmed.hasPrefix("http://") && !trimmed.hasPrefix("https://") {
            trimmed = "https://" + trimmed
        }
        let parts = trimmed.components(separatedBy: "?")
        let cleanPath = parts[0].trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let base = cleanPath.lowercased().hasSuffix(".json")
            ? cleanPath
            : cleanPath + "/manifest.json"
        if parts.count > 1 && !parts[1].isEmpty {
            return "\(base)?\(parts[1])"
        }
        return base
    }

    func fetchManifest(from rawURL: String) async throws -> AddonManifest {
        guard let normalized = Self.normalizeManifestURL(rawURL),
              let url = URL(string: normalized) else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(from: url)
        try validateHTTP(response)
        return try decoder.decode(AddonManifest.self, from: data)
    }

    func fetchCatalog(
        addon: ManagedAddon,
        type: String,
        catalogId: String,
        extraPath: String? = nil
    ) async throws -> [MetaPreview] {
        let encodedId = catalogId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? catalogId
        let suffix = (extraPath?.isEmpty == false)
            ? "/catalog/\(type)/\(encodedId)/\(extraPath!).json\(addon.querySuffix)"
            : "/catalog/\(type)/\(encodedId).json\(addon.querySuffix)"
        guard let url = URL(string: addon.baseURL + suffix) else { throw URLError(.badURL) }
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse,
           !(200...299).contains(http.statusCode),
           addon.baseURL.lowercased().hasSuffix("/home") {
            let trimmedBase = String(addon.baseURL.dropLast("/home".count))
            if let fallbackURL = URL(string: trimmedBase + suffix) {
                let (fbData, fbResp) = try await session.data(from: fallbackURL)
                try validateHTTP(fbResp)
                return try decoder.decode(CatalogResponse.self, from: fbData).metas
            }
        }
        try validateHTTP(response)
        return try decoder.decode(CatalogResponse.self, from: data).metas
    }

    func fetchMeta(
        addon: ManagedAddon,
        type: String,
        id: String
    ) async throws -> MetaDetails {
        let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let path = "\(addon.baseURL)/meta/\(type)/\(encodedId).json\(addon.querySuffix)"
        guard let url = URL(string: path) else { throw URLError(.badURL) }
        let (data, response) = try await session.data(from: url)
        try validateHTTP(response)
        return try decoder.decode(MetaDetailsResponse.self, from: data).meta
    }

    func fetchStreams(
        addon: ManagedAddon,
        type: String,
        id: String
    ) async throws -> [StreamItem] {
        let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let path = "\(addon.baseURL)/stream/\(type)/\(encodedId).json\(addon.querySuffix)"
        guard let url = URL(string: path) else { throw URLError(.badURL) }
        let (data, response) = try await session.data(from: url)
        try validateHTTP(response)
        var items = try decoder.decode(StreamsResponse.self, from: data).streams
        for i in items.indices {
            items[i].addonName = addon.displayTitle
        }
        return items
    }

    func fetchSubtitles(
        addon: ManagedAddon,
        type: String,
        id: String
    ) async throws -> [SubtitleTrack] {
        let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let path = "\(addon.baseURL)/subtitles/\(type)/\(encodedId).json\(addon.querySuffix)"
        guard let url = URL(string: path) else { throw URLError(.badURL) }
        let (data, response) = try await session.data(from: url)
        try validateHTTP(response)
        var tracks = try decoder.decode(SubtitlesResponse.self, from: data).subtitles
        for i in tracks.indices {
            tracks[i].addonName = addon.displayTitle
        }
        return tracks
    }

    func fetchPublicOpenSubtitles(type: String, id: String) async -> [SubtitleTrack] {
        let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let path = "https://opensubtitles-v3.strem.io/subtitles/\(type)/\(encodedId).json"
        guard let url = URL(string: path),
              let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              var tracks = try? decoder.decode(SubtitlesResponse.self, from: data).subtitles else {
            return []
        }
        for i in tracks.indices {
            tracks[i].addonName = "OpenSubtitles v3"
        }
        return tracks
    }

    func fetchM3UChannels(from rawURL: String) async throws -> [LiveChannel] {
        guard let url = URL(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(from: url)
        try validateHTTP(response)
        guard let text = String(data: data, encoding: .utf8) else { return [] }
        return Self.parseM3U(text)
    }

    static func extractM3UHeaderEPGURL(_ content: String) -> String? {
        guard let firstLine = content.components(separatedBy: .newlines).first(where: { $0.contains("#EXTM3U") }) else {
            return nil
        }
        return extractAttribute("url-tvg", from: firstLine) ?? extractAttribute("x-tvg-url", from: firstLine)
    }

    static func parseM3U(_ content: String) -> [LiveChannel] {
        let lines = content.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        var channels: [LiveChannel] = []
        var pendingName: String?
        var pendingGroup: String = "General"
        var pendingLogo: String?
        var pendingTvgId: String?
        var pendingHeaders: [String: String] = [:]

        for line in lines where !line.isEmpty {
            if line.hasPrefix("#EXTINF:") {
                pendingTvgId = extractAttribute("tvg-id", from: line)
                pendingLogo = extractAttribute("tvg-logo", from: line)
                pendingGroup = extractAttribute("group-title", from: line) ?? "General"
                pendingHeaders = [:]
                if let commaIndex = line.lastIndex(of: ",") {
                    pendingName = String(line[line.index(after: commaIndex)...]).trimmingCharacters(in: .whitespaces)
                }
            } else if line.hasPrefix("#EXTVLCOPT:") {
                let opt = String(line.dropFirst("#EXTVLCOPT:".count))
                if opt.lowercased().hasPrefix("http-user-agent=") {
                    let ua = String(opt.dropFirst("http-user-agent=".count)).trimmingCharacters(in: .whitespaces)
                    if !ua.isEmpty { pendingHeaders["User-Agent"] = ua }
                } else if opt.lowercased().hasPrefix("http-referrer=") {
                    let ref = String(opt.dropFirst("http-referrer=".count)).trimmingCharacters(in: .whitespaces)
                    if !ref.isEmpty { pendingHeaders["Referer"] = ref }
                }
            } else if !line.hasPrefix("#") {
                if let name = pendingName, !name.isEmpty {
                    channels.append(
                        LiveChannel(
                            id: "\(name)|\(line)",
                            name: name,
                            group: pendingGroup,
                            streamURL: line,
                            logoURL: pendingLogo,
                            tvgId: pendingTvgId,
                            headers: pendingHeaders
                        )
                    )
                }
                pendingName = nil
                pendingGroup = "General"
                pendingLogo = nil
                pendingTvgId = nil
                pendingHeaders = [:]
            }
        }
        return channels
    }

    func fetchEPGPrograms(from rawURL: String, matchingIds: Set<String>) async -> [String: [EPGProgram]] {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !matchingIds.isEmpty, let url = URL(string: trimmed) else {
            return [:]
        }
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else {
            return [:]
        }
        let lowerTargets = Set(matchingIds.map { $0.lowercased() })
        let delegate = XMLTVGuideParser(targetChannelIds: lowerTargets)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.programsByChannel
    }

    private static func extractAttribute(_ key: String, from line: String) -> String? {
        let pattern = "\(key)=\"([^\"]*)\""
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let range = Range(match.range(at: 1), in: line) else {
            return nil
        }
        let value = String(line[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func validateHTTP(_ response: URLResponse) throws {
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
    }
}


private final class XMLTVGuideParser: NSObject, XMLParserDelegate {
    private let targetChannelIds: Set<String>
    var programsByChannel: [String: [EPGProgram]] = [:]

    private let windowStart = Date().addingTimeInterval(-3600)
    private let windowEnd = Date().addingTimeInterval(12 * 3600)
    private let df1: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMddHHmmss Z"
        return f
    }()
    private let df2: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyyMMddHHmmss"
        return f
    }()

    private var currentChannel: String?
    private var currentStart: Date?
    private var currentStop: Date?
    private var currentTitle: String = ""
    private var currentDesc: String = ""
    private var currentElement: String = ""
    private var isInProgramme: Bool = false

    init(targetChannelIds: Set<String>) {
        self.targetChannelIds = targetChannelIds
    }

    private func parseDate(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let d = df1.date(from: s) { return d }
        let prefix14 = String(s.prefix(14))
        return df2.date(from: prefix14)
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName
        if elementName == "programme" {
            let cid = (attributeDict["channel"] ?? "").lowercased()
            if targetChannelIds.contains(cid),
               let start = parseDate(attributeDict["start"]),
               let stop = parseDate(attributeDict["stop"]),
               stop >= windowStart, start <= windowEnd {
                isInProgramme = true
                currentChannel = cid
                currentStart = start
                currentStop = stop
                currentTitle = ""
                currentDesc = ""
            } else {
                isInProgramme = false
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard isInProgramme else { return }
        if currentElement == "title" {
            currentTitle += string
        } else if currentElement == "desc" {
            currentDesc += string
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "programme", isInProgramme,
           let cid = currentChannel, let start = currentStart, let stop = currentStop {
            let cleanTitle = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanTitle.isEmpty {
                let cleanDesc = currentDesc.trimmingCharacters(in: .whitespacesAndNewlines)
                let prog = EPGProgram(
                    channelId: cid,
                    title: cleanTitle,
                    description: cleanDesc.isEmpty ? nil : cleanDesc,
                    start: start,
                    stop: stop
                )
                programsByChannel[cid, default: []].append(prog)
            }
            isInProgramme = false
        }
        currentElement = ""
    }
}
