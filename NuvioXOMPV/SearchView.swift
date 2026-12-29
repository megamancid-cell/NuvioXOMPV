import SwiftUI

private struct SearchMoodPreset: Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String
    let mediaType: String
    let genreIds: [Int]
    let maxRuntime: Int?
    let minVote: Double?
    let keywords: [String]

    static let all: [SearchMoodPreset] = [
        SearchMoodPreset(
            id: "mind-bending",
            title: "Mind-Bending",
            icon: "brain.head.profile",
            mediaType: "movie",
            genreIds: [878, 9648],
            maxRuntime: nil,
            minVote: 7.0,
            keywords: ["sci-fi", "science fiction", "mystery", "thriller"]
        ),
        SearchMoodPreset(
            id: "cozy",
            title: "Cozy Night In",
            icon: "cup.and.saucer.fill",
            mediaType: "movie",
            genreIds: [35, 10749],
            maxRuntime: nil,
            minVote: 6.5,
            keywords: ["comedy", "romance", "family", "drama"]
        ),
        SearchMoodPreset(
            id: "edge-of-seat",
            title: "Edge of Your Seat",
            icon: "bolt.fill",
            mediaType: "movie",
            genreIds: [53, 28],
            maxRuntime: nil,
            minVote: 6.8,
            keywords: ["thriller", "action", "crime"]
        ),
        SearchMoodPreset(
            id: "quick-watch",
            title: "Quick Watch",
            icon: "timer",
            mediaType: "movie",
            genreIds: [],
            maxRuntime: 95,
            minVote: 6.8,
            keywords: ["comedy", "animation", "horror", "action"]
        ),
        SearchMoodPreset(
            id: "sci-fi-noir",
            title: "Sci-Fi Noir",
            icon: "moon.stars.fill",
            mediaType: "movie",
            genreIds: [878, 80],
            maxRuntime: nil,
            minVote: 6.8,
            keywords: ["sci-fi", "science fiction", "crime", "mystery"]
        ),
        SearchMoodPreset(
            id: "laugh",
            title: "Laugh Out Loud",
            icon: "face.smiling.fill",
            mediaType: "movie",
            genreIds: [35],
            maxRuntime: nil,
            minVote: 6.8,
            keywords: ["comedy"]
        )
    ]
}

private struct SearchEraOption: Identifiable, Equatable {
    let id: String
    let label: String
    let startYear: Int
    let endYear: Int

    static let all: [SearchEraOption] = [
        SearchEraOption(id: "2020s", label: "2020s", startYear: 2020, endYear: 2029),
        SearchEraOption(id: "2010s", label: "2010s", startYear: 2010, endYear: 2019),
        SearchEraOption(id: "2000s", label: "2000s", startYear: 2000, endYear: 2009),
        SearchEraOption(id: "90s", label: "90s", startYear: 1990, endYear: 1999),
        SearchEraOption(id: "80s", label: "80s", startYear: 1980, endYear: 1989)
    ]
}

struct SearchView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let namespace: Namespace.ID

    @AppStorage("xo.searchHistoryRaw") private var searchHistoryRaw: String = ""
    @State private var query: String = ""
    @State private var selectedType: String? = nil
    @State private var selectedGenre: String? = nil
    @State private var selectedYear: String? = nil
    @State private var results: [MetaPreview] = []
    @State private var isSearching: Bool = false
    @State private var searchTask: Task<Void, Never>?

    // Discovery state
    @State private var selectedMood: SearchMoodPreset? = nil
    @State private var moodResults: [MetaPreview] = []
    @State private var isLoadingMood: Bool = false

    @State private var trendingItems: [MetaPreview] = []
    @State private var newThisWeekItems: [MetaPreview] = []
    @State private var becauseSeedItem: MetaPreview? = nil
    @State private var becauseItems: [MetaPreview] = []
    @State private var hasLoadedDiscovery: Bool = false

    @State private var selectedProvider: StreamingServiceCard? = nil
    @State private var selectedEra: SearchEraOption? = nil
    @State private var browseResults: [MetaPreview] = []
    @State private var isLoadingBrowse: Bool = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]
    private let genreOptions = ["Action", "Comedy", "Drama", "Horror", "Sci-Fi", "Thriller", "Animation", "Romance"]
    private let yearOptions = ["2026", "2025", "2024", "2020s", "2010s", "Classic"]

    private var tmdbCredential: String {
        store.tmdbEnabled ? store.tmdbAPIKey : ""
    }

    private var localCatalogPool: [MetaPreview] {
        var seen = Set<String>()
        var combined: [MetaPreview] = []
        for item in store.heroItems + store.homeSections.flatMap(\.items) {
            if seen.insert(item.stableKey).inserted {
                combined.append(item)
            }
        }
        return combined
    }

    private var searchHistory: [String] {
        guard let data = searchHistoryRaw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }

    private func addSearchHistory(_ term: String) {
        let cleaned = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 2 else { return }
        var list = searchHistory.filter { $0.caseInsensitiveCompare(cleaned) != .orderedSame }
        list.insert(cleaned, at: 0)
        if list.count > 12 { list = Array(list.prefix(12)) }
        if let data = try? JSONEncoder().encode(list), let str = String(data: data, encoding: .utf8) {
            searchHistoryRaw = str
        }
    }

    private func removeSearchHistory(_ term: String) {
        let list = searchHistory.filter { $0 != term }
        if let data = try? JSONEncoder().encode(list), let str = String(data: data, encoding: .utf8) {
            searchHistoryRaw = str
        }
    }

    private func clearSearchHistory() {
        searchHistoryRaw = ""
    }

    private var filteredResults: [MetaPreview] {
        results.filter { item in
            if let g = selectedGenre {
                let genres = (item.genres ?? []).map { $0.lowercased() }
                let target = g.lowercased()
                let matched = genres.contains { $0.contains(target) || (target == "sci-fi" && $0.contains("science fiction")) }
                if !matched { return false }
            }
            if let y = selectedYear {
                let rawYear = String((item.releaseInfo ?? "").prefix(4))
                guard let yr = Int(rawYear) else { return false }
                switch y {
                case "2026": if yr != 2026 { return false }
                case "2025": if yr != 2025 { return false }
                case "2024": if yr != 2024 { return false }
                case "2020s": if !(2020...2029).contains(yr) { return false }
                case "2010s": if !(2010...2019).contains(yr) { return false }
                case "Classic": if yr >= 2010 { return false }
                default: break
                }
            }
            return true
        }
    }

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            VStack(alignment: .leading, spacing: 0) {
                Text("Search")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 8)

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Movies, series, anime, or IMDb ID", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(.white)
                        .submitLabel(.search)
                        .onSubmit {
                            addSearchHistory(query)
                        }
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(store.theme.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.10), lineWidth: 0.8)
                )
                .padding(.horizontal, 16)

                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    moodChipBar
                } else {
                    filterBar
                }

                if isSearching {
                    Spacer()
                    ProgressView("Searching addons…")
                        .tint(store.theme.accent)
                        .frame(maxWidth: .infinity)
                    Spacer()
                } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    discoveryFeed
                } else if filteredResults.isEmpty {
                    Spacer()
                    ContentUnavailableView.search(text: query)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(filteredResults) { item in
                                NavigationLink {
                                    DetailsView(preview: item)
                                        .xoZoomTransition(id: "search-\(item.stableKey)", namespace: namespace)
                                } label: {
                                    PosterCardView(
                                        item: item,
                                        width: 104,
                                        isWatched: store.isWatched(item),
                                        dimIfWatched: store.dimWatchedOnHome
                                    )
                                    .xoMatchedSource(id: "search-\(item.stableKey)", namespace: namespace)
                                }
                                .buttonStyle(.plain)
                                .simultaneousGesture(TapGesture().onEnded {
                                    addSearchHistory(query)
                                })
                            }
                        }
                        .padding(16)
                        .padding(.bottom, 100)
                    }
                    .xoTrackScrollCollapse()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: query) { _, newValue in
            triggerSearch(newValue)
        }
        .onChange(of: selectedType) { _, _ in
            triggerSearch(query)
        }
        .task {
            await loadDiscoveryIfNeeded()
        }
    }

    // MARK: - Mood & Vibe Chips

    private var moodChipBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SearchMoodPreset.all) { mood in
                    let isSelected = selectedMood == mood
                    Button {
                        withAnimation(.snappy(duration: 0.24)) {
                            if isSelected {
                                selectedMood = nil
                                moodResults = []
                            } else {
                                selectedMood = mood
                            }
                        }
                        if !isSelected {
                            Task { await loadMoodResults(for: mood) }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mood.icon)
                                .font(.caption2.weight(.semibold))
                            Text(mood.title)
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.86))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? store.theme.accent.opacity(0.26) : Color.white.opacity(0.08),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? store.theme.accent : Color.white.opacity(0.18), lineWidth: isSelected ? 1.2 : 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    // MARK: - Discovery Feed

    private var discoveryFeed: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                if !searchHistory.isEmpty {
                    recentSearchesSection
                }

                if let mood = selectedMood {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: mood.title, trailing: "Clear") {
                            withAnimation(.snappy) {
                                selectedMood = nil
                                moodResults = []
                            }
                        }
                        if isLoadingMood {
                            ProgressView()
                                .tint(store.theme.accent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 20)
                        } else if moodResults.isEmpty {
                            Text("No matches found for \(mood.title).")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 16)
                        } else {
                            posterGrid(items: Array(moodResults.prefix(12)), idPrefix: "mood-\(mood.id)")
                        }
                    }
                }

                if !trendingItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Trending Tonight")
                        posterCarousel(items: trendingItems, idPrefix: "trending")
                    }
                }

                if !newThisWeekItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "New This Week")
                        posterCarousel(items: newThisWeekItems, idPrefix: "newweek", badge: "NEW")
                    }
                }

                if !becauseItems.isEmpty {
                    let headerTitle: String = {
                        if let seed = becauseSeedItem {
                            return "Because You Watched \(seed.name)"
                        }
                        return "Picked From Your Library"
                    }()
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: headerTitle)
                        posterCarousel(items: becauseItems, idPrefix: "because")
                    }
                }

                browseByServiceAndEraSection
            }
            .padding(.top, 4)
            .padding(.bottom, 118)
        }
        .xoTrackScrollCollapse()
    }

    private func discoverySectionHeader(title: String, trailing: String? = nil, onTrailing: (() -> Void)? = nil) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                if let trailing, let onTrailing {
                    Button(trailing, action: onTrailing)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(store.theme.accent)
                }
            }
            Capsule()
                .fill(store.theme.accent)
                .frame(width: 28, height: 3)
        }
        .padding(.horizontal, 16)
    }

    private func posterCarousel(items: [MetaPreview], idPrefix: String, badge: String? = nil) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(items) { item in
                    NavigationLink {
                        DetailsView(preview: item)
                            .xoZoomTransition(id: "disc-\(idPrefix)-\(item.stableKey)", namespace: namespace)
                    } label: {
                        PosterCardView(
                            item: item,
                            width: 112,
                            badgeText: badge,
                            isWatched: store.isWatched(item),
                            dimIfWatched: store.dimWatchedOnHome
                        )
                        .xoMatchedSource(id: "disc-\(idPrefix)-\(item.stableKey)", namespace: namespace)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func posterGrid(items: [MetaPreview], idPrefix: String) -> some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(items) { item in
                NavigationLink {
                    DetailsView(preview: item)
                        .xoZoomTransition(id: "disc-\(idPrefix)-\(item.stableKey)", namespace: namespace)
                } label: {
                    PosterCardView(
                        item: item,
                        width: 104,
                        isWatched: store.isWatched(item),
                        dimIfWatched: store.dimWatchedOnHome
                    )
                    .xoMatchedSource(id: "disc-\(idPrefix)-\(item.stableKey)", namespace: namespace)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Browse by Streaming Service + Era

    private var browseByServiceAndEraSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            discoverySectionHeader(
                title: "Browse by Service & Era",
                trailing: (selectedProvider != nil || selectedEra != nil) ? "Reset" : nil
            ) {
                withAnimation(.snappy) {
                    selectedProvider = nil
                    selectedEra = nil
                    browseResults = []
                }
            }

            // Streaming service pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.streamingServices) { service in
                        let isSelected = selectedProvider?.id == service.id
                        Button {
                            withAnimation(.snappy(duration: 0.22)) {
                                selectedProvider = isSelected ? nil : service
                            }
                            Task { await loadBrowseResults() }
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: service.primaryHex))
                                    .frame(width: 8, height: 8)
                                Text(service.name)
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.9))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? Color.white : Color.white.opacity(0.08),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isSelected ? Color.white : Color.white.opacity(0.14), lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }

            // Era pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SearchEraOption.all) { era in
                        let isSelected = selectedEra == era
                        Button {
                            withAnimation(.snappy(duration: 0.22)) {
                                selectedEra = isSelected ? nil : era
                            }
                            Task { await loadBrowseResults() }
                        } label: {
                            Text(era.label)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : .white.opacity(0.78))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(
                                    isSelected ? store.theme.accent.opacity(0.28) : Color.white.opacity(0.06),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(isSelected ? store.theme.accent : Color.white.opacity(0.14), lineWidth: isSelected ? 1.1 : 0.7)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }

            if selectedProvider != nil || selectedEra != nil {
                if isLoadingBrowse {
                    ProgressView()
                        .tint(store.theme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                } else if browseResults.isEmpty {
                    Text("No titles found for this service & era combination.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                } else {
                    posterGrid(items: Array(browseResults.prefix(15)), idPrefix: "browse")
                }
            }
        }
    }

    private var recentSearchesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Recent Searches")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Button("Clear") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        clearSearchHistory()
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(store.theme.accent)
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(searchHistory, id: \.self) { term in
                        HStack(spacing: 6) {
                            Button {
                                query = term
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(term)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.white)
                                }
                            }
                            Button {
                                removeSearchHistory(term)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(store.theme.card, in: Capsule())
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Search Filters

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "All", type: nil)
                filterChip(title: "Movies", type: "movie")
                filterChip(title: "Series", type: "series")
                filterChip(title: "Anime", type: "anime")

                Menu {
                    Button("All Genres") { selectedGenre = nil }
                    Divider()
                    ForEach(genreOptions, id: \.self) { genre in
                        Button {
                            selectedGenre = genre
                        } label: {
                            if selectedGenre == genre {
                                Label(genre, systemImage: "checkmark")
                            } else {
                                Text(genre)
                            }
                        }
                    }
                } label: {
                    Label(selectedGenre ?? "Genre", systemImage: "tag")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(selectedGenre != nil ? .black : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            selectedGenre != nil ? AnyShapeStyle(Color.white) : AnyShapeStyle(store.theme.card),
                            in: Capsule()
                        )
                }

                Menu {
                    Button("All Years") { selectedYear = nil }
                    Divider()
                    ForEach(yearOptions, id: \.self) { yr in
                        Button {
                            selectedYear = yr
                        } label: {
                            if selectedYear == yr {
                                Label(yr, systemImage: "checkmark")
                            } else {
                                Text(yr)
                            }
                        }
                    }
                } label: {
                    Label(selectedYear ?? "Year", systemImage: "calendar")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(selectedYear != nil ? .black : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            selectedYear != nil ? AnyShapeStyle(Color.white) : AnyShapeStyle(store.theme.card),
                            in: Capsule()
                        )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private func filterChip(title: String, type: String?) -> some View {
        let isSelected = selectedType == type
        return Button {
            withAnimation(.snappy) {
                selectedType = type
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? .black : .white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    isSelected ? AnyShapeStyle(Color.white) : AnyShapeStyle(store.theme.card),
                    in: Capsule()
                )
        }
    }

    // MARK: - Data Loaders

    private func loadDiscoveryIfNeeded() async {
        guard !hasLoadedDiscovery else { return }
        hasLoadedDiscovery = true

        let cred = tmdbCredential
        let lang = store.tmdbLanguage
        let seed = store.continueWatching.first?.meta ?? store.libraryItems.first
        becauseSeedItem = seed

        if !cred.isEmpty {
            async let trendingTask = MetadataProviderService.shared.fetchTrendingToday(credential: cred, language: lang)
            async let newWeekTask = MetadataProviderService.shared.fetchNewThisWeek(credential: cred, language: lang)
            async let recTask: [MetaPreview] = {
                guard let seed else { return [] }
                return await MetadataProviderService.shared.fetchRecommendations(for: seed, credential: cred, language: lang)
            }()

            let (liveTrending, liveNew, liveRecs) = await (trendingTask, newWeekTask, recTask)
            if !liveTrending.isEmpty {
                trendingItems = Array(liveTrending.prefix(15))
            }
            if !liveNew.isEmpty {
                newThisWeekItems = Array(liveNew.prefix(15))
            }
            if !liveRecs.isEmpty {
                becauseItems = Array(liveRecs.prefix(15))
            }
        }

        // Graceful fallbacks from loaded Home catalogs when TMDB key isn't set or returns empty
        let pool = localCatalogPool
        if trendingItems.isEmpty {
            trendingItems = Array(pool.prefix(14))
        }
        if newThisWeekItems.isEmpty {
            let sortedByYear = pool.sorted {
                let y1 = Int(($0.releaseInfo ?? "").prefix(4)) ?? 0
                let y2 = Int(($1.releaseInfo ?? "").prefix(4)) ?? 0
                return y1 > y2
            }
            newThisWeekItems = Array(sortedByYear.prefix(14))
        }
        if becauseItems.isEmpty, let seed {
            let seedGenres = Set((seed.genres ?? []).map { $0.lowercased() })
            let matched = pool.filter { candidate in
                guard candidate.stableKey != seed.stableKey else { return false }
                if seedGenres.isEmpty { return candidate.type == seed.type }
                return (candidate.genres ?? []).contains { seedGenres.contains($0.lowercased()) }
            }
            becauseItems = Array(matched.prefix(12))
        }
    }

    private func loadMoodResults(for mood: SearchMoodPreset) async {
        isLoadingMood = true
        defer { isLoadingMood = false }
        let cred = tmdbCredential
        if !cred.isEmpty {
            let items = await MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: mood.mediaType,
                genreIds: mood.genreIds,
                maxRuntime: mood.maxRuntime,
                minVoteAverage: mood.minVote,
                sortBy: "popularity.desc",
                credential: cred,
                language: store.tmdbLanguage
            )
            if !items.isEmpty {
                moodResults = items
                return
            }
        }
        // Fallback filter against loaded Home catalogs
        moodResults = localCatalogPool.filter { item in
            let genres = (item.genres ?? []).map { $0.lowercased() }
            return mood.keywords.contains { kw in genres.contains { $0.contains(kw) } }
        }
    }

    private func loadBrowseResults() async {
        guard selectedProvider != nil || selectedEra != nil else {
            browseResults = []
            return
        }
        isLoadingBrowse = true
        defer { isLoadingBrowse = false }
        let cred = tmdbCredential
        let range = selectedEra.map { ($0.startYear, $0.endYear) }
        if !cred.isEmpty {
            let items = await MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                providerId: selectedProvider?.tmdbProviderId,
                yearRange: range,
                sortBy: "popularity.desc",
                credential: cred,
                language: store.tmdbLanguage
            )
            if !items.isEmpty {
                browseResults = items
                return
            }
        }
        // Fallback filter against loaded Home catalogs by era
        browseResults = localCatalogPool.filter { item in
            guard let range else { return true }
            let rawYear = String((item.releaseInfo ?? "").prefix(4))
            guard let yr = Int(rawYear) else { return false }
            return yr >= range.0 && yr <= range.1
        }
    }

    private func triggerSearch(_ text: String) {
        searchTask?.cancel()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            isSearching = false
            return
        }

        isSearching = results.isEmpty
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled else { return }
            await store.searchProgressive(query: trimmed, typeFilter: selectedType) { batch in
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    results = batch
                    if !batch.isEmpty {
                        isSearching = false
                    }
                }
            }
            guard !Task.isCancelled else { return }
            isSearching = false
            if !results.isEmpty {
                addSearchHistory(trimmed)
            }
        }
    }
}
