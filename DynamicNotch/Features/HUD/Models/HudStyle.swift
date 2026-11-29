import SwiftUI

enum HudStyle: String, CaseIterable {
    case standard
    case compact
    case expanded

    var title: LocalizedStringKey {
        switch self {
        case .standard:
            return "settings.hud.style.standard"
        case .compact:
            return "settings.hud.style.compact"
        case .expanded:
            return "settings.hud.style.expandedCompact"
        }
    }

    var symbolName: String {
        switch self {
        case .standard:
            return "rectangle.and.text.magnifyingglass"
        case .compact:
            return "rectangle.compress.vertical"
        case .expanded:
            return "square.split.2x1"
        }
    }
}
