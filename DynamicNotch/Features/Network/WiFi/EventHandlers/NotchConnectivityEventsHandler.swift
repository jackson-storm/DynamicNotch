import SwiftUI
import Combine

@MainActor
final class NotchConnectivityEventsHandler {
    private let notchViewModel: NotchViewModel
    private let bluetoothViewModel: BluetoothViewModel
    private let wifiViewModel: WifiViewModel
    private let vpnViewModel: VpnViewModel
    private let settingsViewModel: SettingsViewModel

    private var wifiTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    var wifiEventDelay: TimeInterval

    init(
        notchViewModel: NotchViewModel,
        bluetoothViewModel: BluetoothViewModel,
        wifiViewModel: WifiViewModel,
        vpnViewModel: VpnViewModel,
        settingsViewModel: SettingsViewModel,
        wifiEventDelay: TimeInterval = 5.0
    ) {
        self.notchViewModel = notchViewModel
        self.bluetoothViewModel = bluetoothViewModel
        self.wifiViewModel = wifiViewModel
        self.vpnViewModel = vpnViewModel
        self.settingsViewModel = settingsViewModel
        self.wifiEventDelay = wifiEventDelay
        setupVpnHotkeyObservation()
    }

    private func setupVpnHotkeyObservation() {
        Publishers.CombineLatest(
            settingsViewModel.connectivity.$vpnShortcutKeyCode,
            settingsViewModel.connectivity.$vpnShortcutModifiers
        )
        .sink { [weak self] keyCode, modifiers in
            guard let self else { return }
            self.registerVpnHotkey(keyCode: keyCode, modifiers: modifiers)
        }
        .store(in: &cancellables)
    }

    private func registerVpnHotkey(keyCode: Int, modifiers: Int) {
        guard keyCode >= 0 else {
            GlobalHotkeyManager.shared.unregister(id: 2)
            return
        }

        let modifierFlags = NSEvent.ModifierFlags(rawValue: UInt(modifiers))
        GlobalHotkeyManager.shared.register(id: 2, keyCode: UInt32(keyCode), modifiers: modifierFlags) { [weak self] in
            Task { @MainActor [weak self] in
                self?.toggleVpnShortcut()
            }
        }
    }

    func toggleVpnShortcut() {
        if notchViewModel.notchModel.temporaryNotificationContent?.id == VpnShortcutNotchContent.contentID {
            notchViewModel.hideTemporaryNotification()
            return
        }

        vpnViewModel.refresh()
        let selectedID = settingsViewModel.connectivity.selectedVpnID
        notchViewModel.send(
            .showTemporaryNotification(
                VpnShortcutNotchContent(
                    vpnViewModel: vpnViewModel,
                    notchViewModel: notchViewModel,
                    preferredVpnID: selectedID.isEmpty ? nil : selectedID
                ),
                duration: .infinity
            )
        )
    }

    func cancelPendingWifiEvents() {
        wifiTask?.cancel()
        wifiTask = nil
    }

    func handleBluetooth(_ event: BluetoothEvent) {
        switch event {
        case .connected:
            guard settingsViewModel.isTemporaryActivityEnabled(.bluetooth) else { return }
            notchViewModel.send(
                .showTemporaryNotification(
                    BluetoothConnectedNotchContent(
                        bluetoothViewModel: bluetoothViewModel,
                        settings: settingsViewModel.connectivity,
                        applicationSettings: settingsViewModel.application
                    ),
                    duration: settingsViewModel.temporaryActivityDuration(for: .bluetooth)
                )
            )
        }
    }

    func handleWifi(_ event: WifiEvent) {
        wifiTask?.cancel()
        wifiTask = Task { @MainActor [weak self] in
            if let delay = self?.wifiEventDelay, delay > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            guard let self, !Task.isCancelled else { return }

            if event == .noInternetConnection && self.wifiViewModel.isInternetAvailable {
                return
            }

            self.executeWifiEvent(event)
        }
    }

    private func executeWifiEvent(_ event: WifiEvent) {
        switch event {
        case .noInternetConnection:
            guard settingsViewModel.connectivity.isNoInternetTemporaryActivityEnabled else { return }
            notchViewModel.send(
                .showTemporaryNotification(
                    NoInternetConnectionContent(
                        onDismiss: { [weak self] in
                            self?.notchViewModel.hideTemporaryNotification()
                        }
                    ),
                    duration: .infinity
                )
            )

        case .hotspotActive:
            guard settingsViewModel.isLiveActivityEnabled(.hotspot) else { return }
            notchViewModel.send(
                .showLiveActivity(
                    HotspotActiveContent(
                        settingsViewModel: settingsViewModel,
                        wifiViewModel: wifiViewModel
                    )
                )
            )

        case .hotspotHide:
            notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Wifi.hotspot.id))
        }
    }

    func handleVpn(_ event: VpnEvent) {
        switch event {
        case .vpnConnected:
            guard settingsViewModel.isLiveActivityEnabled(.vpn) else { return }
            guard !settingsViewModel.isVpnSettingsTabActive else { return }
            notchViewModel.send(
                .showLiveActivity(
                    VpnActiveNotchContent(
                        vpnViewModel: vpnViewModel,
                        notchViewModel: notchViewModel
                    )
                )
            )
        case .vpnDisconnected:
            notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Vpn.vpn.id))
        }
    }
}
