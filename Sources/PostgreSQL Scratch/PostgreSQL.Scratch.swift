#if Socket && !os(Windows)
    package import ISO_9075_2
    package import ISO_9945_Kernel_Process
    internal import ISO_9945_Kernel_System
    package import Async_Semaphore
    internal import Cardinal
    package import PostgreSQL_SQL

    extension PostgreSQL {
        package enum Scratch {}
    }

    extension PostgreSQL.Scratch {
        package static let limit = 16

        package static let slots = Async.Semaphore(capacity: Cardinal(UInt(limit)))

        private static let turnstile = Async.Semaphore(capacity: .one)

        private static let whole = Async.Semaphore(capacity: .one)

        package static func take(_ count: Int) async throws(Async.Semaphore.Error) {
            let gate = count == 1 ? turnstile : whole
            try await gate.wait()
            defer { gate.signal() }
            for taken in 0..<count {
                do throws(Async.Semaphore.Error) {
                    try await slots.wait()
                } catch {
                    give(taken)
                    throw error
                }
            }
        }

        package static func give(_ count: Int) {
            for _ in 0..<count { slots.signal() }
        }

        static let prefix = "scratch_h"

        package static let machine: Swift.String = {
            let node = ISO.`9945`.Kernel.Name.current?.node ?? ""
            var hash: UInt32 = 2_166_136_261
            for byte in node.utf8 {
                hash = (hash ^ UInt32(byte)) &* 16_777_619
            }
            let digits = Swift.String(hash, radix: 16)
            return Swift.String(repeating: "0", count: 8 - digits.count) + digits
        }()

        package static func fresh() -> ISO.`9075`.`2`.Identifier {
            let process = ISO.`9945`.Kernel.Process.ID.current
            let random = Swift.String(UInt64.random(in: .min ... .max), radix: 16)
            return ISO.`9075`.`2`.Identifier("\(prefix)\(machine)_p\(process)_\(random)")
        }

        package static func isOrphaned(_ name: Swift.String) -> Bool {
            guard let owner = owner(of: name), owner.machine == machine else { return false }
            return !ISO.`9945`.Kernel.Process.Kill.exists(owner.process)
        }

        package static func owner(
            of name: Swift.String
        ) -> (machine: Swift.String, process: ISO.`9945`.Kernel.Process.ID)? {
            guard name.hasPrefix(prefix) else { return nil }
            let parts = name.dropFirst(prefix.count).split(separator: "_", omittingEmptySubsequences: false)
            guard parts.count == 3, parts[0].count == 8, parts[0].allSatisfy(\.isHexDigit), parts[1].first == "p" else {
                return nil
            }
            guard let process = Int32(parts[1].dropFirst()), process > 0 else { return nil }
            return (Swift.String(parts[0]), ISO.`9945`.Kernel.Process.ID(rawValue: process))
        }
    }
#endif
