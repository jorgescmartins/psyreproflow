import Foundation

// Tiny expression evaluator for REDCap-style branching logic.
// Supported:
//   [variable]            -> looks up value as string
//   "literal" / 'literal' -> string literal
//   numeric literals
//   = == != <> <= >= < >  (REDCap uses single '=')
//   and  or  AND  OR  &&  ||
//   parentheses
//
// Comparisons: try numeric first; fall back to string.
// "Blank" semantics: a missing variable resolves to empty string ""; numeric ops on blank are false.

enum BranchingLogic {

    static func evaluate(_ expression: String, lookup: (String) -> String?) -> Bool {
        let trimmed = expression.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }  // no logic == always show
        var parser = Parser(source: trimmed, lookup: lookup)
        let result = parser.parseExpression()
        return parser.failed ? true : result.asBool
    }

    // MARK: - Value

    enum Value {
        case string(String)
        case number(Double)
        case bool(Bool)

        var asBool: Bool {
            switch self {
            case .bool(let b): return b
            case .number(let n): return n != 0
            case .string(let s): return !s.isEmpty && s != "0"
            }
        }
        var asString: String {
            switch self {
            case .string(let s): return s
            case .number(let n):
                if n == n.rounded() { return String(Int64(n)) }
                return String(n)
            case .bool(let b): return b ? "1" : "0"
            }
        }
        var asNumber: Double? {
            switch self {
            case .number(let n): return n
            case .bool(let b): return b ? 1 : 0
            case .string(let s):
                return Double(s.trimmingCharacters(in: .whitespaces))
            }
        }
    }

    // MARK: - Parser

    struct Parser {
        let source: String
        let lookup: (String) -> String?
        var index: String.Index
        var failed = false

        init(source: String, lookup: @escaping (String) -> String?) {
            self.source = source
            self.lookup = lookup
            self.index = source.startIndex
        }

        mutating func parseExpression() -> Value { parseOr() }

        // or
        mutating func parseOr() -> Value {
            var left = parseAnd()
            while matchKeyword("or") || matchSymbol("||") {
                let right = parseAnd()
                left = .bool(left.asBool || right.asBool)
            }
            return left
        }

        // and
        mutating func parseAnd() -> Value {
            var left = parseComparison()
            while matchKeyword("and") || matchSymbol("&&") {
                let right = parseComparison()
                left = .bool(left.asBool && right.asBool)
            }
            return left
        }

        // comparison
        mutating func parseComparison() -> Value {
            let left = parsePrimary()
            skipSpaces()
            // try operators, longest first
            let ops = ["<=", ">=", "==", "!=", "<>", "=", "<", ">"]
            for op in ops {
                if peekSymbol(op) {
                    consume(op.count)
                    let right = parsePrimary()
                    return .bool(compare(left, right, op: op))
                }
            }
            return left
        }

        // primary: literal | [var] | (expr)
        mutating func parsePrimary() -> Value {
            skipSpaces()
            guard index < source.endIndex else { failed = true; return .bool(false) }
            let c = source[index]
            if c == "(" {
                advance()
                let v = parseExpression()
                skipSpaces()
                if peekSymbol(")") { advance() }
                return v
            }
            if c == "[" {
                advance()
                var name = ""
                while index < source.endIndex, source[index] != "]" {
                    name.append(source[index]); advance()
                }
                if index < source.endIndex, source[index] == "]" { advance() }
                let raw = lookup(name.trimmingCharacters(in: .whitespaces)) ?? ""
                return .string(raw)
            }
            if c == "\"" || c == "'" {
                let quote = c
                advance()
                var s = ""
                while index < source.endIndex, source[index] != quote {
                    s.append(source[index]); advance()
                }
                if index < source.endIndex, source[index] == quote { advance() }
                return .string(s)
            }
            // number or keyword
            var token = ""
            while index < source.endIndex {
                let ch = source[index]
                if ch.isLetter || ch.isNumber || ch == "." || ch == "_" || ch == "-" {
                    token.append(ch); advance()
                } else { break }
            }
            if token.isEmpty { failed = true; return .bool(false) }
            if let n = Double(token) { return .number(n) }
            // bare word: treat as string
            return .string(token)
        }

        // MARK: helpers

        mutating func advance() { index = source.index(after: index) }
        mutating func consume(_ k: Int) {
            for _ in 0..<k where index < source.endIndex { advance() }
        }
        mutating func skipSpaces() {
            while index < source.endIndex, source[index].isWhitespace { advance() }
        }
        func peekSymbol(_ s: String) -> Bool {
            source[index...].hasPrefix(s)
        }
        mutating func matchSymbol(_ s: String) -> Bool {
            skipSpaces()
            guard index < source.endIndex, peekSymbol(s) else { return false }
            consume(s.count); return true
        }
        mutating func matchKeyword(_ kw: String) -> Bool {
            skipSpaces()
            let rest = source[index...]
            guard rest.lowercased().hasPrefix(kw.lowercased()) else { return false }
            // ensure word boundary
            let endIdx = source.index(index, offsetBy: kw.count, limitedBy: source.endIndex) ?? source.endIndex
            if endIdx < source.endIndex {
                let after = source[endIdx]
                if after.isLetter || after.isNumber || after == "_" { return false }
            }
            index = endIdx
            return true
        }

        func compare(_ l: Value, _ r: Value, op: String) -> Bool {
            if let ln = l.asNumber, let rn = r.asNumber {
                switch op {
                case "<": return ln < rn
                case ">": return ln > rn
                case "<=": return ln <= rn
                case ">=": return ln >= rn
                case "=", "==": return ln == rn
                case "!=", "<>": return ln != rn
                default: return false
                }
            }
            let ls = l.asString, rs = r.asString
            switch op {
            case "<": return ls < rs
            case ">": return ls > rs
            case "<=": return ls <= rs
            case ">=": return ls >= rs
            case "=", "==": return ls == rs
            case "!=", "<>": return ls != rs
            default: return false
            }
        }
    }
}
