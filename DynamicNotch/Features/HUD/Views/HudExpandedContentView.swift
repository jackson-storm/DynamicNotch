import SwiftUI

struct HudExpandedContentView: View {
    @Environment(\.notchScale) private var scale
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    
    let image: String
    let level: Int
    let indicatorTintStyle: HudIndicatorTintStyle
    let showsIndicatorGlow: Bool
    
    var body: some View {
        VStack(alignment: .leading) {
            HStack(spacing: 16) {
                Image(systemName: image)
                    .font(.system(size: isNotchlessScreen ? 24 : 26))
                    .foregroundColor(.white)
                    .contentTransition(.symbolEffect)
                
                HudLevelIndicatorView(
                    level: clampedLevel,
                    indicatorStyle: .bar,
                    tintStyle: indicatorTintStyle,
                    showsGlow: showsIndicatorGlow,
                    barWidth: 0,
                    barHeight: 8
                )
            }
        }
        .padding(.top, isNotchlessScreen ? 0 : 25)
        .padding(.leading, isNotchlessScreen ? 20 : 30)
        .padding(.trailing, isNotchlessScreen ? 25 : 40)
    }
    
    private var clampedLevel: Int {
        max(0, min(100, level))
    }
}
