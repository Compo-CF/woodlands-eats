import Foundation

/// v3.2: forgiving restaurant search used by Browse, Map and the Siri "find" intent.
///
/// - Case, accent and punctuation insensitive: "chuys" finds "Chuy's", "pho" finds "Phở",
///   "tx bbq" finds "T.X. BBQ".
/// - Searches name, cuisines, signature dishes, area and street address.
/// - Multi-word queries match when EVERY word is found somewhere ("tomball brisket").
/// Pure value logic so it is unit-tested (`SearchMatcherTests`) and mirrored on Android
/// (`data/SearchMatcher.kt`).
enum SearchMatcher {

    /// Lowercased and diacritic-folded. Apostrophes and periods are dropped so they join
    /// words ("Chuy's" -> "chuys", "T.X." -> "tx"); every other non letter/digit becomes a
    /// single space ("Tex-Mex" -> "tex mex").
    static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
        var out = ""
        out.reserveCapacity(folded.count)
        var lastWasSpace = true
        for ch in folded {
            if ch.isLetter || ch.isNumber {
                out.append(ch)
                lastWasSpace = false
            } else if ch == "'" || ch == "\u{2019}" || ch == "." {
                continue
            } else if !lastWasSpace {
                out.append(" ")
                lastWasSpace = true
            }
        }
        if out.hasSuffix(" ") { out.removeLast() }
        return out
    }

    /// The normalized words of a query. Empty for a blank or punctuation-only query.
    static func tokens(_ query: String) -> [String] {
        normalize(query).split(separator: " ").map(String.init)
    }

    /// One searchable string per restaurant.
    static func haystack(for r: Restaurant) -> String {
        var parts: [String] = [r.name]
        parts += r.cuisines.map(\.displayName)
        parts += r.signatureDishes
        parts.append(r.area.displayName)
        parts.append(r.address)
        // The name with spaces squeezed out too, so "bluebonnet" finds "Blue Bonnet Cafe".
        parts.append(normalize(r.name).replacingOccurrences(of: " ", with: ""))
        return normalize(parts.joined(separator: " "))
    }

    /// True when every query word appears in the restaurant's haystack. Blank matches all.
    static func matches(_ r: Restaurant, query: String) -> Bool {
        let words = tokens(query)
        guard !words.isEmpty else { return true }
        return matches(haystack: haystack(for: r), words: words)
    }

    /// Fast path for callers that cache haystacks (RestaurantStore filters ~4.7K rows per keystroke).
    static func matches(haystack: String, words: [String]) -> Bool {
        words.allSatisfy { haystack.contains($0) }
    }

    /// Matches for `query`, best name hits first (exact, prefix, contains), then the rest in
    /// their incoming order. Used by the Siri find intent; Browse keeps its own sort modes.
    static func ranked(_ restaurants: [Restaurant], query: String) -> [Restaurant] {
        let words = tokens(query)
        guard !words.isEmpty else { return restaurants }
        let joined = words.joined(separator: " ")
        func score(_ r: Restaurant) -> Int {
            let name = normalize(r.name)
            if name == joined { return 0 }
            if name.hasPrefix(joined) { return 1 }
            if name.contains(joined) { return 2 }
            return 3
        }
        return restaurants
            .filter { matches($0, query: query) }
            .enumerated()
            .sorted { a, b in
                let sa = score(a.element), sb = score(b.element)
                return sa != sb ? sa < sb : a.offset < b.offset
            }
            .map(\.element)
    }
}
