// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

private struct MeltedTypography: ViewModifier {
    let role: MeltedTextRole
    let weight: Font.Weight
    let scale: CGFloat
    @ScaledMetric private var scaledSize: CGFloat

    init(role: MeltedTextRole, weight: Font.Weight, scale: CGFloat) {
        self.role = role; self.weight = weight; self.scale = scale
        _scaledSize = ScaledMetric(wrappedValue: role.baseSize, relativeTo: role.textStyle)
    }

    func body(content: Content) -> some View {
        #if os(iOS)
        content.font(.system(size: scaledSize * scale, weight: weight))
        #else
        content.font(.system(size: role.baseSize * scale, weight: weight))
        #endif
    }
}

extension View {
    /// iOS follows Dynamic Type; desktop retains the exact generated point sizes.
    public func meltedFont(_ role: MeltedTextRole, weight: Font.Weight = .regular, scale: CGFloat = 1) -> some View {
        modifier(MeltedTypography(role: role, weight: weight, scale: scale))
    }
}
