import SwiftUI

enum HudEvent: Equatable {
    case display(Int)
    case keyboard(Int)
    case volume(level: Int, deviceName: String?)
    
    static func volume(_ level: Int) -> HudEvent {
        return .volume(level: level, deviceName: nil)
    }
}

struct HudNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    var id: String { kind.sharedContentID }
    var priority: Int { NotchContentPriority.default }
    
    let kind: HudPresentationKind
    let style: HudStyle
    let indicatorStyle: HudIndicatorStyle
    let applicationSettings: ApplicationSettingsStore?
    
    let level: Int
    let deviceName: String?
    let indicatorTintStyle: HudIndicatorTintStyle
    let showsIndicatorGlow: Bool
    let usesColoredLevelStroke: Bool
    
    var strokeColor: Color { HudLevelStyling.strokeTint(for: level, isEnabled: usesColoredLevelStroke) }
    
    init(
        kind: HudPresentationKind,
        level: Int,
        style: HudStyle = .compact,
        indicatorStyle: HudIndicatorStyle = .bar,
        indicatorTintStyle: HudIndicatorTintStyle = .levelColor,
        showsIndicatorGlow: Bool = true,
        usesColoredLevelStroke: Bool = false,
        deviceName: String? = nil,
        applicationSettings: ApplicationSettingsStore? = nil
    ) {
        self.kind = kind
        self.level = level
        self.style = style
        self.indicatorStyle = indicatorStyle
        self.indicatorTintStyle = indicatorTintStyle
        self.showsIndicatorGlow = showsIndicatorGlow
        self.usesColoredLevelStroke = usesColoredLevelStroke
        self.deviceName = deviceName
        self.applicationSettings = applicationSettings
    }
    
    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        if style == .expanded {
            return (top: baseRadius + 6, bottom: baseRadius + 10)
        } else {
            return (top: baseRadius - 2, bottom: baseRadius + 2)
        }
    }
    
    func dynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        return baseHeight * 0.5
    }
    
    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        let width = baseWidth + widthOffset
        let height = style == .expanded ? baseHeight + 40 : baseHeight
        
        return .init(width: width, height: height)
    }
    
    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        let width = baseWidth + dynamicIslandWidthOffset
        let height = style == .expanded ? baseHeight + 45 : baseHeight
        
        return .init(width: width, height: height)
    }
    
    @MainActor
    func compactView() -> AnyView {
        AnyView(
            HudContentView(
                kind: kind,
                image: kind.symbolName(for: level),
                text: deviceName ?? kind.title,
                level: level,
                style: style,
                indicatorStyle: indicatorStyle,
                indicatorTintStyle: indicatorTintStyle,
                showsIndicatorGlow: showsIndicatorGlow
            )
        )
    }
    
    private var widthOffset: CGFloat {
        switch style {
        case .standard:
            switch indicatorStyle {
            case .bar:
                return kind == .keyboard ? 150 : 140
            case .circle:
                return 140
            }
            
        case .compact:
            switch indicatorStyle {
            case .bar:
                return 140
            case .circle:
                return 85
            }
            
        case .expanded:
            return 85
        }
    }
    
    private var dynamicIslandWidthOffset: CGFloat {
        switch style {
        case .standard:
            switch indicatorStyle {
            case .bar:
                return kind == .keyboard ? 140 : 130
            case .circle:
                return 125
            }
            
        case .compact:
            switch indicatorStyle {
            case .bar:
                return 130
            case .circle:
                return 60
            }
            
        case .expanded:
            return 160
        }
    }
}
