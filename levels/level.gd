class_name Level
extends Node3D
## Shared helpers for prologue levels.

var player: Player


func spawn_player(pos: Vector3, yaw_deg := 0.0) -> Player:
	player = Player.new()
	player.position = pos
	add_child(player)
	player.set_facing(deg_to_rad(yaw_deg))
	Game.set_checkpoint(pos, deg_to_rad(yaw_deg))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return player


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Point a dedicated cutscene camera and make it current.
func cutscene_camera(from: Vector3, look_at_pos: Vector3) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 2500.0
	add_child(cam)
	cam.global_position = from
	cam.look_at(look_at_pos)
	cam.current = true
	return cam


func move_camera(cam: Camera3D, to: Vector3, look_at_pos: Vector3, duration: float) -> void:
	var target := Transform3D(Basis(), to).looking_at(look_at_pos)
	var t := create_tween()
	t.tween_property(cam, "global_transform", target, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished


func end_cutscene(cam: Camera3D) -> void:
	if player:
		player.camera.current = true
	if cam:
		cam.queue_free()
	Game.cutscene = false


## Jitter a camera's offsets for `duration` seconds (works on cutscene cameras).
func shake_camera(cam: Camera3D, amount: float, duration := 0.6) -> void:
	var t := 0.0
	while t < duration and is_instance_valid(cam):
		var k := amount * (1.0 - t / duration)
		cam.h_offset = randf_range(-1.0, 1.0) * k * 0.25
		cam.v_offset = randf_range(-1.0, 1.0) * k * 0.25
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(cam):
		cam.h_offset = 0.0
		cam.v_offset = 0.0
