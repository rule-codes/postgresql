public import Byte
public import SQL

extension SQL.Where {
    public func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        select { expression($0).arrayAgg() }
    }

    public func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (From.TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        select { expression($0).arrayAgg(filter: filter($0)) }
    }

    public func stddev<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev() }
    }

    public func stddev<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (From.TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev(filter: filter($0)) }
    }

    public func variance<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance() }
    }

    public func variance<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (From.TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance(filter: filter($0)) }
    }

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
