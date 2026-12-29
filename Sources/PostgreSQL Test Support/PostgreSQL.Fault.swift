#if Socket && !os(Windows)
    public import PostgreSQL
    public import PostgreSQL_SQL
    internal import PostgreSQL_Proxy
    public import Testing

    extension PostgreSQL {
        public enum Fault: String, Sendable, CaseIterable {
            case frozen

            case offline

            case silentDrop
        }
    }

    extension PostgreSQL.Fault {
        var reception: PostgreSQL.Proxy.Reception {
            switch self {
            case .frozen: .unanswered
            case .offline: .refused
            case .silentDrop: .forwarded
            }
        }
    }

    extension PostgreSQL.Fault: CustomStringConvertible {
        public var description: String { rawValue }
    }

    extension PostgreSQL.Fault {
        public func check<Store: Sendable, Opening: Swift.Error, Failure: Swift.Error>(
            configuration: PostgreSQL.Configuration,
            open: @Sendable (PostgreSQL.Configuration) async throws(Opening) -> Store,
            request: @escaping @Sendable (Store) async throws(Failure) -> Void,
            close: @Sendable (Store) async -> Void,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async {
            await check(configuration: configuration, open: open, request: request, close: close, within: .seconds(15), sourceLocation: sourceLocation)
        }

        func check<Store: Sendable, Opening: Swift.Error, Failure: Swift.Error>(
            configuration: PostgreSQL.Configuration,
            open: @Sendable (PostgreSQL.Configuration) async throws(Opening) -> Store,
            request: @escaping @Sendable (Store) async throws(Failure) -> Void,
            close: @Sendable (Store) async -> Void,
            within bound: Duration,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async {
            do throws(any Swift.Error) {
                let proxy = try await PostgreSQL.Proxy(to: configuration)
                var limited = proxy.configuration
                limited.poolSize = Self.connections
                limited.timeout = .init(connect: .seconds(8), acquire: .seconds(2), statement: .seconds(2))
                let store: Store
                do throws(Opening) {
                    store = try await open(limited)
                } catch {
                    await proxy.close()
                    throw error
                }
                await check(through: proxy, request: { () throws(Failure) in try await request(store) }, within: bound, sourceLocation: sourceLocation)
                await proxy.close()
                await close(store)
            } catch {
                PostgreSQL.Test.record("the store did not open: \(error)", at: sourceLocation)
            }
        }

        private static let connections: Cardinal = 3

        private func check<Failure: Swift.Error>(
            through proxy: PostgreSQL.Proxy,
            request: @escaping @Sendable () async throws(Failure) -> Void,
            within bound: Duration,
            sourceLocation: SourceLocation
        ) async {
            await withTaskGroup { group in
                for _ in 0..<Int(clamping: Self.connections) {
                    group.addTask {
                        _ = await Self.attempt(within: bound, request)
                    }
                }
            }
            if let miss = await Self.attempt(within: bound, request) {
                PostgreSQL.Test.record("before the fault, a request did not succeed: \(miss)", at: sourceLocation)
            }
            let opened = proxy.forwarded

            proxy.silence(then: reception)
            switch self {
            case .silentDrop:
                await recovers(after: opened, bound: bound, request: request, sourceLocation: sourceLocation)
                #expect(proxy.forwarded > opened, "the pool opened no new connection", sourceLocation: sourceLocation)

            case .frozen, .offline:
                for _ in 0..<2 {
                    switch await Self.attempt(within: bound, request) {
                    case .hung:
                        PostgreSQL.Test.record("\(self): a request had no answer in \(bound)", at: sourceLocation)

                    case nil:
                        PostgreSQL.Test.record("\(self): a request succeeded with the server out of reach", at: sourceLocation)

                    case .failed:
                        break
                    }
                }
                proxy.heal()
                await recovers(after: opened, bound: bound, request: request, sourceLocation: sourceLocation)
            }
        }

        public func check(
            configuration: PostgreSQL.Configuration,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async {
            await check(
                configuration: configuration,
                open: { configuration throws(PostgreSQL.Error) in try PostgreSQL.Database(configuration: configuration) },
                request: { database throws(ISO.`9075`.`3`.Error) in
                    let _: Cardinal = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        try connection.execute("SELECT 1")
                    }
                },
                close: { database in await database.close() },
                sourceLocation: sourceLocation
            )
        }

        private func recovers<Failure: Swift.Error>(
            after lost: Int,
            bound: Duration,
            request: @escaping @Sendable () async throws(Failure) -> Void,
            sourceLocation: SourceLocation
        ) async {
            var misses: [Miss] = []
            while misses.count <= lost {
                guard let miss = await Self.attempt(within: bound, request) else { return }
                misses.append(miss)
                if case .hung = miss {
                    PostgreSQL.Test.record("\(self): a request had no answer in \(bound)", at: sourceLocation)
                    return
                }
            }
            PostgreSQL.Test.record("\(self): no request succeeded in \(misses.count) tries: \(misses)", at: sourceLocation)
        }
    }

    extension PostgreSQL.Fault {
        static func attempt<Failure: Swift.Error>(
            within bound: Duration,
            _ request: @escaping @Sendable () async throws(Failure) -> Void
        ) async -> Miss? {
            let (outcomes, first) = AsyncStream.makeStream(of: Miss?.self)
            Task {
                do throws(Failure) {
                    try await request()
                    first.yield(nil)
                } catch {
                    first.yield(.failed("\(error)"))
                }
            }
            let limit = Task {
                do { try await ContinuousClock().sleep(for: bound) } catch { return }
                first.yield(.hung)
            }
            defer { limit.cancel() }
            for await outcome in outcomes { return outcome }
            return .hung
        }
    }
#endif
