import XCTest
import SwiftUI
@testable import DynamicNotch

final class NotchViewModelIntegrationTests: XCTestCase {
    @MainActor
    func testHigherPriorityLiveActivityReplacesLowerPriority() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "low", priority: 10)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "low" }
        }

        viewModel.send(.showLiveActivity(TestNotchContent(id: "high", priority: 50)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "high" }
        }
    }

    @MainActor
    func testTemporaryNotificationSuspendsAndRestoresLiveActivity() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "live", priority: 10)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "live" }
        }

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "temporary", priority: 0),
                duration: 0.05
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "temporary" }
        }

        await assertEventually(timeout: 1.5) {
            await MainActor.run {
                viewModel.notchModel.temporaryNotificationContent == nil &&
                viewModel.notchModel.liveActivityContent?.id == "live"
            }
        }
    }

    @MainActor
    func testTemporaryNotificationAppearsImmediatelyWhenNotchIsEmpty() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.5,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "hud", priority: 0),
                duration: .infinity
            )
        )

        await assertEventually(timeout: 0.15) {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "hud" }
        }
    }

    @MainActor
    func testActivityPresentationHiddenCollapsesSurfaceWithoutClearingLiveActivity() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        viewModel.handleActiveContentTap()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        let expandedPresentedSize = await MainActor.run { viewModel.presentedNotchSize }

        viewModel.setActivityPresentationHidden(true)

        let hiddenState = await MainActor.run {
            (
                contentID: viewModel.notchModel.liveActivityContent?.id,
                isExpanded: viewModel.notchModel.isLiveActivityExpanded,
                presentedSize: viewModel.presentedNotchSize,
                baseWidth: viewModel.notchModel.baseWidth,
                baseHeight: viewModel.notchModel.baseHeight,
                canDismiss: viewModel.canDismissWithMouseDrag
            )
        }

        XCTAssertEqual(hiddenState.contentID, "expandable")
        XCTAssertTrue(hiddenState.isExpanded)
        XCTAssertEqual(hiddenState.presentedSize.width, hiddenState.baseWidth, accuracy: 0.001)
        XCTAssertEqual(hiddenState.presentedSize.height, hiddenState.baseHeight, accuracy: 0.001)
        XCTAssertFalse(hiddenState.canDismiss)

        viewModel.setActivityPresentationHidden(false)

        let restoredState = await MainActor.run {
            (
                contentID: viewModel.notchModel.liveActivityContent?.id,
                isExpanded: viewModel.notchModel.isLiveActivityExpanded,
                presentedSize: viewModel.presentedNotchSize
            )
        }

        XCTAssertEqual(restoredState.contentID, "expandable")
        XCTAssertTrue(restoredState.isExpanded)
        XCTAssertEqual(restoredState.presentedSize.width, expandedPresentedSize.width, accuracy: 0.001)
        XCTAssertEqual(restoredState.presentedSize.height, expandedPresentedSize.height, accuracy: 0.001)
    }

    @MainActor
    func testActivityPresentationHiddenKeepsProcessingLiveActivityUpdates() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "low", priority: 10)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "low" }
        }

        viewModel.setActivityPresentationHidden(true)
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "high",
                    priority: 50,
                    collapsedWidthOffset: 60
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "high" }
        }

        let hiddenPresentedSize = await MainActor.run {
            (
                presented: viewModel.presentedNotchSize,
                baseWidth: viewModel.notchModel.baseWidth,
                baseHeight: viewModel.notchModel.baseHeight
            )
        }

        XCTAssertEqual(hiddenPresentedSize.presented.width, hiddenPresentedSize.baseWidth, accuracy: 0.001)
        XCTAssertEqual(hiddenPresentedSize.presented.height, hiddenPresentedSize.baseHeight, accuracy: 0.001)

        viewModel.setActivityPresentationHidden(false)

        let restoredPresentedSize = await MainActor.run { viewModel.presentedNotchSize }

        XCTAssertGreaterThan(restoredPresentedSize.width, hiddenPresentedSize.baseWidth)
        XCTAssertEqual(restoredPresentedSize.height, hiddenPresentedSize.baseHeight, accuracy: 0.001)
    }

    @MainActor
    func testActivityPresentationHiddenKeepsTemporaryNotificationVisible() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "live", priority: 10)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "live" }
        }

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(
                    id: "temporary",
                    priority: 0,
                    collapsedWidthOffset: 80,
                    collapsedHeightOffset: 12
                ),
                duration: .infinity
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "temporary" }
        }

        let visibleTemporarySize = await MainActor.run { viewModel.presentedNotchSize }

        viewModel.setActivityPresentationHidden(true)

        let hiddenState = await MainActor.run {
            (
                displayedContentID: viewModel.displayedContent?.id,
                presentedSize: viewModel.presentedNotchSize,
                baseWidth: viewModel.notchModel.baseWidth,
                baseHeight: viewModel.notchModel.baseHeight
            )
        }

        XCTAssertEqual(hiddenState.displayedContentID, "temporary")
        XCTAssertGreaterThan(hiddenState.presentedSize.width, hiddenState.baseWidth)
        XCTAssertGreaterThan(hiddenState.presentedSize.height, hiddenState.baseHeight)
        XCTAssertEqual(hiddenState.presentedSize.width, visibleTemporarySize.width, accuracy: 0.001)
        XCTAssertEqual(hiddenState.presentedSize.height, visibleTemporarySize.height, accuracy: 0.001)
    }

    @MainActor
    func testActivityPresentationHiddenDisplaysLiveActivityWhenLocked() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "live", priority: 10, collapsedWidthOffset: 60)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "live" }
        }

        viewModel.setActivityPresentationHidden(true)

        let hiddenState = await MainActor.run {
            (
                displayedContentID: viewModel.displayedContent?.id,
                presentedSize: viewModel.presentedNotchSize,
                baseWidth: viewModel.notchModel.baseWidth
            )
        }
        XCTAssertNil(hiddenState.displayedContentID)
        XCTAssertEqual(hiddenState.presentedSize.width, hiddenState.baseWidth, accuracy: 0.001)

        // Lock screen engages
        viewModel.isLocked = true

        let lockedState = await MainActor.run {
            (
                displayedContentID: viewModel.displayedContent?.id,
                presentedSize: viewModel.presentedNotchSize,
                baseWidth: viewModel.notchModel.baseWidth
            )
        }
        XCTAssertEqual(lockedState.displayedContentID, "live")
        XCTAssertGreaterThan(lockedState.presentedSize.width, lockedState.baseWidth)

        // Unlock screen
        viewModel.isLocked = false

        let unlockedState = await MainActor.run {
            (
                displayedContentID: viewModel.displayedContent?.id,
                presentedSize: viewModel.presentedNotchSize,
                baseWidth: viewModel.notchModel.baseWidth
            )
        }
        XCTAssertNil(unlockedState.displayedContentID)
        XCTAssertEqual(unlockedState.presentedSize.width, unlockedState.baseWidth, accuracy: 0.001)
    }

    @MainActor
    func testStrokeRemainsVisibleUntilCloseAnimationFinishes() async {
        let animations = NotchAnimations(
            hideContent: .linear(duration: 0.01),
            showContent: .linear(duration: 0.01),
            showLiveActivtyMinimal: .linear(duration: 0.01),
            expandLiveActivity: .linear(duration: 0.01),
            collapseLiveActivity: .linear(duration: 0.01),
            updateContent: .linear(duration: 0.01),
            stretchReset: .linear(duration: 0.01),
            focusDismissBounce: .linear(duration: 0.01),
            strokeVisibility: .linear(duration: 0.01),
            notchVisibility: .linear(duration: 0.01),
            transitionDelay: 0.01,
            queuePacingDelay: 0
        )

        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            animations: animations,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "live", priority: 10)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "live" }
        }

        viewModel.handleStrokeVisibility()
        XCTAssertTrue(viewModel.showNotch)
        XCTAssertTrue(viewModel.shouldRenderStroke)

        viewModel.send(.hideLiveActivity(id: "live"))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.content == nil }
        }

        viewModel.handleStrokeVisibility()
        XCTAssertTrue(viewModel.showNotch)
        XCTAssertTrue(viewModel.shouldRenderStroke)

        try? await Task.sleep(nanoseconds: 5_000_000)

        XCTAssertTrue(viewModel.showNotch)
        XCTAssertTrue(viewModel.shouldRenderStroke)

        await assertEventually(timeout: 1.0) {
            await MainActor.run {
                viewModel.showNotch == false && viewModel.shouldRenderStroke == false
            }
        }
    }

    @MainActor
    func testHoverExpandInteractionBecomesAvailableForExpandableLiveActivity() async {
        let hoverDelay: TimeInterval = 0.41
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(
                notchExpandInteraction: .hover,
                notchPressHoldDuration: hoverDelay
            ),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "hover-expand",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 120,
                    expandedHeightOffset: 60
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "hover-expand" }
        }

        let state = await MainActor.run {
            (
                hover: viewModel.shouldExpandActiveContentOnHover,
                click: viewModel.shouldExpandActiveContentOnClick,
                pressAndHold: viewModel.shouldExpandActiveContentOnPressAndHold
            )
        }

        XCTAssertTrue(state.hover)
        XCTAssertFalse(state.click)
        XCTAssertFalse(state.pressAndHold)
    }

    @MainActor
    func testHidingCurrentLiveActivityRestoresNextHighestPriorityActivity() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "low", priority: 10)))
        viewModel.send(.showLiveActivity(TestNotchContent(id: "high", priority: 50)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "high" }
        }

        viewModel.send(.hideLiveActivity(id: "high"))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "low" }
        }
    }

    @MainActor
    func testDismissActiveContentHidesTemporaryNotificationAndRestoresLiveActivity() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "live", priority: 10)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "live" }
        }

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "temporary", priority: 0),
                duration: .infinity
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "temporary" }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.temporaryNotificationContent == nil &&
                viewModel.notchModel.liveActivityContent?.id == "live"
            }
        }
    }

    @MainActor
    func testDismissActiveContentRemovesVisibleLiveActivityAndShowsNextHighest() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "low", priority: 10)))
        viewModel.send(.showLiveActivity(TestNotchContent(id: "high", priority: 50)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "high" }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "low" }
        }
    }

    @MainActor
    func testDismissActiveContentCollapsesExpandedTimerInsteadOfHidingIt() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        let timerViewModel = TimerViewModel(monitor: InactiveClockTimerMonitor())
        let settingsViewModel = SettingsViewModel()
        TestLifetime.retain(viewModel)
        TestLifetime.retain(timerViewModel)
        TestLifetime.retain(settingsViewModel)

        viewModel.send(
            .showLiveActivity(
                TimerNotchContent(
                    timerViewModel: timerViewModel,
                    settingsViewModel: settingsViewModel
                )
            )
        )

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == NotchContentRegistry.Media.timer.id
            }
        }

        viewModel.handleActiveContentTap()
        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == NotchContentRegistry.Media.timer.id &&
                !viewModel.notchModel.isLiveActivityExpanded
            }
        }
    }

    @MainActor
    func testRestoreDismissedContentBringsBackLastLiveActivity() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "low", priority: 10)))
        viewModel.send(.showLiveActivity(TestNotchContent(id: "high", priority: 50)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "high" }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "low" &&
                viewModel.canRestoreDismissedContent
            }
        }

        viewModel.restoreDismissedContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "high" &&
                viewModel.canRestoreDismissedContent == false
            }
        }
    }

    @MainActor
    func testRestoreDismissedContentWalksBackThroughDismissedLiveActivityStack() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "low", priority: 10)))
        viewModel.send(.showLiveActivity(TestNotchContent(id: "mid", priority: 30)))
        viewModel.send(.showLiveActivity(TestNotchContent(id: "high", priority: 50)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "high" }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "mid" &&
                viewModel.canRestoreDismissedContent
            }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "low" &&
                viewModel.canRestoreDismissedContent
            }
        }

        viewModel.restoreDismissedContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "mid" &&
                viewModel.canRestoreDismissedContent
            }
        }

        viewModel.restoreDismissedContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "high" &&
                viewModel.canRestoreDismissedContent == false
            }
        }
    }

    @MainActor
    func testHidingDismissedLiveActivityRemovesItFromRestoreStack() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "low", priority: 10)))
        viewModel.send(.showLiveActivity(TestNotchContent(id: "high", priority: 50)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "high" }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "low" &&
                viewModel.canRestoreDismissedContent
            }
        }

        viewModel.send(.hideLiveActivity(id: "high"))

        try? await Task.sleep(nanoseconds: 50_000_000)

        let canRestore = await MainActor.run { viewModel.canRestoreDismissedContent }
        XCTAssertFalse(canRestore)

        viewModel.restoreDismissedContent()

        try? await Task.sleep(nanoseconds: 50_000_000)

        let visibleID = await MainActor.run { viewModel.notchModel.liveActivityContent?.id }
        XCTAssertEqual(visibleID, "low")
    }

    @MainActor
    func testRestoreDismissedContentBringsBackLastTemporaryNotification() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "live", priority: 10)))
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "live" }
        }

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "temporary", priority: 0),
                duration: .infinity
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "temporary" }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.temporaryNotificationContent == nil &&
                viewModel.notchModel.liveActivityContent?.id == "live" &&
                viewModel.canRestoreDismissedContent
            }
        }

        viewModel.restoreDismissedContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.temporaryNotificationContent?.id == "temporary" &&
                viewModel.canRestoreDismissedContent == false
            }
        }
    }

    @MainActor
    func testDuplicateTemporaryNotificationRestartsLifetimeInsteadOfUsingOldTimer() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "temporary", priority: 0),
                duration: 0.05
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "temporary" }
        }

        try? await Task.sleep(nanoseconds: 30_000_000)

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "temporary", priority: 0),
                duration: 0.2
            )
        )

        try? await Task.sleep(nanoseconds: 80_000_000)

        let isStillVisible = await MainActor.run {
            viewModel.notchModel.temporaryNotificationContent?.id == "temporary"
        }
        XCTAssertTrue(isStillVisible, "The refreshed temporary notification should survive the old timer.")

        await assertEventually(timeout: 1.0) {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent == nil }
        }
    }

    @MainActor
    func testTappingExpandableLiveActivityUsesExpandedPresentation() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    collapsedWidthOffset: 20,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        let collapsedSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.handleActiveContentTap()
        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }
        let expandedSize = await MainActor.run { viewModel.notchModel.size }

        XCTAssertGreaterThan(expandedSize.width, collapsedSize.width)
        XCTAssertGreaterThan(expandedSize.height, collapsedSize.height)
    }

    @MainActor
    func testPresentedNotchSizeKeepsOpeningTransitionUnstaged() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 90
                )
            )
        )
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        let collapsedPresentedSize = await MainActor.run { viewModel.presentedNotchSize }

        viewModel.handleActiveContentTap()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        let presentedExpandedSize = await MainActor.run { viewModel.presentedNotchSize }
        let expandedSize = await MainActor.run { viewModel.notchModel.size }

        XCTAssertGreaterThan(presentedExpandedSize.width, collapsedPresentedSize.width)
        XCTAssertGreaterThan(presentedExpandedSize.height, collapsedPresentedSize.height)
        XCTAssertEqual(presentedExpandedSize.height, expandedSize.height, accuracy: 0.001)
    }



    @MainActor
    func testTappingNonExpandableLiveActivityKeepsCollapsedPresentation() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "static", priority: 10)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "static" }
        }

        let collapsedSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.handleActiveContentTap()

        let isExpanded = await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        let currentSize = await MainActor.run { viewModel.notchModel.size }

        XCTAssertFalse(isExpanded)
        XCTAssertEqual(currentSize.width, collapsedSize.width, accuracy: 0.001)
        XCTAssertEqual(currentSize.height, collapsedSize.height, accuracy: 0.001)
    }

    @MainActor
    func testTappingDownloadLiveActivityUsesExpandedPresentation() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        let settingsViewModel = SettingsViewModel()
        let downloadViewModel = DownloadViewModel(monitor: FakeFileDownloadMonitor())
        TestLifetime.retain(viewModel)
        TestLifetime.retain(downloadViewModel)

        viewModel.send(.showLiveActivity(DownloadNotchContent(downloadViewModel: downloadViewModel, settingsViewModel: settingsViewModel)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == NotchContentRegistry.Media.download.id }
        }

        let collapsedSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.handleActiveContentTap()
        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }
        let expandedSize = await MainActor.run { viewModel.notchModel.size }

        XCTAssertGreaterThan(expandedSize.height, collapsedSize.height)
    }

    @MainActor
    func testOutsideClickHidesExpandedLiveActivityThenRestoresCollapsedPresentation() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.05,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        viewModel.handleActiveContentTap()
        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        viewModel.handleOutsideClick()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent == nil }
        }

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "expandable" &&
                !viewModel.notchModel.isLiveActivityExpanded
            }
        }
    }

    @MainActor
    func testDismissActiveContentHidesExpandedLiveActivityThenRestoresCollapsedPresentation() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.05,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        viewModel.handleActiveContentTap()
        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent == nil }
        }

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "expandable" &&
                !viewModel.notchModel.isLiveActivityExpanded
            }
        }
    }

    @MainActor
    func testOutsideClickDoesNotDismissTemporaryNotification() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(.showLiveActivity(TestNotchContent(id: "live", priority: 10)))

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "live" }
        }

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "temporary", priority: 0),
                duration: .infinity
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "temporary" }
        }

        viewModel.handleOutsideClick()

        let temporaryID = await MainActor.run {
            viewModel.notchModel.temporaryNotificationContent?.id
        }
        let liveActivityID = await MainActor.run {
            viewModel.notchModel.liveActivityContent?.id
        }

        XCTAssertEqual(temporaryID, "temporary")
        XCTAssertNil(liveActivityID)
    }

    @MainActor
    func testTemporaryNotificationCollapsesExpandedLiveActivityBeforeRestore() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        viewModel.handleActiveContentTap()
        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "temporary", priority: 0),
                duration: .infinity
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "temporary" }
        }

        let isExpandedWhileTemporary = await MainActor.run {
            viewModel.notchModel.isLiveActivityExpanded
        }
        XCTAssertFalse(isExpandedWhileTemporary)

        viewModel.dismissActiveContent()

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.temporaryNotificationContent == nil &&
                viewModel.notchModel.liveActivityContent?.id == "expandable"
            }
        }

        let isExpandedAfterRestore = await MainActor.run {
            viewModel.notchModel.isLiveActivityExpanded
        }
        XCTAssertFalse(isExpandedAfterRestore)
    }

    @MainActor
    func testUpdateDimensionsAppliesSettingsOffsets() {
        let baseSettings = TestNotchSettings()
        let offsetSettings = TestNotchSettings(notchWidth: 7, notchHeight: 3)
        let screenMetricsProvider: (any NotchSettingsProviding) -> NotchScreenMetrics? = { _ in
            (width: 1440, topInset: 74, notchSize: CGSize(width: 190, height: 74))
        }

        let baseViewModel = NotchViewModel(
            settings: baseSettings,
            screenMetricsProvider: screenMetricsProvider
        )
        let offsetViewModel = NotchViewModel(
            settings: offsetSettings,
            screenMetricsProvider: screenMetricsProvider
        )
        TestLifetime.retain(baseViewModel)
        TestLifetime.retain(offsetViewModel)

        XCTAssertEqual(offsetViewModel.notchModel.baseWidth - baseViewModel.notchModel.baseWidth, 7, accuracy: 0.001)
        XCTAssertEqual(offsetViewModel.notchModel.baseHeight - baseViewModel.notchModel.baseHeight, 3, accuracy: 0.001)
    }

    @MainActor
    func testUpdateDimensionsUsesSelectedDisplayMetrics() {
        let settings = TestNotchSettings(displayLocation: .builtIn)
        let viewModel = NotchViewModel(
            settings: settings,
            screenMetricsProvider: { settings in
                switch settings.displayLocation {
                case .builtIn:
                    return (width: 1512, topInset: 74, notchSize: CGSize(width: 206, height: 37))
                case .main:
                    return (width: 1728, topInset: 0, notchSize: nil)
                case .specific:
                    return (width: 1600, topInset: 0, notchSize: nil)
                }
            }
        )
        TestLifetime.retain(viewModel)

        XCTAssertEqual(viewModel.notchModel.baseWidth, 222.245, accuracy: 0.01)
        XCTAssertEqual(viewModel.notchModel.baseHeight, 37.0, accuracy: 0.001)

        settings.displayLocation = .main
        viewModel.updateDimensions()

        let mainScale = max(0.35, CGFloat(1728) / 1440.0)
        XCTAssertEqual(viewModel.notchModel.baseWidth, 83.56, accuracy: 0.01)
        XCTAssertEqual(viewModel.notchModel.baseHeight, 31.0, accuracy: 0.001)
    }

    @MainActor
    func testUpdateDimensionsUsesSpecificDisplayMetrics() {
        let settings = TestNotchSettings(
            displayLocation: .specific,
            screenSelectionPreferences: NotchScreenSelectionPreferences(
                displayLocation: .specific,
                preferredDisplayUUID: "EXTERNAL",
                allowsAutomaticDisplaySwitching: false
            )
        )
        let viewModel = NotchViewModel(
            settings: settings,
            screenMetricsProvider: { settings in
                switch settings.screenSelectionPreferences.displayLocation {
                case .builtIn:
                    return (width: 1512, topInset: 74, notchSize: CGSize(width: 206, height: 37))
                case .main:
                    return (width: 1728, topInset: 0, notchSize: nil)
                case .specific:
                    return (width: 1920, topInset: 0, notchSize: nil)
                }
            }
        )
        TestLifetime.retain(viewModel)

        let scale = max(0.35, CGFloat(1920) / 1440.0)
        XCTAssertEqual(viewModel.notchModel.baseWidth, 87.13, accuracy: 0.01)
        XCTAssertEqual(viewModel.notchModel.baseHeight, 31.0, accuracy: 0.01)
    }

    @MainActor
    func testDismissSwipeCompressesCollapsedNotchAlongWidth() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "collapsed",
                    priority: 10,
                    collapsedWidthOffset: 28,
                    collapsedHeightOffset: 0
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "collapsed" }
        }

        let collapsedSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.updateSwipeStretch(for: .dismiss, progress: 1)

        let interactiveSize = await MainActor.run { viewModel.interactiveNotchSize }
        let blurRadius = await MainActor.run { viewModel.contentResizeBlurRadius }
        let opacity = await MainActor.run { viewModel.contentResizeOpacity }

        XCTAssertLessThan(interactiveSize.width, collapsedSize.width)
        XCTAssertEqual(interactiveSize.height, collapsedSize.height, accuracy: 0.001)
        XCTAssertGreaterThan(blurRadius, 0)
        XCTAssertLessThan(opacity, 1)
    }

    @MainActor
    func testDismissSwipeCompressesExpandedNotchAlongHeight() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expanded",
                    priority: 10,
                    collapsedWidthOffset: 0,
                    collapsedHeightOffset: 0,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expanded" }
        }

        viewModel.handleActiveContentTap()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        let expandedSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.updateSwipeStretch(for: .dismiss, progress: 1)

        let baseCornerRadius = await MainActor.run { viewModel.notchModel.cornerRadius }
        let interactiveSize = await MainActor.run { viewModel.interactiveNotchSize }
        let interactiveCornerRadius = await MainActor.run { viewModel.interactiveCornerRadius }
        let blurRadius = await MainActor.run { viewModel.contentResizeBlurRadius }
        let opacity = await MainActor.run { viewModel.contentResizeOpacity }

        XCTAssertEqual(interactiveSize.width, expandedSize.width, accuracy: 0.001)
        XCTAssertLessThan(interactiveSize.height, expandedSize.height)
        XCTAssertEqual(interactiveCornerRadius.top, baseCornerRadius.top, accuracy: 0.001)
        XCTAssertEqual(interactiveCornerRadius.bottom, baseCornerRadius.bottom, accuracy: 0.001)
        XCTAssertGreaterThan(blurRadius, 0)
        XCTAssertLessThan(opacity, 1)
    }

    @MainActor
    func testHorizontalDismissSwipeCompressesNotchAlongWidthAndKeepsHeight() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expanded",
                    priority: 10,
                    collapsedWidthOffset: 0,
                    collapsedHeightOffset: 0,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expanded" }
        }

        viewModel.handleActiveContentTap()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        let expandedSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.updateSwipeStretch(for: .horizontalDismiss, progress: 1)

        let interactiveSize = await MainActor.run { viewModel.interactiveNotchSize }
        let blurRadius = await MainActor.run { viewModel.contentResizeBlurRadius }
        let opacity = await MainActor.run { viewModel.contentResizeOpacity }

        XCTAssertLessThan(interactiveSize.width, expandedSize.width)
        XCTAssertEqual(interactiveSize.height, expandedSize.height, accuracy: 0.001)
        XCTAssertGreaterThan(blurRadius, 0)
        XCTAssertLessThan(opacity, 1)
    }

    @MainActor
    func testHorizontalExpandSwipeIncreasesWidthAndKeepsHeight() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "horizontalExpandTest",
                    priority: 10,
                    collapsedWidthOffset: 20,
                    collapsedHeightOffset: 0,
                    isExpandable: true,
                    expandedWidthOffset: 120,
                    expandedHeightOffset: 60
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "horizontalExpandTest" }
        }

        let baseSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.updateSwipeStretch(for: .horizontalExpand, progress: 1)

        let interactiveSize = await MainActor.run { viewModel.interactiveNotchSize }
        let blurRadius = await MainActor.run { viewModel.contentResizeBlurRadius }
        let opacity = await MainActor.run { viewModel.contentResizeOpacity }

        XCTAssertGreaterThan(interactiveSize.width, baseSize.width)
        XCTAssertEqual(interactiveSize.height, baseSize.height, accuracy: 0.001)
        XCTAssertGreaterThan(blurRadius, 0)
        XCTAssertLessThan(opacity, 1)
    }

    @MainActor
    func testHorizontalDismissSwipeAvailabilityInCompactAndExpandedModes() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "compact",
                    priority: 10,
                    collapsedWidthOffset: 20,
                    collapsedHeightOffset: 0,
                    isExpandable: true
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "compact" }
        }

        // Compact: both trackpad and mouse horizontal swipe are allowed
        XCTAssertTrue(viewModel.canDismissWithHorizontalTrackpadSwipe)
        XCTAssertTrue(viewModel.canDismissWithHorizontalMouseDrag)

        // Expand:
        viewModel.handleActiveContentTap()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        // Expanded: both trackpad and mouse horizontal dismiss are allowed
        XCTAssertTrue(viewModel.canDismissWithHorizontalTrackpadSwipe)
        XCTAssertTrue(viewModel.canDismissWithHorizontalMouseDrag)
    }

    @MainActor
    func testHorizontalDismissSwipeStopsAtBaseWidth() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        let baseWidth = await MainActor.run { viewModel.notchModel.baseWidth }

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "compactSmallOffset",
                    priority: 10,
                    collapsedWidthOffset: 10,
                    collapsedHeightOffset: 0
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "compactSmallOffset" }
        }

        let initialSize = await MainActor.run { viewModel.notchModel.size }
        XCTAssertEqual(initialSize.width, baseWidth + 10, accuracy: 0.001)

        // Test gradual deceleration as width approaches baseWidth
        viewModel.updateSwipeStretch(for: .horizontalDismiss, progress: 0.3)
        let sizeAt03 = await MainActor.run { viewModel.interactiveNotchSize }

        viewModel.updateSwipeStretch(for: .horizontalDismiss, progress: 0.8)
        let sizeAt08 = await MainActor.run { viewModel.interactiveNotchSize }

        viewModel.updateSwipeStretch(for: .horizontalDismiss, progress: 1.5)
        let sizeAt15 = await MainActor.run { viewModel.interactiveNotchSize }

        // Width decelerates smoothly: change between 0.3 and 0.8 is larger than between 0.8 and 1.5
        let delta1 = sizeAt03.width - sizeAt08.width
        let delta2 = sizeAt08.width - sizeAt15.width
        XCTAssertGreaterThan(delta1, delta2)

        // Width never drops below baseWidth and asymptotically approaches it
        XCTAssertGreaterThanOrEqual(sizeAt15.width, baseWidth)
        XCTAssertEqual(sizeAt15.width, baseWidth, accuracy: 0.5)
    }

    @MainActor
    func testGradualDecelerationAsWidthExpandsWithoutHardLimits() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandDecelerationTest",
                    priority: 10,
                    collapsedWidthOffset: 20,
                    collapsedHeightOffset: 0,
                    isExpandable: true
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandDecelerationTest" }
        }

        let initialSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.updateSwipeStretch(for: .horizontalExpand, progress: 0.3)
        let sizeAt03 = await MainActor.run { viewModel.interactiveNotchSize }

        viewModel.updateSwipeStretch(for: .horizontalExpand, progress: 0.8)
        let sizeAt08 = await MainActor.run { viewModel.interactiveNotchSize }

        viewModel.updateSwipeStretch(for: .horizontalExpand, progress: 1.5)
        let sizeAt15 = await MainActor.run { viewModel.interactiveNotchSize }

        viewModel.updateSwipeStretch(for: .horizontalExpand, progress: 2.5)
        let sizeAt25 = await MainActor.run { viewModel.interactiveNotchSize }

        // Width expands continuously beyond 1.5 without hard stop
        XCTAssertGreaterThan(sizeAt03.width, initialSize.width)
        XCTAssertGreaterThan(sizeAt08.width, sizeAt03.width)
        XCTAssertGreaterThan(sizeAt15.width, sizeAt08.width)
        XCTAssertGreaterThan(sizeAt25.width, sizeAt15.width)

        // Expansion rate gradually decelerates smoothly
        let delta1 = sizeAt08.width - sizeAt03.width
        let delta2 = sizeAt15.width - sizeAt08.width
        let delta3 = sizeAt25.width - sizeAt15.width
        XCTAssertGreaterThan(delta1, delta2)
        XCTAssertGreaterThan(delta2, delta3)
    }

    @MainActor
    func testSimultaneousVerticalAndHorizontalDismissSwipeCompressesBothDimensionsInExpandedMode() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "simultaneous",
                    priority: 10,
                    collapsedWidthOffset: 30,
                    collapsedHeightOffset: 0,
                    isExpandable: true,
                    expandedWidthOffset: 120,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "simultaneous" }
        }

        viewModel.handleActiveContentTap()

        await assertEventually {
            await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        }

        let initialSize = await MainActor.run { viewModel.notchModel.size }
        XCTAssertGreaterThan(initialSize.height, viewModel.notchModel.baseHeight)
        XCTAssertGreaterThan(initialSize.width, viewModel.notchModel.baseWidth)

        // Simultaneous swipe stretch
        viewModel.updateSwipeStretch(
            for: .simultaneousDismiss(verticalProgress: 0.8, horizontalProgress: 0.8),
            progress: 0.8
        )

        let compressedSize = await MainActor.run { viewModel.interactiveNotchSize }
        XCTAssertLessThan(compressedSize.width, initialSize.width)
        XCTAssertLessThan(compressedSize.height, initialSize.height)

        let blur = await MainActor.run { viewModel.contentResizeBlurRadius }
        let opacity = await MainActor.run { viewModel.contentResizeOpacity }
        XCTAssertGreaterThan(blur, 0)
        XCTAssertLessThan(opacity, 1.0)
    }

    @MainActor
    func testCombinedHorizontalAndVerticalSwipeStretchesBothDimensions() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "combined2D",
                    priority: 10,
                    collapsedWidthOffset: 30,
                    collapsedHeightOffset: 0,
                    isExpandable: true
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "combined2D" }
        }

        XCTAssertTrue(viewModel.canDismissWithMouseDrag)
        XCTAssertTrue(viewModel.canDismissWithTrackpadSwipe)

        let initialSize = await MainActor.run { viewModel.notchModel.size }

        viewModel.updateSwipeStretch(
            for: .combined(
                verticalDirection: .down,
                verticalProgress: 1.0,
                horizontalDirection: .outward,
                horizontalProgress: 1.0
            ),
            progress: 1.0
        )

        let stretchedSize = await MainActor.run { viewModel.interactiveNotchSize }
        XCTAssertGreaterThan(stretchedSize.width, initialSize.width)
        XCTAssertEqual(stretchedSize.height, initialSize.height, accuracy: 0.001)
    }

    @MainActor
    func testTapToExpandSettingBlocksExpansion() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(isNotchTapToExpandEnabled: false),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        viewModel.handleActiveContentTap()

        let isExpanded = await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
        XCTAssertFalse(isExpanded)
    }

    @MainActor
    func testUpdateDimensionsSetsTopInset() {
        let settings = TestNotchSettings()
        let viewModel = NotchViewModel(
            settings: settings,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 42, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModel)

        XCTAssertEqual(viewModel.topInset, 42, accuracy: 0.001)

        let viewModelNoNotch = NotchViewModel(
            settings: settings,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModelNoNotch)

        XCTAssertEqual(viewModelNoNotch.topInset, 0, accuracy: 0.001)
    }

    @MainActor
    func testDynamicIslandCornerRadiusCoefficients() async {
        let settings = TestNotchSettings()
        let viewModel = NotchViewModel(
            settings: settings,
            hideDelay: 0.05,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModel)

        // 1. In collapsed state, should be height * 0.5
        let (collapsedRadius, collapsedHeight) = await MainActor.run {
            (viewModel.dynamicIslandCornerRadius, viewModel.presentedNotchSize.height)
        }
        XCTAssertEqual(collapsedRadius, collapsedHeight * 0.5, accuracy: 0.001)

        // Send expandable content and expand it
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "expandable",
                    priority: 10,
                    isExpandable: true,
                    expandedWidthOffset: 140,
                    expandedHeightOffset: 80
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "expandable" }
        }

        viewModel.handleActiveContentTap()

        await assertEventually {
            await MainActor.run { viewModel.isDisplayingExpandedLiveActivity }
        }

        // 2. In expanded state, should be height * 0.2
        let (expandedRadius, expandedHeight) = await MainActor.run {
            (viewModel.dynamicIslandCornerRadius, viewModel.presentedNotchSize.height)
        }
        XCTAssertEqual(expandedRadius, expandedHeight * 0.2, accuracy: 0.001)
    }

    @MainActor
    func testSwipeDismissAndRestoreIncreasesCornerRadiusWhenHeightExceedsBaseHeightForDynamicIsland() async {
        let settings = TestNotchSettings()
        let viewModel = NotchViewModel(
            settings: settings,
            hideDelay: 0.05,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: CGSize(width: 190, height: 32))
            }
        )
        TestLifetime.retain(viewModel)

        // Content with height > baseHeight (collapsedHeightOffset = 10)
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "tallerContent",
                    priority: 10,
                    collapsedWidthOffset: 95,
                    collapsedHeightOffset: 10
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "tallerContent" }
        }

        let initialRadius = viewModel.dynamicIslandCornerRadius

        // Test restore swipe
        viewModel.updateSwipeStretch(for: .restore, progress: 1.0)
        let restoreRadius = viewModel.dynamicIslandCornerRadius
        XCTAssertGreaterThan(restoreRadius, initialRadius)

        // Test dismiss swipe
        viewModel.updateSwipeStretch(for: .dismiss, progress: 1.0)
        let dismissRadius = viewModel.dynamicIslandCornerRadius
        XCTAssertGreaterThan(dismissRadius, initialRadius)

        // Reset
        viewModel.resetSwipeStretch()
        await assertEventually {
            await MainActor.run {
                viewModel.dynamicIslandCornerRadius == initialRadius
            }
        }
        let resetRadius = viewModel.dynamicIslandCornerRadius
        XCTAssertEqual(resetRadius, initialRadius, accuracy: 0.001)
    }

    @MainActor
    func testSwipeDismissAndRestoreDoesNotIncreaseCornerRadiusForPhysicalNotch() async {
        let settings = TestNotchSettings()
        let viewModel = NotchViewModel(
            settings: settings,
            hideDelay: 0.05,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 74, notchSize: CGSize(width: 190, height: 74))
            }
        )
        TestLifetime.retain(viewModel)

        // Content with height > baseHeight (collapsedHeightOffset = 10)
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "tallerContent",
                    priority: 10,
                    collapsedWidthOffset: 95,
                    collapsedHeightOffset: 10
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "tallerContent" }
        }

        let initialRadius = viewModel.interactiveCornerRadius

        // Test restore swipe
        viewModel.updateSwipeStretch(for: .restore, progress: 1.0)
        let restoreRadius = viewModel.interactiveCornerRadius
        XCTAssertEqual(restoreRadius.bottom, initialRadius.bottom, accuracy: 0.001)

        // Test dismiss swipe
        viewModel.updateSwipeStretch(for: .dismiss, progress: 1.0)
        let dismissRadius = viewModel.interactiveCornerRadius
        XCTAssertEqual(dismissRadius.bottom, initialRadius.bottom, accuracy: 0.001)
    }

    @MainActor
    func testSwipeDismissAndRestoreIncreasesCornerRadiusWhenHeightEqualsBaseHeight() async {
        let settings = TestNotchSettings()
        let viewModel = NotchViewModel(
            settings: settings,
            hideDelay: 0.05,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: CGSize(width: 190, height: 32))
            }
        )
        TestLifetime.retain(viewModel)

        // Content with height == baseHeight (collapsedHeightOffset = 0)
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "baseHeightContent",
                    priority: 10,
                    collapsedWidthOffset: 95,
                    collapsedHeightOffset: 0
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "baseHeightContent" }
        }

        let initialRadius = viewModel.dynamicIslandCornerRadius

        viewModel.updateSwipeStretch(for: .restore, progress: 1.0)
        let restoreRadius = viewModel.dynamicIslandCornerRadius
        XCTAssertGreaterThan(restoreRadius, initialRadius)

        viewModel.updateSwipeStretch(for: .dismiss, progress: 1.0)
        let dismissRadius = viewModel.dynamicIslandCornerRadius
        XCTAssertGreaterThan(dismissRadius, initialRadius)
    }

    @MainActor
    func testShouldApplyPressScaleForTemporaryNotificationHonorsAllowsPressScaleEffect() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        // Temporary notification with allowsPressScaleEffect = true
        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "scaleAllowed", priority: 10, allowsPressScaleEffect: true),
                duration: 5.0
            )
        )
        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "scaleAllowed" }
        }
        XCTAssertTrue(viewModel.shouldApplyPressScale)

        // Temporary notification with allowsPressScaleEffect = false
        viewModel.send(
            .showTemporaryNotification(
                TestNotchContent(id: "scaleDisallowed", priority: 20, allowsPressScaleEffect: false),
                duration: 5.0
            )
        )
        await assertEventually {
            await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "scaleDisallowed" }
        }
        XCTAssertFalse(viewModel.shouldApplyPressScale)
    }

    @MainActor
    func testShouldApplyPressScaleForLiveActivityOnlyWhenCompact() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0
        )
        TestLifetime.retain(viewModel)

        // Compact / minimalistic live activity: scaleEffect enabled
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(id: "liveActivity", priority: 10, isExpandable: true)
            )
        )
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "liveActivity" }
        }
        XCTAssertTrue(viewModel.shouldApplyPressScale)

        // Expanded live activity: scaleEffect disabled
        viewModel.expandActiveLiveActivity()
        await assertEventually {
            await MainActor.run { viewModel.notchModel.isPresentingExpandedLiveActivity }
        }
        XCTAssertFalse(viewModel.shouldApplyPressScale)

        // Compact live activity with allowsPressScaleEffect = false: scaleEffect disabled
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(id: "liveActivityNoScale", priority: 30, allowsPressScaleEffect: false)
            )
        )
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "liveActivityNoScale" }
        }
        XCTAssertFalse(viewModel.shouldApplyPressScale)

        // Compact live activity with allowsCompactPressScaleEffect = false: scaleEffect disabled
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(id: "liveActivityNoCompactScale", priority: 40, allowsCompactPressScaleEffect: false)
            )
        )
        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "liveActivityNoCompactScale" }
        }
        XCTAssertFalse(viewModel.shouldApplyPressScale)
    }

    @MainActor
    func testSecondaryLiveActivityExcludesContentWithoutMinimalSupport() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "noMinimal",
                    priority: 10,
                    supportsMinimalPresentation: false
                )
            )
        )
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "primary",
                    priority: 50,
                    supportsMinimalPresentation: true
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "primary" }
        }

        let secondaryID = await MainActor.run { viewModel.notchModel.secondaryLiveActivityContent?.id }
        XCTAssertNil(secondaryID)
    }

    @MainActor
    func testTallLiveActivityOpensFullWidthWithoutSplitLeadingWhenMinimalBubbleExists() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "minimalSupported",
                    priority: 10,
                    collapsedWidthOffset: 65,
                    supportsMinimalPresentation: true
                )
            )
        )
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "tallLive",
                    priority: 50,
                    collapsedWidthOffset: 220,
                    collapsedHeightOffset: 135,
                    supportsMinimalPresentation: false
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "tallLive" }
        }

        let state = await MainActor.run {
            (
                size: viewModel.notchModel.size,
                baseWidth: viewModel.notchModel.baseWidth,
                baseHeight: viewModel.notchModel.baseHeight,
                displayedSecondary: viewModel.displayedSecondaryLiveActivityContent?.id,
                isSplit: viewModel.isSplitMinimalLeadingActive,
                splitOffsetX: viewModel.splitLeadingOffsetX
            )
        }

        XCTAssertEqual(state.size.width, state.baseWidth + 220, accuracy: 0.001)
        XCTAssertEqual(state.size.height, state.baseHeight + 135, accuracy: 0.001)
        XCTAssertNil(state.displayedSecondary)
        XCTAssertFalse(state.isSplit)
        XCTAssertEqual(state.splitOffsetX, 0, accuracy: 0.001)
    }

    @MainActor
    func testDismissAndHorizontalDismissKeepBaseWidthWhenAlreadyAtBaseWidthForPhysicalNotch() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 74, notchSize: CGSize(width: 190, height: 74))
            }
        )
        TestLifetime.retain(viewModel)

        let baseWidth = await MainActor.run { viewModel.notchModel.baseWidth }

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "baseWidthPhysical",
                    priority: 10,
                    collapsedWidthOffset: 0,
                    collapsedHeightOffset: 0
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "baseWidthPhysical" }
        }

        viewModel.updateSwipeStretch(for: .dismiss, progress: 1.0)
        let dismissWidth = await MainActor.run { viewModel.interactiveNotchSize.width }
        XCTAssertEqual(dismissWidth, baseWidth, accuracy: 0.001)

        viewModel.updateSwipeStretch(for: .horizontalDismiss, progress: 1.0)
        let horizontalDismissWidth = await MainActor.run { viewModel.interactiveNotchSize.width }
        XCTAssertEqual(horizontalDismissWidth, baseWidth, accuracy: 0.001)

        viewModel.updateSwipeStretch(
            for: .simultaneousDismiss(verticalProgress: 1.0, horizontalProgress: 1.0),
            progress: 1.0
        )
        let simultaneousDismissWidth = await MainActor.run { viewModel.interactiveNotchSize.width }
        XCTAssertEqual(simultaneousDismissWidth, baseWidth, accuracy: 0.001)
    }

    @MainActor
    func testDismissAndHorizontalDismissKeepBaseWidthWhenAlreadyAtBaseWidthForDynamicIsland() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModel)

        let baseWidth = await MainActor.run { viewModel.notchModel.baseWidth }

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "baseWidthDynamicIsland",
                    priority: 10,
                    collapsedWidthOffset: 0,
                    collapsedHeightOffset: 0
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "baseWidthDynamicIsland" }
        }

        viewModel.updateSwipeStretch(for: .dismiss, progress: 1.0)
        let dismissWidth = await MainActor.run { viewModel.interactiveNotchSize.width }
        XCTAssertEqual(dismissWidth, baseWidth, accuracy: 0.001)

        viewModel.updateSwipeStretch(for: .horizontalDismiss, progress: 1.0)
        let horizontalDismissWidth = await MainActor.run { viewModel.interactiveNotchSize.width }
        XCTAssertEqual(horizontalDismissWidth, baseWidth, accuracy: 0.001)

        viewModel.updateSwipeStretch(
            for: .simultaneousDismiss(verticalProgress: 1.0, horizontalProgress: 1.0),
            progress: 1.0
        )
        let simultaneousDismissWidth = await MainActor.run { viewModel.interactiveNotchSize.width }
        XCTAssertEqual(simultaneousDismissWidth, baseWidth, accuracy: 0.001)
    }

    @MainActor
    func testContentWidthNeverDropsBelowBaseWidthAcrossStatesAndScreenModes() async {
        let configs: [(name: String, topInset: CGFloat, notchSize: CGSize?)] = [
            ("physicalNotch", 74, CGSize(width: 190, height: 74)),
            ("dynamicIsland", 0, nil)
        ]

        for config in configs {
            let viewModel = NotchViewModel(
                settings: TestNotchSettings(),
                hideDelay: 0.01,
                queueDelay: 0,
                screenMetricsProvider: { _ in
                    (width: 1440, topInset: config.topInset, notchSize: config.notchSize)
                }
            )
            TestLifetime.retain(viewModel)

            let baseWidth = await MainActor.run { viewModel.notchModel.baseWidth }

            // 1. Live activity with negative compact and expanded width offsets
            viewModel.send(
                .showLiveActivity(
                    TestNotchContent(
                        id: "narrowLive-\(config.name)",
                        priority: 10,
                        collapsedWidthOffset: -40,
                        isExpandable: true,
                        expandedWidthOffset: -30,
                        expandedHeightOffset: 60
                    )
                )
            )

            await assertEventually {
                await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "narrowLive-\(config.name)" }
            }

            let compactLiveSize = await MainActor.run { viewModel.presentedNotchSize }
            XCTAssertEqual(compactLiveSize.width, baseWidth, accuracy: 0.001)

            viewModel.handleActiveContentTap()
            await assertEventually {
                await MainActor.run { viewModel.notchModel.isLiveActivityExpanded }
            }

            let expandedLiveSize = await MainActor.run { viewModel.presentedNotchSize }
            XCTAssertEqual(expandedLiveSize.width, baseWidth, accuracy: 0.001)

            // 2. Temporary notification with negative width offset + focus close compression
            viewModel.send(
                .showTemporaryNotification(
                    TestNotchContent(
                        id: "narrowTemp-\(config.name)",
                        priority: 0,
                        collapsedWidthOffset: -50
                    ),
                    duration: .infinity
                )
            )

            await assertEventually {
                await MainActor.run { viewModel.notchModel.temporaryNotificationContent?.id == "narrowTemp-\(config.name)" }
            }

            let tempSize = await MainActor.run { viewModel.presentedNotchSize }
            XCTAssertEqual(tempSize.width, baseWidth, accuracy: 0.001)

            viewModel.focusCloseStretchWidth = -35
            let compressedTempSize = await MainActor.run { viewModel.presentedNotchSize }
            XCTAssertEqual(compressedTempSize.width, baseWidth, accuracy: 0.001)
        }
    }

    @MainActor
    func testSplitLeadingDismissKeepsRightEdgeFixedAndShrinksOnlyLeftSide() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.01,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "secondaryMinimal",
                    priority: 10,
                    collapsedWidthOffset: 60,
                    supportsMinimalPresentation: true
                )
            )
        )
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "primaryCompact",
                    priority: 50,
                    collapsedWidthOffset: 100,
                    supportsMinimalPresentation: true
                )
            )
        )

        await assertEventually {
            await MainActor.run { viewModel.notchModel.liveActivityContent?.id == "primaryCompact" }
        }

        let baseWidth = await MainActor.run { viewModel.notchModel.baseWidth }
        let initialState = await MainActor.run {
            (
                width: viewModel.presentedNotchSize.width,
                offsetX: viewModel.splitLeadingOffsetX
            )
        }
        let initialLeftEdge = initialState.offsetX - initialState.width * 0.5
        let initialRightEdge = initialState.offsetX + initialState.width * 0.5
        XCTAssertEqual(initialRightEdge, baseWidth * 0.5, accuracy: 0.001)

        viewModel.updateSwipeStretch(for: .horizontalDismiss, progress: 1.0)
        let dismissState = await MainActor.run {
            (
                width: viewModel.presentedNotchSize.width,
                offsetX: viewModel.splitLeadingOffsetX
            )
        }
        let dismissLeftEdge = dismissState.offsetX - dismissState.width * 0.5
        let dismissRightEdge = dismissState.offsetX + dismissState.width * 0.5

        XCTAssertLessThan(dismissState.width, initialState.width)
        XCTAssertEqual(dismissRightEdge, initialRightEdge, accuracy: 0.001)
        XCTAssertGreaterThan(dismissLeftEdge, initialLeftEdge)
    }

    @MainActor
    func testDismissingSecondaryLiveActivityHidesPrimaryWithCollapseTransitionThenRestoresIt() async {
        let viewModel = NotchViewModel(
            settings: TestNotchSettings(),
            hideDelay: 0.05,
            queueDelay: 0,
            screenMetricsProvider: { _ in
                (width: 1440, topInset: 0, notchSize: nil)
            }
        )
        TestLifetime.retain(viewModel)

        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "secondaryMinimal",
                    priority: 10,
                    collapsedWidthOffset: 60,
                    supportsMinimalPresentation: true
                )
            )
        )
        viewModel.send(
            .showLiveActivity(
                TestNotchContent(
                    id: "primaryCompact",
                    priority: 50,
                    collapsedWidthOffset: 100,
                    supportsMinimalPresentation: true
                )
            )
        )

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "primaryCompact" &&
                viewModel.displayedSecondaryLiveActivityContent?.id == "secondaryMinimal"
            }
        }

        viewModel.send(.dismissLiveActivity(id: "secondaryMinimal"))

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent == nil &&
                viewModel.displayedSecondaryLiveActivityContent == nil &&
                viewModel.collapseScale > 1.0
            }
        }

        await assertEventually {
            await MainActor.run {
                viewModel.notchModel.liveActivityContent?.id == "primaryCompact" &&
                viewModel.displayedSecondaryLiveActivityContent == nil &&
                viewModel.canRestoreDismissedContent
            }
        }
    }
}
