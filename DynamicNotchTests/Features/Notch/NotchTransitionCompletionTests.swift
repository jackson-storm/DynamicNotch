import Combine
import XCTest
@testable import DynamicNotch

@MainActor
final class NotchTransitionCompletionTests: XCTestCase {
    private let download = TestNotchContent(
        id: "download.active", priority: 4, isExpandable: true, supportsMinimalPresentation: true
    )
    private let timer = TestNotchContent(
        id: "timer", priority: 3, isExpandable: true, supportsMinimalPresentation: true
    )

    private func makeEngine() -> NotchEngine {
        NotchEngine(animations: { .animations }, hideDelay: 0.12, queueDelay: 0)
    }

    private func show(_ content: TestNotchContent, in engine: NotchEngine) async {
        engine.send(.showLiveActivity(content))
        await assertEventually {
            await MainActor.run { engine.notchModel.liveActivityContent?.id == content.id }
        }
    }

    // Finish after the old view disappeared but before the delayed show closure runs.
    private func finishDownloadDuringTransition(_ engine: NotchEngine) async {
        await assertEventually {
            await MainActor.run { engine.isTransitioning && engine.notchModel.content == nil }
        }
        engine.send(.hideLiveActivity(id: download.id))
        await assertEventually {
            await MainActor.run { !engine.isTransitioning }
        }
        XCTAssertNil(engine.notchModel.secondaryLiveActivityContent)
        XCTAssertFalse(engine.canRestoreDismissedContent)
    }

    func testFastDownloadEndsDuringSwitchFromTimer() async {
        let engine = makeEngine()
        await show(timer, in: engine)
        engine.send(.showLiveActivity(download))
        await finishDownloadDuringTransition(engine)
        XCTAssertEqual(engine.notchModel.content?.id, timer.id)
    }

    func testDownloadEndsAsTemporaryBannerCloses() async {
        let engine = makeEngine()
        await show(download, in: engine)
        let banner = TestNotchContent(id: "banner", priority: 0)
        engine.send(.showTemporaryNotification(banner, duration: .infinity))
        await assertEventually {
            await MainActor.run { engine.notchModel.temporaryNotificationContent?.id == banner.id }
        }
        engine.hideTemporaryNotification()
        await finishDownloadDuringTransition(engine)
        XCTAssertNil(engine.notchModel.content)
    }

    func testDownloadEndsWhileExpandedViewCollapses() async {
        let engine = makeEngine()
        await show(download, in: engine)
        engine.handleActiveContentTap()
        XCTAssertTrue(engine.notchModel.isExpanded)
        engine.collapseExpandedContent()
        await finishDownloadDuringTransition(engine)
        XCTAssertNil(engine.notchModel.content)
    }

    func testDownloadEndsWhileOutsideClickCollapsesView() async {
        let engine = makeEngine()
        await show(download, in: engine)
        engine.handleActiveContentTap()
        engine.handleOutsideClick()
        await finishDownloadDuringTransition(engine)
        XCTAssertNil(engine.notchModel.content)
    }

    func testOngoingDownloadReturnsAfterCollapse() async {
        let engine = makeEngine()
        let downloadID = download.id
        await show(download, in: engine)
        engine.handleActiveContentTap()
        engine.collapseExpandedContent()
        await assertEventually {
            await MainActor.run {
                !engine.isTransitioning && !engine.notchModel.isExpanded &&
                    engine.notchModel.content?.id == downloadID
            }
        }
    }

    func testDownloadEndsAsSecondaryActivityReturnsToCompactMode() async {
        let engine = makeEngine()
        await show(timer, in: engine)
        await show(download, in: engine)
        engine.activateLiveActivity(id: timer.id, expand: true)
        XCTAssertEqual(engine.notchModel.content?.id, timer.id)
        engine.collapseExpandedContent()
        await finishDownloadDuringTransition(engine)
        XCTAssertEqual(engine.notchModel.content?.id, timer.id)
    }

    func testNewTransferWithSameIDReplacesPreviousTransferDuringCollapse() async {
        let engine = makeEngine()
        await show(download, in: engine)
        engine.handleActiveContentTap()
        engine.collapseExpandedContent()
        await assertEventually {
            await MainActor.run { engine.isTransitioning && engine.notchModel.content == nil }
        }
        engine.send(.hideLiveActivity(id: download.id))
        var next = download
        next.collapsedWidthOffset = 64
        // The queued update eventually replaces even a stale view. Check the
        // first visible frame so a flash of the previous transfer fails this test.
        let firstVisible = engine.$notchModel
            .compactMap { $0.liveActivityContent as? TestNotchContent }
            .first()
            .sink { XCTAssertEqual($0.collapsedWidthOffset, 64) }
        defer { firstVisible.cancel() }
        engine.send(.showLiveActivity(next))
        await assertEventually {
            await MainActor.run {
                (engine.notchModel.content as? TestNotchContent)?.collapsedWidthOffset == 64
            }
        }
    }
}
