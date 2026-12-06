#if PostgresNIO && !os(Windows)
    package import ISO_9075_Foundation
    package import Kernel_Core
    package import PostgreSQL_SQL

    extension PostgreSQL {
        /// How a scratch database is named: `scratch_p<process>_<random>`, within PostgreSQL's 63 bytes. The process
        /// ID lets a later run drop the databases of a run that died before it could.
        package enum Scratch {}
    }

    extension PostgreSQL.Scratch {
        static let prefix = "scratch_p"

        /// A new name, carrying the process that runs.
        package static func fresh() -> ISO.`9075`.Identifier {
            let process = ISO.`9945`.Kernel.Process.ID.current
            let random = Swift.String(UInt64.random(in: .min ... .max), radix: 16)
            return ISO.`9075`.Identifier("\(prefix)\(process)_\(random)")
        }

        /// Whether `name` is a scratch database of a process that no longer runs.
        package static func isOrphaned(_ name: Swift.String) -> Bool {
            guard let owner = owner(of: name) else { return false }
            return !ISO.`9945`.Kernel.Process.Kill.exists(owner)
        }

        /// The process a scratch database's name carries, or `nil` for a name that is no scratch database's.
        package static func owner(of name: Swift.String) -> ISO.`9945`.Kernel.Process.ID? {
            guard name.hasPrefix(prefix) else { return nil }
            let digits = name.dropFirst(prefix.count).prefix { $0 != "_" }
            guard let process = Int32(digits), process > 0 else { return nil }
            return ISO.`9945`.Kernel.Process.ID(rawValue: process)
        }
    }
#endif
