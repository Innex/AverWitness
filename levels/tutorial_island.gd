extends Level
## Prologue part 4 — Tutorial Island ("The Nameless Isle"). Wake on the
## beach, find the Prince's abandoned camp, follow the strange light to the
## native shrine, take the Relic and witness its echo, fight the infected
## crew, and row for the main island.

const BEACH := Vector3(0, 0, 52)
const CAMP := Vector3(0, 0, 15)
const SHRINE := Vector3(-25, 0, -20)
const RUINS := Vector3(20, 0, -15)
const COVE := Vector3(58, 0, -29)
const MAIN_ISLAND := Vector3(60, 0, -420)
const ISLAND_RADIUS := 70.0

## Path polyline (beach → camp → shrine, camp → ruins → cove).
const PATHS := [
	[Vector3(0, 0, 50), Vector3(0, 0, 15)],
	[Vector3(0, 0, 15), Vector3(-25, 0, -20)],
	[Vector3(0, 0, 15), Vector3(20, 0, -15)],
	[Vector3(20, 0, -15), Vector3(60, 0, -29)],
]

var pillar: Node3D
var _enemies_alive := 0
var _essence_hint_shown := false


func _ready() -> void:
	Build.environment(self, {
		"sky_top": Color(0.38, 0.55, 0.78), "sky_horizon": Color(0.9, 0.82, 0.72),
		"sun_color": Color(1.0, 0.9, 0.75), "sun_energy": 1.1, "sun_rot": Vector3(-25, -120, 0),
		"fog_color": Color(0.78, 0.8, 0.82), "fog_density": 0.003, "ambient": 0.8,
	})
	Build.water(self, -0.4)
	_build_island()
	_build_main_island()
	_build_paths()
	_build_vegetation()
	_build_beach()
	_build_camp()
	_build_shrine()
	_build_ruins()
	_build_cove()
	spawn_player(BEACH, 0)
	_wake_up()


# --- Geometry --------------------------------------------------------------

func _build_island() -> void:
	Build.cylinder(self, ISLAND_RADIUS, 2.0, Vector3(0, -1, 0), Color(0.82, 0.74, 0.55), true, -1.0, Vector3.ZERO, 48)
	Build.cylinder(self, 52.0, 0.04, Vector3(0, 0.02, -4), Color(0.3, 0.42, 0.2), false, -1.0, Vector3.ZERO, 48)


func _build_main_island() -> void:
	var rock := Color(0.32, 0.36, 0.38)
	Build.cylinder(self, 160.0, 120.0, MAIN_ISLAND + Vector3(0, 58, 0), rock, false, 30.0, Vector3.ZERO, 24)
	Build.cylinder(self, 110.0, 70.0, MAIN_ISLAND + Vector3(-140, 34, 40), rock.lightened(0.05), false, 25.0, Vector3.ZERO, 20)
	Build.cylinder(self, 90.0, 55.0, MAIN_ISLAND + Vector3(150, 26, 30), rock.darkened(0.05), false, 20.0, Vector3.ZERO, 20)
	Build.cylinder(self, 260.0, 6.0, MAIN_ISLAND + Vector3(0, 1, 30), Color(0.3, 0.38, 0.25), false, 240.0, Vector3.ZERO, 32)


func _build_paths() -> void:
	for seg in PATHS:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var d := b - a
		var mid := (a + b) * 0.5
		var yaw := rad_to_deg(atan2(d.x, d.z))
		Build.box(self, Vector3(3.0, 0.03, d.length() + 2.0), mid + Vector3(0, 0.05, 0), Color(0.45, 0.36, 0.25), false, Vector3(0, yaw, 0))


func _dist_to_paths(p: Vector3) -> float:
	var best := INF
	for seg in PATHS:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var t := clampf(ap.dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, (ap - ab * t).length())
	return best


func _clear_spot(p: Vector3) -> bool:
	if _dist_to_paths(p) < 4.5:
		return false
	for c in [CAMP, SHRINE, RUINS]:
		if Vector2(p.x - c.x, p.z - c.z).length() < 11.0:
			return false
	if Vector2(p.x - COVE.x, p.z - COVE.z).length() < 9.0:
		return false
	if p.z > 38.0:  # open beach
		return false
	return true


func _build_vegetation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var placed := 0
	var tries := 0
	while placed < 90 and tries < 2000:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 50.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r - 4.0)
		if not _clear_spot(p):
			continue
		Build.tree(self, p, rng.randf_range(0.8, 1.35), rng)
		placed += 1
	for i in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(10.0, 62.0)
		var p := Vector3(cos(a) * r, 0.1, sin(a) * r)
		if _dist_to_paths(p) < 3.0:
			continue
		Build.rock(self, p, rng.randf_range(0.6, 1.6), rng)


func _build_beach() -> void:
	# Wreckage from the ship, washed up around the player.
	var wood := Color(0.42, 0.3, 0.2)
	Build.box(self, Vector3(0.3, 0.2, 3.2), Vector3(-3, 0.1, 55), wood, true, Vector3(0, 30, 0))
	Build.box(self, Vector3(0.3, 0.2, 2.4), Vector3(3.5, 0.1, 50), wood, true, Vector3(0, -50, 0))
	Build.box(self, Vector3(0.9, 0.9, 0.9), Vector3(5, 0.4, 56), Color(0.45, 0.33, 0.2), true, Vector3(10, 25, 5))
	Build.box(self, Vector3(4.0, 0.3, 1.2), Vector3(-7, 0.15, 49), Color(0.3, 0.2, 0.13), true, Vector3(0, 70, 8))
	Build.cylinder(self, 0.18, 6.0, Vector3(8, 0.2, 53), Color(0.35, 0.25, 0.15), true, -1.0, Vector3(0, 20, 88))
	Build.box(self, Vector3(3, 0.05, 2.5), Vector3(9.5, 0.1, 54.5), Color(0.8, 0.76, 0.66), false, Vector3(0, 15, 0))
	Build.cylinder(self, 0.4, 1.0, Vector3(-4.5, 0.4, 58), Color(0.4, 0.28, 0.16), true, -1.0, Vector3(90, 0, 30))


func _build_camp() -> void:
	var canvas := Color(0.78, 0.72, 0.58)
	for t in [[Vector3(-5, 0, 12), 20.0], [Vector3(5, 0, 11), -25.0], [Vector3(-3, 0, 20), 160.0]]:
		var p: Vector3 = t[0]
		var yaw: float = t[1]
		Build.box(self, Vector3(3.0, 0.1, 3.2), p + Vector3(-0.85, 1.0, 0), canvas, true, Vector3(0, yaw, 55))
		Build.box(self, Vector3(3.0, 0.1, 3.2), p + Vector3(0.85, 1.0, 0), canvas.darkened(0.1), true, Vector3(0, yaw, -55))
	# Royal crates: dark wood with gold bands.
	for p in [Vector3(4, 0.45, 17), Vector3(5.1, 0.45, 17.4), Vector3(4.5, 1.35, 17.2), Vector3(-6, 0.45, 16)]:
		Build.box(self, Vector3(0.9, 0.9, 0.9), p, Color(0.3, 0.2, 0.12))
		Build.box(self, Vector3(0.94, 0.12, 0.94), p, Color(0.85, 0.68, 0.25), false)
	# Banner pole with the Crown's colours.
	Build.cylinder(self, 0.06, 4.0, Vector3(2, 2, 13), Color(0.3, 0.22, 0.14))
	Build.box(self, Vector3(1.2, 0.8, 0.04), Vector3(2.62, 3.5, 13), Color(0.55, 0.1, 0.12), false)
	# Dead campfire.
	for i in 7:
		var a := TAU * i / 7.0
		Build.sphere(self, 0.18, CAMP + Vector3(cos(a) * 0.8, 0.1, sin(a) * 0.8), Color(0.35, 0.34, 0.33), false)
	Build.box(self, Vector3(1.0, 0.1, 0.12), CAMP + Vector3(0, 0.1, 0), Color(0.1, 0.08, 0.07), false, Vector3(0, 30, 0))
	Build.box(self, Vector3(1.0, 0.1, 0.12), CAMP + Vector3(0, 0.15, 0), Color(0.1, 0.08, 0.07), false, Vector3(0, -40, 0))
	# Notes.
	Build.box(self, Vector3(1.2, 0.8, 0.7), Vector3(-2.5, 0.4, 16.5), Color(0.4, 0.3, 0.2))
	Build.box(self, Vector3(0.3, 0.02, 0.4), Vector3(-2.5, 0.82, 16.5), Color(0.9, 0.85, 0.7), false)
	Build.interactable(self, Vector3(-2.5, 1.0, 16.5), "Read the ledger", func() -> void:
		Game.hud.dialogue("Survey Ledger", [
			"[i]By order of His Highness the Prince: timber, ore and native curios to be gathered and loaded for the Crown.[/i]",
			"[i]Particular attention to the old stones in the west. His Majesty is to see what the savages left behind.[/i]",
			"[i]All to be aboard by the new moon.[/i]",
		]))
	Build.box(self, Vector3(0.3, 0.02, 0.4), Vector3(5.6, 0.06, 10.0), Color(0.88, 0.84, 0.7), false, Vector3(0, 20, 0))
	Build.interactable(self, Vector3(5.6, 0.5, 10.0), "Read the crumpled note", func() -> void:
		Game.hud.dialogue("Crumpled Note", [
			"[i]Bram's been coughing for three days. Says it's nothing. Says it's the damp.[/i]",
			"[i]Last night he didn't know where he was. Kept scratching at his arms till they bled.[/i]",
			"[i]The Prince's man says we sail tomorrow and nobody's to speak of it.[/i]",
		]))
	Build.trigger(self, CAMP, 9.0, _on_camp_reached)


func _build_shrine() -> void:
	var stone := Color(0.45, 0.46, 0.44)
	for i in 8:
		var a := TAU * i / 8.0
		var h := 2.6 + (i % 3) * 0.5
		var p := SHRINE + Vector3(cos(a) * 6.0, h * 0.5, sin(a) * 6.0)
		Build.box(self, Vector3(0.9, h, 0.6), p, stone.darkened((i % 2) * 0.1), true, Vector3(0, -rad_to_deg(a), (i % 3 - 1) * 4.0))
	Build.cylinder(self, 6.8, 0.06, SHRINE + Vector3(0, 0.04, 0), Color(0.4, 0.38, 0.33), false, -1.0, Vector3.ZERO, 24)
	Build.box(self, Vector3(1.6, 0.9, 1.0), SHRINE + Vector3(0, 0.45, 0), stone.darkened(0.2))
	Build.box(self, Vector3(1.8, 0.12, 1.2), SHRINE + Vector3(0, 0.96, 0), stone)
	pillar = Build.light_pillar(self, SHRINE + Vector3(0, 1.0, 0))
	var relic := Pickup.new()
	relic.item = "relic"
	relic.label = "Strange Relic"
	relic.position = SHRINE + Vector3(0, 1.35, 0)
	add_child(relic)
	relic.picked_up.connect(func(_i: String) -> void: _echo())


func _build_ruins() -> void:
	var stone := Color(0.4, 0.38, 0.34)
	for h in [[Vector3(16, 0, -12), 10.0], [Vector3(24, 0, -18), -30.0], [Vector3(21, 0, -9), 60.0]]:
		var p: Vector3 = h[0]
		var yaw: float = h[1]
		Build.box(self, Vector3(4.0, 1.6, 0.4), p + Vector3(0, 0.8, -1.8), stone, true, Vector3(0, yaw, 0))
		Build.box(self, Vector3(0.4, 1.1, 3.0), p + Vector3(1.8, 0.55, 0), stone.darkened(0.1), true, Vector3(0, yaw, 0))
		Build.box(self, Vector3(2.0, 0.6, 0.4), p + Vector3(-1.0, 0.3, 1.8), stone, true, Vector3(0, yaw, 0))
	Build.trigger(self, RUINS, 18.0, func(_b: Node3D) -> void:
		Game.hud.whisper("The crew... what's left of them. They're sick.", 3.0))
	for spec in [[Vector3(18, 0, -14), 1], [Vector3(23, 0, -12), 1], [Vector3(21, 0, -19), 2]]:
		var e := Infected.create(self, spec[0], spec[1])
		_enemies_alive += 1
		e.died.connect(_on_enemy_died)


func _build_cove() -> void:
	var wood := Color(0.45, 0.33, 0.2)
	# Jetty runs from the sand (r≈67) out over the water; yaw 70° → axis (0.94, 0, 0.34).
	var center := Vector3(64, 0, -28)
	var axis := Vector3(sin(deg_to_rad(70)), 0, cos(deg_to_rad(70)))
	Build.box(self, Vector3(2.0, 0.25, 8.0), center + Vector3(0, -0.12, 0), wood, true, Vector3(0, 70, 0))
	for i in 4:
		for side in [-0.9, 0.9]:
			var p: Vector3 = center + axis * (i * 2.4 - 3.6) + axis.cross(Vector3.UP) * side + Vector3(0, -1.0, 0)
			Build.cylinder(self, 0.12, 2.0, p, Color(0.25, 0.18, 0.12), false)
	# Rowboat moored beside the jetty's end.
	var end := center + axis * 3.8
	var boat := end - axis.cross(Vector3.UP) * 1.6 + Vector3(0, -0.25, 0)
	Build.box(self, Vector3(1.4, 0.5, 3.2), boat, Color(0.38, 0.27, 0.17), false, Vector3(0, 70, 0))
	Build.box(self, Vector3(1.2, 0.08, 0.3), boat + Vector3(0, 0.25, 0), wood, false, Vector3(0, 70, 0))
	Build.box(self, Vector3(0.06, 0.06, 2.4), boat + Vector3(0, 0.35, 0), Color(0.3, 0.22, 0.14), false, Vector3(0, -20, 0))
	Build.interactable(self, end + Vector3(0, 0.8, 0), "Row to the main island", _row_away, 1.8)
	Build.lantern(self, center - axis * 4.6 + axis.cross(Vector3.UP) * 1.6)


# --- Story beats -----------------------------------------------------------

func _wake_up() -> void:
	Game.lock()
	player.visual.rotation.x = deg_to_rad(-88)
	player.visual.position.y = 0.3
	await wait(1.4)
	var t := create_tween().set_parallel(true)
	t.tween_property(player.visual, "rotation:x", 0.0, 1.4).set_trans(Tween.TRANS_SINE)
	t.tween_property(player.visual, "position:y", 0.0, 1.4)
	await t.finished
	await Game.hud.whisper("My arm... it's fine.", 2.2)
	await Game.hud.whisper("And the island isn't burning. Just a dream...", 2.6)
	Game.unlock()
	Game.hud.chapter("TUTORIAL ISLAND", "The Nameless Isle")
	Game.set_objective("Find the other survivors")
	Game.set_checkpoint(BEACH, 0.0)


func _on_camp_reached(_b: Node3D) -> void:
	Game.hud.whisper("A camp... flying the Crown's colours. Abandoned.", 3.0)
	Game.set_objective("Investigate the strange light")


func _echo() -> void:
	Game.lock()
	Game.cutscene = true
	Game.set_objective("")
	var cam := cutscene_camera(SHRINE + Vector3(9, 5, 9), SHRINE + Vector3(0, 1, 0))
	Game.hud.set_tint(Color(0.3, 0.8, 1.0, 0.18), 1.2)
	await Game.hud.whisper("The relic grows cold in your hand. The air remembers...", 2.5, Game.hud.CYAN)

	var prince := Build.figure(self, 1.95, Color(0.55, 0.9, 1.0, 0.6), true)
	var crew_a := Build.figure(self, 1.75)
	var crew_b := Build.figure(self, 1.8)
	var hooded := Build.figure(self, 1.8, Color(0.4, 0.75, 0.9, 0.55), false, true)
	var start := SHRINE + Vector3(14, 0, 6)
	for f in [prince, crew_a, crew_b, hooded]:
		f.global_position = start
	crew_a.global_position += Vector3(1.0, 0, 1.2)
	crew_b.global_position += Vector3(-0.6, 0, 1.6)
	hooded.global_position += Vector3(0.3, 0, 2.6)
	for f in [prince, crew_a, crew_b, hooded]:
		f.look_at(SHRINE, Vector3.UP)

	var t := create_tween().set_parallel(true)
	t.tween_property(prince, "global_position", SHRINE + Vector3(2.0, 0, 1.2), 3.0)
	t.tween_property(crew_a, "global_position", SHRINE + Vector3(1.4, 0, -1.6), 3.4)
	t.tween_property(crew_b, "global_position", SHRINE + Vector3(-1.6, 0, -1.4), 3.6)
	t.tween_property(hooded, "global_position", SHRINE + Vector3(4.5, 0, 3.5), 3.8)
	await t.finished
	await Game.hud.dialogue("Echo — The Prince", [
		"Take everything. The stones, the carvings, whatever they buried here.",
		"Father will want to see what these savages left behind before we raze the rest.",
	], Game.hud.CYAN)

	# The crew haul pieces of the altar away toward the camp.
	t = create_tween().set_parallel(true)
	t.tween_property(crew_a, "global_position", CAMP + Vector3(-2, 0, 0), 4.0)
	t.tween_property(crew_b, "global_position", CAMP + Vector3(2, 0, 0), 4.3)
	t.tween_property(prince, "global_position", CAMP, 4.6)
	await wait(2.0)
	await move_camera(cam, SHRINE + Vector3(4, 2.4, 5), SHRINE + Vector3(0, 0.9, 0), 2.0)

	# The hooded one lingers, kneels at the altar.
	t = create_tween()
	t.tween_property(hooded, "global_position", SHRINE + Vector3(0.9, 0, 1.0), 2.0)
	t.tween_property(hooded, "scale", Vector3(1.0, 0.7, 1.0), 0.6)
	await t.finished
	var vial := Build.sphere(hooded, 0.09, Vector3(0, 1.0, -0.35), Color(0.4, 1.0, 0.3), false, Vector3(0.8, 1.3, 0.8))
	(vial.get_child(0) as MeshInstance3D).material_override = Build.mat(Color(0.4, 1.0, 0.3), 4.0, true)
	await Game.hud.dialogue("Echo — The Hooded One", [
		"...Ancestors. Forgive what I must carry back to them.",
	], Game.hud.CYAN)
	t = create_tween()
	t.tween_property(hooded, "scale", Vector3.ONE, 0.5)
	t.tween_property(hooded, "global_position", CAMP + Vector3(0, 0, 4), 5.0)
	await wait(2.5)

	# Dissolve.
	for f in [prince, crew_a, crew_b, hooded]:
		var ft := create_tween()
		ft.tween_property(f, "scale", Vector3(0.05, 1.6, 0.05), 0.8)
		ft.tween_callback(f.queue_free)
	Game.hud.set_tint(Color(0.3, 0.8, 1.0, 0.0), 1.2)
	if is_instance_valid(pillar):
		pillar.queue_free()
	await wait(1.0)
	end_cutscene(cam)
	await Game.hud.whisper("The relic remembers what was done here.", 2.6, Game.hud.CYAN)
	Game.unlock()
	Game.set_checkpoint(SHRINE + Vector3(0, 0, 3.5), 0.0)
	Game.set_objective("Find a way off the island", COVE)
	Game.hud.hint("[b]R[/b]  Consult the Relic: it points toward where you must go", 8.0)


func _on_enemy_died(_who: Infected) -> void:
	_enemies_alive -= 1
	if not _essence_hint_shown:
		_essence_hint_shown = true
		Game.hud.hint("[b]Essence[/b]: captured from the fallen. Gather it to restore Healing Potions.", 7.0)
	if _enemies_alive <= 0:
		Game.hud.whisper("Rest now. Whatever you were.", 2.5)


func _row_away() -> void:
	Game.lock()
	await Game.hud.fade_to(1.0, 1.2)
	Game.player = null  # hide gameplay HUD during the card
	Game.hud.fade_to(0.0, 1.0)  # cross-fade from black into the card
	await Game.hud.end_card("END OF THE PROLOGUE",
		"The Main Island awaits.\n\nEssence gathered: %d   Infected put to rest: %d   Times fallen: %d\n\nPress E to return to the title screen"
		% [Game.essence, Game.stats["kills"], Game.stats["deaths"]])
	Game.unlock()
	Game.goto("title")
