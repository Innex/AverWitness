class_name TrainingDummy
extends CharacterBody3D
## A hanging straw sack. Shows damage numbers so diminishing returns are visible.

signal hit(damage: float, heavy: bool)

var _visual: Node3D


func _ready() -> void:
	add_to_group("damageable")
	collision_layer = Build.LAYER_ENEMY
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.4
	s.height = 1.8
	cs.shape = s
	cs.position.y = 0.9
	add_child(cs)
	Build.box(self, Vector3(0.12, 2.6, 0.12), Vector3(0, 1.3, 0.5), Color(0.3, 0.22, 0.14), false)
	Build.box(self, Vector3(0.12, 0.12, 0.7), Vector3(0, 2.55, 0.2), Color(0.3, 0.22, 0.14), false)
	_visual = Node3D.new()
	_visual.position.y = 2.5
	add_child(_visual)
	Build.cylinder(_visual, 0.38, 1.4, Vector3(0, -1.0, 0), Color(0.72, 0.6, 0.35), false, 0.3)
	Build.box(_visual, Vector3(0.02, 0.3, 0.02), Vector3(0, -0.15, 0), Color(0.5, 0.45, 0.35), false)


func take_damage(amount: float, from: Vector3, heavy: bool) -> void:
	var c := Color(1.0, 0.95, 0.6) if amount >= 19.9 else Color(1.0, 0.55, 0.3)
	if heavy:
		c = Color(1.0, 0.8, 0.3)
	Build.popup(get_parent(), global_position + Vector3(0, 2.0, 0), str(int(round(amount))), c, 56 if heavy else 48)
	var away := (global_position - from)
	away.y = 0
	var sw := 0.5 if heavy else 0.3
	var axis := away.normalized().cross(Vector3.UP)
	var t := create_tween()
	t.tween_property(_visual, "rotation", -axis * sw, 0.1)
	t.tween_property(_visual, "rotation", axis * sw * 0.5, 0.25)
	t.tween_property(_visual, "rotation", Vector3.ZERO, 0.3)
	hit.emit(amount, heavy)
