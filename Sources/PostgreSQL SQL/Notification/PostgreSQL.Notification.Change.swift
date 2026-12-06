internal import IETF_RFC_8259
internal import ISO_9075_Foundation
internal import SQL

extension PostgreSQL.Notification {
    public struct Change<Row> {
        public let operation: Operation
        public let new: Row?
        public let old: Row?

        public init(operation: Operation, new: Row?, old: Row?) {
            self.operation = operation
            self.new = new
            self.old = old
        }
    }
}

extension PostgreSQL.Notification.Change: Encodable where Row: Encodable {}

extension PostgreSQL.Notification.Change: Decodable where Row: Decodable {}

extension PostgreSQL.Notification.Change: Equatable where Row: Equatable {}

extension PostgreSQL.Notification.Change: Hashable where Row: Hashable {}

extension PostgreSQL.Notification.Change: Sendable where Row: Sendable {}

extension PostgreSQL.Notification.Change where Row: SQL.Table, Row.QueryOutput == Row {
    init(json text: String) throws(SQL.Query.Decoding.Error) {
        let object = try PostgreSQL.JSON.object(text)
        guard let operation = object["operation"]?.string.flatMap(PostgreSQL.Notification.Operation.init(rawValue:)) else {
            throw .dataCorrupted("\(text) names no operation")
        }
        func row(_ key: String) throws(SQL.Query.Decoding.Error) -> Row? {
            guard let fields = object[key]?.object else { return nil }
            var decoder = PostgreSQL.JSON.Row(fields, as: Row.self)
            return try Row(decoder: &decoder)
        }
        self.init(operation: operation, new: try row("new"), old: try row("old"))
    }

    static func json(_ row: Row?) -> ISO.`9075`.Fragment {
        row.map { "(SELECT row_to_json(\(quote: "row")) FROM (\($0.query)) AS \(quote: "row"))" } ?? "NULL"
    }
}
