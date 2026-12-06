import SwiftUI

/// SwiftUI view protocol for compact notch presentations, modeled after Apple's Dynamic Island
/// `compactLeading` and `compactTrailing` regions on either side of the notch cutout.
protocol NotchCompactView: View {
    associatedtype CompactLeading: View
    associatedtype CompactTrailing: View

    @MainActor @ViewBuilder var compactLeading: CompactLeading { get }
    @MainActor @ViewBuilder var compactTrailing: CompactTrailing { get }

    /// Optional custom leading padding (unscaled). Return `nil` to use the default compact padding.
    var compactLeadingPadding: CGFloat? { get }
    /// Optional custom trailing padding (unscaled). Return `nil` to use the default compact padding.
    var compactTrailingPadding: CGFloat? { get }
}

extension NotchCompactView {
    var compactLeadingPadding: CGFloat? { nil }
    var compactTrailingPadding: CGFloat? { nil }

    @MainActor
    var compactBody: some View {
        NotchCompactContainerView(
            leadingPadding: compactLeadingPadding,
            trailingPadding: compactTrailingPadding
        ) {
            compactLeading
        } trailing: {
            compactTrailing
        }
    }

    @MainActor
    var body: some View {
        compactBody
    }
}

private struct NotchCompactContainerView<Leading: View, Trailing: View>: View {
    @Environment(\.notchScale) private var scale
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen

    let leadingPadding: CGFloat?
    let trailingPadding: CGFloat?
    let leading: Leading
    let trailing: Trailing

    init(
        leadingPadding: CGFloat?,
        trailingPadding: CGFloat?,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.leadingPadding = leadingPadding
        self.trailingPadding = trailingPadding
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        HStack {
            leading
            Spacer(minLength: 0)
            trailing
        }
        .padding(.leading, resolvedLeadingPadding)
        .padding(.trailing, resolvedTrailingPadding)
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
