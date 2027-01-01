//
//  NowPlayingMinimalNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI

struct NowPlayingMinimalNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) var isNotchlessScreen
    @ObservedObject var nowPlayingViewModel: NowPlayingViewModel
    @ObservedObject var settings: MediaAndFilesSettingsStore
    
    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 7 : 19 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 9 : 21 }
    
    var compactLeading: some View {
        ArtworkView(
            nowPlayingViewModel: nowPlayingViewModel,
            width: isNotchlessScreen ? 20 : 22,
            height: isNotchlessScreen ? 20 : 22,
            cornerRadius: 5,
            usesFlipAnimation: true
        )
    }
    
    var compactTrailing: some View {
        LightweightNowPlayingEqualizerView(
            isPlaying: resolvedSnapshot.isPlaying,
            colors: [
                nowPlayingViewModel.artworkPalette.equalizerHighlightColor,
                nowPlayingViewModel.artworkPalette.equalizerBaseColor
            ],
            artworkData: resolvedSnapshot.artworkData,
            barHeight: isNotchlessScreen ? 16 : 18,
            barWidth: 2.1
        )
        .frame(width: 18, height: 18)
    }

    var minimal: some View {
        ArtworkView(
            nowPlayingViewModel: nowPlayingViewModel,
            width: 18,
            height: 18,
            cornerRadius: 5,
            usesFlipAnimation: true
        )
    }
    
    private var resolvedSnapshot: NowPlayingSnapshot {
        nowPlayingViewModel.snapshot ?? NowPlayingSnapshot(
            title: "Nothing Playing",
            artist: "Nothing artists",
            album: "",
            duration: 0,
            elapsedTime: 0,
            playbackRate: 0,
            artworkData: nil,
            refreshedAt: .now
        )
    }
}
