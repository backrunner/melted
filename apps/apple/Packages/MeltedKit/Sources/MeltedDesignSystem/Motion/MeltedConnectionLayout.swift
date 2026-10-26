// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Shared liquid geometry keeps the scrolling form clear of the animated edges.
public enum MeltedConnectionLayout {
    static func ceilingDepth(height: CGFloat, safeAreaTop: CGFloat = 0) -> CGFloat {
        #if os(iOS)
        // The backdrop starts at the physical top edge, behind the status bar/island.
        // Bound its depth on short landscape/keyboard viewports.
        min(safeAreaTop + MeltedMobileLayout.connectionCeilingExtension, height * 0.22)
        #else
        height * 0.035
        #endif
    }

    static func poolDepth(height: CGFloat) -> CGFloat {
        min(MeltedConnection.poolMaximumDepth, height * 0.065)
    }

    public static func contentInsets(height: CGFloat, safeAreaTop: CGFloat = 0) -> EdgeInsets {
        let clearance = MeltedConnection.waveAmplitude + MeltedConnection.animationClearance
        return EdgeInsets(top: ceilingDepth(height: height, safeAreaTop: safeAreaTop) + clearance, leading: 0,
                          bottom: poolDepth(height: height) + clearance, trailing: 0)
    }
}
