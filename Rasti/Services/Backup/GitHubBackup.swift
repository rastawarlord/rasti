//
//  GitHubBackup.swift
//  Rasti
//
//  Uploads one file to a GitHub repository through the Contents API.
//  Needs a fine-grained token with Contents read and write on that repo.
//  Runs only when the user asks for a backup.
//

import Foundation

enum GitHubError: LocalizedError {
    case badURL
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "The repository name or owner is not valid."
        case .http(401):
            return "GitHub rejected the token. Check that it is still valid."
        case .http(403):
            return "GitHub refused the request. Check the token's Contents permission."
        case .http(404):
            return "GitHub cannot find that repository. Check the owner and name, and that the token can see it."
        case .http(let code):
            return "GitHub returned an error (HTTP \(code))."
        }
    }
}

struct GitHubBackup: Sendable {
    /// Keychain account name for the token.
    static let tokenAccount = "github-token"

    let owner: String
    let repo: String
    var path: String = "decks/rasti-decks.json"

    init(owner: String, repo: String, path: String = "decks/rasti-decks.json") {
        self.owner = owner
        self.repo = repo
        self.path = path
    }

    var contentsURL: URL? {
        URL(string: "https://api.github.com/repos/\(owner)/\(repo)/contents/\(path)")
    }

    static func request(url: URL, method: String, token: String, body: Data? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    /// Body for a PUT. Includes `sha` only when replacing an existing file.
    static func putBody(content: Data, message: String, sha: String?) throws -> Data {
        struct Body: Encodable {
            let message: String
            let content: String
            let sha: String?
        }
        return try JSONEncoder().encode(
            Body(message: message, content: content.base64EncodedString(), sha: sha)
        )
    }

    func upload(_ data: Data, token: String, message: String) async throws {
        guard let url = contentsURL else { throw GitHubError.badURL }

        // Find the current file's sha, if it already exists, so the update is allowed.
        let (getData, getResponse) = try await URLSession.shared.data(
            for: Self.request(url: url, method: "GET", token: token)
        )
        let getStatus = (getResponse as? HTTPURLResponse)?.statusCode ?? 0
        var sha: String?
        switch getStatus {
        case 200:
            struct Existing: Decodable { let sha: String }
            sha = try JSONDecoder().decode(Existing.self, from: getData).sha
        case 404:
            sha = nil
        default:
            throw GitHubError.http(getStatus)
        }

        let body = try Self.putBody(content: data, message: message, sha: sha)
        let (_, putResponse) = try await URLSession.shared.data(
            for: Self.request(url: url, method: "PUT", token: token, body: body)
        )
        let putStatus = (putResponse as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...201).contains(putStatus) else { throw GitHubError.http(putStatus) }
    }
}
