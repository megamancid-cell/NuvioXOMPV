import SwiftUI
import UIKit
import AVKit
import AVFoundation
import CoreVideo
import Combine
import WebKit
import MediaPlayer

private enum PlayerPopoverPanel: Equatable {
    case none
    case subtitles
    case subtitleLanguage(String)
    case subtitleSettings
    case audio
    case streams
    case episodes
    case more
}

private enum VideoGravityMode: String, CaseIterable, Identifiable {
    case fit = "Fit"
    case fill = "Fill"
    case stretch = "Stretch"
    var id: String { rawValue }
    var avGravity: AVLayerVideoGravity {
        switch self {
        case .fit: return .resizeAspect
        case .fill: return .resizeAspectFill
        case .stretch: return .resize
        }
    }
    var mpvResizeMode: Int {
        switch self {
        case .fit: return 0
        case .fill: return 2
        case .stretch: return 1
        }
    }
}

private enum ActiveDragAxis {
    case horizontal
    case brightness
    case volume
}

struct SubtitleCue: Identifiable {
    let id = UUID()
    let start: Double
    let end: Double
    let text: String
}

@MainActor
struct HLSQualityVariant: Identifiable, Hashable {
    let id: String
    let label: String
    let url: URL
    let bandwidth: Int
}

final class PlayerController: ObservableObject {
    @Published var player: AVPlayer?
    @Published var mpvController: MPVPlayerViewController?
    @Published var isBuffering: Bool = true
    @Published var isPlaying: Bool = false
    @Published var currentSeconds: Double = 0
    @Published var durationSeconds: Double = 0
    @Published var playbackError: String?
    @Published var bitrateText: String = "Auto"
    @Published var availableAudioTracks: [String] = ["English • Original"]
    @Published var embeddedSubtitleNames: [String] = []
    @Published var externalSubtitles: [SubtitleTrack] = []
    @Published var activeSubtitleCueText: String?
    @Published var playbackRate: Float = 1.0
    @Published var bufferedSeconds: Double = 0

    var currentURLIndex: Int = 0
    var subtitleSyncOffset: Double = 0
    var stripSDH: Bool = false

    private var subtitleCues: [SubtitleCue] = []
    private var allURLs: [URL] = []
    private var headers: [String: String] = [:]
    private var defaultSpeed: Float = 1.0
    private var volumeMultiplier: Float = 1.0
    private var resumePosition: Double = 0
    @Published var hasReachedEnd: Bool = false
    @Published var subtitleStatusMessage: String?
    @Published var failoverNotice: String?
    @Published var isPiPActive: Bool = false
    @Published var scrubPreviewImage: UIImage?
    @Published var hlsVariants: [HLSQualityVariant] = []
    @Published var selectedHLSVariantId: String? = nil
    private var hlsSourceURL: URL?
    private var hlsSourceHeaders: [String: String] = [:]
    @Published var adaptiveGlassTint: Color? = nil
    var requestPiPToggle: (() -> Void)?
    var preferredAudioTrackName: String?
    var preferredEmbeddedSubtitleName: String?

    private var loadStartedAt: Date = Date()
    private var didApplyInitialPlay: Bool = false
    private var resolveTask: Task<Void, Never>?
    private var imageGenerator: AVAssetImageGenerator?
    private var ffmpegPreviewGenerator: FFmpegSeekPreviewGenerator?
    private var preferFFmpegPreview: Bool = false
    private var scrubGeneration: UInt64 = 0
    private let ffmpegPreviewQueue = DispatchQueue(label: "com.nuvio.xo.ffmpegSeekPreview", qos: .userInitiated)
    private let scrubThumbnailCache = NSCache<NSNumber, UIImage>()
    private var videoOutput: AVPlayerItemVideoOutput?
    private var isHDRStream: Bool = false
    private var lastGlassSampleTime: Date = .distantPast
    private var scrubTask: Task<Void, Never>?
    private var didDiscoverTracks: Bool = false
    private var routeObserver: NSObjectProtocol?
    private var endObserver: NSObjectProtocol?
    private var stallObserver: NSObjectProtocol?
    private var failedObserver: NSObjectProtocol?
    private var pipStartObserver: NSObjectProtocol?
    private var pipStopObserver: NSObjectProtocol?
    private var remoteCommandsConfigured: Bool = false
    private var nowPlayingTitle: String = ""
    private var nowPlayingSubtitle: String = ""
    private var nowPlayingArtworkURL: URL?
    private var nowPlayingArtwork: MPMediaItemArtwork?

    func load(
        urls: [URL],
        headers: [String: String],
        resumePosition: Double,
        defaultSpeed: Double,
        volumeMultiplier: Float,
        at index: Int = 0
    ) {
        self.allURLs = urls
        self.headers = headers
        self.resumePosition = resumePosition
        self.defaultSpeed = Float(max(defaultSpeed, 0.5))
        self.playbackRate = self.defaultSpeed
        self.volumeMultiplier = volumeMultiplier
        loadStream(at: index)
    }

    func loadStream(at index: Int) {
        guard allURLs.indices.contains(index) else { return }
        stopAndReleasePlayer()
        currentURLIndex = index
        playbackError = nil
        isBuffering = true
        loadStartedAt = Date()
        currentSeconds = 0
        durationSeconds = 0
        didApplyInitialPlay = false
        didDiscoverTracks = false
        bufferedSeconds = 0
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let reasonRaw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw),
                  reason == .oldDeviceUnavailable else { return }
            Task { @MainActor [weak self] in
                if self?.isPlaying == true {
                    self?.player?.pause()
                    self?.isPlaying = false
                }
            }
        }

        let initialURL = allURLs[index]
        var reqHeaders = headers
        let hasUA = reqHeaders.keys.contains { $0.caseInsensitiveCompare("User-Agent") == .orderedSame }
        if !hasUA {
            reqHeaders["User-Agent"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
        }

        hasReachedEnd = false
        resolveTask?.cancel()
        resolveTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let resolvedURL = await self.resolveRedirectedURL(initialURL, headers: reqHeaders)
            guard !Task.isCancelled, self.currentURLIndex == index else { return }
            self.startMPVPlayer(with: resolvedURL, headers: reqHeaders)
        }
    }

    private func resolveRedirectedURL(_ url: URL, headers: [String: String]) async -> URL {
        let lowerPath = url.path.lowercased()
        if lowerPath.hasSuffix(".m3u8") || lowerPath.hasSuffix(".mp4") || lowerPath.hasSuffix(".mov") || lowerPath.hasSuffix(".ts") {
            return url
        }
        var req = URLRequest(url: url, timeoutInterval: 5.0)
        req.httpMethod = "GET"
        req.setValue("bytes=0-1", forHTTPHeaderField: "Range")
        for (k, v) in headers {
            req.setValue(v, forHTTPHeaderField: k)
        }
        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            if let finalURL = response.url {
                return finalURL
            }
        } catch {
            // Fall back to the original URL if probe fails or server rejects Range
        }
        return url
    }

    private func startMPVPlayer(with url: URL, headers reqHeaders: [String: String]) {
        let assetOptions: [String: Any] = [
            "AVURLAssetHTTPHeaderFieldsKey": reqHeaders,
            AVURLAssetAllowsCellularAccessKey: true,
            AVURLAssetAllowsConstrainedNetworkAccessKey: true,
            AVURLAssetAllowsExpensiveNetworkAccessKey: true,
            AVURLAssetPreferPreciseDurationAndTimingKey: true
        ]
        let asset = AVURLAsset(url: url, options: assetOptions)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 360, height: 204)
        gen.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
        gen.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)
        self.imageGenerator = gen
        if let oldFFmpeg = self.ffmpegPreviewGenerator {
            oldFFmpeg.cancel()
            oldFFmpeg.close()
        }
        self.ffmpegPreviewGenerator = FFmpegSeekPreviewGenerator(url: url.absoluteString, headers: reqHeaders)
        let ext = url.pathExtension.lowercased()
        let lowerURL = url.absoluteString.lowercased()
        self.preferFFmpegPreview = ["mkv", "avi", "wmv", "flv", "ts", "webm", "m2ts"].contains(ext)
            || lowerURL.contains(".mkv") || lowerURL.contains(".avi") || lowerURL.contains(".webm")

        if url.pathExtension.lowercased() == "m3u8" || url.absoluteString.lowercased().contains(".m3u8") {
            if hlsSourceURL == nil {
                hlsSourceURL = url
                hlsSourceHeaders = reqHeaders
            }
            parseHLSVariantsIfNeeded(from: url, headers: reqHeaders)
        } else {
            hlsVariants = []
            selectedHLSVariantId = nil
        }
        self.isHDRStream = false
        self.adaptiveGlassTint = nil
        self.lastGlassSampleTime = .distantPast
        let mpv = self.mpvController ?? MPVPlayerViewController()
        self.mpvController = mpv
        mpv.setSpeed(self.defaultSpeed)
        mpv.setVolume(self.volumeMultiplier)
        if !nowPlayingTitle.isEmpty {
            mpv.updateNowPlayingMetadata(
                title: nowPlayingTitle,
                subtitle: nowPlayingSubtitle.isEmpty ? nil : nowPlayingSubtitle,
                artworkUrl: nowPlayingArtworkURL?.absoluteString
            )
        }
        mpv.loadFile(url.absoluteString, audioUrl: nil, requestHeaders: reqHeaders, subtitles: [])
        self.requestPiPToggle = { [weak mpv] in
            mpv?.togglePictureInPicture()
        }
        if let pipStartObserver { NotificationCenter.default.removeObserver(pipStartObserver) }
        if let pipStopObserver { NotificationCenter.default.removeObserver(pipStopObserver) }
        self.pipStartObserver = NotificationCenter.default.addObserver(
            forName: playerPictureInPictureDidStartNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isPiPActive = true
            }
        }
        self.pipStopObserver = NotificationCenter.default.addObserver(
            forName: playerPictureInPictureDidStopNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isPiPActive = false
            }
        }
        self.isPlaying = true
    }

    func attachParkedMPV(
        _ mpv: MPVPlayerViewController,
        urls: [URL],
        headers: [String: String],
        defaultSpeed: Double,
        volumeMultiplier: Float
    ) {
        self.allURLs = urls
        self.headers = headers
        self.defaultSpeed = Float(max(defaultSpeed, 0.5))
        self.volumeMultiplier = volumeMultiplier
        self.mpvController = mpv
        self.isBuffering = false
        self.playbackError = nil
        self.isPlaying = mpv.isPlayerPlaying
        self.requestPiPToggle = { [weak mpv] in
            mpv?.togglePictureInPicture()
        }
        if let pipStartObserver { NotificationCenter.default.removeObserver(pipStartObserver) }
        if let pipStopObserver { NotificationCenter.default.removeObserver(pipStopObserver) }
        self.pipStartObserver = NotificationCenter.default.addObserver(
            forName: playerPictureInPictureDidStartNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isPiPActive = true
            }
        }
        self.pipStopObserver = NotificationCenter.default.addObserver(
            forName: playerPictureInPictureDidStopNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isPiPActive = false
            }
        }
        if mpv.isPictureInPictureActive() {
            mpv.stopPictureInPicture()
        }
    }

    private func startAVPlayer(with url: URL, headers reqHeaders: [String: String]) {
        let assetOptions: [String: Any] = [
            "AVURLAssetHTTPHeaderFieldsKey": reqHeaders,
            AVURLAssetAllowsCellularAccessKey: true,
            AVURLAssetAllowsConstrainedNetworkAccessKey: true,
            AVURLAssetAllowsExpensiveNetworkAccessKey: true,
            AVURLAssetPreferPreciseDurationAndTimingKey: true
        ]
        let asset = AVURLAsset(url: url, options: assetOptions)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 360, height: 204)
        gen.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
        gen.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)
        self.imageGenerator = gen
        if let oldFFmpeg = self.ffmpegPreviewGenerator {
            oldFFmpeg.cancel()
            oldFFmpeg.close()
        }
        self.ffmpegPreviewGenerator = nil
        self.preferFFmpegPreview = false
        self.isHDRStream = false
        self.adaptiveGlassTint = nil
        self.lastGlassSampleTime = .distantPast

        let item = AVPlayerItem(asset: asset)
        let outputAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
        ]
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: outputAttrs)
        output.suppressesPlayerRendering = true
        item.add(output)
        self.videoOutput = output

        Task { [weak self] in
            let tracks = (try? await asset.loadTracks(withMediaType: .video)) ?? []
            var hasHDR = false
            for track in tracks {
                let chars = (try? await track.load(.mediaCharacteristics)) ?? []
                if chars.contains(.containsHDRVideo) {
                    hasHDR = true
                    break
                }
            }
            let target = self
            await MainActor.run {
                target?.isHDRStream = hasHDR
                if hasHDR {
                    target?.adaptiveGlassTint = nil
                }
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.hasReachedEnd = true
                self?.isPlaying = false
                self?.updateNowPlayingInfo()
            }
        }
        stallObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.playbackStalledNotification,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let av = self.player else { return }
                self.isBuffering = true
                av.playImmediately(atRate: self.defaultSpeed)
            }
        }
        failedObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.failedToPlayToEndTimeNotification,
            object: item,
            queue: .main
        ) { [weak self] note in
            let errDesc = (note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? NSError)?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self else { return }
                let next = self.currentURLIndex + 1
                if self.allURLs.indices.contains(next) {
                    self.failoverNotice = "Stream interrupted • Switching to backup (\(next + 1)/\(self.allURLs.count))"
                    self.loadStream(at: next)
                } else {
                    self.isBuffering = false
                    self.playbackError = errDesc ?? "Playback failed mid-stream."
                }
            }
        }
        let avPlayer = AVPlayer(playerItem: item)
        avPlayer.automaticallyWaitsToMinimizeStalling = true
        avPlayer.appliesMediaSelectionCriteriaAutomatically = true
        avPlayer.volume = volumeMultiplier
        avPlayer.playImmediately(atRate: defaultSpeed)
        isPlaying = true
        player = avPlayer
    }

    func pollState() {
        if let mpv = mpvController {
            mpv.refreshPlaybackState()
            let errText = mpv.currentErrorMessage
            if !errText.isEmpty {
                let next = currentURLIndex + 1
                if allURLs.indices.contains(next) {
                    failoverNotice = "Source failed • Trying backup (\(next + 1)/\(allURLs.count))"
                    loadStream(at: next)
                } else {
                    isBuffering = false
                    playbackError = errText
                }
                return
            }

            let curSec = Double(mpv.positionMs) / 1000.0
            if curSec.isFinite && curSec >= 0 {
                currentSeconds = curSec
            }
            let durSec = Double(mpv.durationMs) / 1000.0
            if durSec.isFinite && durSec > 0 {
                durationSeconds = durSec
            }
            let bufSec = Double(mpv.bufferedMs) / 1000.0
            if bufSec.isFinite && bufSec >= 0 {
                bufferedSeconds = bufSec
            }

            isPlaying = mpv.isPlayerPlaying
            hasReachedEnd = mpv.isPlayerEnded

            if mpv.isFileLoaded {
                if !didApplyInitialPlay {
                    didApplyInitialPlay = true
                    if resumePosition > 5 {
                        mpv.seekToMs(Int64(resumePosition * 1000))
                    }
                    mpv.playPlayback()
                }
                if !didDiscoverTracks {
                    didDiscoverTracks = true
                    syncMPVTracks(mpv)
                }
                isBuffering = mpv.isPlayerLoading
            } else {
                isBuffering = true
                if Date().timeIntervalSince(loadStartedAt) > 25.0 {
                    let next = currentURLIndex + 1
                    if allURLs.indices.contains(next) {
                        failoverNotice = "Source timed out • Trying backup (\(next + 1)/\(allURLs.count))"
                        loadStream(at: next)
                    } else {
                        isBuffering = false
                        playbackError = "Stream timed out or requires web playback."
                    }
                    return
                }
            }

            let speedBps = mpv.networkSpeedBytesPerSecond
            if speedBps > 0 {
                let mbps = Double(speedBps * 8) / 1_000_000.0
                bitrateText = String(format: "%.1f Mbps", mbps)
            }
            updateActiveSubtitleCue(at: currentSeconds)
            return
        }
        guard let avPlayer = player, let item = avPlayer.currentItem else { return }

        if item.status == .failed {
            let errText = item.error?.localizedDescription ?? "Unsupported format or unreachable stream."
            let next = currentURLIndex + 1
            if allURLs.indices.contains(next) {
                failoverNotice = "Source failed • Trying backup (\(next + 1)/\(allURLs.count))"
                loadStream(at: next)
            } else {
                isBuffering = false
                playbackError = errText
            }
            return
        }

        let t = CMTimeGetSeconds(avPlayer.currentTime())
        if t.isFinite, t >= 0 {
            currentSeconds = t
        }

        let rawDur = CMTimeGetSeconds(item.duration)
        if rawDur.isFinite, rawDur > 0 {
            durationSeconds = rawDur
        } else if let lastRange = item.seekableTimeRanges.last?.timeRangeValue {
            let end = CMTimeGetSeconds(CMTimeRangeGetEnd(lastRange))
            if end.isFinite, end > 0 {
                durationSeconds = end
            }
        }

        if let event = item.accessLog()?.events.last, event.indicatedBitrate > 0 {
            bitrateText = String(format: "%.1f Mbps", event.indicatedBitrate / 1_000_000)
        }

        if isPlaying && !isBuffering && !isHDRStream {
            sampleAdaptiveGlassIfNeeded(item: item, currentTime: avPlayer.currentTime())
        }

        if item.status == .readyToPlay {
            if !didApplyInitialPlay {
                didApplyInitialPlay = true
                if resumePosition > 5 {
                    let target = CMTime(seconds: resumePosition, preferredTimescale: 600)
                    let targetRate = defaultSpeed
                    avPlayer.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                        Task { @MainActor [weak self] in
                            self?.player?.playImmediately(atRate: targetRate)
                        }
                    }
                } else if avPlayer.rate == 0 {
                    avPlayer.playImmediately(atRate: defaultSpeed)
                }
            }
            if !didDiscoverTracks {
                didDiscoverTracks = true
                discoverMediaTracks(for: item)
            }
        }

        if item.status == .readyToPlay && (avPlayer.timeControlStatus == .playing || currentSeconds > 0.05 || !item.loadedTimeRanges.isEmpty) {
            if isBuffering { isBuffering = false }
        } else if item.status != .readyToPlay && currentSeconds <= 0.05 && Date().timeIntervalSince(loadStartedAt) > 18.0 {
            let next = currentURLIndex + 1
            if allURLs.indices.contains(next) {
                failoverNotice = "Source timed out • Trying backup (\(next + 1)/\(allURLs.count))"
                loadStream(at: next)
            } else {
                isBuffering = false
                playbackError = "Stream timed out or requires web playback."
            }
            return
        }

        if let range = item.loadedTimeRanges.first?.timeRangeValue {
            let end = CMTimeGetSeconds(CMTimeAdd(range.start, range.duration))
            if end.isFinite && end >= 0 {
                bufferedSeconds = end
            }
        }
        isPlaying = avPlayer.rate > 0 || avPlayer.timeControlStatus == .playing
        updateActiveSubtitleCue(at: currentSeconds)
        updateNowPlayingInfo()
    }

    func pause() {
        if isPlaying {
            togglePlayPause()
        }
    }

    func togglePlayPause() {
        if let mpv = mpvController {
            let useCrossfade = UserDefaults.standard.object(forKey: "xo.audioCrossfadeEnabled") as? Bool ?? true
            if isPlaying {
                if useCrossfade {
                    let targetVol = self.volumeMultiplier
                    mpv.setVolume(targetVol * 0.25)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                        mpv.pausePlayback()
                        mpv.setVolume(targetVol)
                    }
                } else {
                    mpv.pausePlayback()
                }
                isPlaying = false
            } else {
                if useCrossfade {
                    let targetVol = self.volumeMultiplier
                    mpv.setVolume(targetVol * 0.2)
                    mpv.playPlayback()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        mpv.setVolume(targetVol * 0.6)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                        mpv.setVolume(targetVol)
                    }
                } else {
                    mpv.playPlayback()
                }
                if defaultSpeed != 1.0 {
                    mpv.setSpeed(defaultSpeed)
                }
                isPlaying = true
            }
            return
        }
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            if defaultSpeed != 1.0 {
                player.rate = defaultSpeed
            }
            isPlaying = true
        }
    }

    func setPlaybackRate(_ rate: Float) {
        defaultSpeed = rate
        playbackRate = rate
        mpvController?.setSpeed(rate)
        if isPlaying {
            player?.rate = rate
        }
    }

    func seek(by delta: Double) {
        let target = min(max(currentSeconds + delta, 0), max(durationSeconds, 1))
        seek(to: target)
    }

    func seek(to seconds: Double) {
        if let mpv = mpvController {
            mpv.seekToMs(Int64(max(0, seconds) * 1000))
            currentSeconds = seconds
            updateActiveSubtitleCue(at: seconds)
            return
        }
        let target = CMTime(seconds: seconds, preferredTimescale: 600)
        player?.seek(to: target)
        currentSeconds = seconds
        updateActiveSubtitleCue(at: seconds)
    }

    func switchHLSQuality(_ variant: HLSQualityVariant?) {
        let resumeAt = currentSeconds
        if let v = variant {
            selectedHLSVariantId = v.id
            startMPVPlayer(with: v.url, headers: hlsSourceHeaders)
        } else if let baseURL = hlsSourceURL {
            selectedHLSVariantId = nil
            startMPVPlayer(with: baseURL, headers: hlsSourceHeaders)
        } else {
            return
        }
        if resumeAt > 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.seek(to: resumeAt)
            }
        }
    }

    private func parseHLSVariantsIfNeeded(from url: URL, headers: [String: String]) {
        Task { [weak self] in
            var req = URLRequest(url: url)
            req.timeoutInterval = 8
            for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let body = String(data: data, encoding: .utf8),
                  body.contains("#EXT-X-STREAM-INF") else { return }

            var parsed: [HLSQualityVariant] = []
            let lines = body.components(separatedBy: .newlines)
            var pendingInfo: String? = nil
            for raw in lines {
                let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.hasPrefix("#EXT-X-STREAM-INF:") {
                    pendingInfo = line
                } else if let info = pendingInfo, !line.isEmpty, !line.hasPrefix("#") {
                    pendingInfo = nil
                    guard let variantURL = URL(string: line, relativeTo: url)?.absoluteURL else { continue }
                    var bw = 0
                    if let r = info.range(of: #"BANDWIDTH=(\d+)"#, options: .regularExpression) {
                        bw = Int(info[r].replacingOccurrences(of: "BANDWIDTH=", with: "")) ?? 0
                    }
                    var label = bw > 0 ? "\(max(1, bw / 1_000_000)) Mbps" : "Variant"
                    if let r = info.range(of: #"RESOLUTION=(\d+)x(\d+)"#, options: .regularExpression) {
                        let res = String(info[r]).replacingOccurrences(of: "RESOLUTION=", with: "")
                        if let h = res.split(separator: "x").last {
                            label = "\(h)p"
                        }
                    }
                    if !parsed.contains(where: { $0.label == label }) {
                        parsed.append(HLSQualityVariant(id: label, label: label, url: variantURL, bandwidth: bw))
                    }
                }
            }
            parsed.sort { $0.bandwidth > $1.bandwidth }
            guard !parsed.isEmpty else { return }
            await MainActor.run {
                self?.hlsVariants = parsed
            }
        }
    }

    func setVolume(_ volume: Float) {
        volumeMultiplier = volume
        mpvController?.setVolume(volume)
        player?.volume = volume
    }

    func requestScrubPreview(at seconds: Double) {
        guard seconds.isFinite, seconds >= 0 else { return }
        let bucket = NSNumber(value: Int((seconds / 2.0).rounded()))
        scrubGeneration &+= 1
        let activeGen = scrubGeneration
        if let cached = scrubThumbnailCache.object(forKey: bucket) {
            scrubTask?.cancel()
            scrubTask = nil
            scrubPreviewImage = cached
            return
        }
        let gen = imageGenerator
        let ffmpeg = ffmpegPreviewGenerator
        let useFFmpegFirst = preferFFmpegPreview
        guard gen != nil || ffmpeg != nil else { return }

        scrubTask?.cancel()
        let requestTime = seconds
        let time = CMTime(seconds: requestTime, preferredTimescale: 600)
        let positionMs = Int64((requestTime * 1000.0).rounded())

        scrubTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 35_000_000)
            guard !Task.isCancelled, let self else { return }

            var image: UIImage?
            if !useFFmpegFirst, let gen {
                if let cgImg = try? await gen.image(at: time).image, !Task.isCancelled {
                    image = UIImage(cgImage: cgImg)
                }
            }
            if image == nil, let ffmpeg, !Task.isCancelled {
                let jpegData: Data? = await withCheckedContinuation { continuation in
                    self.ffmpegPreviewQueue.async {
                        let data = ffmpeg.frameJpeg(positionMs: positionMs, maxWidth: 360)
                        continuation.resume(returning: data)
                    }
                }
                if let jpegData, !Task.isCancelled {
                    image = UIImage(data: jpegData)
                }
            }
            guard let image, !Task.isCancelled else { return }
            await MainActor.run {
                self.scrubThumbnailCache.setObject(image, forKey: bucket)
                guard !Task.isCancelled, self.scrubGeneration == activeGen else { return }
                self.scrubPreviewImage = image
            }
        }
    }

    func clearScrubPreview() {
        scrubGeneration &+= 1
        scrubTask?.cancel()
        scrubTask = nil
        scrubPreviewImage = nil
    }

    private func sampleAdaptiveGlassIfNeeded(item: AVPlayerItem, currentTime: CMTime) {
        let now = Date()
        guard now.timeIntervalSince(lastGlassSampleTime) >= 2.5,
              let output = videoOutput,
              output.hasNewPixelBuffer(forItemTime: currentTime),
              let pixelBuffer = output.copyPixelBuffer(forItemTime: currentTime, itemTimeForDisplay: nil) else {
            return
        }
        lastGlassSampleTime = now

        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard width > 0, height > 0 else { return }

        let grid = 12
        let stepX = max(1, width / grid)
        let stepY = max(1, height / grid)
        var rSum: Double = 0
        var gSum: Double = 0
        var bSum: Double = 0
        var count: Double = 0

        let ptr = base.assumingMemoryBound(to: UInt8.self)
        for y in stride(from: stepY / 2, to: height, by: stepY) {
            let row = ptr + y * bytesPerRow
            for x in stride(from: stepX / 2, to: width, by: stepX) {
                let px = row + x * 4
                let b = Double(px[0]) / 255.0
                let g = Double(px[1]) / 255.0
                let r = Double(px[2]) / 255.0
                rSum += r
                gSum += g
                bSum += b
                count += 1
            }
        }

        guard count > 0 else { return }
        let rAvg = rSum / count
        let gAvg = gSum / count
        let bAvg = bSum / count
        let luminance = 0.2126 * rAvg + 0.7152 * gAvg + 0.0722 * bAvg

        // Drop sudden dark frames to avoid flickering controls
        guard luminance >= 0.06 else { return }

        let sampled = Color(red: rAvg, green: gAvg, blue: bAvg)
        withAnimation(.easeInOut(duration: 0.9)) {
            adaptiveGlassTint = sampled
        }
    }

    func stopAndReleasePlayer() {
        resolveTask?.cancel()
        resolveTask = nil
        scrubTask?.cancel()
        scrubTask = nil
        imageGenerator?.cancelAllCGImageGeneration()
        imageGenerator = nil
        if let oldFFmpeg = ffmpegPreviewGenerator {
            oldFFmpeg.cancel()
            oldFFmpeg.close()
        }
        ffmpegPreviewGenerator = nil
        preferFFmpegPreview = false
        scrubPreviewImage = nil
        scrubThumbnailCache.removeAllObjects()
        hlsVariants = []
        selectedHLSVariantId = nil
        hlsSourceURL = nil
        hlsSourceHeaders = [:]
        videoOutput = nil
        adaptiveGlassTint = nil
        cleanupObservers()
        player?.pause()
        mpvController?.destroyPlayer()
        mpvController = nil
        player?.replaceCurrentItem(with: nil)
        player = nil
        isPlaying = false
    }

    func cleanupObservers() {
        if let routeObserver {
            NotificationCenter.default.removeObserver(routeObserver)
            self.routeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        if let stallObserver {
            NotificationCenter.default.removeObserver(stallObserver)
            self.stallObserver = nil
        }
        if let failedObserver {
            NotificationCenter.default.removeObserver(failedObserver)
            self.failedObserver = nil
        }
        if let pipStartObserver {
            NotificationCenter.default.removeObserver(pipStartObserver)
            self.pipStartObserver = nil
        }
        if let pipStopObserver {
            NotificationCenter.default.removeObserver(pipStopObserver)
            self.pipStopObserver = nil
        }
    }

    func configureNowPlaying(title: String, subtitle: String?, artworkURL: URL?) {
        self.nowPlayingTitle = title
        self.nowPlayingSubtitle = subtitle ?? ""
        self.nowPlayingArtworkURL = artworkURL
        if let mpv = mpvController {
            mpv.updateNowPlayingMetadata(
                title: title,
                subtitle: subtitle,
                artworkUrl: artworkURL?.absoluteString
            )
            return
        }
        setupRemoteCommandsIfNeeded()
        updateNowPlayingInfo()
        guard let artworkURL else { return }
        Task { [weak self] in
            guard let image = await ImageCacheService.shared.loadImage(from: artworkURL) else { return }
            let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            self?.nowPlayingArtwork = artwork
            self?.updateNowPlayingInfo()
        }
    }

    private func setupRemoteCommandsIfNeeded() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.skipForwardCommand.isEnabled = true
        center.skipForwardCommand.preferredIntervals = [10]
        center.skipBackwardCommand.isEnabled = true
        center.skipBackwardCommand.preferredIntervals = [10]
        center.changePlaybackPositionCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if !self.isPlaying { self.togglePlayPause() }
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.isPlaying { self.togglePlayPause() }
            }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.togglePlayPause()
            }
            return .success
        }
        center.skipForwardCommand.addTarget { [weak self] event in
            let interval = (event as? MPSkipIntervalCommandEvent)?.interval ?? 10
            Task { @MainActor [weak self] in
                self?.seek(by: interval)
            }
            return .success
        }
        center.skipBackwardCommand.addTarget { [weak self] event in
            let interval = (event as? MPSkipIntervalCommandEvent)?.interval ?? 10
            Task { @MainActor [weak self] in
                self?.seek(by: -interval)
            }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor [weak self] in
                self?.seek(to: posEvent.positionTime)
            }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard !nowPlayingTitle.isEmpty else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: nowPlayingTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentSeconds,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0
        ]
        if !nowPlayingSubtitle.isEmpty {
            info[MPMediaItemPropertyArtist] = nowPlayingSubtitle
        }
        if durationSeconds > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = durationSeconds
        }
        if let nowPlayingArtwork {
            info[MPMediaItemPropertyArtwork] = nowPlayingArtwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func syncMPVTracks(_ mpv: MPVPlayerViewController) {
        let audio = mpv.audioTracks.map { t -> String in
            let parts = [t.title, t.lang.uppercased()].filter { !$0.isEmpty }
            return parts.isEmpty ? "Audio Track \(t.id)" : parts.joined(separator: " • ")
        }
        if !audio.isEmpty {
            availableAudioTracks = audio
            if let prefAudio = preferredAudioTrackName,
               let match = mpv.audioTracks.first(where: { $0.title.localizedCaseInsensitiveContains(prefAudio) || $0.lang.localizedCaseInsensitiveContains(prefAudio) }) {
                mpv.selectAudio(match.id)
            }
        }
        let subs = mpv.subtitleTracks.map { t -> String in
            let parts = [t.title, t.lang.uppercased()].filter { !$0.isEmpty }
            return parts.isEmpty ? "Subtitle \(t.id)" : parts.joined(separator: " • ")
        }
        if !subs.isEmpty {
            embeddedSubtitleNames = subs
            if let prefSub = preferredEmbeddedSubtitleName,
               prefSub != "Off",
               subtitleCues.isEmpty,
               let match = mpv.subtitleTracks.first(where: { $0.title.localizedCaseInsensitiveContains(prefSub) || $0.lang.localizedCaseInsensitiveContains(prefSub) }) {
                mpv.selectSubtitle(match.id)
            }
        }
    }

    func refreshMediaTracks() {
        if let mpv = mpvController {
            syncMPVTracks(mpv)
            return
        }
        guard let item = player?.currentItem else { return }
        discoverMediaTracks(for: item, scheduleRetry: false)
    }

    private func discoverMediaTracks(for item: AVPlayerItem, scheduleRetry: Bool = true) {
        Task {
            if let group = try? await item.asset.loadMediaSelectionGroup(for: .audible), !group.options.isEmpty {
                let names = group.options.map { $0.displayName }
                availableAudioTracks = names
                if let prefAudio = preferredAudioTrackName,
                   let match = group.options.first(where: { $0.displayName.localizedCaseInsensitiveContains(prefAudio) }) {
                    item.select(match, in: group)
                }
            }
            if let subGroup = try? await item.asset.loadMediaSelectionGroup(for: .legible), !subGroup.options.isEmpty {
                let names = Array(Set(subGroup.options.map { $0.displayName })).sorted()
                embeddedSubtitleNames = names
                if let prefSub = preferredEmbeddedSubtitleName,
                   prefSub != "Off",
                   subtitleCues.isEmpty,
                   let match = subGroup.options.first(where: { $0.displayName.localizedCaseInsensitiveContains(prefSub) }) {
                    item.select(match, in: subGroup)
                }
            }
            if scheduleRetry {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                guard !Task.isCancelled, self.player?.currentItem === item else { return }
                if let subGroup = try? await item.asset.loadMediaSelectionGroup(for: .legible), !subGroup.options.isEmpty {
                    let names = Array(Set(subGroup.options.map { $0.displayName })).sorted()
                    if names != self.embeddedSubtitleNames {
                        self.embeddedSubtitleNames = names
                    }
                }
            }
        }
    }

    func selectEmbeddedOption(characteristic: AVMediaCharacteristic, displayName: String?) {
        if let mpv = mpvController {
            if characteristic == .legible {
                subtitleCues = []
                activeSubtitleCueText = nil
                mpv.setExternalPiPSubtitleCues([], syncOffset: subtitleSyncOffset, stripSDH: stripSDH)
                if let displayName,
                   let match = mpv.subtitleTracks.first(where: {
                       $0.title.localizedCaseInsensitiveContains(displayName)
                           || $0.lang.localizedCaseInsensitiveContains(displayName)
                           || (!($0.title.isEmpty) && displayName.localizedCaseInsensitiveContains($0.title))
                   }) {
                    mpv.selectSubtitle(match.id)
                } else {
                    mpv.selectSubtitle(-1)
                }
            } else if characteristic == .audible, let displayName {
                if let match = mpv.audioTracks.first(where: {
                    $0.title.localizedCaseInsensitiveContains(displayName)
                        || $0.lang.localizedCaseInsensitiveContains(displayName)
                        || (!($0.title.isEmpty) && displayName.localizedCaseInsensitiveContains($0.title))
                }) {
                    mpv.selectAudio(match.id)
                }
            }
            return
        }
        guard let item = player?.currentItem else { return }
        if characteristic == .legible {
            subtitleCues = []
            activeSubtitleCueText = nil
        }
        player?.appliesMediaSelectionCriteriaAutomatically = false
        Task {
            guard let group = try? await item.asset.loadMediaSelectionGroup(for: characteristic) else { return }
            if let displayName,
               let option = group.options.first(where: { $0.displayName.localizedCaseInsensitiveContains(displayName) }) {
                item.select(option, in: group)
            } else {
                item.select(nil, in: group)
            }
        }
    }

    func clearSubtitles() {
        subtitleCues = []
        activeSubtitleCueText = nil
        subtitleStatusMessage = nil
        mpvController?.setExternalPiPSubtitleCues([], syncOffset: subtitleSyncOffset, stripSDH: stripSDH)
        selectEmbeddedOption(characteristic: .legible, displayName: nil)
    }

    func loadExternalSubtitle(track: SubtitleTrack) {
        selectEmbeddedOption(characteristic: .legible, displayName: nil)
        guard let url = URL(string: track.url) else {
            subtitleStatusMessage = "Invalid subtitle URL"
            return
        }
        subtitleStatusMessage = "Loading \(track.displayLanguage) subtitles…"
        Task {
            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148", forHTTPHeaderField: "User-Agent")
            req.setValue("text/plain, text/vtt, application/x-subrip, */*", forHTTPHeaderField: "Accept")
            guard let (data, _) = try? await URLSession.shared.data(for: req) else {
                self.subtitleStatusMessage = "Failed to download subtitle track"
                return
            }
            let raw = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .utf16)
                ?? String(data: data, encoding: .isoLatin1)
                ?? ""
            let parsed = Self.parseSubtitles(raw)
            self.subtitleCues = parsed
            self.mpvController?.setExternalPiPSubtitleCues(
                parsed.map { (start: $0.start, end: $0.end, text: $0.text) },
                syncOffset: self.subtitleSyncOffset,
                stripSDH: self.stripSDH
            )
            self.updateActiveSubtitleCue(at: self.currentSeconds)
            if parsed.isEmpty {
                self.subtitleStatusMessage = "No timed cues found in track"
            } else {
                self.subtitleStatusMessage = "\(track.displayLanguage) subtitles active (\(parsed.count) lines)"
            }
        }
    }

    private func updateActiveSubtitleCue(at time: Double) {
        guard !subtitleCues.isEmpty else {
            if activeSubtitleCueText != nil {
                activeSubtitleCueText = nil
                mpvController?.setExternalPiPSubtitleText("")
            }
            return
        }
        let adjusted = time - subtitleSyncOffset
        if let cue = subtitleCues.first(where: { adjusted >= $0.start && adjusted <= $0.end }) {
            var text = cue.text
            if stripSDH {
                text = text.replacingOccurrences(of: "\\[[^\\]]*\\]|\\([^)]*\\)", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            activeSubtitleCueText = text.isEmpty ? nil : text
            mpvController?.setExternalPiPSubtitleText(text)
        } else {
            if activeSubtitleCueText != nil {
                activeSubtitleCueText = nil
                mpvController?.setExternalPiPSubtitleText("")
            }
        }
    }

    static func parseSubtitles(_ raw: String) -> [SubtitleCue] {
        let strippedBOM = raw.replacingOccurrences(of: "\u{FEFF}", with: "")
        let normalized = strippedBOM
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let linesAll = normalized.components(separatedBy: "\n")
        var cues: [SubtitleCue] = []

        // Support ASS/SSA Dialogue lines
        if normalized.contains("[Events]") && normalized.contains("Dialogue:") {
            for line in linesAll where line.hasPrefix("Dialogue:") {
                let payload = String(line.dropFirst("Dialogue:".count))
                let fields = payload.split(separator: ",", maxSplits: 9, omittingEmptySubsequences: false)
                if fields.count >= 10,
                   let start = parseTimestamp(String(fields[1])),
                   let end = parseTimestamp(String(fields[2])) {
                    let text = String(fields[9])
                        .replacingOccurrences(of: "\\N", with: "\n")
                        .replacingOccurrences(of: "\\n", with: "\n")
                        .replacingOccurrences(of: "\\{[^}]*\\}", with: "", options: .regularExpression)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        cues.append(SubtitleCue(start: start, end: end, text: text))
                    }
                }
            }
            if !cues.isEmpty { return cues }
        }

        // Split into blocks separated by one or more blank/whitespace-only lines
        var blocks: [[String]] = []
        var current: [String] = []
        for line in linesAll {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if !current.isEmpty {
                    blocks.append(current)
                    current = []
                }
            } else {
                current.append(trimmed)
            }
        }
        if !current.isEmpty { blocks.append(current) }

        for lines in blocks {
            guard let timeIdx = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let timeLine = lines[timeIdx]
            let parts = timeLine.components(separatedBy: "-->")
            guard parts.count >= 2 else { continue }
            let endToken = parts[1].trimmingCharacters(in: .whitespaces).components(separatedBy: " ").first ?? parts[1]
            guard let start = parseTimestamp(parts[0]),
                  let end = parseTimestamp(endToken) else { continue }
            let textLines = lines.dropFirst(timeIdx + 1)
            let joined = textLines.joined(separator: "\n")
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .replacingOccurrences(of: "\\{[^}]*\\}", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                cues.append(SubtitleCue(start: start, end: end, text: joined))
            }
        }
        return cues
    }

    private static func parseTimestamp(_ raw: String) -> Double? {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let parts = clean.components(separatedBy: ":")
        if parts.count == 3,
           let h = Double(parts[0]),
           let m = Double(parts[1]),
           let s = Double(parts[2]) {
            return h * 3600 + m * 60 + s
        } else if parts.count == 2,
                  let m = Double(parts[0]),
                  let s = Double(parts[1]) {
            return m * 60 + s
        }
        return nil
    }
}

struct PlayerView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    let session: PlaybackSession

    @StateObject private var controller = PlayerController()
    @State private var showControls: Bool = true
    @State private var showInfoOverlay: Bool = false
    @State private var showXRaySheet: Bool = false
    @State private var xRayDetails: MetaDetails? = nil
    @State private var isLoadingXRay: Bool = false
    @State private var xRayTab: Int = 0
    @State private var ambilightTopColor: Color = .clear
    @State private var ambilightBottomColor: Color = .clear
    @State private var ambilightLeftColor: Color = .clear
    @State private var ambilightRightColor: Color = .clear
    @State private var ambilightTask: Task<Void, Never>? = nil
    @State private var sessionEpisodesWatched: Int = 0
    @State private var showBingeBreakBanner: Bool = false
    @State private var activePanel: PlayerPopoverPanel = .none

    @State private var isScrubbing: Bool = false
    @State private var scrubSeconds: Double = 0
    @State private var swipeSeekDelta: Double?
    @State private var doubleTapSeekText: String?
    @State private var videoGravity: VideoGravityMode = .fit
    @State private var isControlsLocked: Bool = false
    @State private var sleepTimerMinutes: Int?
    @State private var sleepDeadline: Date?
    @State private var autoHideTask: Task<Void, Never>?
    @State private var dragAxis: ActiveDragAxis?
    @State private var dragStartValue: Double = 0
    @State private var hudMeterIcon: String?
    @State private var hudMeterValue: Double?
    @State private var hudMeterClearTask: Task<Void, Never>?
    @State private var isHoldSpeedActive: Bool = false
    @State private var holdSpeedTask: Task<Void, Never>?
    @State private var tempSubtitleTask: Task<Void, Never>?
    @State private var tempSubtitleNotice: String?
    @State private var hasLoadedStream: Bool = false
    @State private var useWebFallback: Bool = false
    @AppStorage("xo.playerShowRemainingTime") private var showRemainingTime: Bool = false
    private let playbackTick = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    @State private var selectedSubtitle: String = "Off"
    @State private var selectedAudioTrack: String = "English • Original"
    @State private var upNextDismissed: Bool = false
    @State private var isLoadingNextEpisode: Bool = false
    @State private var resolvedNextTitle: String?
    @State private var resolvedNextSubtitle: String?
    @State private var resolvedNextVideoId: String?
    @State private var resolvedNextSeason: Int?
    @State private var resolvedNextEpisode: Int?
    @State private var resolvedNextThumbURL: URL?
    @State private var preloadedNextVideoId: String?
    @State private var preloadedNextStreams: [StreamItem] = []
    @State private var preloadNextTask: Task<Void, Never>?
    @State private var movieRecommendations: [MetaPreview] = []
    @State private var movieRecDismissed: Bool = false
    @State private var isLoadingMovieRec: Bool = false
    @State private var skipSegments: [PlayerSkipSegment] = []
    @State private var dismissedSkipIds: Set<String> = []
    @State private var autoSkippedIds: Set<String> = []
    @State private var inPlayerStreams: [StreamItem] = []
    @State private var isLoadingInPlayerStreams: Bool = false
    @State private var inPlayerEpisodes: [MetaVideo] = []
    @State private var isLoadingInPlayerEpisodes: Bool = false
    @State private var inPlayerSelectedSeason: Int = 1
    @State private var isSwitchingEpisode: Bool = false

    private var allURLs: [URL] {
        [session.url] + session.fallbackURLs
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if useWebFallback,
               let activeURL = (allURLs.indices.contains(controller.currentURLIndex) ? allURLs[controller.currentURLIndex] : allURLs.first) {
                WebFallbackPlayerView(streamURL: activeURL, headers: session.headers)
                    .ignoresSafeArea()
                    .saturation(store.eyeFilter == .monochrome ? 0 : 1)
            } else if let mpv = controller.mpvController {
                MPVPlayerRepresentable(controller: mpv, resizeMode: videoGravity.mpvResizeMode)
                    .ignoresSafeArea()
                    .saturation(store.eyeFilter == .monochrome ? 0 : 1)
            } else if let player = controller.player {
                AVPlayerRepresentable(
                    player: player,
                    videoGravity: videoGravity.avGravity,
                    onPiPReady: { toggleAction in
                        controller.requestPiPToggle = toggleAction
                    },
                    onPiPStateChanged: { active in
                        controller.isPiPActive = active
                    }
                )
                    .ignoresSafeArea()
                    .saturation(store.eyeFilter == .monochrome ? 0 : 1)
            }

            if let playbackError = controller.playbackError, !useWebFallback {
                let activeStreamURL = allURLs.indices.contains(controller.currentURLIndex) ? allURLs[controller.currentURLIndex] : allURLs.first
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(store.theme.accent)
                    Text("Stream Could Not Play")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(playbackError)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 6)

                    VStack(spacing: 10) {
                        if allURLs.count > 1 {
                            Button {
                                store.markStreamHostUnhealthy(activeStreamURL?.host)
                                let next = (controller.currentURLIndex + 1) % allURLs.count
                                useWebFallback = false
                                controller.loadStream(at: next)
                            } label: {
                                Label("Try Next Stream", systemImage: "arrow.right.circle.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(store.theme.accent)
                        }

                        HStack(spacing: 10) {
                            Button {
                                useWebFallback = false
                                controller.loadStream(at: controller.currentURLIndex)
                            } label: {
                                Label("Retry", systemImage: "arrow.clockwise")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.bordered)
                            .tint(.white)

                            Button {
                                controller.stopAndReleasePlayer()
                                controller.playbackError = nil
                                useWebFallback = true
                            } label: {
                                Label("Web Player", systemImage: "globe")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(store.theme.accent)
                        }

                        if let streamURL = activeStreamURL {
                            Button {
                                openInExternalPlayer(streamURL)
                            } label: {
                                Label("Open in \(store.externalPlayerIdRaw)", systemImage: "arrow.up.forward.app")
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.bordered)
                            .tint(.white.opacity(0.9))
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 340)
                .xoLiquidGlass(enabled: true, style: store.glassStyle, cornerRadius: 20)
                .padding(.horizontal, 24)
                .zIndex(10)
            } else if controller.isBuffering {
                ProgressView("Loading stream…")
                    .tint(.white)
                    .foregroundStyle(.white)
                    .padding(16)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 16)
            }

            eyeFilterOverlay
                .allowsHitTesting(false)

            // Live Rendered External Subtitles Overlay
            if let cueText = controller.activeSubtitleCueText, !cueText.isEmpty {
                VStack {
                    Spacer()
                    Text(cueText)
                        .font(.system(size: store.subtitleSize, weight: store.subtitleBold ? .bold : .medium))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, store.subtitleBgPerLine ? 10 : 16)
                        .padding(.vertical, 5)
                        .background(
                            Color.black.opacity(store.subtitleBgOpacity),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                        .shadow(color: store.subtitleShadow ? .black.opacity(0.9) : .clear, radius: store.subtitleOutlineBlur ? 4 : 1.5, y: 1)
                        .shadow(
                            color: store.ambientSubtitleGlow ? (ambilightBottomColor == .clear ? store.theme.accent : ambilightBottomColor).opacity(0.55) : .clear,
                            radius: store.ambientSubtitleGlow ? 12 : 0,
                            y: 0
                        )
                        .padding(.horizontal, 24)
                        .padding(.bottom, showControls ? 145 : CGFloat(store.subtitleBottomOffset) + 24)
                }
                .allowsHitTesting(false)
            }

            // Tap, Double-Tap Seek, Hold-to-Speed & Axis-Locked Swipe Gestures
            GeometryReader { geo in
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { location in
                        guard !isControlsLocked else { return }
                        let step = Double(store.seekStepSeconds)
                        let isLeft = location.x < geo.size.width * 0.45
                        let delta = isLeft ? -step : step
                        performSeek(by: delta)
                        withAnimation(.easeOut(duration: 0.15)) {
                            doubleTapSeekText = isLeft ? "-\(store.seekStepSeconds)s" : "+\(store.seekStepSeconds)s"
                        }
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 700_000_000)
                            withAnimation(.easeIn(duration: 0.2)) {
                                doubleTapSeekText = nil
                            }
                        }
                    }
                    .onTapGesture(count: 1) {
                        if isControlsLocked {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showControls.toggle()
                            }
                            scheduleAutoHide()
                            return
                        }
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if activePanel != .none {
                                activePanel = .none
                            } else if showInfoOverlay {
                                showInfoOverlay = false
                            } else {
                                showControls.toggle()
                            }
                        }
                        scheduleAutoHide()
                    }
                    .onLongPressGesture(minimumDuration: 0.35, pressing: { pressing in
                        guard store.holdToSpeedEnabled, !isControlsLocked else { return }
                        if pressing {
                            holdSpeedTask?.cancel()
                            holdSpeedTask = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 350_000_000)
                                guard !Task.isCancelled, dragAxis == nil, controller.isPlaying else { return }
                                isHoldSpeedActive = true
                                controller.player?.rate = Float(store.holdToSpeedValue)
                            }
                        } else {
                            holdSpeedTask?.cancel()
                            if isHoldSpeedActive {
                                isHoldSpeedActive = false
                                if controller.isPlaying {
                                    controller.player?.rate = controller.playbackRate
                                }
                            }
                        }
                    }, perform: {})
                    .gesture(
                        DragGesture(minimumDistance: 22)
                            .onChanged { value in
                                guard !isControlsLocked else { return }
                                holdSpeedTask?.cancel()
                                if dragAxis == nil {
                                    if abs(value.translation.width) > abs(value.translation.height) {
                                        if store.swipeToSeek {
                                            dragAxis = .horizontal
                                        }
                                    } else if store.touchGesturesEnabled {
                                        if value.startLocation.x < geo.size.width * 0.5 {
                                            dragAxis = .brightness
                                            dragStartValue = Double(currentScreenBrightness())
                                        } else {
                                            dragAxis = .volume
                                            dragStartValue = Double(controller.player?.volume ?? store.nightMode.volumeMultiplier)
                                        }
                                    }
                                }

                                switch dragAxis {
                                case .horizontal:
                                    swipeSeekDelta = Double(value.translation.width / 6.0)
                                case .brightness:
                                    let delta = -Double(value.translation.height) / max(geo.size.height * 0.65, 180)
                                    let next = min(max(dragStartValue + delta, 0.02), 1.0)
                                    setScreenBrightness(CGFloat(next))
                                    showHudMeter(icon: "sun.max.fill", value: next)
                                case .volume:
                                    let delta = -Double(value.translation.height) / max(geo.size.height * 0.65, 180)
                                    let next = min(max(dragStartValue + delta, 0.0), 1.0)
                                    controller.setVolume(Float(next))
                                    showHudMeter(icon: next < 0.02 ? "speaker.slash.fill" : "speaker.wave.2.fill", value: next)
                                case .none:
                                    break
                                }
                            }
                            .onEnded { _ in
                                if dragAxis == .horizontal, let delta = swipeSeekDelta {
                                    performSeek(by: delta)
                                }
                                dragAxis = nil
                                swipeSeekDelta = nil
                                scheduleAutoHide()
                            }
                    )
            }

            if isHoldSpeedActive {
                VStack {
                    HStack(spacing: 6) {
                        Image(systemName: "forward.fill")
                        Text(String(format: "%gx Speed", store.holdToSpeedValue))
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                    .padding(.top, 22)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            if let icon = hudMeterIcon, let val = hudMeterValue {
                HStack(spacing: 10) {
                    Image(systemName: icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    ProgressView(value: val)
                        .tint(store.theme.accent)
                        .frame(width: 110)
                    Text("\(Int(round(val * 100)))%")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            if let failover = controller.failoverNotice {
                VStack {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.bold))
                        Text(failover)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                    .padding(.top, 22)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.opacity)
                .task(id: failover) {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    if controller.failoverNotice == failover {
                        controller.failoverNotice = nil
                    }
                }
            }

            if let notice = tempSubtitleNotice {
                VStack {
                    Spacer()
                    Text(notice)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                        .padding(.bottom, 120)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            if store.pauseOverlayEnabled && !controller.isPlaying && !showControls && !isControlsLocked && !controller.isBuffering && controller.playbackError == nil {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(
                        colors: [Color.black.opacity(0.20), Color.black.opacity(0.55), Color.black.opacity(0.88)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("You're watching")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.78))

                        if let logo = resolvedSessionLogoURL {
                            AsyncImage(url: logo) { phase in
                                if case .success(let img) = phase {
                                    img.resizable()
                                        .scaledToFit()
                                        .frame(maxWidth: 260, maxHeight: 92, alignment: .leading)
                                } else {
                                    Text(session.meta?.name ?? session.title)
                                        .font(.system(size: 32, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .lineLimit(2)
                                }
                            }
                        } else {
                            Text(session.meta?.name ?? session.title)
                                .font(.system(size: 32, weight: .heavy))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                        }

                        if let s = session.season, let e = session.episode {
                            Text("S\(s) E\(e)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.82))
                        }

                        if let epTitle = session.episodeTitle, !epTitle.isEmpty {
                            Text(epTitle)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                        } else if let sub = session.subtitle, !sub.isEmpty {
                            Text(sub)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                        }

                        if let overview = session.episodeOverview ?? session.meta?.description, !overview.isEmpty {
                            Text(overview)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.76))
                                .lineLimit(3)
                                .frame(maxWidth: 420, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 42)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            if let seekBadge = doubleTapSeekText {
                HStack(spacing: 6) {
                    Image(systemName: seekBadge.hasPrefix("-") ? "gobackward.\(store.seekStepSeconds)" : "goforward.\(store.seekStepSeconds)")
                    Text(seekBadge)
                        .font(.headline.monospacedDigit())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
            }

            if let delta = swipeSeekDelta {
                HStack(spacing: 6) {
                    Image(systemName: delta >= 0 ? "goforward.10" : "gobackward.10")
                    Text(String(format: "%+.0fs", delta))
                        .font(.headline.monospacedDigit())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
            }

            if isControlsLocked {
                if showControls {
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                withAnimation(.snappy) {
                                    isControlsLocked = false
                                    showControls = true
                                }
                                scheduleAutoHide()
                            } label: {
                                Label("Unlock", systemImage: "lock.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                            }
                            .padding(.top, 18)
                            .padding(.trailing, 18)
                        }
                        Spacer()
                    }
                    .transition(.opacity)
                }
            } else if showControls || showInfoOverlay {
                hudOverlay
                    .transition(.opacity)
            }

            if shouldShowUpNextCard, let nextId = resolvedNextVideoId {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        upNextCard(nextVideoId: nextId)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, (showControls || showInfoOverlay) ? 158 : 26)
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            if shouldShowMovieRecCard, let rec = movieRecommendations.first {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        movieRecCard(rec)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, (showControls || showInfoOverlay) ? 158 : 26)
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            if store.showSkipButtons,
               store.skipIntroEnabled,
               let seg = activeSkipSegment,
               !shouldShowUpNextCard,
               !shouldShowMovieRecCard {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        skipSegmentPill(seg)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, (showControls || showInfoOverlay) ? 158 : 28)
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .onReceive(playbackTick) { _ in
            controller.pollState()
            preloadNextEpisodeIfNeeded()
            if store.skipIntroEnabled,
               let seg = activeSkipSegment,
               seg.autoSkip,
               !autoSkippedIds.contains(seg.id) {
                autoSkippedIds.insert(seg.id)
                controller.seek(to: seg.endSeconds)
                showTempSubtitlesNotice("Skipped \(seg.label)")
            }
            if let deadline = sleepDeadline, Date() >= deadline {
                sleepDeadline = nil
                sleepTimerMinutes = nil
                if controller.isPlaying {
                    controller.togglePlayPause()
                }
            }
        }
        .onChange(of: session.episode) { oldEp, newEp in
            guard oldEp != newEp, newEp != nil else { return }
            sessionEpisodesWatched += 1
            if store.bingeBreakThreshold > 0 && sessionEpisodesWatched >= store.bingeBreakThreshold {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    showBingeBreakBanner = true
                }
            }
        }
        .onChange(of: controller.playbackRate) { _, newRate in
            if let meta = session.meta {
                store.savePlaybackPreference(for: meta, speed: Double(newRate))
            }
        }
        .onChange(of: controller.subtitleSyncOffset) { _, newOffset in
            if let meta = session.meta {
                store.savePlaybackPreference(for: meta, subtitleDelayMs: Int((newOffset * 1000).rounded()))
            }
        }
        .overlay(alignment: .top) {
            if showBingeBreakBanner {
                HStack(spacing: 12) {
                    Image(systemName: "figure.walk")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(store.theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quick stretch?")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("\(sessionEpisodesWatched) episodes in a row.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Pause") {
                        controller.pause()
                        showBingeBreakBanner = false
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.14), in: Capsule())

                    Button("Continue") {
                        sessionEpisodesWatched = 0
                        showBingeBreakBanner = false
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(store.theme.accent, in: Capsule())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7))
                .padding(.horizontal, 20)
                .padding(.top, 56)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay {
            if store.midnightDimmerAmount > 0.01 {
                Color.black.opacity(store.midnightDimmerAmount)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            if store.ambilightGlowEnabled {
                ambilightEdgeGlowOverlay
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            if store.theaterModeEnabled {
                RadialGradient(
                    colors: [.clear, .clear, .black.opacity(0.62)],
                    center: .center,
                    startRadius: 120,
                    endRadius: 520
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $showXRaySheet) {
            xRayExperienceSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            configureAudioSession()
            controller.stripSDH = store.subtitleStripSDH
            if let savedMode = VideoGravityMode.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(store.resizeModeRaw) == .orderedSame }) {
                videoGravity = savedMode
            }
            if let prefAudio = store.preferredAudioTrack(for: session.meta) {
                selectedAudioTrack = prefAudio
                controller.preferredAudioTrackName = prefAudio
            }
            if let prefSub = store.preferredSubtitleTrack(for: session.meta) {
                controller.preferredEmbeddedSubtitleName = prefSub
                if prefSub == "Off" {
                    selectedSubtitle = "Off"
                }
            }
            if !hasLoadedStream {
                hasLoadedStream = true
                if let parked = PlayerPictureInPictureParking.shared.takeParkedIfMatching(sessionId: session.id) {
                    controller.attachParkedMPV(
                        parked,
                        urls: allURLs,
                        headers: session.headers,
                        defaultSpeed: store.defaultPlaybackSpeed,
                        volumeMultiplier: store.nightMode.volumeMultiplier
                    )
                    fetchExternalSubtitles()
                    configureMetadataAndNextEpisode()
                } else {
                    controller.load(
                        urls: allURLs,
                        headers: session.headers,
                        resumePosition: session.resumePosition,
                        defaultSpeed: store.defaultPlaybackSpeed,
                        volumeMultiplier: store.nightMode.volumeMultiplier
                    )
                    fetchExternalSubtitles()
                    configureMetadataAndNextEpisode()
                }
                let motionProfile = store.resolvedMotionSmoothingProfile(isAnime: session.meta?.isAnime == true)
                controller.mpvController?.setMotionInterpolation(motionProfile.enabled, tscale: motionProfile.tscale)
            }
        }
        .onChange(of: store.nightModeRaw) { _, _ in
            controller.setVolume(store.nightMode.volumeMultiplier)
        }
        .focusable()
        .onKeyPress(.space) {
            guard !isControlsLocked, activePanel == .none else { return .ignored }
            controller.togglePlayPause()
            scheduleAutoHide()
            return .handled
        }
        .onKeyPress(.leftArrow) {
            guard !isControlsLocked, activePanel == .none else { return .ignored }
            let step = Double(max(5, store.seekStepSeconds))
            performSeek(by: -step)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            guard !isControlsLocked, activePanel == .none else { return .ignored }
            let step = Double(max(5, store.seekStepSeconds))
            performSeek(by: step)
            return .handled
        }
        .onKeyPress(.upArrow) {
            guard !isControlsLocked, activePanel == .none else { return .ignored }
            let nextVol = min(1.0, (controller.player?.volume ?? store.nightMode.volumeMultiplier) + 0.1)
            controller.setVolume(nextVol)
            showHudMeter(icon: "speaker.wave.2.fill", value: Double(nextVol))
            return .handled
        }
        .onKeyPress(.downArrow) {
            guard !isControlsLocked, activePanel == .none else { return .ignored }
            let nextVol = max(0.0, (controller.player?.volume ?? store.nightMode.volumeMultiplier) - 0.1)
            controller.setVolume(nextVol)
            showHudMeter(icon: "speaker.wave.1.fill", value: Double(nextVol))
            return .handled
        }
        .onKeyPress(.escape) {
            guard !isControlsLocked else { return .ignored }
            if activePanel != .none {
                activePanel = .none
            } else {
                saveProgress()
                controller.stopAndReleasePlayer()
                store.activeSession = nil
                store.isMiniPlayerPlaying = false
                store.isPlayerPresented = false
                dismiss()
            }
            return .handled
        }
        .onChange(of: store.subtitleStripSDH) { _, newValue in
            controller.stripSDH = newValue
        }
        .onChange(of: controller.playbackError) { _, newErr in
            if newErr != nil, !useWebFallback, !session.headers.isEmpty {
                controller.stopAndReleasePlayer()
                useWebFallback = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: playerPictureInPictureDidStartNotification)) { _ in
            guard UIApplication.shared.applicationState == .active,
                  let mpv = controller.mpvController,
                  store.isPlayerPresented else { return }
            _ = PlayerPictureInPictureParking.shared.park(player: mpv, sessionId: session.id)
            saveProgress()
            store.isMiniPlayerPlaying = true
            store.isPlayerPresented = false
        }
        .onDisappear {
            autoHideTask?.cancel()
            holdSpeedTask?.cancel()
            tempSubtitleTask?.cancel()
            hudMeterClearTask?.cancel()
            saveProgress()
            let keepingParkedPiP = PlayerPictureInPictureParking.shared.hasParkedPlayer || controller.isPiPActive
            if keepingParkedPiP {
                return
            }
            if store.activeSession == nil {
                controller.stopAndReleasePlayer()
            } else {
                controller.cleanupObservers()
            }
        }
    }

    private var resolvedSessionLogoURL: URL? {
        if let url = session.logoURL { return url }
        if let url = session.meta?.logoURL { return url }
        if let id = session.meta?.id, id.hasPrefix("tt") {
            return URL(string: "https://images.metahub.space/logo/medium/\(id)/img")
        }
        return nil
    }

    private var shouldShowUpNextCard: Bool {
        guard !upNextDismissed, resolvedNextVideoId != nil, session.season != nil, session.episode != nil else { return false }
        if controller.hasReachedEnd { return true }
        return controller.durationSeconds > 60 && controller.currentSeconds >= controller.durationSeconds - 25
    }

    private var shouldShowMovieRecCard: Bool {
        guard !movieRecDismissed,
              session.meta?.type == "movie",
              !movieRecommendations.isEmpty else { return false }
        if controller.hasReachedEnd { return true }
        return controller.durationSeconds > 600 && controller.currentSeconds >= controller.durationSeconds - 240
    }

    private var activeSkipSegment: PlayerSkipSegment? {
        let now = controller.currentSeconds
        return skipSegments.first { seg in
            !dismissedSkipIds.contains(seg.id) &&
            now >= seg.startSeconds &&
            now < max(seg.endSeconds - 0.5, seg.startSeconds + 1.0)
        }
    }

    private func skipSegmentPill(_ seg: PlayerSkipSegment) -> some View {
        HStack(spacing: 8) {
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                dismissedSkipIds.insert(seg.id)
                controller.seek(to: seg.endSeconds)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "forward.fill")
                        .font(.caption.weight(.bold))
                    Text("Skip \(seg.label)")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.white, in: Capsule())
            }

            Button {
                withAnimation(.easeOut(duration: 0.2)) {
                    _ = dismissedSkipIds.insert(seg.id)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 28, height: 28)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
        }
        .padding(6)
        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
    }

    private func fetchExternalSubtitles() {
        guard let meta = session.meta else { return }
        let rawTargetId = session.videoId ?? meta.id
        Task {
            var queryId = rawTargetId
            if !queryId.hasPrefix("tt") {
                if meta.id.hasPrefix("tmdb:") {
                    let tmdbNum = meta.id.replacingOccurrences(of: "tmdb:", with: "")
                    if let resolvedImdb = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: meta.type) {
                        if let s = session.season, let e = session.episode {
                            queryId = "\(resolvedImdb):\(s):\(e)"
                        } else {
                            queryId = resolvedImdb
                        }
                    }
                }
            }

            let tracks = await store.fetchSubtitles(type: meta.type, id: queryId)
            controller.externalSubtitles = tracks

            let seriesSubPref = store.preferredSubtitleTrack(for: meta)
            let targetLang = seriesSubPref ?? store.preferredSubtitleLanguage
            if selectedSubtitle == "Off" && targetLang != "Off" {
                let pref = targetLang.lowercased()
                if let match = tracks.first(where: {
                    $0.displayLanguage.lowercased().contains(pref) || $0.lang.lowercased().hasPrefix(pref.prefix(2))
                }) {
                    selectedSubtitle = "\(match.displayLanguage) #1"
                    controller.loadExternalSubtitle(track: match)
                }
            }
        }
    }

    private func configureMetadataAndNextEpisode() {
        controller.configureNowPlaying(
            title: session.meta?.name ?? session.title,
            subtitle: session.subtitle,
            artworkURL: session.meta?.posterURL ?? session.meta?.backgroundURL
        )
        resolvedNextTitle = session.nextEpisodeTitle
        resolvedNextSubtitle = session.nextEpisodeSubtitle
        resolvedNextVideoId = session.nextEpisodeVideoId
        resolvedNextSeason = session.nextEpisodeSeason
        resolvedNextEpisode = session.nextEpisodeNumber
        resolvedNextThumbURL = session.nextEpisodeThumbnailURL

        guard let meta = session.meta else { return }

        if let pref = store.playbackPreference(for: meta) {
            if let savedSpeed = pref.speed, savedSpeed >= 0.5 && savedSpeed <= 3.0 {
                controller.setPlaybackRate(Float(savedSpeed))
            }
            if let savedDelay = pref.subtitleDelayMs {
                controller.mpvController?.setSubtitleDelayMs(savedDelay)
            }
        }

        controller.mpvController?.applyAudioEnhancementMode(store.audioNightMode)
        controller.mpvController?.applySecondarySubtitle(enabled: store.dualSubtitlesEnabled, language: store.secondarySubtitleLanguage)
        if store.autoOriginalAudioByCountry {
            if meta.isAnime {
                controller.mpvController?.applyOriginalAudioLanguage("jpn")
            } else {
                Task {
                    let details = await store.fetchDetails(for: meta)
                    let c = (details?.country ?? "").lowercased()
                    let lang: String? = {
                        if c.contains("japan") { return "jpn" }
                        if c.contains("korea") { return "kor" }
                        if c.contains("france") { return "fra" }
                        if c.contains("spain") || c.contains("mexico") { return "spa" }
                        if c.contains("germany") { return "deu" }
                        if c.contains("italy") { return "ita" }
                        return nil
                    }()
                    if let lang {
                        await MainActor.run {
                            controller.mpvController?.applyOriginalAudioLanguage(lang)
                        }
                    }
                }
            }
        }
        controller.mpvController?.applyQuickSubtitleAppearance(
            fontFamily: store.subtitleFontFamily,
            outlineStyle: store.subtitleOutlineStyle,
            colorHex: store.effectiveSubtitleColorHex
        )
        startAmbilightSamplingIfNeeded(for: meta)

        if store.skipIntroEnabled {
            fetchIntroDBSegments(for: meta)
        }

        if meta.type == "movie" {
            Task {
                guard let detail = await store.fetchDetails(for: meta) else { return }
                let candidates = (detail.recommendations ?? []).filter { item in
                    item.id != meta.id && !store.isWatched(item)
                }
                await MainActor.run {
                    movieRecommendations = Array(candidates.prefix(5))
                }
            }
            return
        }

        guard resolvedNextVideoId == nil,
              let s = session.season,
              let e = session.episode else { return }

        Task {
            guard let detail = await store.fetchDetails(for: meta) else { return }
            let eps = (detail.videos ?? []).sorted {
                if ($0.season ?? 0) != ($1.season ?? 0) { return ($0.season ?? 0) < ($1.season ?? 0) }
                return $0.episodeNumber < $1.episodeNumber
            }
            guard let idx = eps.firstIndex(where: { $0.season == s && $0.episode == e }),
                  idx + 1 < eps.count else { return }
            var nextIdx = idx + 1
            if store.skipFillerEpisodes {
                while nextIdx < eps.count && eps[nextIdx].animeTag == .filler {
                    nextIdx += 1
                }
            }
            guard nextIdx < eps.count else { return }
            let nextEp = eps[nextIdx]
            let nextId = !nextEp.id.isEmpty ? nextEp.id : "\(meta.id):\(nextEp.season ?? s):\(nextEp.episode ?? (e + 1))"
            await MainActor.run {
                resolvedNextTitle = nextEp.displayTitle
                if let ns = nextEp.season, let ne = nextEp.episode {
                    resolvedNextSubtitle = "S\(ns) E\(ne)"
                }
                resolvedNextVideoId = nextId
                resolvedNextSeason = nextEp.season
                resolvedNextEpisode = nextEp.episode
                resolvedNextThumbURL = nextEp.thumbnailURL
            }
        }
    }

    private var isAirPodsOrHeadphonesConnected: Bool {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        return outputs.contains { out in
            let name = out.portName.lowercased()
            return name.contains("airpods")
                || name.contains("beats")
                || out.portType == .headphones
                || out.portType == .bluetoothA2DP
                || out.portType == .bluetoothLE
        }
    }

    private var previousEpisodeForRecap: MetaVideo? {
        guard let details = xRayDetails,
              let videos = details.videos,
              !videos.isEmpty,
              let s = session.season,
              let e = session.episode else { return nil }
        let ordered = videos.sorted {
            let ls = $0.season ?? 0
            let rs = $1.season ?? 0
            if ls != rs { return ls < rs }
            return ($0.episode ?? 0) < ($1.episode ?? 0)
        }
        guard let idx = ordered.firstIndex(where: { $0.season == s && $0.episode == e }), idx > 0 else {
            return nil
        }
        return ordered[idx - 1]
    }

    @ViewBuilder
    private var xRayExperienceSheet: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker("Section", selection: $xRayTab) {
                    Text("X-Ray").tag(0)
                    Text("Recap").tag(1)
                    Text("Moments").tag(2)
                    Text("Audio").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if xRayTab == 0 {
                            xRayCastAndTriviaContent
                        } else if xRayTab == 1 {
                            xRayRecapContent
                        } else if xRayTab == 2 {
                            xRayMomentsAndChaptersContent
                        } else {
                            xRayAudioTheaterContent
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .background(Color(hex: 0x0C0D12).ignoresSafeArea())
            .navigationTitle(session.meta?.name ?? "In This Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showXRaySheet = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var xRayCastAndTriviaContent: some View {
        if isLoadingXRay {
            HStack(spacing: 10) {
                ProgressView()
                Text("Loading cast & details…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 20)
        } else if let d = xRayDetails {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    if let year = d.releaseInfo, !year.isEmpty {
                        Text(year).font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.white.opacity(0.10), in: Capsule())
                    }
                    if let rated = d.rated, !rated.isEmpty {
                        Text(rated).font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.white.opacity(0.10), in: Capsule())
                    }
                    if let runtime = d.runtime, !runtime.isEmpty {
                        Text(runtime).font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.white.opacity(0.10), in: Capsule())
                    }
                    if let rating = d.imdbRating, !rating.isEmpty {
                        Text("★ \(rating)").font(.caption.weight(.bold)).foregroundStyle(.yellow)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.white.opacity(0.10), in: Capsule())
                    }
                }

                if let dirs = d.director, !dirs.isEmpty {
                    Text("Directed by \(dirs.joined(separator: ", "))")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.88))
                }
                if let awards = d.awards, !awards.isEmpty {
                    Label(awards, systemImage: "trophy.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow.opacity(0.9))
                }

                if let credits = d.castCredits, !credits.isEmpty {
                    Text("Cast")
                        .font(.headline)
                        .padding(.top, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(credits.prefix(16)) { person in
                                VStack(spacing: 6) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.white.opacity(0.12))
                                            .frame(width: 58, height: 58)
                                        if let url = person.profileURL {
                                            CachedAsyncImage(url: url) { img in
                                                img.resizable().scaledToFill()
                                            } placeholder: {
                                                Text(person.initials)
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(.white.opacity(0.75))
                                            }
                                            .frame(width: 58, height: 58)
                                            .clipShape(Circle())
                                        } else {
                                            Text(person.initials)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white.opacity(0.75))
                                        }
                                    }
                                    Text(person.name)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    if let role = person.role, !role.isEmpty {
                                        Text(role)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .frame(width: 74)
                            }
                        }
                    }
                } else if let cast = d.cast, !cast.isEmpty {
                    Text("Cast")
                        .font(.headline)
                        .padding(.top, 4)
                    Text(cast.prefix(12).joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            Text("No extra cast or trivia details available for this title yet.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var xRayRecapContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Spoiler-Free Recap", systemImage: "text.bubble.fill")
                .font(.headline)
                .foregroundStyle(store.theme.accent)

            if let prev = previousEpisodeForRecap {
                Text("Previously on S\(prev.season ?? 0) E\(prev.episode ?? 0): \(prev.displayTitle)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text((prev.overview?.isEmpty == false) ? (prev.overview ?? "") : "No summary available for the previous episode.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineSpacing(3)
            } else if let desc = xRayDetails?.description ?? session.meta?.description, !desc.isEmpty {
                Text(session.meta?.type == "series" ? "Series Premise (no prior episode to spoil)" : "Story So Far")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(desc)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineSpacing(3)
            } else {
                Text("No recap available yet for this title.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func formattedTimeShort(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    @ViewBuilder
    private var xRayMomentsAndChaptersContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let meta = session.meta {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Pin This Moment", systemImage: "bookmark.fill")
                            .font(.headline)
                        Spacer()
                        Text(formattedTimeShort(controller.currentSeconds))
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(store.theme.accent)
                    }

                    HStack(spacing: 8) {
                        ForEach(["🔥", "😂", "🤯", "⭐"], id: \.self) { emoji in
                            Button {
                                let label = session.episode.map { "S\(session.season ?? 0)E\($0)" } ?? "Pinned"
                                store.addSceneBookmark(for: meta, timestampSeconds: controller.currentSeconds, emoji: emoji, label: label)
                            } label: {
                                Text(emoji)
                                    .font(.title3)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    let bookmarks = store.sceneBookmarks(for: meta)
                    if !bookmarks.isEmpty {
                        Divider().overlay(Color.white.opacity(0.12))
                        ForEach(bookmarks) { bm in
                            HStack(spacing: 10) {
                                Button {
                                    controller.seek(to: bm.timestampSeconds)
                                    showXRaySheet = false
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(bm.emoji)
                                        Text(formattedTimeShort(bm.timestampSeconds))
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(.white)
                                        Text(bm.title)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Image(systemName: "play.fill")
                                            .font(.caption2)
                                            .foregroundStyle(store.theme.accent)
                                    }
                                }
                                .buttonStyle(.plain)

                                Button(role: .destructive) {
                                    store.removeSceneBookmark(id: bm.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .padding(14)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            let chapters = controller.mpvController?.currentChapterSegments() ?? []
            VStack(alignment: .leading, spacing: 8) {
                Label("Chapters", systemImage: "list.bullet.indent")
                    .font(.headline)
                if chapters.isEmpty {
                    Text("No embedded chapter markers found in this stream.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(chapters.enumerated()), id: \.offset) { idx, ch in
                        Button {
                            controller.seek(to: ch.start)
                            showXRaySheet = false
                        } label: {
                            HStack {
                                Text(ch.title.isEmpty ? "Chapter \(idx + 1)" : ch.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer()
                                Text(formattedTimeShort(ch.start))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(store.theme.accent)
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    @ViewBuilder
    private var xRayAudioTheaterContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Smart Audio Mode")
                    .font(.headline)
                Text("Uses mpv audio filters to boost voices or compress loud explosions at night.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    ForEach(["Off", "Dialogue", "Night"], id: \.self) { mode in
                        let selected = store.audioNightMode == mode
                        Button {
                            store.audioNightMode = mode
                            controller.mpvController?.applyAudioEnhancementMode(mode)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: mode == "Dialogue" ? "waveform.badge.magnifyingglass" : (mode == "Night" ? "moon.stars.fill" : "speaker.wave.2"))
                                    .font(.caption)
                                Text(mode == "Dialogue" ? "Dialogue" : (mode == "Night" ? "Night Mode" : "Off"))
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(selected ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? store.theme.accent : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Spatial Theater Mode", systemImage: "airpodspro")
                        .font(.headline)
                    Spacer()
                    Text(isAirPodsOrHeadphonesConnected ? "Headphones Ready" : "No Headphones")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isAirPodsOrHeadphonesConnected ? .green : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.08), in: Capsule())
                }
                Text("Adds a subtle cinema vignette around the picture and optimizes playback for head-tracked spatial audio with AirPods.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Enable Theater Mode", isOn: $store.theaterModeEnabled)
                    .tint(store.theme.accent)
            }
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Label("Scene-Reactive Ambilight", systemImage: "light.recessed.3.fill")
                    .font(.headline)
                Text("Projects a soft, dynamic color glow onto the letterbox bars around the video.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Enable Ambilight Glow", isOn: $store.ambilightGlowEnabled)
                    .tint(store.theme.accent)
                    .onChange(of: store.ambilightGlowEnabled) { _, enabled in
                        if enabled, let meta = session.meta {
                            startAmbilightSamplingIfNeeded(for: meta)
                        } else {
                            ambilightTask?.cancel()
                            ambilightTask = nil
                        }
                    }
                if store.ambilightGlowEnabled {
                    HStack {
                        Text("Intensity")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Slider(value: $store.ambilightIntensity, in: 0.2...0.95, step: 0.05)
                            .tint(store.theme.accent)
                        Text("\(Int(store.ambilightIntensity * 100))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                }
            }
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Label("Midnight OLED Dimmer", systemImage: "moon.fill")
                    .font(.headline)
                Text("Dims even below iOS's minimum brightness for pitch-black bedroom watching.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Text("Dimmer")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Slider(value: $store.midnightDimmerAmount, in: 0.0...0.65, step: 0.05)
                        .tint(store.theme.accent)
                    Text("\(Int(store.midnightDimmerAmount * 100))%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }
                Toggle("Dual Subtitles (Top + Bottom)", isOn: $store.dualSubtitlesEnabled)
                    .tint(store.theme.accent)
                    .onChange(of: store.dualSubtitlesEnabled) { _, enabled in
                        controller.mpvController?.applySecondarySubtitle(enabled: enabled, language: store.secondarySubtitleLanguage)
                    }
            }
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Label("Crossfade & Zen Mode", systemImage: "slider.horizontal.2.square.on.square")
                    .font(.headline)
                Toggle("Smooth Audio Crossfade on Pause", isOn: $store.audioCrossfadeEnabled)
                    .tint(store.theme.accent)
                Toggle("Minimal Controls (Zen Mode)", isOn: $store.zenPlayerMode)
                    .tint(store.theme.accent)
                Toggle("Auto-Skip Recap When Bingeing", isOn: $store.autoSkipRecapWhenBingeing)
                    .tint(store.theme.accent)
                Toggle("Ambient Subtitle Glow", isOn: $store.ambientSubtitleGlow)
                    .tint(store.theme.accent)
            }
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Label("Binge Break Nudges", systemImage: "figure.walk")
                    .font(.headline)
                Text("Shows a gentle stretch reminder after watching several episodes back-to-back.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach([0, 2, 3, 4], id: \.self) { count in
                        let selected = store.bingeBreakThreshold == count
                        Button {
                            store.bingeBreakThreshold = count
                        } label: {
                            Text(count == 0 ? "Off" : "\(count) eps")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selected ? .black : .white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(selected ? store.theme.accent : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    @ViewBuilder
    private var ambilightEdgeGlowOverlay: some View {
        let strength = store.ambilightIntensity
        ZStack {
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [ambilightTopColor.opacity(strength * 0.82), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 110)
                Spacer()
                LinearGradient(
                    colors: [.clear, ambilightBottomColor.opacity(strength * 0.82)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 110)
            }
            HStack(spacing: 0) {
                LinearGradient(
                    colors: [ambilightLeftColor.opacity(strength * 0.65), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 84)
                Spacer()
                LinearGradient(
                    colors: [.clear, ambilightRightColor.opacity(strength * 0.65)],
                    startPoint: .trailing,
                    endPoint: .leading
                )
                .frame(width: 84)
            }
        }
        .blur(radius: 24)
        .blendMode(.screen)
        .animation(.easeInOut(duration: 1.15), value: ambilightTopColor)
        .animation(.easeInOut(duration: 1.15), value: ambilightBottomColor)
        .animation(.easeInOut(duration: 1.15), value: ambilightLeftColor)
        .animation(.easeInOut(duration: 1.15), value: ambilightRightColor)
    }

    private func startAmbilightSamplingIfNeeded(for meta: MetaPreview) {
        guard store.ambilightGlowEnabled else { return }
        ambilightTask?.cancel()
        let fallbackAccent = store.theme.accent
        ambilightTask = Task {
            // Seed immediately from artwork/backdrop URL if available
            if let raw = meta.background ?? meta.poster,
               let url = URL(string: raw),
               let (data, _) = try? await URLSession.shared.data(from: url),
               let img = UIImage(data: data),
               let edges = Self.extractEdgeColors(from: img) {
                await MainActor.run {
                    ambilightTopColor = edges.top
                    ambilightBottomColor = edges.bottom
                    ambilightLeftColor = edges.left
                    ambilightRightColor = edges.right
                }
            } else {
                await MainActor.run {
                    ambilightTopColor = fallbackAccent.opacity(0.6)
                    ambilightBottomColor = fallbackAccent.opacity(0.45)
                    ambilightLeftColor = fallbackAccent.opacity(0.5)
                    ambilightRightColor = fallbackAccent.opacity(0.5)
                }
            }

            // Gently breathe/shift hues on a lightweight 3s cadence while playing
            var phase = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled else { break }
                let playing = await MainActor.run { controller.isPlaying && store.ambilightGlowEnabled }
                guard playing else { continue }
                phase = (phase + 1) % 4
                await MainActor.run {
                    switch phase {
                    case 1:
                        let t = ambilightTopColor
                        ambilightTopColor = ambilightLeftColor
                        ambilightLeftColor = ambilightBottomColor
                        ambilightBottomColor = ambilightRightColor
                        ambilightRightColor = t
                    case 2:
                        let t = ambilightTopColor
                        ambilightTopColor = ambilightRightColor
                        ambilightRightColor = ambilightBottomColor
                        ambilightBottomColor = ambilightLeftColor
                        ambilightLeftColor = t
                    default:
                        break
                    }
                }
            }
        }
    }

    private static func extractEdgeColors(from image: UIImage) -> (top: Color, bottom: Color, left: Color, right: Color)? {
        guard let cg = image.cgImage else { return nil }
        let w = 16
        let h = 16
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * w
        var buffer = [UInt8](repeating: 0, count: h * bytesPerRow)
        guard let ctx = CGContext(
            data: &buffer,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

        func avgColor(xs: Range<Int>, ys: Range<Int>) -> Color {
            var r: Double = 0, g: Double = 0, b: Double = 0, c: Double = 0
            for y in ys {
                for x in xs {
                    let i = (y * w + x) * 4
                    r += Double(buffer[i]) / 255.0
                    g += Double(buffer[i + 1]) / 255.0
                    b += Double(buffer[i + 2]) / 255.0
                    c += 1
                }
            }
            guard c > 0 else { return .clear }
            return Color(red: r / c, green: g / c, blue: b / c)
        }

        return (
            top: avgColor(xs: 0..<w, ys: 0..<3),
            bottom: avgColor(xs: 0..<w, ys: (h - 3)..<h),
            left: avgColor(xs: 0..<3, ys: 0..<h),
            right: avgColor(xs: (w - 3)..<w, ys: 0..<h)
        )
    }

    private func fetchIntroDBSegments(for meta: MetaPreview) {
        let season = session.season
        let episode = session.episode
        let apiKey = store.introDbApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let autoMovieCredits = store.autoSkipMovieCredits
        let autoPostCredits = store.autoSkipPostCredits

        Task {
            var imdbId = meta.id
            if !imdbId.hasPrefix("tt") && meta.id.hasPrefix("tmdb:") {
                let tmdbNum = meta.id.replacingOccurrences(of: "tmdb:", with: "")
                if let resolved = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: meta.type) {
                    imdbId = resolved
                }
            }
            let baseId = imdbId.split(separator: ":").first.map(String.init) ?? imdbId
            guard baseId.hasPrefix("tt") else { return }

            var comps = URLComponents(string: "https://api.introdb.app/segments")
            var items: [URLQueryItem] = [URLQueryItem(name: "imdb_id", value: baseId)]
            if meta.type == "movie" {
                items.append(URLQueryItem(name: "is_movie", value: "true"))
            } else if let s = season, let e = episode {
                items.append(URLQueryItem(name: "season", value: "\(s)"))
                items.append(URLQueryItem(name: "episode", value: "\(e)"))
            } else {
                return
            }
            comps?.queryItems = items
            guard let url = comps?.url else { return }

            var req = URLRequest(url: url)
            req.timeoutInterval = 8
            if !apiKey.isEmpty {
                req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            }

            var loaded: [PlayerSkipSegment] = []

            if let (data, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let decoded = try? JSONDecoder().decode(IntroDBResponse.self, from: data) {
                if let intro = decoded.intro,
                   let start = intro.resolvedStartSeconds,
                   let end = intro.resolvedEndSeconds,
                   end > start {
                    loaded.append(PlayerSkipSegment(id: "intro", label: "Intro", startSeconds: start, endSeconds: end, autoSkip: false))
                }
                if let recap = decoded.recap,
                   let start = recap.resolvedStartSeconds,
                   let end = recap.resolvedEndSeconds,
                   end > start {
                    loaded.append(PlayerSkipSegment(id: "recap", label: "Recap", startSeconds: start, endSeconds: end, autoSkip: store.autoSkipRecapWhenBingeing && sessionEpisodesWatched > 0))
                }
                if let outro = decoded.outro,
                   let start = outro.resolvedStartSeconds,
                   let end = outro.resolvedEndSeconds,
                   end > start {
                    loaded.append(PlayerSkipSegment(
                        id: "outro",
                        label: "Credits",
                        startSeconds: start,
                        endSeconds: end,
                        autoSkip: meta.type == "movie" && autoMovieCredits
                    ))
                }
                if let post = decoded.postCredits,
                   let start = post.resolvedStartSeconds,
                   let end = post.resolvedEndSeconds,
                   end > start {
                    loaded.append(PlayerSkipSegment(
                        id: "post_credits",
                        label: "Post-Credits",
                        startSeconds: start,
                        endSeconds: end,
                        autoSkip: autoPostCredits
                    ))
                }
            }

            if loaded.isEmpty && meta.isAnime, let ep = episode {
                loaded = await fetchAniSkipSegments(title: meta.name, episode: ep, autoPostCredits: autoPostCredits)
            }

            if loaded.isEmpty {
                let chapters = await MainActor.run { controller.mpvController?.currentChapterSegments() ?? [] }
                loaded = parseChapterSkipSegments(chapters, isMovie: meta.type == "movie", autoMovieCredits: autoMovieCredits, autoPostCredits: autoPostCredits)
            }

            if !loaded.isEmpty {
                await MainActor.run {
                    skipSegments = loaded
                }
            }
        }
    }

    private func fetchAniSkipSegments(title: String, episode: Int, autoPostCredits: Bool) async -> [PlayerSkipSegment] {
        guard let encodedTitle = title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let jikanURL = URL(string: "https://api.jikan.moe/v4/anime?q=\(encodedTitle)&limit=1") else {
            return []
        }
        var jikanReq = URLRequest(url: jikanURL)
        jikanReq.timeoutInterval = 8
        guard let (jData, jResp) = try? await URLSession.shared.data(for: jikanReq),
              let jHttp = jResp as? HTTPURLResponse,
              (200..<300).contains(jHttp.statusCode),
              let jJson = try? JSONSerialization.jsonObject(with: jData) as? [String: Any],
              let list = jJson["data"] as? [[String: Any]],
              let malId = list.first?["mal_id"] as? Int else {
            return []
        }

        let duration = Int(await MainActor.run { controller.durationSeconds })
        let epLen = duration > 0 ? duration : 1440
        guard let skipURL = URL(string: "https://api.aniskip.com/v2/skip-times/\(malId)/\(episode)?types[]=op&types[]=ed&types[]=recap&episodeLength=\(epLen)") else {
            return []
        }
        var skipReq = URLRequest(url: skipURL)
        skipReq.timeoutInterval = 8
        guard let (sData, sResp) = try? await URLSession.shared.data(for: skipReq),
              let sHttp = sResp as? HTTPURLResponse,
              (200..<300).contains(sHttp.statusCode),
              let sJson = try? JSONSerialization.jsonObject(with: sData) as? [String: Any],
              let results = sJson["results"] as? [[String: Any]] else {
            return []
        }

        var segments: [PlayerSkipSegment] = []
        for entry in results {
            guard let skipType = entry["skipType"] as? String,
                  let interval = entry["interval"] as? [String: Any],
                  let start = (interval["startTime"] as? NSNumber)?.doubleValue,
                  let end = (interval["endTime"] as? NSNumber)?.doubleValue,
                  end > start else { continue }
            switch skipType {
            case "op":
                segments.append(PlayerSkipSegment(id: "intro", label: "Opening", startSeconds: start, endSeconds: end, autoSkip: false))
            case "recap":
                segments.append(PlayerSkipSegment(id: "recap", label: "Recap", startSeconds: start, endSeconds: end, autoSkip: store.autoSkipRecapWhenBingeing && sessionEpisodesWatched > 0))
            case "ed":
                segments.append(PlayerSkipSegment(id: "outro", label: "Ending", startSeconds: start, endSeconds: end, autoSkip: autoPostCredits))
            default:
                break
            }
        }
        return segments
    }

    private func parseChapterSkipSegments(
        _ chapters: [(title: String, start: Double, end: Double)],
        isMovie: Bool,
        autoMovieCredits: Bool,
        autoPostCredits: Bool
    ) -> [PlayerSkipSegment] {
        var segments: [PlayerSkipSegment] = []
        for ch in chapters {
            let low = ch.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !low.isEmpty else { continue }
            if low.contains("recap") || low.contains("previously on") {
                segments.append(PlayerSkipSegment(id: "recap", label: "Recap", startSeconds: ch.start, endSeconds: ch.end, autoSkip: store.autoSkipRecapWhenBingeing && sessionEpisodesWatched > 0))
            } else if low.contains("post-credit") || low.contains("post credit") || low.contains("after credit") {
                segments.append(PlayerSkipSegment(id: "post_credits", label: "Post-Credits", startSeconds: ch.start, endSeconds: ch.end, autoSkip: autoPostCredits))
            } else if low == "op" || low.hasPrefix("op ") || low.contains("opening") || low.contains("intro") || low.contains("title sequence") {
                segments.append(PlayerSkipSegment(id: "intro", label: "Intro", startSeconds: ch.start, endSeconds: ch.end, autoSkip: false))
            } else if low == "ed" || low.hasPrefix("ed ") || low.contains("ending") || low.contains("outro") || low.contains("credits") {
                segments.append(PlayerSkipSegment(id: "outro", label: "Credits", startSeconds: ch.start, endSeconds: ch.end, autoSkip: isMovie && autoMovieCredits))
            }
        }
        return segments
    }

    private func preloadNextEpisodeIfNeeded() {
        guard store.preloadNextEpisodeSources,
              let meta = session.meta,
              meta.type != "movie",
              let nextId = resolvedNextVideoId,
              preloadedNextVideoId != nextId,
              preloadNextTask == nil else { return }

        let now = controller.currentSeconds
        let duration = controller.durationSeconds
        guard duration > 60 else { return }

        let nearOutroOrPostCredits = skipSegments.contains { seg in
            (seg.id == "outro" || seg.id == "post_credits") && now >= max(0, seg.startSeconds - 30)
        }
        let nearEnd = (duration - now) <= 150 || (now / duration) >= 0.85
        guard nearOutroOrPostCredits || nearEnd else { return }

        let targetSeason = resolvedNextSeason
        let targetEpisode = resolvedNextEpisode
        let currentSessionId = session.id
        InAppLogBridge.shared.info(tag: "PlayNext/iOS", message: "Preloading next episode sources id=\(nextId) S\(targetSeason ?? 0)E\(targetEpisode ?? 0)")

        preloadNextTask = Task {
            var altId: String? = nil
            if meta.id.hasPrefix("tmdb:"),
               let ns = targetSeason, let ne = targetEpisode,
               !nextId.hasPrefix("tt") {
                let tmdbNum = meta.id.replacingOccurrences(of: "tmdb:", with: "")
                if let imdb = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: meta.type) {
                    altId = "\(imdb):\(ns):\(ne)"
                }
            } else if meta.id.hasPrefix("tt"),
                      let ns = targetSeason, let ne = targetEpisode,
                      nextId != "\(meta.id):\(ns):\(ne)" {
                altId = "\(meta.id):\(ns):\(ne)"
            }

            var collected: [StreamItem] = []
            await store.fetchStreamsProgressive(type: meta.type, id: nextId, alternateId: altId) { batch in
                collected = batch
            }
            await MainActor.run {
                self.preloadNextTask = nil
                guard self.session.id == currentSessionId,
                      self.resolvedNextVideoId == nextId else { return }
                let playable = collected.filter { $0.playableURL != nil }
                if !playable.isEmpty {
                    self.preloadedNextVideoId = nextId
                    self.preloadedNextStreams = collected
                    InAppLogBridge.shared.info(tag: "PlayNext/iOS", message: "Preloaded \(playable.count) playable streams for id=\(nextId)")
                }
            }
        }
    }

    private func playNextEpisode() {
        guard !isLoadingNextEpisode,
              let meta = session.meta,
              let nextId = resolvedNextVideoId else { return }
        isLoadingNextEpisode = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        showTempNoticeOnly("Loading next episode…")
        saveProgress()
        let targetSeason = resolvedNextSeason
        let targetEpisode = resolvedNextEpisode
        let targetTitle = resolvedNextTitle
        let logoURL = resolvedSessionLogoURL
        let currentSessionId = session.id
        InAppLogBridge.shared.info(tag: "PlayNext/iOS", message: "Starting Play Next id=\(nextId) S\(targetSeason ?? 0)E\(targetEpisode ?? 0)")

        Task {
            var launched = false
            let launchFrom: ([StreamItem]) -> Void = { candidateStreams in
                guard !launched else { return }
                let ranked = store.prioritizeHealthyStreams(candidateStreams)
                guard let best = ranked.first(where: { $0.playableURL != nil }),
                      let url = best.playableURL else { return }
                launched = true
                let fallbacks = ranked.compactMap(\.playableURL).filter { $0 != url }
                let epSub: String? = {
                    if let ns = targetSeason, let ne = targetEpisode {
                        if let nt = targetTitle, !nt.isEmpty { return "S\(ns) E\(ne) • \(nt)" }
                        return "S\(ns) E\(ne)"
                    }
                    return targetTitle
                }()
                InAppLogBridge.shared.info(tag: "PlayNext/iOS", message: "Launching next episode host=\(url.host ?? "unknown") fallbacks=\(fallbacks.count)")
                Task { @MainActor in
                    guard self.session.id == currentSessionId else { return }
                    self.isLoadingNextEpisode = false
                    self.controller.stopAndReleasePlayer()
                    self.store.startPlayback(
                        title: meta.name,
                        subtitle: epSub,
                        episodeTitle: targetTitle,
                        episodeOverview: nil,
                        logoURL: logoURL,
                        url: url,
                        headers: best.requestHeaders,
                        fallbackURLs: Array(fallbacks.prefix(5)),
                        qualityBadges: best.detectedBadges,
                        meta: meta,
                        videoId: nextId,
                        season: targetSeason,
                        episode: targetEpisode,
                        resumePosition: 0
                    )
                }
            }

            // Safety timeout so the card never stays stuck on Loading...
            let timeoutTask = Task {
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                await MainActor.run {
                    if self.isLoadingNextEpisode && self.session.id == currentSessionId {
                        self.isLoadingNextEpisode = false
                        self.showTempSubtitlesNotice("Timed out loading next episode")
                        InAppLogBridge.shared.warn(tag: "PlayNext/iOS", message: "Timed out after 12s for id=\(nextId)")
                    }
                }
            }

            var altId: String? = nil
            if meta.id.hasPrefix("tmdb:"),
               let ns = targetSeason, let ne = targetEpisode,
               !nextId.hasPrefix("tt") {
                let tmdbNum = meta.id.replacingOccurrences(of: "tmdb:", with: "")
                if let imdb = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: meta.type) {
                    altId = "\(imdb):\(ns):\(ne)"
                }
            } else if meta.id.hasPrefix("tt"),
                      let ns = targetSeason, let ne = targetEpisode,
                      nextId != "\(meta.id):\(ns):\(ne)" {
                altId = "\(meta.id):\(ns):\(ne)"
            }

            if preloadedNextVideoId == nextId,
               preloadedNextStreams.contains(where: { $0.playableURL != nil }) {
                timeoutTask.cancel()
                launchFrom(preloadedNextStreams)
                return
            }

            var finalStreams: [StreamItem] = []
            await store.fetchStreamsProgressive(type: meta.type, id: nextId, alternateId: altId) { batch in
                finalStreams = batch
                if !launched, batch.contains(where: { $0.playableURL != nil }) {
                    timeoutTask.cancel()
                    launchFrom(batch)
                }
            }
            timeoutTask.cancel()

            if !launched {
                launchFrom(finalStreams)
            }
            if !launched {
                await MainActor.run {
                    if self.session.id == currentSessionId {
                        self.isLoadingNextEpisode = false
                        self.showTempSubtitlesNotice("No streams found for next episode")
                        InAppLogBridge.shared.warn(tag: "PlayNext/iOS", message: "No playable streams found for id=\(nextId) (total=\(finalStreams.count))")
                    }
                }
            }
        }
    }

    private func upNextCard(nextVideoId: String) -> some View {
        HStack(spacing: 12) {
            if let thumb = resolvedNextThumbURL ?? session.meta?.backgroundURL {
                AsyncImage(url: thumb) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Color.white.opacity(0.12)
                    }
                }
                .frame(width: 96, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            let countdownRatio = min(max(controller.currentSeconds / max(controller.durationSeconds, 1), 0), 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("NEXT EPISODE • \(resolvedNextSubtitle ?? "")")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(store.theme.accent)
                    .lineLimit(1)
                Text(resolvedNextTitle ?? "Next Episode")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Button {
                        XOHaptics.light()
                        playNextEpisode()
                    } label: {
                        HStack(spacing: 6) {
                            ZStack {
                                if isLoadingNextEpisode {
                                    ProgressView().controlSize(.mini).tint(.black)
                                } else {
                                    Circle()
                                        .stroke(Color.black.opacity(0.18), lineWidth: 2)
                                        .frame(width: 18, height: 18)
                                    Circle()
                                        .trim(from: 0, to: countdownRatio)
                                        .stroke(store.theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: 18, height: 18)
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 7, weight: .bold))
                                }
                            }
                            Text(isLoadingNextEpisode ? "Loading…" : "Play Next")
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white, in: Capsule())
                    }
                    .disabled(isLoadingNextEpisode)

                    Button("Dismiss") {
                        XOHaptics.soft()
                        withAnimation(.easeOut(duration: 0.2)) {
                            upNextDismissed = true
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 18, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(store.theme.accent.opacity(0.32), lineWidth: 1)
        )
        .gesture(
            DragGesture(minimumDistance: 16)
                .onEnded { value in
                    if value.translation.height > 36 || value.translation.width > 64 {
                        XOHaptics.soft()
                        withAnimation(.easeOut(duration: 0.22)) {
                            upNextDismissed = true
                        }
                    }
                }
        )
    }

    private func playRecommendedMovie(_ rec: MetaPreview) {
        guard !isLoadingMovieRec else { return }
        isLoadingMovieRec = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        showTempNoticeOnly("Loading \(rec.name)…")
        saveProgress()
        let currentSessionId = session.id
        InAppLogBridge.shared.info(tag: "UpNext/iOS", message: "Starting recommended movie id=\(rec.id) title=\(rec.name)")

        Task {
            var launched = false
            let launchFrom: ([StreamItem]) -> Void = { candidateStreams in
                guard !launched else { return }
                let ranked = store.prioritizeHealthyStreams(candidateStreams)
                guard let best = ranked.first(where: { $0.playableURL != nil }),
                      let url = best.playableURL else { return }
                launched = true
                let fallbacks = ranked.compactMap(\.playableURL).filter { $0 != url }
                InAppLogBridge.shared.info(tag: "UpNext/iOS", message: "Launching recommended movie host=\(url.host ?? "unknown") fallbacks=\(fallbacks.count)")
                Task { @MainActor in
                    guard self.session.id == currentSessionId else { return }
                    self.isLoadingMovieRec = false
                    self.controller.stopAndReleasePlayer()
                    self.store.startPlayback(
                        title: rec.name,
                        subtitle: rec.releaseInfo,
                        episodeTitle: nil,
                        episodeOverview: rec.description,
                        logoURL: rec.logoURL,
                        url: url,
                        headers: best.requestHeaders,
                        fallbackURLs: Array(fallbacks.prefix(5)),
                        qualityBadges: best.detectedBadges,
                        meta: rec,
                        videoId: nil,
                        season: nil,
                        episode: nil,
                        resumePosition: 0
                    )
                }
            }

            // Safety timeout so the recommendation card never stays stuck on Loading…
            let timeoutTask = Task {
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                await MainActor.run {
                    if self.isLoadingMovieRec && self.session.id == currentSessionId {
                        self.isLoadingMovieRec = false
                        self.showTempSubtitlesNotice("Timed out loading \(rec.name)")
                        InAppLogBridge.shared.warn(tag: "UpNext/iOS", message: "Timed out after 12s for id=\(rec.id)")
                    }
                }
            }

            var altId: String? = nil
            if rec.id.hasPrefix("tmdb:") {
                let tmdbNum = rec.id.replacingOccurrences(of: "tmdb:", with: "")
                altId = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: rec.type)
            }

            var finalStreams: [StreamItem] = []
            await store.fetchStreamsProgressive(type: rec.type, id: rec.id, alternateId: altId) { batch in
                finalStreams = batch
                if !launched, batch.contains(where: { $0.playableURL != nil }) {
                    timeoutTask.cancel()
                    launchFrom(batch)
                }
            }
            timeoutTask.cancel()

            if !launched {
                launchFrom(finalStreams)
            }
            if !launched {
                await MainActor.run {
                    if self.session.id == currentSessionId {
                        self.isLoadingMovieRec = false
                        self.showTempSubtitlesNotice("No streams found for \(rec.name)")
                        InAppLogBridge.shared.warn(tag: "UpNext/iOS", message: "No playable streams found for id=\(rec.id) (total=\(finalStreams.count))")
                    }
                }
            }
        }
    }

    private func movieRecCard(_ rec: MetaPreview) -> some View {
        HStack(spacing: 12) {
            if let thumb = rec.backgroundURL ?? rec.posterURL {
                AsyncImage(url: thumb) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Color.white.opacity(0.12)
                    }
                }
                .frame(width: 96, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("UP NEXT RECOMMENDATION")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(store.theme.accent)
                    .lineLimit(1)
                Text(rec.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Button {
                        playRecommendedMovie(rec)
                    } label: {
                        HStack(spacing: 5) {
                            if isLoadingMovieRec {
                                ProgressView().controlSize(.mini).tint(.black)
                            } else {
                                Image(systemName: "play.fill")
                            }
                            Text(isLoadingMovieRec ? "Loading…" : "Watch Now")
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white, in: Capsule())
                    }
                    .disabled(isLoadingMovieRec)

                    Button("Dismiss") {
                        withAnimation(.easeOut(duration: 0.2)) {
                            movieRecDismissed = true
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 18, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
    }

    // MARK: - Main Cinematic HUD

    private var hudOverlay: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [
                    Color.black.opacity(0.45),
                    .clear,
                    Color.black.opacity(0.40),
                    Color.black.opacity(0.88)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                if store.showStatsForNerds {
                    statsHUD
                        .padding(.horizontal, 18)
                        .padding(.top, 8)
                }
                Spacer()

                if !showInfoOverlay && !controller.isBuffering && controller.playbackError == nil {
                    centerPlaybackControls
                }

                Spacer()

                if showInfoOverlay {
                    infoAndCastOverlay
                } else {
                    bottomControlsBlock
                }
            }

            if activePanel != .none && !showInfoOverlay {
                HStack {
                    Spacer()
                    floatingPopoverCard
                        .padding(.trailing, 18)
                        .padding(.top, 64)
                        .padding(.bottom, 84)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottomTrailing)))
            }
        }
    }

    // MARK: - Top Bar & Center Controls

    private var topBarIcons: some View {
        HStack(spacing: 4) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if let toggle = controller.requestPiPToggle {
                        toggle()
                    }
                } label: {
                    Image(systemName: controller.isPiPActive ? "pip.exit" : "pip.enter")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(controller.isPiPActive ? store.theme.accent : .white)
                        .frame(width: 38, height: 38)
                }
                .id("topBarStart")

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    let all = VideoGravityMode.allCases
                    if let idx = all.firstIndex(of: videoGravity) {
                        videoGravity = all[(idx + 1) % all.count]
                    }
                    showTempNoticeOnly("Aspect: \(videoGravity.rawValue)")
                } label: {
                    Image(systemName: "aspectratio")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(videoGravity == .fit ? .white : store.theme.accent)
                        .frame(width: 38, height: 38)
                }

                Button {
                    if xRayDetails == nil, let meta = session.meta {
                        isLoadingXRay = true
                        Task {
                            let d = await store.fetchDetails(for: meta)
                            await MainActor.run {
                                xRayDetails = d
                                isLoadingXRay = false
                            }
                        }
                    }
                    showXRaySheet = true
                } label: {
                    Image(systemName: store.audioNightMode != "Off" || store.theaterModeEnabled ? "sparkles.tv.fill" : "sparkles.tv")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(store.audioNightMode != "Off" || store.theaterModeEnabled ? store.theme.accent : .white)
                        .frame(width: 38, height: 38)
                }

                if !store.zenPlayerMode {
                    AirPlayButton()
                        .frame(width: 38, height: 38)
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        activePanel = .none
                        showInfoOverlay.toggle()
                    }
                } label: {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(showInfoOverlay ? store.theme.accent : .white)
                        .frame(width: 38, height: 38)
                }

                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                        activePanel = activePanel == .more ? .none : .more
                    }
                } label: {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(activePanel == .more ? store.theme.accent : .white)
                        .frame(width: 38, height: 38)
                }

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.snappy) {
                        activePanel = .none
                        showInfoOverlay = false
                        isControlsLocked = true
                    }
                } label: {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                }
                .id("topBarEnd")
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)

            ViewThatFits(in: .horizontal) {
                topBarIcons
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)

                ScrollViewReader { proxy in
                    HStack(spacing: 2) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                proxy.scrollTo("topBarStart", anchor: .leading)
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white.opacity(0.65))
                                .frame(width: 18, height: 38)
                        }
                        .buttonStyle(.plain)

                        ScrollView(.horizontal, showsIndicators: false) {
                            topBarIcons
                        }

                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                proxy.scrollTo("topBarEnd", anchor: .trailing)
                            }
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white.opacity(0.65))
                                .frame(width: 18, height: 38)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                saveProgress()
                controller.stopAndReleasePlayer()
                store.activeSession = nil
                store.isMiniPlayerPlaying = false
                store.isPlayerPresented = false
                dismiss()
            } label: {
                circleButton("arrow.left")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
    }

    private var centerPlaybackControls: some View {
        HStack(spacing: 34) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                performSeek(by: -Double(store.seekStepSeconds))
                scheduleAutoHide()
            } label: {
                Image(systemName: "gobackward.\(store.seekStepSeconds)")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
            }

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                controller.togglePlayPause()
                scheduleAutoHide()
            } label: {
                Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 78, height: 78)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
            }

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                controller.seek(by: Double(store.seekStepSeconds))
                scheduleAutoHide()
            } label: {
                Image(systemName: "goforward.\(store.seekStepSeconds)")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Controls Block

    private var bottomBarIcons: some View {
        HStack(spacing: 4) {
                    Color.clear
                        .frame(width: 1, height: 1)
                        .id("bottomBarStart")

                    if session.meta == nil && store.liveChannels.count > 1 {
                        Button {
                            store.switchLiveChannel(offset: -1)
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                        }
                        Button {
                            store.switchLiveChannel(offset: 1)
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                        }
                    } else if resolvedNextVideoId != nil {
                        Button {
                            playNextEpisode()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                        }
                    }

                    Button {
                        let rates: [Float] = [1.0, 1.25, 1.5, 2.0, 0.75]
                        let idx = rates.firstIndex(of: controller.playbackRate) ?? 0
                        let next = rates[(idx + 1) % rates.count]
                        controller.setPlaybackRate(next)
                        showTempNoticeOnly(String(format: "Speed: %.2gx", next))
                    } label: {
                        Image(systemName: "speedometer")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(controller.playbackRate != 1.0 ? store.theme.accent : .white)
                            .frame(width: 38, height: 38)
                    }

                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        let all = VideoGravityMode.allCases
                        if let idx = all.firstIndex(of: videoGravity) {
                            videoGravity = all[(idx + 1) % all.count]
                        }
                        showTempNoticeOnly("Aspect: \(videoGravity.rawValue)")
                    } label: {
                        Image(systemName: "viewfinder")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(videoGravity == .fit ? .white : store.theme.accent)
                            .frame(width: 38, height: 38)
                    }

                    Button {
                        controller.refreshMediaTracks()
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                            activePanel = activePanel == .subtitles ? .none : .subtitles
                        }
                    } label: {
                        Image(systemName: "captions.bubble.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle((selectedSubtitle != "Off" || activePanel == .subtitles) ? store.theme.accent : .white)
                            .frame(width: 38, height: 38)
                    }

                    if session.meta != nil {
                        Button {
                            loadInPlayerStreamsIfNeeded()
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                activePanel = activePanel == .streams ? .none : .streams
                            }
                        } label: {
                            Image(systemName: "play.square.stack")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(activePanel == .streams ? store.theme.accent : .white)
                                .frame(width: 36, height: 38)
                        }
                    }

                    if session.meta?.type == "series" || session.season != nil {
                        Button {
                            loadInPlayerEpisodesIfNeeded()
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                activePanel = activePanel == .episodes ? .none : .episodes
                            }
                        } label: {
                            Image(systemName: "list.bullet.below.rectangle")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(activePanel == .episodes ? store.theme.accent : .white)
                                .frame(width: 36, height: 38)
                        }
                    }

                    Color.clear
                        .frame(width: 1, height: 1)
                        .id("bottomBarEnd")
                    }
    }

    private var bottomControlsBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(session.meta?.name ?? session.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if session.meta == nil && !store.liveChannels.isEmpty {
                        Text("LIVE")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red, in: Capsule())
                    }
                }

                if let sub = session.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    ForEach(session.qualityBadges.prefix(5), id: \.self) { badge in
                        Text(badge)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.94))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.45), lineWidth: 1)
                            )
                    }
                    Spacer(minLength: 8)
                    if store.showEndTime, let endText = formattedEndTime() {
                        Text("Ends at \(endText)")
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.78))
                    }
                }
                .padding(.top, 2)
            }

            if isScrubbing && store.seekBarThumbnails {
                VStack(spacing: 4) {
                    Group {
                        if let img = controller.scrubPreviewImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                        } else if let fallbackURL = resolvedNextThumbURL ?? session.meta?.backgroundURL ?? session.meta?.posterURL {
                            AsyncImage(url: fallbackURL) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    ZStack {
                                        store.theme.gradient
                                        Image(systemName: "film")
                                            .foregroundStyle(.white.opacity(0.85))
                                    }
                                }
                            }
                        } else {
                            ZStack {
                                store.theme.gradient
                                Image(systemName: "film")
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                        }
                    }
                    .frame(width: 118, height: 66)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    )

                    Text(formatTime(scrubSeconds))
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                }
                .padding(6)
                .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            CustomScrubBar(
                value: isScrubbing ? scrubSeconds : controller.currentSeconds,
                buffered: controller.bufferedSeconds,
                total: max(controller.durationSeconds, 1),
                accent: store.theme.accent,
                showHandle: store.showScrubberHandle,
                onScrubChanged: { newVal in
                    isScrubbing = true
                    scrubSeconds = newVal
                    if store.seekBarThumbnails {
                        controller.requestScrubPreview(at: newVal)
                    }
                },
                onScrubEnded: { newVal in
                    isScrubbing = false
                    controller.clearScrubPreview()
                    controller.seek(to: newVal)
                    scheduleAutoHide()
                }
            )
            .frame(height: 22)

            HStack(spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    bottomBarIcons
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)

                    ScrollViewReader { proxy in
                        HStack(spacing: 2) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    proxy.scrollTo("bottomBarStart", anchor: .leading)
                                }
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.65))
                                    .frame(width: 18, height: 38)
                            }
                            .buttonStyle(.plain)

                            ScrollView(.horizontal, showsIndicators: false) {
                                bottomBarIcons
                            }

                            Button {
                                withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                    proxy.scrollTo("bottomBarEnd", anchor: .trailing)
                                    activePanel = activePanel == .audio ? .none : .audio
                                }
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(activePanel == .audio ? store.theme.accent : .white.opacity(0.85))
                                    .frame(width: 24, height: 38)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 10)

                Button {
                    XOHaptics.selection()
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showRemainingTime.toggle()
                    }
                } label: {
                    let elapsed = isScrubbing ? scrubSeconds : controller.currentSeconds
                    let duration = controller.durationSeconds
                    let secondaryText = (showRemainingTime && duration > 0)
                        ? "-\(formatTime(max(duration - elapsed, 0)))"
                        : formatTime(duration)
                    Text("\(formatTime(elapsed)) / \(secondaryText)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 99, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
                        .fixedSize()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showRemainingTime ? "Elapsed and remaining time" : "Elapsed and total time")
                .accessibilityHint("Tap to toggle between remaining and total time")
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    // MARK: - Info & Cast Overlay

    private var infoAndCastOverlay: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                if let posterURL = session.meta?.posterURL {
                    AsyncImage(url: posterURL) { phase in
                        if case .success(let img) = phase {
                            img.resizable().scaledToFill()
                        } else {
                            RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1))
                        }
                    }
                    .frame(width: 72, height: 108)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(session.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                    if let sub = session.subtitle {
                        Text(sub)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    if let desc = session.meta?.description, !desc.isEmpty {
                        Text(desc)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(4)
                    }
                }
            }

            if !session.cast.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("CAST & CREW")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.6))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(session.cast.prefix(10), id: \.self) { person in
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(Color.white.opacity(0.14))
                                        .frame(width: 44, height: 44)
                                        .overlay(
                                            Text(String(person.prefix(1)))
                                                .font(.headline.weight(.bold))
                                                .foregroundStyle(.white)
                                        )
                                    Text(person)
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.9))
                                        .lineLimit(1)
                                }
                                .frame(width: 68)
                            }
                        }
                    }
                }
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showInfoOverlay = false
                }
            } label: {
                Text("Back to Player")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(.white, in: Capsule())
            }
        }
        .padding(18)
        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 22)
        .padding(.horizontal, 18)
        .padding(.bottom, 22)
    }

    // MARK: - Floating Right-Side Popovers

    @ViewBuilder
    private var floatingPopoverCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch activePanel {
            case .none:
                EmptyView()
            case .subtitles:
                subtitlesMenuContent
            case .subtitleLanguage(let lang):
                subtitleLanguageDetailContent(lang: lang)
            case .subtitleSettings:
                subtitleSettingsContent
            case .audio:
                audioTracksMenuContent
            case .streams:
                streamsMenuContent
            case .episodes:
                episodesMenuContent
            case .more:
                moreMenuContent
            }
        }
        .padding(14)
        .frame(width: activePanel == .episodes ? 390 : (activePanel == .streams ? 320 : 280))
        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 20, tint: store.adaptivePlayerGlass ? controller.adaptiveGlassTint : nil)
    }

    private var groupedLanguages: [String] {
        let externalLangs = controller.externalSubtitles.map(\.displayLanguage)
        let combined = Set(controller.embeddedSubtitleNames + externalLangs)
        if !combined.isEmpty {
            return Array(combined).sorted()
        }
        return session.meta == nil ? [] : ["English", "Spanish", "French"]
    }

    private var subtitlesMenuContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("SUBTITLES")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
                .padding(.bottom, 4)

            popoverRow(title: "Off", isSelected: selectedSubtitle == "Off") {
                selectedSubtitle = "Off"
                controller.clearSubtitles()
                store.saveTrackPreference(for: session.meta, subtitleLanguage: "Off")
                activePanel = .none
            }

            if groupedLanguages.isEmpty && session.meta == nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No embedded captions detected in this live stream yet.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.68))
                    Button {
                        controller.refreshMediaTracks()
                    } label: {
                        Label("Re-scan Stream Captions", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(store.theme.accent)
                    }
                    .buttonStyle(.plain)
                    Text("Tip: For channels without broadcast CC, enable iOS Live Captions in Settings → Accessibility → Live Captions.")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.vertical, 6)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(groupedLanguages, id: \.self) { lang in
                            let count = controller.externalSubtitles.filter { $0.displayLanguage == lang }.count
                            popoverRow(
                                title: lang,
                                subtitle: count > 0 ? "\(count) track(s)" : "Embedded CC",
                                isSelected: selectedSubtitle.hasPrefix(lang),
                                hasChevron: true
                            ) {
                                activePanel = .subtitleLanguage(lang)
                            }
                        }
                    }
                }
                .frame(maxHeight: 160)
            }

            Divider().overlay(Color.white.opacity(0.12)).padding(.vertical, 4)

            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Manual Sync")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                    Text(String(format: "%+.1fs", controller.subtitleSyncOffset))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
                HStack(spacing: 6) {
                    Button("-0.5s") { controller.subtitleSyncOffset -= 0.5 }
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12), in: Capsule())
                    Button("+0.5s") { controller.subtitleSyncOffset += 0.5 }
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
                .foregroundStyle(.white)
            }
            .padding(.vertical, 4)

            popoverRow(title: "Subtitle Settings", systemIcon: "gearshape", hasChevron: true) {
                activePanel = .subtitleSettings
            }
        }
    }

    private func subtitleLanguageDetailContent(lang: String) -> some View {
        let externalForLang = controller.externalSubtitles.filter { $0.displayLanguage == lang }
        let hasEmbedded = controller.embeddedSubtitleNames.contains(lang)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                activePanel = .subtitles
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("\(lang.uppercased()) SUBTITLES")
                }
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.75))
            }
            .padding(.bottom, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if hasEmbedded {
                        let title = "\(lang) • Embedded"
                        popoverRow(title: title, subtitle: "Built-in Stream Track", isSelected: selectedSubtitle == title) {
                            selectedSubtitle = title
                            controller.selectEmbeddedOption(characteristic: .legible, displayName: lang)
                            store.saveTrackPreference(for: session.meta, subtitleLanguage: lang)
                            activePanel = .none
                        }
                    }
                    ForEach(Array(externalForLang.prefix(8).enumerated()), id: \.offset) { idx, track in
                        let title = "\(lang) #\(idx + 1)"
                        popoverRow(
                            title: title,
                            subtitle: track.addonName ?? "OpenSubtitles",
                            isSelected: selectedSubtitle == title
                        ) {
                            selectedSubtitle = title
                            controller.loadExternalSubtitle(track: track)
                            store.saveTrackPreference(for: session.meta, subtitleLanguage: lang)
                            activePanel = .none
                        }
                    }
                    if !hasEmbedded && externalForLang.isEmpty {
                        Text("No \(lang) tracks returned by subtitle addons for this title.")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                            .padding(.vertical, 8)
                    }
                }
            }
            .frame(maxHeight: 200)
        }
    }

    private var subtitleSettingsContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                activePanel = .subtitles
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("SUBTITLE SETTINGS")
                }
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.75))
            }

            HStack {
                Text("Size: \(Int(store.subtitleSize))pt")
                    .font(.caption)
                    .foregroundStyle(.white)
                Spacer()
                Stepper("", value: $store.subtitleSize, in: 12...32, step: 2)
                    .labelsHidden()
            }

            Toggle("Bold", isOn: $store.subtitleBold)
                .font(.caption)
                .foregroundStyle(.white)
            Toggle("Shadow", isOn: $store.subtitleShadow)
                .font(.caption)
                .foregroundStyle(.white)
            Toggle("Outline Blur", isOn: $store.subtitleOutlineBlur)
                .font(.caption)
                .foregroundStyle(.white)
            Toggle("Bg Per Line", isOn: $store.subtitleBgPerLine)
                .font(.caption)
                .foregroundStyle(.white)

            Divider().overlay(Color.white.opacity(0.12)).padding(.vertical, 2)

            Text("FONT")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
            HStack(spacing: 6) {
                ForEach(["System", "Rounded", "Serif", "Mono"], id: \.self) { font in
                    let selected = store.subtitleFontFamily == font
                    Button {
                        store.subtitleFontFamily = font
                        controller.mpvController?.applyQuickSubtitleAppearance(fontFamily: font, outlineStyle: store.subtitleOutlineStyle, colorHex: store.subtitleColorHex)
                    } label: {
                        Text(font)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(selected ? .black : .white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("OUTLINE STYLE")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(["Classic", "Glow", "Halo", "Box", "None"], id: \.self) { style in
                        let selected = store.subtitleOutlineStyle == style
                        Button {
                            store.subtitleOutlineStyle = style
                            controller.mpvController?.applyQuickSubtitleAppearance(fontFamily: store.subtitleFontFamily, outlineStyle: style, colorHex: store.subtitleColorHex)
                        } label: {
                            Text(style)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(selected ? .black : .white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("COLOR")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
            HStack(spacing: 10) {
                ForEach([("#FFFFFF", Color.white), ("#FFE066", Color.yellow), ("#66E0FF", Color.cyan), ("#A8FF60", Color.green)], id: \.0) { hex, swatch in
                    let selected = store.subtitleColorHex.uppercased() == hex
                    Button {
                        store.subtitleColorHex = hex
                        controller.mpvController?.applyQuickSubtitleAppearance(fontFamily: store.subtitleFontFamily, outlineStyle: store.subtitleOutlineStyle, colorHex: hex)
                    } label: {
                        Circle()
                            .fill(swatch)
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle().strokeBorder(selected ? store.theme.accent : Color.white.opacity(0.25), lineWidth: selected ? 2.5 : 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var streamsMenuContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Streams")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    inPlayerStreams = []
                    loadInPlayerStreamsIfNeeded()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(store.theme.accent)
                }
            }

            Divider().overlay(.white.opacity(0.16))

            if isLoadingInPlayerStreams {
                HStack(spacing: 8) {
                    ProgressView().tint(.white).controlSize(.small)
                    Text("Fetching streams…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 12)
            } else if inPlayerStreams.isEmpty {
                Text("No streams available")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(inPlayerStreams.filter { $0.playableURL != nil }.prefix(25)) { stream in
                            let isCurrent = stream.playableURL == session.url
                            Button {
                                switchToStream(stream)
                            } label: {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(stream.displayName)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(2)
                                        if let addon = stream.addonName {
                                            Text(addon)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        if !stream.detectedBadges.isEmpty {
                                            Text(stream.detectedBadges.prefix(4).joined(separator: " • "))
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(store.theme.accent)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    if isCurrent {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(store.theme.accent)
                                    }
                                }
                                .padding(8)
                                .background(
                                    isCurrent ? store.theme.accent.opacity(0.18) : Color.white.opacity(0.06),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                            }
                        }
                    }
                }
                .frame(maxHeight: 240)
            }
        }
    }

    private func formattedEpisodeAirDate(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        let ymd = DateFormatter()
        ymd.locale = Locale(identifier: "en_US_POSIX")
        ymd.dateFormat = "yyyy-MM-dd"

        let date = isoFrac.date(from: trimmed) ?? iso.date(from: trimmed) ?? ymd.date(from: String(trimmed.prefix(10)))
        guard let date else { return trimmed }

        let out = DateFormatter()
        out.dateStyle = .long
        out.timeStyle = .none
        return out.string(from: date)
    }

    private var episodesMenuContent: some View {
        let seasons = Array(Set(inPlayerEpisodes.map(\.seasonNumber))).sorted { a, b in
            if a == 0 { return false }
            if b == 0 { return true }
            return a < b
        }
        let eps = inPlayerEpisodes
            .filter { $0.seasonNumber == inPlayerSelectedSeason }
            .sorted { $0.episodeNumber < $1.episodeNumber }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Episodes")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                if isSwitchingEpisode {
                    ProgressView().tint(.white).controlSize(.small)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                        activePanel = .none
                    }
                } label: {
                    Text("Close")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            if !seasons.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(seasons, id: \.self) { s in
                            let active = s == inPlayerSelectedSeason
                            Button {
                                inPlayerSelectedSeason = s
                            } label: {
                                Text(s == 0 ? "Specials" : "Season \(s)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(active ? .black : .white.opacity(0.88))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(active ? Color.white : Color.white.opacity(0.10), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if isLoadingInPlayerEpisodes {
                HStack(spacing: 8) {
                    ProgressView().tint(.white).controlSize(.small)
                    Text("Loading episodes…")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.vertical, 16)
            } else if eps.isEmpty {
                Text("No episodes found")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.vertical, 12)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(eps) { ep in
                            let isCurrent = session.season == ep.seasonNumber && session.episode == ep.episodeNumber
                            let airDate = formattedEpisodeAirDate(ep.released)
                            let overviewText = ep.overview?.trimmingCharacters(in: .whitespacesAndNewlines)

                            Button {
                                playEpisodeFromMenu(ep)
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    ZStack(alignment: .bottomLeading) {
                                        if let url = ep.thumbnailURL {
                                            AsyncImage(url: url) { phase in
                                                switch phase {
                                                case .success(let image):
                                                    image
                                                        .resizable()
                                                        .scaledToFill()
                                                default:
                                                    ZStack {
                                                        Color.white.opacity(0.08)
                                                        Image(systemName: "film")
                                                            .font(.system(size: 16, weight: .medium))
                                                            .foregroundStyle(.white.opacity(0.45))
                                                    }
                                                }
                                            }
                                        } else {
                                            ZStack {
                                                Color.white.opacity(0.08)
                                                Image(systemName: "film")
                                                    .font(.system(size: 16, weight: .medium))
                                                    .foregroundStyle(.white.opacity(0.45))
                                            }
                                        }

                                        if let meta = session.meta {
                                            let ratio = store.episodeProgressRatio(meta: meta, season: ep.seasonNumber, episode: ep.episodeNumber)
                                            if ratio > 0 {
                                                VStack {
                                                    Spacer()
                                                    GeometryReader { geo in
                                                        ZStack(alignment: .leading) {
                                                            Capsule().fill(Color.white.opacity(0.28))
                                                            Capsule()
                                                                .fill(ratio >= 0.98 ? Color.green : store.theme.accent)
                                                                .frame(width: max(4, geo.size.width * ratio))
                                                        }
                                                    }
                                                    .frame(height: 3.5)
                                                }
                                                .padding(.horizontal, 4)
                                                .padding(.bottom, 2)
                                            }
                                        }

                                        Text("S\(ep.seasonNumber) E\(ep.episodeNumber)")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 3)
                                            .background(Color.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                            .padding(5)
                                    }
                                    .frame(width: 112, height: 63)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(alignment: .top, spacing: 6) {
                                            Text(ep.displayTitle)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .multilineTextAlignment(.leading)
                                                .lineLimit(1)

                                            Spacer(minLength: 4)

                                            if isCurrent {
                                                Image(systemName: "waveform")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(store.theme.accent)
                                                    .padding(.top, 2)
                                            } else if let meta = session.meta,
                                                      store.isEpisodeWatched(meta: meta, season: ep.seasonNumber, episode: ep.episodeNumber) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.caption2)
                                                    .foregroundStyle(.green)
                                                    .padding(.top, 2)
                                            }
                                        }

                                        if let airDate {
                                            Text(airDate)
                                                .font(.caption2.weight(.medium))
                                                .foregroundStyle(.white.opacity(0.62))
                                                .lineLimit(1)
                                        }

                                        if let overviewText, !overviewText.isEmpty {
                                            Text(overviewText)
                                                .font(.caption)
                                                .foregroundStyle(.white.opacity(0.78))
                                                .multilineTextAlignment(.leading)
                                                .lineLimit(2)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(8)
                                .background(
                                    Color.white.opacity(isCurrent ? 0.11 : 0.05),
                                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(isCurrent ? store.theme.accent : Color.white.opacity(0.06), lineWidth: isCurrent ? 1.5 : 0.8)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(isSwitchingEpisode)
                        }
                    }
                }
                .frame(maxHeight: 256)
            }
        }
    }

    private func loadInPlayerStreamsIfNeeded() {
        guard inPlayerStreams.isEmpty, !isLoadingInPlayerStreams, let meta = session.meta else { return }
        isLoadingInPlayerStreams = true
        let targetId = session.videoId ?? meta.id
        let s = session.season
        let e = session.episode
        Task {
            var altId: String? = nil
            if meta.id.hasPrefix("tmdb:") {
                let tmdbNum = meta.id.replacingOccurrences(of: "tmdb:", with: "")
                if let imdb = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: meta.type) {
                    if let s, let e {
                        altId = "\(imdb):\(s):\(e)"
                    } else {
                        altId = imdb
                    }
                }
            }
            let fetched = await store.fetchStreams(type: meta.type, id: targetId, alternateId: altId)
            let ranked = fetched.sorted { lhs, rhs in
                if store.preferCachedStreams && lhs.isCached != rhs.isCached {
                    return lhs.isCached
                }
                return lhs.qualityScore > rhs.qualityScore
            }
            await MainActor.run {
                inPlayerStreams = ranked
                isLoadingInPlayerStreams = false
            }
        }
    }

    private func switchToStream(_ stream: StreamItem) {
        guard let url = stream.playableURL, let meta = session.meta else { return }
        let currentPos = controller.currentSeconds
        let fallbacks = inPlayerStreams.compactMap(\.playableURL).filter { $0 != url }
        activePanel = .none
        store.startPlayback(
            title: session.title,
            subtitle: session.subtitle,
            episodeTitle: session.episodeTitle,
            episodeOverview: session.episodeOverview,
            logoURL: resolvedSessionLogoURL,
            url: url,
            headers: stream.requestHeaders,
            fallbackURLs: Array(fallbacks.prefix(5)),
            qualityBadges: stream.detectedBadges,
            meta: meta,
            videoId: session.videoId,
            season: session.season,
            episode: session.episode,
            resumePosition: currentPos
        )
    }

    private func loadInPlayerEpisodesIfNeeded() {
        guard inPlayerEpisodes.isEmpty, !isLoadingInPlayerEpisodes, let meta = session.meta else { return }
        isLoadingInPlayerEpisodes = true
        if let s = session.season {
            inPlayerSelectedSeason = s
        }
        Task {
            let detail = await store.fetchDetails(for: meta)
            let eps = (detail?.videos ?? []).sorted {
                if $0.seasonNumber != $1.seasonNumber { return $0.seasonNumber < $1.seasonNumber }
                return $0.episodeNumber < $1.episodeNumber
            }
            await MainActor.run {
                inPlayerEpisodes = eps
                if let s = session.season, eps.contains(where: { $0.seasonNumber == s }) {
                    inPlayerSelectedSeason = s
                } else if let first = eps.first {
                    inPlayerSelectedSeason = first.seasonNumber
                }
                isLoadingInPlayerEpisodes = false
            }
        }
    }

    private func playEpisodeFromMenu(_ ep: MetaVideo) {
        guard !isSwitchingEpisode, let meta = session.meta else { return }
        isSwitchingEpisode = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        saveProgress()
        let epId = ep.id.isEmpty ? "\(meta.id):\(ep.seasonNumber):\(ep.episodeNumber)" : ep.id
        Task {
            var altId: String? = nil
            if meta.id.hasPrefix("tmdb:") {
                let tmdbNum = meta.id.replacingOccurrences(of: "tmdb:", with: "")
                if let imdb = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: meta.type) {
                    altId = "\(imdb):\(ep.seasonNumber):\(ep.episodeNumber)"
                }
            }
            let fetched = await store.fetchStreams(type: meta.type, id: epId, alternateId: altId)
            let ranked = fetched.sorted { lhs, rhs in
                if store.preferCachedStreams && lhs.isCached != rhs.isCached {
                    return lhs.isCached
                }
                return lhs.qualityScore > rhs.qualityScore
            }
            guard let best = ranked.first(where: { $0.playableURL != nil }), let url = best.playableURL else {
                await MainActor.run {
                    isSwitchingEpisode = false
                    showTempSubtitlesNotice("No streams found for S\(ep.seasonNumber) E\(ep.episodeNumber)")
                }
                return
            }
            let fallbacks = ranked.compactMap(\.playableURL).filter { $0 != url }
            let epSub = "S\(ep.seasonNumber) E\(ep.episodeNumber) • \(ep.displayTitle)"
            await MainActor.run {
                isSwitchingEpisode = false
                activePanel = .none
                store.startPlayback(
                    title: meta.name,
                    subtitle: epSub,
                    episodeTitle: ep.displayTitle,
                    episodeOverview: ep.overview ?? meta.description,
                    logoURL: resolvedSessionLogoURL,
                    url: url,
                    headers: best.requestHeaders,
                    fallbackURLs: Array(fallbacks.prefix(5)),
                    qualityBadges: best.detectedBadges,
                    meta: meta,
                    videoId: epId,
                    season: ep.seasonNumber,
                    episode: ep.episodeNumber,
                    resumePosition: store.savedResumePosition(meta: meta, videoId: epId)
                )
            }
        }
    }

    private var audioTracksMenuContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("AUDIO TRACKS")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
                .padding(.bottom, 4)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(controller.availableAudioTracks, id: \.self) { track in
                        popoverRow(
                            title: track,
                            subtitle: store.nightMode == .off ? "Standard" : "Night Mode \(store.nightMode.rawValue)",
                            isSelected: selectedAudioTrack == track
                        ) {
                            selectedAudioTrack = track
                            controller.selectEmbeddedOption(characteristic: .audible, displayName: track)
                            store.saveTrackPreference(for: session.meta, audioTrack: track)
                            activePanel = .none
                        }
                    }

                    Divider().overlay(Color.white.opacity(0.12)).padding(.vertical, 4)

                    Text("NIGHT MODE")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.55))

                    ForEach(NightModeLevel.allCases) { level in
                        popoverRow(title: level.rawValue, isSelected: store.nightMode == level) {
                            store.nightMode = level
                        }
                    }
                }
            }
            .frame(maxHeight: 220)
        }
    }

    private var moreMenuContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text("PLAYBACK SPEED")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.bottom, 2)

                HStack(spacing: 6) {
                    ForEach([Float(0.75), 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                        let selected = abs(controller.playbackRate - rate) < 0.01
                        Button {
                            controller.setPlaybackRate(rate)
                        } label: {
                            Text(rate == 1.0 ? "1x" : String(format: "%gx", rate))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(selected ? .black : .white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 6)

                Text("ANIME4K / UPSCALING")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.bottom, 2)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(["Off", "Fast", "Sharp HQ", "Line Recovery"], id: \.self) { mode in
                            let selected = store.anime4KModeRaw == mode
                            Button {
                                store.anime4KModeRaw = mode
                                controller.mpvController?.applyAnime4KMode(mode)
                                showTempNoticeOnly("Upscaling: \(mode)")
                            } label: {
                                Text(mode)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(selected ? .black : .white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.bottom, 6)

                let isCurrentAnime = session.meta?.isAnime == true
                let motionModes = isCurrentAnime ? NuvioXOStore.animeMotionSmoothingModes : NuvioXOStore.liveActionMotionSmoothingModes
                let activeMotionRaw = isCurrentAnime ? store.animeMotionSmoothingRaw : store.liveActionMotionSmoothingRaw

                Text(isCurrentAnime ? "ANIME MOTION SMOOTHING" : "LIVE-ACTION SMOOTHING")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.bottom, 2)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(motionModes, id: \.self) { mode in
                            let selected = activeMotionRaw == mode
                            Button {
                                if isCurrentAnime {
                                    store.animeMotionSmoothingRaw = mode
                                } else {
                                    store.liveActionMotionSmoothingRaw = mode
                                }
                                let profile = store.resolvedMotionSmoothingProfile(isAnime: isCurrentAnime)
                                controller.mpvController?.setMotionInterpolation(profile.enabled, tscale: profile.tscale)
                                showTempNoticeOnly("Smoothing: \(profile.label)")
                            } label: {
                                Text(mode)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(selected ? .black : .white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.bottom, 6)

                if !controller.hlsVariants.isEmpty {
                    Text("HLS QUALITY")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.bottom, 2)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            let isAuto = controller.selectedHLSVariantId == nil
                            Button {
                                controller.switchHLSQuality(nil)
                                showTempNoticeOnly("Quality: Auto")
                            } label: {
                                Text("Auto")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(isAuto ? .black : .white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(isAuto ? Color.white : Color.white.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)

                            ForEach(controller.hlsVariants) { variant in
                                let selected = controller.selectedHLSVariantId == variant.id
                                Button {
                                    controller.switchHLSQuality(variant)
                                    showTempNoticeOnly("Quality: \(variant.label)")
                                } label: {
                                    Text(variant.label)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(selected ? .black : .white)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.bottom, 6)
                }

                Text("ASPECT RATIO")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.bottom, 2)

                HStack(spacing: 6) {
                    ForEach(VideoGravityMode.allCases) { mode in
                        let selected = videoGravity == mode
                        Button {
                            videoGravity = mode
                            store.resizeModeRaw = mode.rawValue
                        } label: {
                            Text(mode.rawValue)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(selected ? .black : .white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 6)

                Text("SLEEP TIMER")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.bottom, 2)

                HStack(spacing: 6) {
                    ForEach([0, 15, 30, 60], id: \.self) { mins in
                        let selected = (mins == 0 && sleepTimerMinutes == nil) || sleepTimerMinutes == mins
                        Button {
                            if mins == 0 {
                                sleepTimerMinutes = nil
                                sleepDeadline = nil
                            } else {
                                sleepTimerMinutes = mins
                                sleepDeadline = Date().addingTimeInterval(TimeInterval(mins * 60))
                            }
                        } label: {
                            Text(mins == 0 ? "Off" : "\(mins)m")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(selected ? .black : .white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(selected ? Color.white : Color.white.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().overlay(Color.white.opacity(0.12)).padding(.vertical, 6)

                Text("EYE FILTER")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))

                ForEach(EyeFilterMode.allCases) { mode in
                    popoverRow(title: mode.rawValue, isSelected: store.eyeFilter == mode) {
                        store.eyeFilter = mode
                    }
                }

                Divider().overlay(Color.white.opacity(0.12)).padding(.vertical, 4)

                popoverRow(
                    title: "Stats for Nerds",
                    systemIcon: "chart.bar.xaxis",
                    isSelected: store.showStatsForNerds
                ) {
                    store.showStatsForNerds.toggle()
                }

                if allURLs.count > 1 {
                    popoverRow(
                        title: "Next Fallback Stream (\(controller.currentURLIndex + 1)/\(allURLs.count))",
                        systemIcon: "arrow.triangle.2.circlepath"
                    ) {
                        let next = (controller.currentURLIndex + 1) % allURLs.count
                        controller.loadStream(at: next)
                        activePanel = .none
                    }
                }
            }
        }
        .frame(maxHeight: 340)
    }

    private func popoverRow(
        title: String,
        subtitle: String? = nil,
        systemIcon: String? = nil,
        isSelected: Bool = false,
        hasChevron: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemIcon {
                    Image(systemName: systemIcon)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                } else if hasChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                isSelected ? Color.white.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    @ViewBuilder
    private func circleButton(_ systemName: String, isActive: Bool = false) -> some View {
        Image(systemName: systemName)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isActive ? store.theme.accent : .white)
            .frame(width: 34, height: 34)
            .background(circleBackground)
    }

    @ViewBuilder
    private var circleBackground: some View {
        if store.playerGlassControls {
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.7))
        } else {
            Circle().fill(Color.black.opacity(0.55))
        }
    }

    @ViewBuilder
    private var capsuleBackground: some View {
        if store.playerGlassControls {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.7))
        } else {
            Capsule().fill(Color.black.opacity(0.55))
        }
    }

    @ViewBuilder
    private var eyeFilterOverlay: some View {
        switch store.eyeFilter {
        case .off, .monochrome:
            EmptyView()
        case .warmNight:
            Color.orange.opacity(0.18).ignoresSafeArea()
        case .dimmer:
            Color.black.opacity(0.38).ignoresSafeArea()
        }
    }

    private var statsHUD: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("STATS FOR NERDS")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(store.theme.accent)
                Text("Source: \(allURLs.indices.contains(controller.currentURLIndex) ? allURLs[controller.currentURLIndex].host ?? "Stream" : "—")")
                    .font(.caption2.monospaced())
                Text("Fallback Pool: \(allURLs.count) stream(s) · Filter: \(store.eyeFilter.rawValue) · Night: \(store.nightMode.rawValue)")
                    .font(.caption2.monospaced())
                Text("Bitrate: \(controller.bitrateText) · Subtitles: \(controller.externalSubtitles.count) ext")
                    .font(.caption2.monospaced())
            }
            .foregroundStyle(.white)
            Spacer()
        }
        .padding(12)
        .xoLiquidGlass(enabled: store.playerGlassControls, style: store.glassStyle, cornerRadius: 14)
    }

    private func currentTimeString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: Date())
    }

    private func formattedEndTime() -> String? {
        let remaining = max(controller.durationSeconds - controller.currentSeconds, 0)
        guard remaining > 10 else { return nil }
        let endDate = Date().addingTimeInterval(remaining)
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: endDate)
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    private func configureAudioSession() {
        // When MPV is active, PlayerAudioSessionController owns the .longFormVideo session.
        guard controller.mpvController == nil else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.allowAirPlay, .allowBluetooth])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func showTempNoticeOnly(_ text: String) {
        withAnimation(.easeOut(duration: 0.18)) {
            tempSubtitleNotice = text
        }
        tempSubtitleTask?.cancel()
        tempSubtitleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) {
                tempSubtitleNotice = nil
            }
        }
    }

    private func performSeek(by delta: Double) {
        controller.seek(by: delta)
        if delta < -2, store.autoShowSubtitlesOnRewind, selectedSubtitle == "Off" {
            if let firstEmbedded = controller.embeddedSubtitleNames.first {
                selectedSubtitle = firstEmbedded
                controller.selectEmbeddedOption(characteristic: .legible, displayName: firstEmbedded)
                showTempSubtitlesNotice("Subtitles On (10s)")
            } else if let firstExt = controller.externalSubtitles.first {
                selectedSubtitle = firstExt.lang
                controller.loadExternalSubtitle(track: firstExt)
                showTempSubtitlesNotice("Subtitles On (10s)")
            }
        }
    }

    private func showTempSubtitlesNotice(_ text: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            tempSubtitleNotice = text
        }
        tempSubtitleTask?.cancel()
        tempSubtitleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard !Task.isCancelled else { return }
            selectedSubtitle = "Off"
            controller.clearSubtitles()
            withAnimation(.easeIn(duration: 0.2)) {
                tempSubtitleNotice = nil
            }
        }
    }

    private func showHudMeter(icon: String, value: Double) {
        hudMeterIcon = icon
        hudMeterValue = value
        hudMeterClearTask?.cancel()
        hudMeterClearTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                hudMeterIcon = nil
                hudMeterValue = nil
            }
        }
    }

    private func currentScreenBrightness() -> CGFloat {
        let screen = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.screen
        return screen?.brightness ?? 0.5
    }

    private func setScreenBrightness(_ value: CGFloat) {
        let screen = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.screen
        screen?.brightness = value
    }

    private func openInExternalPlayer(_ url: URL) {
        let encoded = url.absoluteString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? url.absoluteString
        let target: String
        switch store.externalPlayerIdRaw.lowercased() {
        case "vlc":
            target = "vlc-x-callback://x-callback-url/stream?url=\(encoded)"
        case "outplayer":
            target = "outplayer://\(url.absoluteString)"
        default:
            target = "infuse://x-callback-url/play?url=\(encoded)"
        }
        if let appURL = URL(string: target) {
            if controller.isPlaying { controller.togglePlayPause() }
            UIApplication.shared.open(appURL) { success in
                if !success {
                    Task { @MainActor in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            tempSubtitleNotice = "\(store.externalPlayerIdRaw) is not installed"
                        }
                        try? await Task.sleep(nanoseconds: 2_500_000_000)
                        withAnimation(.easeOut(duration: 0.25)) {
                            tempSubtitleNotice = nil
                        }
                    }
                }
            }
        }
    }

    private func scheduleAutoHide() {
        autoHideTask?.cancel()
        guard showControls, activePanel == .none, !showInfoOverlay, !isScrubbing else { return }
        autoHideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            if activePanel == .none && !showInfoOverlay && !isScrubbing && controller.isPlaying {
                withAnimation(.easeOut(duration: 0.25)) {
                    showControls = false
                }
            }
        }
    }

    private func saveProgress() {
        guard let meta = session.meta else { return }
        let current = controller.currentSeconds
        let duration = controller.durationSeconds
        guard current.isFinite, duration.isFinite, duration > 0 else { return }

        store.recordProgress(
            meta: meta,
            videoId: session.videoId,
            episodeTitle: session.subtitle,
            season: session.season,
            episode: session.episode,
            positionSeconds: current,
            durationSeconds: duration
        )
    }
}

private struct CustomScrubBar: View {
    let value: Double
    let buffered: Double
    let total: Double
    let accent: Color
    var showHandle: Bool = true
    let onScrubChanged: (Double) -> Void
    let onScrubEnded: (Double) -> Void

    @State private var isDragging: Bool = false

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let progress = min(max(value / max(total, 1), 0), 1)
            let bufferedFrac = min(max(buffered / max(total, 1), 0), 1)
            let thumbX = width * progress
            let trackHeight: CGFloat = isDragging ? 5 : 3
            let handleSize: CGFloat = isDragging ? 17 : 11

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.20))
                    .frame(height: trackHeight)

                Capsule()
                    .fill(Color.white.opacity(0.42))
                    .frame(width: width * bufferedFrac, height: trackHeight)

                Capsule()
                    .fill(accent)
                    .frame(width: thumbX, height: trackHeight)

                if showHandle || isDragging {
                    Circle()
                        .fill(Color.white)
                        .frame(width: handleSize, height: handleSize)
                        .shadow(color: accent.opacity(isDragging ? 0.65 : 0.25), radius: isDragging ? 6 : 2)
                        .offset(x: max(0, min(thumbX - handleSize / 2, width - handleSize)))
                }
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isDragging)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if !isDragging { isDragging = true }
                        let fraction = min(max(gesture.location.x / width, 0), 1)
                        onScrubChanged(fraction * total)
                    }
                    .onEnded { gesture in
                        isDragging = false
                        let fraction = min(max(gesture.location.x / width, 0), 1)
                        onScrubEnded(fraction * total)
                    }
            )
        }
    }
}

private struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = .systemRed
        view.prioritizesVideoDevices = true
        return view
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

private final class PlayerLayerContainerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

private struct AVPlayerRepresentable: UIViewRepresentable {
    let player: AVPlayer
    let videoGravity: AVLayerVideoGravity
    let onPiPReady: (@escaping () -> Void) -> Void
    let onPiPStateChanged: (Bool) -> Void

    final class Coordinator: NSObject, AVPictureInPictureControllerDelegate {
        weak var layerView: PlayerLayerContainerView?
        weak var player: AVPlayer?
        var pipController: AVPictureInPictureController?
        let onPiPStateChanged: (Bool) -> Void
        private var bgObserver: NSObjectProtocol?
        private var fgObserver: NSObjectProtocol?
        private var activeObserver: NSObjectProtocol?

        init(player: AVPlayer, onPiPStateChanged: @escaping (Bool) -> Void) {
            self.player = player
            self.onPiPStateChanged = onPiPStateChanged
            super.init()
            bgObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didEnterBackgroundNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                let target = self
                Task { @MainActor in
                    guard let target else { return }
                    if target.pipController?.isPictureInPictureActive != true {
                        target.layerView?.playerLayer.player = nil
                    }
                }
            }
            fgObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.willEnterForegroundNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                let target = self
                Task { @MainActor in
                    guard let target, let lv = target.layerView, let player = target.player else { return }
                    if lv.playerLayer.player !== player {
                        lv.playerLayer.player = player
                    }
                }
            }
            activeObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                let target = self
                Task { @MainActor in
                    guard let target, let lv = target.layerView, let player = target.player else { return }
                    if lv.playerLayer.player !== player {
                        lv.playerLayer.player = player
                    }
                }
            }
        }

        deinit {
            if let bgObserver { NotificationCenter.default.removeObserver(bgObserver) }
            if let fgObserver { NotificationCenter.default.removeObserver(fgObserver) }
            if let activeObserver { NotificationCenter.default.removeObserver(activeObserver) }
        }

        func setupPiPIfNeeded(for layerView: PlayerLayerContainerView) {
            guard pipController == nil, AVPictureInPictureController.isPictureInPictureSupported() else { return }
            let pip = AVPictureInPictureController(playerLayer: layerView.playerLayer)
            pip?.delegate = self
            pip?.canStartPictureInPictureAutomaticallyFromInline = true
            self.pipController = pip
        }

        func togglePiP() {
            guard let pip = pipController else { return }
            if pip.isPictureInPictureActive {
                pip.stopPictureInPicture()
            } else if pip.isPictureInPicturePossible {
                pip.startPictureInPicture()
            }
        }

        nonisolated func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
            let cb = onPiPStateChanged
            Task { @MainActor in cb(true) }
        }

        nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
            let cb = onPiPStateChanged
            Task { @MainActor in cb(false) }
        }

        nonisolated func pictureInPictureController(
            _ pictureInPictureController: AVPictureInPictureController,
            restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
        ) {
            Task { @MainActor in
                completionHandler(true)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(player: player, onPiPStateChanged: onPiPStateChanged)
    }

    func makeUIView(context: Context) -> PlayerLayerContainerView {
        let view = PlayerLayerContainerView()
        view.backgroundColor = .black
        view.playerLayer.player = player
        view.playerLayer.videoGravity = videoGravity
        context.coordinator.layerView = view
        context.coordinator.player = player
        context.coordinator.setupPiPIfNeeded(for: view)
        let coord = context.coordinator
        Task { @MainActor in
            onPiPReady { [weak coord] in
                coord?.togglePiP()
            }
        }
        return view
    }

    func updateUIView(_ uiView: PlayerLayerContainerView, context: Context) {
        context.coordinator.player = player
        if UIApplication.shared.applicationState != .background, uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
        if uiView.playerLayer.videoGravity != videoGravity {
            uiView.playerLayer.videoGravity = videoGravity
        }
        context.coordinator.setupPiPIfNeeded(for: uiView)
    }

    static func dismantleUIView(_ uiView: PlayerLayerContainerView, coordinator: Coordinator) {
        if coordinator.pipController?.isPictureInPictureActive == true {
            coordinator.pipController?.stopPictureInPicture()
        }
        uiView.playerLayer.player?.pause()
        uiView.playerLayer.player = nil
    }
}


private struct WebFallbackPlayerView: UIViewRepresentable {
    let streamURL: URL
    let headers: [String: String]

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.scrollView.isScrollEnabled = false
        if let ua = headers["User-Agent"], !ua.isEmpty {
            webView.customUserAgent = ua
        }
        loadPlayerHTML(into: webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    private func loadPlayerHTML(into webView: WKWebView) {
        let escapedURL = streamURL.absoluteString
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
        let baseURL = headers["Referer"].flatMap { URL(string: $0) } ?? streamURL
        let html = """
        <!doctype html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width,initial-scale=1.0,maximum-scale=1.0,user-scalable=no">
        <style>
            html, body { margin:0; padding:0; width:100%; height:100%; background:#000; overflow:hidden; }
            video { width:100%; height:100%; object-fit:contain; background:#000; }
        </style>
        <script src="https://cdn.jsdelivr.net/npm/hls.js@latest"></script>
        </head>
        <body>
        <video id="v" controls autoplay playsinline webkit-playsinline></video>
        <script>
            var video = document.getElementById('v');
            var src = '\(escapedURL)';
            function playNative() {
                video.src = src;
                video.play().catch(function(){});
            }
            if (window.Hls && Hls.isSupported() && src.toLowerCase().indexOf('.mp4') === -1) {
                var hls = new Hls({ enableWorker: true });
                hls.loadSource(src);
                hls.attachMedia(video);
                hls.on(Hls.Events.MANIFEST_PARSED, function() { video.play().catch(function(){}); });
                hls.on(Hls.Events.ERROR, function(event, data) {
                    if (data && data.fatal) {
                        hls.destroy();
                        playNative();
                    }
                });
            } else {
                playNative();
            }
        </script>
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: baseURL)
    }
}


private struct MPVPlayerRepresentable: UIViewControllerRepresentable {
    let controller: MPVPlayerViewController
    let resizeMode: Int

    func makeUIViewController(context: Context) -> MPVPlayerViewController {
        controller.setResize(resizeMode)
        return controller
    }

    func updateUIViewController(_ uiViewController: MPVPlayerViewController, context: Context) {
        uiViewController.setResize(resizeMode)
    }
}
