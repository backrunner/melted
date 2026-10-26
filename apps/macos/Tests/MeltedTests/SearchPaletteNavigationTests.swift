// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import Melted

@Test func keyboardSearchTraversesContentSuggestionsAndPaginationWithoutIDCollisions() {
    let entries: [SearchPaletteEntry] = [.content("same-id"), .content("second"), .more, .term("same-id")]
    #expect(SearchPaletteEntry.moved(from: nil, by: 1, in: entries) == .content("same-id"))
    #expect(SearchPaletteEntry.moved(from: .content("same-id"), by: 1, in: entries) == .content("second"))
    #expect(SearchPaletteEntry.moved(from: .content("second"), by: 1, in: entries) == .more)
    #expect(SearchPaletteEntry.moved(from: nil, by: -1, in: entries) == .term("same-id"))
    #expect(SearchPaletteEntry.moved(from: .term("same-id"), by: -1, in: entries) == .more)
    #expect(SearchPaletteEntry.moved(from: .content("same-id"), by: -1, in: entries) == .content("same-id"))
    #expect(SearchPaletteEntry.moved(from: .content("removed"), by: 1, in: []) == nil)
}
