import SwiftUI

struct HudCompactContentView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    
    let image: String
    let level: Int
    let indicatorStyle: HudIndicatorStyle
    let indicatorTintStyle: HudIndicatorTintStyle
    let showsIndicatorGlow: Bool

    var compactLeadingPadding: CGFloat? { leadingPadding }
    var compactTrailingPadding: CGFloat? { trailingPadding }
    
    var compactLeading: some View {
        Image(systemName: image)
            .font(.system(size: isNotchlessScreen ? 16 : 18))
            .foregroundColor(.white)
            .contentTransition(.symbolEffect)
    }

    var compactTrailing: some View {
        HudLevelIndicatorView(
            level: clampedLevel,
            indicatorStyle: indicatorStyle,
            tintStyle: indicatorTintStyle,
            showsGlow: showsIndicatorGlow,
            barWidth: 50,
            barHeight: 6,
            circleSize: CircleIndicatorMetrics.compactSize(isNotchlessScreen: isNotchlessScreen),
            circleLineWidth: CircleIndicatorMetrics.compactLineWidth
        )
    }
    
    private var trailingPadding: CGFloat {
        let basePadding = indicatorStyle == .circle
            ? CircleIndicatorMetrics.compactTrailingPadding(isNotchlessScreen: isNotchlessScreen)
            : (isNotchlessScreen ? 8 : 19)
        return CGFloat(basePadding)
    }
    
    private var leadingPadding: CGFloat {
        let basePadding = indicatorStyle == .circle ? (isNotchlessScreen ? 5 : 16) : (isNotchlessScreen ? 5 : 16)
        return CGFloat(basePadding)
    }
    
    private var clampedLevel: Int {
        max(0, min(100, level))
    }
}
