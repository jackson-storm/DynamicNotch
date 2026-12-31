//
//  BluetoothCompactNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI

struct BluetoothCompactNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) var isNotchlessScreen
    
    @ObservedObject var bluetoothViewModel: BluetoothViewModel
    @ObservedObject var settings: ConnectivitySettingsStore
    
    private var batteryIndicatorStyle: BluetoothBatteryIndicatorStyle {
        settings.bluetoothBatteryIndicatorStyle
    }
    
    private var isBatteryStrokeActive: Bool {
        settings.isBluetoothBatteryStrokeEnabled
    }
    
    private var clampedLevel: Int? {
        bluetoothViewModel.batteryLevel.map { max(0, min(100, $0)) }
    }
    
    private func tint(for level: Int) -> Color {
        if level < 20 { return .red }
        if level < 50 { return .yellow }
        return .green
    }

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 4 : 15 }
    var compactTrailingPadding: CGFloat? { compactTrailingBasePadding }
    
    var compactLeading: some View {
        Image(systemName: bluetoothViewModel.deviceType.sfSymbol)
            .font(.system(size: 18))
    }

    var compactTrailing: some View {
        switch batteryIndicatorStyle {
        case .circle:
            BluetoothBatteryIndicatorView(
                batteryLevel: bluetoothViewModel.batteryLevel,
                circleSize: CircleIndicatorMetrics.compactSize(isNotchlessScreen: isNotchlessScreen),
                circleLineWidth: CircleIndicatorMetrics.compactLineWidth,
                usesTintedTrackStroke: isBatteryStrokeActive
            )
            
        case .percent:
            if let clampedLevel {
                Text("\(String(describing: clampedLevel))%")
                    .foregroundStyle(tint(for: clampedLevel).gradient)
            } else {
                Text("---")
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }
    
    private var compactTrailingBasePadding: CGFloat {
        switch settings.bluetoothBatteryIndicatorStyle {
        case .circle:
            CircleIndicatorMetrics.compactTrailingPadding(isNotchlessScreen: isNotchlessScreen)
        case .percent:
            isNotchlessScreen ? 7 : 16
        }
    }
}
