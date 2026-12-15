extension PostgreSQL.Wire {
    public struct Version: Sendable, Hashable {
        public let major: Int16
        public let minor: Int16

        public init(major: Int16, minor: Int16) {
            self.major = major
            self.minor = minor
        }
    }
}

extension PostgreSQL.Wire.Version {
    public init(code: Int32) {
        self.init(major: Int16(truncatingIfNeeded: code >> 16), minor: Int16(truncatingIfNeeded: code))
    }

    public var code: Int32 { Int32(major) << 16 | Int32(UInt16(bitPattern: minor)) }

    public static let three = Self(major: 3, minor: 0)

    public static let keys: ClosedRange<Int> = 4...256
}
