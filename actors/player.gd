class_name Player
extends CharacterBody3D
## Third-person player: movement, camera, interaction, sword combat with
## diminishing returns on repeated actions, rolling, potions and the Relic.

signal action_performed(action: String)
signal fatigued(mult: float)
signal died

const MAX_HP := 100.0
const WALK := 3.2
const RUN := 6.5
const GRAVITY := 22.0
const KILL_Y := -6.0

## Diminishing returns: the same action repeated within this window counts as
## a repeat. After FREE_REPEATS, each further repeat multiplies by DECAY.
const REPEAT_WINDOW := 1.5
const FREE_REPEATS := 3
const DECAY := 0.7
const MIN_MULT := 0.3

const IDLE_SWORD := Vector3(-0.436, 0.175, 0)  # (-25°, 10°)
const SKIN := Color(0.85, 0.68, 0.55)
const CLOTH := Color(0.42, 0.34, 0.26)
const ROT := Color(0.24, 0.3, 0.12)

var hp := MAX_HP
var mouse_sensitivity := 0.0028
## Extra camera roll (boat rocking / storm), set by levels.
var cam_roll_amp := 0.0

var visual: Node3D
var left_arm: Node3D
var right_arm: Node3D
var sword_pivot: Node3D
var cam_yaw: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var interact_area: Area3D
var hitbox: Area3D

var _body_mat: StandardMaterial3D
var _arm_mat: StandardMaterial3D
var _boils: Array[Node3D] = []
var _attacking := false
var _rolling := false
var _roll_dir := Vector3.ZERO
var _roll_speed := 0.0
var _roll_time := 0.0
var _invuln := 0.0
var _knock := Vector3.ZERO
var _focus: Interactable = null
var _last_action := ""
var _last_action_t := -10.0
var _repeat := 0
var _buffer := ""
var _buffer_t := 0.0
var _shake := 0.0
var _walk_phase := 0.0
var _t := 0.0
var _respawning := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = Build.LAYER_PLAYER
	collision_mask = Build.LAYER_WORLD | Build.LAYER_ENEMY
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_build_visual()
	_build_camera()
	_build_areas()
	show_sword(Game.has_sword)
	Game.player = self
	Game.state_changed.emit()


func _exit_tree() -> void:
	if Game.player == self:
		Game.player = null


# --- Construction ----------------------------------------------------------

func _build_visual() -> void:
	visual = Node3D.new()
	add_child(visual)
	_body_mat = Build.mat(CLOTH)
	_arm_mat = Build.mat(SKIN)
	var skin_mat := Build.mat(SKIN)

	var torso := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.25
	torso.mesh = cm
	torso.material_override = _body_mat
	torso.position.y = 0.85
	visual.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.19
	hm.height = 0.38
	head.mesh = hm
	head.material_override = skin_mat
	head.position.y = 1.66
	visual.add_child(head)

	# Hair/hood and a nose so facing reads clearly.
	var hair := MeshInstance3D.new()
	var hsm := SphereMesh.new()
	hsm.radius = 0.2
	hsm.height = 0.3
	hair.mesh = hsm
	hair.material_override = Build.mat(Color(0.2, 0.14, 0.1))
	hair.position = Vector3(0, 1.74, 0.03)
	visual.add_child(hair)
	var nose := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.06, 0.08, 0.08)
	nose.mesh = nm
	nose.material_override = skin_mat
	nose.position = Vector3(0, 1.64, -0.2)
	visual.add_child(nose)

	left_arm = _arm(Vector3(-0.38, 1.38, 0))
	right_arm = _arm(Vector3(0.38, 1.38, 0))

	sword_pivot = Node3D.new()
	sword_pivot.position = Vector3(0.42, 1.2, -0.1)
	sword_pivot.rotation = IDLE_SWORD
	visual.add_child(sword_pivot)
	Build.box(sword_pivot, Vector3(0.06, 0.06, 1.0), Vector3(0, 0, -0.62), Color(0.78, 0.8, 0.85), false)
	Build.box(sword_pivot, Vector3(0.3, 0.06, 0.06), Vector3(0, 0, -0.1), Color(0.35, 0.25, 0.15), false)

	# Boils for the dream sequence, hidden until set_rot() reveals them.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 18:
		var b := MeshInstance3D.new()
		var bm := SphereMesh.new()
		var r := rng.randf_range(0.035, 0.075)
		bm.radius = r
		bm.height = r * 2.0
		b.mesh = bm
		b.material_override = Build.mat(Color(0.55, 0.45, 0.2))
		if i < 10:
			b.position = Vector3(rng.randf_range(-0.07, 0.07), -rng.randf_range(0.05, 0.6), rng.randf_range(-0.07, 0.07))
			left_arm.add_child(b)
		else:
			b.position = Vector3(-rng.randf_range(0.05, 0.3), rng.randf_range(0.6, 1.5), rng.randf_range(-0.28, 0.2))
			visual.add_child(b)
		b.visible = false
		_boils.append(b)


func _arm(shoulder: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = shoulder
	visual.add_child(pivot)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.13, 0.66, 0.13)
	mi.mesh = bm
	mi.material_override = _arm_mat
	mi.position.y = -0.33
	pivot.add_child(mi)
	return pivot


func _build_camera() -> void:
	cam_yaw = Node3D.new()
	cam_yaw.top_level = true
	add_child(cam_yaw)
	cam_pitch = Node3D.new()
	cam_pitch.rotation.x = deg_to_rad(-14)
	cam_yaw.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = 4.6
	spring.collision_mask = Build.LAYER_WORLD
	spring.margin = 0.2
	var ss := SphereShape3D.new()
	ss.radius = 0.25
	spring.shape = ss
	spring.position.x = 0.45
	cam_pitch.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.far = 2500.0
	spring.add_child(camera)
	camera.current = true
	spring.add_excluded_object(get_rid())


func _build_areas() -> void:
	interact_area = Area3D.new()
	interact_area.collision_layer = 0
	interact_area.collision_mask = Build.LAYER_INTERACT
	interact_area.monitorable = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.4
	cs.shape = s
	cs.position.y = 1.0
	interact_area.add_child(cs)
	add_child(interact_area)

	hitbox = Area3D.new()
	hitbox.collision_layer = 0
	hitbox.collision_mask = Build.LAYER_ENEMY
	hitbox.monitorable = false
	var hcs := CollisionShape3D.new()
	var hs := BoxShape3D.new()
	hs.size = Vector3(2.4, 1.8, 1.9)
	hcs.shape = hs
	hcs.position = Vector3(0, 1.0, -1.0)
	hitbox.add_child(hcs)
	visual.add_child(hitbox)


# --- Public ----------------------------------------------------------------

func set_facing(yaw: float) -> void:
	visual.rotation.y = yaw
	cam_yaw.rotation.y = yaw
	cam_yaw.global_position = global_position + Vector3(0, 1.5, 0)


func show_sword(v: bool) -> void:
	if sword_pivot:
		sword_pivot.visible = v


func forward() -> Vector3:
	return -visual.global_transform.basis.z


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## 0 = healthy, 1 = fully overtaken by the plague (dream only).
func set_rot(amount: float) -> void:
	_arm_mat.albedo_color = SKIN.lerp(ROT, clampf(amount * 1.4, 0.0, 1.0))
	_body_mat.albedo_color = CLOTH.lerp(ROT.darkened(0.2), clampf(amount - 0.5, 0.0, 1.0))
	for i in _boils.size():
		_boils[i].visible = float(i) / _boils.size() < amount


func swipe_arm() -> void:
	var t := create_tween()
	t.tween_property(right_arm, "rotation", Vector3(deg_to_rad(-70), 0, deg_to_rad(40)), 0.12)
	t.tween_property(right_arm, "rotation", Vector3(deg_to_rad(-40), 0, deg_to_rad(-30)), 0.15)
	t.tween_property(right_arm, "rotation", Vector3.ZERO, 0.25)


func heal(amount: float) -> void:
	hp = minf(MAX_HP, hp + amount)
	Build.popup(get_parent(), global_position + Vector3(0, 2.1, 0), "+%d" % int(amount), Color(0.5, 1.0, 0.5))


func take_damage(amount: float, from_pos: Vector3) -> void:
	if _invuln > 0.0 or hp <= 0.0 or _respawning:
		return
	hp -= amount
	_invuln = 0.6
	var away := global_position - from_pos
	away.y = 0.0
	if away.length() > 0.01:
		_knock = away.normalized() * 7.0
	shake(0.35)
	Game.hud.flash(Color(0.6, 0.0, 0.0, 0.35), 0.4)
	var t := create_tween()
	t.tween_property(_body_mat, "albedo_color", Color(0.9, 0.2, 0.2), 0.05)
	t.tween_property(_body_mat, "albedo_color", CLOTH, 0.25)
	if hp <= 0.0:
		_die()


# --- Loop ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Game.cutscene:
		cam_yaw.rotation.y -= event.relative.x * mouse_sensitivity
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * mouse_sensitivity,
				deg_to_rad(-65), deg_to_rad(35))


func _process(delta: float) -> void:
	_t += delta
	cam_yaw.global_position = cam_yaw.global_position.lerp(global_position + Vector3(0, 1.5, 0), clampf(14.0 * delta, 0.0, 1.0))
	_shake = move_toward(_shake, 0.0, delta * 1.5)
	camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.25
	camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.25
	camera.rotation.z = sin(_t * 0.9) * cam_roll_amp


func _physics_process(delta: float) -> void:
	_invuln = maxf(0.0, _invuln - delta)
	_buffer_t -= delta
	var can := Game.can_act()

	if not Game.cutscene:
		var look := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
		cam_yaw.rotation.y -= look.x * 2.6 * delta
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - look.y * 1.8 * delta, deg_to_rad(-65), deg_to_rad(35))

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can else Vector2.ZERO
	var dir := Basis(Vector3.UP, cam_yaw.rotation.y) * Vector3(input.x, 0.0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var running := can and Input.is_action_pressed("run") and dir.length() > 0.1
	var speed := RUN if running else WALK
	if _attacking:
		speed *= 0.2
	var target := dir * speed
	if _rolling:
		_roll_time -= delta
		target = _roll_dir * _roll_speed
		if _roll_time <= 0.0:
			_rolling = false
	velocity.x = target.x + _knock.x
	velocity.z = target.z + _knock.z
	_knock = _knock.move_toward(Vector3.ZERO, 30.0 * delta)
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	var face := _roll_dir if _rolling else dir
	if face.length() > 0.1 and not _attacking:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-face.x, -face.z), 12.0 * delta)

	# Walk bob.
	if dir.length() > 0.1 and is_on_floor() and not _rolling:
		_walk_phase += delta * speed * 2.4
		visual.position.y = absf(sin(_walk_phase)) * 0.06
		if not _attacking:
			left_arm.rotation.x = sin(_walk_phase) * 0.5
			right_arm.rotation.x = -sin(_walk_phase) * 0.5
	else:
		visual.position.y = lerpf(visual.position.y, 0.0, 10.0 * delta)
		if not _attacking and not Game.cutscene:
			left_arm.rotation.x = lerpf(left_arm.rotation.x, 0.0, 8.0 * delta)
			right_arm.rotation.x = lerpf(right_arm.rotation.x, 0.0, 8.0 * delta)

	_update_focus(can)
	if can:
		_read_actions(dir)

	if global_position.y < KILL_Y and not _respawning:
		_respawn("The current drags you back to shore.")


func _read_actions(dir: Vector3) -> void:
	for a in ["attack_light", "attack_heavy", "roll"]:
		if Input.is_action_just_pressed(a):
			_buffer = a
			_buffer_t = 0.3
	if not _attacking and not _rolling and _buffer_t > 0.0:
		var a := _buffer
		_buffer_t = 0.0
		if a == "attack_light" and Game.has_sword:
			_attack(false)
		elif a == "attack_heavy" and Game.has_sword:
			_attack(true)
		elif a == "roll":
			_roll(dir)
		return
	if _attacking or _rolling:
		return
	if Input.is_action_just_pressed("interact") and _focus:
		_focus.interact(self)
	elif Input.is_action_just_pressed("use_item"):
		_use_potion()
	elif Input.is_action_just_pressed("relic"):
		_consult_relic()


func _update_focus(can: bool) -> void:
	_focus = null
	var best := INF
	for a in interact_area.get_overlapping_areas():
		if a is Interactable and a.enabled:
			var d := (a as Node3D).global_position.distance_to(global_position)
			if d < best:
				best = d
				_focus = a
	Game.hud.set_prompt(("[E]  " + _focus.prompt) if _focus and can else "")


# --- Actions ---------------------------------------------------------------

## Returns the effectiveness multiplier for this action given recent repeats.
func _fatigue(action: String) -> float:
	var now := _t
	if action == _last_action and now - _last_action_t < REPEAT_WINDOW:
		_repeat += 1
	else:
		_repeat = 1
	_last_action = action
	_last_action_t = now
	var m := 1.0
	if _repeat > FREE_REPEATS:
		m = maxf(MIN_MULT, pow(DECAY, _repeat - FREE_REPEATS))
		Game.hud.show_fatigue(m)
		fatigued.emit(m)
	return m


func _attack(heavy: bool) -> void:
	_attacking = true
	var action := "attack_heavy" if heavy else "attack_light"
	var m := _fatigue(action)
	action_performed.emit(action)
	var slow := 1.0 + (1.0 - m)  # tired swings are also slower
	var dmg := (34.0 if heavy else 20.0) * m
	var t := create_tween()
	if heavy:
		t.tween_property(sword_pivot, "rotation", Vector3(deg_to_rad(115), 0, 0), 0.3 * slow).set_trans(Tween.TRANS_SINE)
		t.tween_property(sword_pivot, "rotation", Vector3(deg_to_rad(-55), 0, 0), 0.1 * slow)
		t.tween_callback(_apply_hit.bind(dmg, true))
		t.tween_interval(0.28 * slow)
	else:
		t.tween_property(sword_pivot, "rotation", Vector3(deg_to_rad(-5), deg_to_rad(-85), 0), 0.07 * slow)
		t.tween_property(sword_pivot, "rotation", Vector3(deg_to_rad(-5), deg_to_rad(85), 0), 0.13 * slow)
		t.tween_callback(_apply_hit.bind(dmg, false))
		t.tween_interval(0.1 * slow)
	t.tween_property(sword_pivot, "rotation", IDLE_SWORD, 0.14)
	t.tween_callback(func() -> void: _attacking = false)


func _apply_hit(dmg: float, heavy: bool) -> void:
	var hit := false
	for b in hitbox.get_overlapping_bodies():
		if b.is_in_group("damageable") and b.has_method("take_damage"):
			b.take_damage(dmg, global_position, heavy)
			hit = true
	if hit:
		shake(0.25 if heavy else 0.12)


func _roll(dir: Vector3) -> void:
	var m := _fatigue("roll")
	action_performed.emit("roll")
	if dir.length() < 0.1:
		dir = forward()
	_roll_dir = Vector3(dir.x, 0, dir.z).normalized()
	_rolling = true
	_roll_time = 0.35
	_roll_speed = 11.0 * m  # repeated rolls are shorter and slower
	_invuln = 0.35 * m
	var t := create_tween()
	t.tween_property(visual, "scale", Vector3(1.0, 0.55, 1.0), 0.08)
	t.tween_interval(0.2)
	t.tween_property(visual, "scale", Vector3.ONE, 0.1)


func _use_potion() -> void:
	if Game.potions <= 0:
		Game.hud.toast("No Healing Potions")
		return
	if hp >= MAX_HP:
		Game.hud.toast("Already at full health")
		return
	Game.potions -= 1
	heal(40.0)
	Game.hud.flash(Color(0.3, 1.0, 0.4, 0.25), 0.5)
	Game.state_changed.emit()
	action_performed.emit("use_item")


func _consult_relic() -> void:
	if not Game.has_relic:
		return
	action_performed.emit("relic")
	if Game.objective_pos == null:
		Game.hud.whisper("The relic is silent.", 1.5)
		return
	var to: Vector3 = Game.objective_pos - global_position
	to.y = 0.0
	var dir := to.normalized()
	# A wisp drifts off toward the goal: general direction, not a waypoint.
	var wisp := Node3D.new()
	get_parent().add_child(wisp)
	wisp.global_position = global_position + Vector3(0, 1.4, 0) + dir * 0.6
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	mi.mesh = sm
	mi.material_override = Build.mat(Color(0.5, 0.95, 1.0), 4.0, true)
	wisp.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 0.95, 1.0)
	l.light_energy = 2.0
	l.omni_range = 4.0
	wisp.add_child(l)
	var dist := minf(14.0, to.length())
	var t := wisp.create_tween()
	t.tween_property(wisp, "global_position", wisp.global_position + dir * dist + Vector3(0, 0.6, 0), 2.2).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(l, "light_energy", 0.0, 2.2).set_ease(Tween.EASE_IN)
	t.tween_callback(wisp.queue_free)
	Game.hud.whisper("The relic hums, pulling %s." % _compass(dir), 2.0, Game.hud.CYAN)


static func _compass(dir: Vector3) -> String:
	# North is -Z.
	var a := fposmod(rad_to_deg(atan2(dir.x, -dir.z)), 360.0)
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return names[int(round(a / 45.0)) % 8]


func _die() -> void:
	Game.stats["deaths"] += 1
	died.emit()
	_respawn("You collapse... and wake again where you last found your footing.")


func _respawn(msg: String) -> void:
	_respawning = true
	Game.lock()
	await Game.hud.fade_to(1.0, 0.7)
	hp = MAX_HP
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	global_position = Game.checkpoint
	set_facing(Game.checkpoint_yaw)
	await get_tree().create_timer(0.3).timeout
	Game.hud.fade_to(0.0, 0.7)
	Game.hud.whisper(msg, 2.5)
	Game.unlock()
	_respawning = false
