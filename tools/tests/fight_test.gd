extends Node
func _ready() -> void: _go()
func _wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _tap(a: String) -> void:
	Input.action_press(a); await _wait(0.05); Input.action_release(a); await _wait(0.05)
func _go() -> void:
	while Game.player == null or not Game.can_act(): await _wait(0.2)
	print("intro done at hp=", Game.player.hp)
	var p: Player = Game.player
	Game.give("sword")
	var enemies := get_tree().get_nodes_in_group("enemies")
	print("enemies=", enemies.size())
	p.global_position = Vector3(20, 0.2, -8)
	var seq := ["attack_light","attack_light","attack_heavy","roll","attack_light","attack_heavy"]
	var i := 0
	var t := 0.0
	while t < 40.0 and get_tree().get_nodes_in_group("enemies").filter(func(e): return e.state != "dead").size() > 0:
		var alive = get_tree().get_nodes_in_group("enemies").filter(func(e): return e.state != "dead")
		var tgt: Node3D = alive[0]
		var d: Vector3 = tgt.global_position - p.global_position; d.y = 0
		p.visual.rotation.y = atan2(-d.x, -d.z)
		if d.length() > 1.8:
			p.global_position += d.normalized() * (d.length() - 1.5)
		await _tap(seq[i % seq.size()]); i += 1
		await _wait(0.45); t += 0.55
		if p.hp < 40: await _tap("use_item")
	await _wait(3.0)
	print("kills=", Game.stats.kills, " essence=", Game.essence, " potions=", Game.potions, " hp=", p.hp, " deaths=", Game.stats.deaths, " t=", t)
