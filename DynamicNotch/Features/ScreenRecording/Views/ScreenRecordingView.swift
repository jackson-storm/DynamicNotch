//
//  ScreenRecordingView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/30/26.
//

import SwiftUI

struct ScreenRecordingView: NotchCompactView {
    var style: ScreenRecordingStyle = .detailed
    
    @ObservedObject var viewModel: ScreenRecordingViewModel
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @State private var isBlinking = false

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 7 : 16 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 7 : 16 }

    var compactLeading: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 14, height: 14)
            .opacity(isBlinking ? 0.5 : 1)
    }

    var compactTrailing: some View {
        if style == .detailed {
            Text(viewModel.formattedDuration)
                .font(.system(size: 14, design: .rounded))
                .foregroundStyle(.red)
                .monospacedDigit()
        }
    }

    var minimal: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 14, height: 14)
            .opacity(isBlinking ? 0.5 : 1)
    }

    var body: some View {
        compactBody
            .onAppear {
                withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                    isBlinking = true
                }
            }
            .onDisappear {
                isBlinking = false
            }
    }
}
