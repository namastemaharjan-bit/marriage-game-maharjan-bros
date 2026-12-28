# Marriage — Google Play store listing draft

App name: **Marriage** · Package `com.marriage.game` · Version 7.2 (code 72)
Upload file: `build/marriage-7.2.aab` (AAB export, Gradle build, target SDK 36)

## Assets (in `build/store/` on the dev PC)

| Asset | File |
|---|---|
| Phone screenshots (portrait) | `1-login.png`, `2-menu.png` (1080×1920) |
| Phone screenshots (landscape) | `3-table.png`, `4-table-seen.png`, `5-online.png` (2400×1080) |
| Feature graphic 1024×500 | `feature-graphic-1024x500.png` |
| App icon 512×512 | `icon-512.png` |

## Short description (80 chars max)

EN: Nepali rummy card game: offline bots & online play with voice chat
NE: नेपाली तास खेल: अफलाइन बटहरूसँग र अनलाइन भ्वाइस च्याटसहित

## Full description (EN)

Marriage is the classic Nepali rummy card game, made by Maharjan Brothers.

Play with 3 decks and 21 cards per player: make pure melds to see the maal,
then meld out to win the hand.

Features:
• Offline play against bot opponents (3 difficulty levels)
• Online multiplayer rooms with codes or quick play
• In-game voice chat while you play online
• Coins and stakes: win coins for every hand, spend them at the table
• Nepali and English language, with Nepali card names
• Reconnect automatically if your connection drops

No ads. Just cards, family and friends.

## Full description (NE)

Marriage भनेको महार्जन बन्धुहरूले बनाएको नेपाली तास खेल हो।

३ डेक र हरेक खेलाडीसँग २१ कार्ड: माल हेर्न शुद्ध समूह बनाउनुहोस्, अनि
सबै कार्ड मिलाएर हात जित्नुहोस्।

विशेषताहरू:
• बटहरूसँग अफलाइन खेल (३ कठिनाइ स्तर)
• कोड वा क्विक प्ले मार्फत अनलाइन बहु-खेलाडी कोठाहरू
• अनलाइन खेल्दा भ्वाइस च्याट
• सिक्का र सट्टा: हरेक हात जित्दा सिक्का कमाउनुहोस्
• नेपाली र अंग्रेजी भाषा, नेपाली कार्ड नामहरूसहित
• जडान टुटेमा स्वतः पुनः जोडिने

विज्ञापन छैन। केवल कार्ड, परिवार र साथीहरू।

## Release notes (v7.2)

Bigger, clearer text across the whole game; larger opponent cards; coin
symbols and a working demo coin shop; fixed hidden panels in online quick
play; auto-update checks.

## Play Console form answers (cheat sheet)

- **Pricing**: Free. **Ads**: No ads.
- **Data safety**: collects Email address, User IDs (username), and Audio
  (voice chat, transmitted to other players in the room in real time, not
  stored). Purpose: app functionality/account. Not shared, not sold.
  Data encrypted in transit where configured. Deletion: via the
  account-deletion page (support email).
- **Content rating**: card game with simulated gambling (virtual coins,
  no real-money gambling, no real purchases in this build). Not directed
  at children.
- **Target audience**: 13+ / general audience, not children.
- **App access (reviewer notes)**: app starts at the login screen. Reviewers
  can tap "Sign up", create any username/password — the activation code is
  shown inside the app — then log in and tap "Play offline". Online play
  needs a reachable game server; offline play against bots needs none.
- **Privacy policy URL**: GitHub Pages page (see docs/privacy.html).
- **Account deletion URL**: same page, "Deleting your account" section.

## TODO before production submission

1. Support email is set in `docs/privacy.html`: Namastemaharjan@gmail.com
   (also use it as the developer contact email in Play Console).
2. Online default servers are private LAN/Tailscale addresses. For public
   online play, deploy the server at a public address (VPS or tunnel) and
   rebuild with that `ws://` address before advertising online play.
3. Coin shop: real Google Play Billing is planned **after** the Play
   account exists (decided 29 Dec 2026). Planned consumable products:
   `coins_5000`, `coins_10000`, `coins_15000`, matching the demo packs.
   Until Billing is integrated and tested with license testers, the demo
   shop (free instant coins) is for internal testing only — before any
   production submission, either ship with Billing ready or disable the
   shop button in the Play build (demo taps can be farmed for unlimited
   coins).
4. Every new upload needs a higher version code than 72 (bump in
   `scripts/version.gd` + export preset together). Promoting an existing
   internal/closed release to production does not need a new upload.
