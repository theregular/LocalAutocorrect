import XCTest
@testable import TypingIntelligence

final class FocusedInputPolicyTests: XCTestCase {
    /// Cove is not excluded by default. Cursor is excluded by default, so tests
    /// that cover its chat composer remove that bundle from the list.
    private var coveAndCursorIncluded: AppExclusionList {
        var list = AppExclusionList.default
        list.include("com.todesktop.230313mzl4w4u92")
        return list
    }

    func testSpotlightFocusedBundleIsExcludedEvenIfFrontmostIsChrome() {
        let skip = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.google.Chrome",
            focusedBundleID: "com.apple.Spotlight",
            role: "AXTextField",
            subrole: "AXSearchField",
            exclusions: .default
        )
        XCTAssertTrue(skip)
    }

    func testSearchFieldAndComboBoxAreSkipped() {
        XCTAssertTrue(
            FocusedInputPolicy.isInlineAutocompleteField(role: "AXTextField", subrole: "AXSearchField")
        )
        XCTAssertTrue(
            FocusedInputPolicy.isInlineAutocompleteField(role: "AXComboBox", subrole: nil)
        )
        XCTAssertFalse(
            FocusedInputPolicy.isInlineAutocompleteField(role: "AXTextArea", subrole: nil)
        )

        let skipSearch = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.google.Chrome",
            focusedBundleID: "com.google.Chrome",
            role: "AXTextField",
            subrole: "AXSearchField",
            exclusions: .default
        )
        XCTAssertTrue(skipSearch)
    }

    func testOrdinaryChromeFieldIsNotSkipped() {
        let skip = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.google.Chrome",
            focusedBundleID: "com.google.Chrome",
            role: "AXTextArea",
            subrole: nil,
            exclusions: .default
        )
        XCTAssertFalse(skip)
    }

    func testCoveGhosttyTerminalInputIsSkipped() {
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: "Terminal input",
                title: nil,
                domIdentifier: nil,
                domClasses: ["cove-ghostty-input"]
            )
        )

        let skip = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "local.workbench.cove",
            focusedBundleID: "local.workbench.cove",
            role: "AXTextArea",
            subrole: nil,
            exclusions: coveAndCursorIncluded,
            description: "Terminal input",
            title: nil,
            domIdentifier: nil,
            domClasses: ["cove-ghostty-input"]
        )
        XCTAssertTrue(skip)
    }

    func testXtermHelperTextareaIsSkipped() {
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: "Terminal 1, zsh Run the command...",
                title: nil,
                domIdentifier: nil,
                domClasses: ["xterm-helper-textarea"]
            )
        )
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: "Terminal input",
                title: nil,
                domIdentifier: "xterm-helper-textarea",
                domClasses: ["xterm"]
            )
        )

        let skip = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.todesktop.230313mzl4w4u92",
            focusedBundleID: "com.todesktop.230313mzl4w4u92",
            role: "AXTextArea",
            subrole: nil,
            exclusions: coveAndCursorIncluded,
            description: "Terminal 1, zsh Run the command...",
            title: nil,
            domIdentifier: nil,
            domClasses: ["xterm-helper-textarea", "xterm"]
        )
        XCTAssertTrue(skip)
    }

    func testCoveAndCursorChatComposersAreNotSkipped() {
        let composerLabels = ["Message", "Ask anything", "Prompt", "Chat input"]
        for label in composerLabels {
            XCTAssertFalse(
                FocusedInputPolicy.isEmbeddedTerminalField(
                    description: label,
                    title: label,
                    domIdentifier: "composer",
                    domClasses: ["composer-input", "chat-input"]
                ),
                "Composer label \(label) should not match an embedded terminal"
            )
        }

        let coveChat = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "local.workbench.cove",
            focusedBundleID: "local.workbench.cove",
            role: "AXTextArea",
            subrole: nil,
            exclusions: coveAndCursorIncluded,
            description: "Message",
            title: nil,
            domIdentifier: "chat-composer",
            domClasses: ["composer-input"]
        )
        XCTAssertFalse(coveChat)

        let cursorChat = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.todesktop.230313mzl4w4u92",
            focusedBundleID: "com.todesktop.230313mzl4w4u92",
            role: "AXTextArea",
            subrole: nil,
            exclusions: coveAndCursorIncluded,
            description: "Ask anything",
            title: "Chat input",
            domIdentifier: nil,
            domClasses: ["monaco-mouse-cursor-text"]
        )
        XCTAssertFalse(cursorChat)

        let prompt = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.todesktop.230313mzl4w4u92",
            focusedBundleID: "com.todesktop.230313mzl4w4u92",
            role: "AXTextArea",
            subrole: nil,
            exclusions: coveAndCursorIncluded,
            description: "Prompt",
            title: nil,
            domIdentifier: nil,
            domClasses: []
        )
        XCTAssertFalse(prompt)
    }

    func testTerminalLabelsAndIdentifiersAreDetected() {
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: "terminal",
                title: nil,
                domIdentifier: nil,
                domClasses: []
            )
        )
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: nil,
                title: "  Terminal Input  ",
                domIdentifier: nil,
                domClasses: []
            )
        )
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: "Editor terminal",
                title: nil,
                domIdentifier: nil,
                domClasses: []
            )
        )
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: "Panel terminal input",
                title: nil,
                domIdentifier: nil,
                domClasses: []
            )
        )
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: nil,
                title: nil,
                domIdentifier: "ghostty-surface",
                domClasses: []
            )
        )
        XCTAssertTrue(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: nil,
                title: nil,
                domIdentifier: nil,
                domClasses: ["TERMINAL-INPUT"]
            )
        )
        XCTAssertFalse(
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: nil,
                title: nil,
                domIdentifier: nil,
                domClasses: []
            )
        )
    }

    func testFreeRDPExecutableIsSkippedWhenBundleIdentifierIsNil() {
        let skipFrontmost = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: nil,
            focusedBundleID: nil,
            role: "AXWindow",
            subrole: nil,
            exclusions: .default,
            frontmostExecutableName: "sdl-freerdp"
        )
        XCTAssertTrue(skipFrontmost)

        let skipFocused = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.google.Chrome",
            focusedBundleID: nil,
            role: "AXWindow",
            subrole: nil,
            exclusions: .default,
            focusedExecutableName: "xfreerdp"
        )
        XCTAssertTrue(skipFocused)

        let ordinaryNil = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: nil,
            focusedBundleID: nil,
            role: "AXTextArea",
            subrole: nil,
            exclusions: .default,
            frontmostExecutableName: "SomeTool"
        )
        XCTAssertFalse(ordinaryNil)
    }

    func testCitrixViewerIsSkippedByDefault() {
        let skip = FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: "com.citrix.receiver.icaviewer.mac",
            focusedBundleID: "com.citrix.receiver.icaviewer.mac",
            role: "AXWindow",
            subrole: nil,
            exclusions: .default
        )
        XCTAssertTrue(skip)
    }

    func testEffectiveBundlePrefersFocusedOwner() {
        XCTAssertEqual(
            FocusedInputPolicy.effectiveBundleIdentifier(
                frontmostBundleID: "com.google.Chrome",
                focusedBundleID: "com.apple.Spotlight"
            ),
            "com.apple.Spotlight"
        )
        XCTAssertEqual(
            FocusedInputPolicy.effectiveBundleIdentifier(
                frontmostBundleID: "com.google.Chrome",
                focusedBundleID: nil
            ),
            "com.google.Chrome"
        )
    }
}
