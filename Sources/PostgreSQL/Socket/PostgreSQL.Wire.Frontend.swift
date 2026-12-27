#if Socket && !os(Windows)
    internal import Byte
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire

    extension PostgreSQL.Wire.Frontend {
        func fits(in limit: Int) -> Bool {
            var room = limit
            func takes(_ count: Int) -> Bool {
                guard count <= room else { return false }
                room &-= count
                return true
            }
            switch self {
            case .startup(_, let parameters): return parameters.allSatisfy { takes($0.name.utf8.count) && takes($0.value.utf8.count) }
            case .password(let text), .query(let text), .copyFail(let text): return takes(text.utf8.count)
            case .saslInitial(_, let data): return takes(data?.count ?? 0)
            case .saslResponse(let data), .gssResponse(let data), .copyData(let data): return takes(data.count)
            case .parse(_, let query, _): return takes(query.utf8.count)
            case .bind(_, _, _, let values, _): return values.allSatisfy { takes(8) && takes($0?.count ?? 0) }
            default: return true
            }
        }
    }
#endif
