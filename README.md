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

# run the game (needs a display)
~/bin/godot-bin
```

## Roadmap

1. Rules engine + tests (done: 83 checks)
2. Offline play: hot-seat + bot opponents (bot play done, table UI done)
3. Online multiplayer: authoritative server, rooms, reconnect
4. Android build; iOS-export-ready project
