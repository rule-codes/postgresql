extension String {
    func escaped(_ marks: [UInt8], by escape: UInt8) -> String {
        String(decoding: utf8.flatMap { marks.contains($0) ? [escape, $0] : [$0] }, as: UTF8.self)
    }
}
