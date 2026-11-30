//
//  RevisionItemDTO.swift
//  RevisorVapor
//
//  Created by Avii 🔥 on 28/08/25.
//

import Foundation
import Vapor

struct RevisionItemsQueryDTO: Decodable {
    let page: Int
    let size: Int
    let tagIDs: [UUID]?

    enum CodingKeys: String, CodingKey {
        case page, size
        case tagIDs = "tag_ids"
    }
}

struct RevisionItemPlatformURLDTO: Decodable {
    let platformUrl: String

    enum CodingKeys: String, CodingKey {
        case platformUrl = "platform_url"
    }
}

struct RevisionItemImportPreviewDTO: Content {
    let title: String
    let platformUrl: String
    let content: String
}

struct RevisionItemLookupResponseDTO: Content {
    let id: UUID?
}

struct RevisionItemConflictResponseDTO: Content {
    let id: UUID
    let error: Bool
    let reason: String

    init(id: UUID) {
        self.id = id
        self.error = true
        self.reason = "This problem is already saved."
    }

    func makeResponse() throws -> Response {
        let response = Response(status: .conflict)
        try response.content.encode(self)
        return response
    }
}

struct FolderDTO: Content {
    
    let id: UUID
    
    let name: String
}

struct NextRevision: Content {
    
    let easy: Date
    
    let good: Date
    
    let hard: Date
    
    let again: Date
}

struct PreviewRevisionItemResponseDTO: Content {
    
    let id: UUID
    
    let title: String
    
    let subtitle: String?
    
    let revisionCount: Int
    
    let lastReview: Date?
    
    let tagIDs: [UUID]?
    
    let folder: FolderDTO?

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, revisionCount, lastReview, folder
        case tagIDs = "tag_ids"
    }
}

struct RevisionItemResponseDTO: Content {
    
    let id: UUID
    
    let title: String
    
    let content: String?
    
    let platformUrl: String?
    
    let keyIntuition: String?
    
    let solutionCode: String?
    
    let nextRevision: NextRevision?
    
    let due: Date
    
    let revisionCount: Int
    
    let lastReview: Date?
    
    let tagIDs: [UUID]?
    
    let folder: FolderDTO?

    enum CodingKeys: String, CodingKey {
        case id, title, content, platformUrl, keyIntuition, solutionCode
        case nextRevision, due, revisionCount, lastReview, folder
        case tagIDs = "tag_ids"
    }
}

struct RevisionItemCreateRequestDTO: Decodable {
    
    let title: String
    
    let content: String?
    
    let platformUrl: String?
    
    let keyIntuition: String?
    
    let solutionCode: String?
    
    let tagIds: [UUID]?
    
    enum CodingKeys: String, CodingKey {
        case title, content
        case platformUrl = "platform_url"
        case keyIntuition = "key_intuition"
        case solutionCode = "solution_code"
        case tagIds = "tag_ids"
    }
}

struct RevisionItemPatchRequestDTO: Decodable {
    
    let id: UUID
    
    let title: String
    
    let content: String?
    
    let platformUrl: String?
    
    let keyIntuition: String?
    
    let solutionCode: String?
    
    let tagIds: [UUID]?
    
    enum CodingKeys: String, CodingKey {
        case id, title, content
        case platformUrl = "platform_url"
        case keyIntuition = "key_intuition"
        case solutionCode = "solution_code"
        case tagIds = "tag_ids"
    }
}

struct RevisionItemSubmitRatingDTO: Content {
    let rating: InputRating
}
