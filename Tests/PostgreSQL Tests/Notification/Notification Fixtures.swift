import Byte
import IETF_RFC_9562
import SQL
import SQL_Macros
import Time

extension `Notification Tests` {
    enum Fixtures {
        @Table("events")
        struct Event: Equatable, Sendable {
            let id: Int
            var title: String
            var happenedAt: Time.Instant
            var reference: IETF.RFC.`9562`.UUID?
            var payload: [Byte]
            var isPublic: Bool
            var weight: Double?
        }
    }
}
