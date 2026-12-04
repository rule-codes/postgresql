import SQL
import SQL_Macros

extension `Pattern Tests` {
    enum Fixtures {
        @Table("documents")
        struct Document {
            let id: Int
            let title: String
        }
    }
}
