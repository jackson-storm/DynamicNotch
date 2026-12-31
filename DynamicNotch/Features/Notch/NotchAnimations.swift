//
//  NotchAnimations.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 3/29/26.
//

import SwiftUI

struct NotchAnimations {
    // MARK: - Notifications & Content Lifecycle
    /// Animation used when collapsing/hiding notch content.
    let updateContent: Animation
    let hideContent: Animation
    /// Animation used when expanding/showing notch content from collapsed state.
    let showContent: Animation
    let showLiveActivtyMinimal: Animation

    // MARK: - Live Activity
    /// Geometry animation when expanding Live Activity from compact to expanded state.
    let expandLiveActivity: Animation
    /// Geometry animation when collapsing Live Activity back to compact or closed state.
    let collapseLiveActivity: Animation

    // MARK: - Gestures & Interactions
    /// Spring animation returning the notch to resting state after swipe/drag stretch.
    let stretchReset: Animation

    // MARK: - Shell Visibility & Stroke
    /// Animation for showing/hiding the decorative border stroke.
    let strokeVisibility: Animation

    // MARK: - Delays
    /// Delay between hiding previous item and displaying next item.
    let transitionDelay: TimeInterval
    /// Minimum pacing delay when processing queue items.
    let queuePacingDelay: TimeInterval

    static let animations: Self = {
        return Self(
            updateContent: .spring(response: 0.48),
            hideContent: .spring(response: 0.52, dampingFraction: 0.76, blendDuration: 0.3),
            showContent: .spring(response: 0.48, dampingFraction: 0.76, blendDuration: 0.3),
            
            showLiveActivtyMinimal: .spring(response: 0.55, dampingFraction: 0.65, blendDuration: 0.3),
            expandLiveActivity: .spring(response: 0.46, dampingFraction: 0.76, blendDuration: 0.3),
            collapseLiveActivity: .spring(response: 0.54, dampingFraction: 0.76, blendDuration: 0.3),
            
            stretchReset: .spring(duration: 0.48),
            strokeVisibility: .spring(duration: 0.48),
            
            transitionDelay: 0.3,
            queuePacingDelay: 0.3
        )
    }()
}
