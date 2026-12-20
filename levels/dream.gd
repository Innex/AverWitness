extends Level
## Prologue part 3 — the dream (foreshadowing). Wake on a shore under a red
## sky, the arm rots and brushing it only spreads it, the main island burns.

signal _swiped

const ISLAND := Vector3(0, 0, -260)

var _await_swipes := false


func _ready() -> void:
	var env_refs := Build.environment(self, {
		"sky_top": Color(0.12, 0.02, 0.04), "sky_horizon": Color(0.55, 0.12, 0.08),
		"ground_bottom": Color(0.02, 0.0, 0.02), "sun_color": Color(1.0, 0.35, 0.25),
		"sun_energy": 0.35, "sun_rot": Vector3(-12, 180, 0), "fog_color": Color(0.3, 0.12, 0.3),
		"fog_density": 0.012, "fog_sky_affect": 0.15, "ambient": 0.45,
	})
	Build.hdri_sky(env_refs, "industrial_sunset_puresky", 0.55, 180.0)
	var w := Build.water(self, -0.5)
	var sm := w.material_override as ShaderMaterial
	sm.set_shader_parameter("deep", Color(0.01, 0.0, 0.01))
	sm.set_shader_parameter("light", Color(0.12, 0.03, 0.05))
	# Shore.
	var sand := Build.tex_mat("coast_sand_rocks_02", 0.35, Color(0.55, 0.42, 0.42))
	Build.skin(Build.box(self, Vector3(60, 2, 40), Vector3(0, -1, 10), Color(0.3, 0.26, 0.24)), sand)
	Build.skin(Build.box(self, Vector3(60, 2, 10), Vector3(0, -1.3, -12), Color(0.24, 0.2, 0.2), true, Vector3(-6, 0, 0)), sand)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i in 14:
		var pos := Vector3(rng.randf_range(-20, 20), 0.0, rng.randf_range(2, 25))
		if pos.distance_to(Vector3(0, 0, 4)) < 4.0:
			continue
		Build.model(self, "boulder_01", pos, Vector3(0, rng.randf_range(0, 360), 0), rng.randf_range(0.7, 2.0), "box")
	# Driftwood and a dead tree on the dream shore.
	Build.model(self, "dead_tree_trunk", Vector3(-3.5, 0.0, 7.0), Vector3(0, 35, 0), 1.6)
	Build.model(self, "dead_tree_trunk", Vector3(4.0, 0.0, 9.5), Vector3(0, -70, 0), 1.2)
	_build_burning_island()
	spawn_player(Vector3(0, 0, 4), 0)
	_sequence()


func _build_burning_island() -> void:
	Build.cylinder(self, 140, 120, ISLAND + Vector3(0, 55, 0), Color(0.06, 0.03, 0.03), false, 12.0, Vector3.ZERO, 12)
	Build.cylinder(self, 200, 8, ISLAND + Vector3(0, -2, 0), Color(0.08, 0.04, 0.04), false)
	var spots := [
		Vector3(-60, 20, 70), Vector3(40, 30, 60), Vector3(0, 70, 30), Vector3(-25, 50, 55),
		Vector3(75, 12, 90), Vector3(-95, 8, 95), Vector3(15, 100, 10),
	]
	for s in spots:
		var p: Vector3 = ISLAND + s
		Build.fire(self, p, 14.0, false)
		Build.smoke(self, p + Vector3(0, 12, 0), 10.0)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.45, 0.15)
		l.light_energy = 6.0
		l.omni_range = 90.0
		l.position = p + Vector3(0, 10, 0)
		add_child(l)


func _process(_delta: float) -> void:
	if _await_swipes and Input.is_action_just_pressed("attack_light"):
		_swiped.emit()


func _sequence() -> void:
	Game.lock()
	Game.cutscene = true
	# Lying on the sand.
	player.visual.rotation.x = deg_to_rad(-90)
	player.visual.position.y = 0.3
	var cam := cutscene_camera(player.global_position + Vector3(1.5, 4.5, 2.0), player.global_position + Vector3(0, 0.3, -0.8))
	await wait(1.2)
	await Game.hud.whisper("...where...?", 2.0)

	# Stand up.
	var t := create_tween().set_parallel(true)
	t.tween_property(player.visual, "rotation:x", 0.0, 1.4).set_trans(Tween.TRANS_SINE)
	t.tween_property(player.visual, "position:y", 0.0, 1.4)
	move_camera(cam, player.global_position + Vector3(-1.6, 1.7, -1.4), player.global_position + Vector3(-0.38, 1.0, 0), 1.6)
	await wait(1.8)

	# The arm.
	player.left_arm.rotation = Vector3(deg_to_rad(-60), 0, deg_to_rad(-20))
	player.set_rot(0.25)
	await Game.hud.whisper("My arm... what is this?", 2.0)
	Game.hud.hint("[b]Left Click[/b]  Brush it away", 0)
	_await_swipes = true
	var rot := 0.25
	for i in 3:
		await _swiped
		player.swipe_arm()
		rot += 0.25
		player.set_rot(rot)
		shake_camera(cam, 0.15, 0.3)
	_await_swipes = false
	Game.hud.clear_hint()
	await Game.hud.whisper("It won't come off. It's spreading—", 2.0)

	# Look up: the island burns.
	player.left_arm.rotation = Vector3.ZERO
	await move_camera(cam, player.global_position + Vector3(0.6, 1.8, 2.5), ISLAND + Vector3(0, 60, 0), 3.0)
	shake_camera(cam, 0.6, 1.2)
	await Game.hud.whisper("The island... it's burning.", 3.0, Color(1.0, 0.7, 0.5))
	await wait(1.0)

	Game.hud.flash(Color.WHITE, 0.2)
	await Game.hud.fade_to(1.0, 0.8, Color.WHITE)
	Game.cutscene = false
	Game.unlock()
	Game.goto("tutorial_island", Color.WHITE, 0.6)
