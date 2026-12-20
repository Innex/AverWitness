class_name EssenceOrb
extends Area3D
## Essence released by the fallen. Drifts to the player, refills healing.

var _vel := Vector3.ZERO
var _age := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = Build.LAYER_PLAYER
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.4
	cs.shape = s
	add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	mi.mesh = sm
	mi.material_override = Build.mat(Color(0.95, 0.85, 0.5), 4.0, true)
	add_child(mi)
	_vel = Vector3(randf_range(-2, 2), randf_range(3, 5), randf_range(-2, 2))
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	_age += delta
	var p := Game.player
	if _age > 0.6 and p and global_position.distance_to(p.global_position) < 6.0:
		var target := p.global_position + Vector3(0, 1.0, 0)
		_vel = _vel.lerp((target - global_position).normalized() * 9.0, 6.0 * delta)
	else:
		_vel = _vel.lerp(Vector3(0, sin(_age * 3.0) * 0.3, 0), 3.0 * delta)
	global_position += _vel * delta
	if _age > 0.5 and p and global_position.distance_to(p.global_position + Vector3(0, 1.0, 0)) < 0.7:
		_collect()


func _on_body(b: Node3D) -> void:
	if b.is_in_group("player") and _age > 0.5:
		_collect()


func _collect() -> void:
	if is_queued_for_deletion():
		return
	Game.add_essence(1)
	queue_free()
