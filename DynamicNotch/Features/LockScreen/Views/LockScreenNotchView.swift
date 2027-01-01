//
//  LockScreenNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI

struct LockScreenNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @ObservedObject var lockScreenManager: LockScreenManager
    @ObservedObject var faceIDService: FaceIDService = .shared
    @ObservedObject var settings: FaceIDSettingsStore
        
    var compactLeadingPadding: CGFloat? {
        isNotchlessScreen ? isNotchlessLeadingPadding : leadingPadding
    }

    var compactTrailingPadding: CGFloat? {
        isNotchlessScreen ? 7 : 17
    }

    var compactLeading: some View {
        Image(systemName: image)
            .font(.system(size: fontSize, weight: .medium))
            .foregroundStyle(.white)
            .id(isCompactFaceIDActive)
            .transition(.blurAndFade.animation(.spring(response: 0.6)))
    }

    var compactTrailing: some View {
        if isCompactFaceIDActive {
            ScanAnimationView(media: scanMedia, tintColor: headlineColor)
                .frame(width: 30, height: 30)
        }
    }

    var minimal: some View {
        if isCompactFaceIDActive {
            ScanAnimationView(media: scanMedia, tintColor: headlineColor)
                .frame(width: 22, height: 22)
        } else {
            Image(systemName: image)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
        }
    }
    
    private var isCompactFaceIDActive: Bool {
        settings.presentationStyle == .compact
        && (
            faceIDService.state.isActivelyEvaluating
            || faceIDService.state.isSuccess
            || lockScreenManager.didUnlockWithFaceID
        )
    }
    
    private var isUnlocked: Bool {
        lockScreenManager.didUnlockWithFaceID
        || faceIDService.state.isSuccess
        || !lockScreenManager.isShowingLockPresentation
    }
    
    private var scanMedia: ScanMedia {
        switch faceIDService.state {
        case .idle:
            return .idle
        case .searching:
            return .searching
        case .scanning:
            return .scanning
        case .success:
            return .success
        case .failed:
            return .failure
        }
    }
    
    private var headlineColor: Color {
        switch faceIDService.state {
        case .searching, .scanning, .success:
            return .green
        case .failed:
            return .white.opacity(0.2)
        default:
            return .green
        }
    }
    
    private var image: String {
        isUnlocked ? "lock.open.fill" : "lock.fill"
    }
    
    private var fontSize: CGFloat {
        isNotchlessScreen ?
        (isCompactFaceIDActive ? 20 : 14) :
        (isCompactFaceIDActive ? 22 : 16)
    }
    
    private var isNotchlessLeadingPadding: CGFloat {
        isCompactFaceIDActive ? 10 : 8
    }
    
    private var leadingPadding: CGFloat {
        isCompactFaceIDActive ? 21 : 20
    }
}
