import XCTest
@testable import TypingIntelligence

final class AppExclusionListTests: XCTestCase {
    func testDefaultExclusionsCoverTerminalsIDEsAndNativeApps() {
        let list = AppExclusionList.default
        XCTAssertTrue(list.contains("net.kovidgoyal.kitty"))
        XCTAssertTrue(list.contains("com.apple.Terminal"))
        XCTAssertTrue(list.contains("com.googlecode.iterm2"))
        XCTAssertTrue(list.contains("com.todesktop.230313mzl4w4u92"))
        XCTAssertTrue(list.contains("com.microsoft.VSCode"))
        XCTAssertTrue(list.contains("com.apple.Notes"))
        XCTAssertTrue(list.contains("com.apple.mail"))
        XCTAssertTrue(list.contains("com.apple.MobileSMS"))
        XCTAssertTrue(list.contains("com.apple.TextEdit"))
        XCTAssertTrue(list.contains("com.apple.Safari"))
        XCTAssertTrue(list.contains("com.apple.Spotlight"))
        XCTAssertTrue(list.contains("com.raycast.macos"))
        XCTAssertTrue(list.contains("com.runningwithcrayons.Alfred"))
        XCTAssertTrue(list.contains("com.runningwithcrayons.Alfred-3"))
        XCTAssertTrue(list.contains("at.obdev.LaunchBar"))
    }

    func testDefaultExclusionsCoverRemoteDesktopViewers() {
        let list = AppExclusionList.default
        XCTAssertTrue(list.contains("com.citrix.receiver.icaviewer.mac"))
        XCTAssertTrue(list.contains("com.citrix.receiver.nomas"))
        XCTAssertTrue(list.contains("com.microsoft.rdc.macos"))
        XCTAssertTrue(list.contains("com.vmware.horizon"))
        XCTAssertTrue(list.contains("com.omnissa.horizon.client.mac"))
        XCTAssertTrue(list.contains("com.omnissa.horizonapp"))
        XCTAssertTrue(list.contains("com.2X.Client.Mac"))
        XCTAssertTrue(list.contains("com.p5sys.jump.mac.viewer"))
        XCTAssertTrue(list.contains("com.realvnc.vncviewer"))
        XCTAssertTrue(list.contains("com.realvnc.rvncconnect"))
        XCTAssertTrue(list.contains("com.apple.ScreenSharing"))
        XCTAssertTrue(list.contains("com.teamviewer.TeamViewer"))
        XCTAssertTrue(list.contains("com.philandro.anydesk"))
        XCTAssertTrue(list.contains("com.carriez.rustdesk"))
        XCTAssertTrue(list.contains("com.lemonmojo.RoyalTSX.App"))
        XCTAssertTrue(list.contains("org.xquartz.X11"))
        XCTAssertTrue(list.contains("org.macosforge.xquartz.X11"))
        XCTAssertFalse(list.contains("com.parallels.desktop.console"))
    }

    func testNilBundleIdentifierMatchesFreeRDPExecutableNames() {
        let list = AppExclusionList.default
        XCTAssertFalse(list.contains(nil as String?))
        XCTAssertTrue(list.contains(AppIdentity(bundleIdentifier: nil, executableName: "sdl-freerdp")))
        XCTAssertTrue(list.contains(AppIdentity(bundleIdentifier: nil, executableName: "XFreeRDP")))
        XCTAssertTrue(list.contains(AppIdentity(bundleIdentifier: nil, executableName: "/opt/homebrew/bin/sdl-freerdp3")))
        XCTAssertTrue(list.contains(executableName: "xfreerdp3"))
        XCTAssertTrue(list.contains(executableName: "wlfreerdp"))
        XCTAssertFalse(list.contains(AppIdentity(bundleIdentifier: nil, executableName: "zsh")))
        XCTAssertFalse(list.contains(AppIdentity(bundleIdentifier: "com.google.Chrome", executableName: "Google Chrome")))
    }

    func testChromiumAndElectronTargetsAreNotExcludedByDefault() {
        let list = AppExclusionList.default
        XCTAssertFalse(list.contains("com.google.Chrome"))
        XCTAssertFalse(list.contains("com.tinyspeck.slackmacgap"))
        XCTAssertFalse(list.contains("com.openai.chat"))
        XCTAssertFalse(list.contains("com.anthropic.claudefordesktop"))
    }

    func testToggleAddsAndRemovesBundleIdentifiers() {
        var list = AppExclusionList.default
        XCTAssertFalse(list.contains("com.google.Chrome"))
        list.toggle("com.google.Chrome")
        XCTAssertTrue(list.contains("com.google.Chrome"))
        list.toggle("com.google.Chrome")
        XCTAssertFalse(list.contains("com.google.Chrome"))
    }

    func testJSONConfigRoundTrip() throws {
        let config = AppExclusionConfig.default
        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AppExclusionConfig.self, from: data)
        XCTAssertEqual(decoded.makeList(), AppExclusionList.default)
    }

    func testUserConfigRoundTripIncludesIgnoredWords() throws {
        let config = UserConfig(
            excludedBundleIdentifiers: ["com.apple.Terminal"],
            ignoredWords: ["zid", "pensi"]
        )
        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(UserConfig.self, from: data)
        XCTAssertEqual(decoded, config)
    }

    func testLegacyConfigMergesLauncherDefaultsOnce() throws {
        let legacyJSON = """
        {"excludedBundleIdentifiers":["com.apple.terminal","com.apple.notes"],"ignoredWords":[]}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(UserConfig.self, from: legacyJSON)
        XCTAssertTrue(decoded.appliedDefaultExclusions.isEmpty)

        let merged = decoded.mergingNewDefaultExclusions()
        XCTAssertTrue(merged.makeExclusionList().contains("com.apple.Spotlight"))
        XCTAssertTrue(merged.makeExclusionList().contains("com.raycast.macos"))
        XCTAssertTrue(merged.makeExclusionList().contains("com.apple.Terminal"))
        XCTAssertFalse(merged.appliedDefaultExclusions.isEmpty)

        var removedSpotlight = merged
        removedSpotlight.excludedBundleIdentifiers.removeAll {
            $0.caseInsensitiveCompare("com.apple.Spotlight") == .orderedSame
        }
        let mergedAgain = removedSpotlight.mergingNewDefaultExclusions()
        XCTAssertFalse(mergedAgain.makeExclusionList().contains("com.apple.Spotlight"))
        XCTAssertTrue(merged.makeExclusionList().contains("com.citrix.receiver.icaviewer.mac"))
    }

    func testExistingConfigMergesRemoteDesktopDefaultsOnce() {
        let previousDefaults = AppExclusionList.defaultExcluded
            .subtracting(AppExclusionList.remoteDesktopDefaultExcluded)
        let config = UserConfig(
            excludedBundleIdentifiers: previousDefaults.sorted(),
            ignoredWords: [],
            appliedDefaultExclusions: previousDefaults.sorted()
        )

        let merged = config.mergingNewDefaultExclusions()
        XCTAssertTrue(merged.makeExclusionList().contains("com.citrix.receiver.icaviewer.mac"))
        XCTAssertTrue(merged.makeExclusionList().contains("com.microsoft.rdc.macos"))
        XCTAssertTrue(merged.makeExclusionList().contains("com.apple.ScreenSharing"))
        XCTAssertTrue(merged.makeExclusionList().contains("com.apple.Terminal"))
        XCTAssertTrue(
            merged.makeExclusionList().contains(
                AppIdentity(bundleIdentifier: nil, executableName: "sdl-freerdp")
            )
        )

        var removedCitrix = merged
        removedCitrix.excludedBundleIdentifiers.removeAll {
            $0.caseInsensitiveCompare("com.citrix.receiver.icaviewer.mac") == .orderedSame
        }
        let mergedAgain = removedCitrix.mergingNewDefaultExclusions()
        XCTAssertFalse(mergedAgain.makeExclusionList().contains("com.citrix.receiver.icaviewer.mac"))
        XCTAssertTrue(mergedAgain.makeExclusionList().contains("com.microsoft.rdc.macos"))
    }

    func testUserConfigDecodesWithoutDebugLogging() throws {
        let json = """
        {"excludedBundleIdentifiers":["com.apple.Terminal"],"ignoredWords":["zid"]}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(UserConfig.self, from: json)
        XCTAssertFalse(decoded.debugLogging)
        XCTAssertEqual(decoded.ignoredWords, ["zid"])
    }

    func testUserConfigDecodesWithDebugLogging() throws {
        let json = """
        {"excludedBundleIdentifiers":["com.apple.Terminal"],"ignoredWords":[],"debugLogging":true}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(UserConfig.self, from: json)
        XCTAssertTrue(decoded.debugLogging)

        let encoded = try JSONEncoder().encode(decoded)
        let roundTrip = try JSONDecoder().decode(UserConfig.self, from: encoded)
        XCTAssertTrue(roundTrip.debugLogging)
    }

    func testUserConfigDecodesWithoutPolishFields() throws {
        let json = """
        {"excludedBundleIdentifiers":["com.apple.Terminal"],"ignoredWords":["zid"]}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(UserConfig.self, from: json)
        XCTAssertNil(decoded.selectedModelID)
        XCTAssertTrue(decoded.polishShortcutEnabled)
    }

    func testUserConfigRoundTripIncludesPolishFields() throws {
        let config = UserConfig(
            excludedBundleIdentifiers: ["com.apple.Terminal"],
            ignoredWords: [],
            selectedModelID: "Qwen3-4B-4bit",
            polishShortcutEnabled: false
        )
        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(UserConfig.self, from: data)
        XCTAssertEqual(decoded.selectedModelID, "Qwen3-4B-4bit")
        XCTAssertFalse(decoded.polishShortcutEnabled)
        XCTAssertEqual(decoded, config)
    }

    func testMergingDefaultExclusionsPreservesPolishFields() {
        let config = UserConfig(
            excludedBundleIdentifiers: ["com.apple.Terminal"],
            ignoredWords: [],
            appliedDefaultExclusions: [],
            debugLogging: true,
            selectedModelID: "gemma-3-1b-it-4bit",
            polishShortcutEnabled: false
        )
        let merged = config.mergingNewDefaultExclusions()
        XCTAssertEqual(merged.selectedModelID, "gemma-3-1b-it-4bit")
        XCTAssertFalse(merged.polishShortcutEnabled)
        XCTAssertTrue(merged.debugLogging)
    }
}
