internal import AppKit
import QuartzCore

final class NotchBackdropHostView: NSView {
    private var backdropLayer: CALayer?
    private let fallbackMaskLayer = CALayer()
    private var usingVariableBlur = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setupBackdropLayer()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        configureBackdropProperties()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdropLayer?.frame = bounds
        fallbackMaskLayer.frame = bounds
        CATransaction.commit()
    }

    func update(blurRadius: CGFloat, maskImage: CGImage?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdropLayer?.frame = bounds
        fallbackMaskLayer.frame = bounds
        applyProgressiveBlurFilter(radius: blurRadius, maskImage: maskImage)
        if !usingVariableBlur, let maskImage {
            fallbackMaskLayer.contents = maskImage
            fallbackMaskLayer.contentsGravity = .resize
            backdropLayer?.mask = fallbackMaskLayer
        } else {
            backdropLayer?.mask = nil
        }
        configureBackdropProperties()
        CATransaction.commit()
    }

    private func setupBackdropLayer() {
        guard let backdropClass = NSClassFromString("CABackdropLayer") as? CALayer.Type else {
            return
        }
        let backdrop = backdropClass.init()
        backdrop.frame = bounds
        backdrop.backgroundColor = NSColor.clear.cgColor
        backdrop.masksToBounds = false
        layer?.addSublayer(backdrop)
        backdropLayer = backdrop
        configureBackdropProperties()
    }

    private func applyProgressiveBlurFilter(radius: CGFloat, maskImage: CGImage?) {
        guard let backdropLayer,
              let filterClass = NSClassFromString("CAFilter") as? NSObject.Type else {
            usingVariableBlur = false
            return
        }
        let sel = NSSelectorFromString("filterWithType:")
        guard filterClass.responds(to: sel) else {
            usingVariableBlur = false
            return
        }

        if let maskImage,
           let variableFilter = filterClass.perform(sel, with: "variableBlur")?.takeUnretainedValue() as? NSObject {
            variableFilter.setValue(radius, forKey: "inputRadius")
            variableFilter.setValue(maskImage, forKey: "inputMaskImage")
            variableFilter.setValue(true, forKey: "inputNormalizeEdges")
            backdropLayer.filters = [variableFilter]
            usingVariableBlur = true
            return
        }

        if let gaussianFilter = filterClass.perform(sel, with: "gaussianBlur")?.takeUnretainedValue() as? NSObject {
            gaussianFilter.setValue(radius, forKey: "inputRadius")
            gaussianFilter.setValue(true, forKey: "inputNormalizeEdges")
            backdropLayer.filters = [gaussianFilter]
            usingVariableBlur = false
        }
    }

    private func configureBackdropProperties() {
        guard let backdropLayer else { return }
        backdropLayer.setValue(true, forKey: "windowServerAware")
        backdropLayer.setValue(1.0, forKey: "scale")
        backdropLayer.setValue(true, forKey: "ignoresScreenClip")
        backdropLayer.setValue(false, forKey: "disablesOccludedBackdropBlurs")
        backdropLayer.setValue(true, forKey: "enabled")
    }
}
