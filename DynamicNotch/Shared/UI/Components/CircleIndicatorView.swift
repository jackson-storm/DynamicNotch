//
//  CircleIndicatorView.swift
//  DynamicNotch
//
//  Created by Antigravity on 7/5/26.
//

import SwiftUI

enum CircleIndicatorMetrics {
    static func compactSize(isNotchlessScreen: Bool) -> CGFloat {
        isNotchlessScreen ? 18 : 19
    }

    static let compactLineWidth: CGFloat = 3

    static func compactTrailingPadding(isNotchlessScreen: Bool) -> CGFloat {
        isNotchlessScreen ? 6 : 17
    }
}

struct CircleIndicatorView: View {
    let progress: CGFloat
    let size: CGFloat
    let lineWidth: CGFloat
    let trackStrokeColor: Color
    let fillBackground: Color
    let foregroundStyle: AnyShapeStyle
    let glowColor: Color
    let glowRadius: CGFloat
    let glowY: CGFloat

    init(
        progress: CGFloat,
        tint: Color,
        size: CGFloat = CircleIndicatorMetrics.compactSize(isNotchlessScreen: false),
        lineWidth: CGFloat = CircleIndicatorMetrics.compactLineWidth,
        showsGlow: Bool = false
    ) {
        self.progress = progress
        self.size = size
        self.lineWidth = lineWidth
        self.trackStrokeColor = Color.white.opacity(0.16)
        self.fillBackground = Color.white.opacity(0.04)
        self.foregroundStyle = AnyShapeStyle(
            AngularGradient(
                colors: [
                    tint.opacity(0.55),
                    tint,
                    tint.opacity(0.8)
                ],
                center: .center
            )
        )
        self.glowColor = showsGlow ? tint.opacity(0.8) : .clear
        self.glowRadius = showsGlow ? 5 : 0
        self.glowY = 0
    }

    init(
        progress: CGFloat,
        size: CGFloat = CircleIndicatorMetrics.compactSize(isNotchlessScreen: false),
        lineWidth: CGFloat = CircleIndicatorMetrics.compactLineWidth,
        trackStrokeColor: Color = Color.white.opacity(0.16),
        fillBackground: Color = Color.white.opacity(0.04),
        foregroundStyle: AnyShapeStyle,
        glowColor: Color = .clear,
        glowRadius: CGFloat = 0,
        glowY: CGFloat = 0
    ) {
        self.progress = progress
        self.size = size
        self.lineWidth = lineWidth
        self.trackStrokeColor = trackStrokeColor
        self.fillBackground = fillBackground
        self.foregroundStyle = foregroundStyle
        self.glowColor = glowColor
        self.glowRadius = glowRadius
        self.glowY = glowY
    }

    init<S: ShapeStyle>(
        progress: CGFloat,
        size: CGFloat = CircleIndicatorMetrics.compactSize(isNotchlessScreen: false),
        lineWidth: CGFloat = CircleIndicatorMetrics.compactLineWidth,
        trackStrokeColor: Color = Color.white.opacity(0.16),
        fillBackground: Color = Color.white.opacity(0.04),
        foregroundStyle: S,
        glowColor: Color = .clear,
        glowRadius: CGFloat = 0,
        glowY: CGFloat = 0
    ) {
        self.progress = progress
        self.size = size
        self.lineWidth = lineWidth
        self.trackStrokeColor = trackStrokeColor
        self.fillBackground = fillBackground
        self.foregroundStyle = AnyShapeStyle(foregroundStyle)
        self.glowColor = glowColor
        self.glowRadius = glowRadius
        self.glowY = glowY
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(fillBackground)

            Circle()
                .stroke(trackStrokeColor, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    foregroundStyle,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: glowColor, radius: glowRadius, x: 0, y: glowY)
        }
        .frame(width: size, height: size)
    }
}
