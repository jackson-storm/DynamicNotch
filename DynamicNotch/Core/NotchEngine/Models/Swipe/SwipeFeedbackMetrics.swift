//
//  NotchSwipe.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 6/24/26.
//

import SwiftUI

enum SwipeFeedbackMetrics {
    static let restoreHeightExpansion: CGFloat = 8
    
    static let verticalExpandHeightFactor: CGFloat = 0.04
    static let verticalExpandMinimumHeight: CGFloat = 4
    static let verticalExpandMaximumHeight: CGFloat = 8
    
    static let collapsedDismissWidthFactor: CGFloat = 0.22
    static let collapsedDismissMinimumWidth: CGFloat = 34
    static let collapsedDismissMaximumWidth: CGFloat = 56

    static let horizontalExpandWidthFactor: CGFloat = 0.09
    static let horizontalExpandMinimumWidth: CGFloat = 14
    static let horizontalExpandMaximumWidth: CGFloat = 22

    static let expandedHorizontalExpandWidthFactor: CGFloat = 0.04
    static let expandedHorizontalExpandMinimumWidth: CGFloat = 6
    static let expandedHorizontalExpandMaximumWidth: CGFloat = 12
    
    static let expandedDismissHeightFactor: CGFloat = 0.20
    static let expandedDismissMinimumHeight: CGFloat = 16
    static let expandedDismissMaximumHeight: CGFloat = 36
    
    static let dismissBlurRadius: CGFloat = 10
    static let restoreBlurRadius: CGFloat = 0
    
    static let dismissOpacityReduction: Double = 0.2
    static let restoreOpacityReduction: Double = 0
    
    static let swipeCornerRadiusExpansion: CGFloat = 6
}
