// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedCore
import MeltedDesignSystem

struct SearchResultRow: View {
    let item: Briefing
    let category: String
    let highlighted: Bool
    let hovered: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = MeltedPalette(scheme)
        VStack(alignment: .leading, spacing: 4) {
            Text(item.title)
                .font(.system(size: MeltedType.row, weight: .semibold))
                .foregroundStyle(palette.text)
                .lineLimit(2)
            if !item.summary.isEmpty {
                Text(item.summary)
                    .font(.system(size: MeltedType.metadata))
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
            }
            HStack {
                if !category.isEmpty { Text(category) }
                Spacer()
                Text(item.updatedAt, format: .dateTime.year().month().day())
            }
            .font(.system(size: MeltedType.metadata))
            .foregroundStyle(palette.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(highlighted || hovered ? palette.selection : .clear,
                    in: RoundedRectangle(cornerRadius: MeltedReading.cornerRadius))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("打开内容：\(item.title)")
        .accessibilityValue(item.state.read ? "已读" : "未读")
        .accessibilityAddTraits(highlighted ? .isSelected : [])
    }
}
