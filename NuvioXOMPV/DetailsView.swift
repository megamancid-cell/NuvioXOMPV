import SwiftUI
import UIKit
import AVKit
import AVFoundation
import WebKit

struct DetailsView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss
    let preview: MetaPreview

    @State private var details: MetaDetails?
    @State private var collectionReverseOrder: Bool = false
    @State private var posterAccentColor: Color? = nil
    @State private var posterAccentIsLight: Bool = false
    @State private var showPinnedNavLogo: Bool = false
    @State private var isLoading: Bool = true
    @State private var selectedSeason: Int = 1
    @State private var expandSynopsis: Bool = false
    @State private var streamTarget: StreamTarget?
    @State private var trailerSheetTarget: TrailerTarget?
    @State private var heroTrailerPlayer: AVPlayer?
    @State private var activeHeroYouTubeKey: String?
    @State private var isHeroTrailerMuted: Bool = true
    @State private var trailerFilter: String = "Trailer"
    @State private var watchedBounceCount: Int = 0
    @State private var libraryBounceCount: Int = 0

    private var activeMeta: MetaPreview {
        details?.asPreview ?? preview
    }

    private var seasons: [Int] {
        let all = Set((details?.videos ?? []).map(\.seasonNumber)).filter { $0 > 0 }
        return all.sorted()
    }

    private var episodesForSelectedSeason: [MetaVideo] {
        (details?.videos ?? [])
            .filter { $0.seasonNumber == selectedSeason }
            .filter { !store.hideAnimeFillers || $0.animeTag != .filler }
            .sorted { $0.episodeNumber < $1.episodeNumber }
    }

    private var resolvedLogoURL: URL? {
        if let logo = details?.logo ?? store.heroEnrichments[preview.stableKey]?.logoURL, !logo.isEmpty {
            return URL(string: logo)
        }
        guard !isLoading else { return nil }
        if let logo = preview.logo, !logo.isEmpty {
            return URL(string: logo)
        }
        if preview.id.hasPrefix("tt") {
            return URL(string: "https://images.metahub.space/logo/medium/\(preview.id)/img")
        }
        if let imdb = details?.imdbId, imdb.hasPrefix("tt") {
            return URL(string: "https://images.metahub.space/logo/medium/\(imdb)/img")
        }
        return nil
    }

    private var heroTextlessPosterURL: URL? {
        if let raw = details?.heroPosterURL, !raw.isEmpty, let url = URL(string: raw) {
            return url
        }
        if let raw = store.heroEnrichments[preview.stableKey]?.textlessPosterURL, !raw.isEmpty, let url = URL(string: raw) {
            return url
        }
        return nil
    }

    private var isPortraitHeroArtwork: Bool {
        heroTextlessPosterURL != nil
    }

    private var heroArtworkURL: URL? {
        if let portrait = heroTextlessPosterURL {
            return portrait
        }
        let raw = details?.background ?? preview.background ?? details?.poster ?? preview.poster ?? ""
        return URL(string: raw)
    }

    var body: some View {
        ZStack(alignment: .top) {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            if store.detailBackgroundModeRaw == "Dominant Color",
               let dominant = store.heroDominantColors[preview.stableKey] {
                LinearGradient(
                    colors: [
                        dominant.opacity(0.45),
                        dominant.opacity(0.28),
                        (store.amoledEnabled ? Color.black : store.theme.background).opacity(0.92)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    headerArtworkHero
                        .background(
                            GeometryReader { geo in
                                Color.clear
                                    .onChange(of: geo.frame(in: .named("detailsScroll")).maxY) { _, maxY in
                                        let shouldPin = store.pinLogoOnDetailScroll && maxY < 130
                                        if shouldPin != showPinnedNavLogo {
                                            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                                showPinnedNavLogo = shouldPin
                                            }
                                        }
                                    }
                            }
                        )

                    VStack(alignment: .leading, spacing: 16) {
                        actionButtons
                            .padding(.horizontal, 16)

                        metadataBadgesRow
                            .padding(.horizontal, 16)

                        if let directors = details?.director, !directors.isEmpty {
                            creditLine(label: "Director:", value: directors.joined(separator: ", "))
                                .padding(.horizontal, 16)
                        }

                        if let writers = details?.writer, !writers.isEmpty {
                            creditLine(label: "Writer:", value: writers.joined(separator: ", "))
                                .padding(.horizontal, 16)
                        }

                        if let desc = details?.description ?? preview.description, !desc.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(desc)
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.86))
                                    .lineLimit(expandSynopsis ? nil : 3)
                                Button(expandSynopsis ? "Show Less ▲" : "Show More ▾") {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        expandSynopsis.toggle()
                                    }
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.68))
                            }
                            .padding(.horizontal, 16)
                        }

                        if store.tmdbUseProductions,
                           let companies = details?.productionCompanies, !companies.isEmpty {
                            productionSection(title: "Production", entities: companies)
                        }

                        if store.tmdbUseNetworks,
                           let networks = details?.networks, !networks.isEmpty {
                            productionSection(title: "Networks", entities: networks)
                        }

                        if store.showCastOnDetails {
                            if let credits = details?.castCredits, !credits.isEmpty {
                                castCreditsStrip(credits)
                            } else if let cast = details?.cast, !cast.isEmpty {
                                castStrip(cast)
                            }
                        }

                        if preview.type == "series" || preview.type == "anime", !seasons.isEmpty {
                            episodesSection
                        }

                        if store.tmdbUseTrailers, let trailers = details?.trailers, !trailers.isEmpty {
                            trailersSection(trailers)
                        }

                        if store.tmdbUseDetails, let d = details {
                            detailsTableSection(d)
                        }

                        if store.tmdbUseCollections,
                           let collectionItems = details?.collectionItems, !collectionItems.isEmpty {
                            let sortedCollection = collectionItems.sorted { lhs, rhs in
                                let ly = Int((lhs.releaseInfo ?? "").prefix(4)) ?? 9999
                                let ry = Int((rhs.releaseInfo ?? "").prefix(4)) ?? 9999
                                return collectionReverseOrder ? (ly > ry) : (ly < ry)
                            }
                            let watchedCount = collectionItems.filter { store.isWatched($0) }.count
                            let progress = collectionItems.isEmpty ? 0.0 : Double(watchedCount) / Double(collectionItems.count)

                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    Text(details?.collectionName ?? "Collection")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(.white)
                                    Text("\(watchedCount)/\(collectionItems.count)")
                                        .font(.caption2.weight(.bold).monospacedDigit())
                                        .foregroundStyle(store.theme.accent)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(store.theme.accent.opacity(0.16), in: Capsule())
                                    Spacer()
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            collectionReverseOrder.toggle()
                                        }
                                    } label: {
                                        Label(
                                            collectionReverseOrder ? "Newest" : "Watch Order",
                                            systemImage: "arrow.up.arrow.down"
                                        )
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.88))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.white.opacity(0.10), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 16)

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.white.opacity(0.14))
                                        Capsule()
                                            .fill(store.theme.accent)
                                            .frame(width: max(watchedCount > 0 ? 8 : 0, geo.size.width * progress))
                                    }
                                }
                                .frame(height: 4)
                                .padding(.horizontal, 16)

                                relatedPosterStrip(
                                    title: "",
                                    items: sortedCollection,
                                    showTMDBFooter: false
                                )
                            }
                        }

                        if store.tmdbUseMoreLikeThis,
                           let recs = details?.recommendations, !recs.isEmpty {
                            relatedPosterStrip(
                                title: "More Like This",
                                items: recs,
                                showTMDBFooter: true
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, store.activeSession != nil ? 108 : 42)
                }
            }
            .coordinateSpace(name: "detailsScroll")
            .xoTrackScrollCollapse()
            .ignoresSafeArea(edges: .top)

            detailTopHeaderOverlay
        }
        .background(DetailPopGestureEnabler())
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            store.activeDetailCount += 1
            if details == nil, let cached = store.cachedDetails(for: preview) {
                details = cached
                if let firstSeason = seasons.first {
                    selectedSeason = firstSeason
                }
                isLoading = false
            }
        }
        .task {
            if details == nil {
                isLoading = true
            }
            store.extractDominantColorIfNeeded(for: preview)
            let loaded = await store.fetchDetails(for: preview)
            withAnimation(.easeInOut(duration: 0.24)) {
                details = loaded
                if let firstSeason = seasons.first {
                    selectedSeason = firstSeason
                }
                isLoading = false
            }
            if let loadedPreview = loaded?.asPreview {
                store.extractDominantColorIfNeeded(for: loadedPreview)
            }
            await prepareHeroTrailerIfNeeded()
        }
        .onDisappear {
            store.activeDetailCount = max(0, store.activeDetailCount - 1)
            heroTrailerPlayer?.pause()
            heroTrailerPlayer = nil
            activeHeroYouTubeKey = nil
        }
        .sheet(item: $streamTarget) { target in
            let allEps = (details?.videos ?? []).sorted {
                if ($0.season ?? 0) != ($1.season ?? 0) { return ($0.season ?? 0) < ($1.season ?? 0) }
                return $0.episodeNumber < $1.episodeNumber
            }
            let currentIdx = allEps.firstIndex {
                $0.id == target.streamId || ($0.season == target.season && $0.episode == target.episode && target.season != nil)
            }
            let currentEp = currentIdx.map { allEps[$0] }
            let nextEp = currentIdx.flatMap { ($0 + 1) < allEps.count ? allEps[$0 + 1] : nil }
            let nextEpId: String? = {
                guard let ne = nextEp else { return nil }
                if !ne.id.isEmpty { return ne.id }
                if let s = ne.season, let e = ne.episode { return "\(activeMeta.id):\(s):\(e)" }
                return nil
            }()
            StreamsSheetView(
                title: target.title,
                type: preview.type,
                streamId: target.streamId,
                alternateStreamId: alternateStreamID(for: target),
                meta: activeMeta,
                season: target.season,
                episode: target.episode,
                episodeTitle: currentEp?.displayTitle,
                episodeOverview: currentEp?.overview,
                logoURL: resolvedLogoURL,
                nextEpisode: nextEp,
                nextEpisodeStreamId: nextEpId
            )
            .environmentObject(store)
        }
        .sheet(item: $trailerSheetTarget) { target in
            TrailerPlayerSheet(target: target)
        }
    }

    // MARK: - Tall Edge-to-Edge Hero Artwork + Centered Logo & Genres

    private var basePreviewArtworkURL: URL? {
        let raw = preview.poster ?? preview.background ?? ""
        return URL(string: raw)
    }

    private var headerArtworkHero: some View {
        let baseHeight: CGFloat = 490
        return GeometryReader { geo in
            let minY = geo.frame(in: .named("detailsScroll")).minY
            let pullStretch = minY > 0 ? minY : 0
            let stretchedHeight = baseHeight + pullStretch

            ZStack(alignment: .bottom) {
                ZStack {
                    Rectangle().fill(store.theme.elevated)

                    if let portraitURL = heroTextlessPosterURL {
                        SmartHeroImageView(
                            url: portraitURL,
                            width: geo.size.width,
                            height: stretchedHeight,
                            isPortraitHero: true
                        ) {
                            Rectangle().fill(store.theme.elevated)
                        }
                        .transition(.opacity)
                    } else if let bgURL = heroArtworkURL, !isLoading || details != nil {
                        SmartHeroImageView(
                            url: bgURL,
                            width: geo.size.width,
                            height: stretchedHeight,
                            isPortraitHero: false
                        ) {
                            Rectangle().fill(store.theme.elevated)
                        }
                        .transition(.opacity)
                    } else if !isLoading, let fallbackURL = basePreviewArtworkURL {
                        SmartHeroImageView(
                            url: fallbackURL,
                            width: geo.size.width,
                            height: stretchedHeight,
                            isPortraitHero: true
                        ) {
                            Rectangle().fill(store.theme.elevated)
                        }
                        .transition(.opacity)
                    }
                    if let heroTrailerPlayer {
                        HeroTrailerAVPlayerView(player: heroTrailerPlayer)
                    } else if let ytKey = activeHeroYouTubeKey {
                        YouTubeAutoplayEmbedView(videoKey: ytKey, isMuted: isHeroTrailerMuted)
                            .transition(.opacity)
                    }
                }
                .xoSpotlightDrift(enabled: store.spotlightKenBurnsEnabled && heroTrailerPlayer == nil && activeHeroYouTubeKey == nil)
                .frame(width: geo.size.width, height: stretchedHeight, alignment: .top)
                .animation(.easeInOut(duration: 0.25), value: heroTextlessPosterURL)
                .clipped()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.0),
                            .init(color: .black, location: 0.46),
                            .init(color: .black.opacity(0.62), location: 0.70),
                            .init(color: .black.opacity(0.20), location: 0.88),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.28), location: 0.0),
                        .init(color: .clear, location: 0.22),
                        .init(color: .clear, location: 0.50),
                        .init(color: Color.black.opacity(0.32), location: 0.78),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

            if heroTrailerPlayer != nil || activeHeroYouTubeKey != nil {
                VStack {
                    HStack {
                        Spacer()
                        Button {
                            isHeroTrailerMuted.toggle()
                            heroTrailerPlayer?.isMuted = isHeroTrailerMuted
                        } label: {
                            Image(systemName: isHeroTrailerMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(10)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .padding(.trailing, 16)
                        .padding(.top, 56)
                    }
                    Spacer()
                }
            }

            VStack(spacing: 10) {
                Group {
                    if let logoURL = resolvedLogoURL {
                        CachedAsyncImage(url: logoURL) { img in
                            img
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 280, maxHeight: 84)
                                .shadow(color: .black.opacity(0.55), radius: 10, y: 4)
                                .transition(.opacity)
                        } placeholder: {
                            Color.clear
                                .frame(height: 84)
                        }
                    } else if !isLoading {
                        Text(details?.name ?? preview.name)
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .transition(.opacity)
                    } else {
                        Color.clear
                            .frame(height: 84)
                    }
                }
                .frame(height: 84, alignment: .bottom)
                .animation(.easeInOut(duration: 0.22), value: resolvedLogoURL)

                if let genres = details?.genres ?? preview.genres, !genres.isEmpty {
                    Text(genres.prefix(4).joined(separator: " • "))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(1)
                        .contentTransition(.opacity)
                } else {
                    Text(" ")
                        .font(.caption.weight(.medium))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            }
            .frame(width: geo.size.width, height: stretchedHeight, alignment: .bottom)
            .offset(y: -pullStretch)
        }
        .frame(height: baseHeight)
    }

    // MARK: - Full-Width Play Pill & Circular Icon Action Row

    private var pageAccent: Color {
        posterAccentColor ?? store.theme.accent
    }

    private func loadPosterDominantAccent() {
        let raw = details?.poster ?? preview.poster ?? details?.background ?? preview.background
        guard let raw, let url = URL(string: raw) else { return }
        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data),
                  let result = Self.extractDominantVibrantColor(from: image) else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.45)) {
                    posterAccentColor = result.color
                    posterAccentIsLight = result.isLight
                }
            }
        }
    }

    private static func extractDominantVibrantColor(from image: UIImage) -> (color: Color, isLight: Bool)? {
        guard let cg = image.cgImage else { return nil }
        let w = 24
        let h = 24
        let bytesPerRow = 4 * w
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

        var bestScore: Double = -1
        var sumR: Double = 0, sumG: Double = 0, sumB: Double = 0, count: Double = 0
        var bestR: Double = 0.04, bestG: Double = 0.52, bestB: Double = 1.0

        for y in 0..<h {
            for x in 0..<w {
                let i = (y * w + x) * 4
                let r = Double(buffer[i]) / 255.0
                let g = Double(buffer[i + 1]) / 255.0
                let b = Double(buffer[i + 2]) / 255.0
                let maxC = max(r, g, b)
                let minC = min(r, g, b)
                let delta = maxC - minC
                let sat = maxC == 0 ? 0 : delta / maxC
                let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
                sumR += r; sumG += g; sumB += b; count += 1

                // Prefer vibrant mid-tone colors (avoid pure black, pure white, muddy gray)
                if lum > 0.14 && lum < 0.88 && sat > 0.22 {
                    let score = sat * (1.0 - abs(lum - 0.52))
                    if score > bestScore {
                        bestScore = score
                        bestR = r; bestG = g; bestB = b
                    }
                }
            }
        }

        if bestScore < 0 && count > 0 {
            bestR = sumR / count
            bestG = sumG / count
            bestB = sumB / count
        }

        let uiColor = UIColor(red: bestR, green: bestG, blue: bestB, alpha: 1.0)
        var hue: CGFloat = 0, sat: CGFloat = 0, bri: CGFloat = 0, alp: CGFloat = 1
        uiColor.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alp)
        // Ensure punchy visibility on dark UI
        let tuned = UIColor(
            hue: hue,
            saturation: min(0.95, max(0.35, sat * 1.15)),
            brightness: min(0.92, max(0.50, bri * 1.1)),
            alpha: 1.0
        )
        var tr: CGFloat = 0, tg: CGFloat = 0, tb: CGFloat = 0, ta: CGFloat = 1
        tuned.getRed(&tr, green: &tg, blue: &tb, alpha: &ta)
        let finalLum = 0.2126 * Double(tr) + 0.7152 * Double(tg) + 0.0722 * Double(tb)
        return (Color(tuned), finalLum > 0.62)
    }

    private var actionButtons: some View {
        VStack(spacing: 14) {
            Button {
                openPrimaryStreamPicker()
            } label: {
                let isSeries = (preview.type == "series" || preview.type == "anime")
                let isWatchedMovie = !isSeries && store.isWatched(activeMeta)
                Label(
                    isSeries ? "Play Episode" : (isWatchedMovie ? "Watch Again" : "Play"),
                    systemImage: isWatchedMovie ? "arrow.counterclockwise" : "play.fill"
                )
                    .font(.headline.weight(.bold))
                    .foregroundStyle(posterAccentIsLight ? .black : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(pageAccent, in: Capsule())
                    .shadow(color: pageAccent.opacity(0.38), radius: 12, y: 4)
            }

            if store.iconActionRow {
                HStack(spacing: 14) {
                    Spacer()

                    circularActionButton(icon: "arrow.down.to.line") {
                        openPrimaryStreamPicker()
                    }

                    ShareLink(item: activeMeta.name) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 46, height: 46)
                            .background(Color.white.opacity(0.11), in: Circle())
                    }

                    circularActionButton(
                        icon: store.isWatched(activeMeta) ? "eye.fill" : "eye.slash",
                        tint: store.isWatched(activeMeta) ? .green : .white,
                        bounceTrigger: watchedBounceCount
                    ) {
                        watchedBounceCount += 1
                        XOHaptics.light()
                        store.toggleWatched(activeMeta)
                    }

                    circularActionButton(
                        icon: store.isInLibrary(activeMeta) ? "checkmark" : "plus",
                        tint: store.isInLibrary(activeMeta) ? pageAccent : .white,
                        bounceTrigger: libraryBounceCount
                    ) {
                        libraryBounceCount += 1
                        XOHaptics.light()
                        store.toggleLibrary(activeMeta)
                    }

                    circularActionButton(icon: "play.tv", tint: pageAccent) {
                        launchTrailer()
                    }

                    Spacer()
                }
            }
        }
        .onAppear {
            if posterAccentColor == nil {
                loadPosterDominantAccent()
            }
        }
        .onChange(of: details?.poster) { _, _ in
            loadPosterDominantAccent()
        }
    }

    private func circularActionButton(icon: String, tint: Color = .white, bounceTrigger: Int = 0, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: bounceTrigger)
                .frame(width: 46, height: 46)
                .background(Color.white.opacity(0.11), in: Circle())
        }
    }

    // MARK: - Metadata Row & Credits

    private var metadataBadgesRow: some View {
        HStack(spacing: 10) {
            if let year = details?.releaseInfo ?? preview.releaseInfo, !year.isEmpty {
                Text(year)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            if let runtime = formattedRuntime(details?.runtime ?? preview.runtime) {
                Text(runtime)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.82))
            }
            if let rated = details?.rated, !rated.isEmpty {
                Text(rated)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.88))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    )
            }
            if let rating = details?.imdbRating ?? preview.imdbRating, !rating.isEmpty {
                HStack(spacing: 4) {
                    Text("IMDb")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color(hex: 0xF5C518), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text(rating)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color(hex: 0xF5C518))
                }
            }
        }
    }

    private func formattedRuntime(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let lower = raw.lowercased()
        if lower.contains("h") { return raw }
        let digits = lower.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        if let mins = Int(digits), mins > 0 {
            let h = mins / 60
            let m = mins % 60
            return h > 0 ? "\(h)h \(m)m" : "\(m)m"
        }
        return raw
    }

    private func creditLine(label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.58))
            Text(value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(2)
        }
    }

    // MARK: - Detail Header Overlay (Selectable Styles)

    private var detailTopHeaderOverlay: some View {
        let baseDark = store.amoledEnabled ? Color.black : store.theme.background
        return ZStack(alignment: .top) {
            ZStack {
                if store.detailHeaderStyle == .borderless && showPinnedNavLogo {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .mask(
                            LinearGradient(
                                colors: [.black, .black.opacity(0.82), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                LinearGradient(
                    colors: [
                        baseDark.opacity(showPinnedNavLogo ? 0.90 : 0.42),
                        baseDark.opacity(showPinnedNavLogo ? 0.62 : 0.16),
                        .clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(height: 118)
            .allowsHitTesting(false)
            .ignoresSafeArea(edges: .top)

            Group {
                switch store.detailHeaderStyle {
                case .sheerCircle:
                    separateHeaderButtons(isSquircle: false)
                case .glassSquircle:
                    separateHeaderButtons(isSquircle: true)
                case .floatingCapsule:
                    floatingCapsuleHeader
                case .borderless:
                    borderlessHeader
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: showPinnedNavLogo)
    }

    private func separateHeaderButtons(isSquircle: Bool) -> some View {
        let cornerRadius: CGFloat = isSquircle ? 12 : 20
        let inLib = store.isInLibrary(activeMeta)
        let rimGradient = LinearGradient(
            colors: [
                Color.white.opacity(0.28),
                pageAccent.opacity(isSquircle ? 0.48 : 0.56),
                Color.white.opacity(0.14)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        return HStack {
            Button {
                XOHaptics.light()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.black.opacity(isSquircle ? 0.46 : 0.36))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(rimGradient, lineWidth: isSquircle ? 1.0 : 0.85)
                    )
            }
            .buttonStyle(.plain)

            Spacer()

            pinnedHeaderLogo

            Spacer()

            Button {
                XOHaptics.light()
                store.toggleLibrary(activeMeta)
            } label: {
                Image(systemName: inLib ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(inLib ? pageAccent : .white)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.black.opacity(isSquircle ? 0.46 : 0.36))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                inLib
                                    ? LinearGradient(colors: [pageAccent.opacity(0.75), pageAccent.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    : rimGradient,
                                lineWidth: isSquircle ? 1.0 : 0.85
                            )
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private var floatingCapsuleHeader: some View {
        let inLib = store.isInLibrary(activeMeta)
        return HStack(spacing: 12) {
            Button {
                XOHaptics.light()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            pinnedHeaderLogo

            Spacer()

            Button {
                XOHaptics.light()
                store.toggleLibrary(activeMeta)
            } label: {
                Image(systemName: inLib ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(inLib ? pageAccent : .white)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 6)
        .frame(height: 44)
        .background(Capsule().fill(.ultraThinMaterial))
        .background(Capsule().fill(Color.black.opacity(0.42)))
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.30),
                        pageAccent.opacity(0.38),
                        Color.white.opacity(0.14)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.75
            )
        )
        .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
    }

    private var borderlessHeader: some View {
        let inLib = store.isInLibrary(activeMeta)
        return HStack {
            Button {
                XOHaptics.light()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
                    .shadow(color: .black.opacity(0.65), radius: 4, y: 1)
            }
            .buttonStyle(.plain)

            Spacer()

            pinnedHeaderLogo

            Spacer()

            Button {
                XOHaptics.light()
                store.toggleLibrary(activeMeta)
            } label: {
                Image(systemName: inLib ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(inLib ? pageAccent : .white)
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
                    .shadow(color: .black.opacity(0.65), radius: 4, y: 1)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var pinnedHeaderLogo: some View {
        if store.pinLogoOnDetailScroll && showPinnedNavLogo {
            Group {
                if let logoRaw = details?.logo ?? preview.logo,
                   !logoRaw.isEmpty,
                   let logoURL = URL(string: logoRaw) {
                    AsyncImage(url: logoURL) { phase in
                        switch phase {
                        case .success(let img):
                            img
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 165, maxHeight: 30)
                        default:
                            Text(activeMeta.name)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                    }
                } else {
                    Text(activeMeta.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.90)))
        }
    }

    // MARK: - Production & Networks

    private func productionSection(title: String, entities: [ProductionEntity]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(entities) { entity in
                        NavigationLink {
                            ProductionCompanyDetailView(entity: entity)
                        } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.white.opacity(0.92))
                            if let logoURL = entity.logoURL {
                                AsyncImage(url: logoURL) { phase in
                                    switch phase {
                                    case .success(let img):
                                        img.resizable()
                                            .scaledToFit()
                                            .frame(maxWidth: 102, maxHeight: 42)
                                    default:
                                        Text(entity.name)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.black)
                                            .multilineTextAlignment(.center)
                                            .padding(.horizontal, 8)
                                    }
                                }
                            } else {
                                Text(entity.name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.black)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .padding(.horizontal, 10)
                            }
                        }
                        .frame(width: 128, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Cast with Photos & Actor Pages

    private func castCreditsStrip(_ credits: [CastCredit]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cast")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(credits) { credit in
                        NavigationLink {
                            ActorDetailsView(
                                personId: credit.personId,
                                name: credit.name,
                                role: credit.role,
                                profileURL: credit.profileURL
                            )
                        } label: {
                            VStack(spacing: 6) {
                                Group {
                                    if let url = credit.profileURL {
                                        AsyncImage(url: url) { phase in
                                            switch phase {
                                            case .success(let img):
                                                img.resizable().scaledToFill()
                                            default:
                                                initialsAvatar(credit.initials)
                                            }
                                        }
                                    } else {
                                        initialsAvatar(credit.initials)
                                    }
                                }
                                .frame(width: 78, height: 78)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))

                                Text(credit.name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .frame(width: 84)

                                if let role = credit.role, !role.isEmpty {
                                    Text(role)
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.62))
                                        .lineLimit(1)
                                        .frame(width: 84)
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

    private func initialsAvatar(_ initials: String) -> some View {
        ZStack {
            Circle().fill(Color.white.opacity(0.12))
            Text(initials)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white.opacity(0.85))
        }
    }

    // MARK: - Trailers

    private func trailersSection(_ trailers: [MetaTrailer]) -> some View {
        let filtered = trailers.filter { trailerFilter == "All" || ($0.type ?? "").localizedCaseInsensitiveContains(trailerFilter) }
        let items = filtered.isEmpty ? trailers : filtered

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("Trailers")
                    .font(.headline)
                    .foregroundStyle(.white)

                Menu {
                    Button("All") { trailerFilter = "All" }
                    Button("Trailer") { trailerFilter = "Trailer" }
                    Button("Teaser") { trailerFilter = "Teaser" }
                } label: {
                    HStack(spacing: 4) {
                        Text(trailerFilter)
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.12), in: Capsule())
                }
                Spacer()
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items.prefix(8), id: \.source) { trailer in
                        Button {
                            trailerSheetTarget = TrailerTarget(
                                title: "\(activeMeta.name) — Official \(trailer.type ?? "Trailer")",
                                directURL: nil,
                                youtubeId: trailer.source,
                                searchQuery: nil
                            )
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack {
                                    AsyncImage(url: URL(string: "https://img.youtube.com/vi/\(trailer.source)/hqdefault.jpg")) { phase in
                                        switch phase {
                                        case .success(let img):
                                            img.resizable().scaledToFill()
                                        default:
                                            Rectangle().fill(store.theme.elevated)
                                        }
                                    }
                                    .frame(width: 228, height: 128)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 36))
                                        .foregroundStyle(.white.opacity(0.9))
                                        .shadow(radius: 6)
                                }
                                Text("Official \(trailer.type ?? "Trailer")")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                if let yr = details?.releaseInfo ?? preview.releaseInfo {
                                    Text(yr)
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                            }
                            .frame(width: 228, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Movie / Show Details Table

    private func detailsTableSection(_ d: MetaDetails) -> some View {
        let rows: [(String, String)] = [
            ("Status", d.status ?? ""),
            ("Release Info", d.releaseInfo ?? preview.releaseInfo ?? ""),
            ("Runtime", d.runtime ?? preview.runtime ?? ""),
            ("Certification", d.certification ?? d.rated ?? ""),
            ("Origin Country", (d.originCountry ?? []).joined(separator: ", ")),
            ("Original Language", d.originalLanguage ?? "")
        ].filter { !$0.1.isEmpty }

        return Group {
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(preview.type == "movie" ? "Movie Details" : "Show Details")
                        .font(.headline)
                        .foregroundStyle(.white)

                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                            HStack {
                                Text(row.0)
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.65))
                                Spacer()
                                Text(row.1)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                            }
                            .padding(.vertical, 10)
                            if idx < rows.count - 1 {
                                Divider().background(Color.white.opacity(0.10))
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Collections & More Like This

    private func relatedPosterStrip(title: String, items: [MetaPreview], showTMDBFooter: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if !title.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    if store.accentUnderlineEnabled {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: 0x0A84FF))
                            .frame(width: 44, height: 3)
                    }
                }
                .padding(.horizontal, 16)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink {
                            DetailsView(preview: item)
                        } label: {
                            PosterCardView(item: item, width: 112)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }

            if showTMDBFooter {
                HStack {
                    Spacer()
                    Text("Powered by TMDB")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.45))
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Cast

    private func castStrip(_ cast: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Cast")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(cast.prefix(12), id: \.self) { person in
                        Text(person)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 12)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Episodes

    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            episodesHeaderRow

            if seasons.count > 1 {
                seasonSelectorRow
            }

            episodesListContent
        }
    }

    private var episodesHeaderRow: some View {
        let allSeasonWatched = !episodesForSelectedSeason.isEmpty && episodesForSelectedSeason.allSatisfy {
            store.isEpisodeWatched(meta: activeMeta, season: $0.seasonNumber, episode: $0.episodeNumber)
        }
        return HStack {
            Text("Episodes")
                .font(.headline)
                .foregroundStyle(.white)
            Spacer()
            if store.enableEpisodeShuffle, !episodesForSelectedSeason.isEmpty {
                Button {
                    if let randomEp = episodesForSelectedSeason.randomElement() {
                        streamTarget = StreamTarget(
                            streamId: randomEp.id,
                            title: "\(activeMeta.name) · S\(randomEp.seasonNumber)E\(randomEp.episodeNumber)",
                            season: randomEp.seasonNumber,
                            episode: randomEp.episodeNumber
                        )
                    }
                } label: {
                    Image(systemName: "shuffle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(store.theme.accent)
                }
                .padding(.trailing, 8)
            }

            if seasons.count > 1 {
                Button {
                    XOHaptics.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        store.seasonsDisplayPosters.toggle()
                    }
                } label: {
                    Text(store.seasonsDisplayPosters ? "Posters" : "Text")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 4)
            }

            Menu {
                ForEach(seasons, id: \.self) { season in
                    Button(season == 0 ? "Specials" : "Season \(season)") {
                        selectedSeason = season
                    }
                }
            } label: {
                Label(selectedSeason == 0 ? "Specials" : "Season \(selectedSeason)", systemImage: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(pageAccent)
            }

            Menu {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    store.markSeasonWatched(episodesForSelectedSeason, meta: activeMeta, watched: !allSeasonWatched)
                } label: {
                    Label(
                        allSeasonWatched ? "Mark Season \(selectedSeason) Unwatched" : "Mark Season \(selectedSeason) Watched",
                        systemImage: allSeasonWatched ? "eye.slash" : "checkmark.circle"
                    )
                }

                if store.showDownloadButton {
                    Button {
                        downloadSelectedSeason()
                    } label: {
                        Label("Download Season \(selectedSeason)", systemImage: "arrow.down.circle")
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.leading, 6)
        }
        .padding(.horizontal, 16)
    }

    private var seasonSelectorRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            if store.seasonsDisplayPosters {
                LazyHStack(spacing: 10) {
                    ForEach(seasons, id: \.self) { season in
                        seasonPosterCard(season)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            } else {
                LazyHStack(spacing: 8) {
                    ForEach(seasons, id: \.self) { season in
                        seasonTextPill(season)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
        }
    }

    private func seasonThumbnail(for season: Int) -> String? {
        if let videos = details?.videos {
            for video in videos where video.seasonNumber == season {
                if let thumb = video.thumbnail, !thumb.isEmpty {
                    return thumb
                }
            }
        }
        if let poster = details?.poster, !poster.isEmpty { return poster }
        if let poster = preview.poster, !poster.isEmpty { return poster }
        return details?.background
    }

    private func seasonPosterCard(_ season: Int) -> some View {
        let isSelected = selectedSeason == season
        let seasonTitle = season == 0 ? "Specials" : "Season \(season)"
        let seasonThumb = seasonThumbnail(for: season)
        return Button {
            XOHaptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedSeason = season
            }
        } label: {
            VStack(spacing: 6) {
                AsyncImage(url: URL(string: seasonThumb ?? "")) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().scaledToFill()
                    default:
                        Rectangle().fill(store.theme.card)
                    }
                }
                .frame(width: 90, height: 128)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            isSelected ? pageAccent : Color.white.opacity(0.14),
                            lineWidth: isSelected ? 2.2 : 0.7
                        )
                )
                .opacity(isSelected ? 1.0 : 0.72)

                Text(seasonTitle)
                    .font(.caption.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.68))
                    .lineLimit(1)
            }
            .frame(width: 90)
        }
        .buttonStyle(.plain)
    }

    private func seasonTextPill(_ season: Int) -> some View {
        let isSelected = selectedSeason == season
        let seasonTitle = season == 0 ? "Specials" : "Season \(season)"
        return Button {
            XOHaptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedSeason = season
            }
        } label: {
            Text(seasonTitle)
                .font(.subheadline.weight(isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? .white : .white.opacity(0.68))
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    isSelected ? pageAccent.opacity(0.28) : Color.white.opacity(0.08),
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(
                        isSelected ? pageAccent.opacity(0.75) : Color.white.opacity(0.12),
                        lineWidth: isSelected ? 1 : 0.6
                    )
                )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var episodesListContent: some View {
        if store.episodeCardStyleRaw == "Horizontal" {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(episodesForSelectedSeason) { ep in
                        Button {
                            streamTarget = StreamTarget(
                                streamId: ep.id,
                                title: "\(activeMeta.name) · S\(ep.seasonNumber)E\(ep.episodeNumber)",
                                season: ep.seasonNumber,
                                episode: ep.episodeNumber
                            )
                        } label: {
                            horizontalEpisodeCard(ep)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        } else {
            LazyVStack(spacing: 12) {
                ForEach(episodesForSelectedSeason) { ep in
                    Button {
                        streamTarget = StreamTarget(
                            streamId: ep.id,
                            title: "\(activeMeta.name) · S\(ep.seasonNumber)E\(ep.episodeNumber)",
                            season: ep.seasonNumber,
                            episode: ep.episodeNumber
                        )
                    } label: {
                        episodeRow(ep)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func downloadSelectedSeason() {
        let eps = episodesForSelectedSeason
        let meta = activeMeta
        guard !eps.isEmpty else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        Task {
            var imdbPrefix: String? = nil
            if meta.id.hasPrefix("tmdb:") {
                let tmdbNum = meta.id.replacingOccurrences(of: "tmdb:", with: "")
                imdbPrefix = await MetadataProviderService.shared.resolveIMDbId(tmdbId: tmdbNum, type: meta.type)
            }
            for ep in eps {
                let epId = ep.id.isEmpty ? "\(meta.id):\(ep.seasonNumber):\(ep.episodeNumber)" : ep.id
                if store.isDownloaded(id: epId) { continue }
                let altId = imdbPrefix.map { "\($0):\(ep.seasonNumber):\(ep.episodeNumber)" }
                let streams = await store.fetchStreams(type: meta.type, id: epId, alternateId: altId)
                let ranked = streams.sorted { lhs, rhs in
                    if store.preferCachedStreams && lhs.isCached != rhs.isCached {
                        return lhs.isCached
                    }
                    return lhs.qualityScore > rhs.qualityScore
                }
                if let best = ranked.first(where: { $0.playableURL != nil }), let url = best.playableURL {
                    await MainActor.run {
                        store.startDownload(
                            title: meta.name,
                            subtitle: "S\(ep.seasonNumber) E\(ep.episodeNumber) • \(ep.displayTitle)",
                            meta: meta,
                            season: ep.seasonNumber,
                            episode: ep.episodeNumber,
                            videoId: epId,
                            url: url,
                            headers: best.requestHeaders
                        )
                    }
                }
            }
        }
    }

    private func horizontalEpisodeCard(_ ep: MetaVideo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                    .frame(width: 210, height: 118)
                    .overlay {
                        AsyncImage(url: URL(string: ep.thumbnail ?? preview.background ?? "")) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFill()
                                    .blur(radius: store.blurUnwatchedSpoilers ? 10 : 0)
                            default:
                                Rectangle().fill(store.theme.card)
                            }
                        }
                    }
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                HStack {
                    Text("E\(ep.episodeNumber)")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.black.opacity(0.65), in: Capsule())
                    if store.showFillerBadges && ep.animeTag != .canon {
                        AnimeFillerBadgeView(tag: ep.animeTag)
                    }
                    if store.isEpisodeWatched(meta: activeMeta, season: ep.seasonNumber, episode: ep.episodeNumber) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.green)
                    }
                }
                .padding(8)
            }

            Text(ep.displayTitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)

            if store.showEpisodeDescriptions, let overview = ep.overview, !overview.isEmpty {
                Text(overview)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .frame(width: 210)
    }

    private func formattedAirDateInfo(_ raw: String?) -> (text: String, isUpcoming: Bool)? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let isoFull = ISO8601DateFormatter()
        isoFull.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]
        let ymd = DateFormatter()
        ymd.locale = Locale(identifier: "en_US_POSIX")
        ymd.dateFormat = "yyyy-MM-dd"

        let date = isoFull.date(from: raw) ?? isoBasic.date(from: raw) ?? ymd.date(from: String(raw.prefix(10)))
        guard let date else {
            return (String(raw.prefix(10)), false)
        }
        let out = DateFormatter()
        out.dateFormat = "MMM d, yyyy"
        let isUpcoming = date > Date()
        let formatted = out.string(from: date)
        return (isUpcoming ? "Airs \(formatted)" : formatted, isUpcoming)
    }

    private func episodeRow(_ ep: MetaVideo) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: ep.thumbnail ?? preview.background ?? "")) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                        .blur(radius: store.blurUnwatchedSpoilers ? 10 : 0)
                default:
                    Rectangle().fill(store.theme.card)
                }
            }
            .frame(width: 118, height: 68)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                ZStack(alignment: .bottom) {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    let ratio = store.episodeProgressRatio(meta: activeMeta, season: ep.seasonNumber, episode: ep.episodeNumber)
                    if ratio > 0 {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.28))
                                Capsule()
                                    .fill(ratio >= 0.98 ? Color.green : pageAccent)
                                    .frame(width: max(4, geo.size.width * ratio))
                            }
                        }
                        .frame(height: 3.5)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 5)
                    }
                }
            }

            let epRatio = store.episodeProgressRatio(meta: activeMeta, season: ep.seasonNumber, episode: ep.episodeNumber)
            let hideSpoilerText = store.blurUnwatchedSpoilers && epRatio < 0.90
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(hideSpoilerText ? "\(ep.episodeNumber). Episode \(ep.episodeNumber)" : "\(ep.episodeNumber). \(ep.displayTitle)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if store.showFillerBadges && ep.animeTag != .canon {
                        AnimeFillerBadgeView(tag: ep.animeTag)
                    }
                }

                if let airInfo = formattedAirDateInfo(ep.released) {
                    HStack(spacing: 6) {
                        Label(airInfo.text, systemImage: "calendar")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(airInfo.isUpcoming ? pageAccent : .white.opacity(0.60))
                        if airInfo.isUpcoming {
                            Text("UPCOMING")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(pageAccent, in: Capsule())
                        }
                    }
                }

                if store.showEpisodeDescriptions, !hideSpoilerText, let overview = ep.overview, !overview.isEmpty {
                    Text(overview)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 14)
    }

    // MARK: - Actions & Trailers

    private func alternateStreamID(for target: StreamTarget) -> String? {
        if let imdb = details?.imdbId?.trimmingCharacters(in: .whitespacesAndNewlines),
           !imdb.isEmpty,
           !target.streamId.hasPrefix(imdb) {
            if let s = target.season, let e = target.episode {
                return "\(imdb):\(s):\(e)"
            }
            return imdb
        }
        if !target.streamId.hasPrefix(activeMeta.id) {
            if let s = target.season, let e = target.episode {
                return "\(activeMeta.id):\(s):\(e)"
            }
            return activeMeta.id
        }
        return nil
    }

    private func openPrimaryStreamPicker() {
        if (preview.type == "series" || preview.type == "anime"),
           let firstEp = episodesForSelectedSeason.first ?? details?.videos?.first {
            streamTarget = StreamTarget(
                streamId: firstEp.id,
                title: "\(activeMeta.name) · S\(firstEp.seasonNumber)E\(firstEp.episodeNumber)",
                season: firstEp.seasonNumber,
                episode: firstEp.episodeNumber
            )
        } else {
            streamTarget = StreamTarget(
                streamId: activeMeta.id,
                title: activeMeta.name,
                season: nil,
                episode: nil
            )
        }
    }

    private func prepareHeroTrailerIfNeeded() async {
        guard store.heroTrailerAutoplay else { return }
        if store.heroTrailerDelaySeconds > 0 {
            try? await Task.sleep(nanoseconds: UInt64(store.heroTrailerDelaySeconds) * 1_000_000_000)
        }
        guard !Task.isCancelled else { return }
        isHeroTrailerMuted = !store.heroTrailerStartWithSound
        if let directURL = details?.primaryTrailerStreamURL {
            let p = AVPlayer(url: directURL)
            p.isMuted = isHeroTrailerMuted
            p.play()
            heroTrailerPlayer = p
        } else if let ytKey = details?.primaryYouTubeTrailerId, !ytKey.isEmpty {
            withAnimation(.easeInOut(duration: 0.45)) {
                activeHeroYouTubeKey = ytKey
            }
        }
    }

    private func launchTrailer() {
        heroTrailerPlayer?.pause()
        if let directURL = details?.primaryTrailerStreamURL {
            trailerSheetTarget = TrailerTarget(title: activeMeta.name, directURL: directURL, youtubeId: nil, searchQuery: nil)
        } else if let ytId = details?.primaryYouTubeTrailerId {
            trailerSheetTarget = TrailerTarget(title: activeMeta.name, directURL: nil, youtubeId: ytId, searchQuery: nil)
        } else {
            let year = activeMeta.yearText ?? ""
            trailerSheetTarget = TrailerTarget(title: activeMeta.name, directURL: nil, youtubeId: nil, searchQuery: "\(activeMeta.name) \(year) official trailer")
        }
    }
}

struct TrailerTarget: Identifiable {
    let id = UUID()
    let title: String
    let directURL: URL?
    let youtubeId: String?
    let searchQuery: String?
}

struct TrailerPlayerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let target: TrailerTarget

    private var webURL: URL? {
        if let ytId = target.youtubeId {
            return URL(string: "https://www.youtube.com/embed/\(ytId)?autoplay=1&playsinline=1")
        }
        if let query = target.searchQuery,
           let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            return URL(string: "https://m.youtube.com/results?search_query=\(encoded)")
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if let directURL = target.directURL {
                    TrailerAVPlayerView(url: directURL)
                        .ignoresSafeArea()
                } else if let webURL {
                    TrailerWebView(url: webURL)
                        .ignoresSafeArea(edges: .bottom)
                }
            }
            .navigationTitle("\(target.title) · Trailer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct TrailerWebView: UIViewRepresentable {
    let url: URL

    private func extractYouTubeKey(from url: URL) -> String? {
        let host = (url.host ?? "").lowercased()
        let pathParts = url.pathComponents.filter { $0 != "/" }
        if host.contains("youtu.be") {
            return pathParts.first
        }
        if host.contains("youtube.com") || host.contains("youtube-nocookie.com") {
            if let embedIdx = pathParts.firstIndex(of: "embed"), embedIdx + 1 < pathParts.count {
                return pathParts[embedIdx + 1]
            }
            if let v = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "v" })?.value, !v.isEmpty {
                return v
            }
            if let shortsIdx = pathParts.firstIndex(of: "shorts"), shortsIdx + 1 < pathParts.count {
                return pathParts[shortsIdx + 1]
            }
        }
        return nil
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.backgroundColor = .black

        if let key = extractYouTubeKey(from: url) {
            let safeKey = key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? key
            let embedSrc = "https://www.youtube-nocookie.com/embed/\(safeKey)?autoplay=1&playsinline=1&rel=0&modestbranding=1&fs=1&enablejsapi=1&origin=https://www.youtube-nocookie.com"
            let html = """
            <!DOCTYPE html>
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <meta name="referrer" content="strict-origin-when-cross-origin">
            <style>
            html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: #000; overflow: hidden; }
            iframe { position: absolute; inset: 0; width: 100%; height: 100%; border: 0; }
            </style>
            </head>
            <body>
            <iframe src="\(embedSrc)" referrerpolicy="strict-origin-when-cross-origin" allow="autoplay; encrypted-media; picture-in-picture; fullscreen" allowfullscreen></iframe>
            </body>
            </html>
            """
            webView.loadHTMLString(html, baseURL: URL(string: "https://www.youtube-nocookie.com"))
        } else {
            var request = URLRequest(url: url)
            request.setValue("https://www.youtube-nocookie.com/", forHTTPHeaderField: "Referer")
            webView.load(request)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: ()) {
        uiView.stopLoading()
        uiView.loadHTMLString("", baseURL: nil)
    }
}


private struct TrailerAVPlayerView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        let player = AVPlayer(url: url)
        vc.player = player
        vc.showsPlaybackControls = true
        player.play()
        return vc
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: ()) {
        uiViewController.player?.pause()
        uiViewController.player = nil
    }
}

private struct HeroTrailerAVPlayerView: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.player = player
        vc.showsPlaybackControls = false
        vc.videoGravity = .resizeAspectFill
        return vc
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if uiViewController.player !== player {
            uiViewController.player = player
        }
    }
}

struct AnimeFillerBadgeView: View {
    let tag: AnimeEpisodeTag

    var body: some View {
        let isMixed = tag == .mixed
        let dotColor: Color = isMixed ? Color(hex: 0x0EA5E9) : Color(hex: 0xF59E0B)
        let textColor: Color = isMixed ? Color(hex: 0xBAE6FD) : Color(hex: 0xFDE68A)

        HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 5.5, height: 5.5)
            Text(isMixed ? "MIXED" : "FILLER")
                .font(.system(size: 9.5, weight: .heavy))
                .tracking(0.5)
                .foregroundStyle(textColor)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(dotColor.opacity(0.55), lineWidth: 0.75)
        )
    }
}

struct StreamTarget: Identifiable {
    let id = UUID()
    let streamId: String
    let title: String
    let season: Int?
    let episode: Int?
    var resumeSeconds: Double? = nil
}

// MARK: - Streams Picker Sheet (with CodeineXO Filters & Fallback)

struct StreamsSheetView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    let title: String
    let type: String
    let streamId: String
    var alternateStreamId: String? = nil
    let meta: MetaPreview
    let season: Int?
    let episode: Int?
    var episodeTitle: String? = nil
    var episodeOverview: String? = nil
    var logoURL: URL? = nil
    var nextEpisode: MetaVideo? = nil
    var nextEpisodeStreamId: String? = nil
    var resumeSeconds: Double? = nil

    @State private var streams: [StreamItem] = []
    @State private var filter: StreamFilterOption = .all
    @State private var selectedProvider: String? = nil
    @State private var sortBestFirst: Bool = true
    @State private var isLoading: Bool = true

    private func chipName(for stream: StreamItem) -> String {
        if store.groupPluginsByRepository, let repo = stream.repoName, !repo.isEmpty {
            return repo
        }
        return stream.sourceTag ?? stream.addonName ?? "Source"
    }

    private var providerChips: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for s in streams {
            let label = chipName(for: s)
            if seen.insert(label).inserted {
                out.append(label)
            }
        }
        return out
    }

    private var filteredStreams: [StreamItem] {
        var base = streams
        if let selectedProvider {
            base = base.filter { chipName(for: $0) == selectedProvider }
        }
        switch filter {
        case .all: break
        case .fourK: base = base.filter(\.is4K)
        case .hd: base = base.filter(\.is1080p)
        case .cached: base = base.filter(\.isCached)
        }
        if sortBestFirst {
            return base.sorted { $0.qualityScore > $1.qualityScore }
        }
        return base
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuraBackgroundView(
                    theme: store.theme,
                    enabled: store.dynamicBackgroundEnabled,
                    customImageURL: store.customBackgroundImageURL,
                    amoled: store.amoledEnabled
                )

                VStack(spacing: 0) {
                    if (resumeSeconds ?? 0) > 1 || meta.logo != nil || meta.id.hasPrefix("tt") {
                        HStack(spacing: 12) {
                            if let rs = resumeSeconds, rs > 1 {
                                let total = Int(rs)
                                let hrs = total / 3600
                                let mins = (total % 3600) / 60
                                let secs = total % 60
                                let formatted = hrs > 0 ? String(format: "%d:%02d:%02d", hrs, mins, secs) : String(format: "%d:%02d", mins, secs)
                                Text("Resume from \(formatted)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(store.theme.elevated, in: Capsule())
                            }
                            Spacer()
                            if let logoStr = meta.logo ?? (meta.id.hasPrefix("tt") ? "https://images.metahub.space/logo/medium/\(meta.id)/img" : nil),
                               let logoURL = URL(string: logoStr) {
                                AsyncImage(url: logoURL) { phase in
                                    if case .success(let img) = phase {
                                        img.resizable().scaledToFit().frame(maxWidth: 130, maxHeight: 34)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                    }

                    if !streams.isEmpty {
                        VStack(spacing: 10) {
                            if providerChips.count > 1 {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        providerChip(title: "All", value: nil)
                                        ForEach(providerChips, id: \.self) { prov in
                                            providerChip(title: prov, value: prov)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }

                            if let best = filteredStreams.first(where: { $0.playableURL != nil }) {
                                Button {
                                    launchStream(best)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "play.fill")
                                            .font(.subheadline.weight(.bold))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Play best for this device")
                                                .font(.subheadline.weight(.bold))
                                            let subtitleParts = best.detectedBadges.prefix(3)
                                            Text(subtitleParts.isEmpty ? best.displayName : subtitleParts.joined(separator: " • "))
                                                .font(.caption2)
                                                .foregroundStyle(.white.opacity(0.85))
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(store.theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, 16)
                            }

                            HStack {
                                Text("\(filteredStreams.count) OF \(streams.count) STREAMS • \(sortBestFirst ? "BEST MATCH FIRST" : "DEFAULT ORDER")")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    sortBestFirst.toggle()
                                } label: {
                                    Label(sortBestFirst ? "Best match" : "Default", systemImage: "arrow.up.arrow.down")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(store.theme.elevated, in: Capsule())
                                }
                            }
                            .padding(.horizontal, 16)

                            Picker("Filter", selection: $filter) {
                                ForEach(StreamFilterOption.allCases) { opt in
                                    Text(opt.rawValue).tag(opt)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal, 16)
                        }
                        .padding(.vertical, 8)
                    }

                    if isLoading && streams.isEmpty {
                        Spacer()
                        ProgressView("Finding streams…")
                            .tint(store.theme.accent)
                        Spacer()
                    } else if filteredStreams.isEmpty {
                        Spacer()
                        ContentUnavailableView(
                            "No Matching Streams",
                            systemImage: "waveform.slash",
                            description: Text("Try another filter or add a stream addon in Settings → Addons.")
                        )
                        Spacer()
                    } else {
                        List(filteredStreams) { stream in
                            Button {
                                launchStream(stream)
                            } label: {
                                streamRow(stream)
                            }
                            .listRowBackground(store.theme.elevated)
                            .disabled(stream.playableURL == nil)
                        }
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle("Select Stream")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        WebSourcesView(initialQuery: title, targetMeta: meta)
                    } label: {
                        Image(systemName: "globe")
                    }
                }
                if isLoading && !streams.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        ProgressView()
                            .tint(store.theme.accent)
                    }
                }
            }
            .task {
                isLoading = true
                await store.fetchStreamsProgressive(
                    type: type,
                    id: streamId,
                    alternateId: alternateStreamId
                ) { updated in
                    streams = updated
                }
                isLoading = false
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func providerChip(title: String, value: String?) -> some View {
        let isSelected = selectedProvider == value
        return Button {
            selectedProvider = value
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .black : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? AnyShapeStyle(Color.white) : AnyShapeStyle(store.theme.elevated),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private func launchStream(_ stream: StreamItem) {
        guard let url = stream.playableURL else { return }
        let fallbacks = filteredStreams
            .compactMap(\.playableURL)
            .filter { $0 != url }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let resume = resumeSeconds ?? store.continueWatching.first {
            ($0.videoId ?? $0.meta.stableKey) == streamId
        }?.positionSeconds ?? 0
        let reqHeaders = stream.requestHeaders
        let badges = stream.detectedBadges
        let resolvedEpTitle: String? = {
            if let epT = episodeTitle, !epT.isEmpty { return epT }
            let prefix = " • "
            if let range = title.range(of: prefix), !title[range.upperBound...].hasPrefix("S") {
                return String(title[range.upperBound...])
            }
            return nil
        }()
        let cleanSubtitle: String? = {
            if let s = season, let e = episode {
                if let epT = resolvedEpTitle, !epT.isEmpty {
                    return "S\(s) E\(e) • \(epT)"
                }
                return "S\(s) E\(e)"
            }
            return meta.releaseInfo
        }()
        let resolvedLogo: URL? = {
            if let logoURL { return logoURL }
            if let url = meta.logoURL { return url }

            if meta.id.hasPrefix("tt") {
                return URL(string: "https://images.metahub.space/logo/medium/\(meta.id)/img")
            }
            return nil
        }()
        let nextEpSub: String? = {
            guard let s = nextEpisode?.season, let e = nextEpisode?.episode else { return nil }
            return "S\(s) E\(e)"
        }()
        dismiss()
        Task {
            try? await Task.sleep(nanoseconds: 100_000_000)
            await MainActor.run {
                store.startPlayback(
                    title: meta.name,
                    subtitle: cleanSubtitle,
                    episodeTitle: resolvedEpTitle,
                    episodeOverview: episodeOverview ?? meta.description,
                    logoURL: resolvedLogo,
                    url: url,
                    headers: reqHeaders,
                    fallbackURLs: Array(fallbacks.prefix(5)),
                    qualityBadges: badges,
                    meta: meta,
                    videoId: streamId,
                    season: season,
                    episode: episode,
                    resumePosition: resume,
                    nextEpisodeTitle: nextEpisode?.displayTitle,
                    nextEpisodeSubtitle: nextEpSub,
                    nextEpisodeVideoId: nextEpisodeStreamId,
                    nextEpisodeSeason: nextEpisode?.season,
                    nextEpisodeNumber: nextEpisode?.episode,
                    nextEpisodeThumbnailURL: nextEpisode?.thumbnailURL
                )
            }
        }
    }

    private func streamHealthColor(_ stream: StreamItem) -> Color {
        let info = (stream.displayName + " " + stream.displayDescription).lowercased()
        let isVeryHeavy = info.contains("remux") || info.contains("80 gb") || info.contains("70 gb") || info.contains("60 gb")
        if stream.isCached && !isVeryHeavy {
            return .green
        }
        if stream.isCached || info.contains("1080p") || info.contains("720p") {
            return .yellow
        }
        return .red
    }

    private func streamRow(_ stream: StreamItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                let health = streamHealthColor(stream)
                Circle()
                    .fill(health)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel(health == .green ? "Fast stream" : (health == .yellow ? "Moderate stream" : "Heavy or uncached stream"))
                Text(stream.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                if let addon = stream.addonName {
                    Text(addon)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                if store.showDownloadButton, let dlURL = stream.playableURL {
                    let alreadySaved = store.isDownloaded(id: streamId)
                    let dlSubtitle: String? = {
                        if let s = season, let e = episode {
                            if let epT = episodeTitle, !epT.isEmpty { return "S\(s) E\(e) • \(epT)" }
                            return "S\(s) E\(e)"
                        }
                        return meta.releaseInfo
                    }()
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        store.startDownload(
                            title: meta.name,
                            subtitle: dlSubtitle,
                            meta: meta,
                            season: season,
                            episode: episode,
                            videoId: streamId,
                            url: dlURL,
                            headers: stream.requestHeaders
                        )
                    } label: {
                        Image(systemName: alreadySaved ? "checkmark.circle.fill" : "arrow.down.circle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(alreadySaved ? .green : store.theme.accent)
                    }
                    .buttonStyle(.borderless)
                }
            }

            if !stream.displayDescription.isEmpty {
                Text(stream.displayDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }

            if !stream.detectedBadges.isEmpty || store.isLastUsedStream(stream, contentKey: streamId) {
                HStack(spacing: 6) {
                    if store.isLastUsedStream(stream, contentKey: streamId) {
                        Text("Last Used")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white, in: Capsule())
                    }
                    ForEach(stream.detectedBadges, id: \.self) { badge in
                        Text(badge)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(store.theme.accent.opacity(0.28), in: Capsule())
                    }
                }
            }

            if stream.playableURL == nil {
                Text("Requires debrid or external torrent client")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
    }
}


// MARK: - Actor / Person Page

struct ActorDetailsView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let personId: Int?
    let name: String
    let role: String?
    let profileURL: URL?

    @State private var profile: TMDBPersonProfile?
    @State private var isLoading: Bool = true
    @State private var expandBio: Bool = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 16) {
                        Group {
                            if let url = profile?.profileURL ?? profileURL {
                                AsyncImage(url: url) { phase in
                                    switch phase {
                                    case .success(let img):
                                        img.resizable().scaledToFill()
                                    default:
                                        Circle().fill(Color.white.opacity(0.12))
                                    }
                                }
                            } else {
                                Circle().fill(Color.white.opacity(0.12))
                            }
                        }
                        .frame(width: 96, height: 96)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(profile?.name ?? name)
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                            if let dept = profile?.knownForDepartment ?? role, !dept.isEmpty {
                                Text(dept)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(store.theme.accent)
                            }
                            if let bday = profile?.birthday, !bday.isEmpty {
                                Text("Born \(bday)")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.68))
                            }
                            if let place = profile?.placeOfBirth, !place.isEmpty {
                                Text(place)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.68))
                                    .lineLimit(2)
                            }
                        }
                    }

                    if let bio = profile?.biography, !bio.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Biography")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(bio)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.84))
                                .lineLimit(expandBio ? nil : 4)
                            Button(expandBio ? "Show Less ▲" : "Show More ▾") {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    expandBio.toggle()
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.68))
                        }
                    }

                    if isLoading {
                        ProgressView("Loading filmography…")
                            .tint(store.theme.accent)
                    } else if let credits = profile?.credits, !credits.isEmpty {
                        let seenMatches = credits.filter { item in
                            store.isWatched(item) || store.isInLibrary(item)
                        }
                        if !seenMatches.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 6) {
                                    Image(systemName: "person.line.dotted.person.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(store.theme.accent)
                                    Text("Where You've Seen Them")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                    Text("\(seenMatches.count)")
                                        .font(.caption2.weight(.bold).monospacedDigit())
                                        .foregroundStyle(store.theme.accent)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(store.theme.accent.opacity(0.16), in: Capsule())
                                }
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 12) {
                                        ForEach(seenMatches) { item in
                                            NavigationLink {
                                                DetailsView(preview: item)
                                            } label: {
                                                PosterCardView(
                                                    item: item,
                                                    width: 104,
                                                    badgeText: store.isWatched(item) ? "WATCHED" : "SAVED",
                                                    isWatched: store.isWatched(item),
                                                    dimIfWatched: false
                                                )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Known For")
                                .font(.headline)
                                .foregroundStyle(.white)
                            LazyVGrid(columns: columns, spacing: 14) {
                                ForEach(credits) { item in
                                    NavigationLink {
                                        DetailsView(preview: item)
                                    } label: {
                                        PosterCardView(item: item, width: 106)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, store.activeSession != nil ? 132 : 90)
            }
            .xoTrackScrollCollapse()
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            isLoading = true
            if let personId {
                profile = await MetadataProviderService.shared.fetchPersonDetails(
                    personId: personId,
                    credential: store.tmdbAPIKey
                )
            }
            isLoading = false
        }
    }
}


// MARK: - Production Company Detail View

struct ProductionCompanyDetailView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let entity: ProductionEntity

    @State private var detail: MetadataProviderService.TMDBCompanyDetail?
    @State private var popularMovies: [MetaPreview] = []
    @State private var topRatedMovies: [MetaPreview] = []
    @State private var popularSeries: [MetaPreview] = []
    @State private var isLoading: Bool = true
    @State private var showTimelineMode: Bool = false

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    ZStack(alignment: .bottomLeading) {
                        if let raw = popularMovies.first?.background ?? popularMovies.first?.poster,
                           let url = URL(string: raw) {
                            AsyncImage(url: url) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    Rectangle().fill(store.theme.elevated)
                                }
                            }
                            .frame(height: 220)
                            .frame(maxWidth: .infinity)
                            .clipped()
                            .mask(
                                LinearGradient(
                                    colors: [.black, .black.opacity(0.55), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        } else {
                            Color(hex: 0x12141B).frame(height: 180)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Production Company")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.75))

                            if let logoURL = detail?.logoURL ?? entity.logoURL {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color.white.opacity(0.94))
                                    AsyncImage(url: logoURL) { phase in
                                        if case .success(let img) = phase {
                                            img.resizable().scaledToFit().padding(10)
                                        }
                                    }
                                }
                                .frame(width: 150, height: 64)
                            }

                            Text(detail?.name ?? entity.name)
                                .font(.title2.bold())
                                .foregroundStyle(.white)

                            let subParts = [detail?.originCountry, detail?.headquarters].compactMap { $0?.isEmpty == false ? $0 : nil }
                            if !subParts.isEmpty {
                                Text(subParts.joined(separator: " • "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                    }

                    if isLoading {
                        ProgressView("Loading catalog…")
                            .tint(store.theme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)
                    } else {
                        let allUnique: [MetaPreview] = {
                            var seen = Set<String>()
                            var out: [MetaPreview] = []
                            for item in (popularMovies + topRatedMovies + popularSeries) {
                                if seen.insert(item.stableKey).inserted { out.append(item) }
                            }
                            return out
                        }()
                        if !allUnique.isEmpty {
                            let watchedCount = allUnique.filter { store.isWatched($0) }.count
                            let ratings = allUnique.compactMap { Double($0.imdbRating ?? "") }.filter { $0 > 0 }
                            let avgRating = ratings.isEmpty ? nil : ratings.reduce(0, +) / Double(ratings.count)
                            let pct = Double(watchedCount) / Double(allUnique.count)

                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Label("Deep Dive Progress", systemImage: "timeline.selection")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                    Spacer()
                                    if let avgRating {
                                        Text(String(format: "Avg ★ %.1f", avgRating))
                                            .font(.caption2.weight(.bold).monospacedDigit())
                                            .foregroundStyle(.yellow)
                                    }
                                    Text("\(watchedCount)/\(allUnique.count)")
                                        .font(.caption2.weight(.bold).monospacedDigit())
                                        .foregroundStyle(store.theme.accent)
                                }

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.white.opacity(0.14))
                                        Capsule()
                                            .fill(store.theme.accent)
                                            .frame(width: max(watchedCount > 0 ? 8 : 0, geo.size.width * pct))
                                    }
                                }
                                .frame(height: 5)

                                Picker("View", selection: $showTimelineMode) {
                                    Text("Shelves").tag(false)
                                    Text("Chronological Timeline").tag(true)
                                }
                                .pickerStyle(.segmented)
                            }
                            .padding(14)
                            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .padding(.horizontal, 16)
                        }

                        if showTimelineMode {
                            let timeline = (popularMovies + topRatedMovies + popularSeries)
                                .reduce(into: [MetaPreview]()) { acc, item in
                                    if !acc.contains(where: { $0.stableKey == item.stableKey }) { acc.append(item) }
                                }
                                .sorted {
                                    (Int(($0.releaseInfo ?? "").prefix(4)) ?? 9999) < (Int(($1.releaseInfo ?? "").prefix(4)) ?? 9999)
                                }
                            if !timeline.isEmpty {
                                companyShelf(title: "Release Timeline", items: timeline)
                            }
                        } else {
                            if !popularMovies.isEmpty {
                                companyShelf(title: "Movies • Popular", items: popularMovies)
                            }
                            if !topRatedMovies.isEmpty {
                                companyShelf(title: "Movies • Top Rated", items: topRatedMovies)
                            }
                            if !popularSeries.isEmpty {
                                companyShelf(title: "Series • Popular", items: popularSeries)
                            }
                        }
                    }
                }
                .padding(.bottom, 96)
            }
            .ignoresSafeArea(edges: .top)
        }
        .navigationTitle(entity.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task {
            isLoading = true
            let cred = store.tmdbEnabled ? store.tmdbAPIKey : ""
            let res = await MetadataProviderService.shared.fetchCompanyPage(
                companyId: entity.id,
                credential: cred,
                language: store.tmdbLanguage
            )
            detail = res.detail
            popularMovies = res.popularMovies
            topRatedMovies = res.topRatedMovies
            popularSeries = res.popularSeries
            isLoading = false
        }
    }

    private func companyShelf(title: String, items: [MetaPreview]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink {
                            DetailsView(preview: item)
                        } label: {
                            PosterCardView(
                                item: item,
                                width: CGFloat(store.posterCardWidth),
                                isWatched: store.isWatched(item),
                                dimIfWatched: store.dimWatchedOnHome
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
}


// MARK: - Spotlight Focus (Ken Burns Drift)

private struct SpotlightDriftModifier: ViewModifier {
    let enabled: Bool
    @State private var drifted: Bool = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(enabled && drifted ? 1.06 : 1.0)
            .offset(x: enabled && drifted ? -6 : 0, y: enabled && drifted ? -4 : 0)
            .onAppear {
                guard enabled else { return }
                withAnimation(.easeInOut(duration: 12.0).repeatForever(autoreverses: true)) {
                    drifted = true
                }
            }
            .onChange(of: enabled) { _, isOn in
                if isOn {
                    withAnimation(.easeInOut(duration: 12.0).repeatForever(autoreverses: true)) {
                        drifted = true
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.35)) {
                        drifted = false
                    }
                }
            }
    }
}

extension View {
    func xoSpotlightDrift(enabled: Bool) -> some View {
        modifier(SpotlightDriftModifier(enabled: enabled))
    }
}

private struct DetailPopGestureEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> PopGestureController {
        PopGestureController()
    }

    func updateUIViewController(_ uiViewController: PopGestureController, context: Context) {}

    final class PopGestureController: UIViewController {
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            enablePopGesture()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            enablePopGesture()
        }

        private func enablePopGesture() {
            guard let nav = navigationController else { return }
            nav.interactivePopGestureRecognizer?.isEnabled = nav.viewControllers.count > 1
            nav.interactivePopGestureRecognizer?.delegate = nil
        }
    }
}
