import Byte
import PostgreSQL_Wire
import Testing

@Suite
struct `PostgreSQL.Wire.Startup Tests` {
    @Test
    func `start-up with SCRAM asks for each SASL step and ends ready`() throws {
        let messages = try Capture.scram.messages()
        let frontend = messages.frontend
        var startup = PostgreSQL.Wire.Startup(frontend[1])
        var events: [PostgreSQL.Wire.Startup.Event] = []
        var sent: [PostgreSQL.Wire.Frontend] = []
        for message in messages.backend.dropFirst() {
            let event = try startup.receive(message)
            events.append(event)
            switch event {
            case .sasl(let mechanisms):
                #expect(mechanisms == ["SCRAM-SHA-256"])
                guard case .saslInitial(let mechanism, let data?) = frontend[2] else { return }
                sent.append(try startup.sasl(mechanism: mechanism, data: data))

            case .challenge:
                guard case .saslResponse(let data) = frontend[3] else { return }
                sent.append(try startup.sasl(data))

            default: break
            }
            if startup.state == .ready { break }
        }
        #expect(sent == Array(frontend[2...3]))
        #expect(startup.state == .ready)
        #expect(events.contains(.authenticated))
        #expect(events.last == .ready(.idle))
        #expect(events.contains { if case .key(_, let key) = $0 { key.count == 4 } else { false } })
        #expect(events.contains { if case .outcome(let data) = $0 { String(decoding: data, as: UTF8.self).hasPrefix("v=") } else { false } })
    }

    @Test
    func `a cleartext request takes the password`() throws {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        #expect(try startup.receive(.authentication(.cleartext)) == .password)
        #expect(try startup.password("secret") == .password("secret"))
        #expect(try startup.receive(.authentication(.ok)) == .authenticated)
        #expect(try startup.receive(.ready(.idle)) == .ready(.idle))
    }

    @Test
    func `MD5 is refused`() {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        let md5 = PostgreSQL.Wire.Backend.Authentication.md5(salt: [Byte](utf8: "salt"))
        #expect(throws: PostgreSQL.Wire.Startup.Failure.unsupported(md5)) { try startup.receive(.authentication(md5)) }
    }

    @Test
    func `an error refuses the start-up`() {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        let fields = [PostgreSQL.Wire.Field.Value(.code, "28P01")]
        #expect(throws: PostgreSQL.Wire.Startup.Failure.refused(fields)) { try startup.receive(.error(fields)) }
        #expect(startup.state == .failed)
    }

    @Test
    func `an answer the backend did not ask for is refused`() {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        #expect(throws: PostgreSQL.Wire.Startup.Failure.answer) { try startup.password("secret") }
    }

    @Test
    func `a notice and a negotiation change nothing in the start-up`() throws {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        let fields = [PostgreSQL.Wire.Field.Value(.message, "m")]
        #expect(try startup.receive(.notice(fields)) == .notice(fields))
        #expect(try startup.receive(.negotiate(version: .three, unrecognized: ["o"])) == .negotiated(version: .three, unrecognized: ["o"]))
        #expect(startup.state == .authenticating)
    }

    @Test
    func `a message out of its turn fails the start-up, and nothing follows it`() {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        #expect(throws: PostgreSQL.Wire.Startup.Failure.unexpected(.bindComplete)) { try startup.receive(.bindComplete) }
        #expect(startup.state == .failed)
        #expect(throws: PostgreSQL.Wire.Startup.Failure.unexpected(.authentication(.ok))) { try startup.receive(.authentication(.ok)) }
    }

    @Test
    func `nothing follows the end of the start-up`() throws {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        #expect(try startup.receive(.authentication(.ok)) == .authenticated)
        #expect(try startup.receive(.ready(.idle)) == .ready(.idle))
        #expect(throws: PostgreSQL.Wire.Startup.Failure.unexpected(.ready(.idle))) { try startup.receive(.ready(.idle)) }
        #expect(startup.state == .ready)
    }

    @Test
    func `a SASL answer the backend did not ask for is refused`() {
        var startup = PostgreSQL.Wire.Startup(user: "wire")
        #expect(throws: PostgreSQL.Wire.Startup.Failure.answer) { try startup.sasl(mechanism: "S", data: []) }
        #expect(throws: PostgreSQL.Wire.Startup.Failure.answer) { try startup.sasl([]) }
        #expect(startup.state == .authenticating)
    }
}
