import XCTest
@testable import TypingIntelligence

final class FocusedInputPolicyTests: XCTestCase {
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
