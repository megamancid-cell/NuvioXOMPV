import Foundation
import SwiftUI

// MARK: - Navigation

enum AppTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case search = "Search"
    case library = "Library"
    case shuffle = "Shuffle"
    case settings = "Settings"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "rectangle.stack.fill"
        case .shuffle: return "dice.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

// MARK: - Streaming Service Hero Cards (Official Logos)

struct StreamingServiceCard: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let subtitle: String
    let keywords: [String]
    let logoURL: String
    let invertLogoOnDark: Bool
    let primaryHex: UInt32
    let secondaryHex: UInt32
    let tmdbProviderId: Int

    var gradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: primaryHex).opacity(0.28), Color(hex: secondaryHex).opacity(0.92)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static let defaults: [StreamingServiceCard] = [
        StreamingServiceCard(
            id: "netflix",
            name: "Netflix",
            subtitle: "Originals & Top 10",
            keywords: ["netflix", "nfx", "nflx"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/0/08/Netflix_2015_logo.svg/400px-Netflix_2015_logo.svg.png",
            invertLogoOnDark: false,
            primaryHex: 0xE50914,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 8
        ),
        StreamingServiceCard(
            id: "apple_tv",
            name: "Apple TV+",
            subtitle: "Apple Originals",
            keywords: ["apple", "apple tv", "appletv", "appletv+", "atp", "atv"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/2/28/Apple_TV_Plus_Logo.svg/400px-Apple_TV_Plus_Logo.svg.png",
            invertLogoOnDark: true,
            primaryHex: 0x64748B,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 350
        ),
        StreamingServiceCard(
            id: "hbo_max",
            name: "HBO Max",
            subtitle: "Series & Blockbusters",
            keywords: ["hbo", "max", "hbo max", "hbomax", "hbm"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/1/17/HBO_Max_Logo.svg/400px-HBO_Max_Logo.svg.png",
            invertLogoOnDark: true,
            primaryHex: 0x5B21B6,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 1899
        ),
        StreamingServiceCard(
            id: "disney_plus",
            name: "Disney+",
            subtitle: "Disney, Marvel & Star Wars",
            keywords: ["disney", "disney+", "disneyplus", "dnp", "dsnp"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/3/3e/Disney%2B_logo.svg/320px-Disney%2B_logo.svg.png",
            invertLogoOnDark: false,
            primaryHex: 0x0284C7,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 337
        ),
        StreamingServiceCard(
            id: "prime_video",
            name: "Prime Video",
            subtitle: "Amazon Originals",
            keywords: ["prime", "amazon", "primevideo", "amazon prime", "amp", "amzn"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/1/11/Amazon_Prime_Video_logo.svg/450px-Amazon_Prime_Video_logo.svg.png",
            invertLogoOnDark: true,
            primaryHex: 0x00A8E1,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 9
        ),
        StreamingServiceCard(
            id: "paramount_plus",
            name: "Paramount+",
            subtitle: "Movies & Series",
            keywords: ["paramount", "paramount+", "paramountplus", "pmp"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/a/a5/Paramount_Plus.svg/440px-Paramount_Plus.svg.png",
            invertLogoOnDark: true,
            primaryHex: 0x2563EB,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 531
        ),
        StreamingServiceCard(
            id: "hulu",
            name: "Hulu",
            subtitle: "TV & FX Originals",
            keywords: ["hulu", "hlu"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/e/e4/Hulu_Logo.svg/440px-Hulu_Logo.svg.png",
            invertLogoOnDark: false,
            primaryHex: 0x1CE783,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 15
        ),
        StreamingServiceCard(
            id: "peacock",
            name: "Peacock",
            subtitle: "NBCUniversal Originals",
            keywords: ["peacock", "pcp"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/d/d3/NBCUniversal_Peacock_Logo.svg/440px-NBCUniversal_Peacock_Logo.svg.png",
            invertLogoOnDark: true,
            primaryHex: 0xF59E0B,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 386
        ),
        StreamingServiceCard(
            id: "crunchyroll",
            name: "Crunchyroll",
            subtitle: "Anime & Simulcasts",
            keywords: ["crunchyroll", "crunchy", "cru", "anime"],
            logoURL: "https://upload.wikimedia.org/wikipedia/en/thumb/f/f6/Crunchyroll_Logo.svg/250px-Crunchyroll_Logo.svg.png",
            invertLogoOnDark: false,
            primaryHex: 0xF47521,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 283
        ),
        StreamingServiceCard(
            id: "starz",
            name: "Starz",
            subtitle: "Originals & Movies",
            keywords: ["starz", "stz"],
            logoURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/e/ed/Starz_2022.svg/400px-Starz_2022.svg.png",
            invertLogoOnDark: true,
            primaryHex: 0x06B6D4,
            secondaryHex: 0x090A0D,
            tmdbProviderId: 43
        )
    ]
}

// MARK: - Home Genres, Collections & Hero Enrichment

struct GenreCard: Identifiable, Hashable {
    let id: String
    let name: String
    let movieGenreId: Int
    let tvGenreId: Int
    let accentHex: UInt32
    var posterURLs: [String] = []

    static let defaults: [GenreCard] = [
        GenreCard(id: "action", name: "Action", movieGenreId: 28, tvGenreId: 10759, accentHex: 0xEF4444),
        GenreCard(id: "comedy", name: "Comedy", movieGenreId: 35, tvGenreId: 35, accentHex: 0xF59E0B),
        GenreCard(id: "drama", name: "Drama", movieGenreId: 18, tvGenreId: 18, accentHex: 0x3B82F6),
        GenreCard(id: "sci-fi", name: "Sci-Fi", movieGenreId: 878, tvGenreId: 10765, accentHex: 0x06B6D4),
        GenreCard(id: "horror", name: "Horror", movieGenreId: 27, tvGenreId: 9648, accentHex: 0x991B1B),
        GenreCard(id: "thriller", name: "Thriller", movieGenreId: 53, tvGenreId: 80, accentHex: 0x6366F1),
        GenreCard(id: "romance", name: "Romance", movieGenreId: 10749, tvGenreId: 10749, accentHex: 0xEC4899),
        GenreCard(id: "animation", name: "Animation", movieGenreId: 16, tvGenreId: 16, accentHex: 0x10B981),
        GenreCard(id: "crime", name: "Crime", movieGenreId: 80, tvGenreId: 80, accentHex: 0x64748B),
        GenreCard(id: "fantasy", name: "Fantasy", movieGenreId: 14, tvGenreId: 10765, accentHex: 0x8B5CF6),
        GenreCard(id: "adventure", name: "Adventure", movieGenreId: 12, tvGenreId: 10759, accentHex: 0xEA580C),
        GenreCard(id: "mystery", name: "Mystery", movieGenreId: 9648, tvGenreId: 9648, accentHex: 0x7C3AED),
        GenreCard(id: "family", name: "Family", movieGenreId: 10751, tvGenreId: 10751, accentHex: 0x14B8A6),
        GenreCard(id: "documentary", name: "Documentary", movieGenreId: 99, tvGenreId: 99, accentHex: 0x84CC16),
        GenreCard(id: "history", name: "History", movieGenreId: 36, tvGenreId: 10768, accentHex: 0xB45309),
        GenreCard(id: "music", name: "Music", movieGenreId: 10402, tvGenreId: 10402, accentHex: 0xDB2777),
        GenreCard(id: "war", name: "War", movieGenreId: 10752, tvGenreId: 10768, accentHex: 0x475569),
        GenreCard(id: "western", name: "Western", movieGenreId: 37, tvGenreId: 37, accentHex: 0xD97706)
    ]
}

struct CollectionCard: Identifiable, Hashable {
    let id: Int
    let name: String
    var subtitle: String
    var bio: String = ""
    var backdropURL: String?
    var posterURL: String?
    var accentHex: UInt32 = 0x38BDF8

    static let defaultPresets: [(id: Int, name: String, subtitle: String, bio: String, hex: UInt32)] = [
        (86311, "Marvel Cinematic Universe", "Avengers & Saga", "Earth's Mightiest Heroes unite across the Infinity Saga and Multiverse Saga in blockbuster crossover events.", 0xE11D48),
        (10, "Star Wars", "Skywalker Saga", "A galaxy far, far away — follow the Jedi, Sith, and Rebel Alliance across generations of galactic conflict.", 0xF59E0B),
        (1241, "Harry Potter", "Wizarding World", "Step inside Hogwarts School of Witchcraft and Wizardry as Harry, Ron, and Hermione confront the Dark Lord.", 0x6366F1),
        (119, "The Lord of the Rings", "Middle-earth", "Peter Jackson's Academy Award-winning epic chronicling the quest to destroy the One Ring in Mordor.", 0x10B981),
        (263, "The Dark Knight", "Gotham Trilogy", "Christopher Nolan's grounded, gritty vision of Bruce Wayne's war against crime in Gotham City.", 0x475569),
        (531241, "Spider-Man", "Web-Slinger Saga", "Across neighborhoods and multiverses, Peter Parker balances everyday life with the responsibility of being Spider-Man.", 0xEF4444),
        (404609, "John Wick", "Continental Saga", "A retired legendary hitman navigates the shadowy High Table underworld in relentless, stylized action.", 0xF97316),
        (9485, "Fast & Furious", "High-Octane Saga", "Street racing, impossible heists, and global espionage driven by Dominic Toretto and his crew.", 0x0EA5E9),
        (328, "Jurassic Park", "Dinosaur Saga", "Genetic engineering brings prehistoric giants back to life — and chaos follows wherever they roam.", 0x84CC16),
        (645, "James Bond", "007 Classics", "Decades of espionage, iconic gadgets, and globe-trotting missions from MI6's most famous secret agent.", 0x64748B),
        (87359, "Mission: Impossible", "IMF Operations", "Ethan Hunt and the Impossible Missions Force take on death-defying stunts and rogue intelligence syndicates.", 0x3B82F6),
        (726871, "Dune", "Arrakis Chronicles", "Denis Villeneuve's monumental sci-fi adaptation of Frank Herbert's saga on the desert planet Arrakis.", 0xD97706),
        (10194, "Toy Story", "Pixar Classics", "Woody, Buzz Lightyear, and Andy's toys embark on heartfelt adventures about friendship and growing up.", 0x38BDF8),
        (2344, "The Matrix", "Red Pill Trilogy", "Neo awakens from a simulated reality to lead humanity's rebellion against the machines.", 0x22C55E),
        (295, "Pirates of the Caribbean", "High Seas Saga", "Captain Jack Sparrow sails cursed waters in search of legendary treasure and freedom on the open sea.", 0xB45309),
        (8650, "Transformers", "Cybertron Saga", "Autobots and Decepticons clash on Earth in explosive battles for the fate of both worlds.", 0x6366F1),
        (87096, "Avatar", "Pandora Chronicles", "James Cameron's lush sci-fi epic exploring the Na'vi world of Pandora across land and ocean.", 0x06B6D4),
        (84, "Indiana Jones", "Raiders & Relics", "Archaeologist-adventurer Indiana Jones races against rival forces to uncover mythical artifacts.", 0xD97706),
        (264, "Back to the Future", "Time Travel Trilogy", "Marty McFly and Doc Brown hurtle across decades in a time-traveling DeLorean.", 0x38BDF8),
        (131635, "The Hunger Games", "Panem Saga", "Katniss Everdeen ignites a rebellion across the districts of Panem against the Capitol.", 0xF59E0B),
        (8091, "Alien", "Xenomorph Anthology", "Humanity's terrifying encounters with the deadliest organism in deep space.", 0x10B981),
        (748, "X-Men", "Mutant Saga", "Mutants fight for survival and coexistence in a world that fears their extraordinary powers.", 0x2563EB),
        (453993, "Wolverine", "Logan Chronicles", "Logan's solo journey through past trauma, honor, and his final stand.", 0xFBBF24),
        (2150, "Shrek", "Far Far Away", "An ogre, a talking donkey, and fairy-tale misfits turn classic storybook tropes upside down.", 0x84CC16),
        (86066, "Despicable Me", "Gru & Minions", "Supervillain Gru and his chaotic yellow Minions stumble into heartwarming family capers.", 0xFACC15),
        (77816, "Kung Fu Panda", "Dragon Warrior", "Po the panda rises from noodle-shop dreamer to master of kung fu in the Valley of Peace.", 0xF97316),
        (1575, "Rocky", "Italian Stallion", "Underdog boxer Rocky Balboa steps into the ring for pride, love, and redemption.", 0xDC2626),
        (2602, "Scream", "Woodsboro Slasher", "Ghostface terrorizes a new generation in Wes Craven's self-aware slasher series.", 0x991B1B),
        (656, "Saw", "Jigsaw Games", "Elaborate moral tests and twisted traps orchestrated by the Jigsaw killer.", 0xB91C1C),
        (230, "The Godfather", "Corleone Saga", "Francis Ford Coppola's landmark crime trilogy following the rise and tragic power of the Corleone family.", 0xA16207),
        (573436, "Spider-Verse", "Animated Multiverse", "Miles Morales leaps across dazzling, hand-crafted dimensions alongside Spider-People from every universe.", 0xEC4899),
        (448150, "Deadpool", "Merc with a Mouth", "Fourth-wall-breaking antihero Wade Wilson delivers irreverent humor and relentless R-rated action.", 0xDC2626),
        (422837, "Blade Runner", "Neo-Noir Sci-Fi", "Atmospheric visions of future Los Angeles exploring memory, identity, and what it means to be human.", 0x06B6D4),
        (528, "The Terminator", "Judgment Day Saga", "Cyborgs and resistance fighters battle across timelines for the fate of humanity against Skynet.", 0x64748B),
        (8945, "Mad Max", "Wasteland Anthology", "George Miller's kinetic post-apocalyptic saga of high-speed survival across the scorched Outback.", 0xEA580C),
        (121938, "The Hobbit", "Unexpected Journey", "Bilbo Baggins joins thirteen dwarves to reclaim the Lonely Mountain from the dragon Smaug.", 0x059669),
        (31562, "Bourne", "Treadstone Trilogy", "An amnesiac assassin uncovers his lethal past while evading covert intelligence agencies worldwide.", 0x3B82F6),
        (304, "Ocean's", "Las Vegas Heists", "Danny Ocean and his stylish crew pull off audacious, razor-sharp casino and art heists.", 0xF59E0B),
        (313086, "The Conjuring", "Warren Case Files", "Paranormal investigators Ed and Lorraine Warren confront chilling hauntings inspired by real cases.", 0x7C3AED),
        (173710, "Planet of the Apes", "Caesar's Saga", "Caesar leads intelligent apes through rebellion, war, and the dawn of a new civilization.", 0x65A30D),
        (535313, "MonsterVerse", "Titans & Kaiju", "Godzilla, Kong, and ancient Titans collide in colossal battles for dominance over Earth.", 0x0EA5E9),
        (468222, "The Incredibles", "Parr Family", "Pixar's superhero family balances suburban life with saving the world from supervillains.", 0xEF4444),
        (89137, "How to Train Your Dragon", "Berk Trilogy", "Hiccup and Toothless forge an unlikely bond that transforms a Viking village forever.", 0x14B8A6),
        (86055, "Men in Black", "MIB Files", "Secret agents police hidden extraterrestrial life on Earth with slick suits and neuralyzers.", 0x475569)
    ]
}

struct HeroEnrichmentInfo: Hashable {
    var logoURL: String?
    var textlessPosterURL: String? = nil
    var certification: String?
    var status: String?
    var runtime: String?
    var originalLanguage: String?
    var trailerYouTubeKey: String?
    var genres: [String]?
    var description: String?
}

// MARK: - Stremio Addon Models

struct LossyDecodable<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        value = try? container.decode(T.self)
    }
}

struct AddonManifest: Codable, Hashable, Identifiable {
    let id: String
    let name: String
    let description: String?
    let version: String
    let logo: String?
    let resources: [AddonResource]
    let types: [String]
    let idPrefixes: [String]?
    let catalogs: [AddonCatalog]?

    enum CodingKeys: String, CodingKey {
        case id, name, description, version, logo, resources, types, idPrefixes, catalogs
    }

    init(
        id: String,
        name: String,
        description: String? = nil,
        version: String,
        logo: String? = nil,
        resources: [AddonResource] = [],
        types: [String] = [],
        idPrefixes: [String]? = nil,
        catalogs: [AddonCatalog]? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.version = version
        self.logo = logo
        self.resources = resources
        self.types = types
        self.idPrefixes = idPrefixes
        self.catalogs = catalogs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedId = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? "xperience.addon"
        let decodedName = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? "Xperience"
        let decodedDesc = try container.decodeIfPresent(String.self, forKey: .description)
        let decodedVersion = try container.decodeIfPresent(String.self, forKey: .version) ?? "1.0.0"
        let decodedLogo = try container.decodeIfPresent(String.self, forKey: .logo)
        let decodedTypes = try container.decodeIfPresent([String].self, forKey: .types) ?? []
        let decodedIdPrefixes = try container.decodeIfPresent([String].self, forKey: .idPrefixes)
        let decodedCatalogs: [AddonCatalog]?
        if let lossy = try? container.decodeIfPresent([LossyDecodable<AddonCatalog>].self, forKey: .catalogs) {
            decodedCatalogs = lossy.compactMap(\.value)
        } else {
            decodedCatalogs = nil
        }

        let decodedResources: [AddonResource]
        if let rawResources = try? container.decode([AddonResourceOrString].self, forKey: .resources) {
            decodedResources = rawResources.map {
                $0.toResource(defaultTypes: decodedTypes, defaultPrefixes: decodedIdPrefixes ?? [])
            }
        } else {
            decodedResources = []
        }

        self.id = decodedId
        self.name = decodedName
        self.description = decodedDesc
        self.version = decodedVersion
        self.logo = decodedLogo
        self.types = decodedTypes
        self.idPrefixes = decodedIdPrefixes
        self.catalogs = decodedCatalogs
        self.resources = decodedResources
    }

    func supportsResource(_ resourceName: String, type: String, id: String) -> Bool {
        supportsResource(resourceName, type: type, ids: [id])
    }

    func supportsResource(_ resourceName: String, type: String, ids: [String]) -> Bool {
        let normalizedType = type.lowercased()
        return resources.contains { resource in
            guard resource.name == resourceName else { return false }
            let effectiveTypes = resource.types.isEmpty ? types : resource.types
            let typeMatch = effectiveTypes.isEmpty
                || effectiveTypes.contains { $0.lowercased() == normalizedType }
                || (normalizedType == "anime" && effectiveTypes.contains { $0.lowercased() == "series" || $0.lowercased() == "movie" })
            let effectivePrefixes = resource.idPrefixes.isEmpty ? (idPrefixes ?? []) : resource.idPrefixes
            let prefixMatch = effectivePrefixes.isEmpty || ids.contains { candidate in
                effectivePrefixes.contains { candidate.hasPrefix($0) }
            }
            return typeMatch && prefixMatch
        }
    }

    func preferredID(for resourceName: String, type: String, candidateIDs: [String]) -> String? {
        let normalizedType = type.lowercased()
        for resource in resources where resource.name == resourceName {
            let effectiveTypes = resource.types.isEmpty ? types : resource.types
            let typeMatch = effectiveTypes.isEmpty
                || effectiveTypes.contains { $0.lowercased() == normalizedType }
                || (normalizedType == "anime" && effectiveTypes.contains { $0.lowercased() == "series" || $0.lowercased() == "movie" })
            guard typeMatch else { continue }
            let effectivePrefixes = resource.idPrefixes.isEmpty ? (idPrefixes ?? []) : resource.idPrefixes
            if effectivePrefixes.isEmpty {
                return candidateIDs.first
            }
            if let matched = candidateIDs.first(where: { candidate in
                effectivePrefixes.contains { candidate.hasPrefix($0) }
            }) {
                return matched
            }
        }
        return nil
    }
}

private enum AddonResourceOrString: Codable {
    case string(String)
    case object(AddonResource)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let str = try? container.decode(String.self) {
            self = .string(str)
        } else {
            self = .object(try container.decode(AddonResource.self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let str): try container.encode(str)
        case .object(let obj): try container.encode(obj)
        }
    }

    func toResource(defaultTypes: [String], defaultPrefixes: [String]) -> AddonResource {
        switch self {
        case .string(let name):
            return AddonResource(name: name, types: defaultTypes, idPrefixes: defaultPrefixes)
        case .object(let obj):
            return obj
        }
    }
}

struct AddonResource: Codable, Hashable {
    let name: String
    let types: [String]
    let idPrefixes: [String]

    enum CodingKeys: String, CodingKey {
        case name, types, idPrefixes
    }

    init(name: String, types: [String] = [], idPrefixes: [String] = []) {
        self.name = name
        self.types = types
        self.idPrefixes = idPrefixes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try container.decode(String.self, forKey: .name)
        self.types = try container.decodeIfPresent([String].self, forKey: .types) ?? []
        self.idPrefixes = try container.decodeIfPresent([String].self, forKey: .idPrefixes) ?? []
    }
}

struct AddonCatalog: Codable, Hashable, Identifiable {
    let type: String
    let id: String
    let name: String?
    let extra: [AddonExtraProperty]?
    let extraSupported: [String]?

    enum CodingKeys: String, CodingKey {
        case type, id, name, extra, extraSupported
    }

    init(type: String, id: String, name: String? = nil, extra: [AddonExtraProperty]? = nil, extraSupported: [String]? = nil) {
        self.type = type
        self.id = id
        self.name = name
        self.extra = extra
        self.extraSupported = extraSupported
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.type = try container.decode(String.self, forKey: .type)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try? container.decodeIfPresent(String.self, forKey: .name)
        self.extraSupported = try? container.decodeIfPresent([String].self, forKey: .extraSupported)
        if let lossy = try? container.decodeIfPresent([LossyDecodable<AddonExtraProperty>].self, forKey: .extra) {
            self.extra = lossy.compactMap(\.value)
        } else {
            self.extra = nil
        }
    }

    var displayName: String {
        name?.isEmpty == false ? name! : id.capitalized
    }

    var supportsSearch: Bool {
        (extra?.contains { $0.name == "search" } ?? false) ||
        (extraSupported?.contains("search") ?? false)
    }

    var requiresExtra: Bool {
        extra?.contains { $0.isRequired == true } ?? false
    }

    var genreOptions: [String] {
        extra?.first(where: { $0.name.lowercased() == "genre" })?.options ?? []
    }
}

struct AddonExtraProperty: Codable, Hashable {
    let name: String
    let isRequired: Bool?
    let options: [String]?

    enum CodingKeys: String, CodingKey {
        case name, isRequired, options
    }

    init(name: String, isRequired: Bool? = nil, options: [String]? = nil) {
        self.name = name
        self.isRequired = isRequired
        self.options = options
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try container.decode(String.self, forKey: .name)
        if let boolVal = try? container.decodeIfPresent(Bool.self, forKey: .isRequired) {
            self.isRequired = boolVal
        } else if let intVal = try? container.decodeIfPresent(Int.self, forKey: .isRequired) {
            self.isRequired = intVal != 0
        } else {
            self.isRequired = nil
        }
        self.options = try? container.decodeIfPresent([String].self, forKey: .options)
    }
}

struct ManagedAddon: Codable, Identifiable, Hashable {
    var id: String { manifestUrl }
    let manifestUrl: String
    var manifest: AddonManifest?
    var enabled: Bool = true
    var errorMessage: String?

    var isXperience: Bool {
        manifestUrl.localizedCaseInsensitiveContains("xperience") ||
        (manifest?.name.localizedCaseInsensitiveContains("xperience") ?? false) ||
        (manifest?.id.localizedCaseInsensitiveContains("xperience") ?? false)
    }

    var displayTitle: String {
        manifest?.name ?? URL(string: manifestUrl)?.host ?? "Addon"
    }

    var baseURL: String {
        let clean = manifestUrl.components(separatedBy: "?").first ?? manifestUrl
        if clean.lowercased().hasSuffix("/manifest.json") {
            return String(clean.dropLast("/manifest.json".count))
        }
        if clean.lowercased().hasSuffix(".json"), let slash = clean.lastIndex(of: "/") {
            return String(clean[..<slash])
        }
        return clean.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    var querySuffix: String {
        let parts = manifestUrl.components(separatedBy: "?")
        return parts.count > 1 && !parts[1].isEmpty ? "?\(parts[1])" : ""
    }
}

// MARK: - Media & Catalog Models

enum PosterShape: String, Codable, Hashable {
    case poster
    case square
    case landscape
}

struct MetaPreview: Codable, Identifiable, Hashable {
    let id: String
    let type: String
    let name: String
    var poster: String?
    var background: String?
    var logo: String?
    var posterShape: PosterShape?
    var description: String?
    var releaseInfo: String?
    var imdbRating: String?
    var genres: [String]?
    var runtime: String?

    enum CodingKeys: String, CodingKey {
        case id, type, name, poster, background, logo, posterShape, description, releaseInfo, imdbRating, genres, runtime
    }

    init(
        id: String,
        type: String,
        name: String,
        poster: String? = nil,
        background: String? = nil,
        logo: String? = nil,
        posterShape: PosterShape? = nil,
        description: String? = nil,
        releaseInfo: String? = nil,
        imdbRating: String? = nil,
        genres: [String]? = nil,
        runtime: String? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.poster = poster
        self.background = background
        self.logo = logo
        self.posterShape = posterShape
        self.description = description
        self.releaseInfo = releaseInfo
        self.imdbRating = imdbRating
        self.genres = genres
        self.runtime = runtime
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.type = try container.decode(String.self, forKey: .type)
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? id
        self.poster = try? container.decodeIfPresent(String.self, forKey: .poster)
        self.background = try? container.decodeIfPresent(String.self, forKey: .background)
        self.logo = try? container.decodeIfPresent(String.self, forKey: .logo)
        if let rawShape = try? container.decodeIfPresent(String.self, forKey: .posterShape) {
            self.posterShape = PosterShape(rawValue: rawShape.lowercased())
        } else {
            self.posterShape = nil
        }
        self.description = try? container.decodeIfPresent(String.self, forKey: .description)
        if let rel = try? container.decodeIfPresent(String.self, forKey: .releaseInfo) {
            self.releaseInfo = rel
        } else if let relInt = try? container.decodeIfPresent(Int.self, forKey: .releaseInfo) {
            self.releaseInfo = String(relInt)
        } else {
            self.releaseInfo = nil
        }
        if let ratingStr = try? container.decodeIfPresent(String.self, forKey: .imdbRating) {
            self.imdbRating = ratingStr
        } else if let ratingNum = try? container.decodeIfPresent(Double.self, forKey: .imdbRating) {
            self.imdbRating = String(format: "%.1f", ratingNum)
        } else {
            self.imdbRating = nil
        }
        self.genres = try? container.decodeIfPresent([String].self, forKey: .genres)
        self.runtime = try? container.decodeIfPresent(String.self, forKey: .runtime)
    }

    var stableKey: String { "\(type):\(id)" }
    var yearText: String? { releaseInfo?.components(separatedBy: "–").first }
    var yearString: String? { yearText }
    var logoURL: URL? { logo.flatMap { URL(string: $0) } }

    var posterURL: URL? { poster.flatMap { URL(string: $0) } }
    var backgroundURL: URL? { background.flatMap { URL(string: $0) } }
    var isAnime: Bool {
        type.lowercased() == "anime" ||
        (genres?.contains { $0.localizedCaseInsensitiveContains("anime") || $0.localizedCaseInsensitiveContains("animation") } ?? false)
    }
}

struct CatalogResponse: Codable {
    let metas: [MetaPreview]

    enum CodingKeys: String, CodingKey {
        case metas
    }

    init(metas: [MetaPreview]) {
        self.metas = metas
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lossy = (try? container.decodeIfPresent([LossyDecodable<MetaPreview>].self, forKey: .metas)) ?? []
        self.metas = lossy.compactMap(\.value)
    }
}

struct HomeCatalogSection: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let addonName: String
    let addon: ManagedAddon
    let catalog: AddonCatalog
    var items: [MetaPreview]
    var initialExtraPath: String? = nil
    var tmdbGenreId: Int? = nil
    var tmdbProviderId: Int? = nil
}

// MARK: - Meta Details & Anime Filler Models

struct MetaDetailsResponse: Codable {
    let meta: MetaDetails
}

struct CastCredit: Codable, Hashable, Identifiable {
    var id: String { "\(personId ?? 0)|\(name)|\(role ?? "")" }
    let personId: Int?
    let name: String
    let role: String?
    let profilePath: String?

    var profileURL: URL? {
        guard let profilePath, !profilePath.isEmpty else { return nil }
        if profilePath.hasPrefix("http") { return URL(string: profilePath) }
        return URL(string: "https://image.tmdb.org/t/p/w185\(profilePath)")
    }

    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

struct ProductionEntity: Codable, Hashable, Identifiable {
    let id: Int
    let name: String
    let logoPath: String?

    var logoURL: URL? {
        guard let logoPath, !logoPath.isEmpty else { return nil }
        if logoPath.hasPrefix("http") { return URL(string: logoPath) }
        return URL(string: "https://image.tmdb.org/t/p/w300\(logoPath)")
    }
}

struct MetaDetails: Codable, Identifiable, Hashable {
    let id: String
    let type: String
    let name: String
    var imdbId: String?
    var poster: String?
    var background: String?
    var logo: String?
    var description: String?
    var releaseInfo: String?
    var status: String?
    var imdbRating: String?
    var runtime: String?
    var genres: [String]?
    var director: [String]?
    var writer: [String]?
    var rated: String?
    var cast: [String]?
    var country: String?
    var awards: String?
    var videos: [MetaVideo]?
    var trailers: [MetaTrailer]?
    var trailerStreams: [TrailerStream]?
    var tmdbId: Int?
    var castCredits: [CastCredit]?
    var productionCompanies: [ProductionEntity]?
    var networks: [ProductionEntity]?
    var originCountry: [String]?
    var originalLanguage: String?
    var certification: String?
    var recommendations: [MetaPreview]?
    var collectionName: String?
    var collectionItems: [MetaPreview]?
    var heroPosterURL: String? = nil

    var primaryYouTubeTrailerId: String? {
        trailers?.first(where: { !$0.source.isEmpty })?.source
    }

    var primaryTrailerStreamURL: URL? {
        trailerStreams?.compactMap { $0.url }.compactMap { URL(string: $0) }.first
    }

    var asPreview: MetaPreview {
        MetaPreview(
            id: id,
            type: type,
            name: name,
            poster: poster,
            background: background,
            logo: logo,
            description: description,
            releaseInfo: releaseInfo,
            imdbRating: imdbRating,
            genres: genres,
            runtime: runtime
        )
    }
}

enum AnimeEpisodeTag: String, Codable, Hashable {
    case canon
    case mixed
    case filler
}

struct MetaVideo: Codable, Identifiable, Hashable {
    let id: String
    let title: String?
    let name: String?
    let released: String?
    let thumbnail: String?
    let season: Int?
    let episode: Int?
    let overview: String?
    var isFiller: Bool?
    var isMixed: Bool?

    var displayTitle: String {
        if let title, !title.isEmpty { return title }
        if let name, !name.isEmpty { return name }
        if let episode { return "Episode \(episode)" }
        return "Episode"
    }

    var thumbnailURL: URL? { thumbnail.flatMap { URL(string: $0) } }
    var seasonNumber: Int { season ?? 0 }
    var episodeNumber: Int { episode ?? 0 }

    var animeTag: AnimeEpisodeTag {
        if isMixed == true { return .mixed }
        if isFiller == true { return .filler }
        let text = "\(displayTitle) \(overview ?? "")".lowercased()
        if text.contains("mixed canon") { return .mixed }
        if text.contains("filler") || text.contains("recap") { return .filler }
        return .canon
    }
}

// MARK: - Stream Models

struct StreamsResponse: Codable {
    let streams: [StreamItem]

    enum CodingKeys: String, CodingKey {
        case streams
    }

    init(streams: [StreamItem]) {
        self.streams = streams
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lossy = (try? container.decodeIfPresent([LossyDecodable<StreamItem>].self, forKey: .streams)) ?? []
        self.streams = lossy.compactMap(\.value)
    }
}

enum StreamFilterOption: String, CaseIterable, Identifiable {
    case all = "All"
    case fourK = "4K"
    case hd = "1080p"
    case cached = "Cached"

    var id: String { rawValue }
}

struct StreamItem: Codable, Identifiable, Hashable {
    var id: String {
        [addonName ?? "", name ?? "", title ?? "", url ?? "", infoHash ?? ""].joined(separator: "|")
    }

    let name: String?
    let title: String?
    let description: String?
    let url: String?
    let infoHash: String?
    let fileIdx: Int?
    let externalUrl: String?
    let ytId: String?
    let subtitles: [StreamSubtitle]?
    let headers: [String: String]?
    let behaviorHints: StreamBehaviorHints?
    var addonName: String?
    var sourceTag: String?
    var repoName: String?

    enum CodingKeys: String, CodingKey {
        case name, title, description, url, infoHash, fileIdx, externalUrl, ytId, subtitles, headers, behaviorHints, addonName, sourceTag, repoName
    }

    init(
        name: String? = nil,
        title: String? = nil,
        description: String? = nil,
        url: String? = nil,
        infoHash: String? = nil,
        fileIdx: Int? = nil,
        externalUrl: String? = nil,
        ytId: String? = nil,
        subtitles: [StreamSubtitle]? = nil,
        headers: [String: String]? = nil,
        behaviorHints: StreamBehaviorHints? = nil,
        addonName: String? = nil,
        sourceTag: String? = nil,
        repoName: String? = nil
    ) {
        self.name = name
        self.title = title
        self.description = description
        self.url = url
        self.infoHash = infoHash
        self.fileIdx = fileIdx
        self.externalUrl = externalUrl
        self.ytId = ytId
        self.subtitles = subtitles
        self.headers = headers
        self.behaviorHints = behaviorHints
        self.addonName = addonName
        self.sourceTag = sourceTag
        self.repoName = repoName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try? container.decodeIfPresent(String.self, forKey: .name)
        self.title = try? container.decodeIfPresent(String.self, forKey: .title)
        self.description = try? container.decodeIfPresent(String.self, forKey: .description)
        self.url = try? container.decodeIfPresent(String.self, forKey: .url)
        self.infoHash = try? container.decodeIfPresent(String.self, forKey: .infoHash)
        if let intIdx = try? container.decodeIfPresent(Int.self, forKey: .fileIdx) {
            self.fileIdx = intIdx
        } else if let strIdx = try? container.decodeIfPresent(String.self, forKey: .fileIdx) {
            self.fileIdx = Int(strIdx)
        } else {
            self.fileIdx = nil
        }
        self.externalUrl = try? container.decodeIfPresent(String.self, forKey: .externalUrl)
        self.ytId = try? container.decodeIfPresent(String.self, forKey: .ytId)
        if let lossySubs = try? container.decodeIfPresent([LossyDecodable<StreamSubtitle>].self, forKey: .subtitles) {
            self.subtitles = lossySubs.compactMap(\.value)
        } else {
            self.subtitles = nil
        }
        self.headers = try? container.decodeIfPresent([String: String].self, forKey: .headers)
        self.behaviorHints = try? container.decodeIfPresent(StreamBehaviorHints.self, forKey: .behaviorHints)
        self.addonName = try? container.decodeIfPresent(String.self, forKey: .addonName)
        self.sourceTag = try? container.decodeIfPresent(String.self, forKey: .sourceTag)
        self.repoName = try? container.decodeIfPresent(String.self, forKey: .repoName)
    }

    var requestHeaders: [String: String] {
        var merged: [String: String] = [:]
        if let top = headers {
            for (k, v) in top { merged[k] = v }
        }
        if let bhHeaders = behaviorHints?.headers {
            for (k, v) in bhHeaders { merged[k] = v }
        }
        if let proxyReq = behaviorHints?.proxyHeaders?.request {
            for (k, v) in proxyReq { merged[k] = v }
        }
        return merged
    }

    var displayName: String {
        name?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? addonName ?? "Stream"
    }

    var displayDescription: String {
        (description ?? title)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    var playableURL: URL? {
        guard let raw = url?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              !raw.hasPrefix("magnet:"),
              !raw.hasPrefix("torrent:") else { return nil }
        if let direct = URL(string: raw) { return direct }
        if let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            return URL(string: encoded)
        }
        return nil
    }

    var is4K: Bool {
        let text = "\(displayName) \(displayDescription)".uppercased()
        return text.contains("2160P") || text.contains("4K")
    }

    var is1080p: Bool {
        let text = "\(displayName) \(displayDescription)".uppercased()
        return text.contains("1080P")
    }

    var isCached: Bool {
        let text = "\(displayName) \(displayDescription)".uppercased()
        return text.contains("⚡") || text.contains("CACHED") || text.contains("[RD+]") || text.contains("[AD+]")
    }

    var qualityScore: Int {
        var score = 0
        if isCached { score += 100 }
        if is4K { score += 40 }
        else if is1080p { score += 20 }
        if playableURL != nil { score += 10 }
        return score
    }

    var detectedBadges: [String] {
        let text = "\(displayName) \(displayDescription) \(url ?? "")".uppercased()
        var badges: [String] = []
        if is4K { badges.append("4K") }
        else if is1080p { badges.append("1080p") }
        else if text.contains("720P") { badges.append("720p") }

        if text.contains("DV") || text.contains("DOLBY VISION") { badges.append("DV") }
        else if text.contains("HDR") { badges.append("HDR") }

        if text.contains("HEVC") || text.contains("X265") || text.contains("H265") { badges.append("HEVC") }
        else if text.contains("H264") || text.contains("X264") || text.contains("H.264") { badges.append("H.264") }

        if text.contains("ATMOS") { badges.append("Atmos") }
        else if text.contains("EAC3") || text.contains("DDP") || text.contains("DD+") { badges.append("DD+") }
        else if text.contains("AC3") { badges.append("AC3") }
        else if text.contains("AAC") { badges.append("AAC") }
        else if text.contains("DTS") { badges.append("DTS") }

        if text.contains("7.1") { badges.append("7.1") }
        else if text.contains("5.1") { badges.append("5.1") }
        else if text.contains("2.0") { badges.append("2.0") }

        if isCached { badges.append("Cached") }
        return badges
    }
}

struct StreamSubtitle: Codable, Hashable {
    let url: String
    let lang: String?

    enum CodingKeys: String, CodingKey {
        case url, lang
    }

    init(url: String, lang: String? = nil) {
        self.url = url
        self.lang = lang
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.url = try container.decode(String.self, forKey: .url)
        self.lang = try? container.decodeIfPresent(String.self, forKey: .lang)
    }
}

struct StreamBehaviorHints: Codable, Hashable {
    struct ProxyHeaders: Codable, Hashable {
        let request: [String: String]?
    }
    let proxyHeaders: ProxyHeaders?
    let headers: [String: String]?

    enum CodingKeys: String, CodingKey {
        case proxyHeaders, headers
    }

    init(proxyHeaders: ProxyHeaders? = nil, headers: [String: String]? = nil) {
        self.proxyHeaders = proxyHeaders
        self.headers = headers
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.proxyHeaders = try? container.decodeIfPresent(ProxyHeaders.self, forKey: .proxyHeaders)
        self.headers = try? container.decodeIfPresent([String: String].self, forKey: .headers)
    }
}

// MARK: - Watch Progress, Live TV & Eye Filters

struct WatchProgressItem: Codable, Identifiable, Hashable {
    var id: String { videoId ?? meta.stableKey }
    let meta: MetaPreview
    var videoId: String?
    var episodeTitle: String?
    var season: Int?
    var episode: Int?
    var positionSeconds: Double
    var durationSeconds: Double
    var updatedAt: Date

    var progressFraction: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(max(positionSeconds / durationSeconds, 0), 1)
    }
}

struct LiveChannel: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let group: String
    let streamURL: String
    let logoURL: String?
    var tvgId: String? = nil
    var headers: [String: String] = [:]

    var groupList: [String] {
        let parts = group.components(separatedBy: ";")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? ["General"] : parts
    }

    var qualityBadge: String? {
        for tag in ["2160p", "4K", "1080p", "720p", "480p", "360p"] {
            if name.localizedCaseInsensitiveContains("(\(tag))") || name.localizedCaseInsensitiveContains("[\(tag)]") {
                return tag
            }
        }
        return nil
    }

    var isGeoBlocked: Bool {
        name.localizedCaseInsensitiveContains("[geo-blocked]") || name.localizedCaseInsensitiveContains("geo-blocked")
    }

    var cleanName: String {
        var s = name
        for tag in ["(2160p)", "(4K)", "(1080p)", "(720p)", "(480p)", "(360p)", "[Geo-blocked]", "[geo-blocked]", "[Not 24/7]"] {
            s = s.replacingOccurrences(of: tag, with: "", options: .caseInsensitive)
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct LivePlaylistSource: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var url: String?
    var channels: [LiveChannel]
    var isEnabled: Bool = true
    var updatedAt: Date = Date()
}

struct EPGProgram: Identifiable, Hashable {
    var id: String { "\(channelId)|\(start.timeIntervalSince1970)|\(title)" }
    let channelId: String
    let title: String
    let description: String?
    let start: Date
    let stop: Date

    var progressFraction: Double {
        let now = Date()
        let total = stop.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(max(now.timeIntervalSince(start) / total, 0), 1)
    }
}

enum EyeFilterMode: String, CaseIterable, Identifiable, Codable {
    case off = "Off"
    case warmNight = "Warm Night"
    case dimmer = "Late-Night Dimmer"
    case monochrome = "Monochrome"

    var id: String { rawValue }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}


enum HeroDisplayMode: String, CaseIterable, Identifiable, Codable {
    case off = "Off"
    case card = "Card"
    case fullBleed = "Full-bleed"

    var id: String { rawValue }
}

enum GlassUIStyle: String, CaseIterable, Identifiable, Codable {
    case dark = "Dark"
    case balanced = "Balanced"
    case vivid = "Vivid"

    var id: String { rawValue }
}

enum NightModeLevel: String, CaseIterable, Identifiable, Codable {
    case off = "Off"
    case light = "Light (+6 dB)"
    case medium = "Medium (+10 dB)"
    case strong = "Strong (+15 dB)"

    var id: String { rawValue }

    var volumeMultiplier: Float {
        switch self {
        case .off: return 1.0
        case .light: return 1.25
        case .medium: return 1.5
        case .strong: return 1.85
        }
    }
}


struct MetaTrailer: Codable, Hashable {
    let source: String
    let type: String?
}

struct TrailerStream: Codable, Hashable {
    let title: String?
    let url: String?
    let ytId: String?
}

struct SubtitlesResponse: Codable {
    let subtitles: [SubtitleTrack]
}

struct SubtitleTrack: Codable, Identifiable, Hashable {
    let id: String
    let url: String
    let lang: String
    var addonName: String?

    enum CodingKeys: String, CodingKey {
        case id, url, lang, addonName
    }

    init(id: String, url: String, lang: String, addonName: String? = nil) {
        self.id = id
        self.url = url
        self.lang = lang
        self.addonName = addonName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.url = try c.decode(String.self, forKey: .url)
        self.lang = (try? c.decodeIfPresent(String.self, forKey: .lang)) ?? "eng"
        if let strId = try? c.decode(String.self, forKey: .id) {
            self.id = strId
        } else if let intId = try? c.decode(Int.self, forKey: .id) {
            self.id = String(intId)
        } else {
            self.id = self.url
        }
        self.addonName = try? c.decodeIfPresent(String.self, forKey: .addonName)
    }

    var displayLanguage: String {
        let code = lang.lowercased()
        let map: [String: String] = [
            "eng": "English", "en": "English",
            "spa": "Spanish", "es": "Spanish",
            "fre": "French", "fra": "French", "fr": "French",
            "ger": "German", "deu": "German", "de": "German",
            "ita": "Italian", "it": "Italian",
            "por": "Portuguese", "pt": "Portuguese", "pob": "Portuguese (BR)",
            "jpn": "Japanese", "ja": "Japanese",
            "kor": "Korean", "ko": "Korean",
            "ara": "Arabic", "ar": "Arabic",
            "rus": "Russian", "ru": "Russian",
            "chi": "Chinese", "zho": "Chinese", "zh": "Chinese",
            "dut": "Dutch", "nld": "Dutch", "nl": "Dutch",
            "pol": "Polish", "pl": "Polish",
            "tur": "Turkish", "tr": "Turkish"
        ]
        return map[code] ?? lang.uppercased()
    }
}


struct WebSourceSite: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var baseURL: String
    var searchURLTemplate: String?
    var createdAt: Date = Date()
}

struct DetectedWebStream: Identifiable, Hashable {
    let id: String
    let url: String
    let title: String
    let kind: String
    let headers: [String: String]
}


// MARK: - Nuvio JS Plugin Repositories & Providers

enum ScrapersConcurrencyOption: Int, CaseIterable, Identifiable, Codable {
    case one = 1
    case two = 2
    case three = 3
    case five = 5
    case ten = 10
    case unlimited = 0

    var id: Int { rawValue }

    var label: String {
        rawValue == 0 ? "Unlimited" : "\(rawValue)"
    }
}

struct PluginProvider: Identifiable, Codable, Hashable {
    let id: String
    let providerId: String
    let repoId: String
    var repoName: String
    var name: String
    var description: String
    var version: String
    var supportedTypes: [String]
    var scriptURL: String
    var iconURL: String?
    var enabled: Bool = true
    var customSettings: [String: String] = [:]
}

struct PluginRepository: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var version: String
    var manifestURL: String
    var description: String?
    var providers: [PluginProvider]
    var updatedAt: Date = Date()
}

enum AppIconOption: String, CaseIterable, Identifiable, Codable {
    case aurora = "AppIcon"
    case glass = "AppIconGlass"
    case neon = "AppIconNeon"
    case crimson = "AppIconCrimson"
    case emerald = "AppIconEmerald"
    case gold = "AppIconGold"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .aurora: return "Aurora"
        case .glass: return "Liquid Glass"
        case .neon: return "AMOLED Neon"
        case .crimson: return "Crimson"
        case .emerald: return "Emerald"
        case .gold: return "Obsidian Gold"
        }
    }

    var subtitle: String {
        switch self {
        case .aurora: return "Default"
        case .glass: return "Frosted"
        case .neon: return "Pitch Black"
        case .crimson: return "Cinema"
        case .emerald: return "Mint Glow"
        case .gold: return "Luxe"
        }
    }

    var resourceName: String { rawValue }

    var alternateIconName: String? {
        self == .aurora ? nil : rawValue
    }

    var accentHex: UInt32 {
        switch self {
        case .aurora: return 0x38BDF8
        case .glass: return 0xBAE6FD
        case .neon: return 0xEC4899
        case .crimson: return 0xFB7185
        case .emerald: return 0x34D399
        case .gold: return 0xFBBF24
        }
    }

    var fallbackColors: [UInt32] {
        switch self {
        case .aurora: return [0x22D3EE, 0x3B82F6, 0xA855F7]
        case .glass: return [0xE2E8F0, 0x94A3B8, 0xBAE6FD]
        case .neon: return [0x06B6D4, 0xEC4899]
        case .crimson: return [0xE11D48, 0xFB7185]
        case .emerald: return [0x10B981, 0x06B6D4]
        case .gold: return [0xFDE68A, 0xD97706]
        }
    }
}


// MARK: - IntroDB, Offline Downloads & Release Calendar

struct IntroDBSegment: Codable, Hashable {
    let startSec: Double?
    let endSec: Double?
    let startMs: Double?
    let endMs: Double?

    enum CodingKeys: String, CodingKey {
        case startSec = "start_sec"
        case endSec = "end_sec"
        case startMs = "start_ms"
        case endMs = "end_ms"
    }

    var resolvedStartSeconds: Double? {
        if let startSec { return startSec }
        if let startMs { return startMs / 1000.0 }
        return nil
    }

    var resolvedEndSeconds: Double? {
        if let endSec { return endSec }
        if let endMs { return endMs / 1000.0 }
        return nil
    }
}

struct IntroDBResponse: Codable {
    let intro: IntroDBSegment?
    let recap: IntroDBSegment?
    let outro: IntroDBSegment?
    let postCredits: IntroDBSegment?

    enum CodingKeys: String, CodingKey {
        case intro, recap, outro
        case postCredits = "post_credits"
    }
}

struct PlayerSkipSegment: Identifiable, Hashable {
    let id: String
    let label: String
    let startSeconds: Double
    let endSeconds: Double
    let autoSkip: Bool
}

enum DownloadState: String, Codable, Hashable {
    case downloading
    case completed
    case failed
}

struct DownloadedItem: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String?
    let meta: MetaPreview
    let season: Int?
    let episode: Int?
    let sourceURL: URL
    let localFileName: String
    var progress: Double
    var fileSizeBytes: Int64
    var state: DownloadState
    var errorMessage: String?
    let createdAt: Date

    var localURL: URL? {
        guard state == .completed else { return nil }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        return docs?.appendingPathComponent("NuvioXODownloads", isDirectory: true).appendingPathComponent(localFileName)
    }

    var formattedSize: String {
        guard fileSizeBytes > 0 else { return "" }
        return ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }
}

struct ReleaseCalendarEntry: Identifiable, Hashable {
    let id: String
    let show: MetaPreview
    let season: Int
    let episode: Int
    let episodeTitle: String
    let airDate: Date
    let overview: String?
}
