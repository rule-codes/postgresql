internal import ISO_9075_Foundation

extension [ISO.`9075`.Fragment?] {
    /// The positional arguments up to the last one given, each missing one replaced by its default.
    func positional(defaults: [ISO.`9075`.Fragment]) -> [ISO.`9075`.Fragment] {
        zip(self, defaults).prefix((lastIndex { $0 != nil } ?? -1) + 1).map { $0 ?? $1 }
    }
}
