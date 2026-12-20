class_name Pickup
extends Node3D
## A floating item that is collected with Interact.

signal picked_up(item: String)

@export var item := "potion"
@export var label := "Healing Potion"

var _visual: Node3D
var _t := 0.0


func _ready() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	match item:
		"sword":
			Build.box(_visual, Vector3(0.07, 0.07, 1.0), Vector3(0, 0, -0.2), Color(0.75, 0.76, 0.8), false)
			Build.box(_visual, Vector3(0.36, 0.07, 0.07), Vector3(0, 0, 0.3), Color(0.35, 0.25, 0.15), false)
			Build.box(_visual, Vector3(0.06, 0.06, 0.25), Vector3(0, 0, 0.45), Color(0.3, 0.2, 0.12), false)
			_visual.rotation_degrees = Vector3(0, 45, 0)
		"potion":
			var b := Build.cylinder(_visual, 0.11, 0.24, Vector3.ZERO, Color(0.85, 0.15, 0.2), false)
			(b.get_child(0) as MeshInstance3D).material_override = Build.mat(Color(0.9, 0.15, 0.2), 1.2)
			Build.cylinder(_visual, 0.04, 0.1, Vector3(0, 0.16, 0), Color(0.5, 0.4, 0.3), false)
		"relic":
			var r := Build.sphere(_visual, 0.18, Vector3.ZERO, Color(0.45, 0.95, 1.0), false, Vector3(0.8, 1.4, 0.8))
			(r.get_child(0) as MeshInstance3D).material_override = Build.mat(Color(0.45, 0.95, 1.0), 3.0)
			var l := OmniLight3D.new()
			l.light_color = Color(0.45, 0.95, 1.0)
			l.light_energy = 1.5
			l.omni_range = 4.0
			_visual.add_child(l)
		_:
			Build.box(_visual, Vector3(0.3, 0.02, 0.4), Vector3.ZERO, Color(0.9, 0.85, 0.7), false)
	var i := Interactable.new()
	i.prompt = "Take " + label
	i.radius = 1.3
	add_child(i)
	i.interacted.connect(_on_interact)


func _process(delta: float) -> void:
	_t += delta
	_visual.position.y = sin(_t * 2.0) * 0.06
	_visual.rotation.y += delta * 0.8


func _on_interact(_p: Node) -> void:
	Game.give(item)
	picked_up.emit(item)
	queue_free()
