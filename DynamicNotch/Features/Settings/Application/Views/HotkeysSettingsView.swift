import SwiftUI

struct HotkeysSettingsView: View {
    @ObservedObject var mediaSettings: MediaAndFilesSettingsStore
    @ObservedObject var connectivitySettings: ConnectivitySettingsStore

    var body: some View {
        SettingsPageScrollView {
            shortcutsCard
        }
    }

    private var shortcutsCard: some View {
        SettingsCard() {
            SettingsShortcutRow(
                title: "settings.timer.shortcut.title",
                description: "settings.timer.shortcut.desc",
                systemImage: "timer",
                color: .orange,
                keyCode: mediaSettings.localTimerShortcutKeyCode,
                modifiers: mediaSettings.localTimerShortcutModifiers,
                keyDisplay: mediaSettings.localTimerShortcutKeyDisplay,
                onSave: { newKey, newMods, newDisplay in
                    mediaSettings.localTimerShortcutKeyCode = newKey
                    mediaSettings.localTimerShortcutModifiers = newMods
                    mediaSettings.localTimerShortcutKeyDisplay = newDisplay
                },
                onReset: {
                    mediaSettings.localTimerShortcutKeyCode = 17
                    mediaSettings.localTimerShortcutModifiers = 786432
                    mediaSettings.localTimerShortcutKeyDisplay = "T"
                }
            )
            
            Divider()
                .opacity(0.6)
                .padding(.leading, 43)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            
            SettingsShortcutRow(
                title: "settings.vpn.shortcut.title",
                description: "settings.vpn.shortcut.desc",
                systemImage: "network",
                color: .blue,
                keyCode: connectivitySettings.vpnShortcutKeyCode,
                modifiers: connectivitySettings.vpnShortcutModifiers,
                keyDisplay: connectivitySettings.vpnShortcutKeyDisplay,
                onSave: { newKey, newMods, newDisplay in
                    connectivitySettings.vpnShortcutKeyCode = newKey
                    connectivitySettings.vpnShortcutModifiers = newMods
                    connectivitySettings.vpnShortcutKeyDisplay = newDisplay
                },
                onReset: {
                    connectivitySettings.vpnShortcutKeyCode = 9
                    connectivitySettings.vpnShortcutModifiers = 786432
                    connectivitySettings.vpnShortcutKeyDisplay = "V"
                }
            )
        }
    }
}
