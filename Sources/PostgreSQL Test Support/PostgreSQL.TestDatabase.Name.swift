#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import ISO_9075_Call_Level_Interface
    internal import ISO_9945_Kernel_Process

    extension PostgreSQL.TestDatabase {
        /// How a test database is named: `scratch_p<process>_<random>`, within PostgreSQL's 63 bytes. The process ID
        /// lets a later run drop the databases of a run that died before it could (the sweep).
        enum Name {
            static let prefix = "scratch_p"

            static func fresh() -> ISO.`9075`.Identifier {
                let process = ISO.`9945`.Kernel.Process.ID.current.rawValue
                let random = String(UInt64.random(in: .min ... .max), radix: 16)
                return ISO.`9075`.Identifier("\(prefix)\(process)_\(random)")
            }

            /// The process a test database's name carries, or `nil` for a name that is no test database's.
            static func owner(of name: String) -> ISO.`9945`.Kernel.Process.ID? {
                guard name.hasPrefix(prefix) else { return nil }
                let digits = name.dropFirst(prefix.count).prefix { $0 != "_" }
                guard let process = Int32(digits), process > 0 else { return nil }
                return ISO.`9945`.Kernel.Process.ID(rawValue: process)
            }

            /// Whether `name` is a test database of a process that no longer runs.
            static func isOrphaned(_ name: String) -> Bool {
                guard let owner = owner(of: name) else { return false }
                return !ISO.`9945`.Kernel.Process.Kill.exists(owner)
            }
        }
    }
#endif
