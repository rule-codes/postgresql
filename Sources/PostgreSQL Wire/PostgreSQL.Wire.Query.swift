public import Byte

extension PostgreSQL.Wire {
    public struct Query: Sendable {
        public private(set) var state: State

        public init() {
            self.state = .ready
        }
    }
}

extension PostgreSQL.Wire.Query {
    public mutating func simple(_ query: String) throws(Failure) -> [PostgreSQL.Wire.Frontend] {
        guard state == .ready else { throw .busy(state) }
        state = .running
        return [.query(query)]
    }

    public mutating func extended(
        _ query: String,
        kinds: [PostgreSQL.Wire.Kind],
        formats: [PostgreSQL.Wire.Format],
        values: [[Byte]?],
        results: [PostgreSQL.Wire.Format]
    ) throws(Failure) -> [PostgreSQL.Wire.Frontend] {
        guard state == .ready else { throw .busy(state) }
        state = .running
        return [
            .parse(statement: "", query: query, kinds: kinds),
            .bind(portal: "", statement: "", formats: formats, values: values, results: results),
            .describe(.portal("")),
            .execute(portal: "", limit: 0),
            .sync,
        ]
    }

    public mutating func extended(
        _ query: String,
        values: [PostgreSQL.Wire.Value],
        results: PostgreSQL.Wire.Format = .binary
    ) throws(Failure) -> [PostgreSQL.Wire.Frontend] {
        try extended(
            query,
            kinds: values.map(\.kind),
            formats: values.map(\.format),
            values: values.map(\.bytes),
            results: [results]
        )
    }

    public mutating func messages(_ messages: [PostgreSQL.Wire.Frontend]) throws(Failure) -> [PostgreSQL.Wire.Frontend] {
        guard state == .ready else { throw .busy(state) }
        state = .running
        return messages
    }

    public func copy(_ data: [Byte]) throws(Failure) -> PostgreSQL.Wire.Frontend {
        guard state == .copyIn else { throw .busy(state) }
        return .copyData(data)
    }

    public mutating func finish(failing reason: String? = nil) throws(Failure) -> PostgreSQL.Wire.Frontend {
        guard state == .copyIn else { throw .busy(state) }
        state = .running
        guard let reason else { return .copyDone }
        return .copyFail(reason)
    }

    public mutating func receive(_ message: PostgreSQL.Wire.Backend) throws(Failure) -> Event {
        switch message {
        case .notice(let fields): return .notice(fields)
        case .notification(let process, let channel, let payload): return .notification(process: process, channel: channel, payload: payload)
        case .parameter(let parameter): return .parameter(parameter)
        default: break
        }
        switch (state, message) {
        case (_, .error(let fields)):
            state = .failed
            return .failed(fields)

        case (.ready, _):
            throw .unexpected(message)

        case (_, .ready(let transaction)):
            state = .ready
            return .ready(transaction)

        case (.failed, _):
            throw .unexpected(message)

        case (.copyOut, .copyData(let data)): return .copyData(data)

        case (.copyOut, .copyDone):
            state = .running
            return .copyDone

        case (.copyIn, _), (.copyOut, _):
            throw .unexpected(message)

        case (.running, .parseComplete): return .parsed
        case (.running, .bindComplete): return .bound
        case (.running, .closeComplete): return .closed
        case (.running, .parameters(let kinds)): return .parameters(kinds)
        case (.running, .columns(let columns)): return .columns(columns)
        case (.running, .noData): return .noData
        case (.running, .row(let values)): return .row(values)
        case (.running, .commandComplete(let tag)): return .complete(tag)
        case (.running, .emptyQuery): return .empty
        case (.running, .portalSuspended): return .suspended
        case (.running, .functionResult(let value)): return .result(value)

        case (.running, .copyIn(let format, let columns)):
            state = .copyIn
            return .copyIn(format: format, columns: columns)

        case (.running, .copyOut(let format, let columns)):
            state = .copyOut
            return .copyOut(format: format, columns: columns)

        case (.running, _):
            throw .unexpected(message)
        }
    }
}

extension PostgreSQL.Wire.Query: Swift.Equatable {}
extension PostgreSQL.Wire.Query: Swift.Hashable {}
