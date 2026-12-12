//
//  AirDropActiveNotchView.swift
//  DynamicNotch
//

import SwiftUI

struct AirDropActiveNotchView: NotchCompactView {
    @ObservedObject var airDropViewModel: AirDropNotchViewModel
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    
    @State private var isPulsing = false

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 3 : 13 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 3 : 12 }

    var compactLeading: some View {
        airDropIcon
    }

    var compactTrailing: some View {
        statusIndicator
    }

    @ViewBuilder
    var minimal: some View {
        switch airDropViewModel.activeTransfer?.status {
        case .completed, .failed:
            statusIndicator
        case .transferring, .none:
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.3))
                    .opacity(isPulsing ? 1.0 : 0.65)
                    .frame(width: 22, height: 22)

                Image("airdrop.white")
                    .resizable()
                    .renderingMode(.template)
                    .foregroundStyle(Color.blue)
                    .frame(width: 15, height: 15)
            }
        }
    }
    
    var body: some View {
        compactBody
            .onAppear {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
    }
    
    private var airDropIcon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: isNotchlessScreen ? 20 : 6)
                .fill(Color.blue.opacity(0.3))
                .opacity(isPulsing ? 1.2 : 0.7)
                .frame(width: 25, height: 25)
            
            Image("airdrop.white")
                .resizable()
                .renderingMode(.template)
                .foregroundStyle(Color.blue)
                .frame(width: 18, height: 18)
        }
    }
    
    @ViewBuilder
    private var statusIndicator: some View {
        if let transfer = airDropViewModel.activeTransfer {
            switch transfer.status {
            case .transferring:
                AirDropTransferProgressRingView(
                    progress: transfer.progress,
                    size: 20,
                    lineWidth: 2.5,
                    ringColor: .blue,
                    stopSquareSize: 7
                )
                .padding(.trailing, 2)
                
            case .completed:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.blue)
                
            case .failed:
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.red)
            }
        }
    }
}
