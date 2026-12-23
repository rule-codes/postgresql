#if Socket && os(Linux)
    import Linux_Kernel_Memory_Standard
    import PostgreSQL_SQL

    extension PostgreSQL.Fill.Growth {
        enum Outcome {
            case counted(Linux.Memory.Allocation.Count)
            case refused(String)
        }
    }
#endif
