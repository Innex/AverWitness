class_name Interactable
extends Area3D
## Anything the player can press Interact on. The player shows `prompt` when
## this is the closest enabled interactable in range.

signal interacted(player: Node)

@export var prompt := "Interact"
@export var enabled := true
@export var radius := 1.2


func _ready() -> void:
	collision_layer = Build.LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	monitorable = true
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	cs.shape = s
	add_child(cs)


func interact(player: Node) -> void:
	if enabled:
		interacted.emit(player)
