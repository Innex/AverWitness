extends Node
## Developer command-line hooks (pass after `--`):
##   --shot=PATH        save a screenshot after --frames frames, then quit
##   --frames=N         frames to wait (default 180)
##   --pos=X,Y,Z        teleport the player once it exists
##   --yaw=DEG          camera/player facing
##   --pitch=DEG        camera pitch
##   --give=a,b         give items (sword, relic, potion)
##   --pulse=ACTION     tap ACTION every 30 frames (scripted cutscene tests)
##   --log-scenes       print each scene change
##   --run=PATH         load a test script (absolute path ok) and add it as a node
## Example:
##   godot --path . res://levels/boat.tscn -- --shot=/tmp/boat.png --frames=200

var args := {}
var _frame := 0
var _placed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("run"):
		add_child(load(String(args["run"])).new())
	if args.has("give"):
		for item in String(args["give"]).split(","):
			Game.give(item)


var _scene := ""


func _process(_delta: float) -> void:
	_frame += 1
	if args.has("pulse"):
		var a := String(args["pulse"])
		if _frame % 30 == 0:
			Input.action_press(a)
		elif _frame % 30 == 2:
			Input.action_release(a)
	if args.has("log-scenes") and get_tree().current_scene and get_tree().current_scene.name != _scene:
		_scene = get_tree().current_scene.name
		print("scene: ", _scene, " @frame ", _frame)
	var p := Game.player
	if p and not _placed and _frame > 5:
		_placed = true
		if args.has("pos"):
			var v := String(args["pos"]).split_floats(",")
			p.global_position = Vector3(v[0], v[1], v[2])
		if args.has("yaw"):
			p.set_facing(deg_to_rad(float(args["yaw"])))
		if args.has("pitch"):
			p.cam_pitch.rotation.x = deg_to_rad(float(args["pitch"]))
		p.cam_yaw.global_position = p.global_position + Vector3(0, 1.5, 0)
	if args.has("shot") and _frame == int(args.get("frames", "180")):
		var img := get_viewport().get_texture().get_image()
		img.save_png(String(args["shot"]))
		print("saved ", args["shot"])
		get_tree().quit()
