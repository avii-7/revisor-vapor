//
//  RevisionRepository.swift
//  RevisorVapor
//
//  Created by Avii 🔥 on 28/08/25.
//

import Foundation
import Fluent
import FluentPostgresDriver
import Vapor

struct DuplicateRevisionItemError: Error {
    let id: UUID
}

protocol RevisionRepository: Sendable {
    
    func firstDueRevisionItem(for userID: UUID) async throws -> RevisionItem?
    
    func nextRevisionItem(for userID: UUID) async throws -> RevisionItem?
    
    func hasRevisionItems(for userID: UUID) async throws -> Bool
    
    func dueRevisionItemCount(for userID: UUID) async throws -> Int
    
    func totalRevisionItemsCount(for userID: UUID) async throws -> Int
    
    func totalRevisionsCount(for userID: UUID) async throws -> Int?
    
    func dueRevisionItems(for userID: UUID) async throws -> [RevisionItem]
    
    func previewRevisionItems(for userID: UUID) async throws -> [RevisionItem]
    
    func revisionItems(for userID: UUID, request: PageRequest, tagIDs: [UUID]?) async throws -> Page<RevisionItem>
    
    func get(itemID: UUID, for userId: UUID) async throws -> RevisionItem?
    
    func savedItemID(for key: ProblemURLIdentity, userID: UUID) async throws -> UUID?

    func updatePlatformMetadata(
        itemID: UUID, metadata: PlatformProblemMetadata, matching key: ProblemURLIdentity, for userID: UUID
    ) async throws

    func create(_ item: RevisionItem, for userID: UUID) async throws -> RevisionItem
    
    @discardableResult
    func update(_ item: RevisionItem, for userID: UUID) async throws -> RevisionItem
    
    func save(_ item: RevisionItem) async throws 
    
    func delete(itemID: UUID, for userID: UUID) async throws
}

struct RevisionPostgresRepository: RevisionRepository {
    
    private let db: any Database
    
    init(db: any Database) {
        self.db = db
    }
    
    private func query(for userID: UUID) -> QueryBuilder<RevisionItem> {
        db.query(RevisionItem.self).filter(\.$userId == userID)
    }
    
    func firstDueRevisionItem(for userID: UUID) async throws -> RevisionItem? {
        let item = try await query(for: userID)
            .filter(\.$memoryState.$due <= Date.now)
            .sort(\.$memoryState.$due)
            .first()
        
        return item
    }
    
    func nextRevisionItem(for userID: UUID) async throws -> RevisionItem? {
        let item = try await query(for: userID)
            .sort(\.$memoryState.$due)
            .first()
        
        return item
    }
    
    func hasRevisionItems(for userID: UUID) async throws -> Bool {
        let exists = try await query(for: userID).first() != nil
        return exists
    }
    
    func dueRevisionItemCount(for userID: UUID) async throws -> Int {
        let count = try await query(for: userID)
            .filter(\.$memoryState.$due <= Date.now)
            .count()
        
        return count
    }
    
    func totalRevisionsCount(for userID: UUID) async throws -> Int? {
        let count = try await query(for: userID)
            .sum(\.$memoryState.$reps)
        
        return count
    }
    
    func dueRevisionItems(for userID: UUID) async throws -> [RevisionItem] {
        let items = try await query(for: userID)
            .filter(\.$memoryState.$due <= Date.now)
            .sort(\.$memoryState.$due)
            .all()
        
        return items
    }
    
    func totalRevisionItemsCount(for userID: UUID) async throws -> Int {
        let items = try await query(for: userID)
            .count()

        return items
    }
    
    func previewRevisionItems(for userID: UUID) async throws -> [RevisionItem] {
        let items = try await query(for: userID)
            .sort(\.$updatedAt, .descending)
            .limit(DBConstants.revisionItemsPreviewCount)
            .all()
        
        return items
    }
    
    func revisionItems(for userID: UUID, request: PageRequest, tagIDs: [UUID]?) async throws -> Page<RevisionItem> {
        let query = query(for: userID)

        if let tagIDs, !tagIDs.isEmpty {
            query.filter(\.$tagIDs, .custom("&&"), tagIDs)
        }

        return try await query
            .sort(\.$updatedAt, .descending)
            .sort(\.$id, .ascending)
            .paginate(request)
    }
    
    func get(itemID: UUID, for userId: UUID) async throws -> RevisionItem? {
        let item = try await query(for: userId)
            .filter(\.$id == itemID)
            .first()
        
        return item
    }
    
    func savedItemID(for key: ProblemURLIdentity, userID: UUID) async throws -> UUID? {
        try await savedItemID(platformSource: key.source.rawValue, platformKey: key.key, userID: userID)
    }

    private func savedItemID(platformSource: String, platformKey: String, userID: UUID) async throws -> UUID? {
        try await query(for: userID)
            .field(\.$id)
            .filter(\.$platformSource == platformSource)
            .filter(\.$platformKey == platformKey)
            .first()
            .map { try $0.requireID() }
    }

    func updatePlatformMetadata(
        itemID: UUID, metadata: PlatformProblemMetadata, matching key: ProblemURLIdentity, for userID: UUID
    ) async throws {
        guard ProblemURLIdentity(platformURL: metadata.platformURL) == key else {
            throw Abort(.badGateway, reason: "The platform returned a different problem URL.")
        }

        // Fluent returns Void even if the item was deleted or changed to a different problem during the metadata fetch.
        try await query(for: userID)
            .filter(\.$id == itemID)
            .filter(\.$platformSource == key.source.rawValue)
            .filter(\.$platformKey == key.key)
            .set(\.$title, to: metadata.title)
            .set(\.$content, to: metadata.content)
            .set(\.$platformUrl, to: metadata.platformURL)
            .update()
    }

    func create(_ item: RevisionItem, for userID: UUID) async throws -> RevisionItem {
        try await write(item, for: userID) {
            try await item.create(on: db)
        }
    }
    
    func update(_ item: RevisionItem, for userID: UUID) async throws -> RevisionItem {
        let itemID = try item.requireID()
        guard let existingItem = try await get(itemID: itemID, for: userID) else {
            throw RevisionServiceError.itemNotFound(itemID, userID)
        }

        existingItem.title = item.title
        existingItem.content = item.content
        existingItem.copyPlatformURL(from: item)
        existingItem.keyIntuition = item.keyIntuition
        existingItem.solutionCode = item.solutionCode
        existingItem.tagIDs = item.tagIDs

        return try await write(existingItem, for: userID) {
            try await existingItem.update(on: db)
        }
    }

    private func write(
        _ item: RevisionItem,
        for userID: UUID,
        operation: () async throws -> Void
    ) async throws -> RevisionItem {
        do {
            try await operation()
            return item
        } catch let error as PSQLError {
            guard error.serverInfo?[.constraintName] == RevisionItem.platformIdentityConstraint,
                  let source = item.platformSource,
                  let key = item.platformKey,
                  let existingID = try await savedItemID(platformSource: source, platformKey: key, userID: userID) else {
                throw error
            }
            throw DuplicateRevisionItemError(id: existingID)
        }
    }
    
    func save(_ item: RevisionItem) async throws {
        try await item.save(on: db)
    }
    
    func delete(itemID: UUID, for userID: UUID) async throws {
        if let item = try await self.get(itemID: itemID, for: userID) {
            try await item.delete(on: db)
        }
        else {
            throw FluentError.noResults
        }
    }
}
