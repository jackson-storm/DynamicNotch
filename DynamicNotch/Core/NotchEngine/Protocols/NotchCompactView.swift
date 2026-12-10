import SwiftUI

enum NotchCompactPresentationStyle: Equatable, Sendable {
    case compact
    case splitLeading
    case minimal
}

private struct NotchCompactPresentationStyleKey: EnvironmentKey {
    static let defaultValue: NotchCompactPresentationStyle = .compact
}

extension EnvironmentValues {
    var notchCompactPresentationStyle: NotchCompactPresentationStyle {
        get { self[NotchCompactPresentationStyleKey.self] }
        set { self[NotchCompactPresentationStyleKey.self] = newValue }
    }
}

/// SwiftUI view protocol for compact and minimal notch presentations, modeled after Apple's Dynamic Island
/// `compactLeading`, `compactTrailing`, and `minimal` regions.
protocol NotchCompactView: View {
    associatedtype CompactLeading: View
    associatedtype CompactTrailing: View
    associatedtype Minimal: View

    @MainActor @ViewBuilder var compactLeading: CompactLeading { get }
    @MainActor @ViewBuilder var compactTrailing: CompactTrailing { get }
    @MainActor @ViewBuilder var minimal: Minimal { get }

    /// Optional custom leading padding (unscaled). Return `nil` to use the default compact padding.
    var compactLeadingPadding: CGFloat? { get }
    /// Optional custom trailing padding (unscaled). Return `nil` to use the default compact padding.
    var compactTrailingPadding: CGFloat? { get }
}

extension NotchCompactView {
    var compactLeadingPadding: CGFloat? { nil }
    var compactTrailingPadding: CGFloat? { nil }

    @MainActor @ViewBuilder
    var minimal: some View {
        compactLeading
    }

    @MainActor
    var compactBody: some View {
        NotchCompactContainerView(
            leadingPadding: compactLeadingPadding,
            trailingPadding: compactTrailingPadding
        ) {
            compactLeading
        } trailing: {
            compactTrailing
        } minimal: {
            minimal
        }
    }

    @MainActor
    var body: some View {
        compactBody
    }
}

private struct NotchCompactContainerView<Leading: View, Trailing: View, Minimal: View>: View {
    @Environment(\.notchScale) private var scale
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @Environment(\.notchCompactPresentationStyle) private var presentationStyle

    let leadingPadding: CGFloat?
    let trailingPadding: CGFloat?
    let leading: Leading
    let trailing: Trailing
    let minimal: Minimal

    init(
        leadingPadding: CGFloat?,
        trailingPadding: CGFloat?,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder minimal: () -> Minimal
    ) {
        self.leadingPadding = leadingPadding
        self.trailingPadding = trailingPadding
        self.leading = leading()
        self.trailing = trailing()
        self.minimal = minimal()
    }

    var body: some View {
        switch presentationStyle {
        case .compact:
            HStack {
                leading
                Spacer(minLength: 0)
                trailing
            }
            .padding(.leading, resolvedLeadingPadding)
            .padding(.trailing, resolvedTrailingPadding)

        case .splitLeading:
            HStack {
                leading
                Spacer(minLength: 0)
            }
            .padding(.leading, resolvedLeadingPadding)

        case .minimal:
            minimal
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var resolvedLeadingPadding: CGFloat {
        let base = leadingPadding ?? (isNotchlessScreen ? 7 : 14)
        return base.scaled(by: scale)
    }

    private var resolvedTrailingPadding: CGFloat {
        let base = trailingPadding ?? (isNotchlessScreen ? 9 : 16)
        return base.scaled(by: scale)
    }
}
