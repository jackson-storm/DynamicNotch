//
//  SystemSettingsView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 7/15/26.
//

import SwiftUI

struct OtherSettingsView: View {
    @ObservedObject var applicationSettings: ApplicationSettingsStore
    @AppStorage(OnlineLookupPolicy.preferenceKey) private var disableOptionalOnlineLookups = false
    
    var body: some View {
        SettingsPageScrollView {
            systemCard
            themeCard
            networkPrivacyCard
        }
    }
    
    private var networkPrivacyCard: some View {
        SettingsCard {
            SettingsToggleRow(
                title: "settings.privacy.onlineLookups.title",
                description: "settings.privacy.onlineLookups.desc",
                systemImage: "network.slash",
                color: .gray,
                isOn: $disableOptionalOnlineLookups,
                accessibilityIdentifier: "settings.general.disableOnlineLookups"
            )
            Divider()
                .opacity(0.6)
            
            if disableOptionalOnlineLookups != OnlineLookupPolicy.current.blocksOnlineLookups {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.yellow)
                    
                    Text(LocalizedStringKey("settings.privacy.onlineLookups.restart"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text(LocalizedStringKey("settings.privacy.onlineLookups.warning"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var themeCard: some View {
        SettingsCard {
            CustomPicker(
                selection: $applicationSettings.appearanceMode,
                options: Array(SettingsAppearanceMode.allCases),
                title: { $0.title },
                headerTitle: "settings.appearance.theme.headerTitle",
                headerDescription: "settings.appearance.theme.headerDesc",
                itemHeight: 110,
                lightBackgroundImage: Image("backgroundLight"),
                darkBackgroundImage: Image("backgroundDark")
            ) { mode, isSelected in
                ThemeAppearancePickerContent(mode: mode, isSelected: isSelected)
            }
            .accessibilityIdentifier("settings.general.appearanceMode")
        }
    }
    
    private var systemCard: some View {
        SettingsCard {
            SettingsToggleRow(
                title: "settings.system.launchAtLogin.title",
                description: "settings.system.launchAtLogin.desc",
                systemImage: "power",
                color: .red,
                isOn: $applicationSettings.isLaunchAtLoginEnabled,
                accessibilityIdentifier: "settings.general.launchAtLogin"
            )
            
            Divider()
                .opacity(0.6)
                .padding(.leading, 43)
                .frame(maxWidth: .infinity, alignment: .trailing)
            
            SettingsToggleRow(
                title: "settings.system.dockIcon.title",
                description: "settings.system.dockIcon.desc",
                systemImage: "dock.rectangle",
                color: .orange,
                isOn: $applicationSettings.isDockIconVisible,
                accessibilityIdentifier: "settings.general.dockIcon"
            )
            
            Divider()
                .opacity(0.6)
                .padding(.leading, 43)
                .frame(maxWidth: .infinity, alignment: .trailing)
            
            VStack(alignment: .leading, spacing: 14) {
                SettingsToggleRow(
                    title: "settings.system.menuBarIcon.title",
                    description: "settings.system.menuBarIcon.desc",
                    systemImage: "menubar.rectangle",
                    color: .blue,
                    isOn: $applicationSettings.isMenuBarIconVisible,
                    accessibilityIdentifier: "settings.general.menuBarIcon"
                )
                if !applicationSettings.isMenuBarIconVisible {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.yellow)
                        
                        Text(LocalizedStringKey("settings.system.menuBarIcon.warning"))
                            .font(.system(size: 10))
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
        }
    }
}
