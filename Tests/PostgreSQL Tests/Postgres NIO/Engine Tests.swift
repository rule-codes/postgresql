#if PostgresNIO && !os(Windows)
    import Testing

    @Suite struct `Engine Tests` {}
#endif
