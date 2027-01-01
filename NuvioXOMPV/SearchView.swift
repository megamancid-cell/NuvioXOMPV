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
        ),
        SearchMoodPreset(
            id: "true-story",
            title: "Based on a True Story",
            icon: "doc.text.fill",
            mediaType: "movie",
            genreIds: [99, 36],
            maxRuntime: nil,
            minVote: 7.0,
            keywords: ["documentary", "history", "biography"]
        ),
        SearchMoodPreset(
            id: "late-night-chills",
            title: "Late-Night Chills",
            icon: "moon.haze.fill",
            mediaType: "movie",
            genreIds: [27, 9648, 53],
            maxRuntime: nil,
            minVote: 6.5,
            keywords: ["horror", "mystery", "thriller"]
        ),
        SearchMoodPreset(
            id: "hidden-gems",
            title: "Hidden Gems",
            icon: "sparkles",
            mediaType: "movie",
            genreIds: [],
            maxRuntime: nil,
            minVote: 7.5,
            keywords: ["drama", "indie", "mystery", "thriller"]
        ),
        SearchMoodPreset(
            id: "binge-series",
            title: "Binge-Worthy Series",
            icon: "tv.fill",
            mediaType: "series",
            genreIds: [18, 80, 10765],
            maxRuntime: nil,
            minVote: 7.5,
            keywords: ["drama", "crime", "sci-fi", "thriller"]
        ),
        SearchMoodPreset(
            id: "comfort-rewatch",
            title: "Comfort Rewatch",
            icon: "heart.fill",
            mediaType: "movie",
            genreIds: [10751, 16, 35],
            maxRuntime: nil,
            minVote: 7.0,
            keywords: ["family", "animation", "comedy", "adventure"]
        ),
        SearchMoodPreset(
            id: "epic-worlds",
            title: "Epic Worlds",
            icon: "globe.americas.fill",
            mediaType: "movie",
            genreIds: [14, 12],
            maxRuntime: nil,
            minVote: 7.0,
            keywords: ["fantasy", "adventure", "sci-fi"]
        ),
        SearchMoodPreset(
            id: "heist-crime",
            title: "Heist & Crime",
            icon: "lock.open.fill",
            mediaType: "movie",
            genreIds: [80, 53],
            maxRuntime: nil,
            minVote: 7.0,
            keywords: ["crime", "thriller", "action"]
        ),
        SearchMoodPreset(
            id: "slow-burn",
            title: "Slow Burn",
            icon: "flame.fill",
            mediaType: "movie",
            genreIds: [18, 9648],
            maxRuntime: nil,
            minVote: 7.2,
            keywords: ["drama", "mystery"]
        ),
        SearchMoodPreset(
            id: "anime-picks",
            title: "Anime",
            icon: "wand.and.stars",
            mediaType: "series",
            genreIds: [16],
            maxRuntime: nil,
            minVote: 7.2,
            keywords: ["anime", "animation"]
        ),
        SearchMoodPreset(
            id: "mini-series",
            title: "Mini-Series",
            icon: "rectangle.stack.fill",
            mediaType: "series",
            genreIds: [18, 9648],
            maxRuntime: nil,
            minVote: 7.5,
            keywords: ["mini", "limited", "drama", "mystery"]
        )
    ]
}

private struct SearchEraOption: Identifiable, Equatable {
    let id: String
    let label: String
    let startYear: Int
    let endYear: Int

    static let all: [SearchEraOption] = [
        SearchEraOption(id: "2026", label: "2026", startYear: 2026, endYear: 2026),
        SearchEraOption(id: "2025", label: "2025", startYear: 2025, endYear: 2025),
        SearchEraOption(id: "2024", label: "2024", startYear: 2024, endYear: 2024),
        SearchEraOption(id: "new", label: "New Releases", startYear: 2025, endYear: 2026),
        SearchEraOption(id: "2020s", label: "2020s", startYear: 2020, endYear: 2029),
        SearchEraOption(id: "2010s", label: "2010s", startYear: 2010, endYear: 2019),
        SearchEraOption(id: "2000s", label: "2000s", startYear: 2000, endYear: 2009),
        SearchEraOption(id: "90s", label: "90s", startYear: 1990, endYear: 1999),
        SearchEraOption(id: "80s", label: "80s", startYear: 1980, endYear: 1989),
        SearchEraOption(id: "70s", label: "70s", startYear: 1970, endYear: 1979),
        SearchEraOption(id: "classic", label: "Classic (<1970)", startYear: 1920, endYear: 1969)
    ]
}

private enum SearchQuickPill: String, CaseIterable, Identifiable {
    case moviesOnly = "Movies Only"
    case seriesOnly = "Series Only"
    case anime = "Anime"
    case newReleases = "New Releases"
    case actionThriller = "Action & Thriller"
    case sciFiFantasy = "Sci-Fi & Fantasy"
    case comedy = "Comedy"
    case horror = "Horror"
    case mysteryCrime = "Mystery & Crime"
    case romance = "Romance"
    case documentaries = "Documentaries"
    case familyKids = "Family & Kids"
    case under90m = "Under 90m"
    case under2h = "Under 2h"
    case epics = "Epics (2h+)"
    case topRated = "Top Rated (7.5+)"
    case eliteRated = "8.0+ Only"
    case hiddenGems = "Hidden Gems"
    case unwatched = "Unwatched"
    case notInLibrary = "Not in Library"
    var id: String { rawValue }

    func movieGenreIds() -> [Int] {
        switch self {
        case .anime: return [16]
        case .actionThriller: return [28, 53]
        case .sciFiFantasy: return [878, 14]
        case .comedy: return [35]
        case .horror: return [27]
        case .mysteryCrime: return [9648, 80]
        case .romance: return [10749]
        case .documentaries: return [99]
        case .familyKids: return [10751, 16]
        default: return []
        }
    }

    func tvGenreIds() -> [Int] {
        switch self {
        case .anime: return [16]
        case .actionThriller: return [10759, 80]
        case .sciFiFantasy: return [10765]
        case .comedy: return [35]
        case .horror: return [9648]
        case .mysteryCrime: return [9648, 80]
        case .romance: return [18]
        case .documentaries: return [99]
        case .familyKids: return [10751, 10762]
        default: return []
        }
    }

    var keywords: [String] {
        switch self {
        case .anime: return ["anime", "animation"]
        case .actionThriller: return ["action", "thriller"]
        case .sciFiFantasy: return ["sci-fi", "science fiction", "fantasy"]
        case .comedy: return ["comedy"]
        case .horror: return ["horror"]
        case .mysteryCrime: return ["mystery", "crime"]
        case .romance: return ["romance"]
        case .documentaries: return ["documentary"]
        case .familyKids: return ["family", "kids", "animation"]
        default: return []
        }
    }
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
    @State private var topRatedItems: [MetaPreview] = []
    @State private var popularSeriesItems: [MetaPreview] = []
    @State private var hiddenGemItems: [MetaPreview] = []
    @State private var actionSciFiItems: [MetaPreview] = []
    @State private var comedyItems: [MetaPreview] = []
    @State private var horrorThrillerItems: [MetaPreview] = []
    @State private var animeItems: [MetaPreview] = []
    @State private var mysteryCrimeItems: [MetaPreview] = []
    @State private var romanceDramaItems: [MetaPreview] = []
    @State private var documentaryItems: [MetaPreview] = []
    @State private var ninetiesItems: [MetaPreview] = []
    @State private var twoThousandsItems: [MetaPreview] = []
    @State private var eightiesItems: [MetaPreview] = []
    @State private var peopleResults: [MetadataProviderService.SearchPersonResult] = []
    @State private var hasLoadedDiscovery: Bool = false

    @State private var selectedProvider: StreamingServiceCard? = nil
    @State private var selectedEra: SearchEraOption? = nil
    @State private var selectedQuickPills: Set<SearchQuickPill> = []
    @State private var browseResults: [MetaPreview] = []
    @State private var isLoadingBrowse: Bool = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]
    private let genreOptions = ["Action", "Adventure", "Animation", "Comedy", "Crime", "Documentary", "Drama", "Family", "Fantasy", "History", "Horror", "Music", "Mystery", "Romance", "Sci-Fi", "Thriller", "War", "Western"]
    private let yearOptions = ["2026", "2025", "2024", "2023", "2020s", "2010s", "2000s", "90s", "80s", "70s", "Classic"]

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

    private func parseRuntimeMinutes(_ raw: String?) -> Int? {
        guard let raw, !raw.isEmpty else { return nil }
        let lower = raw.lowercased()
        let digits = lower.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
        guard let first = digits.first else { return nil }
        if lower.contains("h"), digits.count >= 2 {
            return first * 60 + digits[1]
        }
        return first
    }

    private func passesQuickPills(_ item: MetaPreview, pills: Set<SearchQuickPill>) -> Bool {
        if pills.isEmpty { return true }
        let isMovie = item.type.lowercased() == "movie"
        let isSeries = item.type.lowercased() == "series" || item.type.lowercased() == "tv"
        if pills.contains(.moviesOnly) && !isMovie { return false }
        if pills.contains(.seriesOnly) && !isSeries { return false }
        if pills.contains(.newReleases) {
            let yr = Int((item.releaseInfo ?? "").prefix(4)) ?? 0
            if yr < 2025 { return false }
        }
        if pills.contains(.under90m) {
            if let mins = parseRuntimeMinutes(item.runtime), mins > 90 { return false }
        }
        if pills.contains(.under2h) {
            if let mins = parseRuntimeMinutes(item.runtime), mins > 120 { return false }
        }
        if pills.contains(.epics) {
            if let mins = parseRuntimeMinutes(item.runtime), mins < 120 { return false }
        }
        if let rawRating = item.imdbRating, let rating = Double(rawRating) {
            if pills.contains(.topRated) && rating < 7.5 { return false }
            if pills.contains(.hiddenGems) && rating < 7.4 { return false }
            if pills.contains(.eliteRated) && rating < 8.0 { return false }
        }
        let genrePills = pills.filter { !$0.keywords.isEmpty }
        if !genrePills.isEmpty, let itemGenres = item.genres, !itemGenres.isEmpty {
            let lowerGenres = itemGenres.map { $0.lowercased() }
            let matched = genrePills.contains { pill in
                pill.keywords.contains { kw in lowerGenres.contains { $0.contains(kw) } }
            }
            if !matched { return false }
        }
        if pills.contains(.unwatched) && store.isWatched(item) { return false }
        if pills.contains(.notInLibrary) && store.libraryItems.contains(where: { $0.stableKey == item.stableKey }) {
            return false
        }
        return true
    }

    private var filteredResults: [MetaPreview] {
        results.filter { item in
            if !passesQuickPills(item, pills: selectedQuickPills) { return false }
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
                case "2023": if yr != 2023 { return false }
                case "2020s": if !(2020...2029).contains(yr) { return false }
                case "2010s": if !(2010...2019).contains(yr) { return false }
                case "2000s": if !(2000...2009).contains(yr) { return false }
                case "90s": if !(1990...1999).contains(yr) { return false }
                case "80s": if !(1980...1989).contains(yr) { return false }
                case "70s": if !(1970...1979).contains(yr) { return false }
                case "Classic": if yr >= 1970 { return false }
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
                    quickPillBar
                } else {
                    filterBar
                    quickPillBar
                }

                if hasActiveFilters {
                    activeFilterSummaryBar
                }

                if isSearching {
                    ScrollView {
                        XOShimmerPosterGrid(count: 12, minWidth: 104)
                    }
                } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    discoveryFeed
                } else if filteredResults.isEmpty {
                    Spacer()
                    ContentUnavailableView.search(text: query)
                    Spacer()
                } else {
                    ScrollView {
                        if !peopleResults.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                discoverySectionHeader(title: "People")
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 12) {
                                        ForEach(peopleResults) { person in
                                            NavigationLink {
                                                ActorDetailsView(
                                                    personId: person.id,
                                                    name: person.name,
                                                    role: person.department,
                                                    profileURL: person.profileURL
                                                )
                                            } label: {
                                                VStack(spacing: 6) {
                                                    CachedAsyncImage(url: person.profileURL) { img in
                                                        img.resizable().scaledToFill()
                                                    } placeholder: {
                                                        Circle()
                                                            .fill(Color.white.opacity(0.08))
                                                            .overlay(
                                                                Image(systemName: "person.fill")
                                                                    .foregroundStyle(.white.opacity(0.45))
                                                            )
                                                    }
                                                    .frame(width: 66, height: 66)
                                                    .clipShape(Circle())
                                                    .overlay(
                                                        Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                                                    )
                                                    Text(person.name)
                                                        .font(.caption2.weight(.semibold))
                                                        .foregroundStyle(.white)
                                                        .lineLimit(1)
                                                        .frame(width: 74)
                                                }
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }
                            .padding(.top, 10)
                        }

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
                    .scrollDismissesKeyboard(.immediately)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 8).onChanged { _ in
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                    )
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

    private var quickPillBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(SearchQuickPill.allCases) { pill in
                    let isSelected = selectedQuickPills.contains(pill)
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            if isSelected {
                                selectedQuickPills.remove(pill)
                            } else {
                                if pill == .moviesOnly { selectedQuickPills.remove(.seriesOnly) }
                                if pill == .seriesOnly { selectedQuickPills.remove(.moviesOnly) }
                                if pill == .under90m { selectedQuickPills.remove(.under2h); selectedQuickPills.remove(.epics) }
                                if pill == .under2h { selectedQuickPills.remove(.under90m); selectedQuickPills.remove(.epics) }
                                if pill == .epics { selectedQuickPills.remove(.under90m); selectedQuickPills.remove(.under2h) }
                                if pill == .topRated { selectedQuickPills.remove(.eliteRated) }
                                if pill == .eliteRated { selectedQuickPills.remove(.topRated) }
                                selectedQuickPills.insert(pill)
                            }
                            XOHaptics.selection()
                        }
                        if query.trimmingCharacters(in: .whitespaces).isEmpty {
                            Task { await loadBrowseResults() }
                        }
                    } label: {
                        Text(pill.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.8))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.white : Color.white.opacity(0.06),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isSelected ? Color.white : Color.white.opacity(0.14), lineWidth: 0.7)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    // MARK: - Discovery Feed

    private var discoveryFeed: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 22) {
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
                            XOShimmerPosterRow(count: 6, width: 104)
                                .padding(.vertical, 4)
                        } else if moodResults.isEmpty {
                            Text("No matches found for \(mood.title).")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 16)
                        } else {
                            let filteredMood = moodResults.filter { passesQuickPills($0, pills: selectedQuickPills) }
                            if filteredMood.isEmpty {
                                Text("No matches for \(mood.title) with your active filters.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 16)
                            } else {
                                posterGrid(items: Array(filteredMood.prefix(60)), idPrefix: "mood-\(mood.id)")
                            }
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

                if !topRatedItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Top Rated Movies")
                        posterCarousel(items: topRatedItems, idPrefix: "toprated")
                    }
                }

                if !popularSeriesItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Popular Series")
                        posterCarousel(items: popularSeriesItems, idPrefix: "popseries")
                    }
                }

                if !hiddenGemItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Hidden Gems")
                        posterCarousel(items: hiddenGemItems, idPrefix: "hiddengems")
                    }
                }

                if !actionSciFiItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Action & Sci-Fi")
                        posterCarousel(items: actionSciFiItems, idPrefix: "actionscifi")
                    }
                }

                if !comedyItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Comedy Hits")
                        posterCarousel(items: comedyItems, idPrefix: "comedy")
                    }
                }

                if !horrorThrillerItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Horror & Thrillers")
                        posterCarousel(items: horrorThrillerItems, idPrefix: "horrorthriller")
                    }
                }

                if !animeItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Anime Picks")
                        posterCarousel(items: animeItems, idPrefix: "anime")
                    }
                }

                if !mysteryCrimeItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Mystery & Crime")
                        posterCarousel(items: mysteryCrimeItems, idPrefix: "mysterycrime")
                    }
                }

                if !romanceDramaItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Romance & Drama")
                        posterCarousel(items: romanceDramaItems, idPrefix: "romancedrama")
                    }
                }

                if !documentaryItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "Documentaries")
                        posterCarousel(items: documentaryItems, idPrefix: "docs")
                    }
                }

                studiosSpotlightRow

                if !twoThousandsItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "2000s Favorites")
                        posterCarousel(items: twoThousandsItems, idPrefix: "era2000s")
                    }
                }

                if !ninetiesItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "90s Essentials")
                        posterCarousel(items: ninetiesItems, idPrefix: "era90s")
                    }
                }

                if !eightiesItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        discoverySectionHeader(title: "80s Classics")
                        posterCarousel(items: eightiesItems, idPrefix: "era80s")
                    }
                }

                browseByServiceAndEraSection
            }
            .padding(.top, 4)
            .padding(.bottom, 118)
        }
        .scrollDismissesKeyboard(.immediately)
        .simultaneousGesture(
            DragGesture(minimumDistance: 8).onChanged { _ in
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        )
        .xoTrackScrollCollapse()
    }

    private var studiosSpotlightRow: some View {
        let studios: [ProductionEntity] = [
            ProductionEntity(id: 41077, name: "A24", logoPath: nil),
            ProductionEntity(id: 3, name: "Pixar", logoPath: nil),
            ProductionEntity(id: 10342, name: "Studio Ghibli", logoPath: nil),
            ProductionEntity(id: 420, name: "Marvel", logoPath: nil),
            ProductionEntity(id: 174, name: "Warner Bros.", logoPath: nil),
            ProductionEntity(id: 33, name: "Universal", logoPath: nil),
            ProductionEntity(id: 43, name: "Searchlight", logoPath: nil),
            ProductionEntity(id: 5, name: "Sony Pictures", logoPath: nil)
        ]
        return VStack(alignment: .leading, spacing: 10) {
            discoverySectionHeader(title: "Studios & Networks")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(studios) { studio in
                        NavigationLink {
                            ProductionCompanyDetailView(entity: studio)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "film.stack.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(store.theme.accent)
                                Text(studio.name)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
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
                trailing: (selectedProvider != nil || selectedEra != nil || !selectedQuickPills.isEmpty) ? "Reset" : nil
            ) {
                withAnimation(.snappy) {
                    selectedProvider = nil
                    selectedEra = nil
                    selectedQuickPills = []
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

            if selectedProvider != nil || selectedEra != nil || !selectedQuickPills.isEmpty {
                if isLoadingBrowse {
                    XOShimmerPosterRow(count: 6, width: 104)
                        .padding(.vertical, 4)
                } else if browseResults.isEmpty {
                    Text("No titles found for this service & era combination.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                } else {
                    posterGrid(items: Array(browseResults.prefix(120)), idPrefix: "browse")
                }
            }
        }
    }

    private var hasActiveFilters: Bool {
        selectedMood != nil || selectedProvider != nil || selectedEra != nil ||
        selectedType != nil || selectedGenre != nil || selectedYear != nil ||
        !selectedQuickPills.isEmpty
    }

    private var activeFilterCount: Int {
        var count = selectedQuickPills.count
        if selectedMood != nil { count += 1 }
        if selectedProvider != nil { count += 1 }
        if selectedEra != nil { count += 1 }
        if selectedType != nil { count += 1 }
        if selectedGenre != nil { count += 1 }
        if selectedYear != nil { count += 1 }
        return count
    }

    private var activeFilterResultLabel: String {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            return "\(filteredResults.count) result\(filteredResults.count == 1 ? "" : "s")"
        }
        if !selectedQuickPills.isEmpty || selectedProvider != nil || selectedEra != nil {
            if isLoadingBrowse { return "Updating results…" }
            return "\(browseResults.count) title\(browseResults.count == 1 ? "" : "s") • \(activeFilterCount) filter\(activeFilterCount == 1 ? "" : "s")"
        }
        if selectedMood != nil {
            if isLoadingMood { return "Finding matches…" }
            return "\(moodResults.count) match\(moodResults.count == 1 ? "" : "es")"
        }
        return "\(activeFilterCount) filter\(activeFilterCount == 1 ? "" : "s") active"
    }

    private func clearAllSearchFilters() {
        XOHaptics.light()
        withAnimation(.snappy(duration: 0.24)) {
            selectedMood = nil
            moodResults = []
            selectedProvider = nil
            selectedEra = nil
            selectedType = nil
            selectedGenre = nil
            selectedYear = nil
            selectedQuickPills.removeAll()
            browseResults = []
        }
    }

    private var activeFilterSummaryBar: some View {
        HStack(spacing: 10) {
            Text(activeFilterResultLabel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.75))
            Spacer()
            Button {
                clearAllSearchFilters()
            } label: {
                Label("Clear All", systemImage: "xmark.circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .transition(.opacity.combined(with: .move(edge: .top)))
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

            async let topRatedTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                minVoteAverage: 7.5,
                sortBy: "vote_average.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let popSeriesTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "series",
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let hiddenGemsTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                minVoteAverage: 7.4,
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let actionSciFiTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                genreIds: [28, 878],
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )

            let (liveTrending, liveNew, liveRecs, liveTopRated, livePopSeries, liveHidden, liveAction) = await (
                trendingTask, newWeekTask, recTask, topRatedTask, popSeriesTask, hiddenGemsTask, actionSciFiTask
            )
            if !liveTrending.isEmpty {
                trendingItems = Array(liveTrending.prefix(40))
            }
            if !liveNew.isEmpty {
                newThisWeekItems = Array(liveNew.prefix(40))
            }
            if !liveRecs.isEmpty {
                becauseItems = Array(liveRecs.prefix(40))
            }
            if !liveTopRated.isEmpty {
                topRatedItems = Array(liveTopRated.prefix(30))
            }
            if !livePopSeries.isEmpty {
                popularSeriesItems = Array(livePopSeries.prefix(30))
            }
            if !liveHidden.isEmpty {
                hiddenGemItems = Array(liveHidden.prefix(30))
            }
            if !liveAction.isEmpty {
                actionSciFiItems = Array(liveAction.prefix(30))
            }

            async let comedyTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                genreIds: [35],
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let horrorTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                genreIds: [27, 53],
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let animeTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "series",
                genreIds: [16],
                minVoteAverage: 7.2,
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let mysteryTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                genreIds: [9648, 80],
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let romanceTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                genreIds: [10749, 18],
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let docsTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                genreIds: [99],
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )

            let (liveComedy, liveHorror, liveAnime, liveMystery, liveRomance, liveDocs) = await (
                comedyTask, horrorTask, animeTask, mysteryTask, romanceTask, docsTask
            )
            if !liveComedy.isEmpty { comedyItems = Array(liveComedy.prefix(30)) }
            if !liveHorror.isEmpty { horrorThrillerItems = Array(liveHorror.prefix(30)) }
            if !liveAnime.isEmpty { animeItems = Array(liveAnime.prefix(30)) }
            if !liveMystery.isEmpty { mysteryCrimeItems = Array(liveMystery.prefix(30)) }
            if !liveRomance.isEmpty { romanceDramaItems = Array(liveRomance.prefix(30)) }
            if !liveDocs.isEmpty { documentaryItems = Array(liveDocs.prefix(30)) }

            async let era2000sTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                yearRange: (2000, 2009),
                minVoteAverage: 7.0,
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let era90sTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                yearRange: (1990, 1999),
                minVoteAverage: 7.0,
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            async let era80sTask = MetadataProviderService.shared.fetchDiscoverCatalog(
                mediaType: "movie",
                yearRange: (1980, 1989),
                minVoteAverage: 6.8,
                sortBy: "popularity.desc",
                maxPages: 2,
                credential: cred,
                language: lang
            )
            let (live2000s, live90s, live80s) = await (era2000sTask, era90sTask, era80sTask)
            if !live2000s.isEmpty { twoThousandsItems = Array(live2000s.prefix(30)) }
            if !live90s.isEmpty { ninetiesItems = Array(live90s.prefix(30)) }
            if !live80s.isEmpty { eightiesItems = Array(live80s.prefix(30)) }
        }

        // Graceful fallbacks from loaded Home catalogs when TMDB key isn't set or returns empty
        let pool = localCatalogPool
        if trendingItems.isEmpty {
            trendingItems = Array(pool.prefix(24))
        }
        if newThisWeekItems.isEmpty {
            let sortedByYear = pool.sorted {
                let y1 = Int(($0.releaseInfo ?? "").prefix(4)) ?? 0
                let y2 = Int(($1.releaseInfo ?? "").prefix(4)) ?? 0
                return y1 > y2
            }
            newThisWeekItems = Array(sortedByYear.prefix(24))
        }
        if becauseItems.isEmpty, let seed {
            let seedGenres = Set((seed.genres ?? []).map { $0.lowercased() })
            let matched = pool.filter { candidate in
                guard candidate.stableKey != seed.stableKey else { return false }
                if seedGenres.isEmpty { return candidate.type == seed.type }
                return (candidate.genres ?? []).contains { seedGenres.contains($0.lowercased()) }
            }
            becauseItems = Array(matched.prefix(24))
        }
        if topRatedItems.isEmpty {
            topRatedItems = Array(pool.sorted { (Double($0.imdbRating ?? "") ?? 0) > (Double($1.imdbRating ?? "") ?? 0) }.prefix(24))
        }
        if popularSeriesItems.isEmpty {
            popularSeriesItems = Array(pool.filter { $0.type == "series" }.prefix(24))
        }
        if hiddenGemItems.isEmpty {
            hiddenGemItems = Array(pool.filter { (Double($0.imdbRating ?? "") ?? 0) >= 7.2 }.reversed().prefix(24))
        }
        if actionSciFiItems.isEmpty {
            actionSciFiItems = Array(pool.filter { item in
                let gs = (item.genres ?? []).map { $0.lowercased() }
                return gs.contains { $0.contains("action") || $0.contains("sci") || $0.contains("science") }
            }.prefix(24))
        }
        if comedyItems.isEmpty {
            comedyItems = Array(pool.filter { ($0.genres ?? []).contains { $0.localizedCaseInsensitiveContains("comedy") } }.prefix(24))
        }
        if horrorThrillerItems.isEmpty {
            horrorThrillerItems = Array(pool.filter { item in
                let gs = (item.genres ?? []).map { $0.lowercased() }
                return gs.contains { $0.contains("horror") || $0.contains("thriller") }
            }.prefix(24))
        }
        if animeItems.isEmpty {
            animeItems = Array(pool.filter { item in
                let gs = (item.genres ?? []).map { $0.lowercased() }
                return gs.contains { $0.contains("anime") || $0.contains("animation") }
            }.prefix(24))
        }
        if mysteryCrimeItems.isEmpty {
            mysteryCrimeItems = Array(pool.filter { item in
                let gs = (item.genres ?? []).map { $0.lowercased() }
                return gs.contains { $0.contains("mystery") || $0.contains("crime") }
            }.prefix(24))
        }
        if romanceDramaItems.isEmpty {
            romanceDramaItems = Array(pool.filter { item in
                let gs = (item.genres ?? []).map { $0.lowercased() }
                return gs.contains { $0.contains("romance") || $0.contains("drama") }
            }.prefix(24))
        }
        if documentaryItems.isEmpty {
            documentaryItems = Array(pool.filter { ($0.genres ?? []).contains { $0.localizedCaseInsensitiveContains("documentary") } }.prefix(24))
        }
        if twoThousandsItems.isEmpty {
            twoThousandsItems = Array(pool.filter {
                let y = Int(($0.releaseInfo ?? "").prefix(4)) ?? 0
                return y >= 2000 && y <= 2009
            }.prefix(24))
        }
        if ninetiesItems.isEmpty {
            ninetiesItems = Array(pool.filter {
                let y = Int(($0.releaseInfo ?? "").prefix(4)) ?? 0
                return y >= 1990 && y <= 1999
            }.prefix(24))
        }
        if eightiesItems.isEmpty {
            eightiesItems = Array(pool.filter {
                let y = Int(($0.releaseInfo ?? "").prefix(4)) ?? 0
                return y >= 1980 && y <= 1989
            }.prefix(24))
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
                maxPages: 5,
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
        guard selectedProvider != nil || selectedEra != nil || !selectedQuickPills.isEmpty else {
            browseResults = []
            return
        }
        isLoadingBrowse = true
        defer { isLoadingBrowse = false }
        let cred = tmdbCredential
        let range = selectedEra.map { ($0.startYear, $0.endYear) } ?? (selectedQuickPills.contains(.newReleases) ? (2025, 2026) : nil)
        let movieOnly = selectedQuickPills.contains(.moviesOnly)
        let seriesOnly = selectedQuickPills.contains(.seriesOnly)
        let minRuntime: Int? = selectedQuickPills.contains(.epics) ? 120 : nil
        let maxRuntime: Int? = selectedQuickPills.contains(.under90m) ? 90 : (selectedQuickPills.contains(.under2h) ? 120 : nil)
        let minVote: Double? = selectedQuickPills.contains(.eliteRated) ? 8.0 : (selectedQuickPills.contains(.topRated) ? 7.5 : (selectedQuickPills.contains(.hiddenGems) ? 7.4 : nil))
        let movieGenres = Array(Set(selectedQuickPills.flatMap { $0.movieGenreIds() }))
        let tvGenres = Array(Set(selectedQuickPills.flatMap { $0.tvGenreIds() }))
        let sort = minVote != nil ? "vote_average.desc" : "popularity.desc"

        if !cred.isEmpty {
            var combined: [MetaPreview] = []
            var seen = Set<String>()
            async let movieTask: [MetaPreview] = !seriesOnly
                ? MetadataProviderService.shared.fetchDiscoverCatalog(
                    mediaType: "movie",
                    genreIds: movieGenres,
                    providerId: selectedProvider?.tmdbProviderId,
                    yearRange: range,
                    minRuntime: minRuntime,
                    maxRuntime: maxRuntime,
                    minVoteAverage: minVote,
                    sortBy: sort,
                    maxPages: movieOnly ? 6 : 4,
                    credential: cred,
                    language: store.tmdbLanguage
                )
                : []
            async let tvTask: [MetaPreview] = !movieOnly
                ? MetadataProviderService.shared.fetchDiscoverCatalog(
                    mediaType: "series",
                    genreIds: tvGenres,
                    providerId: selectedProvider?.tmdbProviderId,
                    yearRange: range,
                    minVoteAverage: minVote,
                    sortBy: sort,
                    maxPages: seriesOnly ? 6 : 4,
                    credential: cred,
                    language: store.tmdbLanguage
                )
                : []
            let (movieItems, tvItems) = await (movieTask, tvTask)
            for item in movieItems where seen.insert(item.stableKey).inserted {
                combined.append(item)
            }
            for item in tvItems where seen.insert(item.stableKey).inserted {
                combined.append(item)
            }
            if !combined.isEmpty {
                browseResults = combined.filter { passesQuickPills($0, pills: selectedQuickPills) }
                return
            }
        }
        // Fallback filter against loaded Home catalogs by era + quick pills
        browseResults = localCatalogPool.filter { item in
            if let range {
                let rawYear = String((item.releaseInfo ?? "").prefix(4))
                guard let yr = Int(rawYear), yr >= range.0 && yr <= range.1 else { return false }
            }
            return passesQuickPills(item, pills: selectedQuickPills)
        }
    }

    private func triggerSearch(_ text: String) {
        searchTask?.cancel()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            peopleResults = []
            isSearching = false
            return
        }

        isSearching = results.isEmpty
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled else { return }
            let cred = tmdbCredential
            let lang = store.tmdbLanguage
            if !cred.isEmpty {
                Task {
                    let people = await MetadataProviderService.shared.searchPeople(query: trimmed, credential: cred, language: lang)
                    await MainActor.run {
                        guard self.query.trimmingCharacters(in: .whitespacesAndNewlines) == trimmed else { return }
                        self.peopleResults = people
                    }
                }
            }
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
