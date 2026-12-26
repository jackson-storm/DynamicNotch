import SwiftUI

struct HotkeysSettingsView: View {
    @ObservedObject var mediaSettings: MediaAndFilesSettingsStore

    var body: some View {
        SettingsPageScrollView {
            timerShortcutsCard
        }
    }

    private var timerShortcutsCard: some View {
        SettingsCard(title: "settings.section.timer.title") {
            SettingsShortcutRow(
                title: "settings.timer.shortcut.title",
                description: "settings.timer.shortcut.desc",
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
        }
    }
}
