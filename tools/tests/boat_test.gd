extends Node
func _ready() -> void:
	_go()
func _press(a: String) -> void:
	Input.action_press(a); await get_tree().process_frame; await get_tree().process_frame; Input.action_release(a)
func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
func _skip_dialogue() -> void:
	while Game.hud.in_dialogue:
		var e := InputEventAction.new(); e.action = "interact"; e.pressed = true
		Input.parse_input_event(e)
		await _wait(0.07)
		var r := InputEventAction.new(); r.action = "interact"; r.pressed = false
		Input.parse_input_event(r)
		await _wait(0.08)
	await _wait(0.4)
func _go() -> void:
	await _wait(1.5)
	var lvl = get_tree().current_scene
	var p: Player = Game.player
	print("step ", lvl._step)
	p.global_position = lvl.bosun.global_position + Vector3(0, 0, 1.2)
	await _wait(0.3)
	await _press("interact"); await _wait(0.3)
	await _skip_dialogue()
	print("step ", lvl._step, " obj=", Game.hud.objective_label.text)
	p.global_position = Vector3(-1.5, 0, -3.0)
	await _wait(0.4)
	await _press("interact"); await _wait(0.3); await _skip_dialogue()
	print("sword=", Game.has_sword, " step ", lvl._step)
	p.global_position = Vector3(0, 0, -7.0); p.visual.rotation.y = 0
	await _wait(0.4)
	for a in ["attack_light","attack_light","attack_light","attack_light","attack_light","attack_heavy","attack_heavy","roll"]:
		p.global_position = Vector3(0, 0, -7.0); p.visual.rotation.y = 0
		await _press(a); await _wait(0.8)
	print("hits=", lvl._hits, " obj=", Game.hud.objective_label.text)
	await _wait(1.0); await _skip_dialogue()
	print("step ", lvl._step)
	p.global_position = Vector3(-2.2, 0, 1.6)
	await _wait(0.4); await _press("interact"); await _wait(0.3)
	print("potions=", Game.potions, " step ", lvl._step)
	await _press("use_item"); await _wait(1.5); await _skip_dialogue()
	print("hp=", p.hp, " step ", lvl._step)
