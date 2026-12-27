internal import Byte
internal import IETF_RFC_4648
internal import SQL

extension [Byte] {
    init(bytea text: String) throws(SQL.Query.Decoding.Error) {
        guard text.hasPrefix("\\x"), let bytes = IETF.RFC.`4648`.Base16.decode(text.dropFirst(2)) else {
            throw .dataCorrupted("\(text) as bytea")
        }
        self = bytes
    }
}
