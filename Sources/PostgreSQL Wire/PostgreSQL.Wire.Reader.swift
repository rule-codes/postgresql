public import Byte
public import Cardinal

extension PostgreSQL.Wire {
    public struct Reader: Sendable {
        public var phase: Phase
        public let limit: Int
        var buffer: [Byte]
        var start: Int

        public init(limit: Cardinal, phase: Phase = .startup) {
            self.phase = phase
            self.limit = Int(bitPattern: limit)
            self.buffer = []
            self.start = 0
        }
    }
}

extension PostgreSQL.Wire.Reader {
    public var buffered: Int { buffer.count - start }

    public mutating func append(_ bytes: some Swift.Sequence<Byte>) {
        if start > 0, start == buffer.count {
            buffer.removeAll(keepingCapacity: true)
            start = 0
        }
        buffer.append(contentsOf: bytes)
    }

    public func size(of input: Span<Byte>) throws(PostgreSQL.Wire.Error) -> Cardinal? {
        if case .encryption = phase, !input.isEmpty, input[0].bitPattern != 0x45 { return .one }
        return try size(typed: true, available: input.count) { input[$0].bitPattern }.map { Cardinal(UInt($0)) }
    }

    public mutating func frontend() throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Frontend? {
        let untyped: Bool
        switch phase {
        case .startup, .encryption: untyped = true
        case .authentication, .messages: untyped = false
        }
        guard let (type, body) = try frame(typed: !untyped) else { return nil }
        let message = try PostgreSQL.Wire.Frontend.read(type: type, body: PostgreSQL.Wire.Body(body), phase: phase)
        observe(message)
        return message
    }

    public mutating func backend() throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Backend? {
        if case .encryption(let encryption) = phase {
            guard buffered >= 1 else { return nil }
            let byte = buffer[start].bitPattern
            let message: PostgreSQL.Wire.Backend
            switch (encryption, byte) {
            case (.ssl, 0x53): message = .ssl(accepted: true)
            case (.ssl, 0x4E): message = .ssl(accepted: false)
            case (.gss, 0x47): message = .gss(accepted: true)
            case (.gss, 0x4E): message = .gss(accepted: false)
            case (_, 0x45): return try typed()
            default: throw .type(byte)
            }
            start += 1
            observe(message)
            return message
        }
        return try typed()
    }

    private mutating func typed() throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Backend? {
        guard let (type, body) = try frame(typed: true), let type else { return nil }
        let message = try PostgreSQL.Wire.Backend.read(type: type, body: PostgreSQL.Wire.Body(body))
        observe(message)
        return message
    }

    public mutating func observe(_ message: PostgreSQL.Wire.Frontend) {
        switch message {
        case .sslRequest: phase = .encryption(.ssl)
        case .gssEncryptionRequest: phase = .encryption(.gss)
        case .startup, .cancel: phase = .messages
        default: break
        }
    }

    public mutating func observe(_ message: PostgreSQL.Wire.Backend) {
        switch message {
        case .ssl, .gss: phase = .startup
        case .authentication(.ok): phase = .messages
        case .authentication(let authentication): phase = .authentication(authentication)
        case .ready: phase = .messages
        default: break
        }
    }

    private func size(typed: Bool, available: Int, byte: (Int) -> UInt8) throws(PostgreSQL.Wire.Error) -> Int? {
        let header = typed ? 5 : 4
        guard available >= header else { return nil }
        var length = 0
        for offset in (header - 4)..<header {
            length = length << 8 | Int(byte(offset))
        }
        if length >= 0x8000_0000 { length -= 0x1_0000_0000 }
        guard length >= 4, length <= limit else { throw .length(length) }
        return header - 4 + length
    }

    private mutating func frame(typed: Bool) throws(PostgreSQL.Wire.Error) -> (UInt8?, [Byte])? {
        guard let size = try size(typed: typed, available: buffered, byte: { buffer[start + $0].bitPattern }), buffered >= size else {
            return nil
        }
        let type: UInt8? = typed ? buffer[start].bitPattern : nil
        let end = start + size
        let body = Swift.Array(buffer[(start + (typed ? 5 : 4))..<end])
        start = end
        return (type, body)
    }
}

extension PostgreSQL.Wire.Frontend {
    static func read(
        type: UInt8?,
        body: PostgreSQL.Wire.Body,
        phase: PostgreSQL.Wire.Reader.Phase
    ) throws(PostgreSQL.Wire.Error) -> Self {
        var body = body
        guard let type else {
            let code = try body.integer(Int32.self)
            switch code {
            case sslCode:
                try body.end()
                return .sslRequest

            case gssCode:
                try body.end()
                return .gssEncryptionRequest

            case cancelCode:
                let process = try body.integer(Int32.self)
                let key = body.rest()
                guard PostgreSQL.Wire.Version.keys.contains(key.count) else {
                    throw .malformed("a cancel key of \(key.count) bytes")
                }
                return .cancel(process: process, key: key)

            default:
                var parameters: [PostgreSQL.Wire.Parameter] = []
                while true {
                    let name = try body.string()
                    if name.isEmpty { break }
                    parameters.append(PostgreSQL.Wire.Parameter(name: name, value: try body.string()))
                }
                try body.end()
                return .startup(version: PostgreSQL.Wire.Version(code: code), parameters: parameters)
            }
        }
        let message: Self
        switch type {
        case 0x70:
            guard case .authentication(let authentication) = phase else { throw .unexpected("a message p outside authentication") }
            switch authentication {
            case .cleartext, .md5: message = .password(try body.string())

            case .sasl:
                let mechanism = try body.string()
                message = .saslInitial(mechanism: mechanism, data: try body.value())

            case .saslContinue, .saslFinal: message = .saslResponse(body.rest())
            case .gss, .gssContinue, .sspi: message = .gssResponse(body.rest())
            case .ok: throw .unexpected("a message p after AuthenticationOk")
            }

        case 0x51: message = .query(try body.string())

        case 0x50:
            let statement = try body.string()
            let query = try body.string()
            let count = try body.integer(Int16.self)
            var kinds: [PostgreSQL.Wire.Kind] = []
            for _ in 0..<max(0, Int(count)) { kinds.append(PostgreSQL.Wire.Kind(try body.integer(UInt32.self))) }
            message = .parse(statement: statement, query: query, kinds: kinds)

        case 0x42:
            let portal = try body.string()
            let statement = try body.string()
            let formats = try body.formats()
            let count = try body.integer(Int16.self)
            var values: [[Byte]?] = []
            for _ in 0..<max(0, Int(count)) { values.append(try body.value()) }
            message = .bind(portal: portal, statement: statement, formats: formats, values: values, results: try body.formats())

        case 0x44: message = .describe(try body.handle())

        case 0x45:
            let portal = try body.string()
            message = .execute(portal: portal, limit: try body.integer(Int32.self))

        case 0x43: message = .close(try body.handle())
        case 0x53: message = .sync
        case 0x48: message = .flush

        case 0x46:
            let function = try body.integer(UInt32.self)
            let formats = try body.formats()
            let count = try body.integer(Int16.self)
            var arguments: [[Byte]?] = []
            for _ in 0..<max(0, Int(count)) { arguments.append(try body.value()) }
            message = .functionCall(function: function, formats: formats, arguments: arguments, result: try body.format())

        case 0x64: message = .copyData(body.rest())
        case 0x63: message = .copyDone
        case 0x66: message = .copyFail(try body.string())
        case 0x58: message = .terminate
        default: throw .type(type)
        }
        try body.end()
        return message
    }
}

extension PostgreSQL.Wire.Backend {
    static func read(type: UInt8, body: PostgreSQL.Wire.Body) throws(PostgreSQL.Wire.Error) -> Self {
        var body = body
        let message: Self
        switch type {
        case 0x52: message = .authentication(try body.authentication())

        case 0x4B:
            let process = try body.integer(Int32.self)
            let key = body.rest()
            guard PostgreSQL.Wire.Version.keys.contains(key.count) else {
                throw .malformed("a BackendKeyData key of \(key.count) bytes")
            }
            message = .key(process: process, key: key)

        case 0x32: message = .bindComplete
        case 0x33: message = .closeComplete
        case 0x43: message = .commandComplete(try body.string())

        case 0x47:
            let format = try body.copyFormat()
            message = .copyIn(format: format, columns: try body.formats())

        case 0x48:
            let format = try body.copyFormat()
            message = .copyOut(format: format, columns: try body.formats())

        case 0x57:
            let format = try body.copyFormat()
            message = .copyBoth(format: format, columns: try body.formats())

        case 0x64: message = .copyData(body.rest())
        case 0x63: message = .copyDone

        case 0x44:
            let count = try body.integer(Int16.self)
            var values: [[Byte]?] = []
            for _ in 0..<max(0, Int(count)) { values.append(try body.value()) }
            message = .row(values)

        case 0x49: message = .emptyQuery
        case 0x45: message = .error(try body.fields())
        case 0x4E: message = .notice(try body.fields())
        case 0x56: message = .functionResult(try body.value())

        case 0x76:
            let version = PostgreSQL.Wire.Version(code: try body.integer(Int32.self))
            let count = try body.integer(Int32.self)
            var unrecognized: [String] = []
            for _ in 0..<max(0, Int(count)) { unrecognized.append(try body.string()) }
            message = .negotiate(version: version, unrecognized: unrecognized)

        case 0x6E: message = .noData

        case 0x41:
            let process = try body.integer(Int32.self)
            let channel = try body.string()
            message = .notification(process: process, channel: channel, payload: try body.string())

        case 0x74:
            let count = try body.integer(Int16.self)
            var kinds: [PostgreSQL.Wire.Kind] = []
            for _ in 0..<max(0, Int(count)) { kinds.append(PostgreSQL.Wire.Kind(try body.integer(UInt32.self))) }
            message = .parameters(kinds)

        case 0x53:
            let name = try body.string()
            message = .parameter(PostgreSQL.Wire.Parameter(name: name, value: try body.string()))

        case 0x31: message = .parseComplete
        case 0x73: message = .portalSuspended

        case 0x5A:
            let byte = try body.byte()
            guard let transaction = PostgreSQL.Wire.Transaction(status: byte) else {
                throw .malformed("the transaction status \(byte)")
            }
            message = .ready(transaction)

        case 0x54:
            let count = try body.integer(Int16.self)
            var columns: [PostgreSQL.Wire.Column] = []
            for _ in 0..<max(0, Int(count)) {
                let name = try body.string()
                let table = try body.integer(UInt32.self)
                let attribute = try body.integer(Int16.self)
                let kind = PostgreSQL.Wire.Kind(try body.integer(UInt32.self))
                let size = try body.integer(Int16.self)
                let modifier = try body.integer(Int32.self)
                columns.append(
                    PostgreSQL.Wire.Column(
                        name: name,
                        table: table,
                        attribute: attribute,
                        kind: kind,
                        size: size,
                        modifier: modifier,
                        format: try body.format()
                    )
                )
            }
            message = .columns(columns)

        default: throw .type(type)
        }
        try body.end()
        return message
    }
}

extension PostgreSQL.Wire.Body {
    fileprivate mutating func format() throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Format {
        let code = try integer(Int16.self)
        guard let format = PostgreSQL.Wire.Format(code: code) else { throw .malformed("the format \(code)") }
        return format
    }

    fileprivate mutating func copyFormat() throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Format {
        let code = try byte()
        guard let format = PostgreSQL.Wire.Format(code: Int16(code)) else { throw .malformed("the copy format \(code)") }
        return format
    }

    fileprivate mutating func formats() throws(PostgreSQL.Wire.Error) -> [PostgreSQL.Wire.Format] {
        let count = try integer(Int16.self)
        var formats: [PostgreSQL.Wire.Format] = []
        for _ in 0..<max(0, Int(count)) { formats.append(try format()) }
        return formats
    }

    fileprivate mutating func handle() throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Handle {
        let kind = try byte()
        let name = try string()
        switch kind {
        case 0x53: return .statement(name)
        case 0x50: return .portal(name)
        default: throw .malformed("the object \(kind) to describe or close")
        }
    }

    fileprivate mutating func fields() throws(PostgreSQL.Wire.Error) -> [PostgreSQL.Wire.Field.Value] {
        var fields: [PostgreSQL.Wire.Field.Value] = []
        while true {
            let code = try byte()
            if code == 0 { return fields }
            fields.append(PostgreSQL.Wire.Field.Value(PostgreSQL.Wire.Field(code), try string()))
        }
    }

    fileprivate mutating func authentication() throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Backend.Authentication {
        let code = try integer(Int32.self)
        switch code {
        case 0: return .ok
        case 3: return .cleartext
        case 5: return .md5(salt: try bytes(4))
        case 7: return .gss
        case 8: return .gssContinue(rest())
        case 9: return .sspi
        case 11: return .saslContinue(rest())
        case 12: return .saslFinal(rest())

        case 10:
            var mechanisms: [String] = []
            while true {
                let mechanism = try string()
                if mechanism.isEmpty { return .sasl(mechanisms) }
                mechanisms.append(mechanism)
            }

        default: throw .malformed("the authentication request \(code)")
        }
    }
}

extension PostgreSQL.Wire.Reader: Swift.Equatable {}
extension PostgreSQL.Wire.Reader: Swift.Hashable {}
