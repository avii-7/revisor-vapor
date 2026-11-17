//
//  RevisionItemService.swift
//  RevisorVapor
//
//  Created by Arun on 26/06/26.
//

import Foundation
import FSRS
import FluentKit

enum RevisionServiceError: LocalizedError {
    case itemNotFound(_ id: UUID, _ userID: UUID)
    
    var errorDescription: String? {
        switch self {
        case .itemNotFound(let id, let userID): " \(id) Item not found for the userID - \(userID)"
        }
    }
}

final class RevisionService: Sendable {
    
    private let repository: any RevisionRepository
    
    private let userRepository: any UserRepository
    
    private let tagsRepository: any TagsRepository
    
    init(repository: any RevisionRepository, userRepository: any UserRepository, tagsRepository: any TagsRepository) {
        self.repository = repository
        self.userRepository = userRepository
        self.tagsRepository = tagsRepository
    }
    
    func revisionInfo(for userID: UUID) async throws -> RevisionInfo? {
        
        let hasRevisionItems = try await repository.hasRevisionItems(for: userID)
        
        guard hasRevisionItems else { return nil }
        
        if let dbItem = try await repository.firstDueRevisionItem(for: userID) {
            
            let preview = RevisionItemPreview(
                id: dbItem.id!,
                title: dbItem.title
            )

            let dueItemsCount = try await repository.dueRevisionItemCount(for: userID)
            
            return RevisionInfo(
                state: .ready,
                nextRevisionAt: nil,
                nextItem: preview,
                dueItemCount: dueItemsCount
            )
        }
        else if let nextRevisionItem = try await repository.nextRevisionItem(for: userID) {
            
            return RevisionInfo(
                state: .completed,
                nextRevisionAt: nextRevisionItem.memoryState.due,
                nextItem: nil,
                dueItemCount: .zero
            )
        }
        
        return nil
    }
    
    func revisionStats(for userID: UUID) async throws -> [RevisionStatDTO] {
        
        var stats = [RevisionStatDTO]()
        
        let revisionItemsCount = try await repository.totalRevisionItemsCount(for: userID)
        stats.append(RevisionStatDTO(type: .totalRevisions, value: String(revisionItemsCount)))
        
        let dueRevisionItemsCount = try await repository.dueRevisionItemCount(for: userID)
        stats.append(RevisionStatDTO(type: .dueRevisionItems, value: String(dueRevisionItemsCount)))
        
        let totalItemsCount = try await repository.totalRevisionItemsCount(for: userID)
        stats.append(RevisionStatDTO(type: .totalItems, value: String(totalItemsCount)))

        return stats
    }
    
    func dueRevisionItems(for userId: UUID) async throws -> [RevisionItemResponseDTO] {
        do {
            let dbItems = try await repository.dueRevisionItems(for: userId)
            
            var items: [RevisionItemResponseDTO] = []
            
            let retention = try await getRetentionRate(using: userId)
            
            let scheduler = MemoryScheduler(retention: retention)
            
            for dbItem in dbItems {
                let nextRevision = try scheduler.nextRevision(of: dbItem.memoryState)
                let item = RevisionMapper.map(dbItem, nextRevision: nextRevision)
                items.append(item)
            }
            
            return items
        }
        catch {
            print(error)
            throw error
        }
    }
    
    func previewRevisionItems(for userId: UUID) async throws -> [PreviewRevisionItemResponseDTO] {
        do {
            let dbItems = try await repository.previewRevisionItems(for: userId)
            return dbItems.map { RevisionMapper.map($0) }
        }
        catch {
            print(error)
            throw error
        }
    }
    
    func revisionItems(for userId: UUID, paginationRequest: PageRequestDTO, tagIds: [UUID]?) async throws -> PaginatedDTO<PreviewRevisionItemResponseDTO> {
        do {
            let request = PageRequest(page: paginationRequest.page, per: paginationRequest.size)
            let dbModel = try await repository.revisionItems(for: userId, request: request, tagIDs: tagIds)
            return RevisionMapper.map(dbModel)
        }
        catch {
            print(error)
            throw error
        }
    }
    
    func item(for userId: UUID, itemID: UUID) async throws -> RevisionItemResponseDTO? {
        do {
            if let dbItem = try await repository.get(itemID: itemID, for: userId) {
                return RevisionMapper.map(dbItem, nextRevision: nil)
            }
            
            return nil
        }
        catch {
            print(error)
            throw error
        }
    }
    
    func create(_ request: RevisionItemCreateRequestDTO, userID: UUID) async throws -> RevisionItemResponseDTO {
        let dbItem = RevisionMapper.map(request, userID: userID)
        
        if let tagIds = request.tagIds, !tagIds.isEmpty {
            try await tagsRepository.validateTags(tagIds, for: userID)
        }
        
        let item = try await repository.create(dbItem, for: userID)
        let dto = RevisionMapper.map(item, nextRevision: nil)
        return dto
    }
    
    func update(request: RevisionItemPatchRequestDTO, userID: UUID) async throws -> RevisionItemResponseDTO {
        
        guard let dbItem = try await repository.get(itemID: request.id, for: userID) else {
            throw RevisionServiceError.itemNotFound(request.id, userID)
        }
        
        if let tagIds = request.tagIds, !tagIds.isEmpty {
            try await tagsRepository.validateTags(tagIds, for: userID)
        }
        
        self.update(item: dbItem, with: request)
        
        let updatedItem = try await repository.update(dbItem, for: userID)
        let dto = RevisionMapper.map(updatedItem, nextRevision: nil)
        return dto
    }
    
    func review(itemID: UUID, rating: InputRating, userID: UUID) async throws {
        let dbItem = try await repository.get(itemID: itemID, for: userID)
        
        guard let dbItem else {
            throw RevisionServiceError.itemNotFound(itemID, userID)
        }
        
        let retention = try await getRetentionRate(using: userID)
        let scheduler = MemoryScheduler(retention: retention)
        
        let newMemoryState = try scheduler.review(state: dbItem.memoryState, rating: rating)
        
        dbItem.memoryState = newMemoryState
        
        try await repository.save(dbItem)
    }
    
    func delete(itemID: UUID, userID: UUID) async throws {
        try await repository.delete(itemID: itemID, for: userID)
    }
}

// MARK: - Private
private extension RevisionService {
    
    private func getRetentionRate(using userId: UUID) async throws -> Double? {
        try await userRepository.user(id: userId)?.settings.retentionRate
    }
    
    private func update(item: RevisionItem, with request: RevisionItemPatchRequestDTO) {
        item.title = request.title
        item.content = request.content
        item.platformUrl = request.platformUrl
        item.keyIntuition = request.keyIntuition
        item.solutionCode = request.solutionCode
        item.tagIDs = request.tagIds
    }
}
