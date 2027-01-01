//
//  NotchAnimations.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 3/29/26.
//

import SwiftUI

struct NotchAnimations {
    // Live Activity
    let showLiveActivity: Animation
    let hideLiveActivity: Animation

    // Temporary notifications
    let showTemporary: Animation
    let hideTemporary: Animation

    // Expanded / compact / minimal
    let expandLiveActivity: Animation
    let expandFromMinimalBubble: Animation
    let collapseLiveActivity: Animation
    let collapseToMinimalBubble: Animation
    let showLiveActivtyMinimal: Animation

    // Fullscreen visibility
    let showFromFullscreen: Animation
    let hideInFullscreen: Animation

    // In-place & chrome
    let updateContent: Animation
    let stretchReset: Animation
    let strokeVisibility: Animation

    let transitionDelay: TimeInterval

    static let animations: Self = {
        return Self(
            showLiveActivity: .bouncy(duration: 0.50),
            hideLiveActivity: .bouncy(duration: 0.50),

            showTemporary: .bouncy(duration: 0.50),
            hideTemporary: .bouncy(duration: 0.50),

            expandLiveActivity: .bouncy(duration: 0.45),
            expandFromMinimalBubble: .bouncy(duration: 0.50),
            
            collapseLiveActivity: .bouncy(duration: 0.50),
            collapseToMinimalBubble: .bouncy(duration: 0.50),
            
            showLiveActivtyMinimal: .spring(duration: 0.70, bounce: 0.3),

            showFromFullscreen: .bouncy(duration: 0.40),
            hideInFullscreen: .bouncy(duration: 0.50),

            updateContent: .bouncy(duration: 0.45),
            stretchReset: .bouncy(duration: 0.50),
            strokeVisibility: .bouncy(duration: 0.45),

            transitionDelay: 0.3
        )
    }()
}
