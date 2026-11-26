import Vapor

struct RevisionItemPreview: Content {
    let id: UUID
    let title: String
}

enum RevisionState: String, Content {
    case ready
    case completed
    case empty
}

struct RevisionInfo: Content {
    static let empty = RevisionInfo(
        display: RevisionDisplay(state: .empty),
        nextRevisionAt: nil,
        nextItem: nil,
        dueItemCount: 0
    )

    let display: RevisionDisplay
    let nextRevisionAt: Date?
    let nextItem: RevisionItemPreview?
    let dueItemCount: Int
}

struct RevisionDisplay: Content {
    let title: String
    let subtitle: String?
    let ctaText: String?
    let state: RevisionState

    init(state: RevisionState) {
        self.state = state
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
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        try container.encode(subtitle, forKey: .subtitle)
        try container.encode(ctaText, forKey: .ctaText)
        try container.encode(state, forKey: .state)
    }
}
