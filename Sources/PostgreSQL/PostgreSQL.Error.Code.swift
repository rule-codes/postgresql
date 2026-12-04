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

extension PostgreSQL.Error.Code {
    @available(*, deprecated, renamed: "violation.unique")
    public static var uniqueViolation: Self { violation.unique }

    @available(*, deprecated, renamed: "violation.foreignKey")
    public static var foreignKeyViolation: Self { violation.foreignKey }

    @available(*, deprecated, renamed: "violation.notNull")
    public static var notNullViolation: Self { violation.notNull }

    @available(*, deprecated, renamed: "violation.check")
    public static var checkViolation: Self { violation.check }

    @available(*, deprecated, renamed: "violation.exclusion")
    public static var exclusionViolation: Self { violation.exclusion }

    @available(*, deprecated, renamed: "syntax")
    public static var syntaxError: Self { syntax }

    @available(*, deprecated, renamed: "undefined.table")
    public static var undefinedTable: Self { undefined.table }

    @available(*, deprecated, renamed: "undefined.column")
    public static var undefinedColumn: Self { undefined.column }

    @available(*, deprecated, renamed: "duplicate.table")
    public static var duplicateTable: Self { duplicate.table }

    @available(*, deprecated, renamed: "invalid.password")
    public static var invalidPassword: Self { invalid.password }

    @available(*, deprecated, renamed: "invalid.authorization")
    public static var invalidAuthorization: Self { invalid.authorization }

    @available(*, deprecated, renamed: "invalid.catalog")
    public static var invalidCatalogName: Self { invalid.catalog }

    @available(*, deprecated, renamed: "shutdown.admin")
    public static var adminShutdown: Self { shutdown.admin }

    @available(*, deprecated, renamed: "shutdown.crash")
    public static var crashShutdown: Self { shutdown.crash }
}
