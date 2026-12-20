extends Node
func _ready() -> void: _go()
func _wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _tap(a: String) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = true; Input.parse_input_event(e)
	await _wait(0.07)
	var r := InputEventAction.new(); r.action = a; r.pressed = false; Input.parse_input_event(r)
	await _wait(0.1)
func _go() -> void:
	await _wait(1.5)
	var lvl = get_tree().current_scene
	var p: Player = Game.player
	# Walk-blocking check: try boarding before talking.
	p.global_position = Vector3(6, 0.1, -10); await _wait(1.0)
	print("boarded early? scene=", get_tree().current_scene.name)
	p.global_position = Vector3(0.6, 0.1, -7.5); await _wait(0.4)
	print("focus=", p._focus.prompt if p._focus else "none")
	await _tap("interact"); await _wait(0.3)
	while Game.hud.in_dialogue: await _tap("interact")
	print("talked=", lvl._talked_captain, " obj=", Game.hud.objective_label.text)
	await _wait(0.5)
	# Walk through the gangplank gap for real.
	p.global_position = Vector3(0.8, 0.1, -9.5); await _wait(0.3)
	Input.action_press("move_right"); p.set_facing(0)
	await _wait(1.2)
	Input.action_release("move_right")
	print("player at ", p.global_position)
