//
//  HotspotActiveNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI

struct HotspotActiveNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) var isNotchlessScreen
    @Environment(\.locale) var locale
    @ObservedObject var wifiViewModel: WifiViewModel
    
    let style: HotspotAppearanceStyle
    var batteryLevel: Int? = nil
    
    init(style: HotspotAppearanceStyle, wifiViewModel: WifiViewModel? = nil, batteryLevel: Int? = nil) {
        self.style = style
        self._wifiViewModel = ObservedObject(wrappedValue: wifiViewModel ?? WifiViewModel())
        self.batteryLevel = batteryLevel
    }
    
    private var displayBatteryLevel: Int {
        let level = wifiViewModel.hotspotBatteryLevel ?? batteryLevel
        if let level {
            return max(0, min(100, level))
        }
        return 100
    }
    
    private func tint(for level: Int) -> Color {
        if level < 20 { return .red }
        if level < 50 { return .yellow }
        return .green
    }

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 5 : 14 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 7 : 14 }

    var compactLeading: some View {
        Image(systemName: "personalhotspot")
            .font(.system(size: isNotchlessScreen ? 16 : 18, weight: .semibold))
            .foregroundStyle(.green)
    }

    var compactTrailing: some View {
        switch style {
        case .minimal:
            EmptyView()
        case .detailed:
            Text(locale.dn("notch.focus.on", fallback: "On."))
                .foregroundStyle(.green)
        case .battery:
            Text("\(displayBatteryLevel)%")
                .foregroundStyle(tint(for: displayBatteryLevel).gradient)
        }
    }

    var minimal: some View {
        Image(systemName: "personalhotspot")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.green)
    }

    var body: some View {
        compactBody
            .font(.system(size: isNotchlessScreen ? 13 : 14))
    }
}
