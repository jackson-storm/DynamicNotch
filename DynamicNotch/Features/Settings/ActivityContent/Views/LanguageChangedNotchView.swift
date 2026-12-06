//
//  LanguageChangedNotchView.swift
//  DynamicNotch
//

import SwiftUI

struct LanguageChangedNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    
    let language: DynamicNotchLanguage

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 6 : 15 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 8 : 15 }

    var compactLeading: some View {
        if let flagName = language.flagAssetName {
            Image(flagName, bundle: .main)
                .resizable()
                .interpolation(.high)
                .antialiased(true)
                .aspectRatio(contentMode: .fill)
                .frame(width: isNotchlessScreen ? 24 : 30, height: isNotchlessScreen ? 16 : 20)
                .clipShape(RoundedRectangle(cornerRadius: isNotchlessScreen ? 3 : 4, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: isNotchlessScreen ? 3 : 4, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5)
                }
        } else {
            Image(systemName: "globe")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white)
        }
    }

    var compactTrailing: some View {
        Text(verbatim: language.nativeDisplayName)
            .font(.system(size: isNotchlessScreen ? 13 : 14))
            .foregroundColor(.white)
            .lineLimit(1)
    }
}
