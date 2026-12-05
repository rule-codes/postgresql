public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    /// What the server refuses at authorization or in a name.
    public struct Invalid: Sendable {}
}

extension PostgreSQL.Error.Code.Invalid {
    /// `invalid_password`.
    public var password: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "28P01") }

    /// `invalid_authorization_specification`.
    public var authorization: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "28000") }

    /// `invalid_catalog_name`: the database does not exist.
    public var catalog: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "3D000") }
}
