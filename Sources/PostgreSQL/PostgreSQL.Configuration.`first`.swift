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
    ) throws(Error) {
        if let address {
            guard !address.isEmpty else { throw .noAddress }
            try self.init(reading: address, defaultMode: .disabled)
            return
        }
        let values = environment ?? Self.environment
        for name in variables {
            guard let value = values[name], !value.isEmpty else { continue }
            try self.init(reading: value, defaultMode: .required)
            return
        }
        return nil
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
