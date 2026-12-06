public import PostgreSQL_SQL

extension PostgreSQL.Error {
    /// A SQLSTATE code (<https://www.postgresql.org/docs/current/errcodes-appendix.html>): five characters, of which
    /// the first two name the class.
    public struct Code: RawRepresentable, Hashable, Sendable, CustomStringConvertible {
        public let rawValue: String

        public init(rawValue: String) {
            self.rawValue = rawValue
        }
    }
}

extension PostgreSQL.Error.Code {
    /// The class: the code's first two characters, such as `23` for an integrity constraint violation.
    public var `class`: String { String(rawValue.prefix(2)) }

    public var description: String { rawValue }
}

extension PostgreSQL.Error.Code {
    public static let serializationFailure = Self(rawValue: "40001")
    public static let deadlockDetected = Self(rawValue: "40P01")

    /// `syntax_error`.
    public static let syntax = Self(rawValue: "42601")
    public static let queryCanceled = Self(rawValue: "57014")
    public static let cannotConnectNow = Self(rawValue: "57P03")
    public static let tooManyConnections = Self(rawValue: "53300")

    /// The integrity constraint violations of class 23: `.violation.unique` and the others.
    public static var violation: Violation { Violation() }

    /// The objects a statement names that do not exist: `.undefined.table`, `.undefined.column`.
    public static var undefined: Undefined { Undefined() }

    /// The objects a statement creates that exist already: `.duplicate.table`.
    public static var duplicate: Duplicate { Duplicate() }

    /// What the server refuses at authorization or in a name: `.invalid.password` and the others.
    public static var invalid: Invalid { Invalid() }

    /// Why the server ends a connection: `.shutdown.admin`, `.shutdown.crash`.
    public static var shutdown: Shutdown { Shutdown() }
}
