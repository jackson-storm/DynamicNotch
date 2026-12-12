//
//  TrayActiveNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/26/26.
//

import SwiftUI

struct TrayActiveNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @ObservedObject var fileTrayViewModel: FileTrayViewModel

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 5 : 14 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 8 : 15 }
    
    var compactLeading: some View {
        Image(systemName: "tray.full.fill")
            .font(.system(size: isNotchlessScreen ? 16 : 18, weight: .semibold))
            .foregroundStyle(.white)
    }

    var compactTrailing: some View {
        Text("\(fileTrayViewModel.count)")
            .font(.system(size: 16, design: .rounded))
            .foregroundStyle(.white)
    }

    var minimal: some View {
        Image(systemName: "tray.full.fill")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
    }
}
