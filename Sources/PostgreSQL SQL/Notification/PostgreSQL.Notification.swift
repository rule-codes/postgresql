internal import ISO_9075
public import SQL

extension PostgreSQL {
    public enum Notification {}
}

extension PostgreSQL.Notification {
    /// Stops listening on every channel: `UNLISTEN *`.
    public static func unlisten() -> SQL.Expression<()> {
        SQL.Expression("UNLISTEN *")
    }
}
