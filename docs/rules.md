# Marriage (Nepali rummy) — rules reference

Marriage is a Nepali rummy-style card game, played especially during Dashain/Tihar.
This document is the ruleset the game engine will implement. Items marked
**CONFIRM** are variant-dependent and should be confirmed with the table's house rules.

## Players and deck

- 2 to 5 players (4 is the most common table). Each player plays alone.
- 3 standard 52-card decks shuffled together (156 cards). Every specific card
  exists exactly 3 times.
- 3 printed jokers ("man" cards) are mixed in (159 cards in all). A printed
  joker is wild once you have seen the maal. Some tables also add a
  "superman" that is wild from the start.
- Each player is dealt **21 cards**.
- One card is turned face up to start the discard pile (never a printed
  joker); the rest is the stock.

## Melds (sets)

Every meld is exactly **3 cards**:

- **Tunnela / tunnel** (pure): 3 identical cards (same rank AND suit). Possible
  because 3 decks are used.
- **Pure sequence** (pure): 3 consecutive cards of one suit, no joker used.
  Ace may be low (A-2-3) or high (Q-K-A). K-A-2 does not wrap around.
- **Trial**: 3 cards of the same rank in different suits.
- **Dirty sequence** (after seeing only): a sequence where a maal/joker card
  stands in for a missing card.
- **Dublee**: 2 identical cards (variant that counts pairs as a meld).

To **see the maal**, you lay down **3 pure melds** (pure sequences/tunnelas, any
mix) on your turn, or (variant) 7 dublees.

## Maal / maal (the joker)

- The first player to show 3 pure melds draws a card at random from the middle
  of the stock. That card is the **maal** card (called maal at some tables). It decides
  which cards are wild and worth points.
- Other players who show 3 pure melds later may look at it too.
- If the maal is 7♥, then for a player who has seen:
  - 7♥ (maal itself): wild, worth points
  - 8♥ (poplu): 3 copies exist
  - 6♥ (jhiplu): 3 copies exist
  - 7♦ (alter, same rank same colour): 3 copies exist
  - 7♠ / 7♣ (ordinary jokers): wild, worth 0
  - 6♥-7♥-8♥ together ("marriage"): worth a bonus

Point table (7♥ maal example) **CONFIRM** against house rules:

| Card | Name | Points (1 / 2 / 3 copies) |
| --- | --- | --- |
| 7♥ | Maal | 3 / 8 / – |
| 8♥ | Poplu | 2 / 5 / 10 |
| 6♥ | Jhiplu | 2 / 5 / 10 |
| 7♦ | Alter | 5 / 15 / 25 |
| 7♠ 7♣ | Ordinary joker | 0 (but wild) |
| 6♥ 7♥ 8♥ | Marriage | 10 together (two marriages 30) |

## A turn

1. Draw the top card of the stock **or** the top card of the discard pile.
2. Discard one card face up.
- You cannot discard the card you just picked up.
- Before seeing, you may only take the discard if it immediately completes a
  pure sequence or tunnela (**CONFIRM**).
- Turn order is typically anticlockwise (**CONFIRM**).

## Ending a hand

- Form all 21 cards into melds (7 melds) and discard your last card, or
  (variant) complete an 8th dublee.
- Scoring: the winner collects points for going out plus the maal they hold;
  players who never saw the maal pay extra. **CONFIRM** the settlement table.

## Open questions (need house rules)

- [ ] Maal/tiply point table used by your group
- [ ] Printed jokers / superman in or out
- [ ] Trial (same rank, different suits) allowed as a meld?
- [ ] Dublee rule (7 to see, 8 to finish)?
- [ ] Turn direction, first player after deal
- [ ] Score settlement at end of hand
- [ ] Online: table size, turn timer, reconnect behaviour
