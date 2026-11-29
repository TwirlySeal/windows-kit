// https://learn.microsoft.com/en-us/nuget/concepts/package-versioning

#if canImport(FoundationEssentials)
import FoundationInternationalization
#else
import Foundation
#endif

struct NuGetVersion: Equatable, Comparable, Hashable {
    let major: Int
    let minor: Int
    let patch: Int
    let revision: Int
    
    /// Case-insensitive
    let releaseLabels: [String]
    
    /// Ignored for comparisons
    let metadata: String?
    
    let rawValue: String
    
    var isPrerelease: Bool {
        !releaseLabels.isEmpty
    }
    
    // Release labels are assumed to be valid (no leading zeroes) for protocol
    // conformances, which is guaranteed when constructed using the parser
    
    // MARK: - Equatable
    
    static func == (lhs: NuGetVersion, rhs: NuGetVersion) -> Bool {
        guard lhs.major == rhs.major,
              lhs.minor == rhs.minor,
              lhs.patch == rhs.patch,
              lhs.revision == rhs.revision else {
            return false
        }
        
        guard lhs.releaseLabels.count == rhs.releaseLabels.count else {
            return false
        }
        
        for (leftLabel, rightLabel) in zip(lhs.releaseLabels, rhs.releaseLabels) {
            guard leftLabel.compare(rightLabel, options: [.caseInsensitive, .literal]) == .orderedSame else {
                return false
            }
        }
        
        return true
    }
    
    // MARK: - Comparable
    
    static func < (lhs: NuGetVersion, rhs: NuGetVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        if lhs.revision != rhs.revision { return lhs.revision < rhs.revision }
        
        // A version with prerelease labels is ordered before the same version without them
        // 1.0.0-alpha < 1.0.0
        if lhs.isPrerelease != rhs.isPrerelease {
            return lhs.isPrerelease
        }
        
        guard lhs.isPrerelease && rhs.isPrerelease else {
            // The versions are equal
            return false
        }
        
        // If one array is a prefix of the other, the shorter one is ordered first
        // 1.0.0-alpha < 1.0.0-alpha.1
        for (leftLabel, rightLabel) in zip(lhs.releaseLabels, rhs.releaseLabels) {
            let leftNumber = Int(leftLabel)
            let rightNumber = Int(rightLabel)
            
            // If both are numeric, compare them as numbers
            if let leftNumber, let rightNumber {
                guard leftNumber == rightNumber else {
                    return leftNumber < rightNumber
                }
                continue
            }
            
            // Numeric labels are ordered before alpha labels
            if leftNumber != nil && rightNumber == nil {
                return true
            }
            
            if leftNumber == nil && rightNumber != nil {
                return false
            }
            
            // Neither are numeric, compare them as strings
            let result = leftLabel.compare(rightLabel, options: [.caseInsensitive, .literal])
            guard result == .orderedSame else {
                return result == .orderedAscending
            }
        }
        
        return lhs.releaseLabels.count < rhs.releaseLabels.count
    }
    
    // MARK: - Hashable
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(major)
        hasher.combine(minor)
        hasher.combine(patch)
        hasher.combine(revision)
        
        // Hashing release labels is case-insensitive, like equality and comparisons
        for label in releaseLabels {
            hasher.combine(label.lowercased(with: invariantLocale))
        }
    }
}
