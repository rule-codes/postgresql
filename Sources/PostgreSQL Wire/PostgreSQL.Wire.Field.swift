extension PostgreSQL.Wire {
    public struct Field: Sendable, Hashable {
        public let code: UInt8

        public init(_ code: UInt8) {
            self.code = code
        }
    }
}

extension PostgreSQL.Wire.Field {
    public static let severity = Self(0x53)
    public static let level = Self(0x56)
    public static let code = Self(0x43)
    public static let message = Self(0x4D)
    public static let detail = Self(0x44)
    public static let hint = Self(0x48)
    public static let position = Self(0x50)
    public static let context = Self(0x57)
    public static let schema = Self(0x73)
    public static let table = Self(0x74)
    public static let column = Self(0x63)
    public static let dataType = Self(0x64)
    public static let constraint = Self(0x6E)
    public static let file = Self(0x46)
    public static let line = Self(0x4C)
    public static let routine = Self(0x52)
}
