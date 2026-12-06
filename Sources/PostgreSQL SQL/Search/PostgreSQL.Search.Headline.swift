internal import Cardinal

extension PostgreSQL.Search {
    /// The options of `ts_headline`: how a matched excerpt is marked, how long it is, and how many fragments it has.
    /// An option left `nil` is not written, so PostgreSQL's default applies.
    public struct Headline: Sendable, Hashable {
        /// The text around each match.
        public var selection: Selection

        /// How many words the excerpt has.
        public var words: Words

        /// Whether the whole document is the excerpt: `HighlightAll`.
        public var highlightAll: Bool?

        /// How the excerpt is cut into fragments.
        public var fragments: Fragments

        public init(
            selection: Selection = Selection(),
            words: Words = Words(),
            highlightAll: Bool? = nil,
            fragments: Fragments = Fragments()
        ) {
            self.selection = selection
            self.words = words
            self.highlightAll = highlightAll
            self.fragments = fragments
        }
    }
}

extension PostgreSQL.Search.Headline {
    var text: String? {
        let options = [
            selection.start.map { "StartSel=\(Self.quoted($0))" },
            selection.stop.map { "StopSel=\(Self.quoted($0))" },
            words.maximum.map { "MaxWords=\($0)" },
            words.minimum.map { "MinWords=\($0)" },
            words.short.map { "ShortWord=\($0)" },
            highlightAll.map { "HighlightAll=\($0)" },
            fragments.maximum.map { "MaxFragments=\($0)" },
            fragments.delimiter.map { "FragmentDelimiter=\(Self.quoted($0))" },
        ]
        .compactMap(\.self)
        return options.isEmpty ? nil : options.joined(separator: ", ")
    }

    private static func quoted(_ value: String) -> String {
        "\"" + value.replacing("\"", with: "\"\"") + "\""
    }
}
