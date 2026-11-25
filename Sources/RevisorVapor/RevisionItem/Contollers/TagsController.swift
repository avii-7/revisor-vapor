//
//  TagsController.swift
//  RevisorVapor
//
//  Created by A7 - P on 13/11/26.
//

import Vapor

final class TagsController: RouteCollection, Sendable {

    private let service: TagsService

    init(service: TagsService) {
        self.service = service
    }

    func boot(routes: any RoutesBuilder) throws {
        let group = routes.grouped(["tags"])
        let tagID = PathComponent.parameter(ParameterConstants.id)

        group.get(use: allTags)
        group.post(use: create)
        group.patch(tagID, use: update)
        group.delete(tagID, use: delete)
    }

    private func allTags(req: Request) async throws -> Response {
        let user = try req.auth.require(UserAuthenticatable.self)
        let dto = try await service.tags(for: user.userId)

        let response = Response(status: .ok)
        try response.content.encode(dto)
        return response
    }
    
    private func create(req: Request) async throws -> Response {
        let user = try req.auth.require(UserAuthenticatable.self)
        let userId = user.userId
        
        let itemDTO = try req.content.decode(CreateTagRequestDTO.self)
        
        let createdItem = try await service.create(itemDTO.name, for: userId)

        let response = Response(status: .created)
        try response.content.encode(createdItem)
        return response
    }

    private func update(req: Request) async throws -> Response {
        let user = try req.auth.require(UserAuthenticatable.self)
        let id = try req.parameters.require(ParameterConstants.id)
        guard let tagID = UUID(uuidString: id) else {
            throw Abort(.badRequest, reason: "Tag ID must be a valid UUID")
        }

        let dto = try req.content.decode(CreateTagRequestDTO.self)
        let tag = try await service.update(itemID: tagID, dto.name, for: user.userId)

        let response = Response(status: .ok)
        try response.content.encode(tag)
        return response
    }

    private func delete(req: Request) async throws -> Response {
        let user = try req.auth.require(UserAuthenticatable.self)
        let id = try req.parameters.require(ParameterConstants.id)
        guard let itemID = UUID(uuidString: id) else {
            throw Abort(.badRequest, reason: "Tag ID must be a valid UUID")
        }

        try await service.delete(itemID: itemID, for: user.userId)
        return Response(status: .noContent)
    }
}
