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
var _canopy_mats: Array[StandardMaterial3D] = []
var _enemies_alive := 0
var _essence_hint_shown := false


func _ready() -> void:
	var env_refs := Build.environment(self, {
		"sky_top": Color(0.38, 0.45, 0.55), "sky_horizon": Color(0.72, 0.74, 0.76),
		"sun_color": Color(0.95, 0.9, 0.82), "sun_energy": 0.7, "sun_rot": Vector3(-22, -120, 0),
		"fog_color": Color(0.58, 0.61, 0.63), "fog_density": 0.014, "ambient": 0.45,
		"fog_sky_affect": 0.55,
	})
	Build.hdri_sky(env_refs, "kloofendal_misty_morning_puresky", 0.65)
	(env_refs["env"] as Environment).tonemap_exposure = 0.9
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
	var sand := Build.cylinder(self, ISLAND_RADIUS, 2.0, Vector3(0, -1, 0), Color.WHITE, true, -1.0, Vector3.ZERO, 48)
	Build.skin(sand, Build.tex_mat("coast_sand_01", 0.35, Color(0.78, 0.76, 0.72)))
	# Forest floor inland, with a ragged sandy margin of a few overlapping discs.
	var floor_mat := Build.tex_mat("forrest_ground_01", 0.3, Color(0.5, 0.52, 0.46))
	Build.skin(Build.cylinder(self, 52.0, 0.04, Vector3(0, 0.02, -4), Color.WHITE, false, -1.0, Vector3.ZERO, 48), floor_mat)
	for d in [[Vector3(-30, 0.021, -30), 30.0], [Vector3(35, 0.021, -20), 26.0], [Vector3(-38, 0.021, 10), 22.0]]:
		Build.skin(Build.cylinder(self, d[1], 0.04, d[0], Color.WHITE, false, -1.0, Vector3.ZERO, 32), floor_mat)


func _build_main_island() -> void:
	var rock := Color(0.26, 0.29, 0.3)
	Build.cylinder(self, 160.0, 120.0, MAIN_ISLAND + Vector3(0, 58, 0), rock, false, 30.0, Vector3.ZERO, 24)
	Build.cylinder(self, 110.0, 70.0, MAIN_ISLAND + Vector3(-140, 34, 40), rock.lightened(0.05), false, 25.0, Vector3.ZERO, 20)
	Build.cylinder(self, 90.0, 55.0, MAIN_ISLAND + Vector3(150, 26, 30), rock.darkened(0.05), false, 20.0, Vector3.ZERO, 20)
	Build.cylinder(self, 260.0, 6.0, MAIN_ISLAND + Vector3(0, 1, 30), Color(0.3, 0.38, 0.25), false, 240.0, Vector3.ZERO, 32)


func _build_paths() -> void:
	var mud := Build.tex_mat("brown_mud_leaves_01", 0.4, Color(0.62, 0.58, 0.54))
	for i in PATHS.size():
		var a: Vector3 = PATHS[i][0]
		var b: Vector3 = PATHS[i][1]
		var d := b - a
		var mid := (a + b) * 0.5
		var yaw := rad_to_deg(atan2(d.x, d.z))
		# Slightly different heights stop overlapping segments from z-fighting.
		var seg := Build.box(self, Vector3(3.0, 0.03, d.length() + 2.0), mid + Vector3(0, 0.05 + i * 0.004, 0), Color.WHITE, false, Vector3(0, yaw, 0))
		Build.skin(seg, mud)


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
	for c in [Color(0.05, 0.085, 0.06), Color(0.065, 0.1, 0.07), Color(0.05, 0.075, 0.07), Color(0.08, 0.1, 0.075)]:
		var m := Build.mat(c)
		m.roughness = 1.0
		_canopy_mats.append(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var placed := 0
	var tries := 0
	while placed < 110 and tries < 3000:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 50.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r - 4.0)
		if not _clear_spot(p):
			continue
		_conifer(p, rng.randf_range(0.8, 1.45), rng)
		placed += 1

	# Boulders (solid) keep clear of paths and clearings.
	# Poly Haven scans are dense (boulder ~66k tris), so counts stay low and
	# everything small is distance-culled.
	for i in 14:
		var p := _scatter_point(rng, 10.0, 62.0, 3.5, 10.0)
		if p == Vector3.INF:
			continue
		_cull(Build.model(self, "boulder_01", p, Vector3(0, rng.randf() * 360.0, 0), rng.randf_range(0.8, 1.9), "box"), 70.0)
	# Large mossy rock sets, exact collision.
	for p in [Vector3(-34, 0, 8), Vector3(30, 0, 12), Vector3(-12, 0, -40), Vector3(38, 0, -42)]:
		if _clear_spot(p):
			_cull(Build.model(self, "rock_moss_set_01", p, Vector3(0, rng.randf() * 360.0, 0), rng.randf_range(0.8, 1.2), "mesh"), 80.0)
	# Stumps and fallen trunks.
	for i in 6:
		var p := _scatter_point(rng, 8.0, 50.0, 3.5, 9.0)
		if p != Vector3.INF:
			_cull(Build.model(self, "tree_stump_01", p, Vector3(0, rng.randf() * 360.0, 0), rng.randf_range(0.8, 1.3), "box"), 45.0)
	for i in 4:
		var p := _scatter_point(rng, 8.0, 50.0, 4.5, 10.0)
		if p != Vector3.INF:
			_cull(Build.model(self, "dead_tree_trunk", p + Vector3(0, 0.02, 0), Vector3(0, rng.randf() * 360.0, 0), rng.randf_range(1.0, 1.8), "box"), 45.0)
	# Undergrowth (no collision): ferns under the trees, grass along the margins.
	for i in 45:
		var p := _scatter_point(rng, 4.0, 50.0, 2.0, 6.0)
		if p != Vector3.INF:
			_cull(Build.model(self, "fern_02", p, Vector3(0, rng.randf() * 360.0, 0), rng.randf_range(0.9, 1.7)), 28.0, false)
	for i in 18:
		var p := _scatter_point(rng, 4.0, 56.0, 1.6, 5.0)
		if p != Vector3.INF:
			_cull(Build.model(self, "grass_medium_01", p, Vector3(0, rng.randf() * 360.0, 0), rng.randf_range(0.7, 1.2)), 24.0, false)


## Fade a prop out beyond `distance` metres; optionally stop it casting shadows.
func _cull(node: Node3D, distance: float, shadows := true) -> void:
	for mi in Build._meshes(node):
		mi.visibility_range_end = distance
		mi.visibility_range_end_margin = distance * 0.15
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A random ground point in a ring, clear of paths and clearings; Vector3.INF if it failed.
func _scatter_point(rng: RandomNumberGenerator, rmin: float, rmax: float, path_margin: float, clearing: float) -> Vector3:
	for attempt in 12:
		var a := rng.randf() * TAU
		var r := rng.randf_range(rmin, rmax)
		var p := Vector3(cos(a) * r, 0, sin(a) * r - 4.0)
		if _dist_to_paths(p) < path_margin:
			continue
		var ok := true
		for c in [CAMP, SHRINE, RUINS, COVE, BEACH]:
			if Vector2(p.x - c.x, p.z - c.z).length() < clearing:
				ok = false
		if ok and Vector2(p.x, p.z).length() < ISLAND_RADIUS - 4.0:
			return p
	return Vector3.INF


## A dark, irregular conifer: bark trunk with several jittered, leaning cones.
func _conifer(pos: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var h := 3.6 * s
	var trunk := Build.cylinder(self, 0.22 * s, h + 2.0 * s, pos + Vector3(0, (h + 2.0 * s) * 0.5, 0), Color.WHITE, true, 0.08 * s, Vector3.ZERO, 8)
	Build.skin(trunk, Build.tex_mat("bark_brown_02", 1.0, Color(0.75, 0.72, 0.68)))
	var tiers := rng.randi_range(4, 6)
	for i in tiers:
		var k := float(i) / tiers
		var radius := lerpf(2.0, 0.45, k) * s * rng.randf_range(0.85, 1.15)
		var height := lerpf(2.4, 1.4, k) * s
		var off := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)) * s
		var lean := Vector3(rng.randf_range(-6, 6), rng.randf() * 360.0, rng.randf_range(-6, 6))
		var cone := Build.cylinder(self, radius, height, pos + off + Vector3(0, h * 0.55 + k * h * 0.95 + height * 0.5, 0), Color.WHITE, false, 0.0, lean, 7)
		Build.skin(cone, _canopy_mats[rng.randi() % _canopy_mats.size()])


func _build_beach() -> void:
	# Wreckage from the ship, washed up around the player.
	var planks := Build.tex_mat("dark_wooden_planks", 0.8)
	var pale := Build.tex_mat("wooden_planks", 0.8, Color(0.8, 0.78, 0.72))
	Build.skin(Build.box(self, Vector3(0.3, 0.2, 3.2), Vector3(-3, 0.1, 55), Color.WHITE, true, Vector3(0, 30, 0)), pale)
	Build.skin(Build.box(self, Vector3(0.3, 0.2, 2.4), Vector3(3.5, 0.1, 50), Color.WHITE, true, Vector3(0, -50, 0)), pale)
	Build.skin(Build.box(self, Vector3(4.0, 0.3, 1.2), Vector3(-7, 0.15, 49), Color.WHITE, true, Vector3(0, 70, 8)), planks)
	Build.skin(Build.box(self, Vector3(2.2, 0.25, 0.9), Vector3(-8.5, 0.2, 51), Color.WHITE, true, Vector3(12, 40, -10)), planks)
	Build.skin(Build.box(self, Vector3(0.25, 0.15, 1.8), Vector3(1.5, 0.08, 57.5), Color.WHITE, false, Vector3(0, 75, 0)), pale)
	# Snapped spar with a rag of sail.
	Build.skin(Build.cylinder(self, 0.18, 6.0, Vector3(8, 0.2, 53), Color.WHITE, true, -1.0, Vector3(0, 20, 88)), planks)
	Build.skin(Build.box(self, Vector3(3, 0.05, 2.5), Vector3(9.5, 0.1, 54.5), Color.WHITE, false, Vector3(4, 15, 6)),
			Build.tex_mat("hessian_230", 0.6, Color(0.75, 0.72, 0.65)))
	# Cargo: a tipped crate, a barrel cluster and a bucket half-buried in the sand.
	Build.model(self, "wooden_crate_02", Vector3(5, 0.05, 56), Vector3(8, 25, 12), 1.4, "box")
	Build.model(self, "wooden_barrels_01", Vector3(-11, -0.15, 57), Vector3(0, 60, 0), 0.9, "box")
	Build.model(self, "wooden_bucket_01", Vector3(-4.5, 0.05, 58), Vector3(80, 0, 30), 1.0)
	Build.model(self, "wooden_crate_01", Vector3(6.5, 0.0, 49.5), Vector3(0, -35, 0), 1.3, "box")


func _build_camp() -> void:
	var canvas := Build.tex_mat("hessian_230", 0.7, Color(0.82, 0.78, 0.68))
	var canvas_dark := Build.tex_mat("hessian_230", 0.7, Color(0.66, 0.62, 0.54))
	var pole_mat := Build.tex_mat("dark_wooden_planks", 1.2)
	for t in [[Vector3(-5, 0, 12), 20.0], [Vector3(5, 0, 11), -25.0], [Vector3(-3, 0, 20), 160.0]]:
		var p: Vector3 = t[0]
		var yaw: float = t[1]
		Build.skin(Build.box(self, Vector3(3.0, 0.06, 3.2), p + Vector3(-0.85, 1.0, 0), Color.WHITE, true, Vector3(0, yaw, 55)), canvas)
		Build.skin(Build.box(self, Vector3(3.0, 0.06, 3.2), p + Vector3(0.85, 1.0, 0), Color.WHITE, true, Vector3(0, yaw, -55)), canvas_dark)
		Build.skin(Build.box(self, Vector3(0.08, 0.08, 3.6), p + Vector3(0, 1.95, 0), Color.WHITE, false, Vector3(0, yaw, 0)), pole_mat)
	# Royal crates: dark planks bound in gilt iron.
	var crate_mat := Build.tex_mat("wooden_planks", 1.1, Color(0.55, 0.42, 0.32))
	var gilt := Build.mat(Color(0.75, 0.58, 0.22))
	gilt.metallic = 0.8
	gilt.roughness = 0.4
	for p in [Vector3(4, 0.45, 17), Vector3(5.1, 0.45, 17.4), Vector3(4.5, 1.35, 17.2), Vector3(-6, 0.45, 16)]:
		Build.skin(Build.box(self, Vector3(0.9, 0.9, 0.9), p, Color.WHITE), crate_mat)
		Build.skin(Build.box(self, Vector3(0.94, 0.1, 0.94), p + Vector3(0, 0.3, 0), Color.WHITE, false), gilt)
		Build.skin(Build.box(self, Vector3(0.94, 0.1, 0.94), p - Vector3(0, 0.3, 0), Color.WHITE, false), gilt)
	# Ordinary expedition stores.
	Build.model(self, "wooden_barrels_01", Vector3(8.5, 0, 19), Vector3(0, -20, 0), 0.8, "box")
	Build.model(self, "wooden_crate_02", Vector3(-7.2, 0, 13.6), Vector3(0, 70, 0), 1.3, "box")
	Build.model(self, "wooden_crate_01", Vector3(-6.0, 0.9, 16.0), Vector3(0, 15, 0), 1.0)
	Build.model(self, "wooden_bucket_01", Vector3(1.4, 0, 17.2), Vector3.ZERO, 1.0)
	# A guttered lantern left burning on the crates.
	Build.model(self, "wooden_lantern_01", Vector3(4.5, 1.8, 17.2), Vector3(0, 30, 0), 1.2)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.7, 0.4)
	lamp.light_energy = 0.8
	lamp.omni_range = 5.0
	lamp.position = Vector3(4.5, 2.1, 17.2)
	add_child(lamp)
	# Banner pole with the Crown's colours.
	Build.skin(Build.cylinder(self, 0.06, 4.0, Vector3(2, 2, 13), Color.WHITE), pole_mat)
	Build.box(self, Vector3(1.2, 0.8, 0.04), Vector3(2.62, 3.5, 13), Color(0.55, 0.1, 0.12), false)
	# Dead campfire.
	Build.model(self, "stone_fire_pit", CAMP + Vector3(0, 0.02, 0), Vector3(0, 20, 0), 1.1)
	Build.smoke(self, CAMP + Vector3(0, 0.3, 0), 0.25)
	Build.box(self, Vector3(1.0, 0.1, 0.12), CAMP + Vector3(0, 0.1, 0), Color(0.1, 0.08, 0.07), false, Vector3(0, 30, 0))
	Build.box(self, Vector3(1.0, 0.1, 0.12), CAMP + Vector3(0, 0.15, 0), Color(0.1, 0.08, 0.07), false, Vector3(0, -40, 0))
	# Notes.
	Build.skin(Build.box(self, Vector3(1.2, 0.8, 0.7), Vector3(-2.5, 0.4, 16.5), Color.WHITE), crate_mat)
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
	var moss := Build.tex_mat("mossy_rock", 0.6)
	var moss_dark := Build.tex_mat("mossy_rock", 0.6, Color(0.75, 0.75, 0.72))
	for i in 8:
		var a := TAU * i / 8.0
		var h := 2.6 + (i % 3) * 0.5
		var p := SHRINE + Vector3(cos(a) * 6.0, h * 0.5, sin(a) * 6.0)
		var st := Build.box(self, Vector3(0.9, h, 0.6), p, Color.WHITE, true, Vector3(0, -rad_to_deg(a), (i % 3 - 1) * 4.0))
		Build.skin(st, moss if i % 2 == 0 else moss_dark)
	Build.skin(Build.cylinder(self, 6.8, 0.06, SHRINE + Vector3(0, 0.04, 0), Color.WHITE, false, -1.0, Vector3.ZERO, 24),
			Build.tex_mat("cobblestone_floor_04", 0.5, Color(0.42, 0.44, 0.4)))
	Build.skin(Build.box(self, Vector3(1.6, 0.9, 1.0), SHRINE + Vector3(0, 0.45, 0), Color.WHITE), moss_dark)
	Build.skin(Build.box(self, Vector3(1.8, 0.12, 1.2), SHRINE + Vector3(0, 0.96, 0), Color.WHITE), moss)
	# A fallen stone, long toppled.
	Build.skin(Build.box(self, Vector3(0.9, 0.6, 2.8), SHRINE + Vector3(-8.5, 0.28, 3.0), Color.WHITE, true, Vector3(0, 35, 6)), moss_dark)
	pillar = Build.light_pillar(self, SHRINE + Vector3(0, 1.0, 0))
	var relic := Pickup.new()
	relic.item = "relic"
	relic.label = "Strange Relic"
	relic.position = SHRINE + Vector3(0, 1.35, 0)
	add_child(relic)
	relic.picked_up.connect(func(_i: String) -> void: _echo())


func _build_ruins() -> void:
	var wall := Build.tex_mat("worn_mossy_plasterwall", 0.6)
	var wall_dark := Build.tex_mat("worn_mossy_plasterwall", 0.6, Color(0.75, 0.74, 0.7))
	var thatch := Build.tex_mat("thatch_roof_angled", 0.6, Color(0.7, 0.66, 0.58))
	for h in [[Vector3(16, 0, -12), 10.0], [Vector3(24, 0, -18), -30.0], [Vector3(21, 0, -9), 60.0]]:
		var p: Vector3 = h[0]
		var yaw: float = h[1]
		Build.skin(Build.box(self, Vector3(4.0, 1.6, 0.4), p + Vector3(0, 0.8, -1.8), Color.WHITE, true, Vector3(0, yaw, 0)), wall)
		Build.skin(Build.box(self, Vector3(0.4, 1.1, 3.0), p + Vector3(1.8, 0.55, 0), Color.WHITE, true, Vector3(0, yaw, 0)), wall_dark)
		Build.skin(Build.box(self, Vector3(2.0, 0.6, 0.4), p + Vector3(-1.0, 0.3, 1.8), Color.WHITE, true, Vector3(0, yaw, 0)), wall)
		# Collapsed thatch slumped against the back wall.
		Build.skin(Build.box(self, Vector3(3.6, 0.18, 2.2), p + Vector3(0.2, 0.9, -0.9), Color.WHITE, false, Vector3(-32, yaw, 6)), thatch)
	Build.trigger(self, RUINS, 18.0, func(_b: Node3D) -> void:
		Game.hud.whisper("The crew... what's left of them. They're sick.", 3.0))
	for spec in [[Vector3(18, 0, -14), 1], [Vector3(23, 0, -12), 1], [Vector3(21, 0, -19), 2]]:
		var e := Infected.create(self, spec[0], spec[1])
		_enemies_alive += 1
		e.died.connect(_on_enemy_died)


func _build_cove() -> void:
	var deck := Build.tex_mat("wooden_planks", 0.9, Color(0.75, 0.72, 0.66))
	var dark := Build.tex_mat("dark_wooden_planks", 1.0)
	# Jetty runs from the sand (r≈67) out over the water; yaw 70° → axis (0.94, 0, 0.34).
	var center := Vector3(64, 0, -28)
	var axis := Vector3(sin(deg_to_rad(70)), 0, cos(deg_to_rad(70)))
	Build.skin(Build.box(self, Vector3(2.0, 0.25, 8.0), center + Vector3(0, -0.12, 0), Color.WHITE, true, Vector3(0, 70, 0)), deck)
	for i in 4:
		for side in [-0.9, 0.9]:
			var p: Vector3 = center + axis * (i * 2.4 - 3.6) + axis.cross(Vector3.UP) * side + Vector3(0, -1.0, 0)
			Build.skin(Build.cylinder(self, 0.12, 2.0, p, Color.WHITE, false), dark)
	# Rowboat moored beside the jetty's end.
	var end := center + axis * 3.8
	var boat := end - axis.cross(Vector3.UP) * 1.6 + Vector3(0, -0.25, 0)
	Build.skin(Build.box(self, Vector3(1.4, 0.5, 3.2), boat, Color.WHITE, false, Vector3(0, 70, 0)), dark)
	Build.skin(Build.box(self, Vector3(1.2, 0.08, 0.3), boat + Vector3(0, 0.25, 0), Color.WHITE, false, Vector3(0, 70, 0)), deck)
	Build.skin(Build.box(self, Vector3(0.06, 0.06, 2.4), boat + Vector3(0, 0.35, 0), Color.WHITE, false, Vector3(0, -20, 0)), deck)
	Build.model(self, "wooden_crate_02", center - axis * 2.0 + axis.cross(Vector3.UP) * -0.5, Vector3(0, 70, 0), 1.0)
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
