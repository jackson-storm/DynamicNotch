//
//  DownloadProgressIndicatorView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI

struct DownloadProgressIndicatorView: View {
    let progress: Double
    let indicatorStyle: DownloadProgressIndicatorStyle
    let barWidth: CGFloat
    let barHeight: CGFloat
    let circleSize: CGFloat
    let circleLineWidth: CGFloat
    let percentFontSize: CGFloat

    private var clampedProgress: CGFloat {
        max(0.06, min(CGFloat(progress), 1))
    }
    
    var body: some View {
        Group {
            switch indicatorStyle {
            case .percent:
                Text("\(Int((clampedProgress * 100).rounded()))%")
                    .font(.system(size: percentFontSize))
                    .foregroundStyle(Color.accentColor.gradient)

            case .circle:
                CircleIndicatorView(
                    progress: clampedProgress,
                    tint: .accentColor,
                    size: circleSize,
                    lineWidth: circleLineWidth
                )
            }
        }
        .animation(.easeInOut(duration: 0.3), value: clampedProgress)
    }
}
