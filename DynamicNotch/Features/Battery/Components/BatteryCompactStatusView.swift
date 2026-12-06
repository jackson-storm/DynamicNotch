import SwiftUI

struct BatteryCompactStatusView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen

    let title: String
    let batteryLevel: Int
    let tint: Color

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 7 : 16 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 6 : 16 }

    var compactLeading: some View {
        Text(verbatim: title)
            .font(.system(size: 14))
            .foregroundColor(.white)
    }

    var compactTrailing: some View {
        HStack(spacing: 6) {
            Text("\(batteryLevel)%")
                .font(.system(size: 14))
                .foregroundStyle(tint.gradient)

            HStack(spacing: 1.5) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: isNotchlessScreen ? 5 : 6, style: .continuous)
                        .fill(tint.opacity(0.3))

                    GeometryReader { geo in
                        let clamped = max(0, min(batteryLevel, 100))
                        let fraction = CGFloat(clamped) / 100
                        let width = fraction * geo.size.width

                        Rectangle()
                            .fill(tint.gradient)
                            .frame(width: max(0, width))
                    }
                }
                .frame(width: isNotchlessScreen ? 26 : 28, height: isNotchlessScreen ? 14 : 16)
                .clipShape(RoundedRectangle(cornerRadius: isNotchlessScreen ? 5 : 6, style: .continuous))

                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(batteryLevel == 100 ? tint.gradient : tint.opacity(0.3).gradient)
                    .frame(width: 2, height: 6)
            }
        }
    }
}
