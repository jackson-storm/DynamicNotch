//
//  VpnShortcutNotchContent.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 1/2/27.
//

import SwiftUI
internal import AppKit

struct VpnShortcutNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    static let contentID = "vpn.shortcut"

    let id = Self.contentID
    let vpnViewModel: VpnViewModel
    let notchViewModel: NotchViewModel
    let preferredVpnID: String?

    var priority: Int { NotchContentRegistry.Vpn.vpn.priority }
    var allowsCompactPressScaleEffect: Bool { false }

    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        (top: 28, bottom: 38)
    }

    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + 160, height: baseHeight + 65)
    }

    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        .init(width: baseWidth + 260, height: baseHeight + 55)
    }

    func dynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.5
    }

    @MainActor
    func compactView() -> AnyView {
        AnyView(
            VpnExpandedNotchView(
                notchViewModel: notchViewModel,
                viewModel: vpnViewModel,
                preferredVpnID: preferredVpnID,
                hidesOnDisconnect: false
            )
        )
    }
}
