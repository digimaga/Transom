English | [日本語](README.ja.md)

# Transom

**Windows-style window controls and app menus, right above your Mac windows.**

Transom is a menu-bar app that adds a separate title bar above ordinary macOS windows. It brings the app menu, minimize, maximize, and close controls to each window while keeping the original macOS menu bar, window buttons, and toolbar available. The bar shows the app name and menus; window titles appear in tooltips.

The name comes from the small window above a door or window: a *transom*.

**Transom 0.2.0 (build 2) · MIT license**

[Download for Apple Silicon (DMG)](https://github.com/digimaga/Transom/releases/download/v0.2.0/Transom-0.2.0-arm64.dmg) · [Build from source](#from-source) · [Verification status](#verification-status)

The DMG is for Apple Silicon Macs running macOS 14 or later. The app has an ad hoc signature and no Developer ID signature or Apple notarization. macOS may block it from opening.

## Screenshot

![Transom’s external menu bar above a Safari window](docs/images/transom-safari-reference.png)

*Appearance reference: Safari with Transom, captured on 2026-10-04. Appearance may vary with settings and macOS version.*

## Features

- **Menus next to each window.** Open the app menu, File, Edit, and other menus through native macOS menus. Narrow bars collect extra menus under `»`.
- **Window controls on the right.** Minimize, maximize/restore, and close. Maximize leaves room for the external bar instead of entering native full screen.
- **Drag and double-click.** Drag empty bar space to move the window. Double-click it to maximize/restore; double-click its top 5 points to maximize vertically while keeping the width and horizontal position.
- **Window context menu.** Right-click the bar for window controls, reserving space above that window, or excluding its app.
- **Appearance settings.** Choose the bar color, active-window accent, line or fill style, line thickness, and bar height from the **TR** menu.
- **Per-app exclusions and optional launch at login.** Manage both from **TR**. The interface follows the macOS language setting, with Japanese and English support.

### Experimental native drag (unreleased current source)

The current source adds **TR → Drag Using the Native Mac Method (Experimental)**. It is not included in the published v0.2.0 DMG. It is off by default, and dragging uses the existing Accessibility method. When enabled, the feature requires separate macOS **Screen & System Audio Recording** permission. It does not capture or save screen images or audio. Turning the feature off does not revoke the OS permission. Change that separately in System Settings. Permission changes may require restarting Transom. If permission is absent or the method is unsupported, the existing Accessibility path is used. The native method requires a mouse-down input event and verifies that the same press is still held. Explicit session input through Accessibility is also eligible. When the option is on, Transom checks permission at launch to reduce the delay before the first drag. It checks again when you start dragging.

If the option is still unchecked after you grant permission, select it again in the TR menu. When a window moves too close to the top of the screen to fit the bar, Transom hides the bar. Move the window down to make room for it again.

The bar may briefly overlap the top edge of the window when it starts moving. If you release the button quickly, the window can stop short or return to its starting position. If the window settles back at its starting position after a short, nearly straight drag, Transom can move it once to the requested position after verifying the window and the gesture. You may notice a brief delay. If macOS has moved the window partway, Transom leaves it there. Turn the option off if this affects your workflow.

This drag method uses the private `SLSDragWindowRelativeToMouse` function through `TransomBridge`, alongside the existing private functions `SLSMainConnectionID` and `_AXUIElementGetWindow`. It depends on macOS and may stop working in a future version.

## Requirements

| Item | Requirement |
| --- | --- |
| macOS | Build target: macOS 14 or later. Recorded hardware testing covers specific scenarios on macOS 26 and 27.0.1, not every supported OS. |
| Hardware | Hardware verification was performed on Apple Silicon. Intel Macs have not been verified. |
| Build tools (source only) | Swift 6 toolchain from Xcode or compatible Command Line Tools. The project uses Swift 5 language mode. |
| Permission | Accessibility access for the copy of `Transom.app` you launch. |

There are no external Swift package dependencies. Homebrew and XcodeGen are not required.

## Install and launch

### From the DMG

1. Open the downloaded DMG.
2. Drag **Transom** to the **Applications** folder, then eject the disk image.
3. Open **Transom** from Applications.

Continue to [First launch and permissions](#first-launch-and-permissions).

### From source

Clone this repository, or download and extract its source ZIP. From Terminal:

```bash
git clone https://github.com/digimaga/Transom.git
cd Transom
bash scripts/build-app.sh --release
open dist/Transom.app
```

If you downloaded the ZIP, open Terminal in the extracted `Transom` folder and start with the build command.

By default the build writes `dist/Transom.app`; it does not install into `/Applications` or enable launch at login. Use a fixed app location. If you move or rebuild it, check Accessibility permission for the copy you actually launch.

### First launch and permissions

1. Find **TR** in the macOS menu bar.
2. Allow **Transom** in **System Settings → Privacy & Security → Accessibility**, then restart Transom if the bars do not appear.
3. Move an ordinary window down to leave about 40 points below the menu bar. The default external bar is 30 points high and needs room above the window.

Alternatively, choose **TR → Reserve Bar Space on Frontmost Window**. This explicitly moves, and if needed shrinks, just that window. Transom does not rearrange windows automatically at launch. Window movement and resizing also occur when you use its drag, maximize, or restore controls. Raising the bar height can hide a bar when space is insufficient. Lowering the height can restore the bar and its right-click reserve-space control when space becomes sufficient; the TR reserve-space command also remains available.

### Signing and updates

The build script uses a certificate named `Transom` from the keychain when available; otherwise it applies an ad-hoc signature. The script does not perform Apple notarization. No signing keys or certificates are included. Set `CODESIGN_IDENTITY` if you need a particular signing identity (`-` selects ad-hoc signing). Set `TRANSOM_OUTPUT_DIR` to use a different output directory; the default is `dist`. If a build is interrupted, inspect the reported lock and backup before removing the lock or restoring the bundle.

Quit Transom from **TR** before replacing or rebuilding the app. Signature changes can require granting Accessibility permission again. To stop using it, quit the app; disable **Launch at Login** first if you enabled it.

## Permissions and privacy

Accessibility access lets Transom read window and menu information and perform the actions you select in other apps, including saving or closing documents. Those actions are handled by the target app and can change its data.

- Window titles, available document URLs, menu labels, and selection context are used in memory to identify and validate the target. Window titles can appear in the bar's tooltip.
- Transom has no app network communication or analytics. The optional experimental native drag in the current source requests Screen & System Audio Recording permission only when the user chooses to enable it, as described above. Transom does not request Input Monitoring, record keystrokes, disable SIP, or inject code into other apps.
- Appearance settings, enabled state, and excluded app identifiers are stored locally in macOS preferences. Runtime logs record status, numeric window IDs, and timing; they do not include document names, document URLs, menu labels, or selected text.
- **TR → Copy Diagnostics (No Document Names)** copies version, OS, permission/capability flags, and counts to your clipboard. Nothing is uploaded automatically. The legacy private ordering API is detected for diagnostics only and is not used for current rendering; AppKit public relative ordering and a metadata check determine placement. Review the contents before sharing them.

## Known limitations

- Native full-screen windows, sheets, modal dialogs, and windows smaller than 280 points wide or 120 points high are excluded.
- If there is not enough vertical room for the bar, it stays hidden instead of covering the original controls or content. Windows extending sideways or downward off-screen can keep their bars; the off-screen portion is clipped. Multiple-display behavior still needs hardware testing.
- Menus depend on what each app exposes through Accessibility. Lazily generated menus, custom controls, and Option-key alternatives may be unavailable. Use the original macOS menu for those items.
- An action is refused if Transom cannot verify the exact window, focus, or menu context. It does not guess by title or automatically retry a command with an uncertain result.
- Spaces support follows the windows currently visible. The bar is a separate window, so unified animations with Mission Control, Stage Manager, or Space transitions are not guaranteed.
- Exact window identification uses a private macOS API through `TransomBridge`. OS updates can break compatibility. This is not a Mac App Store build.
- Maximize/restore depends on the target app's size constraints. Restore frames are kept only while Transom is running and the window remains tracked.

## Troubleshooting

| Symptom | First checks |
| --- | --- |
| No bars | Check Accessibility permission for the launched app, the enabled setting in TR, app exclusions, and free space above a normal window. |
| A menu is missing or an action is refused | Try the original macOS menu. Collect Transom diagnostics and a minimal reproduction using a test document. |
| Permission stops working after rebuilding | Quit the old app, check the current app's location and Accessibility entry, then launch that copy again. |
| Build fails | Confirm `xcrun swift --version` reports Swift 6 or later and that the selected Xcode/Command Line Tools installation is usable. Include the first build error in a report. |

For reports, see [contributing and bug reports](CONTRIBUTING.md). Remove personal data from logs and screenshots before posting.

## Verification status

A local automated verification of the drag and menu changes, on **2026-12-29**, passed **95 Swift tests across 17 suites** and five isolated regression groups on macOS 27.0.1 / Apple Silicon. This local result is separate from verification of the distributed v0.2.0 build.

In the local build, Transom loads each submenu when you open it. Use “Show More” to reach the rest of a long list. Transom can only show entries the app exposes through Accessibility. We verified bookmark selection in Firefox 162.0.2 with a dedicated test profile.

The regression groups load current production code to check AX control flow, tracking, menu requests, gestures, and Bash 3.2 compatibility without live AX actions. In the 2026-10-23 test audit, assertions detected nine selected mutations. See the [test audit ledger](docs/TEST_AUDIT.md) for scope and evidence. Hardware checks on 2026-12-12 covered individual scenarios. Earlier GUI checks on macOS 26 and 27.0.1 covered specific apps and OS versions.

Multiple displays, Intel hardware, and a complete acceptance rerun on macOS 27 remain unverified. See the dated [validation records](docs/VALIDATION.md) and [acceptance checklist](docs/ACCEPTANCE.md) for individual results. `BUILD_STATUS.json` is the historical 2026-09-16 build snapshot, not the current compatibility summary. `MANIFEST.sha256` is a historical checksum list matching all 41 entries at `cd11c86`; do not use it to verify current artifacts.

## Development

```bash
# Build both apps, run unit/isolated regression tests, and check source/configuration.
bash scripts/verify.sh

# Build the separate app used for manual window/menu verification.
bash scripts/build-app.sh --lab
open dist/TransomLab.app
```

TransomLab creates test windows. Its **verification save** command writes fixture files and an event log under `~/Library/Application Support/TransomLab/`. It is a separate app and is not included in the normal Transom bundle.

CI builds and unit tests do not exercise live Accessibility, focus, or Spaces. Use the [acceptance checklist](docs/ACCEPTANCE.md) for hardware testing, and distinguish new observations from earlier records.

- [Contributing and bug reports / 開発参加・不具合報告](CONTRIBUTING.md)
- [Architecture](docs/ARCHITECTURE.md), [development handoff](docs/HANDOFF.md), and [review notes](docs/REVIEW.md) — Japanese developer documents, including historical notes.
- [Agent development rules](AGENTS.md)

## License

[MIT](LICENSE). API references and prior projects consulted during development are listed in [Sources](docs/SOURCES.md).
