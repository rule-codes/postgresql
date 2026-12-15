extension PostgreSQL.Wire.Field {
    public enum Internal {}
}

extension PostgreSQL.Wire.Field.Internal {
    public static let position = PostgreSQL.Wire.Field(0x70)
    public static let query = PostgreSQL.Wire.Field(0x71)
}
