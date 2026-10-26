// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Stable identities keep async arrivals and pagination from changing the meaning
/// of the keyboard selection.
enum SearchPaletteEntry: Hashable {
    case term(String)
    case content(String)
    case more
    case retry

    static func moved(from selection: Self?, by offset: Int, in entries: [Self]) -> Self? {
        guard !entries.isEmpty else { return nil }
        let current = selection.flatMap { entries.firstIndex(of: $0) } ?? (offset > 0 ? -1 : entries.count)
        return entries[max(0, min(entries.count - 1, current + offset))]
    }
}
