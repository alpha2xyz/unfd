# unfd

Switches the keyboard language by itself and fixes text typed in the wrong layout (⌥⇧Space). Called AutoLang until 0.4.0: the Swift module (`PRODUCT_MODULE_NAME: AutoLang`), the tests and the bundle ID (`com.alpha2xyz.autolang`, so saved settings carry over) keep that name; the project, scheme, target and app are `unfd`.

This file is public-safe: it holds only facts a contributor needs to build and change the app. Private notes live in the workspace folder above this repo, never in this repo.

## Stack

- macOS 14.0+, SwiftUI, Swift 6.0.
- The Xcode project is generated from `project.yml` by XcodeGen. Never edit `unfd.xcodeproj` by hand; it is gitignored. Change `project.yml`, then run `xcodegen generate`.

## Layout

- `unfd/App/`: app entry point (`@main`) and app-wide settings.
- `unfd/Features/<Feature>/`: one folder per screen or feature (view + its logic).
- `unfd/Core/`: models and services shared by features.
- `unfd/Resources/`: asset catalog (app icon, named colors), localized strings.
- `AutoLangTests/`: unit tests.

## Commands

The `DEVELOPER_DIR=` prefix points the build at Xcode even when the Mac's default tools are only the Command Line Tools.

- Generate project: `xcodegen generate`
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -scheme unfd -configuration Debug -derivedDataPath build.noindex build`
- Test: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -scheme unfd -derivedDataPath build.noindex test`
- Run: `open build.noindex/Build/Products/Debug/unfd.app`

## Releases

- A release is published by CI, not by hand. Raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`, add `docs/releases/<version>.md` (the release notes), and update the zip name in the README. When that reaches `main`, CI builds the universal app and creates the tag `v<version>` and the release with `unfd-<version>.zip`.
- `install.sh` installs or updates from the latest release with one Terminal line. It must stay safe to run twice.

## The macOS permission

- The app needs the permission behind `AXIsProcessTrusted()`. Up to macOS 27.2 the user sees it as **Accessibility**. From macOS 27.3 the pane called Accessibility is only for assistive apps (screen readers, voice control), and unfd sits under **Privacy & Security > System & App Protection Override**.
- On 27.3+ the system shows no prompt. The user clicks **+**, picks unfd, then chooses between **Choose Apps** and **Override System Protections**. unfd needs the second: with Choose Apps `AXIsProcessTrusted()` can read true while key presses never reach the app.
- The full grant makes macOS show five fixed warning rows (all data, hidden photos, browsing, control, monitoring). They are the same for every app and code cannot narrow them; there is no smaller permission for this kind of app.
- Never tell the user to grant **Full Disk Access**: the app does not need it.

## Conventions

- Colors come from named colors in the asset catalog, never hex values in code.
- Every user-facing string goes through `Localizable.xcstrings` (Arabic and English).
- A change is done when it builds, the tests pass, and the changed screen was run and seen.
