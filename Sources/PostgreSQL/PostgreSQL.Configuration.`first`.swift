internal import IETF_RFC_3986
public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    public static func first(
        of addresses: [Swift.String?],
        defaultMode: TLS.Mode = .disabled
    ) throws(Error) -> (configuration: Self, index: Int) {
        for (index, address) in addresses.enumerated() {
            guard let address, !address.isEmpty else { continue }
            let uri: IETF.RFC.`3986`.URI
            do {
                uri = try IETF.RFC.`3986`.URI(address)
            } catch {
                throw .invalidURI(error)
            }
            return (try Self(uri, defaultMode: defaultMode), index)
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
            self = try Self.first(of: [address]).configuration
            return
        }
        let values = environment ?? Self.environment
        do throws(Error) {
            self = try Self.first(of: variables.map { values[$0] }, defaultMode: .required).configuration
        } catch {
            guard error == .noAddress else { throw error }
            return nil
        }
    }
}
