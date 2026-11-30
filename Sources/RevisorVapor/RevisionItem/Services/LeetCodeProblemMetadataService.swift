import Foundation
import Vapor

struct PlatformProblemMetadata: Sendable {
    let title: String
    let platformURL: String
    let content: String
}

enum LeetCodeProblemMetadataService {
    private struct Query: Encodable {
        let query = """
            query ProblemMetadata($slug: String!) {
                question(titleSlug: $slug) { title titleSlug content isPaidOnly }
            }
            """
        let variables: [String: String]
    }

    private struct Result: Decodable {
        struct Payload: Decodable {
            struct Question: Decodable {
                let title: String
                let titleSlug: String
                let content: String?
                let isPaidOnly: Bool
            }

            let question: Question?
        }

        let data: Payload?
    }

    static func fetch(slug: String, client: any Client) async throws -> PlatformProblemMetadata {
        let response: ClientResponse
        do {
            response = try await client.post("https://leetcode.com/graphql/") { request in
                request.timeout = .seconds(8)
                request.headers.add(name: .accept, value: "application/json")
                try request.content.encode(Query(variables: ["slug": slug]), as: .json)
            }
        } catch {
            throw unavailable
        }

        guard response.status == .ok,
              let result = try? response.content.decode(Result.self),
              let data = result.data else {
            throw unavailable
        }
        guard let question = data.question, question.titleSlug == slug else {
            throw Abort(.unprocessableEntity, reason: "LeetCode couldn’t find this problem.")
        }
        guard !question.isPaidOnly else {
            throw Abort(.unprocessableEntity, reason: "This LeetCode problem requires a subscription.")
        }
        guard let html = question.content else { throw unavailable }

        let title = question.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = LeetCodeStatementText.render(html)
        guard !title.isEmpty, !content.isEmpty else { throw unavailable }

        return PlatformProblemMetadata(
            title: title,
            platformURL: "https://leetcode.com/problems/\(slug)/",
            content: content
        )
    }

    private static var unavailable: Abort {
        Abort(.badGateway, reason: "Couldn’t fetch the problem from LeetCode. Try again.")
    }
}
