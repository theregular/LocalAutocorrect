# LocalAutocorrect

A small, menu-bar-only macOS prototype that brings silent, as-you-type autocorrect and auto-capitalisation to apps where the native AppKit text system does not run — Chromium and Electron apps such as Chrome, Slack, ChatGPT, Claude, and Grok Bot.

Everything stays on the Mac. As-you-type correction uses Apple's local `NSSpellChecker` (`AppleSpell`) and a `CGEventTap`. Option+Command+V runs a one-shot local grammar polish with an installed MLX model. There is no cloud service and no account.

## What it does

- Tracks a rolling word and sentence buffer while you type forward.
- Resets that buffer on caret movement: arrow keys, mouse clicks, Command/Control shortcuts, and app switches.
- Capitalises the first letter after `. `, `! `, `? `, or a new line, while leaving abbreviations, decimals, versions, and URLs alone (`e.g.`, `i.e.`, `v1.2`, `3.14`).
- Capitalises standalone `i` and contractions: `i` → `I`, `i'm` → `I'm`, `i've` → `I've`, `i'll` → `I'll`, `i'd` → `I'd`.
- Fixes accidental double-initial capitals (`THis` → `This`) without touching acronyms (`API`, `HTTP`, `IAM`).
- On Space or punctuation, asks `NSSpellChecker` for a local correction (`teh` → `the`) in the system spelling language (for example `en_GB`).
- Skips tokens that look like code, identifiers, paths, or URLs (`camelCase`, `snake_case`, digits, slashes, dots, `@`, all-caps acronyms).
- If you press Backspace immediately after a correction, restores what you typed. The ignore list is never updated automatically.
- Capitalises the first word of a fresh field, after Return/Enter, and after a click when Accessibility reports the caret at the start of the field or line.
- Press **Option+Command+V** to polish the current selection, or the whole focused field when nothing is selected. The local MLX model may fix spelling, capitalisation, punctuation, and grammar. Personal-dictionary words are listed in the polish prompt so the model leaves their spelling and capitalisation unchanged. If no model is installed, the shortcut logs and shows a brief status and leaves the text unchanged.
- Press **Option+Command+D**, or choose **Add Words…** in the popover, to open a single-line Spotlight pill. Type words separated by commas and press Return to save them and dismiss the bar. Saved words appear as removable pills in the menu-bar popover. Esc or an outside click dismisses the bar.

## Requirements

- macOS 14 or later (MLX Swift)
- Xcode (`xcodebuild` is required to compile MLX Metal shaders). Command Line Tools alone can still run `swift test`.
- Accessibility permission (required for `CGEventTap`)
- Optional: one or more MLX model folders in `~/Library/Caches/models/mlx-community/`. Each folder needs `config.json` and at least one `*.safetensors` file. This build never downloads models.

## Build and run

From the repository root on a Mac:

```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh
open LocalAutocorrect.app
```

`scripts/build-app.sh` uses `xcodebuild` when Xcode is active so `mlx.metallib` / `default.metallib` and MLX resource bundles are copied into the `.app`. `LSUIElement` is set in `Resources/Info.plist`, so the app appears only in the menu bar.

To run the pure typing-intelligence tests (these also run on Linux if Swift is installed):

```bash
swift test
```

## Accessibility permission

The event tap cannot see keystrokes until Accessibility is granted.

1. Launch `LocalAutocorrect.app`. macOS may show the Accessibility prompt.
2. If it does not, open the menu-bar icon and choose **Open Accessibility Settings…**. The panel stays open while you change other settings, and closes when you click outside, click the menu-bar icon again, or press Esc.
3. Enable **LocalAutocorrect** under **System Settings → Privacy & Security → Accessibility**.
4. If the toggle was already on from an earlier unsigned build, turn it off and on again after rebuilding. `scripts/build-app.sh` signs with `CODESIGN_IDENTITY` if set, otherwise a local `LocalAutocorrect Dev` certificate when one exists, otherwise ad-hoc `-`. A stable identity keeps Accessibility permission across rebuilds.

The popover header shows whether permission is currently granted.

## Menu bar

Click the menu-bar icon to open a Control Center-style popover. Toggles, model rows, the auto-unload picker, and dictionary pill removal leave the panel open so you can change several settings in one visit. The panel closes when you click outside it, click the menu-bar icon again, or press Esc. **Open Accessibility Settings…**, **Add Words…**, **Open Config**, **Open Log**, and **Quit LocalAutocorrect** close the panel first.

- **Enabled** — master switch.
- Status pill: **Accessibility needed**, **Ready**, **Paused**, **Polishing…**, or the current polish status, plus whether the selected model is loaded.
- **Open Accessibility Settings…** when permission is missing.
- **Auto-Capitalise**, **Autocorrect**, **Fix Double Caps**.
- **Exclude [frontmost app]** — per-app exclusion for whatever is currently focused.
- **One-Shot Polish (⌥⌘V)** — enable or disable the local MLX polish shortcut.
- **Polish (⌥⌘V) & Model** — lists installed MLX models from `~/Library/Caches/models/mlx-community/`, with a checkmark on the active model. If none are installed, the list shows **No models available**. Downloading models is a later change. The same section has **Keep Model Loaded** (on by default), **Auto-Unload After** (`5m` / `10m` / `15m`, used only when keep-loaded is off), and **Unload Model**.
- **Personal Dictionary (N)** with **Add Words…** and shortcut hint **⌥⌘D**, plus removable saved-word pills and **Open Config**.
- **Debug Logging** and **Open Log**. When logging is on, rewrite, undo, and reset lines go to `~/Library/Logs/LocalAutocorrect.log`. Excluded apps and secure fields are never logged.
- **Quit LocalAutocorrect**.

## Excluded apps

By default the prototype stays out of:

- Terminals and IDEs, so code is left alone: Kitty, Terminal, iTerm2, Cursor, VS Code, Xcode, and a few other common terminals.
- Native Apple apps that already run system autocorrect: Notes, Mail, Messages, TextEdit, Safari.
- Launchers and non-activating search panels: Spotlight, Raycast, Alfred, LaunchBar.
- Remote desktop and VDI viewers, because keystrokes go to a machine Accessibility cannot inspect: Citrix Viewer / Workspace, Windows App, VMware and Omnissa Horizon, Parallels Client, Jump Desktop, RealVNC, Screen Sharing, TeamViewer, AnyDesk, RustDesk, Royal TSX, and XQuartz.
- Bare FreeRDP clients launched from a terminal (`sdl-freerdp`, `xfreerdp`, and the FreeRDP 3 / Wayland names). Those processes have no bundle identifier, so they are matched by executable name.
- Any focused `AXSearchField` or `AXComboBox`, including search bars whose inline autocomplete consumes Backspace.
- Embedded terminal inputs inside Electron/IDE apps (xterm.js, Ghostty, Cove), even when the host app itself is not excluded. Chat and composer fields in those apps still get autocorrect.

Spotlight does not become the frontmost app. The prototype therefore also reads the focused Accessibility element’s process ID and bundle identifier, and checks that against the exclusion list.

Chrome, Slack, ChatGPT, Claude, and similar Chromium/Electron apps are **not** excluded.

The live config is stored as JSON at:

```text
~/Library/Application Support/LocalAutocorrect/config.json
```

The file is created on first launch. Edit `excludedBundleIdentifiers`, `ignoredWords`, `debugLogging`, `selectedModelID`, `polishShortcutEnabled`, `keepModelLoaded`, or `idleUnloadMinutes` and reopen the popover (or relaunch). Bundle identifiers are matched case-insensitively. Words are added to `ignoredWords` only when you edit the file or use the Personal Dictionary panel (**⌥⌘D**). Matching is case-insensitive; the file keeps the casing you typed. Adding or removing a word updates live autocorrect immediately. `debugLogging` defaults to `false` and is optional in older config files. `selectedModelID` is optional; when it is missing or no longer on disk, the first discovered model is used. `polishShortcutEnabled` defaults to `true`. `keepModelLoaded` defaults to `true`, which keeps a loaded model in memory until you switch models or choose **Unload Model**. When `keepModelLoaded` is `false`, `idleUnloadMinutes` is `5`, `10`, or `15` and each polish run resets that sliding timer.

On upgrade, newly introduced default exclusions are merged into an existing `config.json` once. `appliedDefaultExclusions` records which defaults have already been offered, so a bundle ID you later remove is not added back. FreeRDP executable-name exclusions are applied at runtime and are not stored in `excludedBundleIdentifiers`.

To print the frontmost app's identifier:

```bash
osascript -e 'id of app (path to frontmost application as text)'
```

## Architecture

| Layer | Role |
| --- | --- |
| `Sources/TypingIntelligence` | Pure Swift engine: buffer, heuristics, capitalisation, undo, model discovery, polish prompt/sanitizer, personal-dictionary parsing. No AppKit. Unit-tested. |
| `Sources/LocalAutocorrect` | macOS host: `CGEventTap`, `NSSpellChecker`, Secure Input, menu-bar popover, Spotlight-style dictionary panel, text injection, local MLX polish. |
| `Tests/TypingIntelligenceTests` | Deterministic tests with a mock spell checker. |

Synthetic replacement events are stamped with `eventSourceUserData = 0x4C414352` (`LACR`) so the tap never re-processes its own backspaces and characters.

When `IsSecureEventInputEnabled()` is true — a password field or password manager holding Secure Input — the app pauses and clears the buffer immediately.

## Known `CGEventTap` limitations

- **Accessibility is mandatory.** Without it, `tapCreate` fails and nothing is corrected.
- **Secure Input hides keys.** Password fields, some password managers, and `sudo` in Terminal stop delivery. The prototype pauses rather than guessing.
- **Caret context after a click depends on Accessibility.** The prototype asks Chromium/Electron apps to enable `AXManualAccessibility`, then reads `AXFocusedUIElement`, `AXValue`, and `AXSelectedTextRange` on the first typed character after a click, arrow, or app switch, once focus has settled. Chromium often focuses an inner `AXGroup` or `AXStaticText`; the reader descends from `AXWebArea`/`AXGroup` and walks up to the enclosing `AXTextArea`/`AXTextField`. If `AXValue` or the caret is still missing, it falls back to Text Markers (`AXStartTextMarker`, `AXSelectedTextMarkerRange`) for a confirmed prefix. If that read fails, it does not guess sentence-start, and a `Cmd+V` clipboard tail is used only as a fallback. Typing `.` / `!` / `?` plus Space, or pressing Return, still starts a new sentence. Debug `sync` lines record `source`, `role`, `hasValue`, and `hasCaret` without logging field text.
- **Some apps ignore synthetic events** or use custom text engines (games, certain Java/Qt views). Corrections may not land there. Remote desktop viewers are excluded by default so local rewrites never reach the remote session.
- **macOS may disable a slow tap.** The host re-enables the tap on timeout and on a short watchdog timer.
- **Backspace counts characters, not UTF-16 units.** English corrections are fine; unusual grapheme clusters can be off by one delete.
- **Real-word grammar errors are out of scope.** `AppleSpell` corrects non-words (`teh`), not `their`/`there`.
- **Cursor and other IDEs are excluded by default** because silent replacement fights code. Use the per-app exclusion toggle if you want the prototype in a particular editor. Integrated terminal panes stay skipped even after that, because they expose an Accessibility textarea whose DOM class or description identifies the terminal.
- **This is a prototype.** It is meant to be audited and run locally, not shipped as a system-wide input method.

## Privacy

- No network entitlement is requested. One-shot polish loads weights only from a local model directory and never downloads a checkpoint.
- Spell checking uses the on-device `NSSpellChecker` only.
- The ignore list is user-managed in `config.json` and the Personal Dictionary panel. Backspace never adds words and never calls `learnWord`.
- Exclusion settings stay in Application Support on this Mac.

## Security notes for auditors

The event tap observes key-down events for the login session. That is inherent to as-you-type correction. The prototype:

- drops events while paused, excluded, or under Secure Input
- ignores its own tagged synthetic events
- never writes typed text to disk or logs
- keeps decision logic in a separate module that can be read without AppKit

Review `Sources/LocalAutocorrect/EventTapController.swift` and `Sources/TypingIntelligence/TypingEngine.swift` first.
