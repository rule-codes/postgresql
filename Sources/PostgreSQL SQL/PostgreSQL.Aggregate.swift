public import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public struct Aggregate<QueryValue> {
        let name: String
        let quantifier: PostgreSQL.Quantifier
        let arguments: [ISO.`9075`.Fragment]
        let order: ISO.`9075`.Fragment?
        let group: ISO.`9075`.Fragment?
        let filter: ISO.`9075`.Fragment?

        init(
            _ name: String,
            _ quantifier: PostgreSQL.Quantifier,
            _ arguments: [ISO.`9075`.Fragment],
            order: ISO.`9075`.Fragment? = nil,
            within group: ISO.`9075`.Fragment? = nil,
            filter: ISO.`9075`.Fragment? = nil
        ) {
            self.name = name
            self.quantifier = quantifier
            self.arguments = arguments
            self.order = order
            self.group = group
            self.filter = filter
        }
    }
}

extension PostgreSQL.Aggregate {
    init(
        _ name: String,
        _ arguments: [ISO.`9075`.Fragment],
        order: ISO.`9075`.Fragment? = nil,
        within group: ISO.`9075`.Fragment? = nil,
        filter: ISO.`9075`.Fragment? = nil
    ) {
        self.init(name, .all, arguments, order: order, within: group, filter: filter)
    }
}

extension PostgreSQL.Aggregate: Sendable {}

extension PostgreSQL.Aggregate: SQL.Query.Expression {
    public var queryFragment: ISO.`9075`.Fragment {
        let quantifier: ISO.`9075`.Fragment =
            switch self.quantifier {
            case .all: ""
            case .distinct: "DISTINCT "
            }
        let order: ISO.`9075`.Fragment = self.order.map { " ORDER BY \($0)" } ?? ""
        let group: ISO.`9075`.Fragment = self.group.map { " WITHIN GROUP (ORDER BY \($0))" } ?? ""
        let filter: ISO.`9075`.Fragment = self.filter.map { " FILTER (WHERE \($0))" } ?? ""
        return "\(raw: name)(\(quantifier)\(arguments.joined(separator: ", "))\(order))\(group)\(filter)"
    }
}

extension PostgreSQL.Aggregate {
    public func over() -> PostgreSQL.Window.Function<QueryValue> {
        PostgreSQL.Window.Function(aggregate: self)
    }

    public func over(
        _ specify: (PostgreSQL.Window.Specification) -> PostgreSQL.Window.Specification
    ) -> PostgreSQL.Window.Function<QueryValue> {
        PostgreSQL.Window.Function(aggregate: self).over(specify)
    }
}
