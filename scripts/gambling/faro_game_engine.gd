class_name FaroGameEngine
extends RefCounted
## Pure deterministic 1890s Faro ("Bucking the Tiger") rules & Casekeeper math engine.

const MIN_BET_CENTS := 5
const CHIP_VALUES := [5, 10, 25]
const MAX_TURN_WAGER_CENTS := 50
const MAX_ACTIVE_SPOTS := 3
const DAILY_BANK_CAP_CENTS := 200

const MODE_SHORT_SHOE := 0
const MODE_FULL_SHOE := 1
const MODE_TUTORIAL := 2

const SIDE_HIGH_9_PLUS := &"HIGH_9_PLUS"
const SIDE_LOW_A_4 := &"LOW_A_4"
const SIDE_FACE_JQK := &"FACE_JQK"

var mode: int = MODE_SHORT_SHOE
var soda_card: Dictionary = {}
var turn_index: int = 0
var remaining_counts: Array[int] = []
var bets: Dictionary = {}
var last_bets: Dictionary = {}
var pending_side_wager: Dictionary = {}
var accepted_side_wager: Dictionary = {}
var history: Array[Dictionary] = []

var _rng := RandomNumberGenerator.new()
var _shoe: Array[Dictionary] = []


func _init() -> void:
	_reset_counts(0)


## Starts a fresh Faro deal from a shuffled 52-card deck.
func start_new_deal(deal_mode: int = MODE_SHORT_SHOE, seed_value: int = -1) -> Dictionary:
	mode = MODE_FULL_SHOE if deal_mode == MODE_FULL_SHOE else MODE_SHORT_SHOE
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()

	var deck: Array[Dictionary] = []
	for suit in 4:
		for rank in range(1, 14):
			deck.append({"rank": rank, "suit": suit})
	for i in range(deck.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := deck[i]
		deck[i] = deck[j]
		deck[j] = tmp

	_reset_counts(4)
	if mode == MODE_SHORT_SHOE:
		# Burn 32 cards onto the Casekeeper first, leaving 20 cards (1 Soda + 8 turns + 3 Finale).
		for _b in 32:
			var burned := deck.pop_front() as Dictionary
			remaining_counts[int(burned["rank"])] -= 1

	soda_card = deck.pop_front() as Dictionary
	remaining_counts[int(soda_card["rank"])] -= 1
	_shoe = deck
	turn_index = 0
	bets.clear()
	pending_side_wager.clear()
	accepted_side_wager.clear()
	history.clear()
	return {"soda_card": soda_card.duplicate(), "cards_remaining": cards_remaining()}


func start_tutorial_deal() -> void:
	mode = MODE_TUTORIAL
	turn_index = 0
	soda_card = {"rank": 6, "suit": 0}
	_shoe.clear()
	_reset_counts(0)
	for rank: int in [2, 5, 7, 9, 3, 10, 4, 11, 13]:
		_shoe.append({"rank": rank, "suit": rank % 4})
		remaining_counts[rank] += 1
	bets.clear()
	last_bets.clear()
	pending_side_wager.clear()
	accepted_side_wager.clear()
	history.clear()


func set_tutorial_next_pair(losing_rank: int, winning_rank: int) -> void:
	if mode != MODE_TUTORIAL or _shoe.size() <= 3 or losing_rank == winning_rank:
		return
	for slot in 2:
		var wanted := losing_rank if slot == 0 else winning_rank
		for index in range(slot, _shoe.size()):
			if int(_shoe[index]["rank"]) == wanted:
				var current := _shoe[slot]
				_shoe[slot] = _shoe[index]
				_shoe[index] = current
				break


## Returns remaining cards inside the brass dealing box.
func cards_remaining() -> int:
	return _shoe.size()


## Returns true if exactly one card of this rank remains in the box (0% split risk).
func is_case_card(rank: int) -> bool:
	return rank >= 1 and rank <= 13 and remaining_counts[rank] == 1


## Returns true if all four cards of this rank have already left the box.
func is_dead_card(rank: int) -> bool:
	return rank >= 1 and rank <= 13 and remaining_counts[rank] <= 0


## Returns true when 3 cards remain in the box for the Call the Turn finale.
func is_finale_ready() -> bool:
	return _shoe.size() == 3


## Returns total cents staked on the baize layout for the upcoming turn.
func get_total_wager_cents() -> int:
	var total := 0
	for entry: Dictionary in bets.values():
		total += int(entry.get("amount", 0))
	return total


## Attempts to place a chip onto a rank spot, optionally coppered to win on the losing card.
func place_bet(rank: int, chip_cents: int, copper: bool, wallet_cents: int) -> Dictionary:
	return _add_bet(rank, chip_cents, copper, wallet_cents, true)


## Restores a stake, which may contain several chips of different denominations.
func restore_riding_bet(rank: int, amount_cents: int, copper: bool, wallet_cents: int) -> Dictionary:
	return _add_bet(rank, amount_cents, copper, wallet_cents, false)


func _add_bet(rank: int, amount_cents: int, copper: bool, wallet_cents: int, single_chip: bool) -> Dictionary:
	if rank < 1 or rank > 13:
		return {"ok": false, "reason": &"bad_rank", "delta_cents": 0}
	if is_finale_ready() or _shoe.size() < 2:
		return {"ok": false, "reason": &"finale_active", "delta_cents": 0}
	if is_dead_card(rank):
		return {"ok": false, "reason": &"dead_card", "delta_cents": 0}
	var valid_amount := amount_cents in CHIP_VALUES if single_chip else amount_cents % MIN_BET_CENTS == 0
	if amount_cents < MIN_BET_CENTS or not valid_amount:
		return {"ok": false, "reason": &"bad_chip", "delta_cents": 0}
	if not bets.has(rank) and bets.size() >= MAX_ACTIVE_SPOTS:
		return {"ok": false, "reason": &"max_spots", "delta_cents": 0}
	if get_total_wager_cents() + amount_cents > MAX_TURN_WAGER_CENTS:
		return {"ok": false, "reason": &"max_wager", "delta_cents": 0}
	if wallet_cents < amount_cents:
		return {"ok": false, "reason": &"no_funds", "delta_cents": 0}

	bets[rank] = {"amount": int(bets.get(rank, {}).get("amount", 0)) + amount_cents, "copper": copper}
	return {"ok": true, "reason": &"", "delta_cents": amount_cents}


## Removes the entire stack from one layout spot and returns its face value.
func remove_bet(rank: int) -> int:
	var amount := int(bets.get(rank, {}).get("amount", 0))
	bets.erase(rank)
	return amount


## Flips an active spot between Win and Copper (betting to lose).
func toggle_copper(rank: int) -> bool:
	if not bets.has(rank):
		return false
	var cur := bets[rank] as Dictionary
	cur["copper"] = not bool(cur["copper"])
	return bool(cur["copper"])


## Removes all layout bets and returns total cents refunded.
func clear_bets() -> int:
	var refund := get_total_wager_cents()
	bets.clear()
	return refund


## Replays the previous turn's non-dead bets within current wallet and table caps.
func repeat_previous_bets(wallet_cents: int) -> Dictionary:
	if last_bets.is_empty():
		return {"ok": false, "spent_cents": 0}
	var avail := wallet_cents
	var spent := 0
	for rank_key in last_bets:
		var rank := int(rank_key)
		var prev := last_bets[rank_key] as Dictionary
		var amt := int(prev.get("amount", 0))
		var cop := bool(prev.get("copper", false))
		if amt <= 0 or is_dead_card(rank):
			continue
		if get_total_wager_cents() + amt > MAX_TURN_WAGER_CENTS or avail < amt:
			continue
		if not bets.has(rank) and bets.size() >= MAX_ACTIVE_SPOTS:
			continue
		bets[rank] = {"amount": amt, "copper": cop}
		avail -= amt
		spent += amt
	return {"ok": spent > 0, "spent_cents": spent}


## Exact expected net profit per 1c staked on a side wager using live Casekeeper counts.
func compute_side_wager_ev(kind: StringName) -> float:
	var total := cards_remaining()
	if total <= 0:
		return 0.0
	var fav := 0
	var mult := 1
	match kind:
		SIDE_HIGH_9_PLUS:
			mult = 1
			for r in range(9, 14):
				fav += remaining_counts[r]
		SIDE_LOW_A_4:
			mult = 2
			for r in range(1, 5):
				fav += remaining_counts[r]
		SIDE_FACE_JQK:
			mult = 3
			for r in range(11, 14):
				fav += remaining_counts[r]
		_:
			return 0.0
	var p := float(fav) / float(total)
	return p * float(mult + 1) - 1.0


## Returns the active Ruby side-wager offer if affordable, or an empty dictionary.
func get_pending_side_wager(wallet_cents: int) -> Dictionary:
	if pending_side_wager.is_empty():
		return {}
	var offer := pending_side_wager.duplicate()
	offer["affordable"] = wallet_cents >= int(offer.get("stake_cents", 10))
	offer["ev"] = compute_side_wager_ev(offer.get("kind", &""))
	return offer


## Accepts Ruby's pending side wager and returns cents deducted.
func accept_side_wager(wallet_cents: int) -> int:
	if pending_side_wager.is_empty() or not accepted_side_wager.is_empty():
		return 0
	var stake := int(pending_side_wager.get("stake_cents", 10))
	if wallet_cents < stake:
		return 0
	accepted_side_wager = pending_side_wager.duplicate()
	pending_side_wager.clear()
	return stake


## Declines Ruby's pending side wager for this turn.
func decline_side_wager() -> void:
	pending_side_wager.clear()


## Pulls Losing + Winning cards from the brass box and settles all wagers in integer cents.
func resolve_turn() -> Dictionary:
	if _shoe.size() < 2 or is_finale_ready():
		return {"ok": false}
	var losing_card := _shoe.pop_front() as Dictionary
	var winning_card := _shoe.pop_front() as Dictionary
	var l_rank := int(losing_card["rank"])
	var w_rank := int(winning_card["rank"])
	remaining_counts[l_rank] -= 1
	remaining_counts[w_rank] -= 1
	turn_index += 1

	var is_split := (l_rank == w_rank)
	var total_staked := 0
	var total_returned := 0
	var outcomes: Array[Dictionary] = []

	for rank_key in bets:
		var rank := int(rank_key)
		var entry := bets[rank_key] as Dictionary
		var amt := int(entry["amount"])
		var cop := bool(entry["copper"])
		total_staked += amt
		var returned := 0
		var status := &"push"
		if is_split and rank == w_rank:
			returned = amt - int(amt / 2.0)
			status = &"split"
		elif rank == w_rank:
			returned = amt * 2 if not cop else 0
			status = &"win" if not cop else &"loss"
		elif rank == l_rank:
			returned = amt * 2 if cop else 0
			status = &"win" if cop else &"loss"
		else:
			returned = amt
			status = &"push"
		total_returned += returned
		outcomes.append({"rank": rank, "amount": amt, "copper": cop, "returned": returned, "status": status})

	if not bets.is_empty():
		last_bets = bets.duplicate(true)
	bets.clear()

	var side_outcome: Dictionary = {}
	if not accepted_side_wager.is_empty():
		var kind: StringName = accepted_side_wager["kind"]
		var stake := int(accepted_side_wager["stake_cents"])
		var mult := int(accepted_side_wager["payout_mult"])
		var won := _matches_side_wager(kind, w_rank)
		var s_ret := stake * (1 + mult) if won else 0
		total_staked += stake
		total_returned += s_ret
		side_outcome = {"kind": kind, "stake": stake, "returned": s_ret, "won": won}
		accepted_side_wager.clear()

	pending_side_wager.clear()
	if mode != MODE_TUTORIAL:
		_maybe_roll_side_wager()

	var result := {
		"ok": true,
		"turn": turn_index,
		"losing_card": losing_card,
		"winning_card": winning_card,
		"is_split": is_split,
		"total_staked_cents": total_staked,
		"total_returned_cents": total_returned,
		"net_cents": total_returned - total_staked,
		"bet_outcomes": outcomes,
		"side_outcome": side_outcome,
		"finale_ready": is_finale_ready(),
	}
	history.append(result)
	return result


## Reads the exact 3 cards left on the Casekeeper for Call the Turn.
func get_finale_info() -> Dictionary:
	if not is_finale_ready():
		return {"ready": false}
	var counts: Dictionary = {}
	var ranks: Array[int] = []
	for card: Dictionary in _shoe:
		var r := int(card["rank"])
		counts[r] = int(counts.get(r, 0)) + 1
		ranks.append(r)
	var unique_ranks: Array[int] = []
	for r_key in counts:
		unique_ranks.append(int(r_key))
	unique_ranks.sort()
	var is_triple := unique_ranks.size() == 1
	var is_cathop := unique_ranks.size() == 2
	var mult := 4
	if is_cathop:
		mult = 2
	elif is_triple:
		mult = 1
	return {
		"ready": true,
		"ranks": ranks,
		"unique_ranks": unique_ranks,
		"counts": counts,
		"is_cathop": is_cathop,
		"is_triple": is_triple,
		"multiplier": mult,
	}


## Settles the 3-card Call the Turn finale (or skips when stake_cents == 0).
func resolve_call_the_turn(first_rank: int, second_rank: int, stake_cents: int) -> Dictionary:
	if not is_finale_ready():
		return {"ok": false}
	var info := get_finale_info()
	var mult := int(info["multiplier"])
	var losing := _shoe.pop_front() as Dictionary
	var winning := _shoe.pop_front() as Dictionary
	var hock := _shoe.pop_front() as Dictionary
	remaining_counts[int(losing["rank"])] -= 1
	remaining_counts[int(winning["rank"])] -= 1
	remaining_counts[int(hock["rank"])] -= 1
	bets.clear()
	pending_side_wager.clear()
	accepted_side_wager.clear()

	var won := stake_cents > 0 and first_rank == int(losing["rank"]) and second_rank == int(winning["rank"])
	var returned := stake_cents * (1 + mult) if won else 0
	return {
		"ok": true,
		"won": won,
		"losing_card": losing,
		"winning_card": winning,
		"hock_card": hock,
		"multiplier": mult,
		"stake_cents": stake_cents,
		"returned_cents": returned,
		"net_cents": returned - stake_cents,
	}


func _reset_counts(value: int) -> void:
	remaining_counts.clear()
	for _i in 14:
		remaining_counts.append(value)


func _maybe_roll_side_wager() -> void:
	if is_finale_ready() or _shoe.size() < 2:
		return
	var upcoming := turn_index + 1
	var trigger := upcoming in [3, 6] if mode == MODE_SHORT_SHOE else (upcoming % 5 == 0)
	if not trigger:
		return
	var roll := _rng.randi_range(0, 2)
	match roll:
		0:
			pending_side_wager = {
				"kind": SIDE_HIGH_9_PLUS,
				"stake_cents": 10,
				"payout_mult": 1,
				"label_ru": "Пари Руби: Выигрышная карта 9–К (1:1)",
				"label_en": "Ruby's Side Bet: Winning card 9–K (1:1)",
			}
		1:
			pending_side_wager = {
				"kind": SIDE_LOW_A_4,
				"stake_cents": 10,
				"payout_mult": 2,
				"label_ru": "Пари Руби: Выигрышная карта Т–4 (2:1)",
				"label_en": "Ruby's Side Bet: Winning card A–4 (2:1)",
			}
		_:
			pending_side_wager = {
				"kind": SIDE_FACE_JQK,
				"stake_cents": 10,
				"payout_mult": 3,
				"label_ru": "Пари Руби: Выигрышная карта В/Д/К (3:1)",
				"label_en": "Ruby's Side Bet: Winning card J/Q/K (3:1)",
			}


func _matches_side_wager(kind: StringName, winning_rank: int) -> bool:
	match kind:
		SIDE_HIGH_9_PLUS:
			return winning_rank >= 9
		SIDE_LOW_A_4:
			return winning_rank <= 4
		SIDE_FACE_JQK:
			return winning_rank >= 11
	return false
