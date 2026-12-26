//
//  CustomButton.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 2/20/26.
//

import SwiftUI

struct PrimaryButtonStyle: ButtonStyle {
    var width: CGFloat = .infinity
    var height: CGFloat = .infinity
    var backgroundColor: Color = .blue
    var foregroundColor: Color = .white
    var horizontalPadding: CGFloat? = nil

    private var resolvedHorizontalPadding: CGFloat {
        if let horizontalPadding {
            return horizontalPadding
        }
        let isSquareIconButton = width.isFinite && height.isFinite && width == height
        return isSquareIconButton ? 0 : 14
    }
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, resolvedHorizontalPadding)
            .frame(maxWidth: width, maxHeight: height)
            .background(backgroundColor)
            .foregroundColor(foregroundColor)
            .lineLimit(1)
            .cornerRadius(30)
            .opacity(configuration.isPressed ? 0.7 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(.easeInOut(duration: 0.12), value: configuration.isPressed)
    }
}
