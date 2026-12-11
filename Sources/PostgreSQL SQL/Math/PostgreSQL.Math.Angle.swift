extension PostgreSQL.Math {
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
