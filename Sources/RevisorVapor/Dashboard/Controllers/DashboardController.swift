//
//  DashboardController.swift
//  RevisorVapor
//
//  Created by Arun on 04/06/26.
//

import Vapor

struct DashboardController: RouteCollection, Sendable {
    
    private let revisionService: RevisionService
    
    private let userRepository: any UserRepository
    
    init(revisionService: RevisionService, userRepository: any UserRepository) {
        self.revisionService = revisionService
        self.userRepository = userRepository
    }
    
    func boot(routes: any RoutesBuilder) throws {
        routes.get("dashboard", use: dashboard)
    }
    
    private func dashboard(_ req: Request) async throws -> Response {
        
        let userAuthenticable = try req.auth.require(UserAuthenticatable.self)
        
        let userID = userAuthenticable.userId
        
        let profile = try await getProfile(using: userID)
        
        let info = try await revisionService.revisionInfo(for: userID)
        
        let stats = try await revisionService.revisionStats(for: userID)
        
        let dashboard = DashboardResponse(profile: profile, revisionInfo: info, revisionStats: stats)

        let response = Response(status: .ok)
        try response.content.encode(dashboard)
        return response
    }
    
    private func getProfile(using userId: UUID) async throws -> DashboardResponse.Profile {
        guard let user = try await userRepository.user(id: userId) else {
            throw Abort(.notFound)
        }
        
        return try DashboardResponse.Profile(user)
    }
}
