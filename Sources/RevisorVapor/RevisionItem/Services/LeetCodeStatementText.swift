import Foundation

enum LeetCodeStatementText {

    private static let entities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
        "times": "×", "divide": "÷", "minus": "−", "plusmn": "±", "le": "≤", "ge": "≥",
        "ne": "≠", "infin": "∞", "middot": "·", "rarr": "→", "larr": "←",
        "ndash": "–", "mdash": "—", "hellip": "…", "lsquo": "‘", "rsquo": "’",
        "ldquo": "“", "rdquo": "”", "thinsp": " ", "ensp": " ", "emsp": " ",
    ]

    // Keep line breaks, list items and inline exponent notation. Saved statements
    // are rendered as text, so markup from the remote provider stays inert.
    static func render(_ html: String) -> String {
        let text = html
            .replacingOccurrences(of: #"(?is)<!--.*?-->|<(script|style)\b[^>]*>.*?</\1\s*>"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)<img\b[^>]*?\balt\s*=\s*(["'])(.*?)\1[^>]*>"#, with: "$2", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)<sup\b[^>]*>"#, with: "^", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)<sub\b[^>]*>"#, with: "_", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)<li\b[^>]*>"#, with: "\n• ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)<br\b[^>]*>|</(?:p|div|pre|h[1-6]|li|tr|blockquote)\s*>"#, with: "\n", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)</(?:td|th)\s*>"#, with: "  ", options: .regularExpression)
            .replacingOccurrences(of: #"<(?:"[^"]*"|'[^']*'|[^'"<>])*>"#, with: "", options: .regularExpression)

        return decodeEntities(text)
            .replacingOccurrences(of: #"(?m)[\t ]+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\r?\n(?:[\t ]*\r?\n){2,}"#, with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeEntities(_ text: String) -> String {
        guard let pattern = try? NSRegularExpression(pattern: #"&(#(?:[xX][a-fA-F0-9]+|[0-9]+)|[a-zA-Z][a-zA-Z0-9]*);"#) else {
            return text
        }
        let matches = pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
        let decoded = NSMutableString(string: text)
        for match in matches.reversed() {
            guard let nameRange = Range(match.range(at: 1), in: text),
                  let replacement = decodeEntity(String(text[nameRange])) else { continue }
            decoded.replaceCharacters(in: match.range, with: replacement)
        }
        return String(decoded)
    }

    private static func decodeEntity(_ name: String) -> String? {
        if let replacement = entities[name] { return replacement }
        guard name.hasPrefix("#") else { return nil }

        let number = name.dropFirst()
        let isHex = number.first?.lowercased() == "x"
        let digits = isHex ? number.dropFirst() : number
        guard let value = UInt32(digits, radix: isHex ? 16 : 10),
              let scalar = Unicode.Scalar(value) else { return nil }
        return String(scalar)
    }
}
