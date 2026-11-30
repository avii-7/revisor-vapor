import Foundation
import Vapor

struct PlatformProblemService: Sendable {

    private let repository: any RevisionRepository

    init(repository: any RevisionRepository) {
        self.repository = repository
    }

    func savedItemID(platformURL: String?, userID: UUID) async throws -> UUID? {
        let key = try problemIdentity(for: platformURL)
        return try await repository.savedItemID(for: key, userID: userID)
    }

    func previewImport(platformURL: String, userID: UUID, client: any Client) async throws -> PlatformProblemMetadata {
        let key = try problemIdentity(for: platformURL)
        if let id = try await repository.savedItemID(for: key, userID: userID) {
            throw DuplicateRevisionItemError(id: id)
        }
        return try await fetchMetadata(for: key, client: client)
    }

    func importItem(platformURL: String, userID: UUID, client: any Client) async throws -> RevisionItemResponseDTO {
        let metadata = try await previewImport(platformURL: platformURL, userID: userID, client: client)
        let item = RevisionItem(
            userId: userID,
            title: metadata.title,
            content: metadata.content,
            platformUrl: metadata.platformURL
        )
        let created = try await repository.create(item, for: userID)
        return RevisionMapper.map(created, nextRevision: nil)
    }

    func updatePlatformMetadata(platformURL: String, userID: UUID, client: any Client) async throws {
        let key = try problemIdentity(for: platformURL)
        guard let itemID = try await repository.savedItemID(for: key, userID: userID) else {
            throw Abort(.notFound, reason: "This problem is no longer saved at that link.")
        }

        let metadata = try await fetchMetadata(for: key, client: client)
        try await repository.updatePlatformMetadata(itemID: itemID, metadata: metadata, matching: key, for: userID)
    }

    private func problemIdentity(for platformURL: String?) throws -> ProblemURLIdentity {
        guard let key = ProblemURLIdentity(platformURL: platformURL) else {
            throw Abort(.badRequest, reason: "A supported problem URL is required.")
        }
        return key
    }

    private func fetchMetadata(for key: ProblemURLIdentity, client: any Client) async throws -> PlatformProblemMetadata {
        switch key.source {
        case .leetCode: try await LeetCodeProblemMetadataService.fetch(slug: key.key, client: client)
        }
    }
}
