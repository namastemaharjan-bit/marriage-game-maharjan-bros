# marriage

Made by **Maharjan Brothers** – Namaste & Sajan.

A digital version of **Marriage**, the Nepali rummy card game: 3 decks,
21 cards per player, pure melds to see the maal, then meld out to win.

Target platforms: Android and iOS, with offline play and online multiplayer.
Built with **Godot 4** (GDScript).

## Layout

```
engine/     rules engine (cards, deck, meld validation, scoring)
scenes/     Godot scenes and UI
scripts/    UI scenes, theme, audio, locale, net client
server/     online multiplayer server
assets/     card textures, sound effects, fonts
locale/     UI strings (Nepali + English) and translations
tools/      asset and translation generators
tests/      headless test runners
docs/       rules reference
```

## Language

The UI is Nepali first; the language button on the main menu switches to
English and the choice is remembered. Strings live in `locale/ui.tsv`
(`key<TAB>nepali<TAB>english`); after editing them rebuild the translations:

```sh
~/bin/godot-bin --headless --path . -s res://tools/build_translations.gd
```

## Art and sound

Card textures and sound effects are generated (no external assets):

```sh
python3 tools/gen_cards.py    # assets/cards/*.png
python3 tools/gen_sounds.py   # assets/sounds/*.wav
```

## Rules

See [docs/rules.md](docs/rules.md) for the ruleset being implemented and the
variant questions still to confirm.

## Development

Requires Godot 4 (`~/bin/godot-bin` on this machine).

```sh
# import the project (first time / after adding files)
~/bin/godot-bin --headless --import

# run the rules-engine tests
~/bin/godot-bin --headless -s res://tests/test_runner.gd

# run the UI smoke test
~/bin/godot-bin --headless -s res://tests/test_ui_smoke.gd

# run the online end-to-end test (needs the server running)
~/bin/godot-bin --headless -s res://tests/test_online.gd

# run the room-manager unit tests
~/bin/godot-bin --headless -s res://tests/test_rooms.gd

# run the game (needs a display)
~/bin/godot-bin
```

## Online multiplayer

The server is a headless Godot script using the same rules engine:

```sh
~/bin/godot-bin --headless --path . -s res://server/server.gd -- --port 9080
```

Players choose **Online multiplayer** in the menu, enter the server address
(`ws://<host>:9080`), then create a room or join one with its 4-letter code.
The server is authoritative: it redacts other players' hands and only sends
each player what they are allowed to know.

- **Reconnect**: each seat gets a token. If a player drops mid-game their seat
  is held and marked offline; the client stores the token and reconnects
  automatically (the token is kept in `user://session.cfg`).
- **Turn timer**: a player who takes longer than 60 seconds has their turn
  played for them by the server.
- **Voice chat**: tap the mic button at the table to talk to the other
  players. Audio is captured at 16 kHz mono, sent in 50 ms packets over the
  same connection, and relayed by the server to the rest of the room. On
  Android the app asks for the microphone permission the first time; the
  APK declares `RECORD_AUDIO` and `INTERNET`. The server also serves the
  built APKs over HTTP on port 9081 (`http://<host>:9081/`) for downloading.

## Email (activation codes)

Copy `smtp.cfg.example` to `smtp.cfg` and fill in your mail account
(Gmail needs an app password). `smtp.cfg` is git-ignored. The server sends the
activation code when the sign-up screen asks for it; without it the code is
shown in the app instead.

## Android

```sh
# debug build
~/bin/godot-bin --headless --export-debug "Android" build/marriage.apk

# release build (signed with the release keystore)
~/bin/godot-bin --headless --export-release "Android" build/marriage-release.apk
```

Output: `build/marriage.apk` and `build/marriage-release.apk` (package
`com.marriage.game`). Requires the Android SDK (configured in Godot editor
settings), export templates and keystores. `export_presets.cfg` is machine
specific and git-ignored; copy `export_presets.cfg.example` and fill in your
paths and passwords. The release keystore lives in
`~/.local/share/godot/keystores/release.keystore`; its password is in
`~/.config/opencode/marriage_release_pass`. Keep that keystore safe: updates
to the published app must be signed with it. iOS export needs macOS with Xcode.

## iOS

The same project runs on iPhone, but Apple requires iOS builds to be made on a
Mac with Xcode - this cannot be done on Linux. To build it:

1. On a Mac with Xcode: open the project in Godot, Project -> Export -> Add -> iOS.
2. Fill in the bundle identifier (e.g. `com.marriage.game`), your Apple team ID,
   and the privacy descriptions (at least the microphone one for voice chat).
3. Export the project, then open the generated Xcode project, pick your device
   and run from Xcode (a free Apple ID works for personal devices; the App Store
   needs the Apple Developer Program).

The project uses only cross-platform APIs (touch input, orientation requests,
`mailto:`/`sms:` share links), and the microphone permission prompt on iOS comes
from the Info.plist description set in step 2.

## Roadmap

1. Rules engine + tests (done: 83 checks)
2. Offline play: bot opponents and table UI (done)
3. Online multiplayer: authoritative server, rooms, tables, reconnect, turn timers (done)
4. Android builds: debug and release APKs (done); iOS-export-ready project
