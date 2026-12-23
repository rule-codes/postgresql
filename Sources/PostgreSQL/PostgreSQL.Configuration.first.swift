internal import IETF_RFC_3986
public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    public static func first(
        of addresses: [Swift.String?],
        defaultMode: TLS.Mode = .disabled
    ) throws(Error) -> (configuration: Self, index: Int) {
        for (index, address) in addresses.enumerated() {
            guard let address, !address.isEmpty else { continue }
            return (try Self(reading: address, defaultMode: defaultMode), index)
        }
        throw .noAddress
    }
}

extension PostgreSQL.Configuration {
    public init?(
        given address: Swift.String?,
        variables: [Swift.String],
        environment: [Swift.String: Swift.String]? = nil
    ) throws(Source.Error) {
        if let address {
            guard !address.isEmpty else { throw Source.Error(source: .given, reason: .noAddress) }
            try self.init(reading: address, defaultMode: .disabled, from: .given)
            return
        }
        let values = environment ?? Self.environment
        for name in variables {
            guard let value = values[name], !value.isEmpty else { continue }
            try self.init(reading: value, defaultMode: .required, from: .variable(name))
            return
        }
        return nil
    }

    private init(reading address: Swift.String, defaultMode: TLS.Mode, from source: Source) throws(Source.Error) {
        do throws(Error) {
            try self.init(reading: address, defaultMode: defaultMode)
        } catch {
            throw Source.Error(source: source, reason: error)
        }
    }

    private init(reading address: Swift.String, defaultMode: TLS.Mode) throws(Error) {
        let uri: IETF.RFC.`3986`.URI
        do {
            uri = try IETF.RFC.`3986`.URI(address)
        } catch {
            throw .invalidURI(error)
        }
        try self.init(uri, defaultMode: defaultMode)
    }
}
