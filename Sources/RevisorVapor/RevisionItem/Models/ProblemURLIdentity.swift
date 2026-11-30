import Foundation

struct ProblemURLIdentity: Equatable, Sendable {

    enum Source: String, CaseIterable, Sendable {
        case leetCode = "leetcode"

        var parser: any ProblemURLParser.Type {
            switch self {
            case .leetCode: LeetCodeProblemURLParser.self
            }
        }
    }

    let source: Source
    let key: String

    init?(platformURL: String?) {
        guard let url = platformURL?.lowercased() else { return nil }

        for source in Source.allCases {
            if let key = source.parser.problemKey(in: url) {
                self.source = source
                self.key = key
                return
            }
        }

        return nil
    }
}

protocol ProblemURLParser {
    /// The first capture group contains the problem key used in storage and lookup.
    static var keyPattern: String { get }
}

extension ProblemURLParser {
    static func problemKey(in url: String) -> String? {
        guard let pattern = try? NSRegularExpression(pattern: keyPattern),
              let match = pattern.firstMatch(in: url, range: NSRange(url.startIndex..., in: url)),
              let keyRange = Range(match.range(at: 1), in: url) else {
            return nil
        }
        return String(url[keyRange])
    }
}
