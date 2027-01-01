import Foundation

struct TMDBEnrichmentOptions {
    var language: String = "en-US"
    var originalLanguage: Bool = false
    var useTrailers: Bool = true
    var useArtwork: Bool = true
    var useDetails: Bool = true
    var useCredits: Bool = true
    var useProductions: Bool = true
    var useNetworks: Bool = true
    var useMoreLikeThis: Bool = true
    var useCollections: Bool = true
}

struct TMDBPersonProfile: Identifiable {
    let id: Int
    let name: String
    let biography: String?
    let birthday: String?
    let placeOfBirth: String?
    let knownForDepartment: String?
    let profilePath: String?
    let credits: [MetaPreview]

    var profileURL: URL? {
        guard let profilePath, !profilePath.isEmpty else { return nil }
        return URL(string: "https://image.tmdb.org/t/p/w342\(profilePath)")
    }
}

actor MetadataProviderService {
    static let shared = MetadataProviderService()
    private var imdbToTMDBCache: [String: Int] = [:]

    struct TMDBFindResponse: Decodable {
        struct Item: Decodable {
            let id: Int
            let title: String?
            let name: String?
            let overview: String?
            let backdropPath: String?
            let posterPath: String?
            let voteAverage: Double?
            let releaseDate: String?
            let firstAirDate: String?

            enum CodingKeys: String, CodingKey {
                case id, title, name, overview
                case backdropPath = "backdrop_path"
                case posterPath = "poster_path"
                case voteAverage = "vote_average"
                case releaseDate = "release_date"
                case firstAirDate = "first_air_date"
            }
        }
        let movieResults: [Item]?
        let tvResults: [Item]?

        enum CodingKeys: String, CodingKey {
            case movieResults = "movie_results"
            case tvResults = "tv_results"
        }
    }

    struct TMDBSearchResponse: Decodable {
        let results: [TMDBFindResponse.Item]?
        let totalPages: Int?

        enum CodingKeys: String, CodingKey {
            case results
            case totalPages = "total_pages"
        }
    }

    struct TMDBExternalIDs: Decodable {
        let imdb_id: String?
    }

    struct TMDBCompanyRaw: Decodable {
        let id: Int
        let name: String
        let logo_path: String?
    }

    struct TMDBCollectionRef: Decodable {
        let id: Int
        let name: String
    }

    struct TMDBCollectionResponse: Decodable {
        let id: Int
        let name: String
        let overview: String?
        let backdrop_path: String?
        let poster_path: String?
        let parts: [TMDBFindResponse.Item]?
    }

    struct TMDBReleaseDatesResponse: Decodable {
        struct CountryResult: Decodable {
            struct ReleaseDateItem: Decodable {
                let certification: String?
            }
            let iso_3166_1: String?
            let release_dates: [ReleaseDateItem]?
        }
        let results: [CountryResult]?
    }

    struct TMDBContentRatingsResponse: Decodable {
        struct RatingItem: Decodable {
            let iso_3166_1: String?
            let rating: String?
        }
        let results: [RatingItem]?
    }

    struct TMDBGenre: Decodable {
        let id: Int
        let name: String
    }

    struct TMDBDetailItem: Decodable {
        let id: Int
        let title: String?
        let name: String?
        let overview: String?
        let status: String?
        let backdrop_path: String?
        let poster_path: String?
        let vote_average: Double?
        let runtime: Int?
        let episode_run_time: [Int]?
        let origin_country: [String]?
        let original_language: String?
        let genres: [TMDBGenre]?
        let production_companies: [TMDBCompanyRaw]?
        let networks: [TMDBCompanyRaw]?
        let belongs_to_collection: TMDBCollectionRef?
        let external_ids: TMDBExternalIDs?
        let credits: TMDBCreditsResponse?
        let videos: TMDBVideosResponse?
        let images: TMDBImagesResponse?
        let recommendations: TMDBSearchResponse?
        let release_dates: TMDBReleaseDatesResponse?
        let content_ratings: TMDBContentRatingsResponse?
    }

    struct TMDBCreditsResponse: Decodable {
        struct CastMember: Decodable {
            let id: Int?
            let name: String
            let character: String?
            let profile_path: String?
        }
        struct CrewMember: Decodable {
            let id: Int?
            let name: String
            let job: String?
            let department: String?
            let profile_path: String?
        }
        let cast: [CastMember]?
        let crew: [CrewMember]?
    }

    struct TMDBVideosResponse: Decodable {
        struct Video: Decodable {
            let key: String
            let site: String
            let type: String
            let name: String?
        }
        let results: [Video]?
    }

    struct TMDBImagesResponse: Decodable {
        struct Logo: Decodable {
            let file_path: String
            let iso_639_1: String?
        }
        struct PosterItem: Decodable {
            let file_path: String
            let iso_639_1: String?
            let width: Int?
            let height: Int?
            let vote_average: Double?
        }
        let logos: [Logo]?
        let posters: [PosterItem]?
    }

    private func selectTextlessPortraitPosterURL(from images: TMDBImagesResponse?) -> String? {
        guard let posters = images?.posters, !posters.isEmpty else { return nil }
        let textless = posters.filter { ($0.iso_639_1 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !textless.isEmpty else { return nil }
        let portrait = textless.filter { ($0.height ?? 3) >= ($0.width ?? 2) }
        let pool = portrait.isEmpty ? textless : portrait
        let best = pool.max { ($0.vote_average ?? 0) < ($1.vote_average ?? 0) }
        return best.map { "https://image.tmdb.org/t/p/w780\($0.file_path)" }
    }

    struct TMDBPersonResponse: Decodable {
        struct CreditEntry: Decodable {
            let id: Int
            let media_type: String?
            let title: String?
            let name: String?
            let poster_path: String?
            let backdrop_path: String?
            let release_date: String?
            let first_air_date: String?
            let vote_average: Double?
            let popularity: Double?
        }
        struct CombinedCredits: Decodable {
            let cast: [CreditEntry]?
        }
        let id: Int
        let name: String
        let biography: String?
        let birthday: String?
        let place_of_birth: String?
        let known_for_department: String?
        let profile_path: String?
        let combined_credits: CombinedCredits?
    }

    struct OMDbResponse: Decodable {
        let Title: String?
        let Year: String?
        let Rated: String?
        let Runtime: String?
        let Genre: String?
        let Director: String?
        let Writer: String?
        let Actors: String?
        let Plot: String?
        let Poster: String?
        let imdbRating: String?
        let Response: String?
    }

    private func buildTMDBRequest(path: String, queryItems: [URLQueryItem] = [], rawCredential: String) -> URLRequest? {
        var cred = rawCredential.trimmingCharacters(in: .whitespacesAndNewlines)
        if cred.lowercased().hasPrefix("bearer ") {
            cred = String(cred.dropFirst("bearer ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !cred.isEmpty else { return nil }

        let isBearerToken = cred.hasPrefix("eyJ") || (cred.contains(".") && cred.count > 45)
        var components = URLComponents(string: "https://api.themoviedb.org/3\(path)")
        var items = queryItems
        if !isBearerToken {
            items.append(URLQueryItem(name: "api_key", value: cred))
        }
        if !items.isEmpty {
            components?.queryItems = items
        }
        guard let url = components?.url else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if isBearerToken {
            req.setValue("Bearer \(cred)", forHTTPHeaderField: "Authorization")
        }
        return req
    }

    func testTMDBCredential(_ rawCredential: String) async -> (Bool, String) {
        let trimmed = rawCredential.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return (false, "Enter a TMDB v3 API key or v4 Read Access Token.") }
        guard let req = buildTMDBRequest(path: "/configuration", rawCredential: trimmed) else {
            return (false, "Invalid TMDB credential format.")
        }
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200 {
                let kind = trimmed.hasPrefix("eyJ") || trimmed.contains(".") ? "Read Access Token (v4)" : "API Key (v3)"
                return (true, "Connected (\(kind))")
            } else if code == 401 {
                return (false, "Invalid TMDB key or token (HTTP 401).")
            } else {
                return (false, "TMDB returned HTTP \(code).")
            }
        } catch {
            return (false, error.localizedDescription)
        }
    }

    func fetchPersonDetails(personId: Int, credential: String) async -> TMDBPersonProfile? {
        let clean = credential.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty,
              let req = buildTMDBRequest(
                path: "/person/\(personId)",
                queryItems: [URLQueryItem(name: "append_to_response", value: "combined_credits")],
                rawCredential: clean
              ),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let person = try? JSONDecoder().decode(TMDBPersonResponse.self, from: data) else {
            return nil
        }

        var seen = Set<String>()
        let sortedCredits = (person.combined_credits?.cast ?? [])
            .sorted { ($0.popularity ?? 0) > ($1.popularity ?? 0) }
            .compactMap { entry -> MetaPreview? in
                let type = (entry.media_type == "tv") ? "series" : "movie"
                let key = "\(type):\(entry.id)"
                guard seen.insert(key).inserted else { return nil }
                let title = entry.title ?? entry.name ?? "Untitled"
                let year = (entry.release_date ?? entry.first_air_date)?.components(separatedBy: "-").first
                let poster = entry.poster_path.map { "https://image.tmdb.org/t/p/w500\($0)" }
                let backdrop = entry.backdrop_path.map { "https://image.tmdb.org/t/p/w1280\($0)" }
                let rating = (entry.vote_average ?? 0) > 0 ? String(format: "%.1f", entry.vote_average ?? 0) : nil
                return MetaPreview(
                    id: "tmdb:\(entry.id)",
                    type: type,
                    name: title,
                    poster: poster,
                    background: backdrop,
                    releaseInfo: year,
                    imdbRating: rating
                )
            }

        return TMDBPersonProfile(
            id: person.id,
            name: person.name,
            biography: person.biography,
            birthday: person.birthday,
            placeOfBirth: person.place_of_birth,
            knownForDepartment: person.known_for_department,
            profilePath: person.profile_path,
            credits: Array(sortedCredits.prefix(24))
        )
    }

    func enrichDetails(
        base: MetaDetails?,
        preview: MetaPreview,
        tmdbKey: String,
        imdbOmdbKey: String,
        rpdbKey: String,
        tmdbOptions: TMDBEnrichmentOptions = TMDBEnrichmentOptions()
    ) async -> MetaDetails? {
        var result = base ?? MetaDetails(
            id: preview.id,
            type: preview.type,
            name: preview.name,
            poster: preview.poster,
            background: preview.background,
            logo: preview.logo,
            description: preview.description,
            releaseInfo: preview.releaseInfo,
            imdbRating: preview.imdbRating,
            runtime: preview.runtime,
            genres: preview.genres,
            cast: nil,
            videos: nil
        )

        let cleanTMDB = tmdbKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanOMDb = imdbOmdbKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanRPDB = rpdbKey.trimmingCharacters(in: .whitespacesAndNewlines)

        let resolvedIMDbId: String? = {
            if preview.id.hasPrefix("tt") { return preview.id }
            if let baseImdb = result.imdbId, baseImdb.hasPrefix("tt") { return baseImdb }
            return nil
        }()

        // 1. RPDB Poster enrichment
        if !cleanRPDB.isEmpty, let imdb = resolvedIMDbId {
            result.poster = "https://api.ratingposterdb.com/\(cleanRPDB)/imdb/poster-default/\(imdb).jpg"
        }

        // 2. TMDB API v3/v4 enrichment
        if !cleanTMDB.isEmpty {
            let lowerT = preview.type.lowercased()
            let isMovie = (lowerT == "movie")
            var resolvedTMDBId: Int?
            var resolvedMediaType: String = isMovie ? "movie" : "tv"

            if preview.id.lowercased().hasPrefix("tmdb:"),
               let num = Int(preview.id.dropFirst("tmdb:".count).components(separatedBy: ":").first ?? "") {
                resolvedTMDBId = num
            } else if let imdb = resolvedIMDbId,
                      let tmdb = await fetchTMDBByIMDb(imdbId: imdb, credential: cleanTMDB) {
                let match = isMovie ? (tmdb.movieResults?.first ?? tmdb.tvResults?.first) : (tmdb.tvResults?.first ?? tmdb.movieResults?.first)
                if let match {
                    resolvedTMDBId = match.id
                    resolvedMediaType = (tmdb.movieResults?.contains(where: { $0.id == match.id }) == true) ? "movie" : "tv"
                }
            } else if let searchMatch = await searchTMDB(title: preview.name, year: preview.yearText, mediaType: resolvedMediaType, credential: cleanTMDB) {
                resolvedTMDBId = searchMatch.id
            }

            if let tmdbId = resolvedTMDBId {
                result.tmdbId = tmdbId
                if let detail = await fetchFullTMDBDetail(
                    tmdbId: tmdbId,
                    mediaType: resolvedMediaType,
                    credential: cleanTMDB,
                    language: tmdbOptions.language,
                    includeOriginal: tmdbOptions.originalLanguage
                ) {
                    if tmdbOptions.useDetails {
                        if let overview = detail.overview, !overview.isEmpty {
                            result.description = overview
                        }
                        if let tmdbGenres = detail.genres, !tmdbGenres.isEmpty {
                            result.genres = tmdbGenres.map(\.name)
                        }
                        if let status = detail.status, !status.isEmpty {
                            result.status = status
                        }
                        if let rt = detail.runtime, rt > 0, (result.runtime ?? "").isEmpty {
                            let h = rt / 60
                            let m = rt % 60
                            result.runtime = h > 0 ? "\(h)h \(m)m" : "\(m)m"
                        } else if let epRt = detail.episode_run_time?.first, epRt > 0, (result.runtime ?? "").isEmpty {
                            let h = epRt / 60
                            let m = epRt % 60
                            result.runtime = h > 0 ? "\(h)h \(m)m" : "\(m)m"
                        }
                        if let origCountries = detail.origin_country, !origCountries.isEmpty {
                            result.originCountry = origCountries
                        }
                        if let origLang = detail.original_language, !origLang.isEmpty {
                            result.originalLanguage = origLang.uppercased()
                        }
                        if let cert = extractCertification(from: detail), !cert.isEmpty {
                            result.certification = cert
                            if (result.rated ?? "").isEmpty {
                                result.rated = cert
                            }
                        }
                    }

                    if (result.imdbId ?? "").isEmpty, let extImdb = detail.external_ids?.imdb_id, extImdb.hasPrefix("tt") {
                        result.imdbId = extImdb
                    }

                    if tmdbOptions.useArtwork {
                        if let textlessPoster = selectTextlessPortraitPosterURL(from: detail.images) {
                            result.heroPosterURL = textlessPoster
                        }
                        if let backdrop = detail.backdrop_path {
                            result.background = "https://image.tmdb.org/t/p/w1280\(backdrop)"
                        }
                        if result.poster == nil, let poster = detail.poster_path {
                            result.poster = "https://image.tmdb.org/t/p/w780\(poster)"
                        }
                        if (result.logo ?? "").isEmpty, let logoPath = detail.images?.logos?.first?.file_path {
                            result.logo = "https://image.tmdb.org/t/p/w500\(logoPath)"
                        }
                    }

                    if let vote = detail.vote_average, vote > 0, (result.imdbRating ?? "").isEmpty {
                        result.imdbRating = String(format: "%.1f", vote)
                    }

                    if tmdbOptions.useProductions, let companies = detail.production_companies, !companies.isEmpty {
                        result.productionCompanies = companies.map {
                            ProductionEntity(id: $0.id, name: $0.name, logoPath: $0.logo_path)
                        }
                    }

                    if tmdbOptions.useNetworks, let networks = detail.networks, !networks.isEmpty {
                        result.networks = networks.map {
                            ProductionEntity(id: $0.id, name: $0.name, logoPath: $0.logo_path)
                        }
                    }

                    if tmdbOptions.useCredits, let credits = detail.credits {
                        var richCredits: [CastCredit] = []
                        let directors = (credits.crew ?? []).filter { ($0.job ?? "").lowercased() == "director" }
                        for dir in directors.prefix(3) {
                            richCredits.append(CastCredit(personId: dir.id, name: dir.name, role: "Director", profilePath: dir.profile_path))
                        }
                        for actor in (credits.cast ?? []).prefix(15) {
                            richCredits.append(CastCredit(personId: actor.id, name: actor.name, role: actor.character, profilePath: actor.profile_path))
                        }
                        if !richCredits.isEmpty {
                            result.castCredits = richCredits
                        }
                        if (result.cast ?? []).isEmpty, let cast = credits.cast, !cast.isEmpty {
                            result.cast = Array(cast.prefix(12).map(\.name))
                        }
                        if (result.director ?? []).isEmpty, !directors.isEmpty {
                            result.director = Array(directors.prefix(3).map(\.name))
                        }
                        let writers = (credits.crew ?? []).filter {
                            let job = ($0.job ?? "").lowercased()
                            return job == "writer" || job == "screenplay" || job == "story"
                        }.map(\.name)
                        if (result.writer ?? []).isEmpty, !writers.isEmpty {
                            result.writer = Array(NSOrderedSet(array: writers).array.compactMap { $0 as? String }.prefix(4))
                        }
                    }

                    if tmdbOptions.useTrailers, (result.trailers ?? []).isEmpty, let vids = detail.videos?.results {
                        let yt = vids.filter { $0.site.lowercased() == "youtube" }
                        let preferred = yt.filter { $0.type.lowercased() == "trailer" } + yt.filter { $0.type.lowercased() != "trailer" }
                        if !preferred.isEmpty {
                            result.trailers = preferred.map { MetaTrailer(source: $0.key, type: $0.type) }
                        }
                    }

                    if tmdbOptions.useMoreLikeThis, let recs = detail.recommendations?.results, !recs.isEmpty {
                        let recType = resolvedMediaType == "movie" ? "movie" : "series"
                        result.recommendations = recs.prefix(15).map { item in
                            let year = (item.releaseDate ?? item.firstAirDate)?.components(separatedBy: "-").first
                            return MetaPreview(
                                id: "tmdb:\(item.id)",
                                type: recType,
                                name: item.title ?? item.name ?? "Untitled",
                                poster: item.posterPath.map { "https://image.tmdb.org/t/p/w500\($0)" },
                                background: item.backdropPath.map { "https://image.tmdb.org/t/p/w1280\($0)" },
                                releaseInfo: year,
                                imdbRating: (item.voteAverage ?? 0) > 0 ? String(format: "%.1f", item.voteAverage ?? 0) : nil
                            )
                        }
                    }

                    if tmdbOptions.useCollections, let colRef = detail.belongs_to_collection,
                       let col = await fetchTMDBCollection(collectionId: colRef.id, credential: cleanTMDB) {
                        result.collectionName = col.name
                        let sortedParts = (col.parts ?? []).sorted {
                            ($0.releaseDate ?? "9999") < ($1.releaseDate ?? "9999")
                        }
                        result.collectionItems = sortedParts.map { part in
                            MetaPreview(
                                id: "tmdb:\(part.id)",
                                type: "movie",
                                name: part.title ?? part.name ?? "Untitled",
                                poster: part.posterPath.map { "https://image.tmdb.org/t/p/w500\($0)" },
                                background: part.backdropPath.map { "https://image.tmdb.org/t/p/w1280\($0)" },
                                releaseInfo: part.releaseDate?.components(separatedBy: "-").first,
                                imdbRating: (part.voteAverage ?? 0) > 0 ? String(format: "%.1f", part.voteAverage ?? 0) : nil
                            )
                        }
                    }
                }
            }
        }

        // 3. IMDb / OMDb API enrichment
        if !cleanOMDb.isEmpty, let imdb = resolvedIMDbId ?? result.imdbId, imdb.hasPrefix("tt"),
           let omdb = await fetchOMDb(imdbId: imdb, apiKey: cleanOMDb) {
            if let rating = omdb.imdbRating, rating != "N/A", (result.imdbRating ?? "").isEmpty {
                result.imdbRating = rating
            }
            if let rated = omdb.Rated, rated != "N/A" {
                if (result.rated ?? "").isEmpty { result.rated = rated }
                if (result.certification ?? "").isEmpty { result.certification = rated }
            }
            if let plot = omdb.Plot, plot != "N/A", (result.description ?? "").isEmpty {
                result.description = plot
            }
            if let runtime = omdb.Runtime, runtime != "N/A", (result.runtime ?? "").isEmpty {
                result.runtime = runtime
            }
            if let director = omdb.Director, director != "N/A", (result.director ?? []).isEmpty {
                result.director = director.components(separatedBy: ", ").map { $0.trimmingCharacters(in: .whitespaces) }
            }
            if let writer = omdb.Writer, writer != "N/A", (result.writer ?? []).isEmpty {
                result.writer = writer.components(separatedBy: ", ").map { $0.trimmingCharacters(in: .whitespaces) }
            }
            if let actors = omdb.Actors, actors != "N/A", (result.cast ?? []).isEmpty {
                result.cast = actors.components(separatedBy: ", ").map { $0.trimmingCharacters(in: .whitespaces) }
            }
        }

        // 4. Metahub logo fallback for IMDb IDs
        if (result.logo ?? "").isEmpty, let imdb = resolvedIMDbId ?? result.imdbId, imdb.hasPrefix("tt") {
            result.logo = "https://images.metahub.space/logo/medium/\(imdb)/img"
        }

        return result
    }


    func resolvedTMDBCredential(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "e83b20aee7183ec848a9a1596b46467d" : trimmed
    }

    func discoverByWatchProvider(
        providerId: Int,
        type: String,
        credential: String,
        language: String = "en-US",
        region: String = "US",
        page: Int = 1
    ) async -> [MetaPreview] {
        let cred = resolvedTMDBCredential(credential)
        let mediaType = (type == "series" || type == "tv") ? "tv" : "movie"
        let items = [
            URLQueryItem(name: "with_watch_providers", value: String(providerId)),
            URLQueryItem(name: "watch_region", value: region),
            URLQueryItem(name: "sort_by", value: "popularity.desc"),
            URLQueryItem(name: "language", value: language.isEmpty ? "en-US" : language),
            URLQueryItem(name: "page", value: String(max(1, page)))
        ]
        guard let req = buildTMDBRequest(path: "/discover/\(mediaType)", queryItems: items, rawCredential: cred),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
            return []
        }
        return (decoded.results ?? []).map { entry in
            let title = entry.title ?? entry.name ?? "Untitled"
            let year = (entry.releaseDate ?? entry.firstAirDate)?.components(separatedBy: "-").first
            let poster = entry.posterPath.map { "https://image.tmdb.org/t/p/w500\($0)" }
            let backdrop = entry.backdropPath.map { "https://image.tmdb.org/t/p/w1280\($0)" }
            let rating = (entry.voteAverage ?? 0) > 0 ? String(format: "%.1f", entry.voteAverage ?? 0) : nil
            return MetaPreview(
                id: "tmdb:\(entry.id)",
                type: mediaType == "tv" ? "series" : "movie",
                name: title,
                poster: poster,
                background: backdrop,
                description: entry.overview,
                releaseInfo: year,
                imdbRating: rating
            )
        }
    }

    func discoverByGenre(
        genreId: Int,
        type: String,
        credential: String,
        language: String = "en-US",
        page: Int = 1
    ) async -> [MetaPreview] {
        let cred = resolvedTMDBCredential(credential)
        let mediaType = (type == "series" || type == "tv") ? "tv" : "movie"
        let items = [
            URLQueryItem(name: "with_genres", value: String(genreId)),
            URLQueryItem(name: "sort_by", value: "popularity.desc"),
            URLQueryItem(name: "language", value: language.isEmpty ? "en-US" : language),
            URLQueryItem(name: "page", value: String(max(1, page)))
        ]
        guard let req = buildTMDBRequest(path: "/discover/\(mediaType)", queryItems: items, rawCredential: cred),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
            return []
        }
        return (decoded.results ?? []).map { entry in
            let title = entry.title ?? entry.name ?? "Untitled"
            let year = (entry.releaseDate ?? entry.firstAirDate)?.components(separatedBy: "-").first
            let poster = entry.posterPath.map { "https://image.tmdb.org/t/p/w500\($0)" }
            let backdrop = entry.backdropPath.map { "https://image.tmdb.org/t/p/w1280\($0)" }
            let rating = (entry.voteAverage ?? 0) > 0 ? String(format: "%.1f", entry.voteAverage ?? 0) : nil
            return MetaPreview(
                id: "tmdb:\(entry.id)",
                type: mediaType == "tv" ? "series" : "movie",
                name: title,
                poster: poster,
                background: backdrop,
                description: entry.overview,
                releaseInfo: year,
                imdbRating: rating
            )
        }
    }

    func fetchCollectionDetails(
        collectionId: Int,
        credential: String
    ) async -> (name: String, backdropURL: String?, posterURL: String?, parts: [MetaPreview])? {
        let cred = resolvedTMDBCredential(credential)
        guard let col = await fetchTMDBCollection(collectionId: collectionId, credential: cred) else {
            return nil
        }
        let backdrop = col.backdrop_path.map { "https://image.tmdb.org/t/p/w1280\($0)" }
        let poster = col.poster_path.map { "https://image.tmdb.org/t/p/w500\($0)" }
        let parts = (col.parts ?? [])
            .sorted { ($0.releaseDate ?? "9999") < ($1.releaseDate ?? "9999") }
            .map { entry in
                let title = entry.title ?? entry.name ?? "Untitled"
                let year = (entry.releaseDate ?? entry.firstAirDate)?.components(separatedBy: "-").first
                let p = entry.posterPath.map { "https://image.tmdb.org/t/p/w500\($0)" }
                let b = entry.backdropPath.map { "https://image.tmdb.org/t/p/w1280\($0)" }
                let rating = (entry.voteAverage ?? 0) > 0 ? String(format: "%.1f", entry.voteAverage ?? 0) : nil
                return MetaPreview(
                    id: "tmdb:\(entry.id)",
                    type: "movie",
                    name: title,
                    poster: p,
                    background: b,
                    description: entry.overview,
                    releaseInfo: year,
                    imdbRating: rating
                )
            }
        return (col.name, backdrop, poster, parts)
    }

    func fetchHeroEnrichment(
        for preview: MetaPreview,
        credential: String,
        language: String = "en-US"
    ) async -> HeroEnrichmentInfo? {
        let cred = resolvedTMDBCredential(credential)
        let mediaType = (preview.type == "series" || preview.type == "anime") ? "tv" : "movie"
        var tmdbId: Int? = nil
        if preview.id.hasPrefix("tmdb:"), let n = Int(preview.id.dropFirst(5)) {
            tmdbId = n
        } else if preview.id.hasPrefix("tt"), let found = await fetchTMDBByIMDb(imdbId: preview.id, credential: cred) {
            tmdbId = (mediaType == "tv" ? found.tvResults?.first?.id : found.movieResults?.first?.id)
                ?? found.movieResults?.first?.id
                ?? found.tvResults?.first?.id
        }
        if tmdbId == nil {
            tmdbId = await searchTMDB(title: preview.name, year: preview.yearString, mediaType: mediaType, credential: cred)?.id
        }
        guard let resolvedId = tmdbId,
              let detail = await fetchFullTMDBDetail(
                tmdbId: resolvedId,
                mediaType: mediaType,
                credential: cred,
                language: language,
                includeOriginal: false
              ) else {
            return nil
        }

        let langPrefix = language.components(separatedBy: "-").first ?? "en"
        let logoPath = detail.images?.logos?.first(where: { $0.iso_639_1 == langPrefix })?.file_path
            ?? detail.images?.logos?.first(where: { $0.iso_639_1 == "en" })?.file_path
            ?? detail.images?.logos?.first?.file_path
        let logoURL = logoPath.map { "https://image.tmdb.org/t/p/w500\($0)" }
            ?? (preview.id.hasPrefix("tt") ? "https://images.metahub.space/logo/medium/\(preview.id)/img" : nil)

        var runtimeStr: String? = nil
        if let mins = detail.runtime ?? detail.episode_run_time?.first, mins > 0 {
            let h = mins / 60
            let m = mins % 60
            runtimeStr = h > 0 ? "\(h)h \(m)m" : "\(m)m"
        }

        let textlessPosterURL = selectTextlessPortraitPosterURL(from: detail.images)

        let ytKey = detail.videos?.results?.first(where: {
            $0.site.lowercased() == "youtube" && $0.type.lowercased() == "trailer"
        })?.key ?? detail.videos?.results?.first(where: { $0.site.lowercased() == "youtube" })?.key

        return HeroEnrichmentInfo(
            logoURL: logoURL,
            textlessPosterURL: textlessPosterURL,
            certification: extractCertification(from: detail),
            status: detail.status?.uppercased(),
            runtime: runtimeStr,
            originalLanguage: detail.original_language?.uppercased(),
            trailerYouTubeKey: ytKey,
            genres: detail.genres?.map(\.name),
            description: detail.overview
        )
    }

    private func extractCertification(from detail: TMDBDetailItem) -> String? {
        if let rels = detail.release_dates?.results {
            if let us = rels.first(where: { $0.iso_3166_1 == "US" }),
               let cert = us.release_dates?.compactMap(\.certification).first(where: { !$0.isEmpty }) {
                return cert
            }
            if let anyCert = rels.flatMap({ $0.release_dates ?? [] }).compactMap(\.certification).first(where: { !$0.isEmpty }) {
                return anyCert
            }
        }
        if let ratings = detail.content_ratings?.results {
            if let us = ratings.first(where: { $0.iso_3166_1 == "US" }), let r = us.rating, !r.isEmpty {
                return r
            }
            if let anyR = ratings.compactMap(\.rating).first(where: { !$0.isEmpty }) {
                return anyR
            }
        }
        return nil
    }

    private func fetchFullTMDBDetail(
        tmdbId: Int,
        mediaType: String,
        credential: String,
        language: String,
        includeOriginal: Bool
    ) async -> TMDBDetailItem? {
        let langPrefix = language.components(separatedBy: "-").first ?? "en"
        let imgLangs = includeOriginal ? "null,\(langPrefix),en" : "\(langPrefix),en,null"
        guard let req = buildTMDBRequest(
            path: "/\(mediaType)/\(tmdbId)",
            queryItems: [
                URLQueryItem(name: "language", value: language.isEmpty ? "en-US" : language),
                URLQueryItem(name: "include_image_language", value: imgLangs),
                URLQueryItem(name: "append_to_response", value: "external_ids,credits,videos,images,recommendations,release_dates,content_ratings")
            ],
            rawCredential: credential
        ) else { return nil }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(TMDBDetailItem.self, from: data)
    }

    private func fetchTMDBCollection(collectionId: Int, credential: String) async -> TMDBCollectionResponse? {
        guard let req = buildTMDBRequest(path: "/collection/\(collectionId)", rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(TMDBCollectionResponse.self, from: data)
    }

    func resolveIMDbId(tmdbId: String, type: String, credential: String = "") async -> String? {
        let cred = resolvedTMDBCredential(credential)
        let mediaType = (type.lowercased() == "series" || type.lowercased() == "tv") ? "tv" : "movie"
        guard let req = buildTMDBRequest(path: "/\(mediaType)/\(tmdbId)/external_ids", rawCredential: cred),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let imdb = json["imdb_id"] as? String,
              imdb.hasPrefix("tt") else {
            return nil
        }
        return imdb
    }

    func resolveTMDBId(imdbId: String, type: String, credential: String) async -> Int? {
        let cacheKey = "\(type.lowercased())::\(imdbId)"
        if let cached = imdbToTMDBCache[cacheKey] { return cached }
        let cred = resolvedTMDBCredential(credential)
        guard let found = await fetchTMDBByIMDb(imdbId: imdbId, credential: cred) else { return nil }
        let isTV = (type.lowercased() == "series" || type.lowercased() == "tv")
        let resolved = isTV ? (found.tvResults?.first?.id ?? found.movieResults?.first?.id)
                            : (found.movieResults?.first?.id ?? found.tvResults?.first?.id)
        if let resolved {
            imdbToTMDBCache[cacheKey] = resolved
        }
        return resolved
    }

    private func fetchTMDBByIMDb(imdbId: String, credential: String) async -> TMDBFindResponse? {
        guard let req = buildTMDBRequest(
            path: "/find/\(imdbId)",
            queryItems: [URLQueryItem(name: "external_source", value: "imdb_id")],
            rawCredential: credential
        ) else { return nil }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(TMDBFindResponse.self, from: data)
    }

    private func searchTMDB(title: String, year: String?, mediaType: String, credential: String) async -> TMDBFindResponse.Item? {
        var items = [URLQueryItem(name: "query", value: title)]
        if let year, !year.isEmpty {
            items.append(URLQueryItem(name: mediaType == "movie" ? "year" : "first_air_date_year", value: year))
        }
        guard let req = buildTMDBRequest(path: "/search/\(mediaType)", queryItems: items, rawCredential: credential) else {
            return nil
        }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else { return nil }
        return decoded.results?.first
    }

    private func fetchOMDb(imdbId: String, apiKey: String) async -> OMDbResponse? {
        guard let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://www.omdbapi.com/?i=\(imdbId)&apikey=\(encodedKey)") else {
            return nil
        }
        guard let (data, resp) = try? await URLSession.shared.data(from: url),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(OMDbResponse.self, from: data),
              decoded.Response == "True" else { return nil }
        return decoded
    }


    struct TMDBCompanyDetail: Decodable {
        let id: Int
        let name: String
        let headquarters: String?
        let originCountry: String?
        let description: String?
        let logoPath: String?

        enum CodingKeys: String, CodingKey {
            case id, name, headquarters, description
            case originCountry = "origin_country"
            case logoPath = "logo_path"
        }

        var logoURL: URL? {
            guard let logoPath, !logoPath.isEmpty else { return nil }
            return URL(string: "https://image.tmdb.org/t/p/w300\(logoPath)")
        }
    }

    func fetchCompanyPage(
        companyId: Int,
        credential: String,
        language: String = "en-US"
    ) async -> (detail: TMDBCompanyDetail?, popularMovies: [MetaPreview], topRatedMovies: [MetaPreview], popularSeries: [MetaPreview]) {
        let cred = resolvedTMDBCredential(credential)
        let lang = language.isEmpty ? "en-US" : language

        async let detailTask = fetchCompanyDetail(companyId: companyId, credential: cred)

        async let popMoviesTask = discoverWithCompany(companyId: companyId, mediaType: "movie", sortBy: "popularity.desc", extra: [], credential: cred, language: lang)
        async let topMoviesTask = discoverWithCompany(companyId: companyId, mediaType: "movie", sortBy: "vote_average.desc", extra: [URLQueryItem(name: "vote_count.gte", value: "50")], credential: cred, language: lang)
        async let popSeriesTask = discoverWithCompany(companyId: companyId, mediaType: "tv", sortBy: "popularity.desc", extra: [], credential: cred, language: lang)

        return await (detailTask, popMoviesTask, topMoviesTask, popSeriesTask)
    }

    private func fetchCompanyDetail(companyId: Int, credential: String) async -> TMDBCompanyDetail? {
        guard let req = buildTMDBRequest(path: "/company/\(companyId)", rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(TMDBCompanyDetail.self, from: data)
    }

    private func discoverWithCompany(
        companyId: Int,
        mediaType: String,
        sortBy: String,
        extra: [URLQueryItem],
        credential: String,
        language: String
    ) async -> [MetaPreview] {
        let items = [
            URLQueryItem(name: "with_companies", value: String(companyId)),
            URLQueryItem(name: "sort_by", value: sortBy),
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "page", value: "1")
        ] + extra
        guard let req = buildTMDBRequest(path: "/discover/\(mediaType)", queryItems: items, rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
            return []
        }
        return (decoded.results ?? []).map { entry in
            let title = entry.title ?? entry.name ?? "Untitled"
            let year = (entry.releaseDate ?? entry.firstAirDate)?.components(separatedBy: "-").first
            let poster = entry.posterPath.map { "https://image.tmdb.org/t/p/w500\($0)" }
            let backdrop = entry.backdropPath.map { "https://image.tmdb.org/t/p/w1280\($0)" }
            let rating = (entry.voteAverage ?? 0) > 0 ? String(format: "%.1f", entry.voteAverage ?? 0) : nil
            return MetaPreview(
                id: "tmdb:\(entry.id)",
                type: mediaType == "tv" ? "series" : "movie",
                name: title,
                poster: poster,
                background: backdrop,
                description: entry.overview,
                releaseInfo: year,
                imdbRating: rating
            )
        }
    }


    // MARK: - Search Discovery Helpers

    private func mapTMDBSearchResults(_ results: [TMDBFindResponse.Item], fallbackType: String) -> [MetaPreview] {
        results.compactMap { entry in
            guard entry.posterPath != nil else { return nil }
            let resolvedType: String = {
                if entry.firstAirDate != nil && entry.releaseDate == nil {
                    return "series"
                }
                if entry.releaseDate != nil {
                    return "movie"
                }
                return fallbackType == "tv" ? "series" : "movie"
            }()
            let title = entry.title ?? entry.name ?? "Untitled"
            let year = (entry.releaseDate ?? entry.firstAirDate)?.components(separatedBy: "-").first
            let poster = entry.posterPath.map { "https://image.tmdb.org/t/p/w500\($0)" }
            let backdrop = entry.backdropPath.map { "https://image.tmdb.org/t/p/w1280\($0)" }
            let rating = (entry.voteAverage ?? 0) > 0 ? String(format: "%.1f", entry.voteAverage ?? 0) : nil
            return MetaPreview(
                id: "tmdb:\(entry.id)",
                type: resolvedType,
                name: title,
                poster: poster,
                background: backdrop,
                description: entry.overview,
                releaseInfo: year,
                imdbRating: rating
            )
        }
    }

    func fetchTrendingToday(credential: String, language: String = "en-US") async -> [MetaPreview] {
        let items = [URLQueryItem(name: "language", value: language)]
        guard let req = buildTMDBRequest(path: "/trending/all/day", queryItems: items, rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
            return []
        }
        return mapTMDBSearchResults(decoded.results ?? [], fallbackType: "movie")
    }

    func fetchNewThisWeek(credential: String, language: String = "en-US") async -> [MetaPreview] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let today = Date()
        let monthAgo = Calendar.current.date(byAdding: .day, value: -35, to: today) ?? today
        let movieItems = [
            URLQueryItem(name: "sort_by", value: "primary_release_date.desc"),
            URLQueryItem(name: "primary_release_date.gte", value: formatter.string(from: monthAgo)),
            URLQueryItem(name: "primary_release_date.lte", value: formatter.string(from: today)),
            URLQueryItem(name: "vote_count.gte", value: "5"),
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "page", value: "1")
        ]
        guard let req = buildTMDBRequest(path: "/discover/movie", queryItems: movieItems, rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
            return []
        }
        return mapTMDBSearchResults(decoded.results ?? [], fallbackType: "movie")
    }

    private struct DiscoverCacheEntry {
        let timestamp: Date
        let items: [MetaPreview]
    }
    private var discoverCache: [String: DiscoverCacheEntry] = [:]
    private let discoverCacheTTL: TimeInterval = 600

    func fetchDiscoverCatalog(
        mediaType: String = "movie",
        genreIds: [Int] = [],
        providerId: Int? = nil,
        yearRange: (Int, Int)? = nil,
        minRuntime: Int? = nil,
        maxRuntime: Int? = nil,
        minVoteAverage: Double? = nil,
        sortBy: String = "popularity.desc",
        maxPages: Int = 2,
        credential: String,
        language: String = "en-US"
    ) async -> [MetaPreview] {
        let pathType = mediaType == "series" || mediaType == "tv" ? "tv" : "movie"
        var baseItems: [URLQueryItem] = [
            URLQueryItem(name: "sort_by", value: sortBy),
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "vote_count.gte", value: "5")
        ]
        if !genreIds.isEmpty {
            // Use OR ("|") so multi-genre moods & pills return rich catalogs instead of near-empty intersections.
            baseItems.append(URLQueryItem(name: "with_genres", value: genreIds.map(String.init).joined(separator: "|")))
        }
        if let providerId {
            baseItems.append(URLQueryItem(name: "with_watch_providers", value: String(providerId)))
            baseItems.append(URLQueryItem(name: "watch_region", value: "US"))
        }
        if let (startYear, endYear) = yearRange {
            let dateKey = pathType == "tv" ? "first_air_date" : "primary_release_date"
            baseItems.append(URLQueryItem(name: "\(dateKey).gte", value: "\(startYear)-01-01"))
            baseItems.append(URLQueryItem(name: "\(dateKey).lte", value: "\(endYear)-12-31"))
        }
        if let minRuntime, pathType == "movie" {
            baseItems.append(URLQueryItem(name: "with_runtime.gte", value: String(minRuntime)))
        }
        if let maxRuntime, pathType == "movie" {
            baseItems.append(URLQueryItem(name: "with_runtime.lte", value: String(maxRuntime)))
        }
        if let minVoteAverage {
            baseItems.append(URLQueryItem(name: "vote_average.gte", value: String(format: "%.1f", minVoteAverage)))
        }
        let pageCount = max(1, min(maxPages, 6))
        let cacheKey = "\(pathType)|\(pageCount)|" + baseItems.map { "\($0.name)=\($0.value ?? "")" }.joined(separator: "&")
        if let cached = discoverCache[cacheKey], Date().timeIntervalSince(cached.timestamp) < discoverCacheTTL {
            return cached.items
        }
        var pageResults: [(Int, [MetaPreview])] = []
        await withTaskGroup(of: (Int, [MetaPreview]).self) { group in
            for page in 1...pageCount {
                var pageItems = baseItems
                pageItems.append(URLQueryItem(name: "page", value: String(page)))
                group.addTask {
                    guard let req = await self.buildTMDBRequest(path: "/discover/\(pathType)", queryItems: pageItems, rawCredential: credential),
                          let (data, resp) = try? await URLSession.shared.data(for: req),
                          (resp as? HTTPURLResponse)?.statusCode == 200,
                          let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
                        return (page, [])
                    }
                    let mapped = await self.mapTMDBSearchResults(decoded.results ?? [], fallbackType: pathType)
                    return (page, mapped)
                }
            }
            for await res in group {
                if !res.1.isEmpty {
                    pageResults.append(res)
                }
            }
        }
        var seen = Set<String>()
        var combined: [MetaPreview] = []
        for (_, items) in pageResults.sorted(by: { $0.0 < $1.0 }) {
            for item in items where seen.insert(item.stableKey).inserted {
                combined.append(item)
            }
        }
        if !combined.isEmpty {
            if discoverCache.count > 120 {
                let oldest = discoverCache.min(by: { $0.value.timestamp < $1.value.timestamp })?.key
                if let oldest { discoverCache.removeValue(forKey: oldest) }
            }
            discoverCache[cacheKey] = DiscoverCacheEntry(timestamp: Date(), items: combined)
        }
        return combined
    }

    func fetchRecommendations(for item: MetaPreview, credential: String, language: String = "en-US") async -> [MetaPreview] {
        let tmdbType = item.type == "series" ? "tv" : "movie"
        var resolvedId: Int? = nil
        if item.id.hasPrefix("tmdb:") {
            resolvedId = Int(item.id.replacingOccurrences(of: "tmdb:", with: ""))
        } else if item.id.hasPrefix("tt") {
            let base = item.id.split(separator: ":").first.map(String.init) ?? item.id
            if let found = await fetchTMDBByIMDb(imdbId: base, credential: credential) {
                resolvedId = (tmdbType == "tv" ? found.tvResults?.first?.id : found.movieResults?.first?.id)
                    ?? found.movieResults?.first?.id
                    ?? found.tvResults?.first?.id
            }
        }
        guard let tmdbId = resolvedId else { return [] }
        let items = [
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "page", value: "1")
        ]
        guard let req = buildTMDBRequest(path: "/\(tmdbType)/\(tmdbId)/recommendations", queryItems: items, rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
            return []
        }
        return mapTMDBSearchResults(decoded.results ?? [], fallbackType: tmdbType)
    }

    struct SearchPersonResult: Identifiable, Hashable {
        let id: Int
        let name: String
        let profilePath: String?
        let department: String

        var profileURL: URL? {
            guard let profilePath, !profilePath.isEmpty else { return nil }
            return URL(string: "https://image.tmdb.org/t/p/w185\(profilePath)")
        }
    }

    private struct TMDBPersonSearchResponse: Decodable {
        struct Person: Decodable {
            let id: Int
            let name: String
            let profilePath: String?
            let knownForDepartment: String?

            enum CodingKeys: String, CodingKey {
                case id, name
                case profilePath = "profile_path"
                case knownForDepartment = "known_for_department"
            }
        }
        let results: [Person]?
    }

    func searchPeople(query: String, credential: String, language: String = "en-US") async -> [SearchPersonResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        let items = [
            URLQueryItem(name: "query", value: trimmed),
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "page", value: "1"),
            URLQueryItem(name: "include_adult", value: "false")
        ]
        guard let req = buildTMDBRequest(path: "/search/person", queryItems: items, rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBPersonSearchResponse.self, from: data) else {
            return []
        }
        return (decoded.results ?? []).prefix(15).map {
            SearchPersonResult(
                id: $0.id,
                name: $0.name,
                profilePath: $0.profilePath,
                department: $0.knownForDepartment ?? "Cast & Crew"
            )
        }
    }

    func fetchUpcomingReleases(credential: String, language: String = "en-US") async -> [MetaPreview] {
        let items = [
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "page", value: "1"),
            URLQueryItem(name: "region", value: "US")
        ]
        guard let req = buildTMDBRequest(path: "/movie/upcoming", queryItems: items, rawCredential: credential),
              let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(TMDBSearchResponse.self, from: data) else {
            return []
        }
        return mapTMDBSearchResults(decoded.results ?? [], fallbackType: "movie")
    }
}
