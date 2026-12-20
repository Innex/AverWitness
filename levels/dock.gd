extends Level
## Prologue part 1 — a starving port at dusk. Learn to walk, run and talk;
## hear why you're going: the embargo, the "weak" island, the raid.

var captain: NPC
var gate: StaticBody3D
var _talked_captain := false
var _run_hint_shown := false
var _spawn := Vector3(0, 0, 30)


func _ready() -> void:
	Build.environment(self, {
		"sky_top": Color(0.18, 0.2, 0.35), "sky_horizon": Color(0.95, 0.55, 0.35),
		"ground_bottom": Color(0.05, 0.05, 0.08), "sun_color": Color(1.0, 0.6, 0.4),
		"sun_energy": 0.7, "sun_rot": Vector3(-8, 160, 0), "fog_color": Color(0.6, 0.45, 0.45),
		"fog_density": 0.006, "ambient": 0.6,
	})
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


func _build_town() -> void:
	# Land, a row of shuttered warehouses, a few crates.
	Build.box(self, Vector3(80, 2, 40), Vector3(0, -1, 30), Color(0.32, 0.3, 0.27))
	for i in 7:
		var x := -30.0 + i * 10.0
		if absf(x) < 4.0:
			continue
		var h := 5.0 + (i % 3) * 1.5
		Build.box(self, Vector3(8, h, 7), Vector3(x, h * 0.5, 44), Color(0.36, 0.3, 0.26).darkened((i % 2) * 0.15))
		Build.box(self, Vector3(8.6, 0.5, 7.6), Vector3(x, h + 0.25, 44), Color(0.25, 0.15, 0.12))
		Build.box(self, Vector3(1.4, 2.2, 0.1), Vector3(x, 1.1, 40.45), Color(0.2, 0.14, 0.1), false)
	for p in [Vector3(-6, 0.5, 20), Vector3(-7, 0.5, 21.2), Vector3(-6.4, 1.5, 20.5), Vector3(7, 0.5, 24), Vector3(8.2, 0.5, 23)]:
		Build.box(self, Vector3(1, 1, 1), p, Color(0.45, 0.33, 0.2))
	# Sealed royal notice board — the embargo.
	Build.box(self, Vector3(2.4, 1.6, 0.15), Vector3(4, 1.6, 18), Color(0.4, 0.3, 0.2))
	Build.box(self, Vector3(0.12, 1.2, 0.12), Vector3(3, 0.6, 18), Color(0.3, 0.22, 0.14))
	Build.box(self, Vector3(0.12, 1.2, 0.12), Vector3(5, 0.6, 18), Color(0.3, 0.22, 0.14))
	Build.box(self, Vector3(1.6, 1.0, 0.02), Vector3(4, 1.65, 17.91), Color(0.85, 0.8, 0.65), false)
	Build.interactable(self, Vector3(4, 1.2, 17.4), "Read the notice", func() -> void:
		Game.hud.dialogue("Royal Notice", [
			"[i]By decree of His Majesty, all passage to and from the Isle is forbidden until further notice.[/i]",
			"[i]Any vessel found in breach of the embargo shall be seized, its crew hanged at the harbour mouth.[/i]",
			"Someone has scratched beneath it: [i]\"and what are we meant to eat?\"[/i]",
		]))
	Build.lantern(self, Vector3(-3, 0, 16))
	Build.lantern(self, Vector3(3, 0, 12))


func _build_pier() -> void:
	# Pier: x in [-1.5, 1.5], z from 10 down to -22, deck top at y=0.
	Build.box(self, Vector3(3.2, 0.3, 32), Vector3(0, -0.15, -6), Color(0.42, 0.31, 0.2))
	for z in range(10, -23, -4):
		for x in [-1.5, 1.5]:
			Build.cylinder(self, 0.15, 3.0, Vector3(x, -1.4, z), Color(0.25, 0.18, 0.12), false)
	# Low railings on the open (west) side; invisible walls keep the player on the boards.
	Build.wall(self, Vector3(0.2, 3, 32), Vector3(-1.7, 1.5, -6))
	Build.wall(self, Vector3(3.4, 3, 0.2), Vector3(0, 1.5, -22.1))
	Build.wall(self, Vector3(0.2, 3, 12), Vector3(1.7, 1.5, 4))      # east side, north of ship
	Build.wall(self, Vector3(0.2, 3, 8), Vector3(1.7, 1.5, -18))     # east side, south end
	Build.wall(self, Vector3(0.2, 3, 4.0), Vector3(1.7, 1.5, -12.6)) # between gangplank & south
	Build.wall(self, Vector3(0.2, 3, 7.6), Vector3(1.7, 1.5, -4.2))
	Build.lantern(self, Vector3(-1.3, 0, 2), Color(1.0, 0.7, 0.35), 1.4)
	Build.lantern(self, Vector3(-1.3, 0, -10), Color(1.0, 0.7, 0.35), 1.4)
	Build.lantern(self, Vector3(-1.3, 0, -20), Color(1.0, 0.7, 0.35), 1.4)
	# Gangplank opening centred on z = -9.5, closed until the captain agrees to take you.
	gate = Build.wall(self, Vector3(0.2, 3, 2.2), Vector3(1.7, 1.5, -9.5))


func _build_ship() -> void:
	var hull_col := Color(0.3, 0.2, 0.13)
	# Deck top at y=0 so the gangplank is flat. Ship spans x 3..9, z -20..0.
	Build.box(self, Vector3(6, 0.3, 20), Vector3(6, -0.15, -10), Color(0.5, 0.38, 0.25))
	Build.box(self, Vector3(6.2, 2.6, 20), Vector3(6, -1.6, -10), hull_col, false)
	Build.box(self, Vector3(4.2, 2.6, 4.2), Vector3(6, -1.6, -21.5), hull_col, false, Vector3(0, 45, 0))
	Build.box(self, Vector3(2.0, 0.3, 1.6), Vector3(2.5, -0.1, -9.5), Color(0.45, 0.33, 0.2))  # gangplank
	# Rails (solid, with the gangplank gap).
	Build.box(self, Vector3(0.15, 1.0, 20), Vector3(9.0, 0.5, -10), hull_col)
	Build.box(self, Vector3(6, 1.0, 0.15), Vector3(6, 0.5, -20), hull_col)
	Build.box(self, Vector3(6, 1.0, 0.15), Vector3(6, 0.5, 0), hull_col)
	Build.box(self, Vector3(0.15, 1.0, 9.6), Vector3(3.0, 0.5, -15.2), hull_col)
	Build.box(self, Vector3(0.15, 1.0, 8.6), Vector3(3.0, 0.5, -4.3), hull_col)
	Build.cylinder(self, 0.22, 10, Vector3(6, 5, -12), Color(0.35, 0.25, 0.15))
	Build.box(self, Vector3(5, 4, 0.08), Vector3(6, 6, -12.3), Color(0.85, 0.8, 0.7), false)
	Build.box(self, Vector3(4.6, 2.2, 4), Vector3(6, 1.1, -2.5), Color(0.38, 0.27, 0.17))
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
