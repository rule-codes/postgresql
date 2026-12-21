#if Socket && !os(Windows)
    public import PostgreSQL
    internal import Cardinal
    internal import ISO_9075_Call_Level_Interface
    public import Testing

    extension PostgreSQL.Test {
        public enum Cancellation {}
    }

    extension PostgreSQL.Test.Cancellation {
        static let statement = "SELECT pg_sleep(15)"

        public static func check(
            configuration: PostgreSQL.Configuration,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async {
            var single = configuration
            single.poolSize = 1
            single.timeout.statement = .seconds(20)
            let database: PostgreSQL.Database
            let observer: PostgreSQL.Database
            do throws(PostgreSQL.Error) {
                database = try PostgreSQL.Database(configuration: single)
                observer = try PostgreSQL.Database(configuration: configuration)
            } catch {
                Issue.record("the databases did not open: \(error)", sourceLocation: sourceLocation)
                return
            }
            let sleeping = Task {
                try await database.read { connection throws(ISO.`9075`.Error) in
                    let _: Cardinal = try connection.execute(ISO.`9075`.Fragment(stringLiteral: statement))
                }
            }
            let clock = ContinuousClock()
            let started = await running(on: observer, within: .seconds(5), until: { $0 == 1 })
            #expect(started == 1, "the statement did not start", sourceLocation: sourceLocation)
            let cancelled = clock.now
            sleeping.cancel()
            let result = await sleeping.result
            #expect(clock.now - cancelled < .seconds(2), "the cancelled task waited for its statement", sourceLocation: sourceLocation)
            if case .success = result {
                Issue.record("a cancelled statement succeeded", sourceLocation: sourceLocation)
            }
            let left = await running(on: observer, within: .seconds(1), until: { $0 == 0 })
            #expect(left == 0, "the server still runs the cancelled statement", sourceLocation: sourceLocation)
            let next = clock.now
            do throws(ISO.`9075`.Error) {
                let _: Cardinal = try await database.read { connection throws(ISO.`9075`.Error) in try connection.execute("SELECT 1") }
            } catch {
                Issue.record("the next request failed: \(error)", sourceLocation: sourceLocation)
            }
            #expect(clock.now - next < .seconds(2), "the next request waited for the connection", sourceLocation: sourceLocation)
            await database.close()
            await observer.close()
        }

        private static func running(
            on observer: PostgreSQL.Database,
            within limit: Duration,
            until done: (Int) -> Bool
        ) async -> Int? {
            let clock = ContinuousClock()
            let deadline = clock.now + limit
            var last: Int?
            repeat {
                do {
                    let counted = try await observer.read { connection throws(ISO.`9075`.Error) in
                        try connection.fetchAll(
                            "SELECT COUNT(*) FROM pg_stat_activity WHERE state = 'active' AND query = 'SELECT pg_sleep(15)'"
                        ) { row throws(ISO.`9075`.Error) -> ISO.`9075`.Value in try row.value(at: 0) }
                    }
                    if case .int(let count)? = counted.first { last = Int(count) }
                } catch {}
                if let last, done(last) { return last }
                do { try await clock.sleep(for: .milliseconds(50)) } catch { return last }
            } while clock.now < deadline
            return last
        }
    }
#endif
