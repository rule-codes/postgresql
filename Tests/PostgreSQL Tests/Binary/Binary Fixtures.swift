import Byte
import SQL
import SQL_Macros

extension `Binary Tests` {
    enum Fixtures {
        @Table("attachments")
        struct Attachment {
            let id: Int
            let content: [Byte]
            let digest: String
        }
    }
}
