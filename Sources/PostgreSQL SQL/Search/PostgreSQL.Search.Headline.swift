public import Cardinal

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
    /// The text written before and after each match: `StartSel`, `StopSel`.
    public struct Selection: Sendable, Hashable {
        /// Written before each match: `StartSel`.
        public var start: String?

        /// Written after each match: `StopSel`.
        public var stop: String?

        public init(start: String? = nil, stop: String? = nil) {
            self.start = start
            self.stop = stop
        }
    }

    /// How many words the excerpt has: `MinWords`, `MaxWords`, `ShortWord`.
    public struct Words: Sendable, Hashable {
        /// The fewest words: `MinWords`.
        public var minimum: Cardinal?

        /// The most words: `MaxWords`.
        public var maximum: Cardinal?

        /// Words this long or shorter are dropped at the start and end of the excerpt: `ShortWord`.
        public var short: Cardinal?

        public init(minimum: Cardinal? = nil, maximum: Cardinal? = nil, short: Cardinal? = nil) {
            self.minimum = minimum
            self.maximum = maximum
            self.short = short
        }
    }

    /// How the excerpt is cut into fragments: `MaxFragments`, `FragmentDelimiter`.
    public struct Fragments: Sendable, Hashable {
        /// The most fragments; with none, the excerpt is not fragmented: `MaxFragments`.
        public var maximum: Cardinal?

        /// The text between two fragments: `FragmentDelimiter`.
        public var delimiter: String?

        public init(maximum: Cardinal? = nil, delimiter: String? = nil) {
            self.maximum = maximum
            self.delimiter = delimiter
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

extension PostgreSQL.Search.Headline {
    // swift-linter:disable:next int public parameter
    // REASON: the deprecated forwarder keeps the old Int signature; init(selection:words:highlightAll:fragments:) replaces it.
    @available(
        *,
        deprecated,
        message: "rewrite: PostgreSQL.Search.Headline(selection: .init(start: $0, stop: $1), words: .init(minimum: $3, maximum: $2, short: $4), highlightAll: $5, fragments: .init(maximum: $6, delimiter: $7))"
    )
    @_disfavoredOverload
    public init(
        startSelection: String? = nil,
        stopSelection: String? = nil,
        maxWords: Int? = nil,
        minWords: Int? = nil,
        shortWord: Int? = nil,
        highlightAll: Bool? = nil,
        maxFragments: Int? = nil,
        fragmentDelimiter: String? = nil
    ) {
        func cardinal(_ value: Int?) -> Cardinal? { value.map { Cardinal(UInt(clamping: $0)) } }
        self.init(
            selection: Selection(start: startSelection, stop: stopSelection),
            words: Words(minimum: cardinal(minWords), maximum: cardinal(maxWords), short: cardinal(shortWord)),
            highlightAll: highlightAll,
            fragments: Fragments(maximum: cardinal(maxFragments), delimiter: fragmentDelimiter)
        )
    }

    @available(*, deprecated, renamed: "selection.start")
    public var startSelection: String? {
        get { selection.start }
        set { selection.start = newValue }
    }

    @available(*, deprecated, renamed: "selection.stop")
    public var stopSelection: String? {
        get { selection.stop }
        set { selection.stop = newValue }
    }

    @available(*, deprecated, message: "rewrite: words.maximum")
    public var maxWords: Int? {
        get { words.maximum.map { Int(clamping: $0) } }
        set { words.maximum = newValue.map { Cardinal(UInt(clamping: $0)) } }
    }

    @available(*, deprecated, message: "rewrite: words.minimum")
    public var minWords: Int? {
        get { words.minimum.map { Int(clamping: $0) } }
        set { words.minimum = newValue.map { Cardinal(UInt(clamping: $0)) } }
    }

    @available(*, deprecated, message: "rewrite: words.short")
    public var shortWord: Int? {
        get { words.short.map { Int(clamping: $0) } }
        set { words.short = newValue.map { Cardinal(UInt(clamping: $0)) } }
    }

    @available(*, deprecated, message: "rewrite: fragments.maximum")
    public var maxFragments: Int? {
        get { fragments.maximum.map { Int(clamping: $0) } }
        set { fragments.maximum = newValue.map { Cardinal(UInt(clamping: $0)) } }
    }

    @available(*, deprecated, renamed: "fragments.delimiter")
    public var fragmentDelimiter: String? {
        get { fragments.delimiter }
        set { fragments.delimiter = newValue }
    }
}
