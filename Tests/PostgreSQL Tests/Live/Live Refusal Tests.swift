#if Socket && !os(Windows)
    import ISO_9075_2
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live refusals` {
            typealias Account = Fixtures.Account

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            func refusal(_ statement: ISO.`9075`.`2`.Fragment) async -> String? {
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await database.write { connection throws(PostgreSQL.Error) in
                        try connection.failing { connection throws(ISO.`9075`.`3`.Error) in _ = try connection.execute(statement) }
                    }
                }
                #expect(error?.kind == .server)
                return error?.code?.rawValue
            }

            @Test func `a percentile outside 0 to 1 is refused`() async {
                let balance = Account.columns.balance
                #expect(await refusal("SELECT \(balance.percentile(continuous: 1.5)) FROM \(Account.self)") == "22003")
                #expect(await refusal("SELECT \(balance.percentile(discrete: -0.5)) FROM \(Account.self)") == "22003")
            }

            @Test func `a histogram of no buckets is refused`() async {
                #expect(await refusal("SELECT \(1.0.bucket(from: 0.0, to: 10.0, of: 0))") == "2201G")
            }

            @Test func `a JSON object with a key and no value is refused`() async {
                #expect(await refusal("SELECT \(PostgreSQL.JSON.object(keys: ["a", "b"], values: ["1"]))") == "2202E")
            }

            @Test func `a text search configuration without a name is refused`() async {
                let nameless = PostgreSQL.Search.Configuration("")
                #expect(await refusal("SELECT \(PostgreSQL.Search.vector("a", configuration: nameless))") == "42602")
            }

            @Test func `a search vector of no columns is refused`() async {
                #expect(await refusal(Fixtures.Article.vector("search", sources: [], configuration: .english).query) == "42601")
            }

            @Test func `a trigger that cannot fire is refused`() async throws {
                let name = try PostgreSQL.Identifier("accounts_refused")
                let function = PostgreSQL.Function(name)
                func created(_ timing: PostgreSQL.Trigger<Account>.Timing, _ events: [PostgreSQL.Trigger<Account>.Event], when condition: ISO.`9075`.`2`.Fragment? = nil) -> ISO.`9075`.`2`.Fragment {
                    PostgreSQL.Trigger<Account>(name, timing, events, when: condition, executing: function).create().query
                }
                #expect(await refusal(created(.after, [])) == "42601")
                #expect(await refusal(created(.after, [.truncate])) == "0A000")
                #expect(await refusal(created(.insteadOf, [.update], when: "TRUE")) == "42809")
            }
        }
    }
#endif
