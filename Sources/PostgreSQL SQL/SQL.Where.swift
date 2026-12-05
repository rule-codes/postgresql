public import Byte
public import SQL

extension SQL.Where {
    public func array<Value: SQL.Query.Bindable & SQL.Query.Decodable>(
        of expression: (From.TableColumns) -> some SQL.Query.Expression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        select { expression($0).array() }
    }

    @available(*, deprecated, renamed: "array(of:)")
    public func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        array(of: expression)
    }

    public func array<Value: SQL.Query.Bindable & SQL.Query.Decodable>(
        of expression: (From.TableColumns) -> some SQL.Query.Expression<Value>,
        filter: (From.TableColumns) -> some SQL.Query.Expression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        select { expression($0).array(filter: filter($0)) }
    }

    @available(*, deprecated, renamed: "array(of:filter:)")
    public func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (From.TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        array(of: expression, filter: filter)
    }

    public func stddev<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.Query.Expression<Value>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev() }
    }

    public func stddev<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.Query.Expression<Value>,
        filter: (From.TableColumns) -> some SQL.Query.Expression<Bool>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev(filter: filter($0)) }
    }

    public func variance<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.Query.Expression<Value>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance() }
    }

    public func variance<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.Query.Expression<Value>,
        filter: (From.TableColumns) -> some SQL.Query.Expression<Bool>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance(filter: filter($0)) }
    }

    public func jsonb(
        of expression: (From.TableColumns) -> some SQL.Query.Expression
    ) -> SQL.Select<[Byte]?, From, ()> {
        select().select { _ in expression(From.columns).jsonb() }
    }

    @available(*, deprecated, renamed: "jsonb(of:)")
    public func jsonbAgg(
        of expression: (From.TableColumns) -> some SQL.QueryExpression
    ) -> SQL.Select<[Byte]?, From, ()> {
        jsonb(of: expression)
    }

    public func jsonb<Expression: SQL.Query.Expression, Filter: SQL.Query.Expression<Bool>>(
        of expression: (From.TableColumns) -> Expression,
        filter: (From.TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, From, ()> {
        select().select { _ in expression(From.columns).jsonb(filter: filter(From.columns)) }
    }

    @available(*, deprecated, renamed: "jsonb(of:filter:)")
    public func jsonbAgg<Expression: SQL.QueryExpression, Filter: SQL.QueryExpression<Bool>>(
        of expression: (From.TableColumns) -> Expression,
        filter: (From.TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, From, ()> {
        jsonb(of: expression, filter: filter)
    }
}
