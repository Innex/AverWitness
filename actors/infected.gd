class_name Infected
extends CharacterBody3D
## A plague-stricken crewman (stage 1–2). Shambles, chases, telegraphs a
## swipe. Light hits stagger it except mid-windup; heavy hits always do.

signal died(who: Infected)

const GRAVITY := 22.0

var stage := 1
var hp := 60.0
var speed := 2.3
var aggro_range := 10.0
var damage := 12.0
var windup_time := 0.75
var state := "idle"

var _t := 0.0
var _home := Vector3.ZERO
var _wander_target := Vector3.ZERO
var _knock := Vector3.ZERO
var _visual: Node3D
var _body_mat: StandardMaterial3D
var _arm_l: Node3D
var _arm_r: Node3D
var _base_color := Color.WHITE
var _sway := 0.0
var _windup_tween: Tween


static func create(parent: Node, pos: Vector3, stage_: int) -> Infected:
	var e := Infected.new()
	e.stage = stage_
	e.position = pos
	parent.add_child(e)
	return e


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("enemies")
	collision_layer = Build.LAYER_ENEMY
	collision_mask = Build.LAYER_WORLD | Build.LAYER_PLAYER | Build.LAYER_ENEMY
	floor_snap_length = 0.4
	if stage >= 2:
		hp = 85.0
		speed = 3.0
		damage = 16.0
		windup_time = 0.6
	_home = global_position
	_wander_target = _home
	_sway = randf() * TAU
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	add_child(cs)
	_build_visual()


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	_base_color = Color(0.5, 0.52, 0.4) if stage == 1 else Color(0.42, 0.45, 0.3)
	_body_mat = Build.mat(_base_color)
	var torso := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.32
	cm.height = 1.25
	torso.mesh = cm
	torso.material_override = _body_mat
	torso.position = Vector3(0, 0.82, 0)
	torso.rotation_degrees.x = -18.0  # hunched forward
	_visual.add_child(torso)
	var skin := Build.mat(Color(0.62, 0.62, 0.48) if stage == 1 else Color(0.5, 0.55, 0.35))
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	head.mesh = sm
	head.material_override = skin
	head.position = Vector3(0, 1.45, -0.32)
	_visual.add_child(head)
	# Glassy fever eyes.
	for x in [-0.07, 0.07]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.035
		em.height = 0.07
		eye.mesh = em
		eye.material_override = Build.mat(Color(0.9, 0.85, 0.5), 2.0, true)
		eye.position = Vector3(x, 1.48, -0.5)
		_visual.add_child(eye)
	_arm_l = _arm(Vector3(-0.38, 1.25, -0.2), skin)
	_arm_r = _arm(Vector3(0.38, 1.25, -0.2), skin)
	# Scabs / growths grow with the stage of infection.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in (4 if stage == 1 else 11):
		var b := MeshInstance3D.new()
		var bm := SphereMesh.new()
		var r := rng.randf_range(0.04, 0.09 if stage == 1 else 0.13)
		bm.radius = r
		bm.height = r * 2.0
		b.mesh = bm
		b.material_override = Build.mat(Color(0.45, 0.25, 0.2) if stage == 1 else Color(0.55, 0.5, 0.25))
		var a := rng.randf() * TAU
		b.position = Vector3(cos(a) * 0.3, rng.randf_range(0.6, 1.4), sin(a) * 0.3 - 0.1)
		_visual.add_child(b)


func _arm(shoulder: Vector3, m: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = shoulder
	pivot.rotation_degrees.x = -20.0
	_visual.add_child(pivot)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.85, 0.12)
	mi.mesh = bm
	mi.material_override = m
	mi.position.y = -0.42
	pivot.add_child(mi)
	return pivot


func _physics_process(delta: float) -> void:
	if state == "dead":
		return
	_t -= delta
	_sway += delta
	var p := Game.player
	var to_p := Vector3.ZERO
	var dist := INF
	if p and p.hp > 0.0:
		to_p = p.global_position - global_position
		to_p.y = 0.0
		dist = to_p.length()

	var move := Vector3.ZERO
	match state:
		"idle":
			var w := _wander_target - global_position
			w.y = 0.0
			if w.length() < 0.5 or _t <= 0.0:
				_wander_target = _home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
				_t = randf_range(2.0, 4.0)
			else:
				move = w.normalized() * 0.6
				_face(w, delta, 3.0)
			if dist < aggro_range:
				state = "chase"
				Build.popup(get_parent(), global_position + Vector3(0, 2.1, 0), "!", Color(1, 0.4, 0.3))
		"chase":
			if dist > aggro_range * 1.8:
				state = "idle"
			elif dist < 1.8:
				_begin_windup()
			else:
				move = to_p.normalized() * speed
				_face(to_p, delta, 8.0)
		"windup":
			_face(to_p, delta, 3.0)
			if _t <= 0.0:
				_strike(p, to_p, dist)
		"recover", "stagger":
			if _t <= 0.0:
				state = "chase"

	# Shambling sway.
	_visual.rotation.z = sin(_sway * 2.2) * 0.08
	if state != "windup":
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.35 + sin(_sway * 3.0) * 0.25, 6.0 * delta)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.35 - sin(_sway * 3.0) * 0.25, 6.0 * delta)

	velocity.x = move.x + _knock.x
	velocity.z = move.z + _knock.z
	_knock = _knock.move_toward(Vector3.ZERO, 25.0 * delta)
	velocity.y = -0.5 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()


func _face(d: Vector3, delta: float, rate: float) -> void:
	if d.length() > 0.01:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-d.x, -d.z), rate * delta)


func _begin_windup() -> void:
	state = "windup"
	_t = windup_time
	# Telegraph: arms rise, body flushes red.
	var t := create_tween().set_parallel(true)
	_windup_tween = t
	t.tween_property(_arm_l, "rotation:x", deg_to_rad(-160), windup_time * 0.8)
	t.tween_property(_arm_r, "rotation:x", deg_to_rad(-160), windup_time * 0.8)
	t.tween_property(_body_mat, "albedo_color", Color(0.8, 0.3, 0.2), windup_time * 0.8)


func _strike(p: Player, to_p: Vector3, dist: float) -> void:
	state = "recover"
	_t = 0.9
	var fwd := -_visual.global_transform.basis.z
	var t := create_tween().set_parallel(true)
	t.tween_property(_arm_l, "rotation:x", deg_to_rad(-30), 0.1)
	t.tween_property(_arm_r, "rotation:x", deg_to_rad(-30), 0.1)
	t.tween_property(_body_mat, "albedo_color", _base_color, 0.4)
	_knock = fwd * 5.0  # lunge
	if p and dist < 2.4 and fwd.dot(to_p.normalized()) > 0.4:
		p.take_damage(damage, global_position)


func take_damage(amount: float, from: Vector3, heavy: bool) -> void:
	if state == "dead":
		return
	hp -= amount
	Build.popup(get_parent(), global_position + Vector3(0, 2.0, 0), str(int(round(amount))),
			Color(1.0, 0.8, 0.3) if heavy else Color(1, 1, 0.85), 56 if heavy else 46)
	var away := global_position - from
	away.y = 0.0
	_knock = away.normalized() * (7.0 if heavy else 3.0)
	var t := create_tween()
	t.tween_property(_body_mat, "albedo_color", Color(1, 1, 1), 0.04)
	t.tween_property(_body_mat, "albedo_color", _base_color, 0.2)
	if hp <= 0.0:
		_die()
		return
	if state == "idle":
		state = "chase"
	if heavy or state != "windup":
		if state == "windup" and _windup_tween:
			_windup_tween.kill()
			_body_mat.albedo_color = _base_color
		state = "stagger"
		_t = 0.5 if heavy else 0.22
		_arm_l.rotation.x = deg_to_rad(-20)
		_arm_r.rotation.x = deg_to_rad(-20)


func _die() -> void:
	state = "dead"
	set_deferred("collision_layer", 0)
	Game.stats["kills"] += 1
	died.emit(self)
	for i in 3:
		var orb := EssenceOrb.new()
		get_parent().add_child(orb)
		orb.global_position = global_position + Vector3(0, 1.0, 0)
	var t := create_tween()
	t.tween_property(_visual, "rotation:x", deg_to_rad(80), 0.5).set_trans(Tween.TRANS_BOUNCE)
	t.tween_interval(1.5)
	t.tween_property(self, "position:y", position.y - 1.2, 1.5)
	t.tween_callback(queue_free)
