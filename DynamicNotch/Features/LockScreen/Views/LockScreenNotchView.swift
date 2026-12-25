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
    
    private var isNotchlessLeadingPadding: CGFloat {
        isCompactFaceIDActive ? 12 : 8
    }
    
    private var leadingPadding: CGFloat {
        isCompactFaceIDActive ? 19 : 14
    }
    
    var compactLeadingPadding: CGFloat? {
        isNotchlessScreen ? isNotchlessLeadingPadding : leadingPadding
    }

    var compactTrailingPadding: CGFloat? {
        isNotchlessScreen ? 6 : 14
    }

    var compactLeading: some View {
        Image(systemName: isUnlocked ? "lock.open.fill" : "lock.fill")
            .font(.system(size: isNotchlessScreen ? 14 : 16, weight: .medium))
            .foregroundStyle(.white)
            .scaleEffect(isCompactFaceIDActive ? 1.4 : 1.0)
            .id(isCompactFaceIDActive)
            .transition(.blurAndFade.animation(.spring(response: 0.6)))
    }

    var compactTrailing: some View {
        if isCompactFaceIDActive {
            ScanAnimationView(media: scanMedia, tintColor: headlineColor)
                .frame(width: isNotchlessScreen ? 28 : 32, height: isNotchlessScreen ? 28 : 32)
                .transition(.blurAndFade.combined(with: .opacity).animation(.spring(response: 0.6)))
        }
    }

    @ViewBuilder
    var minimal: some View {
        if isCompactFaceIDActive {
            ScanAnimationView(media: scanMedia, tintColor: headlineColor)
                .frame(width: 22, height: 22)
                .transition(.blurAndFade.combined(with: .opacity).animation(.spring(response: 0.6)))
        } else {
            Image(systemName: isUnlocked ? "lock.open.fill" : "lock.fill")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .transition(.blurAndFade.combined(with: .opacity).animation(.spring(response: 0.6)))
        }
    }

    var body: some View {
        compactBody
    }
}
