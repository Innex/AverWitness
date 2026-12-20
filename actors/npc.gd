class_name NPC
extends StaticBody3D
## A talkable character. Levels set `lines` and await `talked`.

signal talked

var display_name := "Stranger"
var color := Color(0.4, 0.35, 0.3)
var hat_color := Color(0, 0, 0, 0)
var lines: Array = []
var interactable: Interactable
var visual: Node3D


static func create(parent: Node, name_: String, pos: Vector3, yaw_deg: float, col: Color, hat := Color(0, 0, 0, 0)) -> NPC:
	var n := NPC.new()
	n.display_name = name_
	n.color = col
	n.hat_color = hat
	n.position = pos
	parent.add_child(n)
	n.visual.rotation_degrees.y = yaw_deg
	return n


func _ready() -> void:
	collision_layer = Build.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

	visual = Node3D.new()
	add_child(visual)
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.32
	cm.height = 1.3
	body.mesh = cm
	body.material_override = Build.mat(color)
	body.position.y = 0.85
	visual.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.19
	sm.height = 0.38
	head.mesh = sm
	head.material_override = Build.mat(Color(0.8, 0.62, 0.5))
	head.position.y = 1.68
	visual.add_child(head)
	var nose := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.06, 0.08, 0.08)
	nose.mesh = nm
	nose.material_override = head.material_override
	nose.position = Vector3(0, 1.66, -0.2)
	visual.add_child(nose)
	if hat_color.a > 0.0:
		Build.cylinder(visual, 0.3, 0.05, Vector3(0, 1.82, 0), hat_color, false)
		Build.cylinder(visual, 0.17, 0.2, Vector3(0, 1.92, 0), hat_color, false)

	var label := Label3D.new()
	label.text = display_name
	label.font_size = 36
	label.outline_size = 8
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.25
	label.modulate = Color(1, 0.92, 0.7)
	add_child(label)

	interactable = Interactable.new()
	interactable.prompt = "Talk to " + display_name
	interactable.radius = 1.6
	interactable.position.y = 1.0
	add_child(interactable)
	interactable.interacted.connect(_on_interact)


func face(target: Vector3) -> void:
	var d := target - global_position
	d.y = 0.0
	if d.length() > 0.01:
		var t := create_tween()
		t.tween_property(visual, "rotation:y", visual.rotation.y + angle_difference(visual.rotation.y, atan2(-d.x, -d.z)), 0.25)


func say(new_lines: Array) -> void:
	await Game.hud.dialogue(display_name, new_lines)


func _on_interact(p: Node) -> void:
	face((p as Node3D).global_position)
	if lines.is_empty():
		return
	await say(lines)
	talked.emit()
