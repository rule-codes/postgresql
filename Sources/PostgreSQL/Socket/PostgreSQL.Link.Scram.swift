#if Socket && !os(Windows)
    internal import Byte
    internal import IETF_RFC_4013
    internal import IETF_RFC_7677
    internal import PostgreSQL_SQL

    extension PostgreSQL.Link {
        struct Scram: Sendable {
            let first: IETF.RFC.`5802`.Message.Client.First
            let password: IETF.RFC.`4013`.Prepared
            var server: IETF.RFC.`5802`.Message.Server.First?
            var final: IETF.RFC.`5802`.Message.Client.Final?
            var keys: IETF.RFC.`5802`.Keys?
        }
    }

    extension PostgreSQL.Link.Scram {
        static let mechanism = IETF.RFC.`7677`.Mechanism.sha256

        init(user: Swift.String, password: Swift.String) throws(PostgreSQL.Error) {
            let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")
            var generator = SystemRandomNumberGenerator()
            let nonce = Swift.String((0..<24).map { _ in letters[Int(generator.next(upperBound: UInt(letters.count)))] })
            do {
                self.first = IETF.RFC.`5802`.Message.Client.First(
                    binding: .unsupported,
                    user: try IETF.RFC.`5802`.Name(user.isEmpty ? "*" : user),
                    nonce: try IETF.RFC.`5802`.Nonce(nonce)
                )
            } catch {
                throw PostgreSQL.Error(kind: .authentication, message: "the SCRAM client-first message: \(error)")
            }
            do {
                self.password = try IETF.RFC.`4013`.Prepared(password, as: .query)
            } catch {
                throw PostgreSQL.Error(kind: .authentication, message: "the SCRAM password, prepared with SASLprep: \(error)")
            }
        }

        var initial: [Byte] { [Byte](utf8: first.text) }

        mutating func answer(_ data: [Byte]) throws(PostgreSQL.Error) -> [Byte] {
            do {
                let server = try IETF.RFC.`5802`.Message.Server.First(Swift.String(decoding: data, as: UTF8.self))
                let keys = try Self.mechanism.keys(password: password, salt: server.salt, iterations: server.iterations)
                let final = try Self.mechanism.final(after: first, server, keys: keys)
                self.server = server
                self.keys = keys
                self.final = final
                return [Byte](utf8: final.text)
            } catch {
                throw PostgreSQL.Error(kind: .authentication, message: "the server's SCRAM challenge: \(error)")
            }
        }

        func verify(_ data: [Byte]) throws(PostgreSQL.Error) {
            guard let server, let final, let keys else {
                throw PostgreSQL.Error(kind: .authentication, message: "a SCRAM outcome came before the challenge")
            }
            let outcome: IETF.RFC.`5802`.Message.Server.Final
            do {
                outcome = try IETF.RFC.`5802`.Message.Server.Final(Swift.String(decoding: data, as: UTF8.self))
            } catch {
                throw PostgreSQL.Error(kind: .authentication, message: "the server's SCRAM outcome: \(error)")
            }
            let exchange = IETF.RFC.`5802`.Exchange(first: first, server: server, final: final)
            guard Self.mechanism.verify(outcome, for: exchange, keys: keys) else {
                throw PostgreSQL.Error(kind: .authentication, message: "the server did not prove that it knows the password")
            }
        }
    }
#endif
