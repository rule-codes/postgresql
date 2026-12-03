public import Byte
internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression {
    public func jsonAgg(
        distinct isDistinct: Bool = false,
        order: (some SQL.QueryExpression)? = Bool?.none,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<[Byte]?> {
        PostgreSQL.Aggregate<[Byte]?>(
            "json_agg",
            distinct: isDistinct,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func jsonbAgg(
        distinct isDistinct: Bool = false,
        order: (some SQL.QueryExpression)? = Bool?.none,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<[Byte]?> {
        PostgreSQL.Aggregate<[Byte]?>(
            "jsonb_agg",
            distinct: isDistinct,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }
}

extension SQL.Table {
    public static func jsonbAgg(
        of expression: (TableColumns) -> some SQL.QueryExpression
    ) -> SQL.Select<[Byte]?, Self, ()> {
        Self.all.asSelect().select { _ in expression(columns).jsonbAgg() }
    }

    public static func jsonbAgg<Expression: SQL.QueryExpression, Filter: SQL.QueryExpression<Bool>>(
        of expression: (TableColumns) -> Expression,
        filter: (TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, Self, ()> {
        Self.all.asSelect().select { _ in expression(columns).jsonbAgg(filter: filter(columns)) }
    }
}

extension SQL.Where {
    public func jsonbAgg(
        of expression: (From.TableColumns) -> some SQL.QueryExpression
    ) -> SQL.Select<[Byte]?, From, ()> {
        asSelect().select { _ in expression(From.columns).jsonbAgg() }
    }

    public func jsonbAgg<Expression: SQL.QueryExpression, Filter: SQL.QueryExpression<Bool>>(
        of expression: (From.TableColumns) -> Expression,
        filter: (From.TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, From, ()> {
        asSelect().select { _ in expression(From.columns).jsonbAgg(filter: filter(From.columns)) }
    }
}
