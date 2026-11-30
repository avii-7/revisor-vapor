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
    
    func revisionInfo(for userID: UUID) async throws -> DashboardResponse.RevisionInfo {
        let hasRevisionItems = try await repository.hasRevisionItems(for: userID)

        guard hasRevisionItems else { return .empty }
        
        if let dbItem = try await repository.firstDueRevisionItem(for: userID) {
            
            let preview = DashboardResponse.RevisionInfo.ItemPreview(
                id: try dbItem.requireID(),
                title: dbItem.title
            )

            let dueItemsCount = try await repository.dueRevisionItemCount(for: userID)
            
            return .init(
                state: .ready,
                dueItemCount: dueItemsCount,
                nextItem: preview
            )
        }
        else if let nextRevisionItem = try await repository.nextRevisionItem(for: userID) {
            
            return .init(
                state: .completed,
                dueItemCount: .zero,
                nextRevisionAt: nextRevisionItem.memoryState.due
            )
        }
        
        return .empty
    }
    
    func revisionStats(for userID: UUID) async throws -> [DashboardResponse.RevisionStat] {
        let dueRevisionItemsCount = try await repository.dueRevisionItemCount(for: userID)
        let totalItemsCount = try await repository.totalRevisionItemsCount(for: userID)

        return [
            .init(id: "due_revision_items", title: "Due Revision Items", value: String(dueRevisionItemsCount)),
            .init(id: "total_items", title: "Total items", value: String(totalItemsCount)),
        ]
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
        item.setPlatformURL(request.platformUrl)
        item.keyIntuition = request.keyIntuition
        item.solutionCode = request.solutionCode
        item.tagIDs = request.tagIds
    }
}
