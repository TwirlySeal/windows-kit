enum VersionParserError: Error {
    case numberOverflow
    case missingDigits
    case emptyReleaseLabels
    case leadingZeroInReleaseLabel
    case emptyMetadata
    case invalidCharacter
    case invalidTail
}

extension NuGetVersion {
    init(parsing string: String) throws {
        self = try VersionParser(parsing: string).parse()
    }
}

struct VersionParser {
    private enum Symbols {
        static let dot = UInt8(ascii: ".")
        static let hyphen = UInt8(ascii: "-")
        static let plus = UInt8(ascii: "+")
        
        static let zero = UInt8(ascii: "0")
        static let nine = UInt8(ascii: "9")
        
        static let lowercaseA = UInt8(ascii: "a")
        static let lowercaseZ = UInt8(ascii: "z")
        static let uppercaseA = UInt8(ascii: "A")
        static let uppercaseZ = UInt8(ascii: "Z")
    }
    
    let rawValue: String
    private let utf8: String.UTF8View
    private var index: String.UTF8View.Index
    
    init(parsing string: String) {
        rawValue = string
        utf8 = string.utf8
        index = utf8.startIndex
    }
    
    consuming func parse() throws -> NuGetVersion {
        let major = try parseNumber()
        var minor = 0
        var patch = 0
        var revision = 0
        
        versionComponents: do {
            guard consume(Symbols.dot) else {
                break versionComponents
            }
            minor = try parseNumber()
                
            guard consume(Symbols.dot) else {
                break versionComponents
            }
            patch = try parseNumber()
                
            guard consume(Symbols.dot) else {
                break versionComponents
            }
            revision = try parseNumber()
        }
        
        var releaseLabels: [String] = []
        if consume(Symbols.hyphen) {
            releaseLabels = try parseReleaseLabels()
        }
        
        var metadata: String? = nil
        if consume(Symbols.plus) {
            metadata = try parseMetadata()
        }
        
        guard index == utf8.endIndex else {
            throw VersionParserError.invalidTail
        }
        
        return NuGetVersion(
            major: major,
            minor: minor,
            patch: patch,
            revision: revision,
            releaseLabels: releaseLabels,
            metadata: metadata,
            rawValue: rawValue
        )
    }
    
    /// - Returns: `true` for success, `false` for failure
    private mutating func consume(_ expected: UInt8) -> Bool {
        guard index < utf8.endIndex, utf8[index] == expected else {
            return false
        }
        utf8.formIndex(after: &index)
        return true
    }
    
    private mutating func parseNumber() throws -> Int {
        var value = 0
        var hasDigits = false
        
        while index < utf8.endIndex {
            let byte = utf8[index]
            
            // The codes for the ASCII digit characters increment with no gaps
            guard byte >= Symbols.zero, byte <= Symbols.nine else {
                break
            }
            
            // Subtracting the code for zero shifts the range down to [0..9]
            let digit = Int(byte - Symbols.zero)
            // Multiply by 10 to make space for the next digit
            let (shifted, overflow1) = value.multipliedReportingOverflow(by: 10)
            let (next, overflow2) = shifted.addingReportingOverflow(digit)
            
            guard !overflow1, !overflow2 else {
                throw VersionParserError.numberOverflow
            }
            
            value = next
            hasDigits = true
            utf8.formIndex(after: &index)
        }
        guard hasDigits else {
            throw VersionParserError.missingDigits
        }
        return value
    }
    
    private mutating func parseReleaseLabels() throws -> [String] {
        var labels: [String] = []
        var segmentStart = index
        var isAllDigits = true
        
        func addLabel() throws {
            guard segmentStart < index else {
                throw VersionParserError.emptyReleaseLabels
            }
            // If every byte in the segment was a digit, a leading '0' is only
            // valid if the segment is a single character ("0")
            if isAllDigits && utf8[segmentStart] == Symbols.zero && utf8.index(after: segmentStart) < index {
                throw VersionParserError.leadingZeroInReleaseLabel
            }
            
            // Alignment on ASCII delimiters means the index range is
            // guaranteed to fall on scalar boundaries
            let slice = String(rawValue[segmentStart..<index])
            labels.append(slice)
        }
        
        while index < utf8.endIndex {
            let byte = utf8[index]
            
            if byte == Symbols.plus {
                break
            }
            
            if byte == Symbols.dot {
                try addLabel()
                // Next segment
                utf8.formIndex(after: &index)
                segmentStart = index
                isAllDigits = true
                continue
            }
            
            guard Self.isLetterDigitOrDash(byte) else {
                throw VersionParserError.invalidCharacter
            }
            utf8.formIndex(after: &index)
        }
        try addLabel()
        
        return labels
    }
    
    private mutating func parseMetadata() throws -> String {
        let metadataStart = index
        var segmentStart = index
        
        while index < utf8.endIndex {
            let byte = utf8[index]
            
            if byte == Symbols.dot {
                guard segmentStart < index else {
                    throw VersionParserError.emptyMetadata
                }
                // Next segment
                utf8.formIndex(after: &index)
                segmentStart = index
                continue
            }
            
            guard Self.isLetterDigitOrDash(byte) else {
                throw VersionParserError.invalidCharacter
            }
            utf8.formIndex(after: &index)
        }
        
        guard segmentStart < index else {
            throw VersionParserError.emptyMetadata
        }
        
        // Every byte was validated as ASCII so the index range is guaranteed to
        // fall on scalar boundaries
        return String(rawValue[metadataStart..<index])
    }
    
    private static func isLetterDigitOrDash(_ byte: UInt8) -> Bool {
        // [0-9A-Za-z-]
        let isDigit = (byte >= Symbols.zero && byte <= Symbols.nine)
        let isUppercaseLetter = (byte >= Symbols.uppercaseA && byte <= Symbols.uppercaseZ)
        let isLowercaseLetter = (byte >= Symbols.lowercaseA && byte <= Symbols.lowercaseZ)
        
        return isDigit || isUppercaseLetter || isLowercaseLetter || byte == Symbols.hyphen
    }
}
