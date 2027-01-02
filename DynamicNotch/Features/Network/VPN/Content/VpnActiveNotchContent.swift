//
//  VpnActiveNotchContent.swift
//  DynamicNotch
//

import SwiftUI
internal import AppKit

struct VpnActiveNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    let id = NotchContentRegistry.Vpn.vpn.id
    let vpnViewModel: VpnViewModel
    let notchViewModel: NotchViewModel

    var priority: Int { NotchContentRegistry.Vpn.vpn.priority }
    var isExpandable: Bool { true }
    var supportsMinimalPresentation: Bool { true }

    var minimalTimerSize: CGFloat {
        let formattedTime = formattedConnectedTime
        switch formattedTime {
        case let value where value.contains("h"):
            return 140
        case let value where value.contains(":") || value.hasSuffix("m"):
            return 90
        default:
            return 140
        }
    }

    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + minimalTimerSize, height: baseHeight)
    }
    
    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + minimalTimerSize, height: baseHeight)
    }

    func expandedSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + 160, height: baseHeight + 65)
    }
    
    func expandedDynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + 260, height: baseHeight + 55)
    }

    func expandedCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        (top: 28, bottom: 38)
    }
    
    func expandedDynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.5
    }

    var windowLink: (@MainActor () -> Void)? {
        return {
            Self.openSystemVpnSettings()
        }
    }
    
    @MainActor
    func compactView() -> AnyView {
        AnyView(
            VpnActiveNotchView(vpnViewModel: vpnViewModel)
        )
    }

    @MainActor
    func expandedView() -> AnyView {
        AnyView(
            VpnExpandedNotchView(
                notchViewModel: notchViewModel,
                viewModel: vpnViewModel
            )
        )
    }

    @MainActor
    private static func openSystemVpnSettings() {
        let vpnURLs = [
            "x-apple.systempreferences:com.apple.NetworkExtensionSettingsUI.NESettingsUIExtension",
            "x-apple.systempreferences:com.apple.NetworkExtensionSettingsUI",
            "x-apple.systempreferences:com.apple.Network-Settings.extension?VPN",
            "x-apple.systempreferences:com.apple.preference.network?VPN",
            "x-apple.systempreferences:com.apple.preference.network"
        ]
        for urlString in vpnURLs {
            if let url = URL(string: urlString), NSWorkspace.shared.open(url) {
                return
            }
        }
    }
    
    private var formattedConnectedTime: String {
        guard let startDate = vpnViewModel.vpnConnectedAt else { return "0:00" }
        let elapsed = max(0, Int(Date.now.timeIntervalSince(startDate)))
        return VpnActiveNotchView.formattedTime(elapsed)
    }
}
