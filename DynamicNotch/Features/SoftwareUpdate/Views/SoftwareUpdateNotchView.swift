//
//  SoftwareUpdateNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 7/17/26.
//

import SwiftUI

struct SoftwareUpdateNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 7 : 18 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 5 : 17 }
    
    var compactLeading: some View {
        Image("logo")
            .resizable()
            .interpolation(.high)
            .antialiased(true)
            .scaledToFill()
            .frame(width: isNotchlessScreen ? 20 : 22, height: isNotchlessScreen ? 20 : 22)
            .cornerRadius(6)
    }

    var compactTrailing: some View {
        Image(systemName: "arrow.down.circle.fill")
            .font(.system(size: isNotchlessScreen ? 18 : 20, weight: .semibold))
            .foregroundStyle(.blue)
    }

    var minimal: some View {
        Image(systemName: "arrow.down.circle.fill")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.blue)
    }
}
