#if Socket && os(Linux)
    import Kernel_Memory_Allocation
    import PostgreSQL_SQL

    extension PostgreSQL.Fill.Growth {
        enum Outcome {
            case counted(Memory.Allocation.Count)
            case refused(String)
        }
    }
#endif
