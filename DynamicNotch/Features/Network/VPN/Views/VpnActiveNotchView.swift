//
//  VpnActiveNotchView.swift
//  DynamicNotch
//

import SwiftUI

struct VpnActiveNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) var isNotchlessScreen
    @ObservedObject var vpnViewModel: VpnViewModel

    private static var iconCache: [String: NSImage] = [:]
    private static var missingIconBundleIDs = Set<String>()

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 5 : 12 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 7 : 14 }

    var compactLeading: some View {
        if let bandleVpn = vpnViewModel.vpnBundleID, let nsImage = getAppIcon(for: bandleVpn) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: isNotchlessScreen ? 24 : 26, height: isNotchlessScreen ? 24 : 26)
                .cornerRadius(8)
        }
    }

    var compactTrailing: some View {
        if let startDate = vpnViewModel.vpnConnectedAt {
            TimelineView(.periodic(from: scheduleStart(startDate: startDate), by: 1)) { context in
                timeText(at: context.date, startDate: startDate)
            }
        } else {
            Text("0:00")
                .font(.system(size: 14, design: .rounded))
                .foregroundStyle(.orange.gradient)
                .monospacedDigit()
        }
    }

    @ViewBuilder
    var minimal: some View {
        if let bandleVpn = vpnViewModel.vpnBundleID, let nsImage = getAppIcon(for: bandleVpn) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 20, height: 20)
                .clipShape(Circle())
        } else {
            Image(systemName: "network.badge.shield.half.filled")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.gray)
        }
    }

    var body: some View {
        compactBody
            .onAppear {
                vpnViewModel.startMonitoring()
            }
            .onDisappear {
                vpnViewModel.stopMonitoring()
            }
    }

    private func scheduleStart(startDate: Date) -> Date {
        let now = Date.now
        let elapsed = max(0, now.timeIntervalSince(startDate))
        let wholeSeconds = elapsed.rounded(.down)
        let tickDate = startDate.addingTimeInterval(wholeSeconds)
        return tickDate <= now ? tickDate : now
    }

    private func timeText(at date: Date, startDate: Date) -> some View {
        let elapsed = max(0, Int(date.timeIntervalSince(startDate)))
        let formatted = Self.formattedTime(elapsed)

        return Text(formatted)
            .font(.system(size: 14, design: .rounded))
            .foregroundStyle(.orange.gradient)
            .monospacedDigit()
    }

    static func formattedTime(_ seconds: Int) -> String {
        if let abbreviated = TimerSource.abbreviatedTime(seconds) {
            return abbreviated
        }

        let minutes = seconds / 60
        let remainingSeconds = seconds % 60
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }

    private func getAppIcon(for bundleID: String) -> NSImage? {
        if let cached = Self.iconCache[bundleID] {
            return cached
        }
        if Self.missingIconBundleIDs.contains(bundleID) {
            return nil
        }

        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let icon = NSWorkspace.shared.icon(forFile: appURL.path)
            Self.iconCache[bundleID] = icon
            return icon
        }
        let parts = bundleID.components(separatedBy: ".")
        if parts.count > 2 {
            let parentID = parts.dropLast().joined(separator: ".")
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: parentID) {
                let icon = NSWorkspace.shared.icon(forFile: appURL.path)
                Self.iconCache[bundleID] = icon
                return icon
            }
        }
        Self.missingIconBundleIDs.insert(bundleID)
        return nil
    }
}
