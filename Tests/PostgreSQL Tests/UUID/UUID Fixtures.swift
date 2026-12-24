import IETF_RFC_9562
import SQL
import SQL_Macros

extension `UUID Tests` {
    enum Fixtures {
        @Table("users")
        struct User {
            let id: IETF.RFC.`9562`.UUID
            let name: String
            let referrerID: IETF.RFC.`9562`.UUID?
        }
    }
}
