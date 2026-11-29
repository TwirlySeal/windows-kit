enum VersionRangeError: Error {
    case unsupportedRangeSyntax
}

enum VersionRange {
    case minVersion
    case exactVersion
    
    static func parse(_ string: String) throws -> (version: NuGetVersion, kind: Self) {
        let utf8 = string.utf8
        
        let firstByte = utf8.first
        let lastByte = utf8.last
        
        if firstByte == UInt8(ascii: "(") || lastByte == UInt8(ascii: ")") ||
            utf8.contains(UInt8(ascii: ",")) ||
            utf8.contains(UInt8(ascii: "*")) {
            throw VersionRangeError.unsupportedRangeSyntax
        }
        
        if firstByte == UInt8(ascii: "[") && lastByte == UInt8(ascii: "]") {
            let innerStart = utf8.index(after: utf8.startIndex)
            let innerEnd = utf8.index(before: utf8.endIndex)
            let innerString = String(string[innerStart..<innerEnd])
            
            let version = try NuGetVersion(parsing: innerString)
            return (version, .exactVersion)
        } else {
            let version = try NuGetVersion(parsing: string)
            return (version, .minVersion)
        }
    }
}
