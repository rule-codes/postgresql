public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    /// Why the server ends a connection.
    public struct Shutdown: Sendable {}
}

extension PostgreSQL.Error.Code.Shutdown {
    /// `admin_shutdown`.
    public var admin: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "57P01") }

    /// `crash_shutdown`.
    public var crash: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "57P02") }
}
