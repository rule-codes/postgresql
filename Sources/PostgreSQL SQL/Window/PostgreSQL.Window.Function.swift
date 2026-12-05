public import ISO_9075_Foundation
public import SQL

extension PostgreSQL.Window {
    public struct Function<QueryValue> {
        let call: ISO.`9075`.Fragment
        let window: ISO.`9075`.Fragment

        init(_ name: String, _ arguments: [ISO.`9075`.Fragment] = []) {
            self.init(call: "\(raw: name)(\(arguments.joined(separator: ", ")))", window: "()")
        }

        init(call: ISO.`9075`.Fragment, window: ISO.`9075`.Fragment) {
            self.call = call
            self.window = window
        }

        public init(aggregate: some SQL.Query.Expression<QueryValue>) {
            self.init(call: aggregate.queryFragment, window: "()")
        }
    }
}

extension PostgreSQL.Window.Function: Sendable {}

extension PostgreSQL.Window.Function: SQL.Query.Expression {
    public var queryFragment: ISO.`9075`.Fragment {
        "\(call) OVER \(window)"
    }
}

extension PostgreSQL.Window.Function {
    public func over() -> Self {
        Self(call: call, window: "()")
    }

    public func over(_ specify: (PostgreSQL.Window.Specification) -> PostgreSQL.Window.Specification) -> Self {
        Self(call: call, window: "(\(specify(PostgreSQL.Window.Specification()).queryFragment))")
    }

    public func over(_ name: String) -> Self {
        Self(call: call, window: "\(quote: name)")
    }
}

extension SQL.Select {
    public func window(
        _ name: String,
        _ specify: (PostgreSQL.Window.Specification) -> PostgreSQL.Window.Specification
    ) -> Self {
        window(name, as: specify(PostgreSQL.Window.Specification()).queryFragment)
    }
}
