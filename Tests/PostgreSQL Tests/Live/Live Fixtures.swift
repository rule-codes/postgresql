#if Socket && !os(Windows)
    import Byte
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import Testing
    import IETF_RFC_9562
    import SQL
    import SQL_Macros
    import Time

    extension `Live Tests` {
        enum Fixtures {
            @Table("samples")
            struct Sample: Equatable, Sendable {
                let id: Int
                var count: Int
                var ratio: Double
                var isActive: Bool
                var name: String
                var bytes: [Byte]
                var createdAt: Time.Instant
                var reference: IETF.RFC.`9562`.UUID
                @Column(as: PostgreSQL.JSONB<[String: Int]>.self)
                var settings: [String: Int]
                @Column(as: PostgreSQL.Array<String>.self)
                var tags: [String]
                var note: String?
            }

            @Table("accounts")
            struct Account: Equatable, Sendable {
                let id: Int
                var owner: String
                var balance: Int
            }

            @Table("scores")
            struct Score: Equatable, Sendable {
                let id: Int
                var player: String
                var points: Int
            }

            @Table("articles")
            struct Article: Equatable, Sendable {
                let id: Int
                var title: String
                var body: String
            }

            static let schema: [ISO.`9075`.`2`.Fragment] = [
                #"""
                CREATE TABLE "samples" (
                  "id" BIGSERIAL PRIMARY KEY,
                  "count" BIGINT NOT NULL,
                  "ratio" DOUBLE PRECISION NOT NULL,
                  "isActive" BOOLEAN NOT NULL,
                  "name" TEXT NOT NULL,
                  "bytes" BYTEA NOT NULL,
                  "createdAt" TIMESTAMPTZ NOT NULL,
                  "reference" UUID NOT NULL,
                  "settings" JSONB NOT NULL,
                  "tags" TEXT[] NOT NULL,
                  "note" TEXT
                )
                """#,
                #"CREATE TABLE "accounts" ("id" BIGINT PRIMARY KEY, "owner" TEXT NOT NULL, "balance" BIGINT NOT NULL)"#,
                #"CREATE TABLE "scores" ("id" BIGSERIAL PRIMARY KEY, "player" TEXT NOT NULL, "points" BIGINT NOT NULL)"#,
                #"CREATE TABLE "articles" ("id" BIGSERIAL PRIMARY KEY, "title" TEXT NOT NULL, "body" TEXT NOT NULL)"#,
            ]

            static func sample(_ name: String, count: Int = 1) throws(Time.Instant.Error) -> Sample.Draft {
                Sample.Draft(
                    count: count,
                    ratio: 0.5,
                    isActive: true,
                    name: name,
                    bytes: [0x00, 0x7F, 0xFF].map(Byte.init(bitPattern:)),
                    createdAt: try Time.Instant(secondsSinceUnixEpoch: 1_767_225_600, nanosecondFraction: 123_456_000),
                    reference: IETF.RFC.`9562`.UUID(
                        bytes: (0x01, 0x90, 0xB8, 0xA4, 0x8A, 0x4E, 0x7D, 0x2E, 0x9F, 0x1C, 0x3B, 0x2A, 0x1D, 0x0E, 0x4F, 0x5A)
                    ),
                    settings: ["volume": 7],
                    tags: ["a", "b,c", #"d"e"#],
                    note: nil
                )
            }
        }
    }
#endif
#if Socket && !os(Windows)
    extension `Live Tests`.Fixtures {
        static func value<Value: SQL.Query.Decodable & SQL.Query.Representable>(
            of expression: some SQL.Query.Expression<Value>
        ) async throws -> Value.QueryOutput where Value.QueryOutput: Sendable {
            let statement: ISO.`9075`.`2`.Fragment = "SELECT \(expression.fragment)"
            let values = try await PostgreSQL.Test.Database.database.read { connection throws(ISO.`9075`.`3`.Error) in
                try connection.fetchAll(statement) { row throws(ISO.`9075`.`3`.Error) in
                    var decoder = SQL.Query.Decoding.Row(row: row)
                    do throws(SQL.Query.Decoding.Error) {
                        return try Value(decoder: &decoder).output
                    } catch {
                        throw .decoding("\(error)")
                    }
                }
            }
            return try #require(values.first)
        }
    }
#endif

#if Socket && !os(Windows)
    extension PostgreSQL.Connection {
        func failing<Value>(
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> Value
        ) throws(PostgreSQL.Error) -> Value {
            do throws(ISO.`9075`.`3`.Error) {
                return try body(self)
            } catch {
                throw failure(of: error)
            }
        }
    }
#endif
