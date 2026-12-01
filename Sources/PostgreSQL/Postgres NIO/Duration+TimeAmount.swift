#if PostgresNIO && !os(Windows)
    internal import NIOCore

    extension TimeAmount {
        /// `duration` in the engine's unit, nanoseconds; the longest one there is for a duration longer than that.
        init(_ duration: Duration) {
            let (seconds, attoseconds) = duration.components
            let (nanoseconds, overflow) = seconds.multipliedReportingOverflow(by: 1_000_000_000)
            self = .nanoseconds(overflow ? .max : nanoseconds &+ attoseconds / 1_000_000_000)
        }
    }
#endif
