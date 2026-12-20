extends Node
## Global game state, input setup, scene transitions and pause.

signal state_changed

const HUD := preload("res://ui/hud.gd")

const SCENES := {
	"title": "res://levels/title.tscn",
	"dock": "res://levels/dock.tscn",
	"boat": "res://levels/boat.tscn",
	"dream": "res://levels/dream.tscn",
	"tutorial_island": "res://levels/tutorial_island.tscn",
}

const ESSENCE_PER_POTION := 3

var hud: CanvasLayer
var player: Player

var checkpoint := Vector3.ZERO
var checkpoint_yaw := 0.0
## World position the Relic points toward, or null when it has nothing to say.
var objective_pos: Variant = null

var has_sword := false
var has_relic := false
var potions := 0
var max_potions := 3
var essence := 0
var _essence_toward_potion := 0
var stats := {"kills": 0, "deaths": 0}

var cutscene := false
var _lock := 0
var _grace := 0.0  # seconds of input grace left after an unlock
var _transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_inputs()
	hud = HUD.new()
	add_child(hud)
	if not OS.get_cmdline_user_args().is_empty():
		add_child(load("res://tools/debug_cli.gd").new())


func new_game() -> void:
	has_sword = false
	has_relic = false
	potions = 0
	essence = 0
	_essence_toward_potion = 0
	stats = {"kills": 0, "deaths": 0}
	objective_pos = null
	_lock = 0
	cutscene = false


# --- Input locking (dialogue, cutscenes) -----------------------------------

func lock() -> void:
	_lock += 1


func unlock() -> void:
	_lock = maxi(0, _lock - 1)
	_grace = 0.25


## True when the player may move and act. A short grace period after unlocking
## stops the key that closed a dialogue from also triggering an action.
func can_act() -> bool:
	return _lock == 0 and _grace <= 0.0 and not get_tree().paused


func _process(delta: float) -> void:
	if not get_tree().paused:
		_grace = maxf(0.0, _grace - delta)


# --- Inventory -------------------------------------------------------------

func give(item: String) -> void:
	match item:
		"sword":
			has_sword = true
			if player:
				player.show_sword(true)
		"potion":
			potions = mini(potions + 1, max_potions)
		"relic":
			has_relic = true
	state_changed.emit()


func add_essence(n: int) -> void:
	essence += n
	if potions < max_potions:
		_essence_toward_potion += n
		if _essence_toward_potion >= ESSENCE_PER_POTION:
			_essence_toward_potion = 0
			potions += 1
			hud.toast("Essence restored a Healing Potion")
	state_changed.emit()


func essence_progress() -> float:
	if potions >= max_potions:
		return 1.0
	return float(_essence_toward_potion) / ESSENCE_PER_POTION


func set_objective(text: String, pos: Variant = null) -> void:
	objective_pos = pos
	hud.set_objective(text)


func set_checkpoint(pos: Vector3, yaw := 0.0) -> void:
	checkpoint = pos
	checkpoint_yaw = yaw


# --- Scenes ----------------------------------------------------------------

func goto(scene: String, color := Color.BLACK, fade := 0.8) -> void:
	if _transitioning:
		return
	_transitioning = true
	lock()
	await hud.fade_to(1.0, fade, color)
	hud.reset_transient()
	player = null
	objective_pos = null
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENES.get(scene, scene))
	await get_tree().process_frame
	await get_tree().process_frame
	_transitioning = false
	unlock()
	hud.fade_to(0.0, fade, color)


# --- Pause & mouse ---------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and player != null:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and player != null \
			and not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	hud.show_pause(p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED


# --- Input map -------------------------------------------------------------
# Actions are registered in code so the project works out of the box. Any
# action already defined in Project Settings > Input Map is left untouched.

var _existing: Array[StringName] = []


func _setup_inputs() -> void:
	_existing = InputMap.get_actions()
	_keys("move_forward", [KEY_W])
	_keys("move_back", [KEY_S])
	_keys("move_left", [KEY_A])
	_keys("move_right", [KEY_D])
	_keys("run", [KEY_SHIFT])
	_keys("interact", [KEY_E, KEY_F])
	_keys("roll", [KEY_SPACE])
	_keys("use_item", [KEY_Q])
	_keys("relic", [KEY_R])
	_keys("pause", [KEY_ESCAPE])
	_keys("attack_light", [KEY_J])
	_keys("attack_heavy", [KEY_K])
	_keys("cam_left", [KEY_LEFT])
	_keys("cam_right", [KEY_RIGHT])
	_keys("cam_up", [KEY_UP])
	_keys("cam_down", [KEY_DOWN])
	_mouse("attack_light", MOUSE_BUTTON_LEFT)
	_mouse("attack_heavy", MOUSE_BUTTON_RIGHT)
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_axis("cam_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("cam_right", JOY_AXIS_RIGHT_X, 1.0)
	_axis("cam_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis("cam_down", JOY_AXIS_RIGHT_Y, 1.0)
	_button("interact", JOY_BUTTON_A)
	_button("roll", JOY_BUTTON_B)
	_button("attack_light", JOY_BUTTON_X)
	_button("attack_heavy", JOY_BUTTON_Y)
	_button("use_item", JOY_BUTTON_DPAD_UP)
	_button("relic", JOY_BUTTON_LEFT_SHOULDER)
	_button("run", JOY_BUTTON_LEFT_STICK)
	_button("pause", JOY_BUTTON_START)


func _ensure(action: String) -> bool:
	if action in _existing:
		return false
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	return true


func _keys(action: String, keys: Array) -> void:
	if not _ensure(action):
		return
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


func _mouse(action: String, button: MouseButton) -> void:
	if not _ensure(action):
		return
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)


func _axis(action: String, axis: JoyAxis, value: float) -> void:
	if not _ensure(action):
		return
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	InputMap.action_add_event(action, e)


func _button(action: String, button: JoyButton) -> void:
	if not _ensure(action):
		return
	var e := InputEventJoypadButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)
