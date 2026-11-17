import Foundation
import Vapor

struct TagsService: Sendable {
    
    private let repository: any TagsRepository

    init(repository: any TagsRepository) {
        self.repository = repository
    }

    func tags(for userID: UUID) async throws -> TagsDTO {
        let tags = try await repository.tags(for: userID)
        return TagsDTO(tags: try tags.map { try TagMapper.map($0) })
    }

    func create(_ name: String, for userID: UUID) async throws -> TagDTO {
        let tag = try await repository.create(validatedName(name), for: userID)
        return try TagMapper.map(tag)
    }

    func update(itemID: UUID, _ name: String, for userID: UUID) async throws -> TagDTO {
        let tag = try await repository.update(itemID: itemID, validatedName(name), for: userID)
        return try TagMapper.map(tag)
    }

    func get(itemID: UUID, for userID: UUID) async throws -> TagDTO? {
        guard let tag = try await repository.get(itemID: itemID, for: userID) else {
            return nil
        }
        return try TagMapper.map(tag)
    }

    func delete(itemID: UUID, for userID: UUID) async throws {
        try await repository.delete(itemID: itemID, for: userID)
    }

    private func validatedName(_ name: String) throws -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            throw Abort(.badRequest, reason: "Tag name must not be empty")
        }
        return name
    }
}
