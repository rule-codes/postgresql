import SQL
import SQL_Macros

extension `Returning Tests` {
    enum Fixtures {
        @Table("notes")
        struct Note {
            let id: Int
            var body: String
        }
    }
}
