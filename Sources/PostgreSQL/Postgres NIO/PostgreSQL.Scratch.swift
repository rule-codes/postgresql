#if (PostgresNIO || Socket) && !os(Windows)
    package import ISO_9075
    package import ISO_9945_Kernel_Process
    package import PostgreSQL_Wire

    extension PostgreSQL {
        package enum Scratch {}
    }

    extension PostgreSQL.Scratch {
        static let prefix = "scratch_p"

        package static func fresh() -> ISO.`9075`.Identifier {
            let process = ISO.`9945`.Kernel.Process.ID.current
            let random = Swift.String(UInt64.random(in: .min ... .max), radix: 16)
            return ISO.`9075`.Identifier("\(prefix)\(process)_\(random)")
        }

        package static func isOrphaned(_ name: Swift.String) -> Bool {
            guard let owner = owner(of: name) else { return false }
            return !ISO.`9945`.Kernel.Process.Kill.exists(owner)
        }

        package static func owner(of name: Swift.String) -> ISO.`9945`.Kernel.Process.ID? {
            guard name.hasPrefix(prefix) else { return nil }
            let digits = name.dropFirst(prefix.count).prefix { $0 != "_" }
            guard let process = Int32(digits), process > 0 else { return nil }
            return ISO.`9945`.Kernel.Process.ID(rawValue: process)
        }
    }
#endif
