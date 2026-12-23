# marriage

A digital version of **Marriage**, the Nepali rummy card game: 3 decks,
21 cards per player, pure melds to see the maal, then meld out to win.

Target platforms: Android and iOS, with offline play and online multiplayer.
Built with **Godot 4** (GDScript).

## Layout

```
engine/     rules engine (cards, deck, meld validation, scoring)
scenes/     Godot scenes and UI
tests/      headless test runner
server/     online multiplayer server (planned)
docs/       rules reference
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

## Android

```sh
~/bin/godot-bin --headless --export-debug "Android" build/marriage.apk
```

Output: `build/marriage.apk` (package `com.marriage.game`). Requires the
Android SDK (configured in Godot editor settings), export templates and a
debug keystore. iOS export needs macOS with Xcode.

## Roadmap

1. Rules engine + tests (done: 83 checks)
2. Offline play: bot opponents and table UI (done)
3. Online multiplayer: authoritative server, rooms, tables (v1 done; reconnect and turn timers pending)
4. Android build (done: debug APK); iOS-export-ready project
