enum VersionRangeError: Error {
    case empty
    case missingClosingBracket
    case exclusiveSingleBound
    case tooManyBounds
    case noBounds
    case inclusiveUnboundedEnd
    case invalidInterval
}

func parseVersionRange(_ input: String) throws -> Interval<NuGetVersion> {
    let str = input.trimmingCharacters(in: .whitespacesAndNewlines)
    
    guard !str.isEmpty else {
        throw VersionRangeError.empty
    }
    
    let isMinInclusive: Bool
    switch str.first {
    case "[":
        isMinInclusive = true
    case "(":
        isMinInclusive = false
    default:
        // Minimum inclusive when no brackets
        let version = try NuGetVersion(parsing: str)
        return Interval.atLeast(version)
    }
    
    let isMaxInclusive: Bool
    switch str.last {
    case "]":
        isMaxInclusive = true
    case ")":
        isMaxInclusive = false
    default:
        // Bracketed range must have both opening and closing brackets
        throw VersionRangeError.missingClosingBracket
    }
    
    // Trim brackets
    let inner = str.dropFirst().dropLast()
    
    // Keep empty subsequences so "[1.0.0, )" splits into ["1.0.0", " "]
    let parts = inner
        .split(separator: ",", omittingEmptySubsequences: false)
        .map { $0.trimmingCharacters(in: .whitespaces) }
    
    switch parts.count {
    case 1:
        // [1.0.0] is allowed,
        // (1.0.0] and "[1.0.0),(1.0.0)" are invalid.
        guard isMinInclusive && isMaxInclusive else {
            throw VersionRangeError.exclusiveSingleBound
        }
        let version = try NuGetVersion(parsing: parts[0])
        return Interval.point(version)
        
    case 2:
        // Two parts separated by a comma: e.g. "[1.0, 2.0)", "[1.0, )", "(, 2.0]"
        let minStr = parts[0], maxStr = parts[1]
        if minStr.isEmpty && maxStr.isEmpty {
            throw VersionRangeError.noBounds
        }
        
        let lower = try parseBound(minStr, isInclusive: isMinInclusive)
        let upper = try parseBound(maxStr, isInclusive: isMaxInclusive)
        
        guard let interval = Interval(lower: lower, upper: upper) else {
            throw VersionRangeError.invalidInterval
        }
        return interval
        
    default:
        throw VersionRangeError.tooManyBounds
    }
}

private func parseBound(_ text: String, isInclusive: Bool) throws -> Bound<NuGetVersion> {
    if text.isEmpty {
        // Unbounded ends must use '('
        // "[, 2.0]" is invalid
        guard !isInclusive else {
            throw VersionRangeError.inclusiveUnboundedEnd
        }
        return .unbounded
    }
    
    let version = try NuGetVersion(parsing: text)
    return isInclusive ? .inclusive(version) : .exclusive(version)
}
