public import Cardinal
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable {
    public func lag(
        offset: Cardinal = 1,
        default defaultValue: QueryValue? = nil
    ) -> PostgreSQL.Window.Function<QueryValue._Optionalized> {
        PostgreSQL.Window.Function("lag", shifted(by: offset, default: defaultValue))
    }

    public func lead(
        offset: Cardinal = 1,
        default defaultValue: QueryValue? = nil
    ) -> PostgreSQL.Window.Function<QueryValue._Optionalized> {
        PostgreSQL.Window.Function("lead", shifted(by: offset, default: defaultValue))
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's first_value.
    public func firstValue() -> PostgreSQL.Window.Function<QueryValue> {
        PostgreSQL.Window.Function("first_value", [queryFragment])
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's last_value.
    public func lastValue() -> PostgreSQL.Window.Function<QueryValue> {
        PostgreSQL.Window.Function("last_value", [queryFragment])
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's nth_value.
    public func nthValue(_ position: Cardinal) -> PostgreSQL.Window.Function<QueryValue._Optionalized> {
        precondition(position > 0, "nth_value position must be positive (1-indexed)")
        return PostgreSQL.Window.Function("nth_value", [queryFragment, "\(raw: position.description)"])
    }

    private func shifted(by offset: Cardinal, default defaultValue: QueryValue?) -> [ISO.`9075`.Fragment] {
        [queryFragment, "\(raw: offset.description)"] + (defaultValue.map { [$0.queryFragment] } ?? [])
    }
}
