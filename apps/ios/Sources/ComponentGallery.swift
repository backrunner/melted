// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
#if DEBUG
import SwiftUI
import MeltedDesignSystem
import MeltedRendering

/// Explicit development-only fixture surface; never appears in normal navigation.
struct ComponentGallery: View {
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .body) private var readingSize = MeltedType.reading
    var body: some View {
        MeltedScreen {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    MeltedWordmark()
                    Text("周末阅读与城市散步").meltedFont(.title, weight: .semibold)
                    Text("文化、生活与工作资料，共用清楚的阅读层级").meltedFont(.reading)
                    Text("更新时间 2026年10月20日").meltedFont(.metadata)
                        .foregroundStyle(MeltedPalette(scheme).secondary)
                    ReadingMarkdown("## 出发前确认\n\n保留不确定的信息，给判断留出空间。\n\n- 查询图书馆开放时间\n- 确认活动是否需要预约\n\n```swift\nlet title = \"周末阅读\"\nprint(title)\n```", scale: readingSize / MeltedType.reading)
                    MeltedNotice(title: "部分来源暂时无法访问")
                    Text("没有匹配的内容").meltedFont(.section, weight: .medium)
                }.padding(MeltedMobileLayout.contentInset)
            }.accessibilityIdentifier("component-gallery")
        }.tint(MeltedPalette(scheme).accent)
    }
}

#Preview("浅色") { ComponentGallery().preferredColorScheme(.light) }
#Preview("深色") { ComponentGallery().preferredColorScheme(.dark) }
#Preview("辅助字号") { ComponentGallery().environment(\.dynamicTypeSize, .accessibility5) }
#endif
