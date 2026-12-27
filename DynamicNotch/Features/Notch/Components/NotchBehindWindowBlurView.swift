import SwiftUI
internal import AppKit
import CoreImage

struct NotchBehindWindowBlurView: NSViewRepresentable {
    let notchSize: CGSize
    let totalSize: CGSize
    let bleedX: CGFloat
    let bleedTop: CGFloat
    let fadeBottom: CGFloat
    let isDynamicIsland: Bool
    let dynamicIslandCornerRadius: CGFloat
    let topCornerRadius: CGFloat
    let bottomCornerRadius: CGFloat
    let blurRadius: CGFloat
    let edgeFeatherRadius: CGFloat
    var isWidthOnly: Bool = false

    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private static var lastMaskKey: String?
    private static var lastMaskCGImage: CGImage?

    func makeNSView(context: Context) -> NotchBackdropHostView {
        NotchBackdropHostView(frame: CGRect(origin: .zero, size: totalSize))
    }

    func updateNSView(_ nsView: NotchBackdropHostView, context: Context) {
        guard totalSize.width > 1, totalSize.height > 1 else { return }

        let key = "\(Int(notchSize.width.rounded()))x\(Int(notchSize.height.rounded()))|\(Int(totalSize.width.rounded()))x\(Int(totalSize.height.rounded()))|\(Int(bleedX))|\(Int(bleedTop))|\(Int(fadeBottom))|\(isDynamicIsland)|\(isWidthOnly)|\(Int(dynamicIslandCornerRadius.rounded()))|\(Int(topCornerRadius.rounded()))|\(Int(bottomCornerRadius.rounded()))|\(Int(edgeFeatherRadius.rounded()))"
        let maskImage: CGImage?
        if Self.lastMaskKey == key, let cached = Self.lastMaskCGImage {
            maskImage = cached
        } else if let created = makeProgressiveMask() {
            Self.lastMaskKey = key
            Self.lastMaskCGImage = created
            maskImage = created
        } else {
            maskImage = nil
        }

        nsView.update(blurRadius: blurRadius, maskImage: maskImage)
    }

    private func makeProgressiveMask() -> CGImage? {
        let width = Int(ceil(totalSize.width))
        let height = Int(ceil(totalSize.height))
        guard width > 0, height > 0 else { return nil }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))

        let shapeWidth = notchSize.width + 20
        let extraTop = isDynamicIsland ? bleedTop : 0
        let shapeHeight = isWidthOnly
            ? notchSize.height + extraTop
            : notchSize.height + extraTop + 12
        let shapeRect = CGRect(
            x: (totalSize.width - shapeWidth) * 0.5,
            y: 0,
            width: shapeWidth,
            height: shapeHeight
        )

        let cornerPadding: CGFloat = isWidthOnly ? 0 : 6
        let cgPath: CGPath
        if isDynamicIsland {
            cgPath = DynamicIslandShape(cornerRadius: dynamicIslandCornerRadius + cornerPadding)
                .path(in: shapeRect)
                .cgPath
        } else {
            cgPath = NotchShape(
                topCornerRadius: topCornerRadius + cornerPadding,
                bottomCornerRadius: bottomCornerRadius + cornerPadding
            )
            .path(in: shapeRect)
            .cgPath
        }

        ctx.saveGState()
        ctx.translateBy(x: 0, y: totalSize.height)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.addPath(cgPath)
        ctx.fillPath()
        ctx.restoreGState()

        guard let rawImage = ctx.makeImage() else { return nil }

        let ciImage = CIImage(cgImage: rawImage)
        guard let blurFilter = CIFilter(name: "CIGaussianBlur") else {
            return rawImage
        }
        blurFilter.setValue(ciImage, forKey: kCIInputImageKey)
        blurFilter.setValue(edgeFeatherRadius, forKey: kCIInputRadiusKey)

        guard let outputImage = blurFilter.outputImage,
              let blurredCG = Self.ciContext.createCGImage(
                outputImage,
                from: CGRect(origin: .zero, size: totalSize)
              ) else {
            return rawImage
        }

        return applyPerimeterFade(to: blurredCG, width: width, height: height)
    }

    private func applyPerimeterFade(to image: CGImage, width: Int, height: Int) -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let fadeCtx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return image
        }

        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        fadeCtx.clear(bounds)
        fadeCtx.draw(image, in: bounds)

        let horizontalFade = min(totalSize.width * 0.45, max(24, bleedX * 0.7))
        let hColors = [
            CGColor(gray: 1, alpha: 0),
            CGColor(gray: 1, alpha: 1),
            CGColor(gray: 1, alpha: 1),
            CGColor(gray: 1, alpha: 0)
        ] as CFArray
        let hLocations: [CGFloat] = [
            0,
            horizontalFade / max(1, totalSize.width),
            1 - (horizontalFade / max(1, totalSize.width)),
            1
        ]

        fadeCtx.setBlendMode(.destinationIn)
        if let hGradient = CGGradient(colorsSpace: colorSpace, colors: hColors, locations: hLocations) {
            fadeCtx.drawLinearGradient(
                hGradient,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: bounds.width, y: 0),
                options: []
            )
        }

        let bottomFade = min(totalSize.height, max(0, fadeBottom * 0.85))
        if bottomFade > 0 {
            let vColors = [
                CGColor(gray: 1, alpha: 0),
                CGColor(gray: 1, alpha: 1),
                CGColor(gray: 1, alpha: 1)
            ] as CFArray
            let vLocations: [CGFloat] = [
                0,
                bottomFade / max(1, totalSize.height),
                1
            ]
            if let vGradient = CGGradient(colorsSpace: colorSpace, colors: vColors, locations: vLocations) {
                fadeCtx.drawLinearGradient(
                    vGradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: 0, y: bounds.height),
                    options: []
                )
            }
        }

        return fadeCtx.makeImage() ?? image
    }
}
