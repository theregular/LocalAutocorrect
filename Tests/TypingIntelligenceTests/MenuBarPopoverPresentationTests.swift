import XCTest
@testable import TypingIntelligence

final class MenuBarPopoverPresentationTests: XCTestCase {
    func testStatusLinePrefersLivePolishStatus() {
        XCTAssertEqual(
            MenuBarPopoverPresentation.statusLine(
                liveStatus: "Polishing…",
                accessibilityGranted: true,
                isEnabled: true
            ),
            "Polishing…"
        )
        XCTAssertEqual(
            MenuBarPopoverPresentation.statusLine(
                liveStatus: "  No models available  ",
                accessibilityGranted: false,
                isEnabled: false
            ),
            "No models available"
        )
    }

    func testStatusLineFallsBackToAccessibilityPausedAndReady() {
        XCTAssertEqual(
            MenuBarPopoverPresentation.statusLine(
                liveStatus: nil,
                accessibilityGranted: false,
                isEnabled: true
            ),
            "Accessibility needed"
        )
        XCTAssertEqual(
            MenuBarPopoverPresentation.statusLine(
                liveStatus: "   ",
                accessibilityGranted: true,
                isEnabled: false
            ),
            "Paused"
        )
        XCTAssertEqual(
            MenuBarPopoverPresentation.statusLine(
                liveStatus: nil,
                accessibilityGranted: true,
                isEnabled: true
            ),
            "Ready"
        )
    }

    func testModelLoadedStatusCoversEmptyLoadedAndIdle() {
        XCTAssertEqual(
            MenuBarPopoverPresentation.modelLoadedStatus(
                modelDisplayName: "Qwen3-4B-4bit",
                modelLoaded: true,
                modelsAvailable: false
            ),
            "No models available"
        )
        XCTAssertEqual(
            MenuBarPopoverPresentation.modelLoadedStatus(
                modelDisplayName: "Qwen3-4B-4bit",
                modelLoaded: true,
                modelsAvailable: true
            ),
            "Qwen3-4B-4bit loaded"
        )
        XCTAssertEqual(
            MenuBarPopoverPresentation.modelLoadedStatus(
                modelDisplayName: nil,
                modelLoaded: false,
                modelsAvailable: true
            ),
            "Model not loaded"
        )
    }

    func testExclusionTitleUsesTheFrontmostAppName() {
        XCTAssertEqual(
            MenuBarPopoverPresentation.exclusionToggleTitle(appName: "Safari"),
            "Exclude Safari"
        )
        XCTAssertEqual(
            MenuBarPopoverPresentation.exclusionToggleTitle(appName: "  "),
            "Exclude Current App"
        )
    }

    func testAutoUnloadPickerIsEnabledOnlyWhenKeepLoadedIsOff() {
        XCTAssertFalse(MenuBarPopoverPresentation.autoUnloadPickerEnabled(keepModelLoaded: true))
        XCTAssertTrue(MenuBarPopoverPresentation.autoUnloadPickerEnabled(keepModelLoaded: false))
        XCTAssertEqual(MenuBarPopoverPresentation.idleUnloadLabel(minutes: 5), "5m")
        XCTAssertEqual(MenuBarPopoverPresentation.idleUnloadLabel(minutes: 10), "10m")
        XCTAssertEqual(MenuBarPopoverPresentation.idleUnloadLabel(minutes: 15), "15m")
        XCTAssertEqual(MenuBarPopoverPresentation.idleUnloadLabel(minutes: 12), "10m")
    }

    func testUnloadButtonTracksWhetherAModelIsInMemory() {
        XCTAssertTrue(MenuBarPopoverPresentation.unloadButtonEnabled(modelLoaded: true))
        XCTAssertFalse(MenuBarPopoverPresentation.unloadButtonEnabled(modelLoaded: false))
    }

    func testInteractiveControlsKeepThePopoverOpen() {
        for action in MenuBarPopoverPresentation.InteractiveAction.allCases {
            XCTAssertFalse(
                MenuBarPopoverPresentation.shouldClosePopover(after: action),
                "\(action.rawValue) should leave the popover open"
            )
        }
    }

    func testExternalActionsCloseThePopover() {
        for action in MenuBarPopoverPresentation.ExternalAction.allCases {
            XCTAssertTrue(
                MenuBarPopoverPresentation.shouldClosePopover(after: action),
                "\(action.rawValue) should close the popover"
            )
        }
    }

    func testPreferredWidthStaysInTheCompactControlCenterRange() {
        XCTAssertGreaterThanOrEqual(MenuBarPopoverPresentation.preferredWidth, 280)
        XCTAssertLessThanOrEqual(MenuBarPopoverPresentation.preferredWidth, 310)
    }

    func testPersonalDictionaryTitleIncludesTheSavedWordCount() {
        XCTAssertEqual(
            MenuBarPopoverPresentation.personalDictionaryTitle(count: 4),
            "Personal Dictionary (4)"
        )
        XCTAssertEqual(
            MenuBarPopoverPresentation.personalDictionaryTitle(count: 0),
            "Personal Dictionary (0)"
        )
        XCTAssertEqual(MenuBarPopoverPresentation.dictionaryShortcutHint, "⌥⌘D")
        XCTAssertEqual(MenuBarPopoverPresentation.addedWordsConfirmation(count: 1), "Added 1 word")
        XCTAssertEqual(MenuBarPopoverPresentation.addedWordsConfirmation(count: 3), "Added 3 words")
    }
}
