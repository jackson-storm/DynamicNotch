//
//  NotchTransitionBuilder.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 11/10/26.
//

import SwiftUI

enum NotchTransitionBuilder {
    static func build(
        notchWidth: CGFloat,
        notchHeight: CGFloat,
        baseWidth: CGFloat,
        baseHeight: CGFloat,
        isDynamicIsland: Bool,
        isExpandedPresentation: Bool,
        animations: NotchAnimations,
        showAnimation: Animation? = nil,
        hideAnimation: Animation? = nil
    ) -> AnyTransition {
        let expandedTransition = AnyTransition.notchExpanded(
            notchHeight: notchHeight,
            baseHeight: baseHeight,
            isNotchlessScreen: isDynamicIsland
        )
        let compactTransition = AnyTransition.notchCompact(
            notchWidth: notchWidth,
            notchHeight: notchHeight,
            baseWidth: baseWidth,
            baseHeight: baseHeight,
            isNotchlessScreen: isDynamicIsland
        )

        if isExpandedPresentation {
            return .asymmetric(
                insertion: expandedTransition.animation(showAnimation ?? animations.expandLiveActivity),
                removal: expandedTransition.animation(hideAnimation ?? animations.collapseLiveActivity)
            )
        } else {
            return .asymmetric(
                insertion: compactTransition.animation(showAnimation ?? animations.showLiveActivity),
                removal: compactTransition.animation(hideAnimation ?? animations.hideLiveActivity)
            )
        }
    }
}
