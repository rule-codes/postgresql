#if PostgresNIO && !os(Windows)
    import Testing

    @Suite struct `Live Tests` {}
#endif
