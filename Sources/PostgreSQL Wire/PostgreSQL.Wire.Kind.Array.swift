extension PostgreSQL.Wire.Kind {
    public enum Array {}
}

extension PostgreSQL.Wire.Kind.Array {
    public static let bool = PostgreSQL.Wire.Kind(1000)
    public static let bytea = PostgreSQL.Wire.Kind(1001)
    public static let name = PostgreSQL.Wire.Kind(1003)
    public static let int2 = PostgreSQL.Wire.Kind(1005)
    public static let int4 = PostgreSQL.Wire.Kind(1007)
    public static let text = PostgreSQL.Wire.Kind(1009)
    public static let bpchar = PostgreSQL.Wire.Kind(1014)
    public static let varchar = PostgreSQL.Wire.Kind(1015)
    public static let int8 = PostgreSQL.Wire.Kind(1016)
    public static let float4 = PostgreSQL.Wire.Kind(1021)
    public static let float8 = PostgreSQL.Wire.Kind(1022)
    public static let timestamp = PostgreSQL.Wire.Kind(1115)
    public static let date = PostgreSQL.Wire.Kind(1182)
    public static let timestamptz = PostgreSQL.Wire.Kind(1185)
    public static let uuid = PostgreSQL.Wire.Kind(2951)
    public static let oid = PostgreSQL.Wire.Kind(1028)
    public static let numeric = PostgreSQL.Wire.Kind(1231)
    public static let json = PostgreSQL.Wire.Kind(199)
    public static let jsonb = PostgreSQL.Wire.Kind(3807)
    public static let tsvector = PostgreSQL.Wire.Kind(3643)
    public static let tsquery = PostgreSQL.Wire.Kind(3645)

    public static func of(_ element: PostgreSQL.Wire.Kind) -> PostgreSQL.Wire.Kind? {
        elements.first { $0.element == element }?.array
    }

    public static func element(of array: PostgreSQL.Wire.Kind) -> PostgreSQL.Wire.Kind? {
        elements.first { $0.array == array }?.element
    }

    private static let elements: [(array: PostgreSQL.Wire.Kind, element: PostgreSQL.Wire.Kind)] = [
        (bool, .bool), (bytea, .bytea), (name, .name), (int2, .int2), (int4, .int4), (text, .text),
        (bpchar, .bpchar), (varchar, .varchar), (int8, .int8), (float4, .float4), (float8, .float8),
        (timestamp, .timestamp), (date, .date), (timestamptz, .timestamptz), (uuid, .uuid), (oid, .oid),
        (numeric, .numeric), (json, .json), (jsonb, .jsonb), (tsvector, .tsvector), (tsquery, .tsquery),
    ]
}
