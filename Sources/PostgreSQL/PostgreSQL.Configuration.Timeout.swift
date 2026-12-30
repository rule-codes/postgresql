public import PostgreSQL_SQL
import Product_Macro

extension PostgreSQL.Configuration {
    @Memberwise
    public struct Timeout: Sendable, Hashable {
        public var connect: Duration = .seconds(10)

        public var acquire: Duration = .seconds(30)

        public var statement: Duration = .seconds(30)

        public var cancel: Duration = .seconds(1)

        public var idle: Duration?
    }
}
