import XCTest
@testable import TypingIntelligence

final class ModelMemoryPolicyTests: XCTestCase {
    func testDefaultConfigKeepsTheModelLoadedForFiveMinutesWhenAutoUnloadIsOn() {
        let config = UserConfig.default
        XCTAssertTrue(config.keepModelLoaded)
        XCTAssertEqual(config.idleUnloadMinutes, 5)
        XCTAssertTrue(TypingSettings.default.keepModelLoaded)
        XCTAssertEqual(TypingSettings.default.idleUnloadMinutes, 5)
    }

    func testOlderConfigWithoutMemoryFieldsUsesDefaults() throws {
        let json = """
        {"excludedBundleIdentifiers":["com.apple.Terminal"],"ignoredWords":["zid"]}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(UserConfig.self, from: json)
        XCTAssertTrue(decoded.keepModelLoaded)
        XCTAssertEqual(decoded.idleUnloadMinutes, 5)
    }

    func testMemoryFieldsRoundTrip() throws {
        let config = UserConfig(
            excludedBundleIdentifiers: ["com.apple.Terminal"],
            keepModelLoaded: false,
            idleUnloadMinutes: 15
        )
        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(UserConfig.self, from: data)
        XCTAssertFalse(decoded.keepModelLoaded)
        XCTAssertEqual(decoded.idleUnloadMinutes, 15)
        XCTAssertEqual(decoded, config)
    }

    func testIdleUnloadMinutesClampToSupportedChoices() throws {
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(5), 5)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(10), 10)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(15), 15)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(1), 5)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(7), 5)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(8), 10)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(12), 10)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(13), 15)
        XCTAssertEqual(ModelMemoryPolicy.normalizedIdleUnloadMinutes(40), 15)

        let json = """
        {"excludedBundleIdentifiers":["com.apple.Terminal"],"keepModelLoaded":false,"idleUnloadMinutes":12}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(UserConfig.self, from: json)
        XCTAssertFalse(decoded.keepModelLoaded)
        XCTAssertEqual(decoded.idleUnloadMinutes, 10)
    }

    func testMergingDefaultExclusionsPreservesMemoryFields() {
        let config = UserConfig(
            excludedBundleIdentifiers: ["com.apple.Terminal"],
            appliedDefaultExclusions: [],
            keepModelLoaded: false,
            idleUnloadMinutes: 10
        )
        let merged = config.mergingNewDefaultExclusions()
        XCTAssertFalse(merged.keepModelLoaded)
        XCTAssertEqual(merged.idleUnloadMinutes, 10)
    }

    func testKeepLoadedCancelsTheIdleTimer() {
        XCTAssertNil(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: true,
                idleUnloadMinutes: 10,
                modelIsLoaded: true
            )
        )
    }

    func testAutoUnloadSchedulesTheChosenSlidingDuration() {
        XCTAssertEqual(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: false,
                idleUnloadMinutes: 5,
                modelIsLoaded: true
            ),
            5
        )
        XCTAssertEqual(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: false,
                idleUnloadMinutes: 15,
                modelIsLoaded: true
            ),
            15
        )
    }

    func testNoTimerRunsWhenNothingIsLoaded() {
        XCTAssertNil(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: false,
                idleUnloadMinutes: 10,
                modelIsLoaded: false
            )
        )
    }

    func testTurningKeepLoadedOffStartsTheTimerAndTurningItOnCancels() {
        let loaded = true
        XCTAssertEqual(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: false,
                idleUnloadMinutes: 10,
                modelIsLoaded: loaded
            ),
            10
        )
        XCTAssertNil(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: true,
                idleUnloadMinutes: 10,
                modelIsLoaded: loaded
            )
        )
    }

    func testChangingIdleMinutesRestartsWithTheNewDuration() {
        XCTAssertEqual(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: false,
                idleUnloadMinutes: 5,
                modelIsLoaded: true
            ),
            5
        )
        XCTAssertEqual(
            ModelMemoryPolicy.idleTimerMinutes(
                keepModelLoaded: false,
                idleUnloadMinutes: 15,
                modelIsLoaded: true
            ),
            15
        )
    }

    func testPolishActivityUsesTheSameSlidingDuration() {
        // Each polish run asks the policy again, which returns the full chosen duration.
        let afterPolish = ModelMemoryPolicy.idleTimerMinutes(
            keepModelLoaded: false,
            idleUnloadMinutes: 10,
            modelIsLoaded: true
        )
        XCTAssertEqual(afterPolish, 10)
    }
}
