#if PostgresNIO && !os(Windows)
    public import ISO_9075_Call_Level_Interface
    public import PostgreSQL
    public import SQL
    public import SQL_Migrations

    extension PostgreSQL {
        public struct Schemas: Sendable {
            public var members: [Member]

            public init(_ members: [Member]) {
                self.members = members
            }
        }
    }

    extension PostgreSQL.Schemas {
        public struct Member: Sendable {
            public var name: String
            public var migrator: SQL.Migrator<PostgreSQL.Database>

            public init(_ name: String, _ migrator: SQL.Migrator<PostgreSQL.Database>) {
                self.name = name
                self.migrator = migrator
            }
        }

        public enum Failure: Swift.Error, Equatable, Sendable {
            case path(found: String, wanted: [String])
            case shared(tables: [String])
            case database(ISO.`9075`.Error)
        }
    }

    extension PostgreSQL.Schemas {
        public var path: [String] { members.map(\.name) + ["public"] }

        public func install(
            on database: PostgreSQL.Database,
            attempts: Int = 5,
            clock: some Clock<Duration> = ContinuousClock()
        ) async throws(Failure) {
            let searched: [String]
            do throws(ISO.`9075`.Error) {
                searched = try await database.read { connection throws(ISO.`9075`.Error) in
                    try Self.texts("SHOW search_path", on: connection)
                }
            } catch {
                throw .database(error)
            }
            let names = searched.first.map { $0.split(separator: ",").map { String($0.filter { $0 != "\"" && $0 != " " }) } } ?? []
            guard names == path else { throw .path(found: searched.first ?? "", wanted: path) }
            var attempt = 1
            while true {
                do throws(ISO.`9075`.Failure<Failure>) {
                    try await database.write { (connection: borrowing PostgreSQL.Connection) throws(Failure) in
                        let twice: [String]
                        do throws(ISO.`9075`.Error) {
                            twice = try install(in: connection)
                        } catch {
                            throw .database(error)
                        }
                        guard twice.isEmpty else { throw .shared(tables: twice) }
                    }
                    return
                } catch {
                    switch error {
                    case .database(let error), .body(.database(let error)):
                        guard error.state?.class == "40", attempt < attempts else { throw .database(error) }
                        attempt += 1
                        try? await clock.sleep(for: .seconds(1))

                    case .body(let failure): throw failure
                    }
                }
            }
        }

        func install(in connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> [String] {
            for member in members {
                _ = try connection.execute("CREATE SCHEMA IF NOT EXISTS \(quote: member.name)")
                _ = try connection.execute("SET LOCAL search_path TO \(quote: member.name)")
                try member.migrator.migrate(in: connection)
            }
            var twice: [String] = []
            var seen: Set<String> = []
            for member in members {
                let tables = try Self.texts(
                    "SELECT table_name FROM information_schema.tables WHERE table_schema = \(.text(member.name)) ORDER BY table_name",
                    on: connection
                )
                for table in tables where table != member.migrator.table.name && !seen.insert(table).inserted {
                    twice.append(table)
                }
            }
            return twice.sorted()
        }

        static func texts(_ statement: ISO.`9075`.Fragment, on connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> [String] {
            try connection.fetchAll(statement) { row throws(ISO.`9075`.Error) in
                switch try row.value(at: 0) {
                case .text(let text): text
                case let value: throw .decoding("a text, not \(value)")
                }
            }
        }
    }

    extension PostgreSQL.Schemas.Failure: CustomStringConvertible {
        public var description: String {
            switch self {
            case .path(let found, let wanted):
                "the database's connections search \(found.isEmpty ? "nothing" : found), not \(wanted.joined(separator: ", "))"

            case .shared(let tables): "two schemas hold a table named \(tables.joined(separator: ", ")) in the one database"
            case .database(let error): "\(error)"
            }
        }
    }
#endif
