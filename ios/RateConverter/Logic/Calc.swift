import Foundation

/// 解析输入（支持全角字符、千分位和 + - * / 四则运算）并格式化金额。
/// 行为与桌面版 Calc.cs 一致。
enum Calc {

    // MARK: - 输入规整

    /// 全角转半角，去掉千分位逗号与空白
    static func normalize(_ s: String) -> String {
        var out = String()
        out.reserveCapacity(s.count)
        for ch in s {
            guard let scalar = ch.unicodeScalars.first, ch.unicodeScalars.count == 1 else {
                out.append(ch)
                continue
            }
            let v = scalar.value
            switch v {
            case 0xFF10...0xFF19:                       // ０-９
                out.append(Character(UnicodeScalar(v - 0xFF10 + 0x30)!))
            case 0xFF0E, 0x3002:                        // ．。
                out.append(".")
            case 0xFF0B:                                // ＋
                out.append("+")
            case 0xFF0D, 0x2014:                        // －—
                out.append("-")
            case 0x00D7, 0xFF0A, 0x78, 0x58:            // ×＊xX
                out.append("*")
            case 0x00F7, 0xFF0F:                        // ÷／
                out.append("/")
            case 0xFF08:                                // （
                out.append("(")
            case 0xFF09:                                // ）
                out.append(")")
            case 0x2C, 0xFF0C:                          // ,，千分位
                continue
            default:
                if scalar.properties.isWhitespace { continue }
                out.append(ch)
            }
        }
        return out
    }

    /// 除首字符外还含有运算符，才算「表达式」（纯负数不算）
    static func isExpression(_ s: String) -> Bool {
        let n = normalize(s)
        guard n.count > 1 else { return false }
        let tail = String(n.dropFirst())
        return tail.contains(where: { "+-*/()".contains($0) })
    }

    // MARK: - 求值

    /// 解析并求值；失败返回 nil（对应桌面版 TryEval 的 false）
    static func evaluate(_ s: String) -> Double? {
        let n = normalize(s)
        if n.isEmpty { return nil }
        if let plain = Double(n) {
            return plain.isFinite ? plain : nil
        }
        // 只允许数字与四则运算符
        guard n.allSatisfy({ "0123456789.+-*/()".contains($0) }) else { return nil }
        var parser = Parser(Array(n))
        guard let value = try? parser.run(), value.isFinite else { return nil }
        return value
    }

    private struct Parser {
        let chars: [Character]
        var index = 0

        init(_ chars: [Character]) { self.chars = chars }

        mutating func run() throws -> Double {
            let value = try expression()
            guard index == chars.count else { throw ParseError.invalid }
            return value
        }

        private enum ParseError: Error { case invalid }

        private mutating func expression() throws -> Double {
            var value = try term()
            while true {
                skipSpaces()
                guard let c = peek(), c == "+" || c == "-" else { break }
                index += 1
                let rhs = try term()
                value = (c == "+") ? value + rhs : value - rhs
            }
            return value
        }

        private mutating func term() throws -> Double {
            var value = try unary()
            while true {
                skipSpaces()
                guard let c = peek(), c == "*" || c == "/" else { break }
                index += 1
                let rhs = try unary()
                if c == "*" {
                    value *= rhs
                } else {
                    if rhs == 0 { throw ParseError.invalid }   // 除零视为失败
                    value /= rhs
                }
            }
            return value
        }

        private mutating func unary() throws -> Double {
            skipSpaces()
            if let c = peek(), c == "-" {
                index += 1
                return -(try unary())
            }
            if let c = peek(), c == "+" {
                index += 1
                return try unary()
            }
            return try atom()
        }

        private mutating func atom() throws -> Double {
            skipSpaces()
            guard let c = peek() else { throw ParseError.invalid }
            if c == "(" {
                index += 1
                let value = try expression()
                skipSpaces()
                guard peek() == ")" else { throw ParseError.invalid }
                index += 1
                return value
            }
            var literal = String()
            while let c = peek(), c.isNumber || c == "." {
                literal.append(c)
                index += 1
            }
            guard let value = Double(literal) else { throw ParseError.invalid }
            return value
        }

        private mutating func skipSpaces() {
            while let c = peek(), c == " " { index += 1 }
        }

        private func peek() -> Character? {
            index < chars.count ? chars[index] : nil
        }
    }

    // MARK: - 格式化

    /// 按货币习惯显示：日元等不带小数，其余两位；小于 1 的数保留足够的有效数字
    static func format(_ v: Double, code: String) -> String {
        let a = abs(v)
        if a != 0 && a < 1 {
            let dec = min(8, max(2, Int(ceil(-log10(a))) + 3))
            return trimZeros(fixed(v, decimals: dec), keep: 2)
        }
        return fixed(v, decimals: CurrencyCatalog.decimals(code))
    }

    /// 表达式求值结果尽量保留用户输入的精度（#,0.######）
    static func formatExact(_ v: Double) -> String {
        let rounded = (v * 1_000_000).rounded() / 1_000_000
        if rounded == rounded.rounded() && abs(rounded) < 1e15 {
            return fixed(rounded, decimals: 0)
        }
        return trimZeros(fixed(rounded, decimals: 6), keep: 0)
    }

    /// 汇率保留 4 位有效数字左右
    static func formatRate(_ v: Double) -> String {
        let a = abs(v)
        if a == 0 { return "0" }
        let dec = a >= 100 ? 2 : min(8, max(4, Int(ceil(-log10(a))) + 3))
        return trimZeros(fixed(v, decimals: dec), keep: 2)
    }

    /// 固定小数位 + 千分位
    private static func fixed(_ v: Double, decimals: Int) -> String {
        let raw = String(format: "%.\(decimals)f", v)
        let negative = raw.hasPrefix("-")
        let body = negative ? String(raw.dropFirst()) : raw
        let parts = body.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let integer = grouped(String(parts[0]))
        let fraction = parts.count > 1 ? "." + String(parts[1]) : ""
        return (negative ? "-" : "") + integer + fraction
    }

    private static func grouped(_ integer: String) -> String {
        guard integer.count > 3 else { return integer }
        var chars = Array(integer)
        var result = ""
        var count = 0
        while let last = chars.popLast() {
            if count > 0 && count % 3 == 0 { result = "," + result }
            result = String(last) + result
            count += 1
        }
        return result
    }

    /// 去掉多余的尾零，但至少保留 keep 位小数
    private static func trimZeros(_ s: String, keep: Int) -> String {
        guard let dot = s.firstIndex(of: ".") else { return s }
        let integerPart = String(s[s.startIndex..<dot])
        var fraction = String(s[s.index(after: dot)...])
        while fraction.count > keep && fraction.hasSuffix("0") {
            fraction.removeLast()
        }
        return fraction.isEmpty ? integerPart : integerPart + "." + fraction
    }
}
