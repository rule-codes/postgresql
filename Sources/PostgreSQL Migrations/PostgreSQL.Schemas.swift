#if Socket && !os(Windows)
    public import Cardinal
    public import ISO_9075_2
    import ISO_9075_3
    public import PostgreSQL
    public import PostgreSQL_SQL
    import SQL
    import SQL_Migrations

    extension PostgreSQL {
        public struct Schemas: Sendable {
            public var members: [Member]

            public init(_ members: [Member]) {
                self.members = members
            }
        }
    }

    extension PostgreSQL.Schemas {
        public var path: [ISO.`9075`.`2`.Identifier] { members.map { ISO.`9075`.`2`.Identifier($0.name.text) } + [ISO.`9075`.`2`.Identifier("public")] }

        public func install(
            on database: PostgreSQL.Database,
            attempts: Cardinal = 5,
            clock: some Clock<Duration> = ContinuousClock()
        ) async throws(Failure) {
            let searched: [String]
            do throws(ISO.`9075`.`3`.Error) {
                searched = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try Self.texts("SHOW search_path", on: connection)
                }
            } catch {
                throw .database(error)
            }
            guard Self.names(in: searched.joined()) == path.map(\.name) else { throw .path(found: searched.joined(), wanted: path.map(\.name)) }
            var attempt: Cardinal = 1
            while true {
                do throws(ISO.`9075`.`3`.Failure<Failure>) {
                    try await database.write { (connection: borrowing PostgreSQL.Connection) throws(Failure) in
                        let twice: [String]
                        do throws(ISO.`9075`.`3`.Error) {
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
                        attempt = attempt.add.saturating(1)
                        do {
                            try await clock.sleep(for: .seconds(1))
                        } catch _ {
                            throw .database(error)
                        }

                    case .body(let failure): throw failure
                    }
                }
            }
        }

        func install(in connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> [String] {
            _ = try connection.execute("SELECT pg_advisory_xact_lock(hashtextextended('PostgreSQL.Schemas.install', 0))")
            for member in members {
                _ = try connection.execute("CREATE SCHEMA IF NOT EXISTS \(quote: member.name.text)")
                _ = try connection.execute("SET LOCAL search_path TO \(quote: member.name.text)")
                try member.migrator.migrate(in: connection)
            }
            var twice: [String] = []
            var seen: Set<String> = []
            for member in members {
                let tables = try Self.texts(
                    "SELECT table_name FROM information_schema.tables WHERE table_schema = \(.text(member.name.text)) ORDER BY table_name",
                    on: connection
                )
                for table in tables where table != member.migrator.table.name && !seen.insert(table).inserted {
                    twice.append(table)
                }
            }
            return twice.sorted()
        }

        static func names(in list: String) -> [String]? {
            let quote = UInt8(ascii: "\"")
            let comma = UInt8(ascii: ",")
            func separates(_ byte: UInt8) -> Bool { byte == UInt8(ascii: " ") || (9...13).contains(byte) }
            var names: [String] = []
            var rest = list.utf8[...].drop(while: separates)
            guard !rest.isEmpty else { return names }
            while true {
                var name: [UInt8] = []
                if rest.first == quote {
                    rest = rest.dropFirst()
                    while true {
                        guard let byte = rest.popFirst() else { return nil }
                        if byte == quote {
                            guard rest.first == quote else { break }
                            rest = rest.dropFirst()
                        }
                        name.append(byte)
                    }
                } else {
                    let bare = rest.prefix { $0 != comma && !separates($0) }
                    guard !bare.isEmpty else { return nil }
                    rest = rest[bare.endIndex...]
                    name = bare.map { (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains($0) ? $0 | 0x20 : $0 }
                }
                names.append(String(decoding: name, as: UTF8.self))
                rest = rest.drop(while: separates)
                guard let next = rest.popFirst() else { return names }
                guard next == comma else { return nil }
                rest = rest.drop(while: separates)
            }
        }

        static func texts(_ statement: ISO.`9075`.`2`.Fragment, on connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> [String] {
            try connection.fetchAll(statement) { row throws(ISO.`9075`.`3`.Error) in
                switch try row.value(at: 0) {
                case .text(let text): text
                case let value: throw .decoding("a text, not \(value)")
                }
            }
        }
    }
#endif
