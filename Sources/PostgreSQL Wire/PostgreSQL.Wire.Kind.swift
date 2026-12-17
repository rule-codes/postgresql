extension PostgreSQL.Wire {
    public struct Kind: Sendable, Hashable {
        public let oid: UInt32

        public init(_ oid: UInt32) {
            self.oid = oid
        }
    }
}

extension PostgreSQL.Wire.Kind {
    public static let unspecified = Self(0)
    public static let bool = Self(16)
    public static let bytea = Self(17)
    public static let char = Self(18)
    public static let name = Self(19)
    public static let int8 = Self(20)
    public static let int2 = Self(21)
    public static let int4 = Self(23)
    public static let text = Self(25)
    public static let oid = Self(26)
    public static let json = Self(114)
    public static let float4 = Self(700)
    public static let float8 = Self(701)
    public static let unknown = Self(705)
    public static let bpchar = Self(1042)
    public static let varchar = Self(1043)
    public static let date = Self(1082)
    public static let time = Self(1083)
    public static let timestamp = Self(1114)
    public static let timestamptz = Self(1184)
    public static let interval = Self(1186)
    public static let numeric = Self(1700)
    public static let uuid = Self(2950)
    public static let jsonb = Self(3802)
    public static let tsvector = Self(3614)
    public static let tsquery = Self(3615)
}
