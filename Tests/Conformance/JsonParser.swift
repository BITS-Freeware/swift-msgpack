/// A parsed JSON value that preserves the exact token text of numbers and
/// records booleans as their own case.
///
/// `JSONSerialization` (and `NSNumber`) cannot reliably distinguish an
/// integer number from a floating-point number, or a boolean from a number,
/// on a cross-platform basis. The conformance suite needs both distinctions,
/// so this parser keeps the raw text of each number token.
enum JsonValue: Sendable {
    case null
    case bool(Bool)
    case number(String)
    case string(String)
    case array([JsonValue])
    case object([(key: String, value: JsonValue)])

    var asBool: Bool? {
        if case .bool(let b) = self { return b }
        return nil
    }
    var asNumber: String? {
        if case .number(let s) = self { return s }
        return nil
    }
    var asString: String? {
        if case .string(let s) = self { return s }
        return nil
    }
    var asArray: [JsonValue]? {
        if case .array(let a) = self { return a }
        return nil
    }
    var asObject: [(key: String, value: JsonValue)]? {
        if case .object(let o) = self { return o }
        return nil
    }
    /// Look up a member of a JSON object by key.
    func member(_ key: String) -> JsonValue? {
        guard case .object(let o) = self else { return nil }
        return o.first(where: { $0.key == key })?.value
    }
}

/// A small recursive-descent JSON parser.
enum JsonParser {
    enum JsonParseError: Error { case malformed }

    static func parse(_ text: String) throws -> JsonValue {
        var i = text.startIndex
        let v = try parseValue(text, &i)
        skipWS(text, &i)
        guard i == text.endIndex else {
            throw JsonParseError.malformed
        }
        return v
    }

    private static func skipWS(_ s: String, _ i: inout String.Index) {
        while i < s.endIndex, s[i] == " " || s[i] == "\n" || s[i] == "\t" || s[i] == "\r" {
            i = s.index(after: i)
        }
    }

    private static func parseValue(_ s: String, _ i: inout String.Index) throws -> JsonValue {
        skipWS(s, &i)
        guard i < s.endIndex else { throw JsonParseError.malformed }
        switch s[i] {
        case "{": return try parseObject(s, &i)
        case "[": return try parseArray(s, &i)
        case "\"": return .string(try parseString(s, &i))
        case "t", "f": return try parseBool(s, &i)
        case "n": return try parseNull(s, &i)
        default: return try parseNumber(s, &i)
        }
    }

    private static func parseObject(_ s: String, _ i: inout String.Index) throws -> JsonValue {
        i = s.index(after: i) // consume {
        var entries: [(key: String, value: JsonValue)] = []
        skipWS(s, &i)
        if i < s.endIndex, s[i] == "}" {
            i = s.index(after: i)
            return .object(entries)
        }
        while true {
            skipWS(s, &i)
            guard i < s.endIndex, s[i] == "\"" else { throw JsonParseError.malformed }
            let key = try parseString(s, &i)
            skipWS(s, &i)
            guard i < s.endIndex, s[i] == ":" else { throw JsonParseError.malformed }
            i = s.index(after: i)
            let value = try parseValue(s, &i)
            entries.append((key: key, value: value))
            skipWS(s, &i)
            guard i < s.endIndex else { throw JsonParseError.malformed }
            if s[i] == "," {
                i = s.index(after: i)
            } else if s[i] == "}" {
                i = s.index(after: i)
                break
            } else {
                throw JsonParseError.malformed
            }
        }
        return .object(entries)
    }

    private static func parseArray(_ s: String, _ i: inout String.Index) throws -> JsonValue {
        i = s.index(after: i) // consume [
        var items: [JsonValue] = []
        skipWS(s, &i)
        if i < s.endIndex, s[i] == "]" {
            i = s.index(after: i)
            return .array(items)
        }
        while true {
            let v = try parseValue(s, &i)
            items.append(v)
            skipWS(s, &i)
            guard i < s.endIndex else { throw JsonParseError.malformed }
            if s[i] == "," {
                i = s.index(after: i)
            } else if s[i] == "]" {
                i = s.index(after: i)
                break
            } else {
                throw JsonParseError.malformed
            }
        }
        return .array(items)
    }

    private static func parseString(_ s: String, _ i: inout String.Index) throws -> String {
        i = s.index(after: i) // consume opening "
        var out = ""
        while true {
            guard i < s.endIndex else { throw JsonParseError.malformed }
            let c = s[i]
            if c == "\"" {
                i = s.index(after: i)
                return out
            } else if c == "\\" {
                i = s.index(after: i)
                guard i < s.endIndex else { throw JsonParseError.malformed }
                let e = s[i]
                switch e {
                case "\"": out.append("\"")
                case "\\": out.append("\\")
                case "/": out.append("/")
                case "b": out.append("\u{08}")
                case "f": out.append("\u{0C}")
                case "n": out.append("\n")
                case "r": out.append("\r")
                case "t": out.append("\t")
                case "u":
                    i = s.index(after: i)
                    var hex = ""
                    for _ in 0..<4 {
                        guard i < s.endIndex else { throw JsonParseError.malformed }
                        hex.append(s[i])
                        i = s.index(after: i)
                    }
                    guard let code = UInt32(hex, radix: 16),
                          let scalar = UnicodeScalar(code) else {
                        throw JsonParseError.malformed
                    }
                    out.unicodeScalars.append(scalar)
                default:
                    throw JsonParseError.malformed
                }
                i = s.index(after: i)
            } else {
                out.append(c)
                i = s.index(after: i)
            }
        }
    }

    private static func parseBool(_ s: String, _ i: inout String.Index) throws -> JsonValue {
        if s[i] == "t" {
            let end = s.index(i, offsetBy: 4)
            guard String(s[i..<end]) == "true" else { throw JsonParseError.malformed }
            i = end
            return .bool(true)
        } else {
            let end = s.index(i, offsetBy: 5)
            guard String(s[i..<end]) == "false" else { throw JsonParseError.malformed }
            i = end
            return .bool(false)
        }
    }

    private static func parseNull(_ s: String, _ i: inout String.Index) throws -> JsonValue {
        let end = s.index(i, offsetBy: 4)
        guard String(s[i..<end]) == "null" else { throw JsonParseError.malformed }
        i = end
        return .null
    }

    private static func parseNumber(_ s: String, _ i: inout String.Index) throws -> JsonValue {
        let start = i
        if i < s.endIndex, s[i] == "-" { i = s.index(after: i) }
        while i < s.endIndex, s[i].isNumber { i = s.index(after: i) }
        if i < s.endIndex, s[i] == "." {
            i = s.index(after: i)
            while i < s.endIndex, s[i].isNumber { i = s.index(after: i) }
        }
        if i < s.endIndex, s[i] == "e" || s[i] == "E" {
            i = s.index(after: i)
            if i < s.endIndex, s[i] == "+" || s[i] == "-" { i = s.index(after: i) }
            while i < s.endIndex, s[i].isNumber { i = s.index(after: i) }
        }
        guard i > start else { throw JsonParseError.malformed }
        return .number(String(s[start..<i]))
    }
}
