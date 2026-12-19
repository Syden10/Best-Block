import Foundation

/// Fast checks on one line of a filter list. Lists have hundreds of thousands of lines and are
/// read on every compile and every download, so these work on UTF-8 bytes and return slices of
/// the line instead of new strings: `trimmingCharacters(in:)` and `Character` checks made the
/// optimizer slower than the conversion itself.
extension Substring {
    /// The line without leading and trailing spaces or tabs (or any other whitespace).
    var trimmingLine: Substring {
        // Almost every line starts and ends with a visible ASCII character: nothing to look at.
        func mayBeSpace(_ byte: UInt8) -> Bool { byte == .space || byte == .tab || byte >= 0x80 }
        guard let first = utf8.first, let last = utf8.last, mayBeSpace(first) || mayBeSpace(last) else { return self }
        guard let start = firstIndex(where: { !$0.isWhitespace }),
              let end = lastIndex(where: { !$0.isWhitespace })
        else { return self[endIndex...] }
        return self[start...end]
    }

    /// Only ASCII letters, digits, `.`, `-` and `_`: the characters of a host name in a rule.
    var isDomainName: Bool { utf8.allSatisfy(\.isDomainByte) }

    /// The host name this slice starts with (see `isDomainName`), possibly empty.
    var leadingDomain: Substring {
        // The first other byte is ASCII or starts a multi-byte character, so it is a valid index.
        self[..<(utf8.firstIndex { !$0.isDomainByte } ?? endIndex)]
    }

    func hasByte(_ byte: UInt8) -> Bool { utf8.contains(byte) }

    /// `hasPrefix` and `hasSuffix` for ASCII text, comparing bytes: no Unicode rules to apply.
    func starts(withASCII prefix: StaticString) -> Bool {
        prefix.withUTF8Buffer { utf8.starts(with: $0) }
    }

    func ends(withASCII suffix: StaticString) -> Bool {
        suffix.withUTF8Buffer { suffix in
            utf8.count >= suffix.count && utf8.suffix(suffix.count).elementsEqual(suffix)
        }
    }

    /// The part after the first `.`, or an empty slice when there is none.
    var afterFirstDot: Substring {
        guard let dot = utf8.firstIndex(of: .dot) else { return self[endIndex...] }
        return self[utf8.index(after: dot)...]
    }
}

extension UInt8 {
    var isDomainByte: Bool {
        switch self {
        case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
             UInt8(ascii: "0")...UInt8(ascii: "9"), .dot, .hyphen, .underscore: true
        default: false
        }
    }

    static let space = UInt8(ascii: " ")
    static let tab = UInt8(ascii: "\t")
    static let dot = UInt8(ascii: ".")
    static let hyphen = UInt8(ascii: "-")
    static let underscore = UInt8(ascii: "_")
}
