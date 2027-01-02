//
//  VpnExpandedNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 6/19/26.
//

import SwiftUI
import Combine

private enum DisplayState: Hashable {
    case none
    case disconnected(String)
    case connecting(String)
    case connected(String)
}

struct VpnExpandedNotchView: View {
    let notchViewModel: NotchViewModel
    
    @ObservedObject var viewModel: VpnViewModel
    
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @Environment(\.locale) private var locale
    
    @State private var timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @State private var timeString: String = "00:00"
    
    var preferredVpnID: String? = nil
    var hidesOnDisconnect: Bool = true
    
    private var targetVpn: VPNConfiguration? {
        if let preferredVpnID, !preferredVpnID.isEmpty,
           let matched = viewModel.vpns.first(where: { $0.id == preferredVpnID }) {
            return matched
        }
        return viewModel.vpns.first(where: { $0.isConnected }) ?? viewModel.vpns.first
    }
    
    private var displayState: DisplayState {
        guard let vpn = targetVpn else { return .none }
        if vpn.isConnected { return .connected(vpn.id) }
        if viewModel.connectingVpnID == vpn.id { return .connecting(vpn.id) }
        return .disconnected(vpn.id)
    }
    
    var body: some View {
        HStack(spacing: 14) {
            if let vpn = targetVpn {
                logoOrFlag(for: vpn)
                    .padding(.leading, (viewModel.countryFlag != nil) ? 5 : 0)
                    .id(displayState)
                    .transition(.blurAndFade)
                
                description(for: vpn)
                    .id(displayState)
                    .transition(.blurAndFade)
                    .padding(.top, isNotchlessScreen ? 15 : 0)
                
                Spacer()
                
                actionButton(for: vpn)
                    .id(displayState)
                    .transition(.blurAndFade)
            } else {
                emptyStateView
                    .transition(.blurAndFade)
            }
        }
        .padding(.top, isNotchlessScreen ? 0 : 25)
        .padding(.leading, isNotchlessScreen ? 15 : 40)
        .padding(.trailing, isNotchlessScreen ? 15 : 42)
        .animation(.spring(duration: 0.4), value: displayState)
        .animation(.spring(duration: 0.4), value: viewModel.countryFlag)
        .onReceive(timer) { _ in
            updateTimer()
        }
        .onAppear {
            viewModel.startMonitoring()
            updateTimer()
        }
        .onDisappear {
            viewModel.stopMonitoring()
        }
        .onChange(of: viewModel.connectedAt) { _, _ in
            updateTimer()
        }
    }
    
    private var emptyStateView: some View {
        Group {
            Image(systemName: "globe.europe.africa.fill")
                .font(.system(size: 36, weight: .semibold))
                .foregroundStyle(.white.opacity(0.45))
            
            Text(locale.dn("notch.vpn.none", fallback: "No VPN configured"))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
            
            Spacer()
        }
    }
    
    @ViewBuilder
    private func logoOrFlag(for vpn: VPNConfiguration) -> some View {
        if vpn.isConnected, let flag = viewModel.countryFlag ?? viewModel.inferredFlag(for: vpn) {
            Text(flag)
                .font(.system(size: 45))
        } else {
            Image(systemName: "globe.europe.africa.fill")
                .font(.system(size: 45, weight: .semibold))
                .foregroundStyle(.white.opacity(0.5))
        }
    }
    
    private func description(for vpn: VPNConfiguration) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            switch displayState {
            case .connected:
                HStack(spacing: 6) {
                    Text(locale.dn("notch.vpn.ip", fallback: "IP:"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                    
                    Text(vpnTitle(for: vpn))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                
                statusRow(
                    text: locale.dnFormat("notch.vpn.connectedTime", fallback: "Connected (%@)", timeString),
                    dotColor: .green
                )
                
            case .connecting:
                vpnNameMarquee(vpn.name)
                
                Text(locale.dn("notch.vpn.connecting", fallback: "Connecting..."))
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
                
                
            case .disconnected, .none:
                vpnNameMarquee(vpn.name)
                
                statusRow(
                    text: locale.dn("notch.vpn.disconnected", fallback: "Disconnected"),
                    dotColor: .white.opacity(0.35)
                )
            }
        }
    }
    
    private func vpnNameMarquee(_ name: String) -> some View {
        MarqueeText(
            .constant(name),
            font: .system(size: 16, weight: .semibold),
            nsFont: .body,
            textColor: .white,
            backgroundColor: .clear,
            minDuration: 0.5,
            frameWidth: 145
        )
    }
    
    private func statusRow(text: String, dotColor: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor)
                .frame(width: 10, height: 10)
            
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.5))
                .lineLimit(1)
        }
    }
    
    @ViewBuilder
    private func actionButton(for vpn: VPNConfiguration) -> some View {
        let isConnecting = viewModel.connectingVpnID == vpn.id && !vpn.isConnected
        
        Button(action: {
            viewModel.toggleVPN(vpn)
            if vpn.isConnected && hidesOnDisconnect {
                notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Vpn.vpn.id))
            }
        }) {
            if isConnecting {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: vpn.isConnected ? "network.slash" : "powerplug.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(vpn.isConnected ? .red : .green)
            }
        }
        .disabled(isConnecting)
        .buttonStyle(
            PrimaryButtonStyle(
                width: 50,
                height: 50,
                backgroundColor: buttonBackgroundColor(isConnected: vpn.isConnected, isConnecting: isConnecting)
            )
        )
    }
    
    private func buttonBackgroundColor(isConnected: Bool, isConnecting: Bool) -> Color {
        if isConnecting {
            return Color.white.opacity(0.15)
        }
        return (isConnected ? Color.red : Color.green).opacity(0.25)
    }
    
    private func vpnTitle(for vpn: VPNConfiguration) -> String {
        if vpn.isConnected {
            if let ip = viewModel.currentIP, !ip.isEmpty {
                return ip
            } else if let serverAddress = vpn.serverAddress, !serverAddress.isEmpty {
                return serverAddress
            }
        }
        return vpn.name
    }
    
    private func updateTimer() {
        guard let startDate = viewModel.connectedAt else {
            timeString = "00:00"
            return
        }
        let elapsed = Date().timeIntervalSince(startDate)
        timeString = elapsed.formattedDuration
    }
}
