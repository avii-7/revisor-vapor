import Fluent
import FluentSQL
import Foundation
import Vapor

enum TagsRepositoryError: AbortError {
    
    case invalidTagIDs
    case itemNotFound
    case duplicateName
    
    var status: HTTPResponseStatus {
        switch self {
        case .invalidTagIDs: .badRequest
        case .itemNotFound: .notFound
        case .duplicateName: .conflict
        }
    }
    
    var reason: String {
        switch self {
        case .invalidTagIDs: "Invalid tag ID"
        case .itemNotFound: "Item not found"
        case .duplicateName: "A tag with this name already exists"
        }
    }
}

protocol TagsRepository: Sendable {
    
    func tags(for userID: UUID) async throws -> [RevisionItemTag]
    
    func validateTags(_ tagIDs: [UUID], for userID: UUID) async throws

    func exists(named name: String, for userID: UUID, excluding itemID: UUID?) async throws -> Bool
    
    func create(_ text: String, for userID: UUID) async throws -> RevisionItemTag
    
    func update(itemID: UUID, _ text: String, for userID: UUID) async throws -> RevisionItemTag
    
    func get(itemID: UUID, for userId: UUID) async throws -> RevisionItemTag?
    
    func delete(itemID: UUID, for userID: UUID) async throws
}

struct TagsPostgresRepository: TagsRepository {
    
    private let db: any Database
    
    init(db: any Database) {
        self.db = db
    }
    
    private func query(for userID: UUID) -> QueryBuilder<RevisionItemTag> {
        db.query(RevisionItemTag.self)
            .filter(\.$userId == userID)
    }

    func tags(for userID: UUID) async throws -> [RevisionItemTag] {
        try await query(for: userID)
            .sort(\.$title, .ascending)
            .all()
    }
    
    func create(_ text: String, for userID: UUID) async throws -> RevisionItemTag {
        let item = RevisionItemTag(userId: userID, title: text)
        try await item.create(on: db)
        return item
    }
    
    func update(itemID: UUID, _ text: String, for userID: UUID) async throws -> RevisionItemTag {
        
        if let existingItem = try await query(for: userID)
            .filter(\.$id == itemID)
            .first() {
            existingItem.title = text
            try await existingItem.update(on: db)
            return existingItem
        }
        else {
            throw TagsRepositoryError.itemNotFound
        }
    }
    
    func get(itemID: UUID, for userId: UUID) async throws -> RevisionItemTag? {
        let item = try await query(for: userId)
            .filter(\.$id == itemID)
            .first()
        
        return item
    }
    
    func delete(itemID: UUID, for userID: UUID) async throws {
        try await db.transaction { transaction in
            // Use the same transaction for ownership lookup, cleanup, and deletion.
            let repository = TagsPostgresRepository(db: transaction)
            guard let tag = try await repository.get(itemID: itemID, for: userID) else {
                throw TagsRepositoryError.itemNotFound
            }

            try await repository.removeTagFromRevisionItems(tagID: itemID, for: userID)
            try await tag.delete(on: transaction)
        }
    }
    
    func validateTags(_ tagIDs: [UUID], for userID: UUID) async throws {
        let uniqueTagIDs = Array(Set(tagIDs))
        
        let count = try await query(for: userID)
            .filter(\.$id ~~ uniqueTagIDs)
            .count()
        
        if count != uniqueTagIDs.count {
            throw TagsRepositoryError.invalidTagIDs
        }
    }

    func exists(named name: String, for userID: UUID, excluding itemID: UUID?) async throws -> Bool {
        let query = query(for: userID)
            .filter(.sql(embed: "LOWER(BTRIM(\(ident: "title"))) = LOWER(BTRIM(\(bind: name)))"))

        if let itemID {
            query.filter(\.$id != itemID)
        }

        return try await query.first() != nil
    }

    private func removeTagFromRevisionItems(tagID: UUID, for userID: UUID) async throws {
        guard let sql = db as? any SQLDatabase else {
            throw Abort(.internalServerError, reason: "Tag deletion requires a SQL database")
        }

        // array_remove keeps the other tag IDs. @> selects arrays containing this ID.
        let cleanupQuery: SQLQueryString = """
            UPDATE \(ident: RevisionItem.schema)
            SET \(ident: "tags_ids") = array_remove(\(ident: "tags_ids"), \(bind: tagID)::uuid),
                \(ident: "updated_at") = \(bind: Date())
            WHERE \(ident: "user_id") = \(bind: userID)
              AND \(ident: "tags_ids") @> ARRAY[\(bind: tagID)]::uuid[]
            """

        try await sql.raw(cleanupQuery).run()
    }
}
