# Changelog

## v7.2 (updated) — Complete Login Redesign + English Default

**New Design**
- Completely redesigned login/signup page with modern, clean layout
- Gradient background with radial glow
- Floating card-suit decorations (♠ ♥ ♦ ♣) in background
- Card-style container with rounded corners, gold border, drop shadow
- Decorative title with card suit symbols flanking "MARRIAGE"
- Subtitle "Nepali Card Game"
- Improved visual hierarchy: title → subtitle → divider → form → buttons
- Flat-style switch button and language button for cleaner look
- Better spacing and typography throughout

**Changes**
- Default language changed from Nepali to English
- Login page no longer uses the old flat VBox layout

## v7.2 — Login Redesign + Auto-Update + Bug Fixes

**New Features**
- Auto-update system: app checks server for new versions on startup and prompts to download/install
- Server `/version` endpoint returns version info and download URL

**New Design**
- Redesigned login/signup page with modern card-style layout
- Gradient background with floating card-suit decorations (♠ ♥ ♦ ♣)
- Card container with rounded corners, gold border, and drop shadow
- Decorative title with card suit symbols
- Improved visual hierarchy, spacing, and typography

**Bug Fixes**
- Fixed gradient overlay crash (ColorRect → TextureRect)
- Fixed potential memory leak in activation email handler (NetClient not freed on connection failure)

**Downloads**
- `marriage-7.2.apk` — latest

## v7.1 (updated) — Login Redesign + Bug Fixes

**New Design**
- Redesigned login/signup page with modern card-style layout
- Gradient background with floating card-suit decorations (♠ ♥ ♦ ♣)
- Card container with rounded corners, gold border, and drop shadow
- Decorative title with card suit symbols flanking "Marriage" text
- Improved visual hierarchy, spacing, and typography
- Language/credit moved below the card for cleaner layout

**Bug Fixes**
- Fixed gradient overlay (ColorRect → TextureRect, invalid texture property)
- Fixed potential memory leak in activation email handler (NetClient not freed on connection failure)

All notable releases of **Marriage** (Maharjan Brothers).

## v7.1 — 2026-12-25

**Fix**
- Keep cards in the hand row: dropping a card off the hand returns it to the fan (no more lost/misplaced cards).

**Gameplay / economy (recent v7.x work)**
- Coin stakes: pick a maal-to-coin stake before entering a game.
- Show the stake rate, your coin balance, and each seat's points/coins at the table.
- Deduct coins when losing a hand at a stake.
- New accounts start with 1000 coins; one-time 1000-coin grant for pre-coin accounts.
- Coin shop packs set to 5000 / 10000 / 15000.

**Downloads (Android)**
- `marriage-7.1.apk` (latest) — https://github.com/namastemaharjan-bit/marriage-game-maharjan-bros/releases/download/v7.1/marriage-7.1.apk
- `marriage-6.9.apk` (previous) — https://github.com/namastemaharjan-bit/marriage-game-maharjan-bros/releases/download/v7.1/marriage-6.9.apk

## v6.9

- Previous Android APK build (packaged in the v7.1 release). Superseded by v7.1.

## Earlier milestones

- **v6.x–v5.x**: table layout/landscape polish, seat/throw/pile positioning, turn-message and popup fixes, maal/show-melds flow.
- **Online**: authoritative server, rooms, reconnect tokens, 60s turn timer, voice chat relay.
- **Accounts**: email sign-up/login with activation codes (SMTP), hashed local accounts.
- **UI**: Nepali-first UI with English toggle, larger text, unified theme, card art/sound generators.
- **Engine**: Marriage/Nepali rummy rules engine with headless tests.
