extension PostgreSQL.Math {
    /// The unit a trigonometric function takes or gives its angle in.
    public enum Angle: Sendable, Hashable, CaseIterable {
        case radians
        case degrees
    }
}

extension PostgreSQL.Math.Angle {
    var suffix: String {
        switch self {
        case .radians: ""
        case .degrees: "d"
        }
    }
}
