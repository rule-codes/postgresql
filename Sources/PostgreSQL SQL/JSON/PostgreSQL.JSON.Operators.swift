internal import ISO_9075_2

extension PostgreSQL.JSON {
    public enum Operators: String, Sendable, Hashable, CaseIterable {
        case jsonb = "jsonb_ops"
        case path = "jsonb_path_ops"
    }
}

extension PostgreSQL.JSON.Operators {
    var suffix: ISO.`9075`.`2`.Fragment {
        switch self {
        case .jsonb: ""
        case .path: " \(raw: rawValue)"
        }
    }
}
