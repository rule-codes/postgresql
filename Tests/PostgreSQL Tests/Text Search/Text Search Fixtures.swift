import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros

extension `Search Tests` {
    enum Fixtures {
        @Table("documents")
        struct Document {
            let id: Int
            var title: String
            var body: String?
            var search: PostgreSQL.Search.Vector
        }
    }
}
