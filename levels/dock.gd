extends Level
## Prologue part 1 — a starving port at dusk. Learn to walk, run and talk;
## hear why you're going: the embargo, the "weak" island, the raid.

var captain: NPC
var gate: StaticBody3D
var _talked_captain := false
var _run_hint_shown := false
var _spawn := Vector3(0, 0, 30)

const SKY_ROTATION := 0.0
# Art pass: textures and Poly Haven models over the greybox colliders. The
# greybox boxes stay as the (invisible) physics so gameplay is unchanged.
var _cobble: Material
var _plaster: Material
var _thatch: Material
var _planks: Material
var _dark_wood: Material
var _hessian: Material


func _ready() -> void:
	var env := Build.environment(self, {
		"sky_top": Color(0.18, 0.2, 0.35), "sky_horizon": Color(0.95, 0.55, 0.35),
		"ground_bottom": Color(0.05, 0.05, 0.08), "sun_color": Color(1.0, 0.62, 0.42),
		"sun_energy": 0.75, "sun_rot": Vector3(-8, 160, 0), "fog_color": Color(0.55, 0.42, 0.4),
		"fog_density": 0.007, "fog_sky_affect": 0.15, "ambient": 0.5,
	})
	Build.hdri_sky(env, "belfast_sunset_puresky", 0.55, SKY_ROTATION)
	# Grim grade: darker, slightly desaturated, more contrast.
	var e: Environment = env["env"]
	e.tonemap_exposure = 0.85
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.78
	e.adjustment_contrast = 1.12
	e.adjustment_brightness = 0.95
	e.ambient_light_energy = 0.45
	Build.water(self, -1.2)
	_build_town()
	_build_pier()
	_build_ship()
	_build_people()
	spawn_player(_spawn, 0)
	Game.set_objective("Find the ship at the end of the pier")
	_intro()


func _intro() -> void:
	await wait(0.6)
	Game.hud.chapter("PROLOGUE", "The Crossing")
	await wait(3.0)
	Game.hud.hint("[b]WASD[/b]  Move      [b]Mouse[/b]  Look   (click to capture the mouse, Esc to pause)", 8.0)


func _process(_delta: float) -> void:
	if player and not _run_hint_shown and player.global_position.distance_to(_spawn) > 6.0:
		_run_hint_shown = true
		Game.hud.hint("Hold [b]Shift[/b] to run", 5.0)


func _materials() -> void:
	_cobble = Build.tex_mat("cobblestone_floor_04", 0.7, Color(0.62, 0.6, 0.58))
	_plaster = Build.tex_mat("worn_mossy_plasterwall", 0.25, Color(0.75, 0.72, 0.68))
	_thatch = Build.tex_mat("thatch_roof_angled", 0.35, Color(0.7, 0.65, 0.58))
	_planks = Build.tex_mat("wooden_planks", 0.5, Color(0.85, 0.8, 0.75))
	_dark_wood = Build.tex_mat("dark_wooden_planks", 0.6)
	_hessian = Build.tex_mat("hessian_230", 0.5)


func _hide(n: Node) -> Node:
	for mi in Build._meshes(n):
		mi.visible = false
	return n


func _build_town() -> void:
	_materials()
	# Land, a row of shuttered warehouses, a few crates.
	Build.skin(Build.box(self, Vector3(80, 2, 40), Vector3(0, -1, 30), Color.WHITE), _cobble)
	for i in 7:
		var x := -30.0 + i * 10.0
		if absf(x) < 4.0:
			continue
		var h := 5.0 + (i % 3) * 1.5
		var tint := Color.WHITE.darkened((i % 2) * 0.15)
		Build.skin(Build.box(self, Vector3(8, h, 7), Vector3(x, h * 0.5, 44), tint), _plaster)
		# Pitched thatch roof (ridge runs along X).
		var rise := 3.8 * tan(deg_to_rad(32.0))
		for side in [-1.0, 1.0]:
			Build.skin(Build.box(self, Vector3(8.8, 0.35, 3.8 / cos(deg_to_rad(32.0))),
					Vector3(x, h + rise * 0.5, 44 + side * 1.9), Color.WHITE, false, Vector3(side * 32.0, 0, 0)), _thatch)
		# Gable ends: a diamond squashed to the roof pitch; its lower half hides in the wall.
		for gx in [-3.9, 3.9]:
			var g := Node3D.new()
			g.position = Vector3(x + gx, h, 44)
			g.scale = Vector3(1, rise / 3.5, 1)
			add_child(g)
			Build.skin(Build.box(g, Vector3(0.2, 4.95, 4.95), Vector3.ZERO, Color.WHITE, false, Vector3(45, 0, 0)), _plaster)
		# Timber beam under the eaves, door and shutters.
		Build.skin(Build.box(self, Vector3(8.2, 0.3, 0.3), Vector3(x, h - 0.15, 40.4), Color.WHITE, false), _dark_wood)
		Build.skin(Build.box(self, Vector3(1.4, 2.2, 0.1), Vector3(x, 1.1, 40.45), Color(0.6, 0.55, 0.5), false), _dark_wood)
		for wx in [-2.5, 2.5]:
			Build.skin(Build.box(self, Vector3(1.1, 1.0, 0.08), Vector3(x + wx, h * 0.55, 40.47), Color(0.5, 0.45, 0.4), false), _dark_wood)
	# Crates: keep the 1 m greybox colliders, dress them with crate models.
	var crate_spots := [Vector3(-6, 0.5, 20), Vector3(-7, 0.5, 21.2), Vector3(-6.4, 1.5, 20.5), Vector3(7, 0.5, 24), Vector3(8.2, 0.5, 23)]
	for i in crate_spots.size():
		var c: Vector3 = crate_spots[i]
		_hide(Build.box(self, Vector3(1, 1, 1), c, Color.WHITE))
		if i % 2 == 0:
			Build.model(self, "wooden_crate_01", c + Vector3(0, -0.5, 0), Vector3(0, i * 23.0, 0), 1.2)
			Build.model(self, "wooden_crate_01", c + Vector3(0, -0.08, 0), Vector3(0, i * 23.0 + 8.0, 0), 1.2)
		else:
			Build.model(self, "wooden_crate_02", c + Vector3(0, -0.5, 0), Vector3(0, 90 + i * 17.0, 0), 1.8)
	Build.model(self, "wooden_barrels_01", Vector3(-12, 0, 22), Vector3(0, 30, 0), 1.0, "box")
	Build.model(self, "wooden_barrels_01", Vector3(13, 0, 34), Vector3(0, -70, 0), 1.0, "box")
	Build.model(self, "wooden_bucket_01", Vector3(-4.6, 0, 24.2), Vector3.ZERO, 1.0)
	Build.model(self, "wooden_bucket_01", Vector3(1.0, 0, 6.0), Vector3(0, 40, 0), 1.0)
	# Sealed royal notice board — the embargo.
	Build.skin(Build.box(self, Vector3(2.4, 1.6, 0.15), Vector3(4, 1.6, 18), Color.WHITE), _dark_wood)
	Build.skin(Build.box(self, Vector3(0.12, 1.2, 0.12), Vector3(3, 0.6, 18), Color.WHITE), _dark_wood)
	Build.skin(Build.box(self, Vector3(0.12, 1.2, 0.12), Vector3(5, 0.6, 18), Color.WHITE), _dark_wood)
	Build.box(self, Vector3(1.6, 1.0, 0.02), Vector3(4, 1.65, 17.91), Color(0.85, 0.8, 0.65), false)
	Build.box(self, Vector3(0.25, 0.25, 0.03), Vector3(4, 1.3, 17.89), Color(0.55, 0.08, 0.06), false)  # wax seal
	Build.interactable(self, Vector3(4, 1.2, 17.4), "Read the notice", func() -> void:
		Game.hud.dialogue("Royal Notice", [
			"[i]By decree of His Majesty, all passage to and from the Isle is forbidden until further notice.[/i]",
			"[i]Any vessel found in breach of the embargo shall be seized, its crew hanged at the harbour mouth.[/i]",
			"Someone has scratched beneath it: [i]\"and what are we meant to eat?\"[/i]",
		]))
	_lantern(Vector3(-3, 0, 16))
	_lantern(Vector3(3, 0, 12))


## Wooden post with a hanging Poly Haven lantern. Same footprint as Build.lantern.
func _lantern(pos: Vector3, energy := 1.6, rng := 7.0) -> OmniLight3D:
	Build.skin(Build.box(self, Vector3(0.12, 2.4, 0.12), pos + Vector3(0, 1.2, 0), Color.WHITE), _dark_wood)
	Build.skin(Build.box(self, Vector3(0.08, 0.08, 0.5), pos + Vector3(0, 2.32, -0.2), Color.WHITE, false), _dark_wood)
	Build.model(self, "wooden_lantern_01", pos + Vector3(0, 1.55, -0.4), Vector3.ZERO, 1.4)
	var flame := Build.sphere(self, 0.05, pos + Vector3(0, 1.85, -0.4), Color(1.0, 0.7, 0.35), false)
	(flame.get_child(0) as MeshInstance3D).material_override = Build.mat(Color(1.0, 0.7, 0.35), 4.0, true)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.36)
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.position = pos + Vector3(0, 1.85, -0.4)
	add_child(l)
	return l


func _build_pier() -> void:
	# Pier: x in [-1.5, 1.5], z from 10 down to -22, deck top at y=0.
	Build.skin(Build.box(self, Vector3(3.2, 0.3, 32), Vector3(0, -0.15, -6), Color.WHITE), _planks)
	# Cross-beams under the deck edge and piles down into the water.
	for z in range(10, -23, -4):
		Build.skin(Build.box(self, Vector3(3.5, 0.25, 0.3), Vector3(0, -0.42, z), Color.WHITE, false), _dark_wood)
		for x in [-1.5, 1.5]:
			Build.skin(Build.cylinder(self, 0.17, 3.4, Vector3(x, -1.2, z), Color.WHITE, false, 0.15, Vector3.ZERO, 10), _dark_wood)
	# Rope rail on the open (west) side: posts + a sagging rope.
	for z in range(8, -23, -5):
		Build.skin(Build.box(self, Vector3(0.14, 1.1, 0.14), Vector3(-1.5, 0.55, z), Color.WHITE, false), _dark_wood)
	Build.box(self, Vector3(0.04, 0.04, 30), Vector3(-1.5, 0.95, -7), Color(0.5, 0.42, 0.3), false)
	# Low railings on the open (west) side; invisible walls keep the player on the boards.
	Build.wall(self, Vector3(0.2, 3, 32), Vector3(-1.7, 1.5, -6))
	Build.wall(self, Vector3(3.4, 3, 0.2), Vector3(0, 1.5, -22.1))
	Build.wall(self, Vector3(0.2, 3, 12), Vector3(1.7, 1.5, 4))      # east side, north of ship
	Build.wall(self, Vector3(0.2, 3, 8), Vector3(1.7, 1.5, -18))     # east side, south end
	Build.wall(self, Vector3(0.2, 3, 4.0), Vector3(1.7, 1.5, -12.6)) # between gangplank & south
	Build.wall(self, Vector3(0.2, 3, 7.6), Vector3(1.7, 1.5, -4.2))
	_lantern(Vector3(-1.3, 0, 2), 1.4)
	_lantern(Vector3(-1.3, 0, -10), 1.4)
	_lantern(Vector3(-1.3, 0, -20), 1.4)
	# Pier-end dressing: an old harbour cannon and stacked cargo.
	Build.model(self, "cannon_01", Vector3(0.2, 0, -20.6), Vector3(0, 180, 0), 1.0, "box")
	Build.model(self, "wooden_crate_02", Vector3(-0.9, 0, -16.5), Vector3(0, 8, 0), 1.6, "box")
	Build.model(self, "wooden_bucket_01", Vector3(0.9, 0, -14.0), Vector3.ZERO, 1.0)
	# Gangplank opening centred on z = -9.5, closed until the captain agrees to take you.
	gate = Build.wall(self, Vector3(0.2, 3, 2.2), Vector3(1.7, 1.5, -9.5))


func _build_ship() -> void:
	# Physics is the greybox (deck top at y=0, ship spans x 3..9, z -20..0); visuals
	# come from Poly Haven's dutch_ship_medium. Its main deck sits at local y≈1.66
	# between local x -2.5..3.5, with raised castles fore and aft.
	var c := Color.WHITE
	_hide(Build.box(self, Vector3(6, 0.3, 20), Vector3(6, -0.15, -10), c))
	Build.skin(Build.box(self, Vector3(2.0, 0.3, 1.6), Vector3(2.5, -0.1, -9.5), c), _planks)  # gangplank
	# Rails (solid, with the gangplank gap) — invisible; the model's bulwarks show instead.
	_hide(Build.box(self, Vector3(0.15, 1.0, 20), Vector3(9.0, 0.5, -10), c))
	_hide(Build.box(self, Vector3(6, 1.0, 0.15), Vector3(6, 0.5, -20), c))
	_hide(Build.box(self, Vector3(6, 1.0, 0.15), Vector3(6, 0.5, 0), c))
	_hide(Build.box(self, Vector3(0.15, 1.0, 9.6), Vector3(3.0, 0.5, -15.2), c))
	_hide(Build.box(self, Vector3(0.15, 1.0, 8.6), Vector3(3.0, 0.5, -4.3), c))
	_hide(Build.box(self, Vector3(4.6, 2.2, 4), Vector3(6, 1.1, -2.5), c))  # aft castle block
	# Fore castle block (raised deck in the model); acts as a wall at deck level.
	Build.wall(self, Vector3(6, 1.8, 6), Vector3(6, 0.9, -17.3))
	const S := 1.35
	Build.model(self, "dutch_ship_medium", Vector3(6, -1.66 * S, -9.0), Vector3(0, 90, 0), S)
	# Mooring lines from the bulwark to the pier bollards.
	for z in [-3.0, -16.0]:
		Build.skin(Build.cylinder(self, 0.12, 0.5, Vector3(1.3, 0.25, z), c, false, 0.1, Vector3.ZERO, 8), _dark_wood)
		Build.box(self, Vector3(1.4, 0.035, 0.035), Vector3(2.0, 0.42, z), Color(0.5, 0.42, 0.3), false, Vector3(0, 0, -12))
	Build.trigger(self, Vector3(6, 1, -10), 2.6, _on_boarded, false)


func _build_people() -> void:
	captain = NPC.create(self, "Captain Maren", Vector3(-0.5, 0, -7.5), -90, Color(0.2, 0.22, 0.3), Color(0.12, 0.1, 0.1))
	captain.lines = [
		"You the one asking about passage? You don't look like you've got two coppers to rub together.",
		"Don't bother answering. Nobody does anymore. The Crown's embargo has seen to that.",
		"So here's how it is. Word from the Isle is that it's [i]weak[/i]. Sickness in the port. Soldiers spread thin. The King's got bigger worries than a few boats slipping by in the dark.",
		"We land, we take what we can carry, we leave. Nobody asks questions. Nobody remembers your face.",
		"You'll work for your passage. Get aboard before I change my mind.",
	]
	captain.talked.connect(_on_captain_talked)

	var dockhand := NPC.create(self, "Dockhand", Vector3(-5, 0, 25), 60, Color(0.4, 0.36, 0.3))
	dockhand.lines = [
		"Three months since a honest ship left this harbour. Three months of fish heads and rainwater.",
		"Maren's going anyway, eh? Hah. Either she comes back rich or she hangs at the harbour mouth.",
	]
	var old := NPC.create(self, "Old Woman", Vector3(7.5, 0, 21.5), -120, Color(0.35, 0.28, 0.35))
	old.lines = [
		"You're going over there? To the Isle?",
		"My sister's boy came back from the port before the embargo. Fever that wouldn't break. Then his hair came out in clumps.",
		"Then he stopped knowing my name. Don't you drink their water, you hear me?",
	]


func _on_captain_talked() -> void:
	if _talked_captain:
		return
	_talked_captain = true
	captain.lines = ["Get aboard, unless you've grown a conscience."]
	gate.queue_free()
	Game.set_objective("Board the ship")


func _on_boarded(_b: Node3D) -> void:
	if not _talked_captain:
		return
	Game.lock()
	Game.hud.whisper("The ship slips its moorings under cover of dark.", 2.5)
	await wait(2.2)
	Game.unlock()
	Game.goto("boat")
