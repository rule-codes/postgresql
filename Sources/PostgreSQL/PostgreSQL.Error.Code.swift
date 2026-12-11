public import PostgreSQL_SQL

extension PostgreSQL.Error {
    public struct Code: RawRepresentable, Hashable, Sendable, CustomStringConvertible {
        public let rawValue: String

        public init(rawValue: String) {
            self.rawValue = rawValue
        }
    }
}

extension PostgreSQL.Error.Code {
    public var `class`: String { String(rawValue.prefix(2)) }

    public var description: String { rawValue }
}

extension PostgreSQL.Error.Code {
    public static let serializationFailure = Self(rawValue: "40001")
    public static let deadlockDetected = Self(rawValue: "40P01")

    public static let syntax = Self(rawValue: "42601")
    public static let queryCanceled = Self(rawValue: "57014")
    public static let cannotConnectNow = Self(rawValue: "57P03")
    public static let tooManyConnections = Self(rawValue: "53300")

    public static var violation: Violation { Violation() }

    public static var undefined: Undefined { Undefined() }

    public static var duplicate: Duplicate { Duplicate() }

    public static var invalid: Invalid { Invalid() }

    public static var shutdown: Shutdown { Shutdown() }
}
