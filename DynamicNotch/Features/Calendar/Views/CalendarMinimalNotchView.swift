import SwiftUI
internal import EventKit

struct CalendarMinimalNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    @ObservedObject var calendarViewModel: CalendarViewModel

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 6 : 14 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? 7 : 14 }
    
    var compactLeading: some View {
        Image(systemName: "calendar")
            .font(.system(size: isNotchlessScreen ? 18 : 20, weight: .semibold))
            .foregroundStyle(.white)
    }

    var compactTrailing: some View {
        if calendarViewModel.nextEvent != nil {
            Text(calendarViewModel.formattedNextEventTime)
                .font(.system(size: 14, design: .rounded))
                .foregroundStyle(.red.gradient)
                .monospacedDigit()
        }
    }

    var minimal: some View {
        Image(systemName: "calendar")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
    }
}
