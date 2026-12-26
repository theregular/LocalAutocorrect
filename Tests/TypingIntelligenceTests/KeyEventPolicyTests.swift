import XCTest
@testable import TypingIntelligence

final class KeyEventPolicyTests: XCTestCase {
    func testAltLetterShortcutResets() {
        let action = KeyEventPolicy.classify(
            keyCode: 0x00, // A
            command: false,
            control: false,
            alternate: true
        )
        XCTAssertEqual(action, .reset)
        XCTAssertEqual(
            KeyEventPolicy.resetReason(command: false, control: false, alternate: true),
            .modifier
        )
    }

    func testOptionBackspaceResetsInsteadOfSingleCharacterDelete() {
        let action = KeyEventPolicy.classify(
            keyCode: KeyEventPolicy.KeyCode.delete,
            command: false,
            control: false,
            alternate: true
        )
        XCTAssertEqual(action, .reset)
    }

    func testPlainBackspaceStillDeletesOneCharacter() {
        let action = KeyEventPolicy.classify(
            keyCode: KeyEventPolicy.KeyCode.delete,
            command: false,
            control: false,
            alternate: false
        )
        XCTAssertEqual(action, .backspace)
    }

    func testCommandAndControlStillReset() {
        XCTAssertEqual(
            KeyEventPolicy.classify(keyCode: 0x00, command: true, control: false, alternate: false),
            .reset
        )
        XCTAssertEqual(
            KeyEventPolicy.classify(keyCode: 0x00, command: false, control: true, alternate: false),
            .reset
        )
    }

    func testForwardDeleteAndNavigationKeysReset() {
        let codes: [Int64] = [
            KeyEventPolicy.KeyCode.forwardDelete, // 117
            KeyEventPolicy.KeyCode.home,          // 115
            KeyEventPolicy.KeyCode.end,           // 119
            KeyEventPolicy.KeyCode.pageUp,        // 116
            KeyEventPolicy.KeyCode.pageDown,      // 121
            KeyEventPolicy.KeyCode.escape,        // 53
            KeyEventPolicy.KeyCode.tab,           // 48
            KeyEventPolicy.KeyCode.leftArrow,
            KeyEventPolicy.KeyCode.rightArrow,
            KeyEventPolicy.KeyCode.upArrow,
            KeyEventPolicy.KeyCode.downArrow,
        ]
        for keyCode in codes {
            XCTAssertEqual(
                KeyEventPolicy.classify(
                    keyCode: keyCode,
                    command: false,
                    control: false,
                    alternate: false
                ),
                .reset,
                "keyCode \(keyCode) should reset"
            )
        }
        XCTAssertEqual(
            KeyEventPolicy.resetReason(command: false, control: false, alternate: false),
            .navigation
        )
    }

    func testReturnIsNewlineAndLettersAreCharacters() {
        XCTAssertEqual(
            KeyEventPolicy.classify(
                keyCode: KeyEventPolicy.KeyCode.returnKey,
                command: false,
                control: false,
                alternate: false
            ),
            .newline
        )
        XCTAssertEqual(
            KeyEventPolicy.classify(
                keyCode: 0x00,
                command: false,
                control: false,
                alternate: false
            ),
            .character
        )
    }
}
