//
//  FaceVisionOverlayView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 12/1/26.
//

import SwiftUI
@preconcurrency internal import Vision

struct FaceVisionOverlayView: View {
    let face: VNFaceObservation?
    let progress: Double
    let isCompleted: Bool
    let isMirrored: Bool
    let sourceAspectRatio: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let pulse = 0.75 + 0.25 * sin(time * 3.5)
            let bracketColor: Color = .green

            Canvas { context, size in
                guard let face, size.width > 0, size.height > 0 else { return }

                let aspectFillRect = aspectFillSourceRect(in: size, sourceAspect: sourceAspectRatio)
                let faceRect = convertRect(face.boundingBox, inside: aspectFillRect).insetBy(dx: -4, dy: -4)

                var glowContext = context
                glowContext.addFilter(.blur(radius: 6))
                drawSquareBrackets(
                    in: &glowContext,
                    rect: faceRect,
                    color: bracketColor.opacity(0.65 * pulse),
                    lineWidth: 2.8
                )

                drawSquareBrackets(
                    in: &context,
                    rect: faceRect,
                    color: bracketColor.opacity(0.95),
                    lineWidth: 1.8
                )
            }
        }
        .allowsHitTesting(false)
    }

    private func drawSquareBrackets(
        in context: inout GraphicsContext,
        rect: CGRect,
        color: Color,
        lineWidth: CGFloat
    ) {
        let len = max(8, min(16, min(rect.width, rect.height) * 0.18))
        var path = Path()

        // Верхний левый
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))

        // Верхний правый
        path.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))

        // Нижний левый
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + len, y: rect.maxY))

        // Нижний правый
        path.move(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - len))

        context.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .square, lineJoin: .miter)
        )
    }

    private func aspectFillSourceRect(in targetSize: CGSize, sourceAspect: CGFloat) -> CGRect {
        let viewAspect = targetSize.width / targetSize.height
        if viewAspect > sourceAspect {
            let scaledHeight = targetSize.width / sourceAspect
            let yOffset = (targetSize.height - scaledHeight) / 2.0
            return CGRect(x: 0, y: yOffset, width: targetSize.width, height: scaledHeight)
        } else {
            let scaledWidth = targetSize.height * sourceAspect
            let xOffset = (targetSize.width - scaledWidth) / 2.0
            return CGRect(x: xOffset, y: 0, width: scaledWidth, height: targetSize.height)
        }
    }

    private func convertRect(_ normRect: CGRect, inside sourceRect: CGRect) -> CGRect {
        let x = isMirrored
            ? sourceRect.minX + (1.0 - normRect.maxX) * sourceRect.width
            : sourceRect.minX + normRect.minX * sourceRect.width
        let y = sourceRect.minY + (1.0 - normRect.maxY) * sourceRect.height
        return CGRect(
            x: x,
            y: y,
            width: normRect.width * sourceRect.width,
            height: normRect.height * sourceRect.height
        )
    }
}
