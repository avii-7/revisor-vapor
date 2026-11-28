import Vapor

struct DashboardResponse: Content {
    
    let profile: Profile
    let revisionInfo: RevisionInfo
    let revisionStats: [RevisionStat]

    struct Profile: Content {
        let userId: UUID
        let firstName: String
        let lastName: String
        let email: String
        let profilePicture: String
    }

    struct RevisionInfo: Content {
        let state: State
        let title: String
        let subtitle: String?
        let ctaText: String?
        let dueItemCount: Int
        let nextItem: ItemPreview?
        let nextRevisionAt: Date?

        enum State: String, Content {
            case ready
            case completed
            case empty
        }

        struct ItemPreview: Content {
            let id: UUID
            let title: String
        }
    }

    struct RevisionStat: Content {
        let id: String
        let title: String
        let value: String
    }
}

extension DashboardResponse.Profile {
    init(_ user: User) throws {
        self.init(
            userId: try user.requireID(),
            firstName: user.firstName,
            lastName: user.lastName,
            email: user.email,
            profilePicture: user.profilePicture ?? ""
        )
    }
}

extension DashboardResponse.RevisionInfo {
    static let empty = Self(state: .empty, dueItemCount: 0)

    init(state: State, dueItemCount: Int, nextItem: ItemPreview? = nil, nextRevisionAt: Date? = nil) {
        let title: String
        let subtitle: String?
        let ctaText: String?

        switch state {
        case .ready:
            title = "Revisions are due"
            subtitle = nil
            ctaText = "Start revising"
        case .completed:
            title = "You're all caught up"
            subtitle = nil
            ctaText = nil
        case .empty:
            title = "No revision items yet"
            subtitle = "Add your first item to start revising."
            ctaText = "Add an item"
        }

        self.init(
            state: state,
            title: title,
            subtitle: subtitle,
            ctaText: ctaText,
            dueItemCount: dueItemCount,
            nextItem: nextItem,
            nextRevisionAt: nextRevisionAt
        )
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(state, forKey: .state)
        try container.encode(title, forKey: .title)
        try container.encode(subtitle, forKey: .subtitle)
        try container.encode(ctaText, forKey: .ctaText)
        try container.encode(dueItemCount, forKey: .dueItemCount)
        try container.encodeIfPresent(nextItem, forKey: .nextItem)
        try container.encodeIfPresent(nextRevisionAt, forKey: .nextRevisionAt)
    }
}
