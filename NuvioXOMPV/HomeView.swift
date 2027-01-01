import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let namespace: Namespace.ID

    @State private var showXperienceSheet: Bool = false
    @State private var showLiveTV: Bool = false
    @State private var upcomingItems: [MetaPreview] = []
    @State private var topTenItems: [MetaPreview] = []
    @State private var directorPicksItems: [MetaPreview] = []
    @State private var favoriteDirectorName: String? = nil
    @State private var becauseYouWatchedItems: [MetaPreview] = []
    @State private var hasLoadedExtraHomeRows: Bool = false
    @State private var showAddons: Bool = false
    @State private var showPlugins: Bool = false
    @State private var showWebSources: Bool = false
    @State private var heroIndex: Int = 0
    @State private var activeHeroYouTubeKey: String?
    @State private var isHeroTrailerMuted: Bool = true
    @State private var heroTrailerTask: Task<Void, Never>?
    @State private var continueWatchingSheetTarget: WatchProgressItem? = nil
    @State private var continueWatchingDetailsTarget: MetaPreview? = nil

    private var activeHeroAdaptiveColor: Color {
        guard store.heroAdaptiveBackground,
              store.heroMode != .off,
              !store.heroItems.isEmpty else {
            return store.amoledEnabled ? .black : store.theme.background
        }
        let items = Array(store.heroItems.prefix(8))
        let safeIdx = min(max(heroIndex, 0), max(items.count - 1, 0))
        let item = items[safeIdx]
        return store.heroDominantColors[item.stableKey] ?? (store.amoledEnabled ? .black : store.theme.background)
    }

    var body: some View {
        ZStack {
            if store.heroAdaptiveBackground && store.heroMode != .off && !store.heroItems.isEmpty {
                let baseBg = store.amoledEnabled ? Color.black : store.theme.background
                LinearGradient(
                    stops: [
                        .init(color: activeHeroAdaptiveColor, location: 0.0),
                        .init(color: activeHeroAdaptiveColor.opacity(0.76), location: 0.38),
                        .init(color: activeHeroAdaptiveColor.opacity(0.42), location: 0.68),
                        .init(color: baseBg.opacity(0.92), location: 0.92),
                        .init(color: baseBg, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.45), value: activeHeroAdaptiveColor)
            } else {
                AuraBackgroundView(
                    theme: store.theme,
                    enabled: store.dynamicBackgroundEnabled,
                    customImageURL: store.customBackgroundImageURL,
                    amoled: store.amoledEnabled
                )
            }

            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 24) {
                    if store.heroMode == .fullBleed && !store.heroItems.isEmpty {
                        heroSection(fullBleed: true)
                    } else if store.heroMode == .card && !store.heroItems.isEmpty {
                        heroSection(fullBleed: false)
                            .padding(.top, 8)
                    }

                    ForEach(store.homeShelfOrder) { shelf in
                        if store.isHomeShelfVisible(shelf) {
                            switch shelf {
                            case .continueWatching:
                                if store.showContinueWatching && !store.continueWatching.isEmpty {
                                    continueWatchingShelf
                                }
                            case .streamingServices:
                                if store.showStreamingHeroCards {
                                    streamingServicesShelf
                                }
                            case .genres:
                                if !store.homeGenres.isEmpty {
                                    genresShelf
                                }
                            case .collections:
                                if !store.homeCollections.isEmpty {
                                    collectionsShelf
                                }
                            case .catalogs:
                                if store.isLoadingHome && store.homeSections.isEmpty {
                                    loadingSkeleton
                                } else if let error = store.homeError, store.homeSections.isEmpty {
                                    emptyState(message: error)
                                } else {
                                    ForEach(store.homeSections) { section in
                                        catalogShelf(section)
                                    }
                                    curatedHomeRows
                                }
                            case .quickTools:
                                quickToolsShelf
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, store.activeSession != nil ? 138 : 96)
            }
            .coordinateSpace(name: "homeScroll")
            .ignoresSafeArea(edges: store.heroMode == .fullBleed && !store.heroItems.isEmpty ? .top : [])
            .xoTrackScrollCollapse()
            .refreshable {
                await Task {
                    await store.loadHomeCatalogs(userInitiated: true)
                }.value
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            guard !hasLoadedExtraHomeRows else { return }
            hasLoadedExtraHomeRows = true
            let cred = store.tmdbEnabled ? store.tmdbAPIKey : ""
            guard !cred.isEmpty else { return }
            let lang = store.tmdbLanguage
            async let trendingTask = MetadataProviderService.shared.fetchTrendingToday(credential: cred, language: lang)
            async let upcomingTask = MetadataProviderService.shared.fetchUpcomingReleases(credential: cred, language: lang)
            let seed = store.continueWatching.first?.meta ?? store.libraryItems.first
            async let recTask: [MetaPreview] = {
                guard let seed else { return [] }
                return await MetadataProviderService.shared.fetchRecommendations(for: seed, credential: cred, language: lang)
            }()
            async let directorTask: (String?, [MetaPreview]) = {
                let candidates = await MetadataProviderService.shared.fetchDiscoverCatalog(
                    mediaType: "movie",
                    minVoteAverage: 7.7,
                    sortBy: "vote_average.desc",
                    maxPages: 1,
                    credential: cred,
                    language: lang
                )
                return (nil, Array(candidates.prefix(18)))
            }()
            let (trend, upc, recs, dirRes) = await (trendingTask, upcomingTask, recTask, directorTask)
            if !trend.isEmpty { topTenItems = Array(trend.prefix(10)) }
            if !upc.isEmpty { upcomingItems = Array(upc.prefix(18)) }
            if !recs.isEmpty { becauseYouWatchedItems = Array(recs.prefix(18)) }
            favoriteDirectorName = dirRes.0
            if !dirRes.1.isEmpty { directorPicksItems = dirRes.1 }
        }
        .navigationDestination(isPresented: $showLiveTV) {
            LiveTVView()
        }
        .navigationDestination(isPresented: $showAddons) {
            AddonsView()
        }
        .navigationDestination(isPresented: $showPlugins) {
            PluginsView()
        }
        .navigationDestination(isPresented: $showWebSources) {
            WebSourcesView()
        }
        .sheet(isPresented: $showXperienceSheet) {
            XperienceConnectSheet()
                .environmentObject(store)
        }
        .navigationDestination(item: $continueWatchingDetailsTarget) { meta in
            DetailsView(preview: meta)
        }
        .sheet(item: $continueWatchingSheetTarget) { cw in
            let streamId = cw.videoId ?? cw.meta.id
            let epLabel = (cw.season != nil && cw.episode != nil) ? " • S\(cw.season!)E\(cw.episode!)" : ""
            let altId: String? = {
                if !streamId.hasPrefix(cw.meta.id) {
                    if let s = cw.season, let e = cw.episode {
                        return "\(cw.meta.id):\(s):\(e)"
                    }
                    return cw.meta.id
                }
                return nil
            }()
            StreamsSheetView(
                title: "\(cw.meta.name)\(epLabel)",
                type: cw.meta.type,
                streamId: streamId,
                alternateStreamId: altId,
                meta: cw.meta,
                season: cw.season,
                episode: cw.episode,
                resumeSeconds: cw.positionSeconds
            )
            .environmentObject(store)
        }
        .onChange(of: heroIndex) { _, _ in
            prefetchHeroColors()
            scheduleHeroTrailer()
        }
        .onChange(of: store.heroItems.count) { _, newCount in
            if newCount > 0 && heroIndex >= newCount {
                heroIndex = 0
            }
            prefetchHeroColors()
            scheduleHeroTrailer()
        }
        .onChange(of: store.heroTrailerAutoplay) { _, _ in
            scheduleHeroTrailer()
        }
        .onChange(of: store.heroEnrichments.count) { _, _ in
            if activeHeroYouTubeKey == nil {
                scheduleHeroTrailer()
            }
        }
        .onAppear {
            prefetchHeroColors()
            scheduleHeroTrailer()
            if store.serviceBackdrops.isEmpty {
                Task { await store.loadStreamingServiceBackdropsIfNeeded() }
            }
            store.prefetchTopStreamingServices()
        }
        .onDisappear {
            heroTrailerTask?.cancel()
            activeHeroYouTubeKey = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("xo.pauseAllTrailers"))) { _ in
            heroTrailerTask?.cancel()
            activeHeroYouTubeKey = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("xo.homeTabBecameActive"))) { _ in
            scheduleHeroTrailer()
        }
        .onChange(of: store.isPlayerPresented) { _, presented in
            if presented {
                heroTrailerTask?.cancel()
                activeHeroYouTubeKey = nil
            } else {
                scheduleHeroTrailer()
            }
        }
    }

    private func prefetchHeroColors() {
        for item in store.heroItems.prefix(8) {
            store.extractDominantColorIfNeeded(for: item)
        }
    }

    private func scheduleHeroTrailer() {
        heroTrailerTask?.cancel()
        activeHeroYouTubeKey = nil
        guard store.heroTrailerAutoplay,
              store.heroMode != .off,
              !store.heroItems.isEmpty else { return }
        let items = Array(store.heroItems.prefix(8))
        guard heroIndex >= 0, heroIndex < items.count else { return }
        let currentItem = items[heroIndex]
        guard let ytKey = store.heroEnrichments[currentItem.stableKey]?.trailerYouTubeKey,
              !ytKey.isEmpty else { return }

        isHeroTrailerMuted = !store.heroTrailerStartWithSound
        let delayNs = UInt64(max(0, store.heroTrailerDelaySeconds)) * 1_000_000_000
        heroTrailerTask = Task {
            if delayNs > 0 {
                try? await Task.sleep(nanoseconds: delayNs)
            }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.45)) {
                    activeHeroYouTubeKey = ytKey
                }
            }
        }
    }

    // MARK: - Quick Tools Strip

    private var quickToolsShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Sources & Tools")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    Button {
                        showLiveTV = true
                    } label: {
                        Label("Live TV", systemImage: "tv")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 99)
                    }
                    .buttonStyle(.plain)

                    Button {
                        showWebSources = true
                    } label: {
                        Label("Web Sources", systemImage: "globe")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 99)
                    }
                    .buttonStyle(.plain)

                    Button {
                        showXperienceSheet = true
                    } label: {
                        Label(store.isXperienceConnected ? "Xperience" : "Connect Xperience", systemImage: "sparkles.tv")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(store.isXperienceConnected ? store.theme.accent : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 99)
                    }
                    .buttonStyle(.plain)

                    Button {
                        showAddons = true
                    } label: {
                        Label("Addons", systemImage: "puzzlepiece.extension.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 99)
                    }
                    .buttonStyle(.plain)

                    Button {
                        showPlugins = true
                    } label: {
                        Label("Plugins", systemImage: "shippingbox.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 99)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - NuvioEnhanced Full-Bleed / Card Hero

    private func heroSection(fullBleed: Bool) -> some View {
        let items = Array(store.heroItems.prefix(8))
        let hasAnyPortraitHero = items.contains { store.heroEnrichments[$0.stableKey]?.textlessPosterURL != nil }
        let heroHeight: CGFloat = fullBleed ? (hasAnyPortraitHero ? 530 : 450) : (hasAnyPortraitHero ? 380 : 350)

        return GeometryReader { geo in
            let minY = geo.frame(in: .named("homeScroll")).minY
            let pullStretch = fullBleed && minY > 0 ? minY : 0
            let stretchedHeight = heroHeight + pullStretch

            ZStack(alignment: .bottom) {
                TabView(selection: $heroIndex) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                        NavigationLink {
                            DetailsView(preview: item)
                                .xoZoomTransition(id: "hero-\(item.stableKey)", namespace: namespace)
                        } label: {
                            heroCardContent(
                                item: item,
                                idx: idx,
                                fullBleed: fullBleed,
                                baseHeight: heroHeight,
                                stretchedHeight: stretchedHeight,
                                width: geo.size.width,
                                pullStretch: pullStretch
                            )
                            .xoMatchedSource(id: "hero-\(item.stableKey)", namespace: namespace)
                        }
                        .buttonStyle(.plain)
                        .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: stretchedHeight)
                .padding(.horizontal, fullBleed ? 0 : 16)

                if items.count > 1 {
                    HStack(spacing: 7) {
                        ForEach(0..<items.count, id: \.self) { idx in
                            Capsule()
                                .fill(idx == heroIndex ? Color.white : Color.white.opacity(0.38))
                                .frame(width: idx == heroIndex ? 22 : 6, height: 6)
                                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: heroIndex)
                                .onTapGesture {
                                    withAnimation { heroIndex = idx }
                                }
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
            .frame(width: geo.size.width, height: heroHeight, alignment: .bottom)
        }
        .frame(height: heroHeight)
    }

    private func heroCardContent(item: MetaPreview, idx: Int, fullBleed: Bool, baseHeight: CGFloat, stretchedHeight: CGFloat, width: CGFloat, pullStretch: CGFloat) -> some View {
        let enrichment = store.heroEnrichments[item.stableKey]
        let textlessPosterURL = enrichment?.textlessPosterURL.flatMap { URL(string: $0) }
        let isPortraitHero = (textlessPosterURL != nil)
        let imageURL = textlessPosterURL ?? item.backgroundURL ?? item.posterURL
        let logoURLString: String? = enrichment?.logoURL
            ?? item.logo
            ?? (item.id.hasPrefix("tt") ? "https://images.metahub.space/logo/medium/\(item.id)/img" : nil)
        let genres = (enrichment?.genres?.isEmpty == false ? enrichment?.genres : item.genres) ?? []
        let primaryGenre = genres.first
        let runtime = enrichment?.runtime ?? item.runtime
        let year = item.yearString
        let cert = enrichment?.certification
        let status = enrichment?.status
        let lang = enrichment?.originalLanguage ?? "EN"
        let desc = (enrichment?.description?.isEmpty == false ? enrichment?.description : item.description)

        let containerWidth = fullBleed ? width : max(width - 32, 200)

        return ZStack(alignment: .bottom) {
            ZStack {
                SmartHeroImageView(
                    url: imageURL,
                    width: containerWidth,
                    height: stretchedHeight,
                    isPortraitHero: isPortraitHero
                ) {
                    Rectangle().fill(store.theme.elevated)
                }
                .xoSpotlightDrift(enabled: store.spotlightKenBurnsEnabled && idx == heroIndex && activeHeroYouTubeKey == nil)

                if idx == heroIndex, let ytKey = activeHeroYouTubeKey {
                    YouTubeAutoplayEmbedView(videoKey: ytKey, isMuted: isHeroTrailerMuted)
                        .transition(.opacity)
                }
            }
            .frame(width: containerWidth, height: stretchedHeight, alignment: isPortraitHero ? .top : .center)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: fullBleed ? 0.42 : 0.52),
                        .init(color: .black.opacity(0.58), location: fullBleed ? 0.66 : 0.74),
                        .init(color: .black.opacity(0.18), location: fullBleed ? 0.86 : 0.90),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.32), location: 0.0),
                    .init(color: .clear, location: 0.18),
                    .init(color: .clear, location: 0.48),
                    .init(color: Color.black.opacity(0.38), location: 0.78),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            if idx == heroIndex, activeHeroYouTubeKey != nil {
                VStack {
                    HStack {
                        Spacer()
                        Button {
                            isHeroTrailerMuted.toggle()
                        } label: {
                            Image(systemName: isHeroTrailerMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(9)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .padding(.trailing, 16)
                        .padding(.top, fullBleed ? 54 : 16)
                    }
                    Spacer()
                }
            }

            VStack(spacing: 10) {
                if let logoURLString, let logoURL = URL(string: logoURLString) {
                    CachedAsyncImage(url: logoURL) { img in
                        img
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 280, maxHeight: 80)
                            .shadow(color: .black.opacity(0.65), radius: 10, y: 4)
                    } placeholder: {
                        Text(item.name.uppercased())
                            .font(.system(size: fullBleed ? 30 : 22, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                } else {
                    Text(item.name.uppercased())
                        .font(.system(size: fullBleed ? 30 : 22, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                // Type • Genre • Runtime • Year
                let metaParts = [
                    item.type == "series" ? "Series" : item.type.capitalized,
                    primaryGenre,
                    runtime,
                    year
                ].compactMap { $0 }.filter { !$0.isEmpty }

                if !metaParts.isEmpty {
                    Text(metaParts.joined(separator: "  •  "))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                }

                // PG-13 | RELEASED • IMDb 6.3 • EN
                HStack(spacing: 8) {
                    if cert != nil || status != nil {
                        let statusText = [cert, status].compactMap { $0 }.joined(separator: "  |  ")
                        Text(statusText)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(.white.opacity(0.45), lineWidth: 1)
                            )
                    }

                    if let rating = item.imdbRating, !rating.isEmpty {
                        if cert != nil || status != nil {
                            Text("•").foregroundStyle(.white.opacity(0.6))
                        }
                        HStack(spacing: 5) {
                            Text("IMDb")
                                .font(.caption2.weight(.black))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color(hex: 0xF5C518), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                            Text(rating)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color(hex: 0xF5C518))
                        }
                    }

                    Text("•").foregroundStyle(.white.opacity(0.6))
                    Text(lang)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.9))
                }

                if let desc, !desc.isEmpty {
                    Text(desc)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.78))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 12)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 34)
        }
        .clipShape(RoundedRectangle(cornerRadius: fullBleed ? 0 : 22, style: .continuous))
        .overlay {
            if !fullBleed {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.8)
            }
        }
    }

    // MARK: - Streaming Service Hero Cards (Dark Matte Official Logos)

    private var streamingServicesShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Streaming", subtitle: nil, showViewAll: false)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(store.streamingServices) { service in
                        NavigationLink {
                            StreamingServiceDetailView(service: service, namespace: namespace)
                                .xoZoomTransition(id: "service-\(service.id)", namespace: namespace)
                        } label: {
                            StreamingServiceHeroCardView(
                                service: service,
                                backdropURLs: store.serviceBackdrops[service.id] ?? [],
                                glassEnabled: store.glassUIEnabled,
                                glassStyle: store.glassStyle
                            )
                            .xoMatchedSource(id: "service-\(service.id)", namespace: namespace)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Genres Shelf (Fanned Poster Covers)

    private var genresShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Genres", subtitle: nil, showViewAll: false)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(store.homeGenres) { genre in
                        NavigationLink {
                            GenreDetailView(genre: genre, namespace: namespace)
                        } label: {
                            GenreCoverCardView(genre: genre, accent: store.theme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Collections Shelf

    private var collectionsShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Collections", subtitle: nil, showViewAll: false)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(store.homeCollections) { collection in
                        NavigationLink {
                            CollectionDetailView(collection: collection, namespace: namespace)
                        } label: {
                            CollectionCoverCardView(collection: collection)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Continue Watching

    private var continueWatchingShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Continue Watching", subtitle: nil, showViewAll: false)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(store.continueWatching) { item in
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            continueWatchingSheetTarget = item
                        } label: {
                            ContinueWatchingBackdropCard(item: item)
                        }
                        .buttonStyle(.plain)
                        .contentShape(Rectangle())
                        .contextMenu {
                            Button {
                                continueWatchingSheetTarget = item
                            } label: {
                                Label("Resume / Switch Source", systemImage: "play.circle.fill")
                            }
                            Button {
                                if !store.isWatched(item.meta) {
                                    store.toggleWatched(item.meta)
                                }
                                store.removeProgress(item)
                            } label: {
                                Label("Mark Watched", systemImage: "checkmark.circle")
                            }
                            Button {
                                continueWatchingDetailsTarget = item.meta
                            } label: {
                                Label("View Details", systemImage: "info.circle")
                            }
                            Button(role: .destructive) {
                                store.removeProgress(item)
                            } label: {
                                Label("Remove from Continue Watching", systemImage: "trash")
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Catalog Shelves

    private func catalogShelf(_ section: HomeCatalogSection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NavigationLink {
                CatalogGridView(section: section, namespace: namespace)
            } label: {
                sectionHeader(title: section.title, subtitle: store.showCatalogSourceLabels ? section.addonName : nil, showViewAll: true)
            }
            .buttonStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(section.items.prefix(20)) { item in
                        NavigationLink {
                            DetailsView(preview: item)
                                .xoZoomTransition(id: "\(section.id)-\(item.stableKey)", namespace: namespace)
                        } label: {
                            PosterCardView(
                                item: item,
                                width: CGFloat(store.posterCardWidth),
                                isWatched: store.isWatched(item),
                                dimIfWatched: store.dimWatchedOnHome
                            )
                            .xoMatchedSource(id: "\(section.id)-\(item.stableKey)", namespace: namespace)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    @ViewBuilder
    private var curatedHomeRows: some View {
        if store.smartHomeEnabled {
            let weights = store.smartHomePersonalizeEnabled ? store.smartHomeGenreWeights() : [:]
            let pool: [MetaPreview] = {
                var seen = Set<String>()
                var result: [MetaPreview] = []
                for item in store.homeSections.flatMap(\.items) {
                    guard !store.isTitleHiddenOnHome(item) else { continue }
                    if store.smartHomeUseRatingsFavorites && store.titleFeedback(for: item) < 0 { continue }
                    if seen.insert(item.stableKey).inserted {
                        result.append(item)
                    }
                }
                if store.smartHomePersonalizeEnabled && !weights.isEmpty {
                    return result.sorted { store.smartHomeScore(for: $0, weights: weights) > store.smartHomeScore(for: $1, weights: weights) }
                }
                return result
            }()

            let acclaimed = Array(pool.filter { (Double($0.imdbRating ?? "") ?? 0) >= 7.5 }.sorted { (Double($0.imdbRating ?? "") ?? 0) > (Double($1.imdbRating ?? "") ?? 0) }.prefix(20))
            let recent = Array(pool.sorted { (Int(($0.releaseInfo ?? "").prefix(4)) ?? 0) > (Int(($1.releaseInfo ?? "").prefix(4)) ?? 0) }.prefix(20))
            let gems = Array(pool.filter {
                let r = Double($0.imdbRating ?? "") ?? 0
                return r >= 7.0 && r < 8.6
            }.reversed().prefix(20))
            let tod = store.timeOfDayShelfConfig(from: pool)

            // Top 10 Today (numbered posters)
            if !store.isHomeRowHidden("curated-top10") {
                let top10 = (topTenItems.isEmpty ? Array(pool.prefix(10)) : Array(topTenItems.filter { !store.isTitleHiddenOnHome($0) }.prefix(10)))
                if !top10.isEmpty {
                    topTenShelf(items: top10)
                }
            }

            // Build rankable Smart Home shelves
            let dynamicShelves: [(id: String, title: String, items: [MetaPreview], badge: String?)] = {
                var list: [(id: String, title: String, items: [MetaPreview], badge: String?)] = []
                if !tod.items.isEmpty {
                    list.append(("curated-timeofday", tod.title, tod.items, nil))
                }
                if !acclaimed.isEmpty {
                    list.append(("curated-acclaimed", "Critically Acclaimed", acclaimed, nil))
                }
                if !recent.isEmpty {
                    list.append(("curated-recent", "Recent Releases", recent, nil))
                }
                if !gems.isEmpty {
                    list.append(("curated-gems", "Hidden Gems", gems, nil))
                }
                if store.smartHomeUseHistory {
                    let newEpSeries = Array((store.continueWatching.map(\.meta) + store.libraryItems)
                        .filter { $0.type == "series" && !store.isTitleHiddenOnHome($0) }
                        .reduce(into: [MetaPreview]()) { acc, item in
                            if !acc.contains(where: { $0.stableKey == item.stableKey }) { acc.append(item) }
                        }
                        .prefix(15))
                    if !newEpSeries.isEmpty {
                        list.append(("curated-newep", "New Episodes For You", newEpSeries, "NEW EP"))
                    }
                    if let seed = store.continueWatching.first?.meta ?? store.libraryItems.first {
                        let matches: [MetaPreview] = {
                            if !becauseYouWatchedItems.isEmpty {
                                return becauseYouWatchedItems.filter { !store.isTitleHiddenOnHome($0) }
                            }
                            let gs = Set((seed.genres ?? []).map { $0.lowercased() })
                            return Array(pool.filter { cand in
                                guard cand.stableKey != seed.stableKey else { return false }
                                if gs.isEmpty { return cand.type == seed.type }
                                return (cand.genres ?? []).contains { gs.contains($0.lowercased()) }
                            }.prefix(18))
                        }()
                        if !matches.isEmpty {
                            list.append(("curated-because", "Because You Watched \(seed.name)", matches, nil))
                        }
                    }
                    if !directorPicksItems.isEmpty {
                        let dirTitle = favoriteDirectorName.map { "More From \($0)" } ?? "More From Your Favorite Directors"
                        list.append(("curated-directors", dirTitle, directorPicksItems.filter { !store.isTitleHiddenOnHome($0) }, nil))
                    }
                }
                if store.smartHomeSeasonalEnabled {
                    let seasonal = seasonalPickConfig(from: pool)
                    if !seasonal.items.isEmpty {
                        list.append(("curated-seasonal", seasonal.title, seasonal.items, nil))
                    }
                }
                if store.smartHomeShowUpcoming && !upcomingItems.isEmpty {
                    list.append(("curated-upcoming", "Coming Soon", upcomingItems.filter { !store.isTitleHiddenOnHome($0) }, "SOON"))
                }

                let visible = list.filter { !store.isHomeRowHidden($0.id) && !$0.items.isEmpty }
                if store.smartHomePersonalizeEnabled && !weights.isEmpty {
                    return visible.sorted { lhs, rhs in
                        let lAvg = lhs.items.prefix(8).map { store.smartHomeScore(for: $0, weights: weights) }.reduce(0, +) / Double(max(1, min(8, lhs.items.count)))
                        let rAvg = rhs.items.prefix(8).map { store.smartHomeScore(for: $0, weights: weights) }.reduce(0, +) / Double(max(1, min(8, rhs.items.count)))
                        return lAvg > rAvg
                    }
                }
                return visible
            }()

            ForEach(dynamicShelves, id: \.id) { shelf in
                curatedShelf(title: shelf.title, idPrefix: shelf.id, items: shelf.items, badge: shelf.badge)
                    .contextMenu {
                        Button(role: .destructive) {
                            store.hideHomeRow(shelf.id)
                        } label: {
                            Label("Hide This Row", systemImage: "eye.slash")
                        }
                    }
            }
        }
    }

    private func seasonalPickConfig(from pool: [MetaPreview]) -> (title: String, items: [MetaPreview]) {
        let month = Calendar.current.component(.month, from: Date())
        let (title, keywords): (String, [String]) = {
            switch month {
            case 12, 1:
                return ("Winter & Holiday Picks", ["family", "fantasy", "animation", "comedy", "adventure"])
            case 10:
                return ("Halloween & Chills", ["horror", "thriller", "mystery"])
            case 6, 7, 8:
                return ("Summer Blockbusters", ["action", "adventure", "sci-fi"])
            case 2:
                return ("Cozy Romance Picks", ["romance", "drama", "comedy"])
            default:
                return ("Seasonal Spotlight", ["drama", "adventure", "mystery"])
            }
        }()
        let filtered = pool.filter { item in
            let gs = (item.genres ?? []).map { $0.lowercased() }
            return keywords.contains { kw in gs.contains { $0.contains(kw) } }
        }
        return (title, Array((filtered.isEmpty ? pool : filtered).prefix(18)))
    }

    private func topTenShelf(items: [MetaPreview]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Top 10 Today", subtitle: nil, showViewAll: false)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                        NavigationLink {
                            DetailsView(preview: item)
                                .xoZoomTransition(id: "top10-\(item.stableKey)", namespace: namespace)
                        } label: {
                            HStack(alignment: .bottom, spacing: -14) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 64, weight: .black, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.14))
                                    .overlay(
                                        Text("\(idx + 1)")
                                            .font(.system(size: 64, weight: .black, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.32))
                                            .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom))
                                    )
                                    .zIndex(0)

                                PosterCardView(
                                    item: item,
                                    width: CGFloat(store.posterCardWidth),
                                    isWatched: store.isWatched(item),
                                    dimIfWatched: store.dimWatchedOnHome
                                )
                                .xoMatchedSource(id: "top10-\(item.stableKey)", namespace: namespace)
                                .zIndex(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func curatedShelf(title: String, idPrefix: String, items: [MetaPreview], badge: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: title, subtitle: nil, showViewAll: false)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink {
                            DetailsView(preview: item)
                                .xoZoomTransition(id: "\(idPrefix)-\(item.stableKey)", namespace: namespace)
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                PosterCardView(
                                    item: item,
                                    width: CGFloat(store.posterCardWidth),
                                    isWatched: store.isWatched(item),
                                    dimIfWatched: store.dimWatchedOnHome
                                )
                                .xoMatchedSource(id: "\(idPrefix)-\(item.stableKey)", namespace: namespace)

                                if let badge {
                                    Text(badge)
                                        .font(.system(size: 8.5, weight: .black))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(store.theme.accent, in: Capsule())
                                        .padding(6)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func sectionHeader(title: String, subtitle: String?, showViewAll: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Spacer()

                if showViewAll {
                    HStack(spacing: 4) {
                        Text("See All")
                            .font(.caption.weight(.semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.08), in: Capsule())
                    .overlay(
                        Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6)
                    )
                } else if let subtitle {
                    Text(subtitle)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if store.accentUnderlineEnabled {
                Capsule()
                    .fill(store.theme.gradient)
                    .frame(width: 44, height: 3)
            }
        }
        .padding(.horizontal, 16)
    }

    private var loadingSkeleton: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 10)
                    .fill(store.theme.elevated)
                    .frame(width: 180, height: 18)
                    .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(0..<5, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 12)
                                .fill(store.theme.elevated)
                                .frame(width: CGFloat(store.posterCardWidth), height: 180)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }

    private func emptyState(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles.tv")
                .font(.largeTitle)
                .foregroundStyle(store.theme.accent)
            Text("Nothing on Home Yet")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
    }
}

// MARK: - Seamless Multi-Backdrop Collage

struct SeamlessServiceCollageView: View {
    let urls: [String]
    let primaryHex: UInt32

    var body: some View {
        GeometryReader { geo in
            let active = Array(urls.prefix(3))
            ZStack {
                LinearGradient(
                    colors: [
                        Color(hex: primaryHex).opacity(0.55),
                        Color(hex: primaryHex).opacity(0.22),
                        Color(hex: 0x090B11)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if active.count == 1, let u = URL(string: active[0]) {
                    CachedAsyncImage(url: u) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        Color.clear
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                } else if active.count >= 2 {
                    HStack(spacing: -26) {
                        ForEach(Array(active.enumerated()), id: \.offset) { idx, raw in
                            if let u = URL(string: raw) {
                                CachedAsyncImage(url: u) { img in
                                    img.resizable().scaledToFill()
                                } placeholder: {
                                    Color.clear
                                }
                                .frame(
                                    width: (geo.size.width + CGFloat(active.count - 1) * 26) / CGFloat(active.count),
                                    height: geo.size.height
                                )
                                .clipped()
                                .mask(
                                    LinearGradient(
                                        stops: [
                                            .init(color: idx == 0 ? .black : .clear, location: 0.0),
                                            .init(color: .black, location: idx == 0 ? 0.0 : 0.22),
                                            .init(color: .black, location: idx == active.count - 1 ? 1.0 : 0.78),
                                            .init(color: idx == active.count - 1 ? .black : .clear, location: 1.0)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            }
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }

                // Cohesive brand tint + readability vignette
                LinearGradient(
                    colors: [
                        Color(hex: primaryHex).opacity(0.46),
                        Color.black.opacity(0.42),
                        Color.black.opacity(0.62)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }
}

struct StreamingServiceLogoMark: View {
    let service: StreamingServiceCard
    var maxWidth: CGFloat = 118
    var maxHeight: CGFloat = 42

    var body: some View {
        CachedAsyncImage(url: URL(string: service.logoURL)) { image in
            if service.invertLogoOnDark {
                image
                    .resizable()
                    .scaledToFit()
                    .colorInvert()
                    .frame(maxWidth: maxWidth, maxHeight: maxHeight)
                    .shadow(color: .black.opacity(0.55), radius: 8, y: 2)
            } else {
                image
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: maxWidth, maxHeight: maxHeight)
                    .shadow(color: .black.opacity(0.55), radius: 8, y: 2)
            }
        } placeholder: {
            nativeFallbackLogo
        }
    }

    @ViewBuilder
    private var nativeFallbackLogo: some View {
        if service.id == "apple_tv" {
            HStack(spacing: 4) {
                Image(systemName: "apple.logo")
                    .font(.system(size: maxHeight * 0.56, weight: .bold))
                Text("tv+")
                    .font(.system(size: maxHeight * 0.58, weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.55), radius: 8, y: 2)
        } else {
            Text(service.name)
                .font(.system(size: maxHeight * 0.48, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.55), radius: 8, y: 2)
        }
    }
}

// MARK: - Streaming Service Hero Card (Seamless Popular Collage + Official Logo)

struct StreamingServiceHeroCardView: View {
    let service: StreamingServiceCard
    var backdropURLs: [String] = []
    let glassEnabled: Bool
    var glassStyle: GlassUIStyle = .balanced

    var body: some View {
        ZStack {
            SeamlessServiceCollageView(urls: backdropURLs, primaryHex: service.primaryHex)

            RadialGradient(
                colors: [Color(hex: service.primaryHex).opacity(0.32), .clear],
                center: .topTrailing,
                startRadius: 6,
                endRadius: 130
            )

            StreamingServiceLogoMark(service: service, maxWidth: 122, maxHeight: 42)
                .padding(.horizontal, 18)
        }
        .frame(width: 186, height: 104)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.30), Color(hex: service.primaryHex).opacity(0.40), .white.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
    }
}

// MARK: - Fanned Genre Cover Card

struct GenreCoverCardView: View {
    let genre: GenreCard
    let accent: Color

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [Color(hex: 0x16181E), Color(hex: 0x0B0C10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Fanned stacked poster covers on the right
            HStack(spacing: -20) {
                Spacer(minLength: 42)
                ForEach(Array(genre.posterURLs.prefix(4).enumerated()), id: \.offset) { idx, raw in
                    CachedAsyncImage(url: URL(string: raw)) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        Color(hex: genre.accentHex).opacity(0.28)
                    }
                    .frame(width: 48, height: 74)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(.white.opacity(0.18), lineWidth: 0.6)
                    )
                    .shadow(color: .black.opacity(0.55), radius: 5, x: -3, y: 2)
                    .rotationEffect(.degrees(Double(idx - 1) * 2.5))
                }
            }
            .padding(.trailing, 10)
            .padding(.bottom, 10)

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )

            Text(genre.name.uppercased())
                .font(.caption.weight(.heavy))
                .tracking(0.6)
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
        }
        .frame(width: 186, height: 106)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.11), lineWidth: 0.85)
        )
    }
}

// MARK: - Collection Cover Card

struct CollectionCoverCardView: View {
    let collection: CollectionCard

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let raw = collection.backdropURL ?? collection.posterURL, let url = URL(string: raw) {
                CachedAsyncImage(url: url) { img in
                    img.resizable().scaledToFill()
                } placeholder: {
                    LinearGradient(
                        colors: [Color(hex: collection.accentHex).opacity(0.45), Color(hex: 0x0C0D12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            } else {
                LinearGradient(
                    colors: [Color(hex: collection.accentHex).opacity(0.45), Color(hex: 0x0C0D12)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.75), Color.black.opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(collection.name.uppercased())
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(collection.subtitle)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
            }
            .padding(11)
        }
        .frame(width: 186, height: 106)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.85)
        )
    }
}

// MARK: - Streaming Service Detail View

struct StreamingServiceDetailView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let service: StreamingServiceCard
    let namespace: Namespace.ID

    @State private var sections: [HomeCatalogSection] = []
    @State private var isLoading: Bool = true
    @State private var showXperienceSheet: Bool = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    bannerHeader

                    if isLoading {
                        XOShimmerPosterGrid(count: 12, minWidth: 104)
                            .padding(.top, 12)
                    } else if sections.isEmpty {
                        emptyCatalogPrompt
                    } else {
                        ForEach(sections) { section in
                            VStack(alignment: .leading, spacing: 12) {
                                NavigationLink {
                                    CatalogGridView(section: section, namespace: namespace)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(section.title)
                                                .font(.title3.bold())
                                                .foregroundStyle(.white)
                                            HStack(spacing: 6) {
                                                if store.showCatalogSourceLabels {
                                                    Text(section.addonName)
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                }
                                                Text("\(section.items.count) titles")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.white.opacity(0.68))
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 2)
                                                    .background(Color.white.opacity(0.10), in: Capsule())
                                            }
                                        }
                                        Spacer()
                                        HStack(spacing: 4) {
                                            Text("View All")
                                                .font(.caption.weight(.medium))
                                            Image(systemName: "chevron.right")
                                                .font(.caption2)
                                        }
                                        .foregroundStyle(.white.opacity(0.65))
                                    }
                                    .padding(.horizontal, 16)
                                }
                                .buttonStyle(.plain)

                                LazyVGrid(columns: columns, spacing: 14) {
                                    ForEach(section.items) { item in
                                        NavigationLink {
                                            DetailsView(preview: item)
                                                .xoZoomTransition(id: "svc-\(section.id)-\(item.stableKey)", namespace: namespace)
                                        } label: {
                                            PosterCardView(
                                                item: item,
                                                width: 104,
                                                isWatched: store.isWatched(item),
                                                dimIfWatched: store.dimWatchedOnHome
                                            )
                                            .xoMatchedSource(id: "svc-\(section.id)-\(item.stableKey)", namespace: namespace)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 96)
            }
            .coordinateSpace(name: "svcScroll")
            .ignoresSafeArea(edges: .top)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .xoHideTabBar()
        .task {
            if sections.isEmpty {
                isLoading = true
            }
            let loaded = await store.fetchCatalogs(for: service)
            withAnimation(.easeOut(duration: 0.22)) {
                sections = loaded
                isLoading = false
            }
        }
        .sheet(isPresented: $showXperienceSheet) {
            XperienceConnectSheet()
                .environmentObject(store)
        }
    }

    private var bannerBackdropURLs: [String] {
        var urls = sections.flatMap(\.items).compactMap { $0.background ?? $0.poster }
        if urls.isEmpty {
            urls = store.serviceBackdrops[service.id] ?? []
        }
        return Array(NSOrderedSet(array: urls).array.compactMap { $0 as? String }.prefix(4))
    }

    private var bannerHeader: some View {
        let baseHeight: CGFloat = 280
        return GeometryReader { geo in
            let minY = geo.frame(in: .named("svcScroll")).minY
            let pullStretch = minY > 0 ? minY : 0
            let stretchedHeight = baseHeight + pullStretch
            let zoomScale = pullStretch > 0 ? stretchedHeight / baseHeight : 1.0

            ZStack(alignment: .bottomLeading) {
                SeamlessServiceCollageView(urls: bannerBackdropURLs, primaryHex: service.primaryHex)
                    .frame(width: geo.size.width, height: stretchedHeight, alignment: .center)
                    .scaleEffect(zoomScale, anchor: .center)
                    .clipped()
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0.0),
                                .init(color: .black, location: 0.40),
                                .init(color: .black.opacity(0.62), location: 0.66),
                                .init(color: .black.opacity(0.20), location: 0.86),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.30), location: 0.0),
                        .init(color: .clear, location: 0.28),
                        .init(color: .black.opacity(0.18), location: 0.60),
                        .init(color: .black.opacity(0.12), location: 0.80),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 8) {
                    StreamingServiceLogoMark(service: service, maxWidth: 170, maxHeight: 50)

                    Text(service.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.84))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .frame(width: geo.size.width, height: stretchedHeight, alignment: .bottomLeading)
            .offset(y: -pullStretch)
        }
        .frame(height: baseHeight)
    }

    private var emptyCatalogPrompt: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles.tv")
                .font(.system(size: 40))
                .foregroundStyle(store.theme.accent)
            Text("No \(service.name) Catalogs Connected")
                .font(.headline)
            Text("Connect your Xperience profile or enable TMDB in Settings to populate \(service.name) rows here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Button {
                showXperienceSheet = true
            } label: {
                Label("Connect Xperience", systemImage: "link.badge.plus")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(store.theme.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}

// MARK: - Genre Detail View

struct GenreDetailView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let genre: GenreCard
    let namespace: Namespace.ID

    @State private var sections: [HomeCatalogSection] = []
    @State private var isLoading: Bool = true
    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    private var headerBackdropURL: URL? {
        // Wait for verified genre sections so we never flash an unrelated poster while loading.
        guard !isLoading else { return nil }
        for sec in sections {
            if let bg = sec.items.first(where: { ($0.background ?? "").hasPrefix("http") })?.background,
               let u = URL(string: bg) {
                return u
            }
        }
        for sec in sections {
            if let poster = sec.items.first(where: { ($0.poster ?? "").hasPrefix("http") })?.poster,
               let u = URL(string: poster) {
                return u
            }
        }
        return nil
    }

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            RadialGradient(
                colors: [Color(hex: genre.accentHex).opacity(0.24), .clear],
                center: .top,
                startRadius: 20,
                endRadius: 440
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    genreElasticHeader

                    if isLoading {
                        XOShimmerPosterGrid(count: 12, minWidth: 104)
                            .padding(.top, 12)
                    } else {
                        ForEach(sections) { section in
                            VStack(alignment: .leading, spacing: 12) {
                                NavigationLink {
                                    CatalogGridView(section: section, namespace: namespace)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(section.title)
                                                .font(.title3.bold())
                                                .foregroundStyle(.white)
                                            HStack(spacing: 6) {
                                                if store.showCatalogSourceLabels {
                                                    Text(section.addonName)
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                }
                                                Text("\(section.items.count) titles")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.white.opacity(0.68))
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 2)
                                                    .background(Color.white.opacity(0.10), in: Capsule())
                                            }
                                        }
                                        Spacer()
                                        HStack(spacing: 4) {
                                            Text("View All")
                                                .font(.caption.weight(.medium))
                                            Image(systemName: "chevron.right")
                                                .font(.caption2)
                                        }
                                        .foregroundStyle(.white.opacity(0.65))
                                    }
                                    .padding(.horizontal, 16)
                                }
                                .buttonStyle(.plain)

                                LazyVGrid(columns: columns, spacing: 14) {
                                    ForEach(section.items) { item in
                                        NavigationLink {
                                            DetailsView(preview: item)
                                                .xoZoomTransition(id: "genre-\(section.id)-\(item.stableKey)", namespace: namespace)
                                        } label: {
                                            PosterCardView(
                                                item: item,
                                                width: 104,
                                                isWatched: store.isWatched(item),
                                                dimIfWatched: store.dimWatchedOnHome
                                            )
                                            .xoMatchedSource(id: "genre-\(section.id)-\(item.stableKey)", namespace: namespace)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                }
                .padding(.bottom, 96)
            }
            .coordinateSpace(name: "genreScroll")
            .ignoresSafeArea(edges: .top)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .xoHideTabBar()
        .task {
            isLoading = true
            let loaded = await store.fetchCatalogs(for: genre)
            withAnimation(.easeInOut(duration: 0.30)) {
                sections = loaded
                isLoading = false
            }
        }
    }

    private var genreElasticHeader: some View {
        let baseHeight: CGFloat = 340
        return GeometryReader { geo in
            let minY = geo.frame(in: .named("genreScroll")).minY
            let pullStretch = minY > 0 ? minY : 0
            let stretchedHeight = baseHeight + pullStretch
            let zoomScale = pullStretch > 0 ? stretchedHeight / baseHeight : 1.0

            ZStack(alignment: .bottomLeading) {
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: genre.accentHex).opacity(0.62), store.theme.elevated],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if let url = headerBackdropURL {
                        CachedAsyncImage(url: url) { img in
                            img.resizable()
                                .scaledToFill()
                                .transition(.opacity)
                        } placeholder: {
                            Color.clear
                        }
                        .id(url.absoluteString)
                    }
                }
                .frame(width: geo.size.width, height: stretchedHeight, alignment: .center)
                .scaleEffect(zoomScale, anchor: .center)
                .clipped()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.0),
                            .init(color: .black, location: 0.42),
                            .init(color: .black.opacity(0.62), location: 0.68),
                            .init(color: .black.opacity(0.20), location: 0.86),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.30), location: 0.0),
                        .init(color: .clear, location: 0.28),
                        .init(color: .black.opacity(0.18), location: 0.60),
                        .init(color: .black.opacity(0.12), location: 0.80),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 4) {
                    Text(genre.name)
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Text("Movies & Series")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.80))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
            }
            .frame(width: geo.size.width, height: stretchedHeight, alignment: .bottomLeading)
            .offset(y: -pullStretch)
        }
        .frame(height: baseHeight)
    }
}

// MARK: - Collection Detail View

struct CollectionDetailView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let collection: CollectionCard
    let namespace: Namespace.ID

    @State private var parts: [MetaPreview] = []
    @State private var backdropURL: String?
    @State private var collectionBio: String?
    @State private var isLoading: Bool = true
    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    collectionElasticHeader

                    let activeBio = (collectionBio?.isEmpty == false ? collectionBio : nil) ?? (collection.bio.isEmpty ? nil : collection.bio)
                    if let activeBio {
                        Text(activeBio)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.82))
                            .padding(.horizontal, 16)
                    }

                    if isLoading {
                        ProgressView("Loading collection…")
                            .tint(store.theme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)
                    } else {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(parts) { item in
                                NavigationLink {
                                    DetailsView(preview: item)
                                        .xoZoomTransition(id: "col-\(item.stableKey)", namespace: namespace)
                                } label: {
                                    PosterCardView(
                                        item: item,
                                        width: 104,
                                        isWatched: store.isWatched(item),
                                        dimIfWatched: store.dimWatchedOnHome
                                    )
                                    .xoMatchedSource(id: "col-\(item.stableKey)", namespace: namespace)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 96)
            }
            .coordinateSpace(name: "collectionScroll")
            .ignoresSafeArea(edges: .top)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .xoHideTabBar()
        .task {
            isLoading = true
            if let res = await store.fetchCollectionItems(collectionId: collection.id) {
                backdropURL = res.backdropURL
                parts = res.parts
            }
            isLoading = false
        }
    }

    private var collectionElasticHeader: some View {
        let baseHeight: CGFloat = 290
        return GeometryReader { geo in
            let minY = geo.frame(in: .named("collectionScroll")).minY
            let pullStretch = minY > 0 ? minY : 0
            let stretchedHeight = baseHeight + pullStretch
            let zoomScale = pullStretch > 0 ? stretchedHeight / baseHeight : 1.0

            ZStack(alignment: .bottomLeading) {
                ZStack {
                    Color(hex: collection.accentHex).opacity(0.32)
                    if let raw = backdropURL ?? collection.backdropURL, let url = URL(string: raw) {
                        CachedAsyncImage(url: url) { img in
                            img.resizable().scaledToFill()
                        } placeholder: {
                            Color(hex: collection.accentHex).opacity(0.32)
                        }
                    }
                }
                .frame(width: geo.size.width, height: stretchedHeight, alignment: .center)
                .scaleEffect(zoomScale, anchor: .center)
                .clipped()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.0),
                            .init(color: .black, location: 0.42),
                            .init(color: .black.opacity(0.62), location: 0.68),
                            .init(color: .black.opacity(0.20), location: 0.86),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.30), location: 0.0),
                        .init(color: .clear, location: 0.28),
                        .init(color: .black.opacity(0.18), location: 0.60),
                        .init(color: .black.opacity(0.12), location: 0.80),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 4) {
                    Text(collection.name)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    Text(collection.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.80))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
            }
            .frame(width: geo.size.width, height: stretchedHeight, alignment: .bottomLeading)
            .offset(y: -pullStretch)
        }
        .frame(height: baseHeight)
    }
}

struct CatalogGridView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let section: HomeCatalogSection
    let namespace: Namespace.ID

    @State private var items: [MetaPreview] = []
    @State private var selectedGenre: String? = nil
    @State private var isLoadingInitial: Bool = false
    @State private var isLoadingMore: Bool = false
    @State private var hasMore: Bool = true
    @State private var tmdbNextPage: Int = 2
    @State private var didInitialize: Bool = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            VStack(spacing: 0) {
                if !section.catalog.genreOptions.isEmpty && section.initialExtraPath == nil {
                    genreFilterBar
                }

                ScrollView {
                    VStack(spacing: 16) {
                        HStack {
                            Text(store.showCatalogSourceLabels ? "\(section.addonName) • \(items.count) titles" : "\(items.count) titles")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 6)

                        if isLoadingInitial {
                            ProgressView("Loading…")
                                .tint(store.theme.accent)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 60)
                        } else if items.isEmpty {
                            ContentUnavailableView("No Titles Found", systemImage: "film", description: Text("Try another genre or check your addon settings."))
                                .padding(.top, 40)
                        } else {
                            LazyVGrid(columns: columns, spacing: 14) {
                                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                    NavigationLink {
                                        DetailsView(preview: item)
                                            .xoZoomTransition(id: "grid-\(item.stableKey)", namespace: namespace)
                                    } label: {
                                        PosterCardView(
                                            item: item,
                                            width: 104,
                                            isWatched: store.isWatched(item),
                                            dimIfWatched: store.dimWatchedOnHome
                                        )
                                        .xoMatchedSource(id: "grid-\(item.stableKey)", namespace: namespace)
                                    }
                                    .buttonStyle(.plain)
                                    .onAppear {
                                        if index >= max(0, items.count - 6) {
                                            Task { await loadMore() }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)

                            if isLoadingMore {
                                ProgressView("Loading more…")
                                    .tint(store.theme.accent)
                                    .padding(.vertical, 16)
                            } else if hasMore {
                                Color.clear
                                    .frame(height: 24)
                                    .onAppear {
                                        Task { await loadMore() }
                                    }
                            } else {
                                Text("End of catalog • \(items.count) titles")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 12)
                            }
                        }
                    }
                    .padding(.bottom, 32)
                }
            }
        }
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
        .xoHideTabBar()
        .onAppear {
            if !didInitialize {
                didInitialize = true
                items = section.items
                hasMore = !section.items.isEmpty
                if section.tmdbGenreId != nil || section.tmdbProviderId != nil {
                    if section.items.count > 40 {
                        tmdbNextPage = 4
                    } else if section.items.count > 20 {
                        tmdbNextPage = 3
                    } else {
                        tmdbNextPage = 2
                    }
                }
            }
        }
    }

    private var genreFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                genreChip(title: "All", genre: nil)
                ForEach(section.catalog.genreOptions, id: \.self) { option in
                    genreChip(title: option, genre: option)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private func genreChip(title: String, genre: String?) -> some View {
        let isSelected = selectedGenre == genre
        return Button {
            guard selectedGenre != genre else { return }
            selectedGenre = genre
            Task { await reloadForGenre(genre) }
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .black : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? AnyShapeStyle(Color.white) : AnyShapeStyle(store.theme.card),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private func reloadForGenre(_ genre: String?) async {
        if genre == nil && section.initialExtraPath == nil {
            items = section.items
            hasMore = !section.items.isEmpty
            isLoadingInitial = false
            return
        }
        isLoadingInitial = true
        hasMore = true
        let fetched = await store.fetchCatalogPage(
            section: section,
            selectedGenre: genre,
            skip: 0,
            tmdbPage: 1
        )
        items = fetched
        hasMore = !fetched.isEmpty
        isLoadingInitial = false
    }

    private func loadMore() async {
        guard !isLoadingMore && !isLoadingInitial && hasMore else { return }
        isLoadingMore = true
        let fetched = await store.fetchCatalogPage(
            section: section,
            selectedGenre: selectedGenre,
            skip: items.count,
            tmdbPage: tmdbNextPage
        )
        let existingKeys = Set(items.map(\.stableKey))
        let uniqueNew = fetched.filter { !existingKeys.contains($0.stableKey) }
        if uniqueNew.isEmpty {
            hasMore = false
        } else {
            items.append(contentsOf: uniqueNew)
            if section.tmdbGenreId != nil || section.tmdbProviderId != nil {
                tmdbNextPage += 1
            }
        }
        isLoadingMore = false
    }
}


struct ContinueWatchingBackdropCard: View {
    let item: WatchProgressItem

    private var remainingText: String? {
        let rem = max(0, item.durationSeconds - item.positionSeconds)
        guard rem > 30 else { return nil }
        let mins = Int(rem / 60)
        if mins >= 60 {
            return "\(mins / 60)h \(mins % 60)m left"
        }
        return "\(mins)m left"
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: URL(string: item.meta.background ?? item.meta.poster ?? "")) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                default:
                    Rectangle().fill(Color(hex: 0x1A1D24))
                }
            }
            .frame(width: 248, height: 140)
            .clipped()

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.35), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    if let s = item.season, let e = item.episode {
                        Text("S\(s)E\(e)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.65), in: Capsule())
                    }
                    Spacer()
                    if let rem = remainingText {
                        Text(rem)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.70), in: Capsule())
                    }
                }

                Spacer()

                Text(item.meta.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.28))
                        Capsule()
                            .fill(Color.white)
                            .frame(width: max(6, geo.size.width * min(max(item.progressFraction, 0), 1)))
                    }
                }
                .frame(height: 3)
            }
            .padding(10)
        }
        .frame(width: 248, height: 140)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
        )
    }
}
