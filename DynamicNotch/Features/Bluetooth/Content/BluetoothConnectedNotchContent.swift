import SwiftUI

enum BluetoothEvent: Equatable {
    case connected
}

struct BluetoothConnectedNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    let id = NotchContentRegistry.Bluetooth.bluetooth.id
    let bluetoothViewModel: BluetoothViewModel
    let settings: ConnectivitySettingsStore
    let applicationSettings: ApplicationSettingsStore
    
    var priority: Int { NotchContentRegistry.Bluetooth.bluetooth.priority }
    
    var strokeColor: Color {
        guard settings.bluetoothAppearanceStyle.supportsBatteryPresentation,
              settings.isBluetoothBatteryStrokeEnabled,
              let batteryLevel = bluetoothViewModel.batteryLevel else {
            return .white.opacity(0.2)
        }
        return batteryStrokeColor(for: batteryLevel).opacity(0.3)
    }
    
    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        return (
            top: settings.bluetoothAppearanceStyle == .compact ? baseRadius - 2 : 20,
            bottom: settings.bluetoothAppearanceStyle == .compact ? baseRadius + 2 : 38
        )
    }
    
    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        let width: CGFloat

        switch settings.bluetoothAppearanceStyle {
        case .compact:
            width = settings.bluetoothBatteryIndicatorStyle == .circle ? 70 : 95
        case .detailed:
            width = 145
        }
        return .init(width: baseWidth + CGFloat(width), height: settings.bluetoothAppearanceStyle == .compact ? baseHeight : 95)
    }
    
    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        let width: CGFloat

        switch settings.bluetoothAppearanceStyle {
        case .compact:
            width = settings.bluetoothBatteryIndicatorStyle == .circle ? 65 : 95
        case .detailed:
            width = 220
        }
        return .init(width: baseWidth + CGFloat(width), height: settings.bluetoothAppearanceStyle == .compact ? baseHeight : 80)
    }
    
    @MainActor
    func compactView() -> AnyView {
        AnyView(
            BluetoothConnectedNotchView(
                bluetoothViewModel: bluetoothViewModel,
                settings: settings,
                applicationSettings: applicationSettings
            )
        )
    }

    private func batteryStrokeColor(for level: Int) -> Color {
        if level < 20 { return .red }
        if level < 50 { return .yellow }
        return .green
    }
}
