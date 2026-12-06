#if PostgresNIO && !os(Windows)
    public import PostgreSQL
    internal import Cardinal
    public import ISO_9075_Call_Level_Interface
    public import ISO_9075_Foundation
    public import Testing

    extension PostgreSQL.Test.Database {
        /// The trait that gives each test a database of its own, copied from a template seeded once for the suite.
        ///
        /// On the outermost suite that carries it, the scope sweeps the test databases of runs that died, creates the
        /// template and seeds it, and drops it when the suite ends; a nested suite uses the outer template. Each test
        /// case gets a copy of the template as ``PostgreSQL/Test/Database/database``, dropped when the case ends. Put
        /// it on a base suite that other suites extend, so one seed serves them all.
        public struct Scope<Failure: Swift.Error>: SuiteTrait, TestTrait, TestScoping {
            public let configuration: PostgreSQL.Configuration
            public let seed: @Sendable (PostgreSQL.Database) async throws(Failure) -> Void

            public init(
                configuration: PostgreSQL.Configuration,
                seed: @escaping @Sendable (PostgreSQL.Database) async throws(Failure) -> Void
            ) {
                self.configuration = configuration
                self.seed = seed
            }
        }
    }

    extension PostgreSQL.Test.Database.Scope {
        public var isRecursive: Bool { true }

        // swift-linter:disable:next compound identifier
        // REASON: the witness of Testing's TestScoping.scopeProvider(for:testCase:), which fixes the name.
        public func scopeProvider(for test: Testing.Test, testCase: Testing.Test.Case?) -> Self? {
            test.isSuite || testCase != nil ? self : nil
        }

        // swift-linter:disable:next compound identifier
        // REASON: the witness of Testing's TestScoping.provideScope(for:testCase:performing:), which fixes the name.
        public func provideScope(
            for test: Testing.Test,
            testCase: Testing.Test.Case?,
            // swift-linter:disable:next untyped throws
            // REASON: TestScoping fixes the type of the test's function, which throws whatever the test throws.
            performing function: @concurrent @Sendable () async throws -> Void
                // swift-linter:disable:next untyped throws
                // REASON: what the test's function throws comes out unchanged, as TestScoping requires.
        ) async throws {
            let outer = PostgreSQL.Test.Database.template
            var made: PostgreSQL.Test.Database.Administration?
            let template = outer ?? PostgreSQL.Scratch.fresh()
            if outer == nil {
                let administration: PostgreSQL.Test.Database.Administration
                do throws(PostgreSQL.Error) {
                    administration = try await PostgreSQL.Test.Database.Administration(configuration: configuration)
                } catch {
                    let unreachable = [.connect, .timeout].contains(error.kind)
                    guard unreachable, PostgreSQL.Configuration.environment["POSTGRES_HOST"] == nil else { throw error }
                    try Testing.Test.cancel(
                        "No PostgreSQL server is reachable at the default address and POSTGRES_HOST is unset: \(error)"
                    )
                }
                let database: PostgreSQL.Database
                do throws(PostgreSQL.Error) {
                    try await administration.sweep()
                    try await administration.create(template, from: nil)
                    database = try administration.opened(template, poolSize: 1)
                } catch {
                    await administration.discard(template)
                    throw error
                }
                do throws(Failure) {
                    try await seed(database)
                } catch {
                    await database.close()
                    await administration.discard(template)
                    throw error
                }
                await database.close()
                made = administration
            }
            let server = made == nil ? PostgreSQL.Test.Database.server : configuration
            // swift-linter:disable:next do throws for typed catch
            // REASON: the test's function throws whatever the test throws, and it comes out unchanged.
            do {
                try await PostgreSQL.Test.Database.$server.withValue(server) {
                    try await PostgreSQL.Test.Database.$template.withValue(template) {
                        guard !test.isSuite else { return try await function() }
                        let copy = try await PostgreSQL.Test.Database.Copy(of: template, on: configuration)
                        // swift-linter:disable:next do throws for typed catch
                        // REASON: the test's function throws whatever the test throws, and it comes out unchanged.
                        do {
                            try await PostgreSQL.Test.Database.$current.withValue(copy.database) {
                                try await function()
                            }
                        } catch {
                            await copy.discard()
                            throw error
                        }
                        try await copy.release()
                    }
                }
            } catch {
                await made?.discard(template)
                throw error
            }
            if let made {
                try await made.drop(template)
                await made.close()
            }
        }
    }

    extension Trait {
        // swift-linter:disable:next compound identifier
        // REASON: the product's name, PostgreSQL, written in lower camel case: one brand word, as `gitHub` would be.
        /// Each test gets a database of its own on `configuration`'s server, copied from a template that `seed` wrote
        /// once for the suite.
        public static func postgreSQL<Failure: Swift.Error>(
            configuration: PostgreSQL.Configuration = .test,
            seed: @escaping @Sendable (PostgreSQL.Database) async throws(Failure) -> Void
        ) -> Self where Self == PostgreSQL.Test.Database.Scope<Failure> {
            Self(configuration: configuration, seed: seed)
        }

        // swift-linter:disable:next compound identifier
        // REASON: the product's name, PostgreSQL, written in lower camel case: one brand word, as `gitHub` would be.
        /// Each test gets an empty database of its own on `configuration`'s server.
        public static func postgreSQL(
            configuration: PostgreSQL.Configuration = .test
        ) -> Self where Self == PostgreSQL.Test.Database.Scope<Never> {
            Self(configuration: configuration) { _ in }
        }

        // swift-linter:disable:next compound identifier
        // REASON: the product's name, PostgreSQL, written in lower camel case: one brand word, as `gitHub` would be.
        /// Each test gets a database of its own on `configuration`'s server, in which `setUp` ran first.
        public static func postgreSQL(
            configuration: PostgreSQL.Configuration = .test,
            setUp: [ISO.`9075`.Fragment]
        ) -> Self where Self == PostgreSQL.Test.Database.Scope<ISO.`9075`.Error> {
            Self(configuration: configuration) { database throws(ISO.`9075`.Error) in
                for statement in setUp {
                    let _: Cardinal = try await database.execute(statement)
                }
            }
        }
    }
#endif
