#if Socket && !os(Windows)
    import PostgreSQL
    import PostgreSQL_SQL
    @testable import PostgreSQL_Test_Support
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.hang, .postgreSQL())
        struct `Live fault reports` {
            struct Refused: Swift.Error, CustomStringConvertible { var description: String { "refused" } }

            static func reports(of check: () async throws -> Void) async throws -> [String] {
                let reports = Mutex<[String]>([])
                try await withKnownIssue {
                    try await check()
                } matching: { issue in
                    reports.withLock { $0 += issue.comments.map(\.rawValue) }
                    return true
                }
                return reports.withLock { $0 }
            }

            static func reports(
                of fault: PostgreSQL.Fault,
                within bound: Duration = .seconds(15),
                open: @Sendable (PostgreSQL.Configuration) async throws -> Void = { _ in },
                request: @escaping @Sendable () async throws -> Void
            ) async throws -> [String] {
                try await reports {
                    await fault.check(
                        configuration: try PostgreSQL.Test.Database.database.configuration,
                        open: open,
                        request: { _ in try await request() },
                        close: { _ in },
                        within: bound
                    )
                }
            }

            @Test func `a store that does not open is reported, and gets no request`() async throws {
                let requests = Atomic<Int>(0)
                let reports = try await Self.reports(of: .offline, open: { _ in throw Refused() }, request: { requests.add(1, ordering: .relaxed) })
                #expect(reports == ["the store did not open: refused"])
                #expect(requests.load(ordering: .relaxed) == 0)
            }

            @Test func `a store that never succeeds is reported before the fault and after it`() async throws {
                let reports = try await Self.reports(of: .offline) { throw Refused() }
                #expect(
                    reports == [
                        "before the fault, a request did not succeed: failed: refused",
                        "offline: no request succeeded in 1 tries: [failed: refused]",
                    ]
                )
            }

            @Test(arguments: [
                (PostgreSQL.Fault.frozen, Array(repeating: "frozen: a request succeeded with the server out of reach", count: 2)),
                (.silentDrop, ["the pool opened no new connection"]),
            ])
            func `a store that answers without its server is reported`(fault: PostgreSQL.Fault, expected: [String]) async throws {
                #expect(try await Self.reports(of: fault) {} == expected)
            }

            @Test(arguments: [
                (PostgreSQL.Fault.frozen, Array(repeating: "frozen: a request had no answer in 0.05 seconds", count: 3)),
                (.silentDrop, ["silentDrop: a request had no answer in 0.05 seconds", "the pool opened no new connection"]),
            ])
            func `a store that never answers is reported at the limit of time, and not waited for`(fault: PostgreSQL.Fault, after: [String]) async throws {
                let (never, end) = AsyncStream.makeStream(of: Never.self)
                defer { end.finish() }
                let reports = try await Self.reports(of: fault, within: .milliseconds(50)) {
                    for await _ in never {}
                }
                #expect(reports == ["before the fault, a request did not succeed: no answer"] + after)
            }

            @Test func `an attempt whose task is cancelled does not wait for its request`() async {
                let (never, end) = AsyncStream.makeStream(of: Never.self)
                defer { end.finish() }
                let attempt = Task { await PostgreSQL.Fault.attempt(within: .seconds(3600)) { for await _ in never {} } }
                attempt.cancel()
                #expect(await attempt.value?.description == "no answer")
            }

            @Test func `a configuration that no database takes is reported by the check of a cancelled task`() async throws {
                var configuration = try PostgreSQL.Test.Database.database.configuration
                configuration.poolSize = 0
                let reports = try await Self.reports { await PostgreSQL.Test.Cancellation.check(configuration: configuration) }
                #expect(reports.count == 1)
                #expect(reports.first?.hasPrefix("the databases did not open: ") == true)
            }

            @Test func `a check whose own task is cancelled ends without waiting for the statement`() async throws {
                let configuration = try PostgreSQL.Test.Database.database.configuration
                let check = Task { try await Self.reports { await PostgreSQL.Test.Cancellation.check(configuration: configuration) } }
                check.cancel()
                #expect(try await check.value.contains("the statement did not start"))
            }

            @Test func `a server out of reach is reported by the check of a cancelled task`() async throws {
                var configuration = try PostgreSQL.Test.Database.database.configuration
                configuration.port = 1
                let reports = try await Self.reports { await PostgreSQL.Test.Cancellation.check(configuration: configuration) }
                #expect(reports.contains("the statement did not start"))
                #expect(reports.contains("the server still runs the cancelled statement"))
                #expect(reports.last?.hasPrefix("the next request failed: ") == true)
            }
        }
    }
#endif
