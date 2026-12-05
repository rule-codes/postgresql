import SQL
import SQL_Macros

extension `Text Tests` {
    enum Fixtures {
        @Table("people")
        struct Person {
            let id: Int
            let name: String
            let nickname: String?
        }
    }
}
