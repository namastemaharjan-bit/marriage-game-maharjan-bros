extends SceneTree

## Headless test runner:
##   ~/bin/godot-bin --headless --path . -s tests/test_runner.gd

var checks := 0
var failures := 0


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func c(rank: int, suit: int, copy := 0) -> Card:
	return Card.make(rank, suit, copy)


func _initialize() -> void:
	test_deck()
	test_maal()
	test_melds()
	test_meld_finder()
	test_game_flow()
	test_see_and_declare()
	test_bot_game()
	test_card_names()
	test_start_shows()
	test_show_melds()
	test_accounts()
	test_voice()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_deck() -> void:
	var pack := Deck.build_pack()
	check(pack.size() == Deck.pack_size(), "pack has 156 cards + 3 jokers")
	var jokers := 0
	var counts := {}
	for card: Card in pack:
		if card.printed_joker:
			jokers += 1
			continue
		var key := "%d/%d" % [card.rank, card.suit]
		counts[key] = counts.get(key, 0) + 1
	check(jokers == Deck.JOKERS, "pack holds three printed jokers")
	var all_three := true
	for key: String in counts:
		if counts[key] != 3:
			all_three = false
	check(all_three and counts.size() == 52, "each of the 52 cards appears exactly 3 times")

	var deal := Deck.deal(4, Deck.JOKERS, 42)
	var hands: Array = deal["hands"]
	check(hands.size() == 4, "4 hands dealt")
	var hand_total := 0
	for hand: Array in hands:
		hand_total += hand.size()
	check(hand_total == 84, "4 players x 21 cards")
	check(deal["discard"] is Card, "starter discard exists")
	check(deal["stock"].size() == Deck.pack_size() - 84 - 1, "stock holds the rest")
	for s in 20:
		var d := Deck.deal(5, Deck.JOKERS, s)
		if (d["discard"] as Card).printed_joker:
			check(false, "starter discard is never a joker (seed %d)" % s)
	check(true, "starter discard is never a joker")


func test_maal() -> void:
	var maal := Maal.new(c(7, 1))  # tiplu is 7 of hearts
	check(maal.is_wild(c(7, 0)), "7S is wild (tiplu rank)")
	check(maal.is_wild(c(7, 1, 2)), "7H is wild")
	check(maal.is_wild(c(6, 1)), "6H (jhiplu) is wild")
	check(maal.is_wild(c(8, 1)), "8H (poplu) is wild")
	check(not maal.is_wild(c(6, 0)), "6S is not wild")
	check(not maal.is_wild(c(9, 1)), "9H is not wild")
	check(maal.points_for(c(7, 1), 1) == 3, "tiplu x1 = 3")
	check(maal.points_for(c(7, 1), 2) == 8, "tiplu x2 = 8")
	check(maal.points_for(c(7, 2), 1) == 5, "alter x1 = 5")
	check(maal.points_for(c(8, 1), 2) == 5, "poplu x2 = 5")
	check(maal.points_for(c(7, 0), 1) == 0, "ordinary joker = 0")
	check(maal.marriage_points(1) == 10, "one marriage = 10")
	check(maal.marriage_points(2) == 30, "two marriages = 30")


func test_melds() -> void:
	var maal := Maal.new(c(7, 1))
	# Tunnela: three copies of the same card.
	check(Meld.is_tunnela([c(7, 1, 0), c(7, 1, 1), c(7, 1, 2)]), "tunnela of 7H x3")
	check(not Meld.is_tunnela([c(7, 1, 0), c(7, 1, 1), c(7, 2, 0)]), "not tunnela across suits")
	check(not Meld.is_tunnela([c(7, 1, 0), c(7, 1, 0), c(7, 1, 1)]), "not tunnela with duplicate copy")

	# Pure sequences.
	check(Meld.is_pure_sequence([c(5, 0), c(6, 0), c(7, 0)]), "5-6-7 spades")
	check(Meld.is_pure_sequence([c(3, 2), c(1, 2), c(2, 2)]), "A-2-3 diamonds (unsorted)")
	check(Meld.is_pure_sequence([c(12, 3), c(13, 3), c(1, 3)]), "Q-K-A clubs")
	check(not Meld.is_pure_sequence([c(13, 3), c(1, 3), c(2, 3)]), "K-A-2 does not wrap")
	check(not Meld.is_pure_sequence([c(5, 0), c(6, 1), c(7, 0)]), "mixed suits not a sequence")

	# Trials.
	check(Meld.is_trial([c(8, 0), c(8, 1), c(8, 2)]), "trial of three 8s")
	check(not Meld.is_trial([c(8, 0), c(8, 0), c(8, 2)]), "trial needs distinct suits")

	# Dublee.
	check(Meld.is_doublee([c(9, 1, 0), c(9, 1, 1)]), "dublee of 9H x2")
	check(not Meld.is_doublee([c(9, 1, 0), c(9, 1, 0)]), "same physical card is not a dublee")

	# Dirty sequences with the maal 7H.
	check(Meld.is_dirty_sequence([c(6, 1), c(8, 1), c(7, 1, 1)], maal), "6H-wild-8H")
	check(not Meld.is_dirty_sequence([c(6, 1), c(9, 1), c(7, 1, 1)], null), "no wilds without maal")
	check(not Meld.is_dirty_sequence([c(5, 0), c(7, 0, 2), c(8, 0)], maal), "5S-wild-8S is not a run")
	check(Meld.is_dirty_sequence([c(5, 0), c(6, 0), c(7, 0, 2)], maal), "5S-6S-wild")

	# Wild melds only count after seeing. 7S is wild but not a heart, so
	# 6H-8H-7S is not a natural pure sequence.
	check(Meld.kind([c(6, 1), c(8, 1), c(7, 0, 1)], maal, false) == Meld.Kind.INVALID,
		"dirty sequence invalid before seeing")
	check(Meld.kind([c(6, 1), c(8, 1), c(7, 0, 1)], maal, true) == Meld.Kind.DIRTY_SEQUENCE,
		"dirty sequence valid after seeing")
	check(Meld.kind([c(5, 0), c(6, 0), c(7, 0)], maal, false) == Meld.Kind.PURE_SEQUENCE,
		"pure sequence kind")
	check(Meld.kind([c(5, 0), c(6, 0), c(8, 0)], maal, true) == Meld.Kind.INVALID,
		"gap without wild is invalid")

	# After seeing, a joker can stand in for any card: trials and tunnelas too.
	var joker := Card.joker(0)
	check(Meld.kind([c(8, 0), c(8, 1), joker], maal, false) == Meld.Kind.INVALID,
		"joker trial invalid before seeing")
	check(Meld.kind([c(8, 0), c(8, 1), joker], maal, true) == Meld.Kind.DIRTY_SEQUENCE,
		"joker completes a trial of 8s")
	check(Meld.kind([c(9, 2, 0), c(9, 2, 1), joker], maal, true) == Meld.Kind.DIRTY_SEQUENCE,
		"joker completes a tunnela")
	check(Meld.kind([c(8, 0), c(9, 0), joker], maal, true) == Meld.Kind.DIRTY_SEQUENCE,
		"joker completes a sequence")
	check(Meld.kind([c(8, 0), c(9, 1), joker], maal, true) == Meld.Kind.INVALID,
		"joker cannot fix mismatched cards")
	check(Meld.kind([c(6, 1), c(8, 1), c(7, 0, 1)], maal, true) == Meld.Kind.DIRTY_SEQUENCE,
		"wild card in a sequence still validates")

	# Pure check used for "seeing".
	check(Meld.is_pure([c(5, 0), c(6, 0), c(7, 0)]), "pure sequence is pure")
	check(Meld.is_pure([c(7, 1, 0), c(7, 1, 1), c(7, 1, 2)]), "tunnela is pure")
	check(not Meld.is_pure([c(8, 0), c(8, 1), c(8, 2)]), "trial is not pure")


func test_meld_finder() -> void:
	var maal := Maal.new(c(7, 1))
	var hand := [c(5, 0), c(6, 0), c(7, 0), c(9, 1), c(10, 1), c(11, 1), c(2, 2), c(3, 2), c(4, 2), c(13, 3)]
	var pure := MeldFinder.find_pure_melds(hand, 3)
	check(pure.size() == 3, "three pure melds found in hand")

	check(MeldFinder.can_partition([c(5, 0), c(6, 0), c(7, 0), c(9, 1), c(10, 1), c(11, 1)], maal),
		"two pure sequences partition")
	check(MeldFinder.can_partition([c(5, 1), c(6, 1), c(7, 0)], maal),
		"sequence with wild partitions once seen")
	check(not MeldFinder.can_partition([c(5, 1), c(6, 1), c(7, 0)], null),
		"same cards do not partition without maal")
	check(not MeldFinder.can_partition([c(5, 0), c(6, 0), c(9, 1), c(10, 1), c(11, 1), c(2, 2)], maal),
		"junk does not partition")


func test_game_flow() -> void:
	var game := Game.new(4, 7)
	check(game.players.size() == 4, "game has 4 players")
	check(game.players[0].hand.size() == 21, "each player starts with 21 cards")
	check(game.stock.size() == Deck.pack_size() - 84 - 1, "stock after deal")
	check(game.phase == Game.Phase.DRAW, "starts in draw phase")

	check(game.draw_stock(), "can draw from stock")
	check(game.current().hand.size() == 22, "hand grows to 22 after draw")
	check(game.phase == Game.Phase.ACT, "draw moves to act phase")
	check(not game.draw_stock(), "cannot draw twice")
	var drawn := game.drawn
	check(game.discard_card(drawn), "can discard the card drawn from stock")
	check(game.players[0].last_thrown != null and game.players[0].last_thrown.same_card(drawn),
		"the player's last thrown card is remembered")
	check(game.players[0].thrown.size() == 1 and game.players[0].thrown[0].same_card(drawn),
		"the round's thrown cards are kept")
	check(game.turn == 1, "turn passes to next player")
	check(game.phase == Game.Phase.DRAW, "back to draw phase")

	# Taking the discard before seeing is only allowed when it completes a
	# pure meld.
	var p := game.current()
	p.hand.clear()
	p.hand.append(c(5, 0))
	p.hand.append(c(6, 0))
	p.hand.append(c(9, 3))
	game.discard.clear()
	game.discard.append(c(7, 0))
	check(game.can_take_discard(), "discard completing a pure run may be taken")
	check(game.draw_discard(), "take discard")
	check(p.hand.size() == 4, "taken card joins the hand")
	check(not game.discard_card(game.drawn), "cannot throw back the card just taken")
	var other := p.hand[0]
	check(game.discard_card(other), "can discard another card")
	check(game.turn == 2, "turn passes on")

	# Anti-clockwise or not, turns cycle through every seat.
	for i in 3:
		var g := Game.new(3, 11 + i)
		g.draw_stock()
		g.discard_card(g.drawn)
		check(g.turn == 1, "turn cycles to seat 1")


func test_see_and_declare() -> void:
	var game := Game.new(2, 3)
	var p := game.players[0]
	# Only one real card in the stock: the maal must never be a printed joker.
	game.stock.clear()
	game.stock.append(Card.joker(0))
	game.stock.append(c(9, 3))
	game.stock.append(Card.joker(1))
	p.hand.clear()
	for card: Card in [c(2, 0), c(3, 0), c(4, 0), c(2, 1), c(3, 1), c(4, 1), c(2, 2), c(3, 2), c(4, 2),
			c(9, 0), c(10, 0), c(11, 0), c(5, 3)]:
		p.hand.append(card)
	game.phase = Game.Phase.ACT
	game.drawn = c(5, 3)
	check(game.can_see(p), "three pure melds allow seeing")
	var melds := MeldFinder.find_pure_melds(p.hand, 3)
	check(game.see_maal(melds), "see_maal succeeds")
	check(p.seen, "player is seen")
	check(game.tiplu != null and game.maal != null, "tiplu and maal exist")
	check(not game.tiplu.printed_joker, "the maal card is never a printed joker")
	check(p.melds.size() == 3, "three melds laid down")
	check(p.hand.size() == 4, "hand shrinks by 9 cards")
	check(not game.can_see(p), "cannot see twice")

	# Craft a declaring hand: 3 melds laid + 4 melds + 1 odd card in hand.
	var g := Game.new(2, 5)
	var q := g.players[0]
	q.seen = true
	q.hand.clear()
	q.melds.clear()
	q.melds.append([c(2, 0), c(3, 0), c(4, 0)])
	q.melds.append([c(2, 1), c(3, 1), c(4, 1)])
	q.melds.append([c(2, 2), c(3, 2), c(4, 2)])
	var hand_cards := [c(9, 0), c(10, 0), c(11, 0), c(9, 1), c(10, 1), c(11, 1),
		c(9, 2), c(10, 2), c(11, 2), c(9, 3), c(10, 3), c(11, 3), c(13, 0)]
	for card: Card in hand_cards:
		q.hand.append(card)
	g.tiplu = c(7, 1)
	g.maal = Maal.new(g.tiplu)
	g.phase = Game.Phase.ACT
	g.drawn = c(13, 0)
	check(g.can_declare(q), "can declare with four melds and one odd card")
	var odd_index := q.hand.size() - 1
	check(g.declare(odd_index), "declare succeeds")
	check(g.is_over(), "game is over")
	check(g.winner == 0, "winner is the declaring player")
	check(g.hand_scores.size() == 2, "scores computed")
	check(g.hand_scores[0] == Game.GOING_OUT_BONUS + Game.UNSEEN_PENALTY,
		"winner scores going-out bonus plus the unseen penalty")
	check(g.hand_scores[1] == g.maal_points(g.players[1]) - Game.UNSEEN_PENALTY,
		"unseen loser pays their penalty")


func test_bot_game() -> void:
	var game := Game.new(3, 123)
	var turns := 0
	while not game.is_over() and turns < 400:
		BotAI.take_turn(game)
		turns += 1
	check(turns < 400 or game.is_over(), "bot game terminates or hits the cap")
	if game.is_over():
		check(game.winner >= 0, "bot game produced a winner")

	for diff in [BotAI.Difficulty.EASY, BotAI.Difficulty.NORMAL, BotAI.Difficulty.HARD]:
		var g := Game.new(4, 500 + diff)
		var t := 0
		while not g.is_over() and t < 600:
			BotAI.take_turn(g, diff)
			t += 1
		check(g.is_over(), "difficulty %d game finishes (%d turns)" % [diff, t])


func test_card_names() -> void:
	check(c(1, 0).nepali_name() == "एक्का", "ace is एक्का")
	check(c(2, 0).nepali_name() == "दुक्का", "two is दुक्का")
	check(c(7, 2).nepali_name() == "सत्ता", "seven is सत्ता")
	check(c(10, 0).nepali_name() == "दहला", "ten is दहला")
	check(c(11, 1).nepali_name() == "गुलाम", "jack is गुलाम")
	check(c(12, 1).nepali_name() == "रानी", "queen is रानी")
	check(c(13, 3).nepali_name() == "राजा", "king is राजा")
	check(Card.joker(0).nepali_name() == "जोकर", "joker is जोकर")


func test_show_melds() -> void:
	# The search must find every pure meld, not just the first ones.
	var shared: Array[Card] = [c(2, 1, 0), c(3, 1, 0), c(4, 1, 0), c(3, 1, 1), c(4, 1, 1),
		c(5, 1, 0), c(4, 1, 2), c(5, 1, 1), c(6, 1, 0)]
	var found := MeldFinder.find_pure_melds(shared, 3)
	check(found.size() == 3, "the search finds three overlapping sequences")

	# Showing pure melds lays them down without seeing.
	var game := Game.new(2, 21)
	var p := game.players[0]
	p.hand.clear()
	p.melds.clear()
	for card: Card in [c(9, 0), c(10, 0), c(11, 0), c(3, 3), c(4, 3), c(5, 3), c(12, 2)]:
		p.hand.append(card)
	game.phase = Game.Phase.ACT
	game.drawn = c(12, 2)
	check(not p.seen, "player has not seen yet")
	check(game.show_pure_melds([[c(9, 0), c(10, 0), c(11, 0)]]), "showing a pure meld succeeds")
	check(p.melds.size() == 1 and p.hand.size() == 4, "the shown meld leaves the hand")
	check(not p.seen, "showing one meld does not reveal the maal")
	check(not game.show_pure_melds([[c(9, 0), c(10, 0), c(11, 0)]]), "cards cannot be shown twice")
	check(game.show_pure_melds([[c(3, 3), c(4, 3), c(5, 3)]]), "showing the second pure meld succeeds")
	check(game.pure_melds_needed(p) == 1, "one more pure meld is needed to see")
	check(not game.show_pure_melds([[c(9, 0), c(10, 1), c(11, 2)]]), "mixed suits are not a pure meld")

	# Seeing before drawing: a shown tunnela plus two sequences in hand.
	var g3 := Game.new(2, 11)
	var r := g3.players[0]
	r.hand.clear()
	r.melds.clear()
	r.melds.append([c(6, 3, 0), c(6, 3, 1), c(6, 3, 2)])
	for card: Card in [c(2, 1), c(3, 1), c(4, 1), c(5, 2), c(6, 2), c(7, 2), c(9, 3)]:
		r.hand.append(card)
	g3.phase = Game.Phase.DRAW
	check(g3.pure_melds_needed(r) == 2, "a shown tunnela leaves two to find")
	check(g3.can_see(r), "can see the maal before drawing")
	check(g3.see_maal([[c(2, 1), c(3, 1), c(4, 1)], [c(5, 2), c(6, 2), c(7, 2)]]),
		"seeing works in the draw phase")
	check(r.seen, "player is seen after seeing in the draw phase")

	# The maal calculation.
	var g4 := Game.new(2, 31)
	var pl := g4.players[0]
	pl.hand.clear()
	pl.melds.clear()
	for card: Card in [c(7, 1, 0), c(7, 1, 1), c(6, 1), c(8, 1), c(3, 3)]:
		pl.hand.append(card)
	g4.tiplu = c(7, 1)
	g4.maal = Maal.new(g4.tiplu)
	var bd := g4.maal_breakdown(pl)
	check(bd["marriage"] == 10, "the marriage bonus is counted")
	check(int(bd["total"]) == 8 + 2 + 2 + 10, "the breakdown adds cards and marriage")
	check(g4.maal_points(pl) == int(bd["total"]), "maal_points matches the breakdown")


func test_start_shows() -> void:
	var hand: Array[Card] = [c(5, 1, 0), c(5, 1, 1), c(5, 1, 2), c(8, 0), c(8, 1), c(8, 2), c(9, 3)]
	var groups: Array = Game.find_start_shows(hand)
	check(groups.size() == 2, "a tunnela and a trial are found")
	check(Meld.is_tunnela(groups[0]), "three identical cards form a tunnela")
	check(Meld.is_trial(groups[1]), "three suits of one rank form a trial")
	check(Game.find_start_shows([c(2, 0), c(3, 1), c(4, 2)] as Array[Card]).is_empty(),
		"unrelated cards are not a start group")

	var game := Game.new(2, 9)
	var p := game.players[0]
	p.hand.clear()
	for card: Card in [c(6, 1, 0), c(6, 1, 1), c(6, 1, 2), c(10, 0), c(2, 3)]:
		p.hand.append(card)
	p.melds.clear()
	p.bonus_points = 0
	p.pending_shows = Game.find_start_shows(p.hand)
	var hand_size := p.hand.size()
	check(game.expose_show(0, p.pending_shows[0]), "showing a start group succeeds")
	check(p.melds.size() == 1, "the shown group is laid on the table")
	check(p.hand.size() == hand_size - 3, "the shown cards leave the hand")
	check(p.bonus_points == Game.START_SHOW_POINTS, "showing earns its points")
	check(p.pending_shows.is_empty(), "the group is no longer pending")

	# A laid pure meld counts toward seeing the maal.
	var g2 := Game.new(2, 10)
	var q := g2.players[0]
	q.hand.clear()
	q.melds.clear()
	q.melds.append([c(2, 0), c(3, 0), c(4, 0)])
	for card: Card in [c(2, 1), c(3, 1), c(4, 1), c(9, 3), c(10, 3), c(11, 3), c(5, 2)]:
		q.hand.append(card)
	g2.phase = Game.Phase.ACT
	g2.drawn = c(5, 2)
	check(g2.pure_melds_needed(q) == 2, "one laid meld leaves two to find")
	check(g2.can_see(q), "two more pure melds in hand allow seeing")


func test_accounts() -> void:
	Accounts.file_path = "user://test_accounts.cfg"
	Accounts.session_path = "user://test_session.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Accounts.file_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Accounts.session_path))
	check(Accounts.sign_up("ab", "1234") == "auth.err_username", "short usernames are rejected")
	check(Accounts.sign_up("kaji", "12") == "auth.err_password_short", "short passwords are rejected")
	check(Accounts.sign_up("kaji", "1234", "9999") == "auth.err_confirm", "mismatched confirmation is rejected")
	check(Accounts.sign_up("kaji", "1234", "1234") == "auth.err_email_required", "an email is required")
	check(Accounts.sign_up("kaji", "1234", "1234", "kaji@example.com") == "", "sign up succeeds")
	check(Accounts.sign_up("kaji", "1234", "", "other@example.com") == "auth.err_exists", "duplicate usernames are rejected")
	check(Accounts.login("kaji", "wrong") == "auth.err_password", "wrong password is rejected")
	check(Accounts.login("nobody", "1234") == "auth.err_no_user", "unknown user is rejected")
	check(Accounts.login("Kaji", "1234") == "auth.err_not_active", "inactive accounts cannot log in")
	var pending := Accounts.pending_activation("kaji@example.com")
	check(str(pending.get("code", "")) != "", "the activation code is kept for the account")
	var wrong := "000000" if str(pending["code"]) != "000000" else "111111"
	check(Accounts.activate("kaji", wrong) == "auth.err_code", "a wrong activation code is rejected")
	check(Accounts.activate("kaji", str(pending["code"])) == "", "the account activates with its code")
	check(Accounts.login("Kaji", "1234") == "", "login succeeds (case-insensitive)")
	check(Accounts.sign_up("sita", "1234", "1234", "bad-email") == "auth.err_email", "invalid emails are rejected")
	check(Accounts.sign_up("sita", "1234", "1234", "sita@example.com") == "", "sign up with email succeeds")
	var sita := Accounts.pending_activation("sita")
	check(Accounts.activate("sita", str(sita["code"])) == "", "sita activates")
	check(Accounts.sign_up("gita", "1234", "1234", "sita@example.com") == "auth.err_exists", "duplicate emails are rejected")
	check(Accounts.login("sita@example.com", "1234") == "", "login works with the email")
	check(Accounts.login("sita@example.com", "wrong") == "auth.err_password", "email login checks the password")
	var cfg := ConfigFile.new()
	cfg.load(Accounts.file_path)
	var record: Dictionary = cfg.get_value("users", "kaji")
	check(str(record["hash"]) != "1234", "the password is not stored in plain text")
	check(str(record["hash"]).length() == 64, "the password is a SHA-256 hash")
	# A legacy account (no welcome grant yet) gets the trial coins on login.
	check(Accounts.sign_up("trial", "1234", "1234", "trial@example.com") == "", "trial account created")
	var trial_cfg := ConfigFile.new()
	trial_cfg.load(Accounts.file_path)
	var trial: Dictionary = trial_cfg.get_value("users", "trial")
	trial.erase("coins")
	trial.erase("welcome_granted")
	trial["active"] = true
	trial_cfg.set_value("users", "trial", trial)
	trial_cfg.save(Accounts.file_path)
	check(Accounts.login("trial", "1234") == "", "legacy account logs in")
	check(Accounts.get_coins("trial") == Accounts.WELCOME_COINS, "legacy accounts get 1000 trial coins once")
	check(Accounts.login("trial", "1234") == "", "second login")
	check(Accounts.get_coins("trial") == Accounts.WELCOME_COINS, "the trial coins are not granted twice")
	check(Game.win_coins(0) == Game.WIN_BASE_COINS, "a win without maal pays the base")
	check(Game.win_coins(25) == 10 + 25 * 2, "one maal point is worth two coins")
	check(Game.win_coins(25, 5) == 10 + 25 * 5, "the exchange rate can be raised")
	check(Game.win_coins(25, 0) == 0, "practice games pay no coins")
	check(Game.loss_coins(0, 2) == 10, "losing costs at least the base")
	check(Game.loss_coins(10, 5) == 10 + 10 * 5, "losing costs your maal times the rate")
	check(Game.loss_coins(10, 0) == 0, "practice games cost no coins")
	check(Game.win_coins(-5) == Game.WIN_BASE_COINS, "negative maal never removes coins")
	check(Accounts.get_coins("kaji") == Accounts.WELCOME_COINS, "new accounts get the welcome coins")
	check(Accounts.add_coins("kaji", 100) == Accounts.WELCOME_COINS + 100, "coins are added")
	check(Accounts.add_coins("kaji", -5000) == 0, "the coin balance never goes negative")
	check(Accounts.get_coins("nobody") == 0, "unknown accounts have no coins")
	Accounts.remember("kaji")
	check(Accounts.remembered() == "kaji", "the session is remembered")
	Accounts.forget()
	check(Accounts.remembered() == "", "logging out forgets the session")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Accounts.file_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Accounts.session_path))


func test_voice() -> void:
	var frames := PackedVector2Array()
	var rate := 44100.0
	for i in int(rate * 0.1):
		var v := sin(TAU * 440.0 * i / rate) * 0.5
		frames.append(Vector2(v, v))
	var pcm := Voice.downsample(frames, rate)
	var expected := int(Voice.SAMPLE_RATE * 0.1) * 2
	check(absi(pcm.size() - expected) <= 4, "downsample yields ~16 kHz PCM (%d bytes)" % pcm.size())
	check(pcm.size() % 2 == 0, "PCM is 16-bit aligned")
	var back := Voice.pcm_to_frames(pcm)
	check(back.size() == pcm.size() / 2, "frames roundtrip")
	var peak := 0.0
	for f in back:
		peak = maxf(peak, absf(f.x))
	check(peak > 0.2 and peak <= 0.55, "signal level survives the roundtrip (peak %.2f)" % peak)
	check(Voice.downsample(PackedVector2Array(), rate).is_empty(), "empty input gives empty output")
	check(is_equal_approx(Voice.packet_seconds(pcm), 0.1), "packet duration is computed")

	var loud := PackedByteArray()
	loud.resize(16)
	loud.encode_s16(0, 2000)
	loud.encode_s16(8, -300)
	check(VoiceChat._peak(loud) == 2000, "the voice noise gate reads the peak")
	check(VoiceChat._peak(PackedByteArray()) == 0, "an empty packet has no peak")
