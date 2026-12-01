#if PostgresNIO && !os(Windows)
    public import PostgreSQL
    public import ISO_9075_Call_Level_Interface
    internal import Async_Semaphore
    public import Testing

    extension PostgreSQL.TestDatabase {
        /// The trait that gives each test a database of its own, copied from a template seeded once for the suite.
        ///
        /// On the outermost suite that carries it, the scope sweeps the test databases of runs that died, creates the
        /// template and seeds it, and drops it when the suite ends; a nested suite uses the outer template. Each test
        /// case gets a copy of the template as ``PostgreSQL/TestDatabase/database``, dropped when the case ends. Put
        /// it on a base suite that other suites extend, so one seed serves them all.
        public struct Scope: SuiteTrait, TestTrait, TestScoping {
            public let configuration: PostgreSQL.Configuration
            public let seed: @Sendable (PostgreSQL.Database) async throws -> Void

            public init(
                configuration: PostgreSQL.Configuration,
                seed: @escaping @Sendable (PostgreSQL.Database) async throws -> Void
            ) {
                self.configuration = configuration
                self.seed = seed
            }

            public var isRecursive: Bool { true }

            public func scopeProvider(for test: Test, testCase: Test.Case?) -> Self? {
                test.isSuite || testCase != nil ? self : nil
            }

            public func provideScope(
                for test: Test,
                testCase: Test.Case?,
                performing function: @concurrent @Sendable () async throws -> Void
            ) async throws {
                if PostgreSQL.TestDatabase.template == nil {
                    try await templated(test, function)
                } else if test.isSuite {
                    try await function()
                } else {
                    try await copied(function)
                }
            }

            /// Seeds the template, runs `function` with it, and drops it.
            private func templated(_ test: Test, _ function: @concurrent @Sendable () async throws -> Void) async throws {
                let administration = try await Administration(configuration: configuration)
                let name = Name.fresh()
                do {
                    try await administration.sweep()
                    try await administration.create(name, from: nil)
                    let database = try administration.opened(name, poolSize: 1)
                    do {
                        try await seed(database)
                    } catch {
                        await database.close()
                        throw error
                    }
                    // A template with a connection open cannot be copied.
                    await database.close()
                    try await PostgreSQL.TestDatabase.$server.withValue(configuration) {
                        try await PostgreSQL.TestDatabase.$template.withValue(name) {
                            // A test marked directly, with no suite around it, gets its copy here.
                            if test.isSuite {
                                try await function()
                            } else {
                                try await copied(function)
                            }
                        }
                    }
                } catch {
                    try? await administration.drop(name)
                    await administration.close()
                    throw error
                }
                try await administration.drop(name)
                await administration.close()
            }

            /// Runs `function` over a fresh copy of the template, holding one of the process's permits.
            private func copied(_ function: @concurrent @Sendable () async throws -> Void) async throws {
                try await PostgreSQL.TestDatabase.slots.wait()
                defer { PostgreSQL.TestDatabase.slots.signal() }
                let administration = try await Administration(configuration: configuration)
                let name = Name.fresh()
                do {
                    try await administration.create(name, from: PostgreSQL.TestDatabase.template)
                    let database = try administration.opened(name, poolSize: 4)
                    do {
                        try await PostgreSQL.TestDatabase.$current.withValue(database) {
                            try await function()
                        }
                    } catch {
                        await database.close()
                        throw error
                    }
                    await database.close()
                } catch {
                    try? await administration.drop(name)
                    await administration.close()
                    throw error
                }
                try await administration.drop(name)
                await administration.close()
            }
        }
    }

    extension Trait where Self == PostgreSQL.TestDatabase.Scope {
        /// Each test gets a database of its own on `configuration`'s server, copied from a template that `seed` wrote
        /// once for the suite.
        public static func postgreSQL(
            configuration: PostgreSQL.Configuration = .test,
            seed: @escaping @Sendable (PostgreSQL.Database) async throws -> Void = { _ in }
        ) -> Self {
            Self(configuration: configuration, seed: seed)
        }

        /// Each test gets a database of its own on `configuration`'s server, in which `setUp` ran first.
        public static func postgreSQL(
            configuration: PostgreSQL.Configuration = .test,
            setUp: [ISO.`9075`.Fragment]
        ) -> Self {
            Self(configuration: configuration) { database in
                for statement in setUp {
                    _ = try await database.execute(statement)
                }
            }
        }
    }
#endif
