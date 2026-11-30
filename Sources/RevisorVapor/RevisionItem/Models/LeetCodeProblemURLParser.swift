enum LeetCodeProblemURLParser: ProblemURLParser {
    static let keyPattern = #"^[[:space:]]*https?://(?:www\.)?leetcode\.com/problems/([a-z0-9]+(?:-[a-z0-9]+)*)(?:[/?#]|[[:space:]]*$)"#
}
