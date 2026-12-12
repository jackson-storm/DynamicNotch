import SwiftUI

struct TimerNotchView: View {
    let source: TimerSource

    init(source: TimerSource) {
        self.source = source
    }

    init(timerViewModel: TimerViewModel) {
        self.source = .system(timerViewModel)
    }

    var body: some View {
        Group {
            switch source {
            case .system(let vm):
                TimerMinimalNotchViewInternal(source: source, viewModel: vm)
                
            case .local(let vm):
                TimerMinimalNotchViewInternal(source: source, viewModel: vm)
            }
        }
    }
}

private struct TimerMinimalNotchViewInternal<VM: ObservableObject>: NotchCompactView {
    let source: TimerSource
    
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @ObservedObject var viewModel: VM

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 7 : 15 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 7 : 15 }

    var compactLeading: some View {
        TimerCompactIndicatorView(source: source, size: isNotchlessScreen ? 16 : 18, lineWidth: isNotchlessScreen ? 2.2 : 2.4)
    }

    var compactTrailing: some View {
        TimerCountdownText(source: source)
    }

    var minimal: some View {
        TimerCompactIndicatorView(source: source, size: 16, lineWidth: 2.2)
    }
}
