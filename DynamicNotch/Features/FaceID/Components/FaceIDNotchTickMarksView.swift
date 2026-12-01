//
//  FaceIDNotchTickMarksView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 12/1/26.
//

import SwiftUI

struct FaceIDNotchTickMarksView: View {
    var progress: Double = 0.0
    var isCompleted: Bool = false
    
    var radius: CGFloat = 56
    var tickCount: Int = 100
    var tickLength: CGFloat = 8
    var tickWidth: CGFloat = 2
    var inactiveHeightRatio: CGFloat = 2.0
    
    var body: some View {
        let inactiveLength = max(2, tickLength / inactiveHeightRatio)
        let outerRadius = radius + tickLength
        
        ZStack {
            ForEach(0..<tickCount, id: \.self) { index in
                let tickFraction = Double(index) / Double(tickCount)
                let isActive = isCompleted || (tickFraction <= progress)
                let currentLength = isActive ? tickLength : inactiveLength
                let centerOffsetY = -(radius + currentLength / 2.0)
                
                RoundedRectangle(cornerRadius: tickWidth / 2.0)
                    .fill(isActive ? Color.green : Color.white.opacity(0.2))
                    .frame(width: tickWidth, height: currentLength)
                    .offset(y: centerOffsetY)
                    .rotationEffect(.degrees(tickFraction * 360.0))
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.75), value: progress)
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: isCompleted)
        .frame(width: outerRadius * 2, height: outerRadius * 2)
    }
}
