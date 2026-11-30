import Vapor

struct PlatformProblemController: RouteCollection, Sendable {
    let service: PlatformProblemService

    func boot(routes: any RoutesBuilder) throws {
        let revisionItems = routes.grouped("revision-items")
        revisionItems.get("lookup", use: lookup)

        let fromURL = revisionItems.grouped("from-url")
        fromURL.get(use: previewImport)
        fromURL.post(use: importItem)
        fromURL.patch(use: updatePlatformMetadata)
    }

    private func lookup(_ request: Request) async throws -> Response {
        let user = try request.auth.require(UserAuthenticatable.self)
        let platformURL = request.query[String.self, at: "platform_url"]
        let id = try await service.savedItemID(platformURL: platformURL, userID: user.userId)

        let response = Response()
        response.headers.replaceOrAdd(name: .cacheControl, value: "no-store")
        try response.content.encode(RevisionItemLookupResponseDTO(id: id))
        return response
    }

    private func previewImport(_ req: Request) async throws -> Response {
        let user = try req.auth.require(UserAuthenticatable.self)
        let input = try req.query.decode(RevisionItemPlatformURLDTO.self)
        let response: Response
        do {
            let metadata = try await service.previewImport(platformURL: input.platformUrl, userID: user.userId, client: req.client)
            let preview = Response()
            try preview.content.encode(RevisionItemImportPreviewDTO(
                title: metadata.title,
                platformUrl: metadata.platformURL,
                content: metadata.content
            ))
            response = preview
        } catch let error as DuplicateRevisionItemError {
            response = try RevisionItemConflictResponseDTO(id: error.id).makeResponse()
        }
        response.headers.replaceOrAdd(name: .cacheControl, value: "no-store")
        return response
    }

    private func importItem(_ req: Request) async throws -> Response {
        let user = try req.auth.require(UserAuthenticatable.self)
        let input = try req.content.decode(RevisionItemPlatformURLDTO.self)
        do {
            let item = try await service.importItem(platformURL: input.platformUrl, userID: user.userId, client: req.client)
            let response = Response(status: .created)
            try response.content.encode(item)
            return response
        } catch let error as DuplicateRevisionItemError {
            return try RevisionItemConflictResponseDTO(id: error.id).makeResponse()
        }
    }

    private func updatePlatformMetadata(_ req: Request) async throws -> HTTPStatus {
        let user = try req.auth.require(UserAuthenticatable.self)
        let input = try req.content.decode(RevisionItemPlatformURLDTO.self)
        try await service.updatePlatformMetadata(platformURL: input.platformUrl, userID: user.userId, client: req.client)
        return .noContent
    }
}
