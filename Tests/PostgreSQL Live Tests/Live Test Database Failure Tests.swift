#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_2
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Scratch
    @testable import PostgreSQL_Test_Support
    import SQL
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        static func isServed() async throws -> Bool {
            let configuration = try PostgreSQL.Configuration.test
            if PostgreSQL.Configuration.environment["POSTGRES_HOST"] != nil { return true }
            do throws(PostgreSQL.Error) {
                let administration = try await PostgreSQL.Test.Database.Administration(configuration: configuration)
                await administration.close()
                return true
            } catch {
                guard [.connect, .timeout].contains(error.kind) else { throw error }
                return false
            }
        }
    }

    extension `Live Tests` {
        @Suite(
            .hang,
            .enabled("POSTGRES_HOST is unset and no PostgreSQL server answers at the default address") {
                try await `Live Tests`.isServed()
            }
        )
        struct `Live test database failures` {
            typealias Scope = PostgreSQL.Test.Database.Scope<any Swift.Error>

            struct Refused: Swift.Error {}

            static func unreachable() throws -> PostgreSQL.Configuration {
                var configuration = try PostgreSQL.Configuration.test
                configuration.port = 1
                return configuration
            }

            static func administering<Value>(
                _ body: (PostgreSQL.Test.Database.Administration) async throws -> Value
            ) async throws -> Value {
                let administration = try await PostgreSQL.Test.Database.Administration(configuration: .test)
                do throws(any Swift.Error) {
                    let value = try await body(administration)
                    await administration.close()
                    return value
                } catch {
                    await administration.close()
                    throw error
                }
            }

            static func exists(_ name: ISO.`9075`.`2`.Identifier) async throws -> Bool {
                try await administering { try await $0.names().contains(name.name) }
            }

            static func keep(_ name: ISO.`9075`.`2`.Identifier, _ isKept: Bool) async throws {
                var configuration = try PostgreSQL.Configuration.test
                configuration.database = "postgres"
                configuration.poolSize = 1
                let server = try PostgreSQL.Database(configuration: configuration)
                _ = try await server.write(transaction: .omitted) { connection in
                    try connection.execute("ALTER DATABASE \(name) IS_TEMPLATE \(raw: isKept)")
                }
                await server.close()
            }

            static func scope(
                _ configuration: PostgreSQL.Configuration? = nil,
                seed: @escaping @Sendable (PostgreSQL.Database) async throws -> Void
            ) throws -> Scope {
                let configuration = try configuration ?? .test
                return Scope(configuration: { configuration }, seed: seed)
            }

            static func provide(
                _ scope: Scope,
                performing body: @concurrent @Sendable () async throws -> Void
            ) async throws {
                try await scope.provideScope(for: try #require(Test.current), testCase: Test.Case.current, performing: body)
            }
        }
    }

    extension `Live Tests`.`Live test database failures` {
        @Test func `an administration whose own database is missing works from another`() async throws {
            var configuration = try PostgreSQL.Configuration.test
            configuration.database = "missing"
            let administration = try await PostgreSQL.Test.Database.Administration(configuration: configuration)
            #expect(administration.configuration.database == "missing")
            await administration.close()
        }

        @Test func `an administration out of reach does not start`() async throws {
            let error = await #expect(throws: PostgreSQL.Error.self) {
                _ = try await PostgreSQL.Test.Database.Administration(configuration: Self.unreachable())
            }
            #expect(error?.kind == .connect)
        }

        @Test func `a copy that cannot be made gives its slot back, and leaves no database`() async throws {
            let slots = PostgreSQL.Scratch.Slots(limit: 1)
            await #expect(throws: PostgreSQL.Error.self) {
                _ = try await PostgreSQL.Test.Database.Copy(of: .init("template1"), alone: false, slots: slots, on: Self.unreachable())
            }
            let refused = await #expect(throws: PostgreSQL.Error.self) {
                _ = try await PostgreSQL.Test.Database.Copy(of: PostgreSQL.Scratch.fresh(), alone: false, slots: slots, on: .test)
            }
            #expect(refused?.code == .invalid.catalog)
            try await slots.permits.wait(timeout: .seconds(10))
        }

        @Test func `a copy whose task is cancelled while it waits for a slot says so`() async throws {
            let slots = PostgreSQL.Scratch.Slots(limit: 1)
            try await slots.take(1)
            let waiting = Task { _ = try await PostgreSQL.Test.Database.Copy(of: .init("template1"), alone: true, slots: slots, on: .test) }
            waiting.cancel()
            let error = await #expect(throws: PostgreSQL.Error.self) { try await waiting.value }
            #expect(error?.kind == .cancelled)
        }

        @Test func `a copy takes one slot, or all of them when it is alone, and gives them back`() async throws {
            let template = PostgreSQL.Scratch.fresh()
            try await Self.administering { try await $0.create(template, from: nil) }
            let slots = PostgreSQL.Scratch.Slots(limit: 3)
            for (alone, held) in [(false, 1), (true, 3)] as [(Bool, Cardinal)] {
                let released = try await PostgreSQL.Test.Database.Copy(of: template, alone: alone, slots: slots, on: .test)
                #expect(released.held == held)
                #expect(try await Self.exists(released.name))
                try await released.release()
                #expect(try await !Self.exists(released.name))
                let discarded = try await PostgreSQL.Test.Database.Copy(of: template, alone: alone, slots: slots, on: .test)
                await discarded.discard()
                #expect(try await !Self.exists(discarded.name))
            }
            for _ in 0..<3 { try await slots.permits.wait(timeout: .seconds(10)) }
            await #expect(throws: Async.Semaphore.Error.timeout) { try await slots.permits.wait(timeout: .milliseconds(10)) }
            try await Self.administering { try await $0.drop(template) }
        }

        @Test func `a copy that the server does not drop says so, and gives its slot back`() async throws {
            let slots = PostgreSQL.Scratch.Slots(limit: 1)
            let copy = try await PostgreSQL.Test.Database.Copy(of: .init("template1"), alone: false, slots: slots, on: .test)
            try await Self.keep(copy.name, true)
            await #expect(throws: PostgreSQL.Error.self) { try await copy.release() }
            try await slots.permits.wait(timeout: .seconds(10))
            let administration = try await PostgreSQL.Test.Database.Administration(configuration: .test)
            await administration.discard(copy.name)
            #expect(try await Self.exists(copy.name), "a discard passes over what the server does not drop")
            try await Self.keep(copy.name, false)
            try await Self.administering { try await $0.drop(copy.name) }
        }
    }

    extension `Live Tests`.`Live test database failures` {
        @Test func `the error of a seed comes out, and its database is gone`() async throws {
            let seeded = Mutex<String?>(nil)
            let scope = try Self.scope { database in
                seeded.withLock { $0 = database.configuration.database }
                throw Refused()
            }
            await #expect(throws: Refused.self) { try await Self.provide(scope) { Issue.record("the test ran without its seed") } }
            let name = try #require(seeded.withLock { $0 })
            #expect(try await !Self.exists(.init(name)))
        }

        @Test func `the error of a test comes out, and its databases are gone`() async throws {
            let used = Mutex<[ISO.`9075`.`2`.Identifier]>([])
            let scope = try Self.scope { _ in }
            await #expect(throws: Refused.self) {
                try await Self.provide(scope) {
                    let names = [try PostgreSQL.Test.Database.database.configuration.database].map { ISO.`9075`.`2`.Identifier($0) }
                    used.withLock { $0 = names + [PostgreSQL.Test.Database.template].compactMap(\.self) }
                    throw Refused()
                }
            }
            let names = used.withLock { $0 }
            #expect(names.count == 2)
            for name in names { #expect(try await !Self.exists(name)) }
        }

        @Test func `a template that the server does not drop is an error`() async throws {
            let kept = Mutex<ISO.`9075`.`2`.Identifier?>(nil)
            let scope = try Self.scope { _ in }
            await #expect(throws: PostgreSQL.Error.self) {
                try await Self.provide(scope) {
                    let template = try #require(PostgreSQL.Test.Database.template)
                    kept.withLock { $0 = template }
                    try await Self.keep(template, true)
                }
            }
            let template = try #require(kept.withLock { $0 })
            try await Self.keep(template, false)
            try await Self.administering { try await $0.drop(template) }
        }

        @Test func `a test that cannot drop its database gets the server's refusal`() async throws {
            try await Self.provide(try Self.scope { _ in }) {
                let name = ISO.`9075`.`2`.Identifier(try PostgreSQL.Test.Database.database.configuration.database)
                try await Self.keep(name, true)
                await #expect(throws: PostgreSQL.Error.self) { try await PostgreSQL.Test.Database.drop() }
                try await Self.keep(name, false)
            }
        }

        @Test func `a user who may not make a database gets the server's refusal`() async throws {
            let role = PostgreSQL.Scratch.fresh()
            var configuration = try PostgreSQL.Configuration.test
            configuration.poolSize = 1
            let server = try PostgreSQL.Database(configuration: configuration)
            _ = try await server.execute("CREATE ROLE \(role) LOGIN PASSWORD 'pw'")
            configuration.user = role.name
            configuration.password = "pw"
            let scope = try Self.scope(configuration) { _ in }
            let error = await #expect(throws: PostgreSQL.Error.self) { try await Self.provide(scope) {} }
            #expect(error?.code?.rawValue == "42501")
            _ = try await server.execute("DROP ROLE \(role)")
            await server.close()
        }

        @Test func `a server out of reach that the environment names is an error`() async throws {
            let configuration = try Self.unreachable()
            var scope = try Self.scope(configuration) { _ in }
            scope.isServerNamed = true
            let error = await #expect(throws: PostgreSQL.Error.self) { try await Self.provide(scope) {} }
            #expect(error?.kind == .connect)
        }

        @Test func `a server out of reach that nothing names cancels the test`() async throws {
            let configuration = try Self.unreachable()
            var scope = try Self.scope(configuration) { _ in }
            scope.isServerNamed = false
            try await Self.provide(scope) { Issue.record("the test ran without its server") }
            Issue.record("the test went on without its server")
        }
    }
#endif
