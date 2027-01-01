<p align="center">
  <img src="docs/icon.png" width="160" alt="unfd icon">
</p>
<h1 align="center">unfd</h1>
<p align="center"><b>Stop pressing the language key. Your Mac types in the right language, Arabic or English.</b></p>

<p align="center"><img src="docs/demo.gif" width="480" alt="unfd demo: hgsghl ugd;l becomes السلام عليكم with ⌥⇧Space, and the address bar switches to English by itself"></p>

<p align="center"><img src="docs/screenshots/panel.png" width="320" alt="unfd menu bar panel"></p>

**unfd** is «عربي» typed with the English keyboard by mistake, the exact problem this app solves. It lives in the menu bar and switches between Arabic and English for you, and fixes text you already typed in the wrong layout.

## Main features

- **Fix wrong-layout text with `⌥⇧Space`:** typed `hgsghl ugd;l` while the keyboard was on English? Press `⌥⇧Space` and it becomes «السلام عليكم». It works both ways, on the selected text or, with nothing selected, on the last words of the line written in the same letters (Arabic or English). Press it again within 5 seconds to put the text back. The keyboard stays in that language for the field.
- **Address bars and links in English:** browser address bars, email, website and password fields switch to English the moment you click them. No more «غخع» when you meant `you`.
- **Slash commands in English:** a `/` at the start of a word (Claude and other AI apps, Slack, terminals) switches to English; Space, Return, Tab or Escape brings back the language you had before the `/`. A date like 10/2026 does not trigger it.

## Extra features (each one has its own switch in the panel)

- **Spotlight and System Settings follow your Mac's language.**
- **Every other field starts in your Mac's language,** and a field you already wrote in keeps the language of its text.
- **Terminals start in English,** because commands are English; if you correct it to Arabic 3 times in a row, it learns that instead.
- **Learns from your corrections:** correct the language 3 times in a row in the same kind of field, and it starts there in that language by itself. It also remembers the words you fix with `⌥⇧Space`, so it knows them next time. The panel's «اللي تعلّمته» page lists the places and words it learned; each one has a delete button, and one button clears them all.
- **Memory per WhatsApp chat:** switch once by hand in a chat and it keeps that language for it.
- **Numbers always 1234:** when it picks Arabic, it uses Apple's "Arabic – 123" layout (the same letters, with 1234567890 on the number row).
- **Fix words as you type (off by default):** when a word you just finished was typed in the wrong layout (`hgsghl` for «السلام»), it is replaced the moment you press Space and the keyboard switches. `⌘Z` within 5 seconds puts the original back and that word is left alone from then on (for the rest of the session if "Learns from your corrections" is off). Decided with bundled Arabic and English word lists, on your Mac; never in password, link or terminal fields.
- **Usage log (off by default):** writes the time, app and field type of each switch or fix, the language, the number of words, and a fixed note on why a switch was skipped or what a correction taught, to a file on your Mac, never the text. It is there to help improve the app and is never sent anywhere.
- **Start at login.**

## How it works

- It runs in the menu bar only, with no windows. The menu bar shows **ع** or **EN**.
- It needs one permission to know what kind of field you are in (an address bar, a search field, a chat). macOS calls it **Accessibility** up to 27.2 and **System & App Protection Override** from 27.3.
- Everything stays on your Mac. The app makes no network connections.
- It does not record what you type. What it saves, only on your Mac:
  - your settings and daily counters;
  - the language per WhatsApp chat, stored with the chat's name;
  - the learned field kinds (app, field type, language);
  - the words you fix with `⌥⇧Space` and the automatic fixes you undo (in `~/Library/Application Support/unfd/`). To stop saving them, turn off "Learns from your corrections"; to delete them, open «اللي تعلّمته» in the panel and delete a word, or clear all.

## Who it is for

Anyone who types both Arabic and English on a Mac and is tired of the language key.

## Requirements

- macOS 14 or later, Apple silicon or Intel.
- An Arabic keyboard layout and an English one (ABC or U.S.) in System Settings > Keyboard > Input Sources.

## Install

The short way, for a first install and for every update: paste this line in Terminal. It downloads the latest release, puts it in Applications and opens it, and macOS does not block the first launch. Then go to step 4.

```bash
curl -fsSL https://raw.githubusercontent.com/alpha2xyz/unfd/main/install.sh | bash
```

Or by hand:

1. Download `unfd-0.5.2.zip` from the [latest release](https://github.com/alpha2xyz/unfd/releases/latest) and open it.
2. Move `unfd.app` to the Applications folder.
3. Open it. The app is not notarized by Apple, so macOS blocks the first launch. You do this once:
   - macOS 15 or later: click **Done**, then go to System Settings > Privacy & Security, scroll down and click **Open Anyway** next to the unfd message, then confirm.
   - macOS 14: right-click the app, choose **Open**, then **Open** again.
4. Click the **ع / EN** item in the menu bar and press the button that opens System Settings.
   - macOS 27.3 or later: under Privacy & Security > System & App Protection Override, click **+**, pick unfd, choose **Override System Protections** and confirm the five items. Do not pick **Choose Apps**: with it, key presses never reach unfd. The five items are general text macOS shows for any app with this permission; unfd makes no network connections and does not touch your messages, photos or browser.
   - macOS 27.2 or earlier: turn on unfd under Privacy & Security > Accessibility.

Prefer Terminal? After step 2, `xattr -dr com.apple.quarantine /Applications/unfd.app` skips step 3.

## Known issues

- The app is signed ad hoc, so after installing a new build, remove unfd from the permission list (Accessibility, or System & App Protection Override on macOS 27.3 and later) with «−» and add it again.
- Apps that hide their text from Accessibility fall back to your Mac's language and what the app learned.
- Slash commands do not work where macOS hides key presses from other apps: password fields, and Terminal with Secure Keyboard Entry on.
- On a full menu bar, macOS can hide the ع / EN item behind its « overflow.

## Build from source

Requirements: Xcode 26 or later, [XcodeGen](https://github.com/yonaskolb/XcodeGen). No outside packages.

1. `xcodegen generate`
2. `xcodebuild -scheme unfd -configuration Release -derivedDataPath build.noindex build`
3. The app is at `build.noindex/Build/Products/Release/unfd.app`.

## License

[MIT](LICENSE)

## Credits

- The Arabic and English word lists in `unfd/Resources/Words/` come from [FrequencyWords](https://github.com/hermitdave/FrequencyWords) by Hermit Dave (OpenSubtitles 2018), licensed [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). See [NOTICE](NOTICE).
