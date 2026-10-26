// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedCore
import MeltedDesignSystem

import MeltedRendering

public struct ReadingDocumentView: View {
    let item: Briefing
    let compact: Bool
    let scale: Double
    let mutating: Bool
    let termName: (String?) -> String
    let toggleSaved: () -> Void
    let openSource: (URL) -> Void
    @State private var evidenceOpen = false
    public init(item: Briefing, compact: Bool, scale: Double, mutating: Bool,
                termName: @escaping (String?) -> String, toggleSaved: @escaping () -> Void,
                openSource: @escaping (URL) -> Void) {
        self.item = item; self.compact = compact; self.scale = scale; self.mutating = mutating
        self.termName = termName; self.toggleSaved = toggleSaved; self.openSource = openSource
    }
    private var inset: CGFloat {
        #if os(iOS)
        MeltedMobileLayout.contentInset
        #else
        compact ? MeltedReading.compactInset : MeltedReading.contentInset
        #endif
    }
    private var topInset: CGFloat {
        #if os(macOS)
        // Compact readers already have a return action above the document.
        compact ? MeltedReading.headingBodySpacing : inset
        #else
        inset
        #endif
    }
    @ScaledMetric(relativeTo: .body) private var readingSize = MeltedType.reading
    private var bodyScale: Double {
        #if os(iOS)
        scale * readingSize / MeltedType.reading
        #else
        scale
        #endif
    }
    public var body: some View {
        ScrollViewReader { proxy in
            MeltedScrollView {
                VStack(alignment: .leading, spacing: MeltedReading.sectionSpacing) {
                    ReadingHeader(item: item, scale: scale, mutating: mutating, toggleSaved: toggleSaved).id("reading-top")
                    ReadingMarkdown(item.markdown, scale: bodyScale)
                    ReadingMetadata(item: item, termName: termName, evidenceOpen: $evidenceOpen, openSource: openSource)
                }
                .padding([.horizontal, .bottom], inset)
                .padding(.top, topInset)
                .frame(maxWidth: MeltedLayout.readingMaximum, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .onChange(of: item.id) { _, _ in evidenceOpen = false; proxy.scrollTo("reading-top", anchor: .top) }
        }
    }
}
