public import File_System
public import IETF_RFC_3986
internal import IETF_RFC_4007

extension PostgreSQL.Configuration {
    public enum Host: Sendable, Hashable {
        case network(IETF.RFC.`3986`.URI.Host)

        case socket(File.Directory)
    }
}

extension PostgreSQL.Configuration.Host {
    public init(_ text: some StringProtocol) throws(PostgreSQL.Configuration.Error) {
        let text = Swift.String(text)
        if text.hasPrefix("/") {
            do {
                self = .socket(try File.Directory(validating: text))
            } catch {
                throw .invalidHost(text)
            }
            return
        }
        let bracketed = text.contains(":") && !text.hasPrefix("[") ? "[" + text + "]" : text
        do {
            self = .network(try IETF.RFC.`3986`.URI.Host(bracketed))
        } catch {
            throw .invalidHost(text)
        }
    }
}

extension PostgreSQL.Configuration.Host: ExpressibleByStringLiteral {
    public init(stringLiteral value: Swift.String) {
        do throws(PostgreSQL.Configuration.Error) {
            try self.init(value)
        } catch {
            preconditionFailure("\(error)")
        }
    }
}

extension PostgreSQL.Configuration.Host: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .network(.ipv4(let address)): "\(address)"
        case .network(.ipv6(let address)): "\(address.address)"
        case .network(.registeredName(let name)): name
        case .socket(let directory): "\(directory)"
        }
    }
}
