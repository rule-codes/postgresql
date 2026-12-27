import Byte
import PostgreSQL_Wire
import Testing

@Suite
struct `PostgreSQL.Wire.Query Tests` {
    func events(_ capture: Capture) throws -> [PostgreSQL.Wire.Query.Event] {
        let backend = try capture.messages().backend
        guard let ready = backend.firstIndex(where: { if case .ready = $0 { true } else { false } }) else { return [] }
        var query = PostgreSQL.Wire.Query()
        var events: [PostgreSQL.Wire.Query.Event] = []
        for message in backend[(ready + 1)...] {
            if query.state == .ready { _ = try query.simple("") }
            events.append(try query.receive(message))
        }
        return events
    }

    @Test
    func `a simple query gives its columns, its row, its tag and ready`() throws {
        let events = try events(.scram)
        #expect(events.count == 4)
        #expect(events[1] == .row([[Byte](utf8: "1"), [Byte](utf8: "a")]))
        #expect(events[2] == .complete("SELECT 1"))
        #expect(events[3] == .ready(.idle))
    }

    @Test
    func `an extended query parses, binds, describes and runs`() throws {
        let events = try events(.extended)
        #expect(events.first == .parsed)
        #expect(events.dropFirst().first == .bound)
        #expect(events.contains(.row([[Byte](utf8: "42"), [Byte](utf8: "x")])))
        #expect(events.last == .ready(.idle))
    }

    @Test
    func `an error fails the cycle up to ReadyForQuery`() throws {
        let events = try events(.error)
        guard case .failed(let fields) = events.first else {
            Issue.record("a failure expected, got \(String(describing: events.first))")
            return
        }
        #expect(fields[.code] == "22012")
        #expect(events.last == .ready(.idle))
    }

    @Test
    func `after an error only ReadyForQuery is allowed`() throws {
        var query = PostgreSQL.Wire.Query()
        _ = try query.extended("SELECT 1", values: [])
        _ = try query.receive(.error([PostgreSQL.Wire.Field.Value(.code, "42601")]))
        #expect(throws: PostgreSQL.Wire.Query.Failure.unexpected(.bindComplete)) { try query.receive(.bindComplete) }
        #expect(try query.receive(.ready(.idle)) == .ready(.idle))
        #expect(query.state == .ready)
    }

    @Test
    func `a notification comes at any time`() throws {
        let events = try events(.notification)
        #expect(events.contains { if case .notification(_, "c", "hello") = $0 { true } else { false } })
        var query = PostgreSQL.Wire.Query()
        #expect(try query.receive(.notification(process: 1, channel: "c", payload: "")) == .notification(process: 1, channel: "c", payload: ""))
    }

    @Test
    func `COPY FROM STDIN takes CopyData from the frontend, and COPY TO STDOUT gives it`() throws {
        let messages = try Capture.copy.messages()
        var query = PostgreSQL.Wire.Query()
        var copied: [[Byte]] = []
        var sent: [PostgreSQL.Wire.Frontend] = []
        let backend = messages.backend
        guard let ready = backend.firstIndex(where: { if case .ready = $0 { true } else { false } }) else { return }
        for message in backend[(ready + 1)...] {
            if query.state == .ready { _ = try query.simple("") }
            let event = try query.receive(message)
            switch event {
            case .copyIn:
                sent.append(try query.copy([Byte](utf8: "1\n2\n")))
                sent.append(try query.finish())

            case .copyData(let data): copied.append(data)
            default: break
            }
        }
        #expect(sent == [.copyData([Byte](utf8: "1\n2\n")), .copyDone])
        #expect(copied == [[Byte](utf8: "1\n"), [Byte](utf8: "2\n")])
        #expect(query.state == .ready)
    }

    @Test
    func `a second query waits for ReadyForQuery`() throws {
        var query = PostgreSQL.Wire.Query()
        #expect(try query.simple("SELECT 1") == [.query("SELECT 1")])
        #expect(throws: PostgreSQL.Wire.Query.Failure.busy(.running)) { try query.simple("SELECT 2") }
    }

    @Test
    func `no query and no copy starts out of its turn`() throws {
        var query = PostgreSQL.Wire.Query()
        #expect(throws: PostgreSQL.Wire.Query.Failure.busy(.ready)) { try query.finish() }
        #expect(throws: PostgreSQL.Wire.Query.Failure.busy(.ready)) { try query.copy([]) }
        _ = try query.simple("SELECT 1")
        #expect(throws: PostgreSQL.Wire.Query.Failure.busy(.running)) { try query.extended("SELECT 2", values: []) }
    }

    @Test
    func `each answer to a running query is its event`() throws {
        var query = PostgreSQL.Wire.Query()
        _ = try query.simple("")
        #expect(try query.receive(.closeComplete) == .closed)
        #expect(try query.receive(.parameters([.int8])) == .parameters([.int8]))
        #expect(try query.receive(.emptyQuery) == .empty)
        #expect(try query.receive(.portalSuspended) == .suspended)
        #expect(try query.receive(.functionResult(nil)) == .result(nil))
        #expect(throws: PostgreSQL.Wire.Query.Failure.unexpected(.copyDone)) { try query.receive(.copyDone) }
        #expect(query.state == .running)
    }

    @Test
    func `a message out of its turn is refused`() throws {
        var query = PostgreSQL.Wire.Query()
        #expect(throws: PostgreSQL.Wire.Query.Failure.unexpected(.bindComplete)) { try query.receive(.bindComplete) }
        _ = try query.simple("COPY a FROM STDIN")
        #expect(try query.receive(.copyIn(format: .text, columns: [])) == .copyIn(format: .text, columns: []))
        #expect(throws: PostgreSQL.Wire.Query.Failure.unexpected(.bindComplete)) { try query.receive(.bindComplete) }
        #expect(query.state == .copyIn)
    }
}
