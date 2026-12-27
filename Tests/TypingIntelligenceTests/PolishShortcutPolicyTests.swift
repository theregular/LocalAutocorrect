import XCTest
@testable import TypingIntelligence

final class PolishShortcutPolicyTests: XCTestCase {
    func testOptionCommandVIsThePolishShortcut() {
        XCTAssertTrue(
            PolishShortcutPolicy.isPolishShortcut(
                keyCode: 0x09,
                command: true,
                alternate: true,
                control: false
            )
        )
    }

    func testControlCommandVIsNotThePolishShortcut() {
        XCTAssertFalse(
            PolishShortcutPolicy.isPolishShortcut(
                keyCode: 0x09,
                command: true,
                alternate: true,
                control: true
            )
        )
    }

    func testPlainCommandVAndOptionVAreNotThePolishShortcut() {
        XCTAssertFalse(
            PolishShortcutPolicy.isPolishShortcut(
                keyCode: 0x09,
                command: true,
                alternate: false,
                control: false
            )
        )
        XCTAssertFalse(
            PolishShortcutPolicy.isPolishShortcut(
                keyCode: 0x09,
                command: false,
                alternate: true,
                control: false
            )
        )
        XCTAssertFalse(
            PolishShortcutPolicy.isPolishShortcut(
                keyCode: 0x00,
                command: true,
                alternate: true,
                control: false
            )
        )
    }
}
