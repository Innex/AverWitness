extends Control
## Title screen.

var _started := false
var _prompt: Label
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.035, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	add_child(vb)
	var title := _label("AVER", 96, Color(0.92, 0.9, 0.84))
	vb.add_child(title)
	vb.add_child(_label("( W I T N E S S )", 26, Color(0.55, 0.95, 1.0)))
	vb.add_child(_label(" ", 30, Color.WHITE))
	vb.add_child(_label("Prologue — greybox build", 18, Color(0.55, 0.55, 0.55)))
	_prompt = _label("Press Enter or click to begin", 22, Color(0.9, 0.85, 0.7))
	vb.add_child(_prompt)
	vb.add_child(_label(" ", 30, Color.WHITE))
	vb.add_child(_label(Game.hud.controls_text(), 15, Color(0.6, 0.6, 0.6)))
	Game.hud.fade_to(0.0, 1.0)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _process(delta: float) -> void:
	_t += delta
	_prompt.modulate.a = 0.55 + 0.45 * sin(_t * 2.5)


func _input(event: InputEvent) -> void:
	if _started:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed) \
			or event.is_action_pressed("interact"):
		_started = true
		Game.new_game()
		Game.goto("dock")
