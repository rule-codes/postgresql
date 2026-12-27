internal import ISO_9075_2
public import SQL

extension PostgreSQL.Trigger {
    public struct Event {
        let keyword: String
        let columns: [String]

        private init(_ keyword: String, columns: [String] = []) {
            self.keyword = keyword
            self.columns = columns
        }
    }
}

extension PostgreSQL.Trigger.Event: Sendable {}

extension PostgreSQL.Trigger.Event: Hashable {}

extension PostgreSQL.Trigger.Event {
    var fragment: ISO.`9075`.`2`.Fragment {
        columns.isEmpty
            ? "\(raw: keyword)"
            : "\(raw: keyword) OF \(columns.map { column -> ISO.`9075`.`2`.Fragment in "\(quote: column)" }.joined(separator: ", "))"
    }
}

extension PostgreSQL.Trigger.Event {
    public static var insert: Self { Self("INSERT") }

    public static var update: Self { Self("UPDATE") }

    public static var delete: Self { Self("DELETE") }

    public static var truncate: Self { Self("TRUNCATE") }

    public static func update<First: SQL.Query.Representable & SQL.Query.Bindable, each Value: SQL.Query.Representable & SQL.Query.Bindable>(
        of first: KeyPath<On.Definition, SQL.Columns.Stored<On, First>>,
        _ others: repeat KeyPath<On.Definition, SQL.Columns.Stored<On, each Value>>
    ) -> Self {
        var names = [On.columns[keyPath: first].name]
        for column in repeat each others {
            names.append(On.columns[keyPath: column].name)
        }
        return Self("UPDATE", columns: names)
    }
}
