import Combine
import CoreGraphics
import XCTest
@testable import DynamicNotch

@MainActor
final class NotchlessWindowInputTests: XCTestCase {
    private var trusted = true
    private var canPost = true
    private var buttonDown = true
    private var observations = 0
    private var masks: [CGEventMask] = []
    private var cancellations: [String] = []
    private lazy var input = NotchlessWindowInput(
        isTrusted: { [unowned self] in trusted },
        canPostEvents: { [unowned self] in canPost },
        isButtonDown: { [unowned self] in buttonDown }
    )

    private func refresh() {
        input.refresh {
            observations += 1
            return AnyCancellable { [weak self] in self?.cancellations.append("observer") }
        }
    }

    private func beginDrag() -> Bool {
        input.beginDrag { mask in
            masks.append(mask)
            return AnyCancellable { [weak self] in self?.cancellations.append("drag") }
        }
    }

    func testDeniedAtStartupWaitsForGrantWithoutInstallingATap() {
        trusted = false
        refresh()
        XCTAssertFalse(beginDrag())
        XCTAssertEqual(observations, 0)

        trusted = true
        refresh()
        XCTAssertTrue(input.isObserving)
        XCTAssertTrue(masks.isEmpty)
    }

    func testClickThatEndedDuringHitTestingNeverInstallsATap() {
        refresh()
        buttonDown = false
        XCTAssertFalse(beginDrag())
        XCTAssertTrue(masks.isEmpty)
    }

    func testOnlyFiltersDragEventsBetweenPressAndRelease() {
        refresh()
        refresh()
        XCTAssertEqual(observations, 1)
        XCTAssertTrue(masks.isEmpty)

        XCTAssertTrue(beginDrag())
        XCTAssertEqual(masks, [CGEventMask(1) << CGEventType.leftMouseDragged.rawValue])
        input.endDrag()
        XCTAssertEqual(cancellations, ["drag"])
        XCTAssertTrue(input.isObserving)
        XCTAssertFalse(input.isDragging)
    }

    func testRevocationWithoutAnotherMouseEventStopsEverythingAndRegrantStaysPassive() {
        refresh()
        XCTAssertTrue(beginDrag())
        trusted = false
        refresh()
        refresh()

        XCTAssertEqual(cancellations, ["drag", "observer"])
        XCTAssertFalse(input.isObserving)
        XCTAssertFalse(beginDrag())

        trusted = true
        refresh()
        XCTAssertEqual(observations, 2)
        XCTAssertEqual(masks.count, 1)
        XCTAssertFalse(input.isDragging)
        XCTAssertTrue(beginDrag())
    }

    func testRevocationBetweenRefreshAndMouseDownPreventsInstallation() {
        refresh()
        trusted = false
        XCTAssertFalse(beginDrag())
        XCTAssertTrue(masks.isEmpty)
        XCTAssertEqual(cancellations, ["observer"])
    }

    func testPostingPermissionCanBeRevokedIndependently() {
        refresh()
        XCTAssertTrue(beginDrag())
        canPost = false
        refresh()

        XCTAssertTrue(input.isObserving)
        XCTAssertFalse(beginDrag())
        XCTAssertEqual(cancellations, ["drag"])
        XCTAssertEqual(masks.count, 1)
        canPost = true
        refresh()
        XCTAssertFalse(input.isDragging)
        XCTAssertTrue(beginDrag())
    }

    func testStoppingDuringDragIsIdempotentAndRejectsLateEvents() {
        refresh()
        XCTAssertTrue(beginDrag())
        input.stop()
        input.stop()
        XCTAssertFalse(beginDrag())
        XCTAssertEqual(cancellations, ["drag", "observer"])
        XCTAssertEqual(masks.count, 1)
    }

    func testMissingMouseUpOnlyEndsTheCurrentDrag() {
        refresh()
        XCTAssertTrue(beginDrag())
        refresh()
        XCTAssertTrue(input.isDragging)
        buttonDown = false
        refresh()
        XCTAssertEqual(cancellations, ["drag"])
        XCTAssertFalse(input.isDragging)
        XCTAssertTrue(input.isObserving)
    }

    func testFailedInstallationDoesNotLeaveADragOrRetryOnRefresh() {
        refresh()
        XCTAssertFalse(input.beginDrag { _ in nil })
        refresh()
        XCTAssertFalse(input.isDragging)
        XCTAssertEqual(observations, 1)
        XCTAssertTrue(beginDrag())
    }
}
