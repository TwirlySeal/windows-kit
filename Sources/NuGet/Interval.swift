enum Bound<Value: Comparable>: Equatable {
    case unbounded
    case inclusive(Value) // Closed: [ or ]
    case exclusive(Value) // Open: ( or )
}

struct Interval<Value: Comparable>: Equatable {
    let lower: Bound<Value>
    let upper: Bound<Value>
    
    init?(lower: Bound<Value>, upper: Bound<Value>) {
        guard Self.isValid(lower: lower, upper: upper) else {
            return nil
        }
        self.lower = lower
        self.upper = upper
    }
    
    /// Private unchecked initializer for proven-valid constructions
    private init(uncheckedLower lower: Bound<Value>, uncheckedUpper upper: Bound<Value>) {
        self.lower = lower
        self.upper = upper
    }
    
    func intersect(with other: Interval) -> Interval? {
        let newLower = Self.tighterLower(self.lower, other.lower)
        let newUpper = Self.tighterUpper(self.upper, other.upper)

        return Interval(lower: newLower, upper: newUpper)
    }
    
    func contains(_ value: Value) -> Bool {
        let passesLower: Bool = switch lower {
        case .unbounded: true
        case .inclusive(let min): value >= min
        case .exclusive(let min): value > min
        }

        let passesUpper: Bool = switch upper {
        case .unbounded: true
        case .inclusive(let max): value <= max
        case .exclusive(let max): value < max
        }

        return passesLower && passesUpper
    }
    
    /// - Returns: an interval with inclusive bounds for a single value
    static func point(_ value: Value) -> Interval {
        Interval(uncheckedLower: .inclusive(value), uncheckedUpper: .inclusive(value))
    }
    
    /// - Returns: an interval with an inclusive lower bound of `value` and an
    /// upper bound of `.unbounded`
    static func atLeast(_ value: Value) -> Interval {
        Interval(uncheckedLower: .inclusive(value), uncheckedUpper: .unbounded)
    }

    /// - Returns: the stricter (higher) lower bound
    private static func tighterLower(_ a: Bound<Value>, _ b: Bound<Value>) -> Bound<Value> {
        switch (a, b) {
        case (.unbounded, _): return b
        case (_, .unbounded): return a
        case let (.inclusive(v1), .inclusive(v2)):
            return v1 >= v2 ? a : b
        case let (.exclusive(v1), .exclusive(v2)):
            return v1 >= v2 ? a : b
        case let (.inclusive(v1), .exclusive(v2)):
            // At equal values, exclusive (v is stricter than inclusive [v
            return v1 > v2 ? a : b
        case let (.exclusive(v1), .inclusive(v2)):
            return v1 >= v2 ? a : b
        }
    }

    /// - Returns: the stricter (lower) upper bound
    private static func tighterUpper(_ a: Bound<Value>, _ b: Bound<Value>) -> Bound<Value> {
        switch (a, b) {
        case (.unbounded, _): return b
        case (_, .unbounded): return a
        case let (.inclusive(v1), .inclusive(v2)):
            return v1 <= v2 ? a : b
        case let (.exclusive(v1), .exclusive(v2)):
            return v1 <= v2 ? a : b
        case let (.inclusive(v1), .exclusive(v2)):
            // At equal values, exclusive v) is stricter than inclusive v]
            return v1 < v2 ? a : b
        case let (.exclusive(v1), .inclusive(v2)):
            return v1 <= v2 ? a : b
        }
    }

    /// Verifies that `lower <= upper` and handles boundary equality
    private static func isValid(lower: Bound<Value>, upper: Bound<Value>) -> Bool {
        switch (lower, upper) {
        case (.unbounded, _), (_, .unbounded):
            return true
        case let (.inclusive(l), .inclusive(u)):
            return l <= u
        case let (.inclusive(l), .exclusive(u)),
             let (.exclusive(l), .inclusive(u)),
             let (.exclusive(l), .exclusive(u)):
            return l < u
        }
    }
}
