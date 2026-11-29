import SwiftUI

struct HudStandardContentView: View {
    @Environment(\.notchScale) private var scale
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    
    let kind: HudPresentationKind
    let level: Int
    let indicatorStyle: HudIndicatorStyle
    let indicatorTintStyle: HudIndicatorTintStyle
    let showsIndicatorGlow: Bool
    
    var body: some View {
        HStack {
            Text(verbatim: kind.title)
                .font(.system(size: 14))
                .foregroundColor(.white)
                .contentTransition(.numericText())
            
            Spacer()
            
            HudLevelIndicatorView(
                level: clampedLevel,
                indicatorStyle: indicatorStyle,
                tintStyle: indicatorTintStyle,
                showsGlow: showsIndicatorGlow,
                barWidth: 50,
                barHeight: 6,
                circleSize: isNotchlessScreen ? 18 : 19,
                circleLineWidth: 3
            )
        }
        .padding(.leading, leadingPadding.scaled(by: scale))
        .padding(.trailing, trailingPadding.scaled(by: scale))
    }
    
    private var trailingPadding: CGFloat {
        let basePadding = indicatorStyle == .circle ? (isNotchlessScreen ? 6 : 15) : (isNotchlessScreen ? 8 : 17)
        return CGFloat(basePadding)
    }
    
    private var leadingPadding: CGFloat {
        let basePadding = indicatorStyle == .circle ? (isNotchlessScreen ? 8 : 16) : (isNotchlessScreen ? 8 : 16)
        return CGFloat(basePadding)
    }
    
    private var clampedLevel: Int {
        max(0, min(100, level))
    }
}
