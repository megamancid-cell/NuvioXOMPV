import SwiftUI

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

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]
    private let genreOptions = ["Action", "Comedy", "Drama", "Horror", "Sci-Fi", "Thriller", "Animation", "Romance"]
    private let yearOptions = ["2026", "2025", "2024", "2020s", "2010s", "Classic"]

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

                filterBar

                if isSearching {
                    Spacer()
                    ProgressView("Searching addons…")
                        .tint(store.theme.accent)
                        .frame(maxWidth: .infinity)
                    Spacer()
                } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    emptyPrompt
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
    }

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

    private var emptyPrompt: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !searchHistory.isEmpty {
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
                .padding(.top, 4)
            }

            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "film.stack")
                    .font(.system(size: 42))
                    .foregroundStyle(store.theme.accent)
                Text("Search Across Addons")
                    .font(.headline)
                Text("Find movies, series, and anime from all enabled Stremio & Xperience catalogs.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .frame(maxWidth: .infinity)
            Spacer()
        }
        .frame(maxWidth: .infinity)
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
