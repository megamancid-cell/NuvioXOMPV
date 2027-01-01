import Foundation
import Combine
import SwiftUI
import UIKit

enum HomeShelfID: String, CaseIterable, Identifiable, Codable {
    case continueWatching = "Continue Watching"
    case streamingServices = "Streaming Services"
    case genres = "Genres"
    case collections = "Collections"
    case catalogs = "Catalogs"
    case quickTools = "Quick Tools"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .continueWatching: return "play.circle.fill"
        case .streamingServices: return "tv.fill"
        case .genres: return "square.grid.2x2.fill"
        case .collections: return "rectangle.stack.fill"
        case .catalogs: return "film.stack.fill"
        case .quickTools: return "sparkles"
        }
    }
}



enum TabBarStyle: String, CaseIterable, Identifiable {
    case dualMiniPill = "Dual Mini-Pill"
    case cornerOrb = "Corner Orb"

    var id: String { rawValue }
}

enum DetailHeaderStyle: String, CaseIterable, Identifiable {
    case sheerCircle = "Sheer Circle"
    case glassSquircle = "Glass Squircle"
    case floatingCapsule = "Floating Capsule"
    case borderless = "Borderless"

    var id: String { rawValue }
}

@MainActor
final class NuvioXOStore: ObservableObject {
    // MARK: - Appearance & Combined NuvioXO + NuvioEnhanced Preferences
    @AppStorage("xo.themePreset") var themeRaw: String = XOThemePreset.warmAmber.rawValue {
        didSet { objectWillChange.send() }
    }
    @AppStorage("xo.heroMode") var heroModeRaw: String = HeroDisplayMode.off.rawValue {
        didSet { objectWillChange.send() }
    }
    @AppStorage("xo.heroTrailerAutoplay") var heroTrailerAutoplay: Bool = false
    @AppStorage("xo.heroTrailerSound") var heroTrailerStartWithSound: Bool = false
    @AppStorage("xo.heroTrailerDelay") var heroTrailerDelaySeconds: Int = 0
    @AppStorage("xo.heroAdaptiveBackground") var heroAdaptiveBackground: Bool = true
    @AppStorage("xo.customBgURL") var customBackgroundImageURL: String = ""
    @AppStorage("xo.glassStyle") var glassStyleRaw: String = GlassUIStyle.balanced.rawValue {
        didSet { objectWillChange.send() }
    }
    @AppStorage("xo.playerGlassControls") var playerGlassControls: Bool = true
    @AppStorage("xo.showSkipButtons") var showSkipButtons: Bool = true
    @AppStorage("xo.showEndTime") var showEndTime: Bool = true
    @AppStorage("xo.showTitleLogo") var showTitleLogoInPlayer: Bool = false
    @AppStorage("xo.swipeToSeek") var swipeToSeek: Bool = true
    @AppStorage("xo.seekBarThumbnails") var seekBarThumbnails: Bool = true
    @AppStorage("xo.showScrubberHandle") var showScrubberHandle: Bool = true
    @AppStorage("xo.adaptivePlayerGlass") var adaptivePlayerGlass: Bool = true
    @AppStorage("xo.nightMode") var nightModeRaw: String = NightModeLevel.off.rawValue {
        didSet { objectWillChange.send() }
    }
    @AppStorage("xo.subSize") var subtitleSize: Double = 18
    @AppStorage("xo.subBgPerLine") var subtitleBgPerLine: Bool = true
    @AppStorage("xo.subBgOpacity") var subtitleBgOpacity: Double = 0.55
    @AppStorage("xo.subShadow") var subtitleShadow: Bool = true
    @AppStorage("xo.subOutlineBlur") var subtitleOutlineBlur: Bool = false
    @AppStorage("xo.glassUI") var glassUIEnabled: Bool = true
    @AppStorage("xo.dynamicBackground") var dynamicBackgroundEnabled: Bool = true
    @AppStorage("xo.accentUnderline") var accentUnderlineEnabled: Bool = false
    @AppStorage("xo.showStreamingHeroCards") var showStreamingHeroCards: Bool = true
    @AppStorage("xo.collapsibleTabBar") var collapsibleTabBarEnabled: Bool = true
    @AppStorage("xo.hideAnimeFillers") var hideAnimeFillers: Bool = false
    @AppStorage("xo.showFillerBadges") var showFillerBadges: Bool = true
    @AppStorage("xo.skipFillerEpisodes") var skipFillerEpisodes: Bool = false
    @AppStorage("xo.subtitleFontFamily") var subtitleFontFamily: String = "System"
    @AppStorage("xo.subtitleOutlineStyle") var subtitleOutlineStyle: String = "Classic"
    @AppStorage("xo.subtitleColorHex") var subtitleColorHex: String = "#FFFFFF"
    @AppStorage("xo.anime4KMode") var anime4KModeRaw: String = "Off"
    @AppStorage("xo.dimWatched") var dimWatchedOnHome: Bool = true
    @AppStorage("xo.watchedThreshold") var watchedThreshold: Double = 0.90
    @AppStorage("xo.privateViewing") var privateViewing: Bool = false
    @AppStorage("xo.eyeFilter") var eyeFilterRaw: String = EyeFilterMode.off.rawValue {
        didSet { objectWillChange.send() }
    }
    @AppStorage("xo.showStatsForNerds") var showStatsForNerds: Bool = false
    @AppStorage("xo.m3uPlaylistURL") var m3uPlaylistURL: String = ""
    @AppStorage("xo.liveEPGURL") var liveEPGURL: String = "https://iptv-org.github.io/epg/guides/us.xml"
    @AppStorage("xo.xperienceManifestURL") var xperienceManifestURL: String = ""
    @AppStorage("xo.supabaseURL") var supabaseURL: String = "https://api.nuvio.tv"
    @AppStorage("xo.supabaseAnonKey") var supabaseAnonKey: String = "sb_publishable_1Clq8rlTVACkdcZuqr6_AD__xUUC_EN"
    @AppStorage("xo.accountProfileId") var accountProfileId: Int = 1
    @AppStorage("xo.showContinueWatching") var showContinueWatching: Bool = true
    @AppStorage("xo.showPosterRatings") var showPosterRatings: Bool = true
    @AppStorage("xo.showQualityBadges") var showQualityBadges: Bool = true
    @AppStorage("xo.defaultPlaybackSpeed") var defaultPlaybackSpeed: Double = 1.0
    @AppStorage("xo.seekStepSeconds") var seekStepSeconds: Int = 10
    @AppStorage("xo.autoPlayNextEpisode") var autoPlayNextEpisode: Bool = true
    @AppStorage("xo.autoStartPiP") var autoStartPiP: Bool = true
    @AppStorage("xo.subtitleAutoSync") var subtitleAutoSync: Bool = true
    @AppStorage("xo.preferCachedStreams") var preferCachedStreams: Bool = true
    @AppStorage("xo.hideLowQualityStreams") var hideLowQualityStreams: Bool = false
    @AppStorage("xo.tmdbAPIKey") var tmdbAPIKey: String = ""
    @AppStorage("xo.rpdbAPIKey") var rpdbAPIKey: String = ""
    @AppStorage("xo.posterCornerRadius") var posterCornerRadius: Double = 12
    @AppStorage("xo.autoSkipFillers") var autoSkipFillers: Bool = false
    @AppStorage("xo.groupStreamsByAddon") var groupStreamsByAddon: Bool = false
    @AppStorage("xo.liveTVEpgAutoDetect") var liveTVEpgAutoDetect: Bool = true
    @AppStorage("xo.audioSyncOffset") var audioSyncOffset: Double = 0.0
    @AppStorage("xo.posterCardWidth") var posterCardWidth: Double = 120
    @AppStorage("xo.tabBarMode") var tabBarModeRaw: String = "Morphed"
    @AppStorage("xo.showCastOnDetails") var showCastOnDetails: Bool = true
    @AppStorage("xo.showEpisodeDescriptions") var showEpisodeDescriptions: Bool = true
    @AppStorage("xo.blurUnwatchedSpoilers") var blurUnwatchedSpoilers: Bool = false
    @AppStorage("xo.autoFallbackStreams") var autoFallbackStreams: Bool = true
    @AppStorage("xo.showCollectionsOnHome") var showCollectionsOnHome: Bool = true
    @AppStorage("xo.imdbOmdbAPIKey") var imdbOmdbAPIKey: String = ""
    @AppStorage("xo.tmdbEnabled") var tmdbEnabled: Bool = true
    @AppStorage("xo.imdbEnabled") var imdbEnabled: Bool = true
    @AppStorage("xo.detailBgMode") var detailBackgroundModeRaw: String = "Dominant Color"
    @AppStorage("xo.iconActionRow") var iconActionRow: Bool = true
    @AppStorage("xo.detailTabLayout") var detailTabLayout: Bool = false
    @AppStorage("xo.episodeRatingsMode") var episodeRatingsModeRaw: String = "Show"
    @AppStorage("xo.showRatingMap") var showRatingMap: Bool = true
    @AppStorage("xo.enableEpisodeShuffle") var enableEpisodeShuffle: Bool = true
    @AppStorage("xo.episodeCardStyle") var episodeCardStyleRaw: String = "Horizontal"
    @AppStorage("xo.showProgressBarOnCW") var showProgressBarOnCW: Bool = true
    @AppStorage("xo.preferEpisodeThumbnailsOnCW") var preferEpisodeThumbnailsOnCW: Bool = true
    @AppStorage("xo.showFileSizeOnStreams") var showFileSizeOnStreams: Bool = true

    // MARK: - Complete Nuvio Enhanced Settings Parity
    @AppStorage("xo.amoledEnabled") var amoledEnabled: Bool = false
    @AppStorage("xo.selectedAppIcon") var selectedAppIconRaw: String = AppIconOption.aurora.rawValue
    @AppStorage("xo.cardDepthStyle") var cardDepthStyleRaw: String = "Elevated"
    @AppStorage("xo.customPosterPattern") var customPosterPattern: String = ""
    @AppStorage("xo.navBarGlow") var navBarGlowEnabled: Bool = true
    @AppStorage("xo.appLanguage") var appLanguageRaw: String = "System"

    // TMDB Granular + MDBList + Debrid
    @AppStorage("xo.tmdbLanguage") var tmdbLanguage: String = "en-US"
    @AppStorage("xo.tmdbUseTrailers") var tmdbUseTrailers: Bool = true
    @AppStorage("xo.tmdbUseArtwork") var tmdbUseArtwork: Bool = true
    @AppStorage("xo.tmdbUseDetails") var tmdbUseDetails: Bool = true
    @AppStorage("xo.tmdbUseCredits") var tmdbUseCredits: Bool = true
    @AppStorage("xo.tmdbUseEpisodes") var tmdbUseEpisodes: Bool = true
    @AppStorage("xo.tmdbOriginalLanguage") var tmdbOriginalLanguage: Bool = false
    @AppStorage("xo.tmdbUseProductions") var tmdbUseProductions: Bool = true
    @AppStorage("xo.tmdbUseNetworks") var tmdbUseNetworks: Bool = true
    @AppStorage("xo.tmdbUseSeasonPosters") var tmdbUseSeasonPosters: Bool = true
    @AppStorage("xo.tmdbUseEpisodeRatings") var tmdbUseEpisodeRatings: Bool = true
    @AppStorage("xo.tmdbUseMoreLikeThis") var tmdbUseMoreLikeThis: Bool = true
    @AppStorage("xo.tmdbUseCollections") var tmdbUseCollections: Bool = true
    @AppStorage("xo.traktEnabled") var traktEnabled: Bool = false
    @AppStorage("xo.simklEnabled") var simklEnabled: Bool = false
    @AppStorage("xo.aniListEnabled") var aniListEnabled: Bool = false
    @AppStorage("xo.usenetEnabled") var usenetEnabled: Bool = false
    @AppStorage("xo.usenetProviderURL") var usenetProviderURL: String = ""
    @AppStorage("xo.usenetAPIKey") var usenetAPIKey: String = ""
    @AppStorage("xo.usenetIndexers") var usenetIndexers: String = ""
    @AppStorage("xo.webdavEnabled") var webdavEnabled: Bool = false
    @AppStorage("xo.webdavURL") var webdavURL: String = ""
    @AppStorage("xo.webdavUsername") var webdavUsername: String = ""
    @AppStorage("xo.webdavPassword") var webdavPassword: String = ""
    @AppStorage("xo.mdbListEnabled") var mdbListEnabled: Bool = false
    @AppStorage("xo.mdbListAPIKey") var mdbListAPIKey: String = ""
    @AppStorage("xo.mdbUseImdb") var mdbUseImdb: Bool = true
    @AppStorage("xo.mdbUseTomatoes") var mdbUseTomatoes: Bool = true
    @AppStorage("xo.mdbUseMetacritic") var mdbUseMetacritic: Bool = true
    @AppStorage("xo.mdbUseTrakt") var mdbUseTrakt: Bool = true
    @AppStorage("xo.mdbUseLetterboxd") var mdbUseLetterboxd: Bool = false
    @AppStorage("xo.debridEnabled") var debridEnabled: Bool = false
    @AppStorage("xo.debridProvider") var debridProviderRaw: String = "Real-Debrid"
    @AppStorage("xo.debridAPIKey") var debridAPIKey: String = ""
    @AppStorage("xo.cloudLibraryEnabled") var cloudLibraryEnabled: Bool = true
    @AppStorage("xo.showCatalogSourceLabels") var showCatalogSourceLabels: Bool = true

    // Streams & Auto-Play
    @AppStorage("xo.streamSortMode") var streamSortModeRaw: String = "Quality"
    @AppStorage("xo.streamMinQuality") var streamMinQualityRaw: String = "Any"
    @AppStorage("xo.streamDvFilter") var streamDolbyVisionFilterRaw: String = "Allow All"
    @AppStorage("xo.streamHdrFilter") var streamHdrFilterRaw: String = "Allow All"
    @AppStorage("xo.streamMaxResults") var streamMaxResults: Int = 0
    @AppStorage("xo.showAddonLogoOnStreams") var showAddonLogoOnStreams: Bool = true
    @AppStorage("xo.showStreamSearch") var showStreamSearch: Bool = true
    @AppStorage("xo.streamReuseLastLink") var streamReuseLastLink: Bool = true
    @AppStorage("xo.streamAutoPlayMode") var streamAutoPlayModeRaw: String = "Ask"
    @AppStorage("xo.streamAutoPlayRegex") var streamAutoPlayRegex: String = ""

    // Player, iOS Video Output, Skip & External Player
    @AppStorage("xo.pauseOverlayEnabled") var pauseOverlayEnabled: Bool = true
    @AppStorage("xo.showParentalGuide") var showParentalGuide: Bool = false
    @AppStorage("xo.resizeMode") var resizeModeRaw: String = "Fit"
    @AppStorage("xo.holdToSpeedEnabled") var holdToSpeedEnabled: Bool = true
    @AppStorage("xo.holdToSpeedValue") var holdToSpeedValue: Double = 2.0
    @AppStorage("xo.touchGesturesEnabled") var touchGesturesEnabled: Bool = true
    @AppStorage("xo.movieRecommendationsEnabled") var movieRecommendationsEnabled: Bool = true
    @AppStorage("xo.autoShowSubtitlesOnRewind") var autoShowSubtitlesOnRewind: Bool = true
    @AppStorage("xo.autoShowSubtitlesOnMute") var autoShowSubtitlesOnMute: Bool = false
    @AppStorage("xo.externalPlayerEnabled") var externalPlayerEnabled: Bool = false
    @AppStorage("xo.externalPlayerId") var externalPlayerIdRaw: String = "Infuse"
    @AppStorage("xo.iosExtendedDynamicRange") var iosExtendedDynamicRange: Bool = true
    @AppStorage("xo.iosToneMapping") var iosToneMappingRaw: String = "Auto"
    @AppStorage("xo.iosHardwareDecoding") var iosHardwareDecoding: Bool = true
    @AppStorage("xo.iosDebandEnabled") var iosDebandEnabled: Bool = false
    @AppStorage("xo.iosInterpolationEnabled") var iosInterpolationEnabled: Bool = false
    @AppStorage("xo.animeMotionSmoothingMode") var animeMotionSmoothingRaw: String = "Auto"
    @AppStorage("xo.liveActionMotionSmoothingMode") var liveActionMotionSmoothingRaw: String = "Off"

    static let animeMotionSmoothingModes: [String] = ["Off", "Auto", "Crisp", "Smooth"]
    static let liveActionMotionSmoothingModes: [String] = ["Off", "Subtle", "Natural", "Fluid"]

    func resolvedMotionSmoothingProfile(isAnime: Bool) -> (enabled: Bool, tscale: String, label: String) {
        if isAnime {
            switch animeMotionSmoothingRaw {
            case "Off":
                return (false, "oversample", "Off")
            case "Crisp":
                return (true, "oversample", "Anime Crisp")
            case "Smooth":
                return (true, "mitchell", "Anime Smooth")
            default:
                return (iosInterpolationEnabled, "oversample", iosInterpolationEnabled ? "Anime Crisp" : "Auto (Off)")
            }
        } else {
            switch liveActionMotionSmoothingRaw {
            case "Subtle":
                return (true, "oversample", "Live Subtle")
            case "Natural":
                return (true, "catmull_rom", "Live Natural")
            case "Fluid":
                return (true, "mitchell", "Live Fluid")
            default:
                return (iosInterpolationEnabled, "catmull_rom", iosInterpolationEnabled ? "Live Natural" : "Off")
            }
        }
    }
    // MARK: - Per-Title Playback Memory & Audio / Theater Modes
    @AppStorage("xo.titlePlaybackPrefsData") var titlePlaybackPrefsData: String = "{}"
    @AppStorage("xo.audioNightMode") var audioNightMode: String = "Off"
    @AppStorage("xo.theaterModeEnabled") var theaterModeEnabled: Bool = false
    @AppStorage("xo.ambilightGlowEnabled") var ambilightGlowEnabled: Bool = false
    @AppStorage("xo.ambilightIntensity") var ambilightIntensity: Double = 0.55
    @AppStorage("xo.adaptiveSubtitleContrast") var adaptiveSubtitleContrast: Bool = false
    @AppStorage("xo.sceneBookmarksData") var sceneBookmarksData: String = "[]"
    @AppStorage("xo.bingeBreakThreshold") var bingeBreakThreshold: Int = 0
    @AppStorage("xo.autoOriginalAudioByCountry") var autoOriginalAudioByCountry: Bool = false
    @AppStorage("xo.dualSubtitlesEnabled") var dualSubtitlesEnabled: Bool = false
    @AppStorage("xo.secondarySubtitleLanguage") var secondarySubtitleLanguage: String = "eng"
    @AppStorage("xo.introSplashTheme") var introSplashTheme: String = "Aura Glass"
    @AppStorage("xo.midnightDimmerAmount") var midnightDimmerAmount: Double = 0.0
    @AppStorage("xo.audioCrossfadeEnabled") var audioCrossfadeEnabled: Bool = true
    @AppStorage("xo.zenPlayerMode") var zenPlayerMode: Bool = false
    @AppStorage("xo.seasonsDisplayPosters") var seasonsDisplayPosters: Bool = false
    @AppStorage("xo.pinLogoOnDetailScroll") var pinLogoOnDetailScroll: Bool = true
    @AppStorage("xo.detailHeaderStyle") var detailHeaderStyleRaw: String = DetailHeaderStyle.sheerCircle.rawValue

    var detailHeaderStyle: DetailHeaderStyle {
        get { DetailHeaderStyle(rawValue: detailHeaderStyleRaw) ?? .sheerCircle }
        set { detailHeaderStyleRaw = newValue.rawValue }
    }
    @AppStorage("xo.tabBarStyle") var tabBarStyleRaw: String = TabBarStyle.dualMiniPill.rawValue

    var tabBarStyle: TabBarStyle {
        get { TabBarStyle(rawValue: tabBarStyleRaw) ?? .dualMiniPill }
        set { tabBarStyleRaw = newValue.rawValue }
    }
    @AppStorage("xo.spotlightKenBurnsEnabled") var spotlightKenBurnsEnabled: Bool = true
    @AppStorage("xo.autoSkipRecapWhenBingeing") var autoSkipRecapWhenBingeing: Bool = true
    @AppStorage("xo.moodRingThemeSync") var moodRingThemeSync: Bool = false
    @AppStorage("xo.ambientSubtitleGlow") var ambientSubtitleGlow: Bool = false

    // MARK: - Smart Home
    @AppStorage("xo.smartHomeEnabled") var smartHomeEnabled: Bool = true
    @AppStorage("xo.smartHomePersonalizeEnabled") var smartHomePersonalizeEnabled: Bool = true
    @AppStorage("xo.smartHomeUseHistory") var smartHomeUseHistory: Bool = true
    @AppStorage("xo.smartHomeUseRatingsFavorites") var smartHomeUseRatingsFavorites: Bool = true
    @AppStorage("xo.smartHomeSeasonalEnabled") var smartHomeSeasonalEnabled: Bool = true
    @AppStorage("xo.smartHomeShowUpcoming") var smartHomeShowUpcoming: Bool = true
    @AppStorage("xo.hiddenHomeRowIDsData") var hiddenHomeRowIDsData: String = "[]"
    @AppStorage("xo.hiddenHomeTitleKeysData") var hiddenHomeTitleKeysData: String = "[]"
    @AppStorage("xo.titleFeedbackData") var titleFeedbackData: String = "{}"

    @AppStorage("xo.skipIntroEnabled") var skipIntroEnabled: Bool = true
    @AppStorage("xo.autoSkipMovieCredits") var autoSkipMovieCredits: Bool = false
    @AppStorage("xo.autoSkipPostCredits") var autoSkipPostCredits: Bool = false
    @AppStorage("xo.animeSkipEnabled") var animeSkipEnabled: Bool = true
    @AppStorage("xo.introDbApiKey") var introDbApiKey: String = ""
    @AppStorage("xo.nextEpisodeThresholdPercent") var nextEpisodeThresholdPercent: Double = 0.92
    @AppStorage("xo.preloadNextEpisodeSources") var preloadNextEpisodeSources: Bool = true
    @AppStorage("xo.miniPlayerEnabled") var miniPlayerEnabled: Bool = true

    // Subtitle Advanced & Auto-Sync
    @AppStorage("xo.subtitleBold") var subtitleBold: Bool = true
    @AppStorage("xo.subtitleBottomOffset") var subtitleBottomOffset: Double = 24
    @AppStorage("xo.subtitleStripSDH") var subtitleStripSDH: Bool = false
    @AppStorage("xo.subtitleUseForced") var subtitleUseForced: Bool = true
    @AppStorage("xo.subtitleShowOnlyPreferred") var subtitleShowOnlyPreferred: Bool = false
    @AppStorage("xo.preferredAudioLanguage") var preferredAudioLanguage: String = "eng"
    @AppStorage("xo.preferredSubtitleLanguage") var preferredSubtitleLanguage: String = "eng"
    @AppStorage("xo.subtitleAutoSyncAggressive") var subtitleAutoSyncAggressive: Bool = false
    @AppStorage("xo.subtitleAutoSyncToleranceMs") var subtitleAutoSyncToleranceMs: Int = 250

    // General, Downloads, Network, P2P & Discord RPC
    @AppStorage("xo.episodeReleaseAlerts") var episodeReleaseAlertsEnabled: Bool = true
    @AppStorage("xo.searchHistoryEnabled") var searchHistoryEnabled: Bool = true
    @AppStorage("xo.dnsProvider") var dnsProviderRaw: String = "System"
    @AppStorage("xo.showDownloadButton") var showDownloadButton: Bool = true
    @AppStorage("xo.allowMobileDataDownloads") var allowMobileDataDownloads: Bool = false
    @AppStorage("xo.preferredDownloadRes") var preferredDownloadResolutionRaw: String = "1080p"
    @AppStorage("xo.p2pEnabled") var p2pEnabled: Bool = false
    @AppStorage("xo.hideTorrentStats") var hideTorrentStats: Bool = false
    @AppStorage("xo.discordRpcEnabled") var discordRpcEnabled: Bool = false
    @AppStorage("xo.discordRpcShowTitle") var discordRpcShowTitle: Bool = true
    @AppStorage("xo.discordRpcShowPoster") var discordRpcShowPoster: Bool = true
    @AppStorage("xo.discordRpcHideOnPause") var discordRpcHideOnPause: Bool = false
    @AppStorage("xo.updateChannel") var updateChannelRaw: String = "Stable"

    var theme: XOThemePreset {
        get { XOThemePreset(rawValue: themeRaw) ?? .warmAmber }
        set { themeRaw = newValue.rawValue }
    }

    var heroMode: HeroDisplayMode {
        get { HeroDisplayMode(rawValue: heroModeRaw) ?? .off }
        set { heroModeRaw = newValue.rawValue }
    }

    var glassStyle: GlassUIStyle {
        get { GlassUIStyle(rawValue: glassStyleRaw) ?? .balanced }
        set { glassStyleRaw = newValue.rawValue }
    }

    var selectedAppIcon: AppIconOption {
        get { AppIconOption(rawValue: selectedAppIconRaw) ?? .aurora }
        set { selectedAppIconRaw = newValue.rawValue }
    }

    var nightMode: NightModeLevel {
        get { NightModeLevel(rawValue: nightModeRaw) ?? .off }
        set { nightModeRaw = newValue.rawValue }
    }

    var eyeFilter: EyeFilterMode {
        get { EyeFilterMode(rawValue: eyeFilterRaw) ?? .off }
        set { eyeFilterRaw = newValue.rawValue }
    }

    var isXperienceConnected: Bool {
        addons.contains { $0.enabled && $0.isXperience && $0.manifest != nil }
    }

    // MARK: - Core App State
    @Published var addons: [ManagedAddon] = []
    @Published var heroItems: [MetaPreview] = []
    @Published var homeSections: [HomeCatalogSection] = []
    @Published var streamingServices: [StreamingServiceCard] = StreamingServiceCard.defaults
    @Published var quickTrailerItem: MetaPreview? = nil
    private var hasPrefetchedServices: Bool = false
    @Published var serviceBackdrops: [String: [String]] = [:]
    @Published var heroEnrichments: [String: HeroEnrichmentInfo] = [:]
    @Published var heroDominantColors: [String: Color] = [:]
    @Published var homeGenres: [GenreCard] = GenreCard.defaults
    @Published var homeCollections: [CollectionCard] = []
    @Published var isLoadingHome: Bool = false
    @Published var activeDetailCount: Int = 0
    @Published var appIconStatusMessage: String?
    private var detailsCache: [String: MetaDetails] = [:]
    private var searchCache: [String: [MetaPreview]] = [:]
    private var streamsCache: [String: (timestamp: Date, items: [StreamItem])] = [:]
    @Published var homeError: String?

    @Published var libraryItems: [MetaPreview] = []
    @Published var watchedItems: [MetaPreview] = []
    @Published var continueWatching: [WatchProgressItem] = []
    @Published var downloads: [DownloadedItem] = []
    @Published var releaseCalendar: [ReleaseCalendarEntry] = []
    @Published var isLoadingCalendar: Bool = false
    @Published var cloudLibraryItems: [MetaPreview] = []
    @Published var isLoadingCloudLibrary: Bool = false

    // Home Shelf Reordering & Pinning
    @Published var homeShelfOrder: [HomeShelfID] = {
        if let data = UserDefaults.standard.data(forKey: "xo.homeShelfOrder.v1"),
           let decoded = try? JSONDecoder().decode([HomeShelfID].self, from: data),
           !decoded.isEmpty {
            let missing = HomeShelfID.allCases.filter { !decoded.contains($0) }
            return decoded + missing
        }
        return HomeShelfID.allCases
    }()
    @Published var hiddenHomeShelves: Set<HomeShelfID> = {
        if let data = UserDefaults.standard.data(forKey: "xo.hiddenHomeShelves.v1"),
           let decoded = try? JSONDecoder().decode([HomeShelfID].self, from: data) {
            return Set(decoded)
        }
        return []
    }()

    // Session Stream Health Memory (demotes stalled/failed hosts for 15 min)
    private var unhealthyStreamHosts: [String: Date] = [:]
    private let streamHealthCooldown: TimeInterval = 900
    private let downloadsKey = "xo.downloads.v1"
    @Published var watchedEpisodeKeys: Set<String> = []
    private let watchedEpisodesKey = "xo.watchedEpisodes.v1"
    private var activeDownloadTasks: [String: URLSessionDownloadTask] = [:]
    private lazy var downloadCoordinator = OfflineDownloadCoordinator()

    @Published var lastUsedStreamURLs: [String: String] = [:]
    @Published var seriesAudioPrefs: [String: String] = [:]
    @Published var seriesSubtitlePrefs: [String: String] = [:]
    @Published var webSources: [WebSourceSite] = []
    @Published var livePlaylists: [LivePlaylistSource] = []
    @Published var liveChannels: [LiveChannel] = []
    @Published var liveFavoriteIDs: Set<String> = []
    @Published var liveRecentIDs: [String] = []
    @Published var liveEPG: [String: [EPGProgram]] = [:]
    @Published var isLoadingLiveTV: Bool = false
    @Published var liveTVError: String?

    // Collapsible Tab Bar & Docked Mini Player
    @Published var isTabBarCollapsed: Bool = false
    @Published var activeSession: PlaybackSession?
    @Published var isPlayerPresented: Bool = false
    @Published var isMiniPlayerPlaying: Bool = false

    // Nuvio JS Plugin Repositories & Settings
    @AppStorage("xo.enablePluginsGlobally") var enablePluginsGlobally: Bool = true
    @AppStorage("xo.groupPluginsByRepository") var groupPluginsByRepository: Bool = false
    @AppStorage("xo.scrapersAtOnce") var scrapersAtOnce: Int = 3
    @Published var pluginRepositories: [PluginRepository] = []
    private let pluginReposKey = "xo.pluginRepositories.v1"

    // Nuvio Account & Sync
    @Published var accountSession: NuvioAccountSession?
    @Published var syncedPlugins: [SyncedPluginItem] = []
    @Published var isSyncingAccount: Bool = false
    @Published var lastSyncSummary: String?

    private let client = StremioAddonClient.shared
    private let addonsKey = "xo.addons.v1"
    private let libraryKey = "xo.library.v1"
    private let watchedKey = "xo.watched.v1"
    private let progressKey = "xo.progress.v1"
    private let accountKey = "xo.accountSession.v1"
    private let pluginsKey = "xo.syncedPlugins.v1"
    private let livePlaylistsKey = "xo.livePlaylists.v1"
    private let liveChannelsKey = "xo.liveChannels.v1"
    private let liveFavsKey = "xo.liveFavs.v1"
    private let liveRecentsKey = "xo.liveRecents.v1"
        private let homeCacheKey = "xo.homeSectionsCache.v1"
        private let lastUsedStreamsKey = "xo.lastUsedStreams.v1"
    private let webSourcesKey = "xo.webSources.v1"
    private let seriesAudioPrefsKey = "xo.seriesAudioPrefs.v1"
    private let seriesSubtitlePrefsKey = "xo.seriesSubtitlePrefs.v1" 

    init() {
        loadPersistedState()
        Task {
            await bootstrap()
        }
    }

    // MARK: - Persistence

    private func loadPersistedState() {
        if let data = UserDefaults.standard.data(forKey: addonsKey),
           let decoded = try? JSONDecoder().decode([ManagedAddon].self, from: data),
           !decoded.isEmpty {
            addons = decoded
        } else {
            addons = [
                ManagedAddon(manifestUrl: "https://v3-cinemeta.strem.io/manifest.json", enabled: true)
            ]
        }

        if let audioMap = UserDefaults.standard.dictionary(forKey: seriesAudioPrefsKey) as? [String: String] {
            seriesAudioPrefs = audioMap
        }
        if let subMap = UserDefaults.standard.dictionary(forKey: seriesSubtitlePrefsKey) as? [String: String] {
            seriesSubtitlePrefs = subMap
        }

        if let data = UserDefaults.standard.data(forKey: libraryKey),
           let decoded = try? JSONDecoder().decode([MetaPreview].self, from: data) {
            libraryItems = decoded
        }

        if let data = UserDefaults.standard.data(forKey: watchedKey),
           let decoded = try? JSONDecoder().decode([MetaPreview].self, from: data) {
            watchedItems = decoded
        }

        if let data = UserDefaults.standard.data(forKey: watchedEpisodesKey),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            watchedEpisodeKeys = Set(decoded)
        }

        if let data = UserDefaults.standard.data(forKey: downloadsKey),
           let decoded = try? JSONDecoder().decode([DownloadedItem].self, from: data) {
            downloads = decoded.map { item in
                var copy = item
                if copy.state == .downloading {
                    copy.state = .failed
                    copy.errorMessage = "Download interrupted"
                }
                return copy
            }
        }

        if let data = UserDefaults.standard.data(forKey: progressKey),
           let decoded = try? JSONDecoder().decode([WatchProgressItem].self, from: data) {
            continueWatching = decoded.sorted { $0.updatedAt > $1.updatedAt }
        }

        if let data = UserDefaults.standard.data(forKey: accountKey),
           let decoded = try? JSONDecoder().decode(NuvioAccountSession.self, from: data) {
            accountSession = decoded
        }

        if let data = UserDefaults.standard.data(forKey: pluginsKey),
           let decoded = try? JSONDecoder().decode([SyncedPluginItem].self, from: data) {
            syncedPlugins = decoded
        }
        if let data = UserDefaults.standard.data(forKey: pluginReposKey),
           let decoded = try? JSONDecoder().decode([PluginRepository].self, from: data) {
            pluginRepositories = decoded
        }
        if let data = UserDefaults.standard.data(forKey: livePlaylistsKey),
           let decoded = try? JSONDecoder().decode([LivePlaylistSource].self, from: data) {
            livePlaylists = decoded
        }
        if let data = UserDefaults.standard.data(forKey: liveChannelsKey),
           let decoded = try? JSONDecoder().decode([LiveChannel].self, from: data) {
            liveChannels = decoded
        }
        if livePlaylists.isEmpty && (!m3uPlaylistURL.isEmpty || !liveChannels.isEmpty) {
            let trimmedURL = m3uPlaylistURL.trimmingCharacters(in: .whitespacesAndNewlines)
            let isURL = !trimmedURL.isEmpty
            let hostName = isURL ? (URL(string: trimmedURL)?.host ?? "M3U Playlist") : "Imported M3U"
            let migrated = LivePlaylistSource(
                id: isURL ? trimmedURL : "local-migrated",
                name: hostName,
                url: isURL ? trimmedURL : nil,
                channels: liveChannels,
                isEnabled: true,
                updatedAt: Date()
            )
            livePlaylists = [migrated]
            saveLivePlaylists()
        }
        if !livePlaylists.isEmpty {
            rebuildMergedLiveChannels()
        }
        if let arr = UserDefaults.standard.stringArray(forKey: liveFavsKey) {
            liveFavoriteIDs = Set(arr)
        }
        if let arr = UserDefaults.standard.stringArray(forKey: liveRecentsKey) {
            liveRecentIDs = arr
        }
        if let dict = UserDefaults.standard.dictionary(forKey: lastUsedStreamsKey) as? [String: String] {
            lastUsedStreamURLs = dict
        }
        if let data = UserDefaults.standard.data(forKey: webSourcesKey),
           let decoded = try? JSONDecoder().decode([WebSourceSite].self, from: data) {
            webSources = decoded
        }
        if let data = UserDefaults.standard.data(forKey: homeCacheKey),
           let cached = try? JSONDecoder().decode([HomeCatalogSection].self, from: data),
           !cached.isEmpty {
            homeSections = cached
            if let firstItems = cached.first?.items {
                heroItems = Array(firstItems.prefix(8))
            }
            updateGenreCoversFromLoadedSections()
        }
    }

    private func saveAddons() {
        if let data = try? JSONEncoder().encode(addons) {
            UserDefaults.standard.set(data, forKey: addonsKey)
        }
    }

    private func saveLibrary() {
        if let data = try? JSONEncoder().encode(libraryItems) {
            UserDefaults.standard.set(data, forKey: libraryKey)
        }
    }

    private func saveWatched() {
        if let data = try? JSONEncoder().encode(watchedItems) {
            UserDefaults.standard.set(data, forKey: watchedKey)
        }
    }

    private func saveProgress() {
        if let data = try? JSONEncoder().encode(continueWatching) {
            UserDefaults.standard.set(data, forKey: progressKey)
        }
    }

    // MARK: - Bootstrap & Home

    func bootstrap() async {
        await refreshAllManifests()
        await loadHomeCatalogs()
        if livePlaylists.contains(where: { $0.isEnabled && ($0.url?.isEmpty == false) }) {
            await refreshAllLivePlaylists()
        } else if !m3uPlaylistURL.isEmpty {
            await loadLiveTV(from: m3uPlaylistURL)
        }
    }

    func refreshAllManifests() async {
        var updated = addons
        await withTaskGroup(of: (Int, AddonManifest?, String?).self) { group in
            for (index, addon) in updated.enumerated() where addon.enabled {
                group.addTask {
                    do {
                        let manifest = try await self.client.fetchManifest(from: addon.manifestUrl)
                        return (index, manifest, nil)
                    } catch {
                        return (index, nil, error.localizedDescription)
                    }
                }
            }
            for await (index, manifest, err) in group {
                if let manifest {
                    updated[index].manifest = manifest
                    updated[index].errorMessage = nil
                } else if let err {
                    updated[index].errorMessage = err
                }
            }
        }
        addons = updated
        saveAddons()
    }

    func loadHomeCatalogs(userInitiated: Bool = false) async {
        isLoadingHome = true
        homeError = nil
        defer { isLoadingHome = false }

        if addons.contains(where: { $0.enabled && $0.manifest == nil }) {
            await refreshAllManifests()
        }

        let enabled = addons
            .filter { $0.enabled && $0.manifest != nil }
            .sorted { lhs, rhs in
                if lhs.isXperience != rhs.isXperience { return lhs.isXperience }
                return false
            }

        var requests: [(ManagedAddon, AddonCatalog)] = []
        for addon in enabled {
            guard let catalogs = addon.manifest?.catalogs else { continue }
            for catalog in catalogs where !catalog.requiresExtra {
                requests.append((addon, catalog))
            }
        }

        let topRequests = requests
        let orderMap = Dictionary(uniqueKeysWithValues: topRequests.enumerated().map {
            ("\($0.element.0.id)::\($0.element.1.type)::\($0.element.1.id)", $0.offset)
        })
        var loadedSections: [HomeCatalogSection] = []
        let hadInitialSections = !homeSections.isEmpty

        await withTaskGroup(of: HomeCatalogSection?.self) { group in
            var iterator = topRequests.makeIterator()
            let maxConcurrent = 8
            for _ in 0..<min(maxConcurrent, topRequests.count) {
                if let (addon, catalog) = iterator.next() {
                    group.addTask {
                        do {
                            let metas = try await self.client.fetchCatalog(
                                addon: addon,
                                type: catalog.type,
                                catalogId: catalog.id
                            )
                            guard !metas.isEmpty else { return nil }
                            return HomeCatalogSection(
                                id: "\(addon.id)::\(catalog.type)::\(catalog.id)",
                                title: "\(catalog.displayName) • \(catalog.type.capitalized)",
                                addonName: addon.displayTitle,
                                addon: addon,
                                catalog: catalog,
                                items: metas
                            )
                        } catch {
                            return nil
                        }
                    }
                }
            }
            for await section in group {
                if let section {
                    loadedSections.append(section)
                    if !hadInitialSections {
                        let partial = loadedSections.sorted { (orderMap[$0.id] ?? 999) < (orderMap[$1.id] ?? 999) }
                        homeSections = partial
                        if heroItems.isEmpty, let firstItems = partial.first?.items {
                            heroItems = Array(firstItems.prefix(8))
                        }
                    }
                }
                if let (addon, catalog) = iterator.next() {
                    group.addTask {
                        do {
                            let metas = try await self.client.fetchCatalog(
                                addon: addon,
                                type: catalog.type,
                                catalogId: catalog.id
                            )
                            guard !metas.isEmpty else { return nil }
                            return HomeCatalogSection(
                                id: "\(addon.id)::\(catalog.type)::\(catalog.id)",
                                title: "\(catalog.displayName) • \(catalog.type.capitalized)",
                                addonName: addon.displayTitle,
                                addon: addon,
                                catalog: catalog,
                                items: metas
                            )
                        } catch {
                            return nil
                        }
                    }
                }
            }
        }

        let sortedSections = loadedSections.sorted { (orderMap[$0.id] ?? 999) < (orderMap[$1.id] ?? 999) }

        // Never wipe existing home content if pull-to-refresh was cancelled or transiently returned empty
        if !sortedSections.isEmpty || enabled.isEmpty {
            homeSections = sortedSections
            if let firstItems = homeSections.first?.items {
                heroItems = Array(firstItems.prefix(8))
            } else if enabled.isEmpty {
                heroItems = []
            }
            if !sortedSections.isEmpty,
               let encoded = try? JSONEncoder().encode(Array(sortedSections.prefix(12))) {
                UserDefaults.standard.set(encoded, forKey: homeCacheKey)
            }
        } else if userInitiated && homeSections.isEmpty {
            homeError = "Could not load catalogs right now. Pull down to retry or check Addons."
        }

        if homeSections.isEmpty && enabled.isEmpty {
            homeError = "No active addons. Connect Xperience or add a Stremio addon in Settings → Addons."
        }

        updateGenreCoversFromLoadedSections()

        Task {
            await self.enrichHeroItemsInBackground()
            await self.loadHomeGenresAndCollections()
            await self.loadStreamingServiceBackdropsIfNeeded()
        }
    }

    private func updateGenreCoversFromLoadedSections() {
        let allItems = homeSections.flatMap(\.items)
        var updated = GenreCard.defaults
        for idx in updated.indices {
            let gName = updated[idx].name.lowercased()
            let matchingPosters = allItems
                .filter { item in
                    (item.genres ?? []).contains { $0.localizedCaseInsensitiveContains(gName) }
                }
                .compactMap(\.poster)
            if !matchingPosters.isEmpty {
                updated[idx].posterURLs = Array(NSOrderedSet(array: matchingPosters).array.compactMap { $0 as? String }.prefix(4))
            }
        }
        homeGenres = updated
    }

    func loadStreamingServiceBackdropsIfNeeded() async {
        let services = streamingServices
        guard !services.isEmpty else { return }

        // 1. Seed immediately from already-loaded Xperience / addon homeSections
        for svc in services where (serviceBackdrops[svc.id] ?? []).count < 3 {
            var urls: [String] = []
            for sec in homeSections {
                let hay = "\(sec.title) \(sec.catalog.id) \(sec.catalog.displayName)".lowercased()
                if svc.keywords.contains(where: { hay.contains($0.lowercased()) }) {
                    for item in sec.items {
                        if let bg = item.background ?? item.poster, !urls.contains(bg) {
                            urls.append(bg)
                            if urls.count >= 4 { break }
                        }
                    }
                }
                if urls.count >= 4 { break }
            }
            if !urls.isEmpty {
                serviceBackdrops[svc.id] = urls
            }
        }

        // 2. Fetch high-res popular backdrops from TMDB Watch Providers (and Xperience if available) for any remaining services
        let cred = tmdbEnabled ? tmdbAPIKey : ""
        let lang = tmdbLanguage
        let missing = services.filter { (serviceBackdrops[$0.id] ?? []).count < 3 }
        guard !missing.isEmpty else { return }

        await withTaskGroup(of: (String, [String]).self) { group in
            for svc in missing {
                let existing = serviceBackdrops[svc.id] ?? []
                group.addTask {
                    var urls = existing
                    let preferSeries = ["apple_tv", "hbo_max", "hulu", "crunchyroll"].contains(svc.id)
                    let primary = await MetadataProviderService.shared.discoverByWatchProvider(
                        providerId: svc.tmdbProviderId,
                        type: preferSeries ? "series" : "movie",
                        credential: cred,
                        language: lang
                    )
                    for item in primary {
                        if let bg = item.background ?? item.poster, !urls.contains(bg) {
                            urls.append(bg)
                            if urls.count >= 4 { break }
                        }
                    }
                    if urls.count < 3 {
                        let secondary = await MetadataProviderService.shared.discoverByWatchProvider(
                            providerId: svc.tmdbProviderId,
                            type: preferSeries ? "movie" : "series",
                            credential: cred,
                            language: lang
                        )
                        for item in secondary {
                            if let bg = item.background ?? item.poster, !urls.contains(bg) {
                                urls.append(bg)
                                if urls.count >= 4 { break }
                            }
                        }
                    }
                    return (svc.id, urls)
                }
            }
            for await (svcId, urls) in group {
                if !urls.isEmpty {
                    serviceBackdrops[svcId] = urls
                    ImageCacheService.shared.prefetch(urls: urls.compactMap { URL(string: $0) })
                }
            }
        }
    }

    func enrichHeroItemsInBackground() async {
        let targets = Array(heroItems.prefix(8))
        guard !targets.isEmpty else { return }
        let cred = tmdbEnabled ? tmdbAPIKey : ""
        let lang = tmdbLanguage
        await withTaskGroup(of: (String, HeroEnrichmentInfo?).self) { group in
            for item in targets {
                if heroEnrichments[item.stableKey] != nil { continue }
                group.addTask {
                    let info = await MetadataProviderService.shared.fetchHeroEnrichment(
                        for: item,
                        credential: cred,
                        language: lang
                    )
                    return (item.stableKey, info)
                }
            }
            for await (key, info) in group {
                if let info {
                    heroEnrichments[key] = info
                }
            }
        }
    }

    private var inFlightColorKeys: Set<String> = []

    func extractDominantColorIfNeeded(for item: MetaPreview) {
        let key = item.stableKey
        let preferredURL = heroEnrichments[key]?.textlessPosterURL.flatMap { URL(string: $0) }
            ?? item.backgroundURL
            ?? item.posterURL
        guard heroDominantColors[key] == nil,
              !inFlightColorKeys.contains(key),
              let url = preferredURL else { return }
        inFlightColorKeys.insert(key)
        Task.detached(priority: .utility) {
            guard let uiImage = await ImageCacheService.shared.loadImage(from: url),
                  let cgImage = uiImage.cgImage else {
                await MainActor.run {
                    _ = self.inFlightColorKeys.remove(key)
                }
                return
            }

            let w = 8
            let h = 8
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            var raw = [UInt8](repeating: 0, count: w * h * 4)
            guard let ctx = CGContext(
                data: &raw,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }

            ctx.interpolationQuality = .medium
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))

            // Sample lower-middle rows (y: 3..7) for rich bleed color
            var rSum: Double = 0
            var gSum: Double = 0
            var bSum: Double = 0
            var count: Double = 0
            for y in 3..<h {
                for x in 1..<(w - 1) {
                    let offset = (y * w + x) * 4
                    rSum += Double(raw[offset]) / 255.0
                    gSum += Double(raw[offset + 1]) / 255.0
                    bSum += Double(raw[offset + 2]) / 255.0
                    count += 1
                }
            }
            guard count > 0 else { return }
            let uiCol = UIColor(red: rSum / count, green: gSum / count, blue: bSum / count, alpha: 1.0)
            var hue: CGFloat = 0
            var sat: CGFloat = 0
            var bri: CGFloat = 0
            var alpha: CGFloat = 1
            uiCol.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alpha)
            let tunedSat = min(max(sat * 1.18, 0.22), 0.78)
            let tunedBri = min(max(bri * 0.52, 0.16), 0.34)
            let finalColor = Color(hue: Double(hue), saturation: Double(tunedSat), brightness: Double(tunedBri))

            await MainActor.run {
                self.heroDominantColors[key] = finalColor
            }
        }
    }

    func loadHomeGenresAndCollections() async {
        let cred = tmdbEnabled ? tmdbAPIKey : ""
        let lang = tmdbLanguage

        // Populate fanned genre covers for any genre without posters yet
        var updatedGenres = homeGenres
        await withTaskGroup(of: (Int, [String]).self) { group in
            for idx in updatedGenres.indices where updatedGenres[idx].posterURLs.count < 3 {
                let genreId = updatedGenres[idx].movieGenreId
                group.addTask {
                    let items = await MetadataProviderService.shared.discoverByGenre(
                        genreId: genreId,
                        type: "movie",
                        credential: cred,
                        language: lang
                    )
                    return (idx, Array(items.compactMap(\.poster).prefix(4)))
                }
            }
            for await (idx, urls) in group where !urls.isEmpty {
                updatedGenres[idx].posterURLs = urls
            }
        }
        homeGenres = updatedGenres

        // Load iconic TMDB Collections for Home Collections shelf
        if homeCollections.isEmpty {
            var loadedCols: [CollectionCard] = []
            await withTaskGroup(of: CollectionCard?.self) { group in
                for preset in CollectionCard.defaultPresets {
                    group.addTask {
                        if let col = await MetadataProviderService.shared.fetchCollectionDetails(
                            collectionId: preset.id,
                            credential: cred
                        ) {
                            return CollectionCard(
                                id: preset.id,
                                name: col.name,
                                subtitle: preset.subtitle,
                                bio: preset.bio,
                                backdropURL: col.backdropURL ?? col.parts.first?.background,
                                posterURL: col.posterURL ?? col.parts.first?.poster,
                                accentHex: preset.hex
                            )
                        }
                        return CollectionCard(
                            id: preset.id,
                            name: preset.name,
                            subtitle: preset.subtitle,
                            bio: preset.bio,
                            backdropURL: nil,
                            posterURL: nil,
                            accentHex: preset.hex
                        )
                    }
                }
                for await card in group {
                    if let card { loadedCols.append(card) }
                }
            }
            let order = Dictionary(uniqueKeysWithValues: CollectionCard.defaultPresets.enumerated().map { ($0.element.id, $0.offset) })
            homeCollections = loadedCols.sorted { (order[$0.id] ?? 999) < (order[$1.id] ?? 999) }
        }
    }

    // MARK: - Xperience & Streaming Services

    func connectXperience(manifestURL: String) async throws {
        guard let normalized = StremioAddonClient.normalizeManifestURL(manifestURL) else {
            throw URLError(.badURL)
        }
        xperienceManifestURL = normalized
        try await addAddon(url: normalized, insertAtFront: true)
    }

    private var serviceCatalogCache: [String: (timestamp: Date, sections: [HomeCatalogSection])] = [:]

    func prefetchTopStreamingServices() {
        guard !hasPrefetchedServices else { return }
        hasPrefetchedServices = true
        let topServices = Array(streamingServices.prefix(5))
        Task.detached(priority: .utility) {
            for svc in topServices {
                let isCached = await MainActor.run {
                    self.serviceCatalogCache[svc.id] != nil
                }
                if !isCached {
                    _ = await self.fetchCatalogs(for: svc)
                }
            }
        }
    }

    func fetchCatalogs(for service: StreamingServiceCard) async -> [HomeCatalogSection] {
        if let cached = serviceCatalogCache[service.id], Date().timeIntervalSince(cached.timestamp) < 600, !cached.sections.isEmpty {
            return cached.sections
        }
        let enabled = addons.filter { $0.enabled && $0.manifest != nil }
        var matching: [(ManagedAddon, AddonCatalog, String?)] = []

        func matchesService(_ text: String) -> Bool {
            let lower = text.lowercased()
            let compact = lower.replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: "+", with: "")
                .replacingOccurrences(of: "-", with: "")
                .replacingOccurrences(of: "_", with: "")
            return service.keywords.contains { kw in
                let cleanKw = kw.lowercased()
                let compactKw = cleanKw.replacingOccurrences(of: " ", with: "")
                    .replacingOccurrences(of: "+", with: "")
                return lower.contains(cleanKw) || compact.contains(compactKw)
            }
        }

        for addon in enabled {
            for catalog in addon.manifest?.catalogs ?? [] {
                let haystack = "\(catalog.id) \(catalog.displayName)"
                if !catalog.requiresExtra && matchesService(haystack) {
                    matching.append((addon, catalog, nil))
                } else if let matchedGenre = catalog.genreOptions.first(where: { matchesService($0) }) {
                    let encoded = matchedGenre.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? matchedGenre
                    matching.append((addon, catalog, "genre=\(encoded)"))
                }
            }
        }

        var sections: [HomeCatalogSection] = []
        await withTaskGroup(of: HomeCatalogSection?.self) { group in
            for (addon, catalog, extraPath) in matching {
                group.addTask {
                    guard let metas = try? await self.client.fetchCatalog(
                        addon: addon,
                        type: catalog.type,
                        catalogId: catalog.id,
                        extraPath: extraPath
                    ), !metas.isEmpty else { return nil }
                    return HomeCatalogSection(
                        id: "svc::\(service.id)::\(addon.id)::\(catalog.type)::\(catalog.id)::\(extraPath ?? "all")",
                        title: "\(catalog.displayName) • \(catalog.type.capitalized)",
                        addonName: addon.displayTitle,
                        addon: addon,
                        catalog: catalog,
                        items: metas,
                        initialExtraPath: extraPath
                    )
                }
            }
            for await section in group {
                if let section { sections.append(section) }
            }
        }

        // Fallback / supplement with TMDB Watch Providers in parallel so every platform has a vast catalog.
        let movieItemCount = sections.filter { $0.catalog.type == "movie" }.reduce(0) { $0 + $1.items.count }
        let seriesItemCount = sections.filter { $0.catalog.type == "series" }.reduce(0) { $0 + $1.items.count }
        let needMovies = movieItemCount < 25
        let needSeries = seriesItemCount < 25
        let cred = tmdbEnabled ? tmdbAPIKey : ""
        let lang = tmdbLanguage
        let dummyAddon = ManagedAddon(manifestUrl: "https://api.themoviedb.org/3", enabled: true)

        async let fetchedMovies: [MetaPreview] = needMovies
            ? fetchMultiPageWatchProvider(providerId: service.tmdbProviderId, type: "movie", credential: cred, language: lang, pages: 5)
            : []
        async let fetchedSeries: [MetaPreview] = needSeries
            ? fetchMultiPageWatchProvider(providerId: service.tmdbProviderId, type: "series", credential: cred, language: lang, pages: 5)
            : []

        let (movies, series) = await (fetchedMovies, fetchedSeries)
        if !movies.isEmpty {
            sections.append(HomeCatalogSection(
                id: "tmdb-svc::\(service.id)::movie",
                title: "\(service.name) • Movies",
                addonName: "TMDB",
                addon: dummyAddon,
                catalog: AddonCatalog(type: "movie", id: "tmdb-\(service.id)", name: service.name),
                items: movies,
                tmdbProviderId: service.tmdbProviderId
            ))
        }
        if !series.isEmpty {
            sections.append(HomeCatalogSection(
                id: "tmdb-svc::\(service.id)::series",
                title: "\(service.name) • Series",
                addonName: "TMDB",
                addon: dummyAddon,
                catalog: AddonCatalog(type: "series", id: "tmdb-\(service.id)", name: service.name),
                items: series,
                tmdbProviderId: service.tmdbProviderId
            ))
        }

        if !sections.isEmpty {
            serviceCatalogCache[service.id] = (timestamp: Date(), sections: sections)
        }
        return sections
    }

    private func fetchMultiPageWatchProvider(
        providerId: Int,
        type: String,
        credential: String,
        language: String,
        pages: Int
    ) async -> [MetaPreview] {
        var pageResults: [(Int, [MetaPreview])] = []
        await withTaskGroup(of: (Int, [MetaPreview]).self) { group in
            for p in 1...max(1, pages) {
                group.addTask {
                    let items = await MetadataProviderService.shared.discoverByWatchProvider(
                        providerId: providerId,
                        type: type,
                        credential: credential,
                        language: language,
                        page: p
                    )
                    return (p, items)
                }
            }
            for await res in group {
                pageResults.append(res)
            }
        }
        var seen = Set<String>()
        var combined: [MetaPreview] = []
        for (_, items) in pageResults.sorted(by: { $0.0 < $1.0 }) {
            for item in items where seen.insert(item.stableKey).inserted {
                combined.append(item)
            }
        }
        return combined
    }

    func fetchCatalogs(for genre: GenreCard) async -> [HomeCatalogSection] {
        let cred = tmdbEnabled ? tmdbAPIKey : ""
        let lang = tmdbLanguage
        let dummyAddon = ManagedAddon(manifestUrl: "https://api.themoviedb.org/3", enabled: true)
        let enabledAddons = addons.filter { $0.enabled && $0.manifest != nil }

        let targetAliases: Set<String> = {
            let base = genre.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            var aliases: Set<String> = [base]
            if base == "sci-fi" || base == "science fiction" {
                aliases.formUnion(["sci-fi", "science fiction", "sci-fi & fantasy"])
            } else if base == "action" {
                aliases.formUnion(["action", "action & adventure"])
            } else if base == "adventure" {
                aliases.formUnion(["adventure", "action & adventure"])
            } else if base == "fantasy" {
                aliases.formUnion(["fantasy", "sci-fi & fantasy"])
            } else if base == "horror" {
                aliases.formUnion(["horror"])
            } else if base == "comedy" {
                aliases.formUnion(["comedy"])
            } else if base == "drama" {
                aliases.formUnion(["drama"])
            }
            return aliases
        }()

        func isGenreStringMatch(_ raw: String) -> Bool {
            let opt = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if targetAliases.contains(opt) { return true }
            return targetAliases.contains { opt == $0 || opt.hasPrefix($0 + " ") || opt.hasSuffix(" " + $0) }
        }

        func matchesGenreOption(_ option: String) -> Bool {
            isGenreStringMatch(option)
        }

        func filterRelevant(_ items: [MetaPreview]) -> [MetaPreview] {
            var primaryMatches: [MetaPreview] = []
            var secondaryMatches: [MetaPreview] = []
            var unknownGenre: [MetaPreview] = []
            for item in items {
                let gList = (item.genres ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                if gList.isEmpty {
                    unknownGenre.append(item)
                } else if isGenreStringMatch(gList[0]) {
                    primaryMatches.append(item)
                } else if gList.contains(where: { isGenreStringMatch($0) }) {
                    secondaryMatches.append(item)
                }
            }
            let verified = primaryMatches + secondaryMatches
            if verified.count >= 6 {
                return verified
            }
            return verified + unknownGenre
        }

        var addonMatches: [(ManagedAddon, AddonCatalog, String)] = []
        for addon in enabledAddons {
            for catalog in addon.manifest?.catalogs ?? [] {
                if let matched = catalog.genreOptions.first(where: { matchesGenreOption($0) }) {
                    let encoded = matched.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? matched
                    addonMatches.append((addon, catalog, "genre=\(encoded)"))
                }
            }
        }

        async let moviesP1 = MetadataProviderService.shared.discoverByGenre(
            genreId: genre.movieGenreId,
            type: "movie",
            credential: cred,
            language: lang,
            page: 1
        )
        async let moviesP2 = MetadataProviderService.shared.discoverByGenre(
            genreId: genre.movieGenreId,
            type: "movie",
            credential: cred,
            language: lang,
            page: 2
        )
        async let seriesP1 = MetadataProviderService.shared.discoverByGenre(
            genreId: genre.tvGenreId,
            type: "series",
            credential: cred,
            language: lang,
            page: 1
        )
        async let seriesP2 = MetadataProviderService.shared.discoverByGenre(
            genreId: genre.tvGenreId,
            type: "series",
            credential: cred,
            language: lang,
            page: 2
        )

        var addonSections: [HomeCatalogSection] = []
        await withTaskGroup(of: HomeCatalogSection?.self) { group in
            for (addon, catalog, extraPath) in addonMatches {
                group.addTask {
                    guard let metas = try? await self.client.fetchCatalog(
                        addon: addon,
                        type: catalog.type,
                        catalogId: catalog.id,
                        extraPath: extraPath
                    ), !metas.isEmpty else { return nil }
                    let relevant = await filterRelevant(metas)
                    guard !relevant.isEmpty else { return nil }
                    return HomeCatalogSection(
                        id: "genre::\(genre.id)::\(addon.id)::\(catalog.type)::\(catalog.id)",
                        title: "\(genre.name) • \(catalog.displayName) (\(catalog.type.capitalized))",
                        addonName: addon.displayTitle,
                        addon: addon,
                        catalog: catalog,
                        items: relevant,
                        initialExtraPath: extraPath
                    )
                }
            }
            for await sec in group {
                if let sec { addonSections.append(sec) }
            }
        }

        let (m1, m2, s1, s2) = await (moviesP1, moviesP2, seriesP1, seriesP2)
        var seenMovieKeys = Set<String>()
        let movies = (m1 + m2).filter { seenMovieKeys.insert($0.stableKey).inserted }
        var seenSeriesKeys = Set<String>()
        let series = (s1 + s2).filter { seenSeriesKeys.insert($0.stableKey).inserted }

        var sections = addonSections
        if !movies.isEmpty {
            sections.append(HomeCatalogSection(
                id: "genre::\(genre.id)::movie",
                title: "\(genre.name) • Movies",
                addonName: "TMDB",
                addon: dummyAddon,
                catalog: AddonCatalog(type: "movie", id: genre.id, name: genre.name),
                items: movies,
                tmdbGenreId: genre.movieGenreId
            ))
        }
        if !series.isEmpty {
            sections.append(HomeCatalogSection(
                id: "genre::\(genre.id)::series",
                title: "\(genre.name) • Series",
                addonName: "TMDB",
                addon: dummyAddon,
                catalog: AddonCatalog(type: "series", id: genre.id, name: genre.name),
                items: series,
                tmdbGenreId: genre.tvGenreId
            ))
        }
        return sections
    }

    func fetchCatalogPage(
        section: HomeCatalogSection,
        selectedGenre: String?,
        skip: Int,
        tmdbPage: Int
    ) async -> [MetaPreview] {
        if section.addon.manifestUrl == "https://api.themoviedb.org/3", let genreId = section.tmdbGenreId {
            let cred = tmdbEnabled ? tmdbAPIKey : ""
            return await MetadataProviderService.shared.discoverByGenre(
                genreId: genreId,
                type: section.catalog.type,
                credential: cred,
                language: tmdbLanguage,
                page: tmdbPage
            )
        }
        if section.addon.manifestUrl == "https://api.themoviedb.org/3", let providerId = section.tmdbProviderId {
            let cred = tmdbEnabled ? tmdbAPIKey : ""
            return await MetadataProviderService.shared.discoverByWatchProvider(
                providerId: providerId,
                type: section.catalog.type,
                credential: cred,
                language: tmdbLanguage,
                page: tmdbPage
            )
        }

        var parts: [String] = []
        if let genre = selectedGenre, !genre.isEmpty {
            let encoded = genre.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? genre
            parts.append("genre=\(encoded)")
        } else if let initial = section.initialExtraPath, !initial.isEmpty {
            parts.append(initial)
        }
        if skip > 0 {
            parts.append("skip=\(skip)")
        }
        let extraPath = parts.isEmpty ? nil : parts.joined(separator: "&")
        return (try? await client.fetchCatalog(
            addon: section.addon,
            type: section.catalog.type,
            catalogId: section.catalog.id,
            extraPath: extraPath
        )) ?? []
    }

    func fetchCollectionItems(collectionId: Int) async -> (name: String, backdropURL: String?, parts: [MetaPreview])? {
        let cred = tmdbEnabled ? tmdbAPIKey : ""
        guard let res = await MetadataProviderService.shared.fetchCollectionDetails(collectionId: collectionId, credential: cred) else {
            return nil
        }
        return (res.name, res.backdropURL, res.parts)
    }

    // MARK: - Addon Management

    func addAddon(url: String, insertAtFront: Bool = false) async throws {
        guard let normalized = StremioAddonClient.normalizeManifestURL(url) else {
            throw URLError(.badURL)
        }
        let manifest = try await client.fetchManifest(from: normalized)
        if let idx = addons.firstIndex(where: { $0.manifestUrl == normalized }) {
            addons[idx].manifest = manifest
            addons[idx].enabled = true
            addons[idx].errorMessage = nil
        } else {
            let newAddon = ManagedAddon(manifestUrl: normalized, manifest: manifest, enabled: true)
            if insertAtFront {
                addons.insert(newAddon, at: 0)
            } else {
                addons.append(newAddon)
            }
        }
        saveAddons()
        await loadHomeCatalogs()
    }

    func toggleAddon(_ addon: ManagedAddon) async {
        guard let idx = addons.firstIndex(where: { $0.id == addon.id }) else { return }
        addons[idx].enabled.toggle()
        saveAddons()
        if addons[idx].enabled && addons[idx].manifest == nil {
            await refreshAllManifests()
        }
        await loadHomeCatalogs()
    }

    func removeAddon(_ addon: ManagedAddon) async {
        addons.removeAll { $0.id == addon.id }
        saveAddons()
        await loadHomeCatalogs()
    }

    // MARK: - Search & Shuffle

    func search(query: String, typeFilter: String?) async -> [MetaPreview] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed

        let searchTargets: [(ManagedAddon, AddonCatalog)] = addons
            .filter { $0.enabled && $0.manifest != nil }
            .flatMap { addon -> [(ManagedAddon, AddonCatalog)] in
                (addon.manifest?.catalogs ?? [])
                    .filter { $0.supportsSearch && (typeFilter == nil || $0.type == typeFilter) }
                    .map { (addon, $0) }
            }

        var results: [MetaPreview] = []
        var seen = Set<String>()

        await withTaskGroup(of: [MetaPreview].self) { group in
            for (addon, catalog) in searchTargets {
                group.addTask {
                    (try? await self.client.fetchCatalog(
                        addon: addon,
                        type: catalog.type,
                        catalogId: catalog.id,
                        extraPath: "search=\(encodedQuery)"
                    )) ?? []
                }
            }
            for await batch in group {
                for item in batch where seen.insert(item.stableKey).inserted {
                    results.append(item)
                }
            }
        }
        searchCache["\(typeFilter ?? "all")|\(trimmed.lowercased())"] = results
        return results
    }

    func searchProgressive(
        query: String,
        typeFilter: String?,
        onBatch: @escaping @MainActor ([MetaPreview]) -> Void
    ) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            onBatch([])
            return
        }
        let cacheKey = "\(typeFilter ?? "all")|\(trimmed.lowercased())"
        if let cached = searchCache[cacheKey] {
            onBatch(cached)
            return
        }

        let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed
        let searchTargets: [(ManagedAddon, AddonCatalog)] = addons
            .filter { $0.enabled && $0.manifest != nil }
            .sorted { lhs, _ in lhs.manifestUrl.contains("cinemeta") }
            .flatMap { addon -> [(ManagedAddon, AddonCatalog)] in
                (addon.manifest?.catalogs ?? [])
                    .filter { $0.supportsSearch && (typeFilter == nil || $0.type == typeFilter) }
                    .map { (addon, $0) }
            }

        var results: [MetaPreview] = []
        var seen = Set<String>()

        await withTaskGroup(of: [MetaPreview].self) { group in
            for (addon, catalog) in searchTargets {
                group.addTask {
                    (try? await self.client.fetchCatalog(
                        addon: addon,
                        type: catalog.type,
                        catalogId: catalog.id,
                        extraPath: "search=\(encodedQuery)"
                    )) ?? []
                }
            }
            for await batch in group {
                if Task.isCancelled { break }
                var addedAny = false
                for item in batch where seen.insert(item.stableKey).inserted {
                    results.append(item)
                    addedAny = true
                }
                if addedAny {
                    let snapshot = results
                    onBatch(snapshot)
                }
            }
        }
        if !Task.isCancelled {
            searchCache[cacheKey] = results
            onBatch(results)
        }
    }

    func cachedDetails(for preview: MetaPreview) -> MetaDetails? {
        let normalizedType = preview.type.lowercased() == "tv" ? "series" : preview.type
        return detailsCache["\(normalizedType):\(preview.id)"]
    }

    // MARK: - Per-Title Playback Memory & Watch Stats

    struct TitlePlaybackPreference: Codable, Equatable {
        var speed: Double?
        var subtitleDelayMs: Int?
        var preferredSubtitleLanguage: String?
    }

    struct WatchStatsSummary {
        let totalWatched: Int
        let moviesWatched: Int
        let seriesWatched: Int
        let estimatedHours: Int
        let savedCount: Int
        let topGenres: [String]
    }

    private var titlePlaybackPrefsMap: [String: TitlePlaybackPreference] {
        guard let data = titlePlaybackPrefsData.data(using: .utf8),
              let map = try? JSONDecoder().decode([String: TitlePlaybackPreference].self, from: data) else { return [:] }
        return map
    }

    private func playbackPrefKey(for meta: MetaPreview) -> String {
        let baseId = meta.id.split(separator: ":").first.map(String.init) ?? meta.id
        return "\(meta.type):\(baseId)"
    }

    func playbackPreference(for meta: MetaPreview) -> TitlePlaybackPreference? {
        titlePlaybackPrefsMap[playbackPrefKey(for: meta)]
    }

    func savePlaybackPreference(
        for meta: MetaPreview,
        speed: Double? = nil,
        subtitleDelayMs: Int? = nil,
        preferredSubtitleLanguage: String? = nil
    ) {
        var map = titlePlaybackPrefsMap
        let key = playbackPrefKey(for: meta)
        var pref = map[key] ?? TitlePlaybackPreference()
        if let speed { pref.speed = speed }
        if let subtitleDelayMs { pref.subtitleDelayMs = subtitleDelayMs }
        if let preferredSubtitleLanguage { pref.preferredSubtitleLanguage = preferredSubtitleLanguage }
        map[key] = pref
        if let data = try? JSONEncoder().encode(map),
           let str = String(data: data, encoding: .utf8) {
            titlePlaybackPrefsData = str
        }
    }

    struct SceneBookmark: Codable, Identifiable, Equatable {
        let id: String
        let mediaKey: String
        let title: String
        let timestampSeconds: Double
        let emoji: String
        let createdAt: Date
    }

    private var allSceneBookmarks: [SceneBookmark] {
        guard let data = sceneBookmarksData.data(using: .utf8),
              let arr = try? JSONDecoder().decode([SceneBookmark].self, from: data) else { return [] }
        return arr
    }

    func sceneBookmarks(for meta: MetaPreview) -> [SceneBookmark] {
        let key = playbackPrefKey(for: meta)
        return allSceneBookmarks
            .filter { $0.mediaKey == key }
            .sorted { $0.timestampSeconds < $1.timestampSeconds }
    }

    func addSceneBookmark(for meta: MetaPreview, timestampSeconds: Double, emoji: String, label: String) {
        var arr = allSceneBookmarks
        let bm = SceneBookmark(
            id: UUID().uuidString,
            mediaKey: playbackPrefKey(for: meta),
            title: label,
            timestampSeconds: max(0, timestampSeconds),
            emoji: emoji,
            createdAt: Date()
        )
        arr.append(bm)
        if let data = try? JSONEncoder().encode(arr),
           let str = String(data: data, encoding: .utf8) {
            sceneBookmarksData = str
            objectWillChange.send()
        }
    }

    func removeSceneBookmark(id: String) {
        var arr = allSceneBookmarks
        arr.removeAll { $0.id == id }
        if let data = try? JSONEncoder().encode(arr),
           let str = String(data: data, encoding: .utf8) {
            sceneBookmarksData = str
            objectWillChange.send()
        }
    }

    var effectiveSubtitleColorHex: String {
        guard adaptiveSubtitleContrast, subtitleColorHex.uppercased() == "#FFFFFF" else {
            return subtitleColorHex
        }
        let hour = Calendar.current.component(.hour, from: Date())
        let isNightWindow = hour >= 21 || hour < 6 || audioNightMode == "Night"
        return isNightWindow ? "#C8C8C8" : subtitleColorHex
    }

    var watchStats: WatchStatsSummary {
        let movies = watchedItems.filter { $0.type == "movie" }.count
        let series = watchedItems.filter { $0.type != "movie" }.count
        let minutes = watchedItems.reduce(0) { acc, item in
            if let raw = item.runtime {
                let digits = raw.filter(\.isNumber)
                if let m = Int(digits), m > 0 && m < 600 {
                    return acc + m
                }
            }
            return acc + (item.type == "movie" ? 110 : 45)
        }
        var genreCounts: [String: Int] = [:]
        for item in watchedItems + continueWatching.map(\.meta) {
            for g in item.genres ?? [] {
                let trimmed = g.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    genreCounts[trimmed, default: 0] += 1
                }
            }
        }
        let top = genreCounts.sorted { $0.value > $1.value }.prefix(3).map(\.key)
        return WatchStatsSummary(
            totalWatched: watchedItems.count,
            moviesWatched: movies,
            seriesWatched: series,
            estimatedHours: max(0, Int((Double(minutes) / 60.0).rounded())),
            savedCount: libraryItems.count,
            topGenres: top
        )
    }

    // MARK: - Smart Home Scoring & Hidden Items

    var hiddenHomeRows: [String] {
        guard let data = hiddenHomeRowIDsData.data(using: .utf8),
              let arr = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return arr
    }

    var hiddenHomeTitleKeys: [String] {
        guard let data = hiddenHomeTitleKeysData.data(using: .utf8),
              let arr = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return arr
    }

    private var titleFeedbackMap: [String: Int] {
        guard let data = titleFeedbackData.data(using: .utf8),
              let map = try? JSONDecoder().decode([String: Int].self, from: data) else { return [:] }
        return map
    }

    func titleFeedback(for item: MetaPreview) -> Int {
        titleFeedbackMap[item.stableKey] ?? 0
    }

    func setTitleFeedback(_ value: Int, for item: MetaPreview) {
        var map = titleFeedbackMap
        if map[item.stableKey] == value {
            map.removeValue(forKey: item.stableKey)
        } else {
            map[item.stableKey] = value
        }
        if let data = try? JSONEncoder().encode(map),
           let str = String(data: data, encoding: .utf8) {
            titleFeedbackData = str
            objectWillChange.send()
        }
    }

    func isHomeRowHidden(_ id: String) -> Bool {
        hiddenHomeRows.contains(id)
    }

    func hideHomeRow(_ id: String) {
        var arr = hiddenHomeRows
        guard !arr.contains(id) else { return }
        arr.append(id)
        if let data = try? JSONEncoder().encode(arr),
           let str = String(data: data, encoding: .utf8) {
            hiddenHomeRowIDsData = str
            objectWillChange.send()
        }
    }

    func unhideHomeRow(_ id: String) {
        var arr = hiddenHomeRows
        arr.removeAll { $0 == id }
        if let data = try? JSONEncoder().encode(arr),
           let str = String(data: data, encoding: .utf8) {
            hiddenHomeRowIDsData = str
            objectWillChange.send()
        }
    }

    func isTitleHiddenOnHome(_ item: MetaPreview) -> Bool {
        hiddenHomeTitleKeys.contains(item.stableKey)
    }

    func hideTitleOnHome(_ item: MetaPreview) {
        var arr = hiddenHomeTitleKeys
        guard !arr.contains(item.stableKey) else { return }
        arr.append(item.stableKey)
        if let data = try? JSONEncoder().encode(arr),
           let str = String(data: data, encoding: .utf8) {
            hiddenHomeTitleKeysData = str
            objectWillChange.send()
        }
    }

    func unhideTitleOnHome(_ key: String) {
        var arr = hiddenHomeTitleKeys
        arr.removeAll { $0 == key }
        if let data = try? JSONEncoder().encode(arr),
           let str = String(data: data, encoding: .utf8) {
            hiddenHomeTitleKeysData = str
            objectWillChange.send()
        }
    }

    func clearAllHiddenHomeItems() {
        hiddenHomeRowIDsData = "[]"
        hiddenHomeTitleKeysData = "[]"
        objectWillChange.send()
    }

    func smartHomeGenreWeights() -> [String: Double] {
        var weights: [String: Double] = [:]
        if smartHomeUseHistory {
            for item in continueWatching.map(\.meta) {
                for g in item.genres ?? [] {
                    let key = g.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if !key.isEmpty { weights[key, default: 0] += 1.5 }
                }
            }
            for item in watchedItems {
                for g in item.genres ?? [] {
                    let key = g.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if !key.isEmpty { weights[key, default: 0] += 1.0 }
                }
            }
        }
        if smartHomeUseRatingsFavorites {
            let feedback = titleFeedbackMap
            for item in libraryItems {
                let mult = feedback[item.stableKey] == 1 ? 2.5 : (feedback[item.stableKey] == -1 ? -2.0 : 1.8)
                for g in item.genres ?? [] {
                    let key = g.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if !key.isEmpty { weights[key, default: 0] += mult }
                }
            }
            let pool = homeSections.flatMap(\.items)
            for (key, val) in feedback where val != 0 {
                if let match = pool.first(where: { $0.stableKey == key }) {
                    let delta = val > 0 ? 2.2 : -2.5
                    for g in match.genres ?? [] {
                        let gKey = g.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        if !gKey.isEmpty { weights[gKey, default: 0] += delta }
                    }
                }
            }
        }
        return weights
    }

    func smartHomeScore(for item: MetaPreview, weights: [String: Double]) -> Double {
        var score: Double = 0
        if let raw = item.imdbRating, let r = Double(raw) {
            score += (r > 10 ? r / 10.0 : r) * 0.45
        }
        for g in item.genres ?? [] {
            let key = g.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            score += weights[key] ?? 0
        }
        if smartHomeUseRatingsFavorites {
            let fb = titleFeedback(for: item)
            if fb > 0 { score += 5.0 }
            else if fb < 0 { score -= 12.0 }
            if isInLibrary(item) { score += 1.2 }
        }
        return score
    }

    func timeOfDayShelfConfig(from pool: [MetaPreview]) -> (title: String, items: [MetaPreview]) {
        let hour = Calendar.current.component(.hour, from: Date())
        let (title, keywords): (String, [String]) = {
            switch hour {
            case 5..<12:
                return ("Easy Morning Watches", ["documentary", "animation", "family", "comedy"])
            case 12..<17:
                return ("Afternoon Picks", ["action", "adventure", "comedy", "sci-fi"])
            case 17..<22:
                return ("Prime Time Tonight", ["drama", "sci-fi", "mystery", "adventure"])
            default:
                return ("Late Night Thrills", ["thriller", "horror", "crime", "mystery"])
            }
        }()
        let filtered = pool.filter { item in
            let gs = (item.genres ?? []).map { $0.lowercased() }
            return keywords.contains { kw in gs.contains { $0.contains(kw) } }
        }
        return (title, Array((filtered.isEmpty ? pool : filtered).prefix(18)))
    }

    func pickRandomTitle(category: ShuffleCategory) -> MetaPreview? {
        let pool = homeSections.flatMap(\.items)
        let filtered: [MetaPreview]
        switch category {
        case .any:
            filtered = pool
        case .movie:
            filtered = pool.filter { $0.type == "movie" }
        case .series:
            filtered = pool.filter { $0.type == "series" && !$0.isAnime }
        case .anime:
            filtered = pool.filter { $0.isAnime }
        }
        return (filtered.isEmpty ? pool : filtered).randomElement()
    }

    // MARK: - Details & Streams

    func fetchDetails(for preview: MetaPreview) async -> MetaDetails? {
        let normalizedType = preview.type.lowercased() == "tv" ? "series" : preview.type
        let cacheKey = "\(normalizedType):\(preview.id)"
        if let cached = detailsCache[cacheKey] {
            return cached
        }

        var candidates = addons.filter {
            $0.enabled && ($0.manifest?.supportsResource("meta", type: normalizedType, id: preview.id) ?? false)
        }
        if let cinemeta = addons.first(where: { $0.manifestUrl.contains("cinemeta") && $0.enabled }),
           !candidates.contains(where: { $0.id == cinemeta.id }) {
            candidates.append(cinemeta)
        }

        let base: MetaDetails? = await withTaskGroup(of: MetaDetails?.self) { group in
            for addon in candidates {
                group.addTask {
                    try? await self.client.fetchMeta(addon: addon, type: normalizedType, id: preview.id)
                }
            }
            for await result in group {
                if let result {
                    group.cancelAll()
                    return result
                }
            }
            return nil
        }

        let enriched = await MetadataProviderService.shared.enrichDetails(
            base: base,
            preview: preview,
            tmdbKey: tmdbEnabled ? MetadataProviderService.shared.resolvedTMDBCredential(tmdbAPIKey) : "",
            imdbOmdbKey: imdbEnabled ? imdbOmdbAPIKey : "",
            rpdbKey: rpdbAPIKey,
            tmdbOptions: TMDBEnrichmentOptions(
                language: tmdbLanguage,
                originalLanguage: tmdbOriginalLanguage,
                useTrailers: tmdbUseTrailers,
                useArtwork: tmdbUseArtwork,
                useDetails: tmdbUseDetails,
                useCredits: tmdbUseCredits,
                useProductions: tmdbUseProductions,
                useNetworks: tmdbUseNetworks,
                useMoreLikeThis: tmdbUseMoreLikeThis,
                useCollections: tmdbUseCollections
            )
        )
        if let enriched {
            detailsCache[cacheKey] = enriched
        }
        return enriched
    }

    func fetchSubtitles(type: String, id: String) async -> [SubtitleTrack] {
        let subAddons = addons.filter {
            $0.enabled && ($0.manifest?.supportsResource("subtitles", type: type, id: id) ?? false)
        }
        var collected: [SubtitleTrack] = []
        await withTaskGroup(of: [SubtitleTrack].self) { group in
            for addon in subAddons {
                group.addTask {
                    (try? await self.client.fetchSubtitles(addon: addon, type: type, id: id)) ?? []
                }
            }
            group.addTask {
                await self.client.fetchPublicOpenSubtitles(type: type, id: id)
            }
            for await tracks in group {
                collected.append(contentsOf: tracks)
            }
        }
        var seen = Set<String>()
        return collected.filter { seen.insert($0.url).inserted }
    }

    func fetchStreams(type: String, id: String, alternateId: String? = nil) async -> [StreamItem] {
        var latest: [StreamItem] = []
        await fetchStreamsProgressive(type: type, id: id, alternateId: alternateId) { updated in
            latest = updated
        }
        return latest
    }

    func fetchStreamsProgressive(
        type: String,
        id: String,
        alternateId: String? = nil,
        onUpdate: @escaping @MainActor ([StreamItem]) -> Void
    ) async {
        let streamCacheKey = "\(type):\(id):\(alternateId ?? "")"
        if let cached = streamsCache[streamCacheKey], Date().timeIntervalSince(cached.timestamp) < 120, !cached.items.isEmpty {
            onUpdate(cached.items)
            return
        }
        if addons.contains(where: { $0.enabled && $0.manifest == nil }) {
            await refreshAllManifests()
        }

        var candidateIDs = [id]
        if let alternateId, !alternateId.isEmpty, alternateId != id {
            candidateIDs.append(alternateId)
        }

        // Parse season & episode accurately across tt:S:E, tmdb:ID:S:E, and kitsu:ID:E formats
        var seasonNum: Int? = nil
        var episodeNum: Int? = nil
        let idParts = id.components(separatedBy: ":")
        if id.hasPrefix("kitsu:") || id.hasPrefix("mal:") || id.hasPrefix("anilist:") {
            if idParts.count >= 3, let e = Int(idParts.last ?? "") {
                seasonNum = 1
                episodeNum = e
            }
        } else if id.hasPrefix("tmdb:") {
            if idParts.count >= 4, let s = Int(idParts[idParts.count - 2]), let e = Int(idParts[idParts.count - 1]) {
                seasonNum = s
                episodeNum = e
            }
        } else if idParts.count >= 3, let s = Int(idParts[idParts.count - 2]), let e = Int(idParts[idParts.count - 1]) {
            seasonNum = s
            episodeNum = e
        }

        let lowerType = type.lowercased()
        let isSeriesLike = lowerType == "series"
            || lowerType == "tv"
            || (lowerType == "anime" && (seasonNum != nil || episodeNum != nil || id.contains(":")))
        let normPluginType = isSeriesLike ? "tv" : "movie"
        let pluginMediaType = isSeriesLike ? "series" : "movie"

        let activePlugins: [PluginProvider] = enablePluginsGlobally
            ? pluginRepositories.flatMap(\.providers).filter { provider in
                guard provider.enabled else { return false }
                return provider.supportedTypes.isEmpty || provider.supportedTypes.contains {
                    let t = $0.lowercased()
                    return t == normPluginType || t == lowerType || (isSeriesLike && t == "series")
                }
            }
            : []

        let initialTMDBId: String? = candidateIDs
            .first(where: { $0.hasPrefix("tmdb:") })?
            .replacingOccurrences(of: "tmdb:", with: "")
            .components(separatedBy: ":")
            .first
        let baseImdb = candidateIDs.first(where: { $0.hasPrefix("tt") })?.components(separatedBy: ":").first
        let cred = tmdbEnabled ? tmdbAPIKey : ""
        let maxPluginConcurrency = scrapersAtOnce <= 0 ? max(activePlugins.count, 1) : scrapersAtOnce

        let candidates = addons.filter {
            $0.enabled && ($0.manifest?.supportsResource("stream", type: type, ids: candidateIDs) ?? false)
        }
        let queriedAddonIDs = Set(candidates.map(\.id))

        var all: [StreamItem] = []
        var latestSorted: [StreamItem] = []

        func appendAndEmit(_ batch: [StreamItem]) {
            guard !batch.isEmpty else { return }
            all.append(contentsOf: batch)
            let filtered = hideLowQualityStreams
                ? all.filter { $0.is4K || $0.is1080p || !$0.displayName.uppercased().contains("480") }
                : all
            latestSorted = filtered.sorted { lhs, rhs in
                if preferCachedStreams && lhs.isCached != rhs.isCached {
                    return lhs.isCached
                }
                return lhs.qualityScore > rhs.qualityScore
            }
            onUpdate(latestSorted)
        }

        func stremioQueryType(for addon: ManagedAddon, queryId: String) -> String {
            if lowerType == "anime",
               let streamRes = addon.manifest?.resources.first(where: { $0.name == "stream" }) {
                let effectiveTypes = streamRes.types.isEmpty ? (addon.manifest?.types ?? []) : streamRes.types
                if effectiveTypes.contains(where: { $0.lowercased() == "anime" }) {
                    return type
                } else if queryId.contains(":") && effectiveTypes.contains(where: { $0.lowercased() == "series" }) {
                    return "series"
                } else if effectiveTypes.contains(where: { $0.lowercased() == "movie" }) {
                    return "movie"
                }
            }
            return type
        }

        // Resolve missing cross-IDs (tmdb <-> imdb) concurrently if needed
        var resolvedTMDB: String? = initialTMDBId
        var resolvedIMDb: String? = baseImdb

        let needsTMDBResolution = (resolvedTMDB == nil && !activePlugins.isEmpty && baseImdb != nil)
        let needsIMDbResolution = (resolvedIMDb == nil && initialTMDBId != nil)
        if needsTMDBResolution || needsIMDbResolution {
            async let tmdbFetch: Int? = needsTMDBResolution
                ? MetadataProviderService.shared.resolveTMDBId(imdbId: baseImdb!, type: pluginMediaType, credential: cred)
                : nil
            async let imdbFetch: String? = needsIMDbResolution
                ? MetadataProviderService.shared.resolveIMDbId(tmdbId: initialTMDBId!, type: pluginMediaType, credential: cred)
                : nil
            if let t = await tmdbFetch { resolvedTMDB = String(t) }
            if let im = await imdbFetch { resolvedIMDb = im }
        }

        var expandedCandidateIDs = candidateIDs
        if let resolvedIMDb, !expandedCandidateIDs.contains(where: { $0.hasPrefix("tt") }) {
            if let s = seasonNum, let e = episodeNum {
                expandedCandidateIDs.append("\(resolvedIMDb):\(s):\(e)")
            } else {
                expandedCandidateIDs.append(resolvedIMDb)
            }
        }
        let extraAddons = addons.filter {
            $0.enabled
            && !queriedAddonIDs.contains($0.id)
            && ($0.manifest?.supportsResource("stream", type: type, ids: expandedCandidateIDs) ?? false)
        }
        let allAddonCandidates = candidates + extraAddons

        await withTaskGroup(of: [StreamItem].self) { group in
            for addon in allAddonCandidates {
                let queryId = addon.manifest?.preferredID(for: "stream", type: type, candidateIDs: expandedCandidateIDs) ?? id
                let queryType = stremioQueryType(for: addon, queryId: queryId)
                group.addTask {
                    let items = (try? await self.client.fetchStreams(addon: addon, type: queryType, id: queryId)) ?? []
                    return items.map { item in
                        var copy = item
                        if copy.sourceTag == nil { copy.sourceTag = addon.displayTitle }
                        if copy.repoName == nil { copy.repoName = addon.displayTitle }
                        return copy
                    }
                }
            }

            if let tmdbTarget = resolvedTMDB, !activePlugins.isEmpty {
                var pluginIter = activePlugins.makeIterator()
                for _ in 0..<min(maxPluginConcurrency, activePlugins.count) {
                    if let p = pluginIter.next() {
                        group.addTask {
                            await PluginRuntimeService.shared.executeProvider(
                                p,
                                tmdbId: tmdbTarget,
                                mediaType: pluginMediaType,
                                season: seasonNum,
                                episode: episodeNum
                            )
                        }
                    }
                }
                for await batch in group {
                    if let p = pluginIter.next() {
                        group.addTask {
                            await PluginRuntimeService.shared.executeProvider(
                                p,
                                tmdbId: tmdbTarget,
                                mediaType: pluginMediaType,
                                season: seasonNum,
                                episode: episodeNum
                            )
                        }
                    }
                    appendAndEmit(batch)
                }
            } else {
                for await batch in group {
                    appendAndEmit(batch)
                }
            }
        }

        if !latestSorted.isEmpty {
            streamsCache[streamCacheKey] = (Date(), latestSorted)
        }
    }

    // MARK: - Library, Watched & Continue Watching

    func isInLibrary(_ item: MetaPreview) -> Bool {
        libraryItems.contains { $0.stableKey == item.stableKey }
    }

    func toggleLibrary(_ item: MetaPreview) {
        if let idx = libraryItems.firstIndex(where: { $0.stableKey == item.stableKey }) {
            libraryItems.remove(at: idx)
        } else {
            libraryItems.insert(item, at: 0)
        }
        saveLibrary()
    }

    func hydrateLibraryMetadataIfNeeded() async {
        var didChange = false
        for idx in libraryItems.indices {
            var item = libraryItems[idx]
            let needsIdNorm = item.id.allSatisfy(\.isNumber)
            let needsTypeNorm = item.type.lowercased() == "tv"
            if needsIdNorm || needsTypeNorm {
                item = MetaPreview(
                    id: needsIdNorm ? "tmdb:\(item.id)" : item.id,
                    type: needsTypeNorm ? "series" : item.type,
                    name: item.name,
                    poster: item.poster,
                    background: item.background,
                    logo: item.logo,
                    posterShape: item.posterShape,
                    description: item.description,
                    releaseInfo: item.releaseInfo,
                    imdbRating: item.imdbRating,
                    genres: item.genres,
                    runtime: item.runtime
                )
                libraryItems[idx] = item
                didChange = true
            }

            let needsBadges = (item.imdbRating ?? "").isEmpty || (item.genres ?? []).isEmpty || (item.releaseInfo ?? "").isEmpty
            if needsBadges, let details = await fetchDetails(for: item) {
                libraryItems[idx] = MetaPreview(
                    id: item.id,
                    type: item.type,
                    name: item.name,
                    poster: item.poster ?? details.poster,
                    background: item.background ?? details.background,
                    logo: item.logo ?? details.logo,
                    posterShape: item.posterShape,
                    description: item.description ?? details.description,
                    releaseInfo: (item.releaseInfo ?? "").isEmpty ? details.releaseInfo : item.releaseInfo,
                    imdbRating: (item.imdbRating ?? "").isEmpty ? details.imdbRating : item.imdbRating,
                    genres: (item.genres ?? []).isEmpty ? details.genres : item.genres,
                    runtime: item.runtime ?? details.runtime
                )
                didChange = true
            }
        }
        if didChange {
            saveLibrary()
        }
    }

    func isWatched(_ item: MetaPreview) -> Bool {
        watchedItems.contains { $0.stableKey == item.stableKey }
    }

    func toggleWatched(_ item: MetaPreview) {
        if let idx = watchedItems.firstIndex(where: { $0.stableKey == item.stableKey }) {
            watchedItems.remove(at: idx)
        } else {
            watchedItems.insert(item, at: 0)
        }
        saveWatched()
    }

    func startPlayback(
        title: String,
        subtitle: String?,
        episodeTitle: String? = nil,
        episodeOverview: String? = nil,
        logoURL: URL? = nil,
        url: URL,
        headers: [String: String] = [:],
        fallbackURLs: [URL] = [],
        qualityBadges: [String] = [],
        cast: [String] = [],
        meta: MetaPreview?,
        videoId: String?,
        season: Int?,
        episode: Int?,
        resumePosition: Double,
        nextEpisodeTitle: String? = nil,
        nextEpisodeSubtitle: String? = nil,
        nextEpisodeVideoId: String? = nil,
        nextEpisodeSeason: Int? = nil,
        nextEpisodeNumber: Int? = nil,
        nextEpisodeThumbnailURL: URL? = nil
    ) {
        activeSession = PlaybackSession(
            title: title,
            subtitle: subtitle,
            episodeTitle: episodeTitle,
            episodeOverview: episodeOverview,
            logoURL: logoURL,
            url: url,
            headers: headers,
            fallbackURLs: fallbackURLs,
            qualityBadges: qualityBadges,
            cast: cast,
            meta: meta,
            videoId: videoId,
            season: season,
            episode: episode,
            resumePosition: resumePosition,
            nextEpisodeTitle: nextEpisodeTitle,
            nextEpisodeSubtitle: nextEpisodeSubtitle,
            nextEpisodeVideoId: nextEpisodeVideoId,
            nextEpisodeSeason: nextEpisodeSeason,
            nextEpisodeNumber: nextEpisodeNumber,
            nextEpisodeThumbnailURL: nextEpisodeThumbnailURL
        )
        if let meta {
            let key = videoId ?? meta.stableKey
            lastUsedStreamURLs[key] = url.absoluteString
            UserDefaults.standard.set(lastUsedStreamURLs, forKey: lastUsedStreamsKey)
        }
        isMiniPlayerPlaying = true
        isPlayerPresented = true
    }

    func saveTrackPreference(for meta: MetaPreview?, audioTrack: String? = nil, subtitleLanguage: String? = nil) {
        guard let key = meta?.stableKey, !key.isEmpty else { return }
        if let audioTrack {
            seriesAudioPrefs[key] = audioTrack
            UserDefaults.standard.set(seriesAudioPrefs, forKey: seriesAudioPrefsKey)
        }
        if let subtitleLanguage {
            seriesSubtitlePrefs[key] = subtitleLanguage
            UserDefaults.standard.set(seriesSubtitlePrefs, forKey: seriesSubtitlePrefsKey)
        }
    }

    func preferredAudioTrack(for meta: MetaPreview?) -> String? {
        guard let key = meta?.stableKey else { return nil }
        return seriesAudioPrefs[key]
    }

    func preferredSubtitleTrack(for meta: MetaPreview?) -> String? {
        guard let key = meta?.stableKey else { return nil }
        return seriesSubtitlePrefs[key]
    }

    func isLastUsedStream(_ stream: StreamItem, contentKey: String) -> Bool {
        guard let urlStr = stream.playableURL?.absoluteString,
              let last = lastUsedStreamURLs[contentKey] else { return false }
        return urlStr == last
    }

    func recordProgress(
        meta: MetaPreview,
        videoId: String?,
        episodeTitle: String?,
        season: Int?,
        episode: Int?,
        positionSeconds: Double,
        durationSeconds: Double
    ) {
        guard !privateViewing, durationSeconds > 10 else { return }
        let fraction = positionSeconds / durationSeconds
        let key = videoId ?? meta.stableKey

        if let existing = continueWatching.first(where: { ($0.videoId ?? $0.meta.stableKey) == key }),
           existing.positionSeconds > 15,
           positionSeconds < 5 {
            return
        }

        continueWatching.removeAll { ($0.videoId ?? $0.meta.stableKey) == key }

        if fraction < watchedThreshold {
            let item = WatchProgressItem(
                meta: meta,
                videoId: videoId,
                episodeTitle: episodeTitle,
                season: season,
                episode: episode,
                positionSeconds: positionSeconds,
                durationSeconds: durationSeconds,
                updatedAt: Date()
            )
            continueWatching.insert(item, at: 0)
        } else {
            if let s = season, let e = episode {
                watchedEpisodeKeys.insert("\(meta.stableKey):S\(s)E\(e)")
                saveWatchedEpisodes()
            } else if !isWatched(meta) {
                watchedItems.insert(meta, at: 0)
                saveWatched()
            }
        }
        saveProgress()
    }

    private func saveWatchedEpisodes() {
        if let data = try? JSONEncoder().encode(Array(watchedEpisodeKeys)) {
            UserDefaults.standard.set(data, forKey: watchedEpisodesKey)
        }
    }

    func isEpisodeWatched(meta: MetaPreview, season: Int, episode: Int) -> Bool {
        watchedEpisodeKeys.contains("\(meta.stableKey):S\(season)E\(episode)")
    }

    func markSeasonWatched(_ episodes: [MetaVideo], meta: MetaPreview, watched: Bool) {
        for ep in episodes {
            let key = "\(meta.stableKey):S\(ep.seasonNumber)E\(ep.episodeNumber)"
            if watched {
                watchedEpisodeKeys.insert(key)
            } else {
                watchedEpisodeKeys.remove(key)
            }
        }
        saveWatchedEpisodes()
    }

    func removeProgress(_ item: WatchProgressItem) {
        continueWatching.removeAll { $0.id == item.id }
        saveProgress()
    }

    // MARK: - Live TV (NuvioMobile-Enhanced)

    func loadLiveTV(from urlString: String, name: String? = nil) async {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        m3uPlaylistURL = trimmed
        isLoadingLiveTV = true
        liveTVError = nil
        defer { isLoadingLiveTV = false }

        do {
            let channels = try await client.fetchM3UChannels(from: trimmed)
            if channels.isEmpty {
                liveTVError = "No channels found in this M3U playlist."
                return
            }
            let displayName = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                ?? URL(string: trimmed).flatMap { let p = $0.lastPathComponent; return (p.isEmpty || p == "/") ? nil : p }
                ?? URL(string: trimmed)?.host
                ?? "M3U Playlist"
            if let idx = livePlaylists.firstIndex(where: { $0.url == trimmed }) {
                livePlaylists[idx].channels = channels
                livePlaylists[idx].updatedAt = Date()
                if let name = name, !name.isEmpty {
                    livePlaylists[idx].name = name
                }
            } else {
                let source = LivePlaylistSource(
                    id: trimmed,
                    name: displayName,
                    url: trimmed,
                    channels: channels,
                    isEnabled: true,
                    updatedAt: Date()
                )
                livePlaylists.append(source)
            }
            saveLivePlaylists()
            rebuildMergedLiveChannels()
            Task { await self.refreshLiveEPG() }
        } catch {
            liveTVError = "Could not load playlist: \(error.localizedDescription)"
        }
    }

    func loadLiveTV(fromData data: Data, fileName: String? = nil) {
        isLoadingLiveTV = true
        liveTVError = nil
        defer { isLoadingLiveTV = false }
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            liveTVError = "Could not read M3U file text."
            return
        }
        if let embeddedEPG = StremioAddonClient.extractM3UHeaderEPGURL(text), !embeddedEPG.isEmpty {
            liveEPGURL = embeddedEPG
        }
        let parsed = StremioAddonClient.parseM3U(text)
        if parsed.isEmpty {
            liveTVError = "No channels found in this M3U file."
            return
        }
        let cleanName = (fileName?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Imported M3U"
        let localID = "file:\(cleanName)"
        if let idx = livePlaylists.firstIndex(where: { $0.id == localID }) {
            livePlaylists[idx].channels = parsed
            livePlaylists[idx].updatedAt = Date()
            livePlaylists[idx].isEnabled = true
        } else {
            let source = LivePlaylistSource(
                id: localID,
                name: cleanName,
                url: nil,
                channels: parsed,
                isEnabled: true,
                updatedAt: Date()
            )
            livePlaylists.append(source)
        }
        saveLivePlaylists()
        rebuildMergedLiveChannels()
        Task { await self.refreshLiveEPG() }
    }

    func refreshAllLivePlaylists() async {
        let urlIndexes = livePlaylists.indices.filter {
            livePlaylists[$0].isEnabled && (livePlaylists[$0].url?.isEmpty == false)
        }
        guard !urlIndexes.isEmpty else {
            await refreshLiveEPG()
            return
        }
        isLoadingLiveTV = true
        liveTVError = nil
        defer { isLoadingLiveTV = false }

        for idx in urlIndexes {
            guard idx < livePlaylists.count, let url = livePlaylists[idx].url else { continue }
            do {
                let channels = try await client.fetchM3UChannels(from: url)
                if !channels.isEmpty {
                    livePlaylists[idx].channels = channels
                    livePlaylists[idx].updatedAt = Date()
                }
            } catch {
                liveTVError = "Could not refresh \(livePlaylists[idx].name): \(error.localizedDescription)"
            }
        }
        saveLivePlaylists()
        rebuildMergedLiveChannels()
        await refreshLiveEPG()
    }

    func loadLiveTV(fromRawText rawText: String, name: String? = nil) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isLoadingLiveTV = true
        liveTVError = nil
        defer { isLoadingLiveTV = false }

        var normalizedText = trimmed
        if !trimmed.contains("#EXTINF"),
           let singleURL = URL(string: trimmed),
           singleURL.scheme?.hasPrefix("http") == true {
            let title = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Custom Channel"
            normalizedText = "#EXTM3U\n#EXTINF:-1,\(title)\n\(trimmed)"
        }

        if let embeddedEPG = StremioAddonClient.extractM3UHeaderEPGURL(normalizedText), !embeddedEPG.isEmpty {
            liveEPGURL = embeddedEPG
        }
        let parsed = StremioAddonClient.parseM3U(normalizedText)
        if parsed.isEmpty {
            liveTVError = "No valid channels found in the pasted M3U text."
            return
        }
        let cleanName = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Pasted M3U"
        let localID = "pasted:\(cleanName)"
        if let idx = livePlaylists.firstIndex(where: { $0.id == localID }) {
            livePlaylists[idx].channels = parsed
            livePlaylists[idx].updatedAt = Date()
            livePlaylists[idx].isEnabled = true
        } else {
            let source = LivePlaylistSource(
                id: localID,
                name: cleanName,
                url: nil,
                channels: parsed,
                isEnabled: true,
                updatedAt: Date()
            )
            livePlaylists.append(source)
        }
        saveLivePlaylists()
        rebuildMergedLiveChannels()
        Task { await self.refreshLiveEPG() }
    }

    func exportMergedM3U() -> String {
        var lines = ["#EXTM3U"]
        for ch in liveChannels {
            var attrs: [String] = []
            if let tid = ch.tvgId, !tid.isEmpty { attrs.append("tvg-id=\"\(tid)\"") }
            if let logo = ch.logoURL, !logo.isEmpty { attrs.append("tvg-logo=\"\(logo)\"") }
            attrs.append("group-title=\"\(ch.group)\"")
            lines.append("#EXTINF:-1 \(attrs.joined(separator: " ")),\(ch.name)")
            for (k, v) in ch.headers.sorted(by: { $0.key < $1.key }) {
                if k.lowercased() == "user-agent" {
                    lines.append("#EXTVLCOPT:http-user-agent=\(v)")
                } else if k.lowercased() == "referer" {
                    lines.append("#EXTVLCOPT:http-referrer=\(v)")
                }
            }
            lines.append(ch.streamURL)
        }
        return lines.joined(separator: "\n")
    }

    func switchLiveChannel(offset: Int) {
        guard !liveChannels.isEmpty, let current = activeSession, current.meta == nil else { return }
        let currentURLString = current.url.absoluteString
        let idx = liveChannels.firstIndex(where: { $0.streamURL == currentURLString }) ?? 0
        let nextIdx = (idx + offset + liveChannels.count) % liveChannels.count
        let next = liveChannels[nextIdx]
        guard let url = URL(string: next.streamURL) else { return }
        recordLiveRecent(next)
        let epg = currentAndNextEPG(for: next)
        let sub = epg.current.map { "\($0.title) · \(next.group)" } ?? next.group
        startPlayback(
            title: next.cleanName,
            subtitle: sub,
            url: url,
            headers: next.headers,
            meta: nil,
            videoId: nil,
            season: nil,
            episode: nil,
            resumePosition: 0
        )
    }

    func toggleLivePlaylist(_ id: String) {
        guard let idx = livePlaylists.firstIndex(where: { $0.id == id }) else { return }
        livePlaylists[idx].isEnabled.toggle()
        saveLivePlaylists()
        rebuildMergedLiveChannels()
    }

    func removeLivePlaylist(_ id: String) {
        livePlaylists.removeAll { $0.id == id }
        if let firstURL = livePlaylists.first(where: { $0.url?.isEmpty == false })?.url {
            m3uPlaylistURL = firstURL
        } else if livePlaylists.isEmpty {
            m3uPlaylistURL = ""
        }
        saveLivePlaylists()
        rebuildMergedLiveChannels()
    }

    private func rebuildMergedLiveChannels() {
        var seenURLs = Set<String>()
        var merged: [LiveChannel] = []
        for playlist in livePlaylists where playlist.isEnabled {
            for channel in playlist.channels {
                let key = channel.streamURL.trimmingCharacters(in: .whitespacesAndNewlines)
                if !key.isEmpty && seenURLs.insert(key).inserted {
                    merged.append(channel)
                }
            }
        }
        liveChannels = merged
        saveLiveChannels()
    }

    func addWebSource(name: String, baseURL: String, searchTemplate: String?) {
        let trimmedURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else { return }
        if let idx = webSources.firstIndex(where: { $0.baseURL == trimmedURL }) {
            webSources[idx].name = name
            webSources[idx].searchURLTemplate = searchTemplate
        } else {
            let site = WebSourceSite(
                id: UUID().uuidString,
                name: name,
                baseURL: trimmedURL,
                searchURLTemplate: searchTemplate
            )
            webSources.insert(site, at: 0)
        }
        saveWebSources()
    }

    func removeWebSource(_ id: String) {
        webSources.removeAll { $0.id == id }
        saveWebSources()
    }

    private func saveWebSources() {
        if let data = try? JSONEncoder().encode(webSources) {
            UserDefaults.standard.set(data, forKey: webSourcesKey)
        }
    }

    func saveCapturedStreamToLiveTV(name: String, url: String, headers: [String: String]) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Web Stream" : name
        let channel = LiveChannel(
            id: url,
            name: cleanName,
            group: "Web Captures",
            streamURL: url,
            logoURL: nil,
            tvgId: nil,
            headers: headers
        )
        let capID = "web-captures"
        if let idx = livePlaylists.firstIndex(where: { $0.id == capID }) {
            var existing = livePlaylists[idx].channels.filter { $0.streamURL != url }
            existing.insert(channel, at: 0)
            livePlaylists[idx].channels = existing
            livePlaylists[idx].updatedAt = Date()
            livePlaylists[idx].isEnabled = true
        } else {
            let source = LivePlaylistSource(
                id: capID,
                name: "Web Captures",
                url: nil,
                channels: [channel],
                isEnabled: true,
                updatedAt: Date()
            )
            livePlaylists.append(source)
        }
        saveLivePlaylists()
        rebuildMergedLiveChannels()
    }

    private func saveLivePlaylists() {
        if let data = try? JSONEncoder().encode(livePlaylists) {
            UserDefaults.standard.set(data, forKey: livePlaylistsKey)
        }
    }

    func refreshLiveEPG() async {
        guard liveTVEpgAutoDetect else { return }
        let ids = Set(liveChannels.compactMap(\.tvgId).filter { !$0.isEmpty })
        guard !ids.isEmpty else { return }
        let map = await client.fetchEPGPrograms(from: liveEPGURL, matchingIds: ids)
        if !map.isEmpty {
            liveEPG = map
        }
    }

    func currentAndNextEPG(for channel: LiveChannel) -> (current: EPGProgram?, next: EPGProgram?) {
        guard let tid = channel.tvgId?.lowercased(),
              let list = liveEPG[tid], !list.isEmpty else {
            return (nil, nil)
        }
        let now = Date()
        let sorted = list.sorted { $0.start < $1.start }
        let current = sorted.first { $0.start <= now && $0.stop > now }
        let next = sorted.first { $0.start > now }
        return (current, next)
    }

    func isLiveFavorite(_ channel: LiveChannel) -> Bool {
        liveFavoriteIDs.contains(channel.id)
    }

    func toggleLiveFavorite(_ channel: LiveChannel) {
        if liveFavoriteIDs.contains(channel.id) {
            liveFavoriteIDs.remove(channel.id)
        } else {
            liveFavoriteIDs.insert(channel.id)
        }
        UserDefaults.standard.set(Array(liveFavoriteIDs), forKey: liveFavsKey)
    }

    func recordLiveRecent(_ channel: LiveChannel) {
        liveRecentIDs.removeAll { $0 == channel.id }
        liveRecentIDs.insert(channel.id, at: 0)
        if liveRecentIDs.count > 20 {
            liveRecentIDs = Array(liveRecentIDs.prefix(20))
        }
        UserDefaults.standard.set(liveRecentIDs, forKey: liveRecentsKey)
    }

    private func saveLiveChannels() {
        if let data = try? JSONEncoder().encode(liveChannels) {
            UserDefaults.standard.set(data, forKey: liveChannelsKey)
        }
    }

    // MARK: - Nuvio Account Sign-In & Sync

    func signInNuvioAccount(email: String, password: String, isSignUp: Bool) async throws {
        let session = try await NuvioAccountService.shared.signIn(
            baseURL: supabaseURL,
            anonKey: supabaseAnonKey,
            email: email,
            password: password,
            isSignUp: isSignUp
        )
        accountSession = session
        if let data = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(data, forKey: accountKey)
        }
        try await syncNuvioAccount()
    }

    func syncNuvioAccount() async throws {
        guard let session = accountSession else { return }
        isSyncingAccount = true
        defer { isSyncingAccount = false }

        let addonRows = try await NuvioAccountService.shared.pullAddons(
            baseURL: supabaseURL,
            anonKey: supabaseAnonKey,
            session: session,
            profileId: accountProfileId
        )

        var importedAddons = 0
        for row in addonRows {
            if let normalized = StremioAddonClient.normalizeManifestURL(row.url) {
                if !addons.contains(where: { $0.manifestUrl == normalized }) {
                    addons.append(ManagedAddon(manifestUrl: normalized, enabled: row.enabled ?? true))
                    importedAddons += 1
                }
            }
        }
        if importedAddons > 0 {
            saveAddons()
        }

        let plugins = await NuvioAccountService.shared.pullPlugins(
            baseURL: supabaseURL,
            anonKey: supabaseAnonKey,
            session: session,
            profileId: accountProfileId
        )
        if !plugins.isEmpty {
            syncedPlugins = plugins
            if let data = try? JSONEncoder().encode(plugins) {
                UserDefaults.standard.set(data, forKey: pluginsKey)
            }
        }

        let libRows = await NuvioAccountService.shared.pullLibrary(
            baseURL: supabaseURL,
            anonKey: supabaseAnonKey,
            session: session,
            profileId: accountProfileId
        )
        var importedLibrary = 0
        for row in libRows {
            guard let rawId = row.resolvedId?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawId.isEmpty,
                  let name = row.name else { continue }
            let normalizedId: String = {
                if rawId.allSatisfy(\.isNumber) { return "tmdb:\(rawId)" }
                return rawId
            }()
            let rawType = (row.type ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let normalizedType: String = {
                if rawType == "tv" || rawType == "series" || rawType == "show" { return "series" }
                if rawType == "anime" { return "anime" }
                if rawType == "movie" { return "movie" }
                if let yr = row.year, yr.contains("-") || yr.contains("–") { return "series" }
                return "movie"
            }()
            let preview = MetaPreview(
                id: normalizedId,
                type: normalizedType,
                name: name,
                poster: row.poster,
                background: nil,
                logo: nil,
                posterShape: nil,
                description: nil,
                releaseInfo: row.year,
                imdbRating: nil,
                genres: nil,
                runtime: nil
            )
            if !libraryItems.contains(where: { $0.stableKey == preview.stableKey }) {
                libraryItems.append(preview)
                importedLibrary += 1
            }
        }
        if importedLibrary > 0 {
            saveLibrary()
        }
        Task { await self.hydrateLibraryMetadataIfNeeded() }

        let progressRows = await NuvioAccountService.shared.pullWatchProgress(
            baseURL: supabaseURL,
            anonKey: supabaseAnonKey,
            session: session,
            profileId: accountProfileId
        )
        var importedProgress = 0
        for row in progressRows {
            guard let cid = row.contentId,
                  let pos = row.currentTime,
                  let dur = row.duration,
                  dur > 10 else { continue }
            let meta = MetaPreview(
                id: cid,
                type: row.contentType ?? "movie",
                name: row.title ?? cid,
                poster: row.poster,
                background: nil,
                logo: nil,
                posterShape: nil,
                description: nil,
                releaseInfo: nil,
                imdbRating: nil,
                genres: nil,
                runtime: nil
            )
            let key = row.videoId ?? meta.stableKey
            if !continueWatching.contains(where: { ($0.videoId ?? $0.meta.stableKey) == key }) {
                continueWatching.append(
                    WatchProgressItem(
                        meta: meta,
                        videoId: row.videoId,
                        episodeTitle: nil,
                        season: row.season,
                        episode: row.episode,
                        positionSeconds: pos,
                        durationSeconds: dur,
                        updatedAt: Date()
                    )
                )
                importedProgress += 1
            }
        }
        if importedProgress > 0 {
            saveProgress()
        }

        await refreshAllManifests()
        await loadHomeCatalogs()

        lastSyncSummary = "Synced \(addonRows.count) addons, \(plugins.count) plugins, \(libRows.count) library items"
    }

    func signOutNuvioAccount() {
        accountSession = nil
        lastSyncSummary = nil
        UserDefaults.standard.removeObject(forKey: accountKey)
    }

    // MARK: - Nuvio Backup (.json) & Bulk URL Import

    func importNuvioBackup(data: Data) async throws -> String {
        let rawStr = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF}").union(.whitespacesAndNewlines)) ?? ""
        let cleanData = rawStr.data(using: .utf8) ?? data
        guard let parsed = try JSONSerialization.jsonObject(with: cleanData) as? [String: Any] else {
            throw NSError(domain: "NuvioXO", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid backup JSON file."])
        }
        // Official Nuvio backup nests everything inside "settings"; flat exports keep keys at top level.
        let root = (parsed["settings"] as? [String: Any]) ?? parsed

        func unwrapValue(_ dict: [String: Any], _ key: String) -> Any? {
            guard let raw = dict[key] else { return nil }
            if let wrapped = raw as? [String: Any], let inner = wrapped["value"] {
                return inner
            }
            return raw
        }
        func unwrapBool(_ dict: [String: Any], _ key: String) -> Bool? {
            if let b = unwrapValue(dict, key) as? Bool { return b }
            if let n = unwrapValue(dict, key) as? NSNumber { return n.boolValue }
            return nil
        }
        func unwrapString(_ dict: [String: Any], _ key: String) -> String? {
            unwrapValue(dict, key) as? String
        }
        func unwrapInt(_ dict: [String: Any], _ key: String) -> Int? {
            if let i = unwrapValue(dict, key) as? Int { return i }
            if let n = unwrapValue(dict, key) as? NSNumber { return n.intValue }
            return nil
        }
        func unwrapDouble(_ dict: [String: Any], _ key: String) -> Double? {
            if let d = unwrapValue(dict, key) as? Double { return d }
            if let n = unwrapValue(dict, key) as? NSNumber { return n.doubleValue }
            return nil
        }

        var importedAddons = 0
        func addManifestIfNeeded(_ rawURL: String, enabled: Bool = true, insertFirst: Bool = false) {
            guard let normalized = StremioAddonClient.normalizeManifestURL(rawURL) else { return }
            if !addons.contains(where: { $0.manifestUrl == normalized }) {
                let item = ManagedAddon(manifestUrl: normalized, enabled: enabled)
                if insertFirst { addons.insert(item, at: 0) } else { addons.append(item) }
                importedAddons += 1
            }
        }

        if let addonArray = root["addons"] as? [[String: Any]] {
            for item in addonArray {
                if let rawURL = (item["url"] as? String) ?? (item["manifestUrl"] as? String) ?? (item["transportUrl"] as? String) {
                    let enabled = (item["enabled"] as? Bool) ?? true
                    addManifestIfNeeded(rawURL, enabled: enabled)
                }
            }
        } else if let addonURLs = root["addons"] as? [String] {
            for rawURL in addonURLs {
                addManifestIfNeeded(rawURL)
            }
        }

        // Xperience direct manifest keys (top-level, inside settings, or inside xperience object)
        let xperienceKeys = ["manifestUrl", "manifest_url", "xperienceManifestUrl", "xperience_url"]
        for key in xperienceKeys {
            if let xpURL = (parsed[key] as? String) ?? (root[key] as? String) {
                xperienceManifestURL = StremioAddonClient.normalizeManifestURL(xpURL) ?? xpURL
                addManifestIfNeeded(xpURL, enabled: true, insertFirst: true)
            }
        }
        if let xpObj = (parsed["xperience"] as? [String: Any]) ?? (root["xperience"] as? [String: Any]) {
            for key in xperienceKeys + ["url"] {
                if let xpURL = xpObj[key] as? String {
                    xperienceManifestURL = StremioAddonClient.normalizeManifestURL(xpURL) ?? xpURL
                    addManifestIfNeeded(xpURL, enabled: true, insertFirst: true)
                }
            }
        }

        // Xperience / Nuvio Collections JSON format
        if let collections = (parsed["collections"] as? [[String: Any]]) ?? (root["collections"] as? [[String: Any]]) {
            for col in collections {
                if let colURL = (col["manifestUrl"] as? String) ?? (col["addonUrl"] as? String) {
                    addManifestIfNeeded(colURL)
                }
                if let catalogs = col["catalogs"] as? [[String: Any]] {
                    for cat in catalogs {
                        if let catURL = (cat["manifestUrl"] as? String) ?? (cat["addonUrl"] as? String) ?? (cat["sourceUrl"] as? String) {
                            addManifestIfNeeded(catURL)
                        }
                    }
                }
            }
        }

        if importedAddons > 0 { saveAddons() }

        var importedPlugins = 0
        if let pluginsObj = root["plugins"] as? [String: Any],
           let repos = pluginsObj["repositories"] as? [String] {
            for repo in repos where !repo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let item = SyncedPluginItem(name: URL(string: repo)?.host ?? "Plugin Repo", repoUrl: repo, version: nil, enabled: true)
                if !syncedPlugins.contains(where: { $0.repoUrl == repo }) {
                    syncedPlugins.append(item)
                    importedPlugins += 1
                }
            }
            if importedPlugins > 0, let encoded = try? JSONEncoder().encode(syncedPlugins) {
                UserDefaults.standard.set(encoded, forKey: pluginsKey)
            }
            for repo in repos where !repo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                _ = try? await installPluginRepository(url: repo)
            }
        }

        var importedLiveTV = false
        if let liveTvObj = root["live_tv"] as? [String: Any],
           let playlists = liveTvObj["playlists"] as? [[String: Any]] {
            if let autoDetect = liveTvObj["epg_auto_detect_enabled"] as? Bool { liveTVEpgAutoDetect = autoDetect }
            for item in playlists {
                let enabled = (item["enabled"] as? Bool) ?? true
                guard enabled, let source = item["source"] as? String, !source.isEmpty else { continue }
                let label = item["name"] as? String
                await loadLiveTV(from: source, name: label)
                importedLiveTV = true
            }
        }

        if let homeObj = root["home"] as? [String: Any] {
            if let heroEnabled = homeObj["hero_enabled"] as? Bool {
                if heroEnabled {
                    let styleStr = (homeObj["hero_style"] as? String)?.lowercased() ?? "card"
                    heroMode = styleStr.contains("full") ? .fullBleed : .card
                } else {
                    heroMode = .off
                }
            }
            if let v = homeObj["hero_trailer_playback_enabled"] as? Bool { heroTrailerAutoplay = v }
            if let v = homeObj["hero_trailer_start_delay_seconds"] as? Int { heroTrailerDelaySeconds = v }
            if let v = homeObj["hero_trailer_start_unmuted"] as? Bool { heroTrailerStartWithSound = v }
        }

        if let themeObj = root["theme"] as? [String: Any] {
            if let v = unwrapBool(themeObj, "amoled_enabled") { amoledEnabled = v }
            if let v = unwrapBool(themeObj, "dynamic_artwork_background_enabled") { dynamicBackgroundEnabled = v }
            if let v = unwrapBool(themeObj, "show_catalog_accent_enabled") { accentUnderlineEnabled = v }
            if let v = unwrapBool(themeObj, "nav_bar_glow_enabled") { navBarGlowEnabled = v }
            if let v = unwrapBool(themeObj, "liquid_glass_effects_enabled") { glassUIEnabled = v }
            if let v = unwrapString(themeObj, "tab_bar_behavior") {
                collapsibleTabBarEnabled = v.lowercased().contains("collaps") || v.lowercased().contains("morph")
                if v.lowercased().contains("morph") { tabBarModeRaw = "Morphed" }
            }
            if let v = unwrapString(themeObj, "nav_bar_style") {
                if v.localizedCaseInsensitiveContains("dock") { tabBarModeRaw = "Docked" }
                else if v.localizedCaseInsensitiveContains("float") { tabBarModeRaw = "Floating" }
                else { tabBarModeRaw = "Morphed" }
            }
        }

        if let customPoster = root["custom_poster"] as? [String: Any],
           let pattern = unwrapString(customPoster, "pattern") {
            customPosterPattern = pattern
        }

        if let tmdbObj = root["tmdb"] as? [String: Any] {
            if let v = unwrapBool(tmdbObj, "enabled") { tmdbEnabled = v }
            if let v = unwrapString(tmdbObj, "api_key") { tmdbAPIKey = v }
            if let v = unwrapString(tmdbObj, "language") { tmdbLanguage = v }
            if let v = unwrapBool(tmdbObj, "use_trailers") { tmdbUseTrailers = v }
            if let v = unwrapBool(tmdbObj, "use_artwork") { tmdbUseArtwork = v }
            if let v = unwrapBool(tmdbObj, "use_details") { tmdbUseDetails = v }
            if let v = unwrapBool(tmdbObj, "use_credits") { tmdbUseCredits = v }
            if let v = unwrapBool(tmdbObj, "use_episodes") { tmdbUseEpisodes = v }
            if let v = unwrapBool(tmdbObj, "original_language") { tmdbOriginalLanguage = v }
            if let v = unwrapBool(tmdbObj, "use_productions") { tmdbUseProductions = v }
            if let v = unwrapBool(tmdbObj, "use_networks") { tmdbUseNetworks = v }
            if let v = unwrapBool(tmdbObj, "use_episode_ratings") { tmdbUseEpisodeRatings = v }
            if let v = unwrapBool(tmdbObj, "use_season_posters") { tmdbUseSeasonPosters = v }
            if let v = unwrapBool(tmdbObj, "use_more_like_this") { tmdbUseMoreLikeThis = v }
            if let v = unwrapBool(tmdbObj, "use_collections") { tmdbUseCollections = v }
        }

        if let omdbObj = root["omdb"] as? [String: Any], let key = unwrapString(omdbObj, "api_key") {
            imdbOmdbAPIKey = key
            imdbEnabled = !key.isEmpty
        }

        if let mdbObj = root["mdblist"] as? [String: Any] {
            if let v = unwrapBool(mdbObj, "enabled") { mdbListEnabled = v }
            if let v = unwrapString(mdbObj, "api_key") { mdbListAPIKey = v }
            if let v = unwrapBool(mdbObj, "use_imdb") { mdbUseImdb = v }
            if let v = unwrapBool(mdbObj, "use_tomatoes") { mdbUseTomatoes = v }
            if let v = unwrapBool(mdbObj, "use_metacritic") { mdbUseMetacritic = v }
            if let v = unwrapBool(mdbObj, "use_trakt") { mdbUseTrakt = v }
            if let v = unwrapBool(mdbObj, "use_letterboxd") { mdbUseLetterboxd = v }
        }

        if let debridObj = root["debrid"] as? [String: Any] {
            if let v = unwrapBool(debridObj, "enabled") { debridEnabled = v }
            if let v = unwrapBool(debridObj, "cloud_library_enabled") { cloudLibraryEnabled = v }
            if let v = unwrapInt(debridObj, "stream_max_results") { streamMaxResults = v }
        }

        if let playerObj = root["player"] as? [String: Any] {
            if let v = unwrapBool(playerObj, "pause_overlay_enabled") { pauseOverlayEnabled = v }
            if let v = unwrapBool(playerObj, "show_parental_guide") { showParentalGuide = v }
            if let v = unwrapBool(playerObj, "hold_to_speed_enabled") { holdToSpeedEnabled = v }
            if let v = unwrapDouble(playerObj, "hold_to_speed_value") { holdToSpeedValue = v }
            if let v = unwrapInt(playerObj, "skip_forward_seconds") { seekStepSeconds = v }
            if let v = unwrapBool(playerObj, "touch_gestures_enabled") { touchGesturesEnabled = v }
            if let v = unwrapBool(playerObj, "swipe_to_seek_enabled") { swipeToSeek = v }
            if let v = unwrapBool(playerObj, "seek_preview_enabled") { seekBarThumbnails = v }
            if let v = unwrapBool(playerObj, "movie_recommendations_enabled") { movieRecommendationsEnabled = v }
            if let v = unwrapBool(playerObj, "external_player_enabled") { externalPlayerEnabled = v }
            if let v = unwrapString(playerObj, "preferred_audio_language") { preferredAudioLanguage = v }
            if let v = unwrapString(playerObj, "preferred_subtitle_language") { preferredSubtitleLanguage = v }
            if let v = unwrapBool(playerObj, "skip_intro_enabled") { skipIntroEnabled = v }
            if let v = unwrapBool(playerObj, "auto_skip_movie_credits") { autoSkipMovieCredits = v }
            if let v = unwrapBool(playerObj, "auto_skip_post_credits") { autoSkipPostCredits = v }
            if let v = unwrapBool(playerObj, "anime_skip_enabled") { animeSkipEnabled = v }
            if let v = unwrapString(playerObj, "intro_db_api_key") { introDbApiKey = v }
            if let v = unwrapBool(playerObj, "stream_auto_play_next_episode_enabled") { autoPlayNextEpisode = v }
            if let v = unwrapBool(playerObj, "preload_next_episode_sources") { preloadNextEpisodeSources = v }
            if let v = unwrapBool(playerObj, "mini_player_enabled") { miniPlayerEnabled = v }
            if let v = unwrapBool(playerObj, "private_viewing_enabled") { privateViewing = v }
            if let v = unwrapBool(playerObj, "ios_extended_dynamic_range_enabled") { iosExtendedDynamicRange = v }
            if let v = unwrapBool(playerObj, "ios_deband_enabled") { iosDebandEnabled = v }
            if let v = unwrapBool(playerObj, "ios_interpolation_enabled") { iosInterpolationEnabled = v }
        }

        if let autoSync = root["subtitle_auto_sync"] as? [String: Any] {
            if let v = unwrapBool(autoSync, "start_on_playback") { subtitleAutoSync = v }
            if let v = unwrapBool(autoSync, "aggressive_mode") { subtitleAutoSyncAggressive = v }
            if let v = unwrapInt(autoSync, "tolerance_ms") { subtitleAutoSyncToleranceMs = v }
        }

        if let badges = root["stream_badges"] as? [String: Any] {
            if let v = unwrapBool(badges, "show_file_size_badges") { showFileSizeOnStreams = v }
            if let v = unwrapBool(badges, "show_addon_logo") { showAddonLogoOnStreams = v }
            if let v = unwrapBool(badges, "show_stream_search") { showStreamSearch = v }
        }

        if let general = root["general"] as? [String: Any] {
            if let v = unwrapBool(general, "episode_release_alerts_enabled") { episodeReleaseAlertsEnabled = v }
            if let v = unwrapBool(general, "search_history_enabled") { searchHistoryEnabled = v }
            if let v = unwrapBool(general, "show_download_button") { showDownloadButton = v }
            if let v = unwrapBool(general, "allow_mobile_data_downloads") { allowMobileDataDownloads = v }
        }

        if let p2p = root["p2p"] as? [String: Any] {
            if let v = unwrapBool(p2p, "p2p_enabled") { p2pEnabled = v }
            if let v = unwrapBool(p2p, "hide_torrent_stats") { hideTorrentStats = v }
        }

        if let discord = root["discord_rpc"] as? [String: Any] {
            if let v = unwrapBool(discord, "enabled") { discordRpcEnabled = v }
            if let v = unwrapBool(discord, "show_title_as_name") { discordRpcShowTitle = v }
            if let v = unwrapBool(discord, "show_poster") { discordRpcShowPoster = v }
            if let v = unwrapBool(discord, "hide_on_pause") { discordRpcHideOnPause = v }
        }

        await refreshAllManifests()
        await loadHomeCatalogs()

        var parts: [String] = []
        parts.append("\(importedAddons) new addon(s)")
        if importedPlugins > 0 { parts.append("\(importedPlugins) plugin repo(s)") }
        if importedLiveTV { parts.append("Live TV playlist") }
        parts.append("all Enhanced settings")
        let summary = "Imported " + parts.joined(separator: ", ")
        lastSyncSummary = summary
        return summary
    }

    func exportNuvioBackupJSON() -> String {
        let addonDicts: [[String: Any]] = addons.map { ["url": $0.manifestUrl, "enabled": $0.enabled] }
        let payload: [String: Any] = [
            "format": "nuvio_settings_config",
            "version": 1,
            "includes_sensitive_data": true,
            "settings": [
                "addons": addonDicts,
                "theme": [
                    "selected_theme": themeRaw,
                    "amoled_enabled": amoledEnabled,
                    "dynamic_artwork_background_enabled": dynamicBackgroundEnabled,
                    "show_catalog_accent_enabled": accentUnderlineEnabled,
                    "nav_bar_glow_enabled": navBarGlowEnabled,
                    "liquid_glass_effects_enabled": glassUIEnabled,
                    "nav_bar_style": tabBarModeRaw
                ],
                "home": [
                    "hero_enabled": heroMode != .off,
                    "hero_style": heroModeRaw,
                    "hero_trailer_playback_enabled": heroTrailerAutoplay,
                    "hero_trailer_start_delay_seconds": heroTrailerDelaySeconds,
                    "hero_trailer_start_unmuted": heroTrailerStartWithSound
                ],
                "tmdb": [
                    "enabled": tmdbEnabled,
                    "api_key": tmdbAPIKey,
                    "language": tmdbLanguage,
                    "use_trailers": tmdbUseTrailers,
                    "use_artwork": tmdbUseArtwork,
                    "use_details": tmdbUseDetails,
                    "use_credits": tmdbUseCredits,
                    "use_episodes": tmdbUseEpisodes,
                    "original_language": tmdbOriginalLanguage,
                    "use_productions": tmdbUseProductions,
                    "use_networks": tmdbUseNetworks,
                    "use_episode_ratings": tmdbUseEpisodeRatings,
                    "use_season_posters": tmdbUseSeasonPosters,
                    "use_more_like_this": tmdbUseMoreLikeThis,
                    "use_collections": tmdbUseCollections
                ],
                "omdb": ["api_key": imdbOmdbAPIKey],
                "mdblist": [
                    "enabled": mdbListEnabled,
                    "api_key": mdbListAPIKey
                ],
                "general": [
                    "episode_release_alerts_enabled": episodeReleaseAlertsEnabled,
                    "search_history_enabled": searchHistoryEnabled,
                    "show_download_button": showDownloadButton,
                    "allow_mobile_data_downloads": allowMobileDataDownloads
                ]
            ]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    func bulkImportAddonURLs(_ rawText: String) async -> Int {
        let tokens = rawText
            .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;")))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var addedCount = 0
        for token in tokens {
            if let normalized = StremioAddonClient.normalizeManifestURL(token),
               !addons.contains(where: { $0.manifestUrl == normalized }) {
                addons.append(ManagedAddon(manifestUrl: normalized, enabled: true))
                addedCount += 1
            }
        }

        if addedCount > 0 {
            saveAddons()
            await refreshAllManifests()
            await loadHomeCatalogs()
        }
        return addedCount
    }

    // MARK: - Nuvio Plugin Repository Management

    private func savePluginRepositories() {
        if let data = try? JSONEncoder().encode(pluginRepositories) {
            UserDefaults.standard.set(data, forKey: pluginReposKey)
        }
    }

    @discardableResult
    func installPluginRepository(url: String) async throws -> PluginRepository {
        var repo = try await PluginRuntimeService.shared.fetchRepositoryManifest(from: url)
        if let existingIdx = pluginRepositories.firstIndex(where: { $0.manifestURL == repo.manifestURL }) {
            let existingStates = Dictionary(uniqueKeysWithValues: pluginRepositories[existingIdx].providers.map { ($0.providerId, $0.enabled) })
            for idx in repo.providers.indices {
                if let wasEnabled = existingStates[repo.providers[idx].providerId] {
                    repo.providers[idx].enabled = wasEnabled
                }
            }
            pluginRepositories[existingIdx] = repo
        } else {
            pluginRepositories.append(repo)
        }
        savePluginRepositories()
        return repo
    }

    func refreshPluginRepository(_ repo: PluginRepository) async throws {
        _ = try await installPluginRepository(url: repo.manifestURL)
    }

    func removePluginRepository(_ repo: PluginRepository) {
        pluginRepositories.removeAll { $0.id == repo.id }
        savePluginRepositories()
    }

    func setPluginProviderEnabled(_ provider: PluginProvider, enabled: Bool) {
        guard let rIdx = pluginRepositories.firstIndex(where: { $0.id == provider.repoId }),
              let pIdx = pluginRepositories[rIdx].providers.firstIndex(where: { $0.id == provider.id }) else {
            return
        }
        pluginRepositories[rIdx].providers[pIdx].enabled = enabled
        savePluginRepositories()
    }


    func selectAppIcon(_ option: AppIconOption) {
        selectedAppIconRaw = option.rawValue
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard UIApplication.shared.supportsAlternateIcons else {
            appIconStatusMessage = "Selected \(option.displayName). Alternate icons require an installed bundle with CFBundleAlternateIcons."
            return
        }
        Task { @MainActor in
            do {
                try await UIApplication.shared.setAlternateIconName(option.alternateIconName)
                self.appIconStatusMessage = "App icon updated to \(option.displayName)."
            } catch {
                self.appIconStatusMessage = "Saved \(option.displayName) (system switch: \(error.localizedDescription))."
            }
        }
    }

    // MARK: - Offline Downloads

    func isDownloaded(id: String) -> Bool {
        downloads.contains { $0.id == id && $0.state == .completed }
    }

    private func saveDownloads() {
        if let data = try? JSONEncoder().encode(downloads) {
            UserDefaults.standard.set(data, forKey: downloadsKey)
        }
    }

    func startDownload(
        title: String,
        subtitle: String?,
        meta: MetaPreview,
        season: Int? = nil,
        episode: Int? = nil,
        videoId: String? = nil,
        url: URL,
        headers: [String: String] = [:]
    ) {
        let itemId = videoId ?? meta.stableKey
        if let existing = downloads.first(where: { $0.id == itemId && $0.state == .downloading }) {
            _ = existing
            return
        }

        let ext = url.pathExtension.isEmpty ? "mp4" : url.pathExtension
        let safeBase = itemId.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        let fileName = "\(safeBase).\(ext)"

        let newItem = DownloadedItem(
            id: itemId,
            title: title,
            subtitle: subtitle,
            meta: meta,
            season: season,
            episode: episode,
            sourceURL: url,
            localFileName: fileName,
            progress: 0,
            fileSizeBytes: 0,
            state: .downloading,
            errorMessage: nil,
            createdAt: Date()
        )

        downloads.removeAll { $0.id == itemId }
        downloads.insert(newItem, at: 0)
        saveDownloads()

        var request = URLRequest(url: url)
        request.allowsCellularAccess = allowMobileDataDownloads
        for (k, v) in headers {
            request.setValue(v, forHTTPHeaderField: k)
        }
        if request.value(forHTTPHeaderField: "User-Agent") == nil {
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148", forHTTPHeaderField: "User-Agent")
        }

        let task = downloadCoordinator.start(
            id: itemId,
            fileName: fileName,
            request: request,
            allowsCellular: allowMobileDataDownloads,
            onProgress: { [weak self] id, prog, totalBytes in
                let target = self
                Task { @MainActor in
                    guard let target, let idx = target.downloads.firstIndex(where: { $0.id == id }) else { return }
                    target.downloads[idx].progress = prog
                    if totalBytes > 0 {
                        target.downloads[idx].fileSizeBytes = totalBytes
                    }
                }
            },
            onFinish: { [weak self] id, sizeBytes, errorMsg in
                let target = self
                Task { @MainActor in
                    guard let target else { return }
                    target.activeDownloadTasks.removeValue(forKey: id)
                    if let idx = target.downloads.firstIndex(where: { $0.id == id }) {
                        if let errorMsg {
                            target.downloads[idx].state = .failed
                            target.downloads[idx].errorMessage = errorMsg
                        } else {
                            target.downloads[idx].state = .completed
                            target.downloads[idx].progress = 1.0
                            if sizeBytes > 0 {
                                target.downloads[idx].fileSizeBytes = sizeBytes
                            }
                        }
                        target.saveDownloads()
                    }
                }
            }
        )
        activeDownloadTasks[itemId] = task
    }

    func removeDownload(_ item: DownloadedItem) {
        activeDownloadTasks[item.id]?.cancel()
        activeDownloadTasks.removeValue(forKey: item.id)
        if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let fileURL = docs.appendingPathComponent("NuvioXODownloads", isDirectory: true).appendingPathComponent(item.localFileName)
            try? FileManager.default.removeItem(at: fileURL)
        }
        downloads.removeAll { $0.id == item.id }
        saveDownloads()
    }

    func savedResumePosition(meta: MetaPreview, videoId: String? = nil) -> Double {
        let key = videoId ?? meta.stableKey
        return continueWatching.first(where: { ($0.videoId ?? $0.meta.stableKey) == key })?.positionSeconds ?? 0
    }

    func playDownloadedItem(_ item: DownloadedItem) {
        guard let localURL = item.localURL, FileManager.default.fileExists(atPath: localURL.path) else {
            return
        }
        startPlayback(
            title: item.title,
            subtitle: item.subtitle,
            episodeTitle: item.subtitle,
            episodeOverview: item.meta.description,
            logoURL: item.meta.logoURL,
            url: localURL,
            headers: [:],
            fallbackURLs: [],
            qualityBadges: ["OFFLINE"],
            meta: item.meta,
            videoId: item.id,
            season: item.season,
            episode: item.episode,
            resumePosition: savedResumePosition(meta: item.meta, videoId: item.id)
        )
    }

    func episodeProgressRatio(meta: MetaPreview, season: Int, episode: Int) -> Double {
        if isEpisodeWatched(meta: meta, season: season, episode: episode) {
            return 1.0
        }
        if let item = continueWatching.first(where: {
            $0.meta.stableKey == meta.stableKey && $0.season == season && $0.episode == episode
        }), item.durationSeconds > 0 {
            return item.progressFraction
        }
        return 0.0
    }

    // MARK: - Stream Health Memory

    func markStreamHostUnhealthy(_ host: String?) {
        guard let h = host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !h.isEmpty else { return }
        unhealthyStreamHosts[h] = Date()
    }

    func markStreamHostHealthy(_ host: String?) {
        guard let h = host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !h.isEmpty else { return }
        unhealthyStreamHosts.removeValue(forKey: h)
    }

    func isStreamHostHealthy(_ host: String?) -> Bool {
        guard let h = host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !h.isEmpty else { return true }
        guard let failedAt = unhealthyStreamHosts[h] else { return true }
        if Date().timeIntervalSince(failedAt) >= streamHealthCooldown {
            unhealthyStreamHosts.removeValue(forKey: h)
            return true
        }
        return false
    }

    func prioritizeHealthyStreams(_ streams: [StreamItem]) -> [StreamItem] {
        streams.sorted { lhs, rhs in
            let lh = isStreamHostHealthy(lhs.playableURL?.host)
            let rh = isStreamHostHealthy(rhs.playableURL?.host)
            if lh != rh { return lh }
            if preferCachedStreams && lhs.isCached != rhs.isCached { return lhs.isCached }
            return lhs.qualityScore > rhs.qualityScore
        }
    }

    // MARK: - Home Shelf Reordering & Pinning

    func isHomeShelfVisible(_ shelf: HomeShelfID) -> Bool {
        !hiddenHomeShelves.contains(shelf)
    }

    func toggleHomeShelfVisibility(_ shelf: HomeShelfID) {
        if hiddenHomeShelves.contains(shelf) {
            hiddenHomeShelves.remove(shelf)
        } else {
            hiddenHomeShelves.insert(shelf)
        }
        if let data = try? JSONEncoder().encode(Array(hiddenHomeShelves)) {
            UserDefaults.standard.set(data, forKey: "xo.hiddenHomeShelves.v1")
        }
    }

    func moveHomeShelves(from source: IndexSet, to destination: Int) {
        homeShelfOrder.move(fromOffsets: source, toOffset: destination)
        if let data = try? JSONEncoder().encode(homeShelfOrder) {
            UserDefaults.standard.set(data, forKey: "xo.homeShelfOrder.v1")
        }
    }

    func resetHomeShelfOrder() {
        homeShelfOrder = HomeShelfID.allCases
        hiddenHomeShelves = []
        UserDefaults.standard.removeObject(forKey: "xo.homeShelfOrder.v1")
        UserDefaults.standard.removeObject(forKey: "xo.hiddenHomeShelves.v1")
    }

    // MARK: - Cloud Library (Real-Debrid / WebDAV)

    func refreshCloudLibrary() async {
        guard !isLoadingCloudLibrary else { return }
        guard cloudLibraryEnabled else {
            cloudLibraryItems = []
            return
        }
        isLoadingCloudLibrary = true
        defer { isLoadingCloudLibrary = false }

        var rawTitles: [(title: String, isSeries: Bool)] = []

        // 1. Real-Debrid Downloads
        let apiKey = debridAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if debridEnabled,
           debridProviderRaw.localizedCaseInsensitiveContains("real"),
           !apiKey.isEmpty,
           let url = URL(string: "https://api.real-debrid.com/rest/1.0/downloads?limit=40") {
            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            if let (data, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                for row in rows {
                    if let name = row["filename"] as? String {
                        rawTitles.append(parseCloudFilename(name))
                    }
                }
            }
        }

        // 2. WebDAV Server (PROPFIND Depth: 1)
        let davBase = webdavURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if webdavEnabled, !davBase.isEmpty, let url = URL(string: davBase) {
            var req = URLRequest(url: url)
            req.httpMethod = "PROPFIND"
            req.timeoutInterval = 12
            req.setValue("1", forHTTPHeaderField: "Depth")
            let user = webdavUsername.trimmingCharacters(in: .whitespacesAndNewlines)
            if !user.isEmpty {
                let token = Data("\(user):\(webdavPassword)".utf8).base64EncodedString()
                req.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
            }
            if let (data, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let xml = String(data: data, encoding: .utf8) {
                let pattern = #"<(?:[A-Za-z0-9_]+:)?href>([^<]+)</(?:[A-Za-z0-9_]+:)?href>"#
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                    let ns = xml as NSString
                    for match in regex.matches(in: xml, range: NSRange(location: 0, length: ns.length)) {
                        let href = ns.substring(with: match.range(at: 1))
                        let decoded = href.removingPercentEncoding ?? href
                        let last = URL(fileURLWithPath: decoded).lastPathComponent
                        let ext = URL(fileURLWithPath: last).pathExtension.lowercased()
                        if ["mkv", "mp4", "mov", "avi", "webm", "m4v"].contains(ext) {
                            rawTitles.append(parseCloudFilename(last))
                        }
                    }
                }
            }
        }

        // Deduplicate cleaned queries (cap at 24 for snappy loading)
        var seenQueries = Set<String>()
        let uniqueQueries = rawTitles.filter {
            let key = $0.title.lowercased()
            guard !key.isEmpty, key.count >= 2 else { return false }
            return seenQueries.insert(key).inserted
        }.prefix(24)

        var matched: [MetaPreview] = []
        var seenKeys = Set<String>()

        await withTaskGroup(of: MetaPreview?.self) { group in
            for entry in uniqueQueries {
                group.addTask {
                    await self.matchCloudTitleToPoster(title: entry.title, isSeries: entry.isSeries)
                }
            }
            for await item in group {
                if let item, seenKeys.insert(item.stableKey).inserted {
                    matched.append(item)
                }
            }
        }

        cloudLibraryItems = matched.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func parseCloudFilename(_ filename: String) -> (title: String, isSeries: Bool) {
        var base = URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent
        base = base.replacingOccurrences(of: ".", with: " ")
            .replacingOccurrences(of: "_", with: " ")
        let isSeries = base.range(of: #"(?i)\bS\d{1,2}E\d{1,2}\b"#, options: .regularExpression) != nil
        // Trim at year or episode token or common release tags
        if let cut = base.range(of: #"(?i)\b(S\d{1,2}E\d{1,2}|19\d{2}|20\d{2}|2160p|1080p|720p|4K|WEB[- ]?DL|WEBRip|BluRay|HDR|DV|x264|x265|HEVC)\b"#, options: .regularExpression) {
            base = String(base[..<cut.lowerBound])
        }
        let cleaned = base.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–—()[]")))
        return (cleaned, isSeries)
    }

    private nonisolated func matchCloudTitleToPoster(title: String, isSeries: Bool) async -> MetaPreview? {
        guard let encoded = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
        let typePath = isSeries ? "series" : "movie"
        guard let url = URL(string: "https://v3-cinemeta.strem.io/catalog/\(typePath)/top/search=\(encoded).json") else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let metas = json["metas"] as? [[String: Any]],
              let first = metas.first,
              let id = first["id"] as? String,
              let name = first["name"] as? String else {
            return nil
        }
        return MetaPreview(
            id: id,
            type: (first["type"] as? String) ?? typePath,
            name: name,
            poster: first["poster"] as? String,
            background: first["background"] as? String,
            logo: first["logo"] as? String,
            description: first["description"] as? String,
            releaseInfo: first["releaseInfo"] as? String,
            imdbRating: first["imdbRating"] as? String,
            genres: first["genres"] as? [String],
            runtime: first["runtime"] as? String
        )
    }

    // MARK: - Release Calendar / Radar

    func refreshReleaseCalendar() async {
        guard !isLoadingCalendar else { return }
        isLoadingCalendar = true
        defer { isLoadingCalendar = false }

        var seenKeys = Set<String>()
        var seriesPool: [MetaPreview] = []
        for item in (libraryItems + continueWatching.map(\.meta)) where item.type == "series" {
            if seenKeys.insert(item.stableKey).inserted {
                seriesPool.append(item)
            }
            if seriesPool.count >= 15 { break }
        }

        guard !seriesPool.isEmpty else {
            releaseCalendar = []
            return
        }

        let now = Date()
        let windowStart = now.addingTimeInterval(-7 * 86400)
        let windowEnd = now.addingTimeInterval(45 * 86400)

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoBasic = ISO8601DateFormatter()
        let ymdFormatter = DateFormatter()
        ymdFormatter.locale = Locale(identifier: "en_US_POSIX")
        ymdFormatter.dateFormat = "yyyy-MM-dd"

        var entries: [ReleaseCalendarEntry] = []
        for show in seriesPool {
            guard let detail = await fetchDetails(for: show) else { continue }
            for ep in (detail.videos ?? []) {
                guard let rawDate = ep.released, !rawDate.isEmpty else { continue }
                let parsed: Date? = isoFormatter.date(from: rawDate)
                    ?? isoBasic.date(from: rawDate)
                    ?? ymdFormatter.date(from: String(rawDate.prefix(10)))
                guard let airDate = parsed, airDate >= windowStart, airDate <= windowEnd else { continue }
                entries.append(
                    ReleaseCalendarEntry(
                        id: "\(show.stableKey)-\(ep.id)",
                        show: show,
                        season: ep.seasonNumber,
                        episode: ep.episodeNumber,
                        episodeTitle: ep.displayTitle,
                        airDate: airDate,
                        overview: ep.overview
                    )
                )
            }
        }

        releaseCalendar = entries.sorted { $0.airDate < $1.airDate }
    }

}

private final class OfflineDownloadCoordinator: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private struct Callbacks {
        let fileName: String
        let onProgress: (String, Double, Int64) -> Void
        let onFinish: (String, Int64, String?) -> Void
    }

    private var callbacksByTask: [Int: (id: String, cb: Callbacks)] = [:]
    private let lock = NSLock()
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    func start(
        id: String,
        fileName: String,
        request: URLRequest,
        allowsCellular: Bool,
        onProgress: @escaping (String, Double, Int64) -> Void,
        onFinish: @escaping (String, Int64, String?) -> Void
    ) -> URLSessionDownloadTask {
        var req = request
        req.allowsCellularAccess = allowsCellular
        let task = session.downloadTask(with: req)
        lock.lock()
        callbacksByTask[task.taskIdentifier] = (id, Callbacks(fileName: fileName, onProgress: onProgress, onFinish: onFinish))
        lock.unlock()
        task.resume()
        return task
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        lock.lock()
        let entry = callbacksByTask[downloadTask.taskIdentifier]
        lock.unlock()
        guard let entry else { return }
        let prog = totalBytesExpectedToWrite > 0 ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) : 0
        entry.cb.onProgress(entry.id, min(max(prog, 0), 1), totalBytesExpectedToWrite)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        lock.lock()
        let entry = callbacksByTask.removeValue(forKey: downloadTask.taskIdentifier)
        lock.unlock()
        guard let entry else { return }

        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            entry.cb.onFinish(entry.id, 0, "Storage unavailable")
            return
        }
        let dir = docs.appendingPathComponent("NuvioXODownloads", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let dest = dir.appendingPathComponent(entry.cb.fileName)
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.moveItem(at: location, to: dest)
            let attrs = try? FileManager.default.attributesOfItem(atPath: dest.path)
            let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            entry.cb.onFinish(entry.id, size, nil)
        } catch {
            entry.cb.onFinish(entry.id, 0, error.localizedDescription)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        lock.lock()
        let entry = callbacksByTask.removeValue(forKey: task.taskIdentifier)
        lock.unlock()
        guard let entry else { return }
        entry.cb.onFinish(entry.id, 0, error.localizedDescription)
    }
}

enum ShuffleCategory: String, CaseIterable, Identifiable {
    case any = "Any"
    case movie = "Movies"
    case series = "Series"
    case anime = "Anime"

    var id: String { rawValue }
}

struct PlaybackSession: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let subtitle: String?
    let episodeTitle: String?
    let episodeOverview: String?
    let logoURL: URL?
    let url: URL
    let headers: [String: String]
    let fallbackURLs: [URL]
    let qualityBadges: [String]
    let cast: [String]
    let meta: MetaPreview?
    let videoId: String?
    let season: Int?
    let episode: Int?
    var resumePosition: Double
    let nextEpisodeTitle: String?
    let nextEpisodeSubtitle: String?
    let nextEpisodeVideoId: String?
    let nextEpisodeSeason: Int?
    let nextEpisodeNumber: Int?
    let nextEpisodeThumbnailURL: URL?
}
