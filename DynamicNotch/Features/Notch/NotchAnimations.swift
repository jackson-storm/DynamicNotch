//
//  NotchAnimations.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 3/29/26.
//

import SwiftUI

struct NotchAnimations {
    let hideContent: Animation
    let showContent: Animation
    
    let showLiveActivtyMinimal: Animation
    let expandLiveActivity: Animation
    let collapseLiveActivity: Animation

    let updateContent: Animation
    let stretchReset: Animation
    let strokeVisibility: Animation

    let transitionDelay: TimeInterval
    let queuePacingDelay: TimeInterval

    static let animations: Self = {
        return Self(
            hideContent: .spring(duration: 0.50, bounce: 0.25),
            showContent: .spring(duration: 0.45, bounce: 0.25),
            
            showLiveActivtyMinimal: .spring(duration: 0.6, bounce: 0.4),
            expandLiveActivity: .spring(duration: 0.45, bounce: 0.25),
            collapseLiveActivity: .spring(duration: 0.35),
            
            updateContent: .spring(duration: 0.40),
            stretchReset: .spring(duration: 0.40),
            strokeVisibility: .spring(duration: 0.40),
            
            transitionDelay:  0.33,
            queuePacingDelay: 0.3
        )
    }()
}
