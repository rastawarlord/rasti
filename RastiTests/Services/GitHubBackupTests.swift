//
//  GitHubBackupTests.swift
//  RastiTests
//
//  Checks the GitHub request pieces without touching the network.
//

import Foundation
import Testing
@testable import Rasti

@Suite("GitHub backup")
struct GitHubBackupTests {
    @Test("Contents URL points at the owner, repo and path")
    func contentsURL() throws {
        let backup = GitHubBackup(owner: "someone", repo: "rasti-decks")
        let url = try #require(backup.contentsURL)
        #expect(url.absoluteString == "https://api.github.com/repos/someone/rasti-decks/contents/decks/rasti-decks.json")
    }

    @Test("Requests send the token as a bearer header and ask for JSON")
    func requestHeaders() throws {
        let url = try #require(URL(string: "https://api.github.com/x"))
        let request = GitHubBackup.request(url: url, method: "GET", token: "abc")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/vnd.github+json")
        #expect(request.httpMethod == "GET")
        #expect(request.httpBody == nil)
    }

    @Test("PUT body carries base64 content and the commit message")
    func putBodyBase64() throws {
        let data = Data("hello".utf8)
        let body = try GitHubBackup.putBody(content: data, message: "msg", sha: nil)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["content"] as? String == data.base64EncodedString())
        #expect(json["message"] as? String == "msg")
    }

    @Test("PUT body omits sha for a new file and includes it for an update")
    func putBodySha() throws {
        let newBody = try GitHubBackup.putBody(content: Data(), message: "m", sha: nil)
        let newJSON = try #require(try JSONSerialization.jsonObject(with: newBody) as? [String: Any])
        #expect(newJSON["sha"] == nil)

        let updateBody = try GitHubBackup.putBody(content: Data(), message: "m", sha: "abc123")
        let updateJSON = try #require(try JSONSerialization.jsonObject(with: updateBody) as? [String: Any])
        #expect(updateJSON["sha"] as? String == "abc123")
    }

    @Test("Error messages explain a rejected token and a missing repo")
    func errorMessages() {
        #expect(GitHubError.http(401).errorDescription?.contains("rejected") == true)
        #expect(GitHubError.http(404).errorDescription?.contains("repository") == true)
    }
}
