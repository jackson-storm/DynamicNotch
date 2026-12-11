//
//  HotspotNotch.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 2/27/26.
//

import SwiftUI

struct HotspotActiveContent: NotchContentProtocol, DynamicIslandCustomizable {
    let id = NotchContentRegistry.Wifi.hotspot.id
    let settingsViewModel: SettingsViewModel
    var wifiViewModel: WifiViewModel? = nil
    
    var appearanceStyle: HotspotAppearanceStyle { settingsViewModel.connectivity.hotspotAppearanceStyle}
    var priority: Int { NotchContentRegistry.Wifi.hotspot.priority }
    var supportsMinimalPresentation: Bool { true }
    var strokeColor: Color {.green.opacity(0.3)}
    
    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        let extraWidth: CGFloat = appearanceStyle == .battery ? 100 : 80
        return .init(width: baseWidth + extraWidth, height: baseHeight)
    }
    
    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        let extraWidth: CGFloat = appearanceStyle == .battery ? 85 : 60
        return .init(width: baseWidth + extraWidth, height: baseHeight)
    }
    
    @MainActor
    func compactView() -> AnyView {
        AnyView(
            HotspotActiveNotchView(
                style: appearanceStyle,
                wifiViewModel: wifiViewModel,
                batteryLevel: wifiViewModel?.hotspotBatteryLevel
            )
        )
    }
}
