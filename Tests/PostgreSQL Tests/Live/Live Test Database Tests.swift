#if Socket && !os(Windows)
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Scratch
    @testable import PostgreSQL_Test_Support
    import ISO_9945_Kernel_Process
    import SQL
    import Synchronization
    import Testing

    let seeds = Atomic<Int>(0)

    extension `Live Tests` {
        @Suite(
            .postgreSQL { database in
                seeds.add(1, ordering: .sequentiallyConsistent)
                _ = try await database.write(transaction: .omitted) { connection in
                    _ = try connection.execute(#"CREATE TABLE "seeded" ("id" INTEGER PRIMARY KEY)"#)
                    _ = try connection.execute(#"INSERT INTO "seeded" VALUES (1), (2)"#)
                }
            }
        )
        struct `Live test databases` {
            static func count(on database: PostgreSQL.Database) async throws -> Int64 {
                let values = try await database.read { connection in
                    try connection.fetchAll(#"SELECT count(*) FROM "seeded""#) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
                guard case .int(let count) = values.first else { return -1 }
                return count
            }

            static func names() async throws -> Set<String> {
                var configuration = try PostgreSQL.Configuration.test
                configuration.database = "postgres"
                configuration.poolSize = 1
                let server = try PostgreSQL.Database(configuration: configuration)
                let values = try await server.read { connection in
                    try connection.fetchAll("SELECT datname FROM pg_database") { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
                await server.close()
                return Set(values.compactMap { value in if case .text(let name) = value { name } else { nil } })
            }
        }
    }

    extension `Live Tests`.`Live test databases` {
        @Test(.alone, .timeLimit(.minutes(1)))
        func `a test that runs alone leaves no test database slot for another`() async {
            await #expect(throws: Async.Semaphore.Error.timeout) {
                try await PostgreSQL.Scratch.slots.permits.wait(timeout: .milliseconds(10))
                PostgreSQL.Scratch.slots.give(1)
            }
        }

        @Suite(.timeLimit(.minutes(1))) struct `Each test` {
            @Test(arguments: 0..<4)
            func `gets the seeded rows in a database of its own`(_ index: Int) async throws {
                let database = try PostgreSQL.Test.Database.database
                #expect(try await `Live Tests`.`Live test databases`.count(on: database) == 2)
                _ = try await database.write(transaction: .omitted) { connection in
                    try connection.execute(#"INSERT INTO "seeded" VALUES (3)"#)
                }
                #expect(try await `Live Tests`.`Live test databases`.count(on: database) == 3)
                #expect(PostgreSQL.Scratch.owner(of: database.configuration.database) != nil)
                #expect(database.configuration.database != PostgreSQL.Test.Database.template?.name)
            }

            @Test(.timeLimit(.minutes(1))) func `reads at one moment for all statements of a read`() async throws {
                let levels = try await PostgreSQL.Test.Database.database.read { connection in
                    try connection.fetchAll("SHOW transaction_isolation") { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
                #expect(levels == [.text("repeatable read")])
            }
        }

        @Suite(.timeLimit(.minutes(1))) struct `The seed` {
            @Test func `ran once for every suite under the one that carries the trait`() async throws {
                #expect(try await `Live Tests`.`Live test databases`.count(on: try PostgreSQL.Test.Database.database) == 2)
                #expect(seeds.load(ordering: .sequentiallyConsistent) == 1)
            }
        }

        @Test(.timeLimit(.minutes(1))) func `a test may drop its database, and its scope then finds nothing to drop`() async throws {
            let name = try PostgreSQL.Test.Database.database.configuration.database
            #expect(try await Self.names().contains(name))
            try await PostgreSQL.Test.Database.drop()
            #expect(!(try await Self.names().contains(name)))
        }

        @Test(.timeLimit(.minutes(1))) func `the sweep drops the test databases of this host's processes that are gone, and no other`() async throws {
            let random = UInt32.random(in: .min ... .max)
            let orphan = ISO.`9075`.`2`.Identifier("scratch_h\(PostgreSQL.Scratch.machine)_p\(Int32.max)_\(random)")
            let foreign = ISO.`9075`.`2`.Identifier("scratch_h\(Self.otherHost)_p\(Int32.max)_\(random)")
            let other = ISO.`9075`.`2`.Identifier("scratchpad_\(random)")
            let administration = try await PostgreSQL.Test.Database.Administration(configuration: try .test)
            try await administration.create(orphan, from: nil)
            try await administration.create(foreign, from: nil)
            try await administration.create(other, from: nil)
            try await administration.sweep()
            let names = try await Self.names()
            #expect(!names.contains(orphan.name))
            #expect(names.contains(foreign.name))
            #expect(names.contains(other.name))
            #expect(names.contains(try PostgreSQL.Test.Database.database.configuration.database))
            try await administration.drop(foreign)
            try await administration.drop(other)
            await administration.close()
        }

        static var otherHost: String { PostgreSQL.Scratch.machine == "00000000" ? "00000001" : "00000000" }
    }

    extension `Live Tests` {
        @Suite(.timeLimit(.minutes(1))) struct `Outside a test database` {
            @Test func `there is no database to use and none to drop`() async {
                #expect(throws: PostgreSQL.Error.self) { try PostgreSQL.Test.Database.database }
                let error = await #expect(throws: PostgreSQL.Error.self) { try await PostgreSQL.Test.Database.drop() }
                #expect(error?.message == "a test database is there inside a test marked .postgreSQL(…) only")
            }
        }

        @Suite(.timeLimit(.minutes(1))) struct `Test database names` {
            @Test func `an owner is read only from a whole name`() {
                #expect(PostgreSQL.Scratch.owner(of: "scratch_h0123abcd_p12_0")?.machine == "0123abcd")
                #expect(PostgreSQL.Scratch.owner(of: "scratch_h0123abcd_p12_0")?.process.rawValue == 12)
                #expect(PostgreSQL.Scratch.owner(of: "scratch_h0123abcd_p1_0") != nil)
                for name in ["h0123abcd_p12_0", "0123abc_p12_0", "0123abcx_p12_0", "0123abcd_12_0", "0123abcd_p12", "0123abcd_p0_0", "0123abcd_p-1_0", "0123abcd_px_0"] {
                    #expect(PostgreSQL.Scratch.owner(of: "scratch_h" + name) == nil, "\(name)")
                }
                #expect(PostgreSQL.Scratch.owner(of: PostgreSQL.Scratch.fresh().name)?.machine == PostgreSQL.Scratch.machine)
            }

            @Test func `a name is orphaned only when it is a test database of this host and its process is gone`() {
                let current = ISO.`9945`.Kernel.Process.ID.current.rawValue
                let host = PostgreSQL.Scratch.machine
                let other = `Live Tests`.`Live test databases`.otherHost
                #expect(PostgreSQL.Scratch.isOrphaned("scratch_h\(host)_p\(Int32.max)_0"))
                #expect(!PostgreSQL.Scratch.isOrphaned("scratch_h\(host)_p\(current)_0"))
                #expect(!PostgreSQL.Scratch.isOrphaned("scratch_h\(other)_p\(Int32.max)_0"))
                #expect(!PostgreSQL.Scratch.isOrphaned("scratch_p\(Int32.max)_0"))
                #expect(!PostgreSQL.Scratch.isOrphaned("swift_postgresql_4e6842fc266c7249"))
                #expect(!PostgreSQL.Scratch.isOrphaned("scratch_px_0"))
            }
        }
    }
#endif

#if Socket && !os(Windows)
    extension `Live Tests`.`Live test databases` {
        @Suite(.timeLimit(.minutes(1))) struct `Schemas` {
            @Test
            func `a connection looks names up in the configuration's schemas, in order`() async throws {
                var configuration = try PostgreSQL.Test.Database.database.configuration
                configuration.schemas = [ISO.`9075`.`2`.Identifier("first"), ISO.`9075`.`2`.Identifier("second")]
                configuration.poolSize = 1
                let database = try PostgreSQL.Database(configuration: configuration)
                _ = try await database.write(transaction: .omitted) { connection in
                    _ = try connection.execute(#"CREATE SCHEMA "first""#)
                    _ = try connection.execute(#"CREATE SCHEMA "second""#)
                    _ = try connection.execute(#"CREATE TABLE "second"."only" ("id" INTEGER PRIMARY KEY)"#)
                    _ = try connection.execute(#"CREATE TABLE "made" ("id" INTEGER PRIMARY KEY)"#)
                    _ = try connection.execute(#"INSERT INTO "only" VALUES (1)"#)
                }
                let found = try await database.read { connection in
                    try connection.fetchAll(
                        #"SELECT table_schema FROM information_schema.tables WHERE table_name = 'made'"#
                    ) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
                await database.close()
                #expect(found == [.text("first")])
            }
        }
    }
#endif
