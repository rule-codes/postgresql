import IETF_RFC_4122
import SQL
import SQL_Macros

extension `UUID Tests` {
    enum Fixtures {
        @Table("users")
        struct User {
            let id: IETF.RFC.`4122`.UUID
            let name: String
            let referrerID: IETF.RFC.`4122`.UUID?
        }
    }
}
