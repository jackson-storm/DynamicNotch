//
//  SoftwareUpdateNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 7/17/26.
//

import SwiftUI

struct SoftwareUpdateNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 6 : 13 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 4 : 11 }
    
    var compactLeading: some View {
        Image("logo")
            .resizable()
            .interpolation(.high)
            .antialiased(true)
            .scaledToFill()
            .frame(width: isNotchlessScreen ? 20 : 24, height: isNotchlessScreen ? 20 : 24)
            .cornerRadius(6)
    }

    var compactTrailing: some View {
        Image(systemName: "arrow.down.circle.fill")
            .font(.system(size: isNotchlessScreen ? 18 : 21, weight: .semibold))
            .foregroundStyle(.blue)
    }

    var minimal: some View {
        Image(systemName: "arrow.down.circle.fill")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.blue)
    }
}
