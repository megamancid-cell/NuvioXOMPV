import Foundation

struct NuvioAccountSession: Codable, Equatable {
    let accessToken: String
    let refreshToken: String
    let userId: String
    let email: String
}

struct SyncedAddonRow: Codable {
    let url: String
    let name: String?
    let enabled: Bool?
    let sortOrder: Int?

    enum CodingKeys: String, CodingKey {
        case url
        case name
        case enabled
        case sortOrder = "sort_order"
    }
}

struct SyncedPluginItem: Codable, Identifiable, Hashable {
    var id: String { "\(repoUrl ?? "")::\(name)" }
    let name: String
    let repoUrl: String?
    let version: String?
    let enabled: Bool?

    enum CodingKeys: String, CodingKey {
        case name
        case repoUrl = "repo_url"
        case version
        case enabled
    }
}

struct SyncedLibraryRow: Codable {
    let id: String?
    let itemId: String?
    let type: String?
    let name: String?
    let poster: String?
    let year: String?

    enum CodingKeys: String, CodingKey {
        case id
        case itemId = "item_id"
        case type
        case name
        case poster
        case year
    }

    var resolvedId: String? { itemId ?? id }
}

struct SyncedProgressRow: Codable {
    let contentId: String?
    let contentType: String?
    let title: String?
    let poster: String?
    let videoId: String?
    let season: Int?
    let episode: Int?
    let currentTime: Double?
    let duration: Double?

    enum CodingKeys: String, CodingKey {
        case contentId = "content_id"
        case contentType = "content_type"
        case title
        case poster
        case videoId = "video_id"
        case season
        case episode
        case currentTime = "current_time"
        case duration
    }
}

enum NuvioAccountError: LocalizedError {
    case missingServerConfig
    case invalidURL
    case serverMessage(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingServerConfig:
            return "Enter your Nuvio / Supabase Server URL and Anon Key first."
        case .invalidURL:
            return "The Server URL is not valid."
        case .serverMessage(let msg):
            return msg
        case .invalidResponse:
            return "Unexpected response from Nuvio server."
        }
    }
}

actor NuvioAccountService {
    static let shared = NuvioAccountService()

    private struct AuthResponse: Decodable {
        struct User: Decodable {
            let id: String
            let email: String?
        }
        let accessToken: String?
        let refreshToken: String?
        let user: User?
        let errorDescription: String?
        let msg: String?
        let message: String?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case user
            case errorDescription = "error_description"
            case msg
            case message
        }
    }

    func signIn(
        baseURL: String,
        anonKey: String,
        email: String,
        password: String,
        isSignUp: Bool
    ) async throws -> NuvioAccountSession {
        let cleanBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let cleanKey = anonKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanBase.isEmpty, !cleanKey.isEmpty else {
            throw NuvioAccountError.missingServerConfig
        }

        let path = isSignUp ? "/auth/v1/signup" : "/auth/v1/token?grant_type=password"
        guard let url = URL(string: cleanBase + path) else {
            throw NuvioAccountError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(cleanKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(cleanKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode([
            "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
            "password": password
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        let decoded = try? JSONDecoder().decode(AuthResponse.self, from: data)

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let msg = decoded?.errorDescription ?? decoded?.msg ?? decoded?.message ?? "Sign in failed (HTTP \(http.statusCode))."
            throw NuvioAccountError.serverMessage(msg)
        }

        guard let access = decoded?.accessToken,
              let refresh = decoded?.refreshToken,
              let user = decoded?.user else {
            if isSignUp {
                throw NuvioAccountError.serverMessage("Account created! Check your email to confirm, then sign in.")
            }
            throw NuvioAccountError.invalidResponse
        }

        return NuvioAccountSession(
            accessToken: access,
            refreshToken: refresh,
            userId: user.id,
            email: user.email ?? email
        )
    }

    func pullAddons(baseURL: String, anonKey: String, session: NuvioAccountSession, profileId: Int) async throws -> [SyncedAddonRow] {
        let cleanBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)/rest/v1/addons?profile_id=eq.\(profileId)&order=sort_order.asc") else {
            throw NuvioAccountError.invalidURL
        }
        let data = try await authorizedRequest(url: url, method: "GET", anonKey: anonKey, accessToken: session.accessToken, body: nil)
        return (try? JSONDecoder().decode([SyncedAddonRow].self, from: data)) ?? []
    }

    func pullPlugins(baseURL: String, anonKey: String, session: NuvioAccountSession, profileId: Int) async -> [SyncedPluginItem] {
        let cleanBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)/rest/v1/plugins?profile_id=eq.\(profileId)") else { return [] }
        guard let data = try? await authorizedRequest(url: url, method: "GET", anonKey: anonKey, accessToken: session.accessToken, body: nil) else {
            return []
        }
        return (try? JSONDecoder().decode([SyncedPluginItem].self, from: data)) ?? []
    }

    func pullLibrary(baseURL: String, anonKey: String, session: NuvioAccountSession, profileId: Int) async -> [SyncedLibraryRow] {
        let cleanBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)/rest/v1/rpc/sync_pull_library") else { return [] }
        let body = try? JSONSerialization.data(withJSONObject: ["p_profile_id": profileId])
        guard let data = try? await authorizedRequest(url: url, method: "POST", anonKey: anonKey, accessToken: session.accessToken, body: body) else {
            return []
        }
        return (try? JSONDecoder().decode([SyncedLibraryRow].self, from: data)) ?? []
    }

    func pullWatchProgress(baseURL: String, anonKey: String, session: NuvioAccountSession, profileId: Int) async -> [SyncedProgressRow] {
        let cleanBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)/rest/v1/rpc/sync_pull_watch_progress") else { return [] }
        let body = try? JSONSerialization.data(withJSONObject: ["p_profile_id": profileId])
        guard let data = try? await authorizedRequest(url: url, method: "POST", anonKey: anonKey, accessToken: session.accessToken, body: body) else {
            return []
        }
        return (try? JSONDecoder().decode([SyncedProgressRow].self, from: data)) ?? []
    }

    private func authorizedRequest(
        url: URL,
        method: String,
        anonKey: String,
        accessToken: String,
        body: Data?
    ) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NuvioAccountError.serverMessage("Sync failed (HTTP \(http.statusCode)).")
        }
        return data
    }
}
