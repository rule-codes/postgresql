internal import ISO_9075_Foundation

extension PostgreSQL.JSON {
    /// The operator class of a GIN index over a JSONB column: `jsonb_ops` or `jsonb_path_ops`.
    public enum Operators: String, Sendable, Hashable, CaseIterable {
        case jsonb = "jsonb_ops"
        case path = "jsonb_path_ops"
    }
}

extension PostgreSQL.JSON.Operators {
    var suffix: ISO.`9075`.Fragment {
        switch self {
        case .jsonb: ""
        case .path: " \(raw: rawValue)"
        }
    }
}
