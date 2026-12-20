extends Level
## Prologue part 2 — on deck. Pick up a sword, learn light/heavy/roll and
## diminishing returns on a straw sack, pick up and drink a potion. Then the storm.

var bosun: NPC
var dummy: TrainingDummy
var env_refs: Dictionary
var water: MeshInstance3D
var _step := "talk"
var _hits := 0
var _used_light := false
var _used_heavy := false
var _rolled := false
var _fatigue_explained := false


func _ready() -> void:
	env_refs = Build.environment(self, {
		"sky_top": Color(0.42, 0.5, 0.6), "sky_horizon": Color(0.72, 0.74, 0.76),
		"sun_energy": 0.8, "sun_rot": Vector3(-35, -30, 0), "fog_color": Color(0.65, 0.7, 0.75),
		"fog_density": 0.006, "ambient": 0.7,
	})
	Build.hdri_sky(env_refs, "kloppenheim_07_puresky", 0.9, 40.0)
	(env_refs["env"] as Environment).fog_sky_affect = 0.15
	water = Build.water(self, -1.0, 1600.0, Vector2(0, 2.5))
	_build_ship()
	_build_people()
	spawn_player(Vector3(0, 0, 0.5), 0)
	player.hp = 65.0  # half-starved
	player.cam_roll_amp = 0.015
	player.action_performed.connect(_on_action)
	player.fatigued.connect(_on_fatigued)
	Game.set_objective("Talk to the bosun")
	bosun.talked.connect(_on_bosun_talked)


func _build_ship() -> void:
	var deck := Build.tex_mat("wooden_planks", 0.6)
	var hull := Build.tex_mat("dark_wooden_planks", 0.5)
	var dark := Build.tex_mat("dark_wooden_planks", 0.8, Color(0.75, 0.7, 0.65))
	var sail := Build.tex_mat("hessian_230", 0.35, Color(0.82, 0.78, 0.7))
	var crate := Build.tex_mat("wooden_planks", 1.2, Color(0.85, 0.78, 0.7))
	# Deck x -3..3, z -11..11, top at y=0.
	Build.skin(Build.box(self, Vector3(6, 0.4, 22), Vector3(0, -0.2, 0), Color.WHITE), deck)
	Build.skin(Build.box(self, Vector3(6.2, 3, 22), Vector3(0, -1.9, 0), Color.WHITE, false), hull)
	Build.skin(Build.box(self, Vector3(4.3, 3, 4.3), Vector3(0, -1.9, -11.2), Color.WHITE, false, Vector3(0, 45, 0)), hull)
	Build.skin(Build.box(self, Vector3(4.3, 0.4, 4.3), Vector3(0, -0.2, -11.2), Color.WHITE, true, Vector3(0, 45, 0)), deck)
	# Rails, plus taller invisible walls so nobody goes overboard.
	for x in [-3.05, 3.05]:
		Build.skin(Build.box(self, Vector3(0.15, 1.0, 22), Vector3(x, 0.5, 0), Color.WHITE), hull)
		Build.skin(Build.box(self, Vector3(0.25, 0.1, 22.1), Vector3(x, 1.02, 0), Color.WHITE, false), dark)
		Build.wall(self, Vector3(0.2, 4, 22), Vector3(x, 2, 0))
	Build.skin(Build.box(self, Vector3(6, 1.0, 0.15), Vector3(0, 0.5, 11), Color.WHITE), hull)
	for s in [-1.0, 1.0]:
		Build.skin(Build.box(self, Vector3(0.15, 1.0, 4.4), Vector3(s * 1.6, 0.5, -12.6), Color.WHITE, true, Vector3(0, s * 45, 0)), hull)
		Build.wall(self, Vector3(0.2, 4, 4.6), Vector3(s * 1.6, 2, -12.6), Vector3(0, s * 45, 0))
	# Masts and sails.
	for z in [-5.0, 3.0]:
		Build.skin(Build.cylinder(self, 0.22, 12, Vector3(0, 6, z), Color.WHITE), dark)
		Build.skin(Build.box(self, Vector3(5.5, 4.5, 0.08), Vector3(0, 6.5, z - 0.3), Color.WHITE, false), sail)
		Build.skin(Build.box(self, Vector3(6, 0.15, 0.15), Vector3(0, 8.8, z - 0.2), Color.WHITE, false), dark)
	# Stern cabin.
	Build.skin(Build.box(self, Vector3(5, 2.4, 3.5), Vector3(0, 1.2, 9), Color.WHITE), hull)
	Build.skin(Build.box(self, Vector3(5.3, 0.15, 3.8), Vector3(0, 2.47, 9), Color.WHITE, false), dark)
	Build.skin(Build.box(self, Vector3(1, 1.8, 0.05), Vector3(0, 0.9, 7.22), Color.WHITE, false), dark)
	# Lantern by the cabin door.
	Build.model(self, "wooden_lantern_01", Vector3(1.1, 1.7, 7.1))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.68, 0.35)
	lamp.light_energy = 1.6
	lamp.omni_range = 6.0
	lamp.position = Vector3(1.1, 1.95, 6.9)
	add_child(lamp)
	# Cargo (colliders unchanged; textured boxes).
	for p in [Vector3(2.2, 0.45, -1.0), Vector3(2.2, 0.45, 0.0), Vector3(-2.2, 0.45, 5.0), Vector3(2.2, 1.35, -0.5)]:
		Build.skin(Build.box(self, Vector3(0.9, 0.9, 0.9), p, Color.WHITE), crate)
	Build.skin(Build.cylinder(self, 0.4, 1.0, Vector3(-2.2, 0.5, 0.5), Color.WHITE), Build.tex_mat("dark_wooden_planks", 1.5, Color(0.9, 0.75, 0.6)))
	# Sword crate by the fore mast: invisible greybox collider + real crate model.
	Build.wall(self, Vector3(1.2, 0.7, 0.8), Vector3(-1.5, 0.35, -4.2))
	Build.model(self, "wooden_crate_02", Vector3(-1.5, 0.0, -4.2), Vector3(0, 90, 0), 1.3)
	# Dressing.
	Build.model(self, "wooden_crate_01", Vector3(2.3, 0.0, 5.5), Vector3(0, 12, 0), 1.0, "box")
	Build.model(self, "wooden_crate_01", Vector3(2.3, 0.35, 5.5), Vector3(0, -8, 0), 1.0, "box")
	Build.model(self, "wooden_bucket_01", Vector3(0.6, 0.0, 2.3), Vector3.ZERO, 1.0, "box")
	Build.model(self, "wooden_barrels_01", Vector3(0, 0.0, -11.3), Vector3(0, 0, 0), 0.7, "box")
	Build.model(self, "cannon_01", Vector3(2.35, 0.0, 4.0), Vector3(0, 90, 0), 1.0, "box")
	Build.model(self, "cannon_01", Vector3(-2.35, 0.0, -1.6), Vector3(0, -90, 0), 1.0, "box")
	dummy = TrainingDummy.new()
	dummy.position = Vector3(0, 0, -8.5)
	add_child(dummy)
	dummy.hit.connect(_on_dummy_hit)


func _build_people() -> void:
	bosun = NPC.create(self, "Bosun Tarrow", Vector3(0.9, 0, -3.2), 150, Color(0.35, 0.3, 0.2), Color(0.3, 0.15, 0.1))
	bosun.lines = [
		"Oi! You're the stray Maren picked up? Gods, you're skin and bone.",
		"If we're going ashore you'll want steel. There's a blade in the crate by the fore mast. Take it.",
	]
	NPC.create(self, "Deckhand", Vector3(-2.0, 0, 7.0), 30, Color(0.3, 0.32, 0.36)).lines = [
		"Don't mind the bosun. He shouts at the sea too.",
		"They say the Prince himself sailed out past the Isle a while back. Came home in a hurry, sick as a dog.",
	]


func _on_bosun_talked() -> void:
	match _step:
		"talk":
			_step = "sword"
			bosun.lines = ["The crate by the fore mast. Go on."]
			Game.set_objective("Take the sword from the crate")
			Game.hud.hint("Press [b]E[/b] to interact: talk, pick up, use", 6.0)
			var sword := Pickup.new()
			sword.item = "sword"
			sword.label = "Rusted Sword"
			sword.position = Vector3(-1.5, 1.0, -4.2)
			add_child(sword)
			sword.picked_up.connect(_on_sword)


func _on_sword(_item: String) -> void:
	_step = "train"
	bosun.lines = ["Hit the sack! Mix it up: light, heavy, roll."]
	await bosun.say(["Good. Now show me you know which end goes in the other fella. Hit the sack."])
	_update_training_objective()
	Game.hud.hint("[b]Left Click[/b]  Light attack      [b]Right Click[/b]  Heavy attack      [b]Space[/b]  Roll", 0)


func _on_action(action: String) -> void:
	if _step != "train":
		if _step == "drink" and action == "use_item":
			_after_drink()
		return
	match action:
		"roll":
			_rolled = true
	_update_training_objective()
	_check_training()


func _on_dummy_hit(_dmg: float, heavy: bool) -> void:
	if _step != "train":
		return
	_hits += 1
	if heavy:
		_used_heavy = true
	else:
		_used_light = true
	_update_training_objective()
	_check_training()


func _on_fatigued(_m: float) -> void:
	if _fatigue_explained or _step != "train":
		return
	_fatigue_explained = true
	Game.hud.hint("Repeating the same move makes it [b]weaker and slower[/b]. Watch the numbers. Vary light, heavy and rolls to keep full strength.", 0)
	await wait(0.6)
	bosun.face(player.global_position)
	Game.hud.toast("Bosun: \"See that? Same swing over and over and your arm goes dead!\"")


func _update_training_objective() -> void:
	var ck := func(b: bool) -> String: return "✓" if b else "·"
	Game.set_objective("Train on the sack   hits %d/6   light %s   heavy %s   roll %s" % [
		mini(_hits, 6), ck.call(_used_light), ck.call(_used_heavy), ck.call(_rolled)])


func _check_training() -> void:
	if _hits >= 6 and _used_light and _used_heavy and _rolled:
		_step = "potion"
		Game.hud.clear_hint()
		await wait(0.8)
		var lines := ["Ha! Not bad for a scarecrow."]
		if not _fatigue_explained:
			lines.append("One thing: swing the same way over and over and you'll tire. Arm goes dead. Mix it up and you'll keep your strength.")
		lines.append("But you're half-starved. There's a tonic on the barrel. Take it and drink it, before you faint on my deck.")
		await bosun.say(lines)
		bosun.lines = ["Drink the tonic. Then rest. We make landfall by morning."]
		Game.set_objective("Take the tonic from the barrel")
		var potion := Pickup.new()
		potion.item = "potion"
		potion.label = "Healing Potion"
		potion.position = Vector3(-2.2, 1.3, 0.5)
		add_child(potion)
		potion.picked_up.connect(func(_i: String) -> void:
			_step = "drink"
			Game.set_objective("Drink the potion")
			Game.hud.hint("Press [b]Q[/b] to drink a Healing Potion", 0))


func _after_drink() -> void:
	_step = "storm"
	Game.hud.clear_hint()
	Game.set_objective("")
	await wait(1.0)
	await bosun.say(["Better. Get some rest. Next thing you see will be the Isle."])
	await wait(2.0)
	_storm()


func _storm() -> void:
	var env: Environment = env_refs["env"]
	var sun: DirectionalLight3D = env_refs["sun"]
	var t := create_tween().set_parallel(true)
	if env_refs.has("pano"):
		t.tween_property(env_refs["pano"], "energy_multiplier", 0.12, 5.0)
	t.tween_property(env, "fog_sky_affect", 0.7, 5.0)
	t.tween_property(env, "ambient_light_energy", 0.35, 5.0)
	t.tween_property(sun, "light_energy", 0.15, 5.0)
	t.tween_property(env, "fog_density", 0.03, 5.0)
	t.tween_property(env, "fog_light_color", Color(0.15, 0.17, 0.2), 5.0)
	t.tween_property(player, "cam_roll_amp", 0.09, 6.0)
	(water.material_override as ShaderMaterial).set_shader_parameter("choppiness", 3.0)
	var rain := Build.rain(player.cam_yaw)
	rain.emitting = true
	Game.set_objective("Hold on")
	await wait(2.5)
	_lightning()
	bosun.lines = ["HOLD ON!"]
	await Game.hud.whisper("Bosun: \"Storm! Hold on to something!\"", 2.0, Color(1, 0.85, 0.6))
	for i in 3:
		await wait(randf_range(1.2, 2.0))
		_lightning()
		player.shake(0.5)
	await wait(1.5)
	# The wave.
	Game.lock()
	Game.hud.flash(Color.WHITE, 0.1)
	player.shake(1.0)
	await Game.hud.fade_to(1.0, 0.25, Color.WHITE)
	await Game.hud.fade_to(1.0, 0.6, Color.BLACK)
	Game.unlock()
	Game.goto("dream", Color.BLACK, 0.1)


func _lightning() -> void:
	Game.hud.flash(Color(0.9, 0.95, 1.0, 0.8), 0.4)
	var sun: DirectionalLight3D = env_refs["sun"]
	var e := sun.light_energy
	sun.light_energy = 3.0
	var t := create_tween()
	t.tween_property(sun, "light_energy", e, 0.4)
