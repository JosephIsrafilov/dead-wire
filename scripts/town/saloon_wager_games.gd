extends Node
## The wager is drawn once. The same outcome drives the prop, payout and receipt.

const HUD := preload("res://scripts/town/town_hud_strip.gd")
const PLAQUE_BRASS := preload("res://materials/style_tests/metal_brass_aged.tres")
const STAKE := 5
const SPIN_TIME := 2.65
const DICE_TIME := 1.65
const SPUR_RETURNS := [10, 0, 0, 0, 20, 0]
const DICE_RETURNS := [0, 10, 15, 20]
const COIN := preload("res://audio/sfx/foley/cup_clink_2.wav")
const RATTLE := preload("res://audio/sfx/foley/door_latch.wav")
const FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const FACES := [Vector3.UP, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.DOWN]
const DIE_SLOTS := [Vector3(-0.058, -0.156, 0.015), Vector3(0.054, -0.156, 0.034),
	Vector3(0, -0.156, -0.057)]

var props: Node3D
var campaign: CampaignStateStore
var rng := RandomNumberGenerator.new()
var selected_number := 1
var last_sector := -1
var last_dice := PackedInt32Array()
var busy := false
var _pending := Callable()
var _number_targets: Array[Interactable] = []
var _coin: Node3D
var _cage: Node3D
var _dice: Array[Node3D] = []
var _coffer: AudioStreamPlayer3D
var _rattle: AudioStreamPlayer3D
var _big_six: Label3D
var _hud: CanvasLayer
var _receipt: Label
var _receipt_timer: Timer

func mount(hall_props: Node3D, stand: Node3D, cage: Node3D, big_six: Node3D) -> void:
	props = hall_props
	rng.randomize()
	campaign = get_node("/root/CampaignState") as CampaignStateStore
	_cage = cage
	_build_dice()
	var brass: Material = props._metal(Color("c69a68"))
	_coin = props._disc(stand, Vector3.ZERO, 0.017, 0.007, brass)
	props._disc(_coin, Vector3.UP * 0.004, 0.012, 0.002, props._metal(Color("e3be80")))
	for number in range(1, 7):
		var spot: Interactable = props._target(stand, Vector3(_cell_x(number), 0.023, 0.285),
			Vector3(0.103, 0.034, 0.16), roll.bind(number))
		spot.name = "Bet%d" % number
		_number_targets.append(spot)
	props._box(big_six, "ClosedPlate", Vector3(0, -0.57, -0.029), Vector3(0.66, 0.107, 0.03), props._hall._wood)
	props._box(big_six, "Aged brass inset", Vector3(0, -0.57, -0.047), Vector3(0.61, 0.076, 0.010),
		PLAQUE_BRASS)

	_big_six = Label3D.new()
	_big_six.font = FONT
	_big_six.font_size = 52
	_big_six.pixel_size = 0.00048
	_big_six.outline_size = 0
	_big_six.modulate = Color("ead6aa")
	_big_six.shaded = true
	_big_six.position = Vector3(0, -0.57, -0.053)
	_big_six.rotation.y = PI
	big_six.add_child(_big_six)
	_coffer = props._speaker(&"Foley", COIN, Vector3.ZERO, -12.0, 7.0)
	_coffer.unit_size = 2.0
	_rattle = props._speaker(&"Foley", RATTLE, stand.position, -20.0, 6.0)
	_hud = HUD.new()
	add_child(_hud)
	_hud.mount(true)
	_receipt = _hud._plate("WagerReceipt", 17)
	_hud.get_node("TopLeftStrip").add_child(_receipt)
	_receipt.hide()
	_receipt_timer = Timer.new()
	_receipt_timer.one_shot = true
	add_child(_receipt_timer)
	_receipt_timer.timeout.connect(_receipt.hide)
	campaign.wallet_changed.connect(_hud.refresh)
	refresh_locale()

func _process(_delta: float) -> void:
	if _hud != null:
		_hud.visible = not props.is_music_suspended()
		if not _hud.visible:
			_receipt.hide()

func refresh_locale() -> void:
	props._spinner.prompt_text = GameLocale.pick("Раскрутить «Серебряную Шпору» — ставка 5¢",
		"Spin the Silver Spur — 5¢ Wager")
	props._chuck.prompt_text = GameLocale.pick("Бросить кости на %d — ставка 5¢",
		"Roll for %d — 5¢ Wager") % selected_number
	for index in _number_targets.size():
		_number_targets[index].prompt_text = GameLocale.pick("Поставить 5¢ на %d и бросить кости",
			"Bet 5¢ on %d & Roll Cage") % (index + 1)
	_big_six.text = GameLocale.pick("ЗАКРЫТО ДО СУББОТЫ", "CLOSED UNTIL SATURDAY")
	_hud.refresh(campaign.wallet_cents)
	# Rest on the edge of the printed cell, leaving the numeral visible.
	_coin.position = Vector3(_cell_x(selected_number), 0.010, 0.247)

func _cell_x(number: int) -> float:
	return 0.013 + (39.0 + 36.0 * (number - 1) - 128.0) / 256.0 * 0.78

func _buy_in() -> bool:
	if busy or props.is_music_suspended():
		return false
	if not campaign.adjust_wallet(-STAKE):
		props._thoughts.show_thought(GameLocale.pick("Нужен никель. В кармане не хватает монет.",
			"It takes a nickel. I'm short of coin."), 3.2)
		return false
	_set_busy(true)
	return true

func _set_busy(value: bool) -> void:
	busy = value
	props._spinner.is_actionable = not value
	props._chuck.is_actionable = not value
	for spot in _number_targets:
		spot.is_actionable = not value

func spin() -> void:
	if not _buy_in():
		return
	last_sector = rng.randi_range(0, 5)
	_pending = _finish_spin.bind(last_sector)
	props._last_tooth = -1
	var from: float = props._wheel.rotation.z
	var final := floorf(from / TAU) * TAU + TAU * (5.0 + last_sector / 6.0)
	var motion := create_tween().set_parallel(true)
	motion.tween_method(props._move_wheel, from, final, SPIN_TIME).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	motion.tween_property(props._lever, "rotation:x", -0.58, 0.14)
	motion.tween_property(props._lever, "rotation:x", 0.0, 0.28).set_delay(0.14)
	motion.chain().tween_callback(_settle.bind(true))

func roll(number := 0) -> void:
	if not _buy_in():
		return
	if number > 0:
		selected_number = number
		refresh_locale()
	last_dice = PackedInt32Array([rng.randi_range(1, 6), rng.randi_range(1, 6), rng.randi_range(1, 6)])
	_pending = _finish_roll.bind(selected_number, last_dice)
	var motion := create_tween().set_parallel(true)
	motion.tween_property(_cage, "rotation:x", TAU * 2.0, DICE_TIME).from(0.0) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for i in _dice.size():
		motion.tween_method(_tumble.bind(i), 0.0, 1.0, DICE_TIME)
	for i in 6:
		motion.tween_callback(_rattle_dice.bind(i)).set_delay(0.07 + 0.079 * i + 0.022 * i * i)
	motion.chain().tween_callback(_settle.bind(true))

func _rattle_dice(hit: int) -> void:
	if DisplayServer.get_name() == "headless" or props.is_music_suspended():
		return
	_rattle.pitch_scale = [1.32, 1.55, 1.17][hit % 3]
	_rattle.play()

func _tumble(t: float, index: int) -> void:
	var die := _dice[index]
	var rebound := absf(sin(t * PI * 4.0)) * (1.0 - t)
	var slot: Vector3 = DIE_SLOTS[index]
	die.position = slot - Vector3(slot.x, -0.65, slot.z) * (0.38 * rebound)
	var landing := Quaternion(FACES[last_dice[index] - 1], Vector3.UP)
	die.quaternion = Quaternion(Vector3(0.4, 0.8, 0.6).normalized(), TAU * (2 + index) * t) * landing

func _settle(present: bool) -> void:
	if not _pending.is_valid():
		return
	var payout := _pending
	_pending = Callable()
	payout.call(present and not props.is_music_suspended())
	if present:
		_set_busy(false)

func _exit_tree() -> void:
	# Leaving the room during a spin must neither erase nor reroll a paid outcome.
	_settle(false)

static func dice_return(guess: int, dice: PackedInt32Array) -> int:
	return DICE_RETURNS[dice.count(guess)]

func _finish_spin(present: bool, sector: int) -> void:
	var cash: int = SPUR_RETURNS[sector]
	if sector == 2:
		campaign.saloon_tokens += 1
	_pay(cash, present, props._wheel)
	if not present:
		return
	var result := GameLocale.pick("Сургуч: 10¢.", "Sealing red: 10¢.") if sector == 0 else \
		GameLocale.pick("Серебро: 20¢.", "Silver: 20¢.") if sector == 4 else \
		GameLocale.pick("Охра: один барный жетон.", "Ochre: one bar token.") if sector == 2 else \
		GameLocale.pick("Язычок встал на пустом делении. Выигрыш 0¢.", "The pawl lands on a blank. No return.")
	props._thoughts.show_thought(result, 3.8)

func _finish_roll(present: bool, guess: int, dice: PackedInt32Array) -> void:
	var cash := dice_return(guess, dice)
	_pay(cash, present, _cage)
	if present:
		_receipt.text = GameLocale.pick("Кости: %d · %d · %d. Ставка на %d — выплата %d¢.",
			"Dice: %d · %d · %d. Bet on %d — return %d¢.") % [dice[0], dice[1], dice[2], guess, cash]
		_receipt.show()
		_receipt_timer.start(4.2)

func _pay(cash: int, present: bool, source: Node3D) -> void:
	if cash > 0:
		campaign.adjust_wallet(cash)
		if present and DisplayServer.get_name() != "headless":
			_coffer.global_position = source.global_position
			_coffer.play()

func _build_dice() -> void:
	var bone: Material = props._surface("worn_enamel", Color("f3e7cf"), 0.68)
	var ink: Material = props._metal(Color("48352a"))
	var layouts := [[4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]
	for i in DIE_SLOTS.size():
		var die: Node3D = props._node(_cage, "Die%d" % (i + 1), DIE_SLOTS[i])
		props._box(die, "Bone cube", Vector3.ZERO, Vector3.ONE * 0.049, bone)
		var pips: Array[Transform3D] = []
		for f in FACES.size():
			var face := Basis(Quaternion(Vector3.UP, FACES[f]))
			for dot: int in layouts[f]:
				var point := Vector3((dot % 3 - 1) * 0.013, 0.0249, (floori(dot / 3.0) - 1) * 0.013)
				pips.append(Transform3D(face, face * point))
		props._batch(die, "Recessed pips", props._cylinder(0.0031, 0.0011, 8), ink, pips)
		die.quaternion = Quaternion(FACES[i + 1], Vector3.UP)
		_dice.append(die)
