import Fluent
import Foundation

struct DefaultTagsSeed {
    func prepare(for userID: UUID, on database: any Database) async throws {
        let titles = ["Amazon", "Facebook", "Adobe", "Google", "Microsoft", "Apple", "Oracle", "Meta", "Zomato", "Netflix", "Uber", "Snapchat", "KukuFM"]
        let tags = titles.map { RevisionItemTag(userId: userID, title: $0) }
        try await tags.create(on: database)
    }
}
