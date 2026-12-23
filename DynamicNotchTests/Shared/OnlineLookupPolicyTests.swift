import Foundation
import XCTest
@testable import DynamicNotch

final class OnlineLookupPolicyTests: XCTestCase {
    func testDefaultPreservesExistingFeaturesAndSnapshotIsStable() throws {
        let suiteName = "DynamicNotch.Tests.OnlineLookup.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let initial = OnlineLookupPolicy(defaults: defaults)
        XCTAssertFalse(initial.blocksOnlineLookups)
        defaults.set(true, forKey: OnlineLookupPolicy.preferenceKey)
        XCTAssertFalse(initial.blocksOnlineLookups)
        XCTAssertTrue(OnlineLookupPolicy(defaults: defaults).blocksOnlineLookups)
    }

    @MainActor
    func testDisabledLyricsAndLocationReturnNoData() async throws {
        let policy = OnlineLookupPolicy(blocksOnlineLookups: true)
        let snapshot = NowPlayingSnapshot(
            title: "Test", artist: "Test", album: "",
            duration: 120, elapsedTime: 20, playbackRate: 1,
            artworkData: nil, refreshedAt: .now
        )
        let lyrics = try await LRCLIBLyricsProvider(policy: policy).lyrics(for: snapshot)
        let alternate = try await OvhLyricsProvider(policy: policy).lyrics(for: snapshot)
        let location = await VPNLocationService(policy: policy).fetchCurrentLocation()
        XCTAssertNil(lyrics)
        XCTAssertNil(alternate)
        XCTAssertNil(location)
    }
}
