import XCTest
@testable import TypingIntelligence

final class DictionaryShortcutPolicyTests: XCTestCase {
    func testOptionCommandDIsTheDictionaryShortcut() {
        XCTAssertTrue(
            DictionaryShortcutPolicy.isDictionaryShortcut(
                keyCode: 0x02,
                command: true,
                alternate: true,
                control: false
            )
        )
    }

    func testControlCommandDIsNotTheDictionaryShortcut() {
        XCTAssertFalse(
            DictionaryShortcutPolicy.isDictionaryShortcut(
                keyCode: 0x02,
                command: true,
                alternate: true,
                control: true
            )
        )
    }

    func testPlainCommandDOptionDAndPolishShortcutAreNotTheDictionaryShortcut() {
        XCTAssertFalse(
            DictionaryShortcutPolicy.isDictionaryShortcut(
                keyCode: 0x02,
                command: true,
                alternate: false,
                control: false
            )
        )
        XCTAssertFalse(
            DictionaryShortcutPolicy.isDictionaryShortcut(
                keyCode: 0x02,
                command: false,
                alternate: true,
                control: false
            )
        )
        XCTAssertFalse(
            DictionaryShortcutPolicy.isDictionaryShortcut(
                keyCode: 0x09,
                command: true,
                alternate: true,
                control: false
            )
        )
    }
}
