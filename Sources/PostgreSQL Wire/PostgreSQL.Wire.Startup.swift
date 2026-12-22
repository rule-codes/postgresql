public import Byte

extension PostgreSQL.Wire {
    public struct Startup: Sendable {
        public let message: Frontend
        public private(set) var state: State

        public init(_ message: Frontend) {
            self.message = message
            self.state = .authenticating
        }

        public init(user: String, database: String? = nil, parameters: [Parameter] = []) {
            self.init(.startup(user: user, database: database, parameters: parameters))
        }
    }
}

extension PostgreSQL.Wire.Startup {
    public mutating func receive(_ message: PostgreSQL.Wire.Backend) throws(Failure) -> Event {
        switch (state, message) {
        case (_, .error(let fields)):
            state = .failed
            throw .refused(fields)

        case (.failed, _), (.ready, _):
            throw .unexpected(message)

        case (_, .notice(let fields)):
            return .notice(fields)

        case (_, .negotiate(let version, let unrecognized)):
            return .negotiated(version: version, unrecognized: unrecognized)

        case (.authenticating, .authentication(let authentication)):
            switch authentication {
            case .ok:
                state = .authenticated
                return .authenticated

            case .cleartext:
                state = .password
                return .password

            case .sasl(let mechanisms):
                state = .sasl
                return .sasl(mechanisms)

            case .md5, .gss, .gssContinue, .sspi, .saslContinue, .saslFinal:
                state = .failed
                throw .unsupported(authentication)
            }

        case (.waiting, .authentication(.saslContinue(let data))):
            state = .challenge
            return .challenge(data)

        case (.waiting, .authentication(.saslFinal(let data))):
            state = .outcome
            return .outcome(data)

        case (.waiting, .authentication(.ok)), (.outcome, .authentication(.ok)):
            state = .authenticated
            return .authenticated

        case (.authenticated, .parameter(let parameter)):
            return .parameter(parameter)

        case (.authenticated, .key(let process, let key)):
            return .key(process: process, key: key)

        case (.authenticated, .ready(let transaction)):
            state = .ready
            return .ready(transaction)

        default:
            state = .failed
            throw .unexpected(message)
        }
    }

    public mutating func password(_ password: String) throws(Failure) -> PostgreSQL.Wire.Frontend {
        guard state == .password else { throw .answer }
        state = .waiting
        return .password(password)
    }

    public mutating func sasl(mechanism: String, data: [Byte]) throws(Failure) -> PostgreSQL.Wire.Frontend {
        guard state == .sasl else { throw .answer }
        state = .waiting
        return .saslInitial(mechanism: mechanism, data: data)
    }

    public mutating func sasl(_ data: [Byte]) throws(Failure) -> PostgreSQL.Wire.Frontend {
        guard state == .challenge else { throw .answer }
        state = .waiting
        return .saslResponse(data)
    }
}

extension PostgreSQL.Wire.Startup: Swift.Equatable {}
extension PostgreSQL.Wire.Startup: Swift.Hashable {}
