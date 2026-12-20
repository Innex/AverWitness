extends CanvasLayer
## All on-screen UI, built in code: health, potions/essence, objective, hints,
## interaction prompt, dialogue box, whispers, chapter cards, fades and pause.

signal _advance

const CYAN := Color(0.55, 0.95, 1.0)

var gameplay: Control
var health_bar: ProgressBar
var essence_bar: ProgressBar
var stats_label: Label
var potion_label: Label
var essence_label: Label
var relic_slot: Control
var objective_label: Label
var prompt_label: Label
var hint_panel: PanelContainer
var hint_label: RichTextLabel
var toast_label: Label
var fatigue_label: Label
var dialogue_panel: PanelContainer
var speaker_label: Label
var dialogue_text: RichTextLabel
var continue_label: Label
var whisper_label: Label
var chapter_title: Label
var chapter_sub: Label
var tint_rect: ColorRect
var flash_rect: ColorRect
var fade_rect: ColorRect
var pause_panel: PanelContainer
var card_panel: PanelContainer
var card_title: Label
var card_body: Label

var in_dialogue := false
var _awaiting_card := false
var _typing: Tween
var _tweens := {}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	Game.state_changed.connect(refresh)


func _process(_delta: float) -> void:
	gameplay.visible = Game.player != null and not Game.cutscene
	if Game.player:
		health_bar.max_value = Player.MAX_HP
		health_bar.value = lerpf(health_bar.value, Game.player.hp, 0.2)


func refresh() -> void:
	potion_label.text = "%d/%d" % [Game.potions, Game.max_potions]
	essence_label.text = str(Game.essence)
	relic_slot.visible = Game.has_relic
	stats_label.text = ""
	essence_bar.value = Game.essence_progress()


## Icon from assets/icons (game-icons.net, CC BY 3.0), tinted.
static func icon(name: String, color := Color.WHITE, size := 26) -> TextureRect:
	var t := TextureRect.new()
	var path := "res://assets/icons/%s.svg" % name
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _slot(parent: Control, icon_name: String, color: Color, text := "") -> Label:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(icon(icon_name, color, 24))
	var l := _label(16, Color(0.92, 0.9, 0.85))
	l.text = text
	hb.add_child(l)
	parent.add_child(hb)
	return l


# --- Building --------------------------------------------------------------

static func _place(c: Control, a: Array, o: Array) -> void:
	c.anchor_left = a[0]
	c.anchor_top = a[1]
	c.anchor_right = a[2]
	c.anchor_bottom = a[3]
	c.offset_left = o[0]
	c.offset_top = o[1]
	c.offset_right = o[2]
	c.offset_bottom = o[3]


static func _style(bg: Color, radius := 6, margin := 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


static func _label(size: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.55), 3, 0))
	b.add_theme_stylebox_override("fill", _style(fill, 3, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _full_rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(r, [0, 0, 1, 1], [0, 0, 0, 0])
	add_child(r)
	return r


func _build() -> void:
	tint_rect = _full_rect(Color(0.3, 0.8, 1.0, 0.0))

	gameplay = Control.new()
	gameplay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(gameplay, [0, 0, 1, 1], [0, 0, 0, 0])
	add_child(gameplay)

	var heart := icon("health", Color(0.85, 0.2, 0.2), 28)
	_place(heart, [0, 0, 0, 0], [20, 16, 48, 44])
	gameplay.add_child(heart)
	health_bar = _bar(Color(0.72, 0.12, 0.12))
	_place(health_bar, [0, 0, 0, 0], [54, 22, 334, 38])
	gameplay.add_child(health_bar)
	essence_bar = _bar(Color(0.95, 0.82, 0.45))
	essence_bar.max_value = 1.0
	essence_bar.step = 0.0
	essence_bar.tooltip_text = "Essence toward the next potion"
	_place(essence_bar, [0, 0, 0, 0], [54, 42, 234, 47])
	gameplay.add_child(essence_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(row, [0, 0, 0, 0], [22, 54, 600, 84])
	gameplay.add_child(row)
	potion_label = _slot(row, "potion", Color(0.95, 0.35, 0.35))
	essence_label = _slot(row, "essence", Color(0.95, 0.82, 0.45))
	var relic_label := _slot(row, "relic", CYAN, "R")
	relic_slot = relic_label.get_parent()
	stats_label = _label(15, Color(0.92, 0.9, 0.85))
	gameplay.add_child(stats_label)

	objective_label = _label(18, Color(0.95, 0.88, 0.62), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(objective_label, [1, 0, 1, 0], [-640, 22, -24, 48])
	gameplay.add_child(objective_label)

	fatigue_label = _label(20, Color(1.0, 0.6, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
	_place(fatigue_label, [0.5, 0.5, 0.5, 0.5], [-300, 70, 300, 100])
	fatigue_label.modulate.a = 0.0
	gameplay.add_child(fatigue_label)

	toast_label = _label(20, Color(0.95, 0.85, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	_place(toast_label, [0.5, 0.5, 0.5, 0.5], [-400, 110, 400, 140])
	toast_label.modulate.a = 0.0
	gameplay.add_child(toast_label)

	prompt_label = _label(22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_place(prompt_label, [0.5, 1, 0.5, 1], [-400, -90, 400, -58])
	gameplay.add_child(prompt_label)

	# Hints sit outside `gameplay` so they can show during cutscenes too.
	hint_panel = PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.08, 0.75)))
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hint_panel, [0.5, 0, 0.5, 0], [-330, 70, 330, 70])
	hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_label = RichTextLabel.new()
	hint_label.bbcode_enabled = true
	hint_label.fit_content = true
	hint_label.scroll_active = false
	hint_label.add_theme_font_size_override("normal_font_size", 18)
	hint_label.add_theme_font_size_override("bold_font_size", 18)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_child(hint_label)
	hint_panel.visible = false
	add_child(hint_panel)

	whisper_label = _label(26, Color(0.85, 0.9, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	whisper_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(whisper_label, [0.5, 0.62, 0.5, 0.62], [-480, 0, 480, 80])
	whisper_label.modulate.a = 0.0
	add_child(whisper_label)

	dialogue_panel = PanelContainer.new()
	dialogue_panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.04, 0.06, 0.88), 8, 18))
	_place(dialogue_panel, [0.5, 1, 0.5, 1], [-460, -210, 460, -30])
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	dialogue_panel.add_child(vb)
	speaker_label = _label(20, Color(0.95, 0.82, 0.5))
	vb.add_child(speaker_label)
	dialogue_text = RichTextLabel.new()
	dialogue_text.bbcode_enabled = true
	dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialogue_text.scroll_active = false
	dialogue_text.add_theme_font_size_override("normal_font_size", 20)
	dialogue_text.add_theme_font_size_override("italics_font_size", 20)
	vb.add_child(dialogue_text)
	continue_label = _label(14, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_RIGHT)
	continue_label.text = "[E] / Click  continue"
	vb.add_child(continue_label)
	dialogue_panel.visible = false
	add_child(dialogue_panel)

	chapter_title = _label(54, Color(0.95, 0.92, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_place(chapter_title, [0, 0.38, 1, 0.38], [0, -40, 0, 30])
	chapter_title.modulate.a = 0.0
	add_child(chapter_title)
	chapter_sub = _label(22, Color(0.8, 0.78, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
	_place(chapter_sub, [0, 0.38, 1, 0.38], [0, 36, 0, 70])
	chapter_sub.modulate.a = 0.0
	add_child(chapter_sub)

	card_panel = PanelContainer.new()
	card_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.02, 0.03, 0.96), 0, 40))
	_place(card_panel, [0, 0, 1, 1], [0, 0, 0, 0])
	var cvb := VBoxContainer.new()
	cvb.alignment = BoxContainer.ALIGNMENT_CENTER
	cvb.add_theme_constant_override("separation", 24)
	card_panel.add_child(cvb)
	card_title = _label(48, Color(0.95, 0.92, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	cvb.add_child(card_title)
	card_body = _label(20, Color(0.8, 0.8, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
	card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cvb.add_child(card_body)
	card_panel.visible = false
	add_child(card_panel)

	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.8), 0, 60))
	_place(pause_panel, [0, 0, 1, 1], [0, 0, 0, 0])
	var pl := _label(20, Color(0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.text = "PAUSED\n\n" + controls_text() + "\n\nEsc / Start to resume"
	pause_panel.add_child(pl)
	pause_panel.visible = false
	add_child(pause_panel)

	flash_rect = _full_rect(Color(1, 1, 1, 0))
	fade_rect = _full_rect(Color(0, 0, 0, 0))
	move_child(card_panel, -1)  # end cards draw above fades
	refresh()


static func controls_text() -> String:
	return "WASD  Move        Shift  Run        Mouse / Arrows  Camera\n" \
		+ "Left Click / J  Light attack        Right Click / K  Heavy attack\n" \
		+ "Space  Roll        E  Interact        Q  Drink potion        R  Consult the Relic"


# --- Helpers ---------------------------------------------------------------

func _tween(key: String) -> Tween:
	if _tweens.has(key) and _tweens[key]:
		(_tweens[key] as Tween).kill()
	var t := create_tween()
	_tweens[key] = t
	return t


func reset_transient() -> void:
	hint_panel.visible = false
	prompt_label.text = ""
	objective_label.text = ""
	whisper_label.modulate.a = 0.0
	tint_rect.color.a = 0.0
	flash_rect.color.a = 0.0
	chapter_title.modulate.a = 0.0
	chapter_sub.modulate.a = 0.0
	card_panel.visible = false
	pause_panel.visible = false


func set_prompt(text: String) -> void:
	prompt_label.text = text


func set_objective(text: String) -> void:
	objective_label.text = ("◆  " + text) if text != "" else ""


## Show a tutorial hint. duration <= 0 keeps it until replaced or cleared.
func hint(text: String, duration := 7.0) -> void:
	hint_label.text = "[center]" + text + "[/center]"
	hint_panel.visible = true
	hint_panel.modulate.a = 1.0
	if _tweens.has("hint") and _tweens["hint"]:
		(_tweens["hint"] as Tween).kill()
	if duration > 0.0:
		var t := _tween("hint")
		t.tween_interval(duration)
		t.tween_property(hint_panel, "modulate:a", 0.0, 0.6)
		t.tween_callback(func() -> void: hint_panel.visible = false)


func clear_hint() -> void:
	hint_panel.visible = false


func toast(text: String) -> void:
	toast_label.text = text
	var t := _tween("toast")
	t.tween_property(toast_label, "modulate:a", 1.0, 0.2)
	t.tween_interval(2.2)
	t.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func show_fatigue(mult: float) -> void:
	fatigue_label.text = "Repetitive — x%.2f  (vary your moves)" % mult
	var t := _tween("fatigue")
	fatigue_label.modulate.a = 1.0
	t.tween_interval(0.9)
	t.tween_property(fatigue_label, "modulate:a", 0.0, 0.5)


## Inner voice / echo subtitles. Await it to wait until it has faded.
func whisper(text: String, duration := 3.0, color := Color(0.85, 0.9, 0.95)) -> void:
	whisper_label.text = text
	whisper_label.add_theme_color_override("font_color", color)
	var t := _tween("whisper")
	t.tween_property(whisper_label, "modulate:a", 1.0, 0.5)
	t.tween_interval(duration)
	t.tween_property(whisper_label, "modulate:a", 0.0, 0.7)
	await t.finished


func chapter(title: String, sub := "", duration := 3.5) -> void:
	chapter_title.text = title
	chapter_sub.text = sub
	var t := _tween("chapter")
	t.set_parallel(true)
	t.tween_property(chapter_title, "modulate:a", 1.0, 1.0)
	t.tween_property(chapter_sub, "modulate:a", 1.0, 1.0).set_delay(0.4)
	t.chain().tween_interval(duration)
	t.chain().set_parallel(true)
	t.tween_property(chapter_title, "modulate:a", 0.0, 1.0)
	t.tween_property(chapter_sub, "modulate:a", 0.0, 1.0)
	await t.finished


func fade_to(alpha: float, duration := 0.8, color := Color.BLACK) -> void:
	fade_rect.color = Color(color.r, color.g, color.b, fade_rect.color.a)
	var t := _tween("fade")
	t.tween_property(fade_rect, "color:a", alpha, duration)
	await t.finished


func flash(color := Color.WHITE, duration := 0.35) -> void:
	flash_rect.color = color
	var t := _tween("flash")
	t.tween_property(flash_rect, "color:a", 0.0, duration)


func set_tint(color: Color, duration := 1.0) -> void:
	var t := _tween("tint")
	t.tween_property(tint_rect, "color", color, duration)


func show_pause(p: bool) -> void:
	pause_panel.visible = p


# --- Dialogue --------------------------------------------------------------

## Show lines one at a time; await this to block until the player reads them all.
func dialogue(speaker: String, lines: Array, color := Color(0.95, 0.82, 0.5)) -> void:
	if in_dialogue:
		return
	in_dialogue = true
	Game.lock()
	prompt_label.text = ""
	speaker_label.text = speaker
	speaker_label.add_theme_color_override("font_color", color)
	dialogue_panel.visible = true
	for line in lines:
		dialogue_text.text = line
		dialogue_text.visible_ratio = 0.0
		_typing = create_tween()
		_typing.tween_property(dialogue_text, "visible_ratio", 1.0, maxf(0.2, String(line).length() * 0.018))
		await _advance
	dialogue_panel.visible = false
	in_dialogue = false
	Game.unlock()


## Full-screen card; await until the player presses continue.
func end_card(title: String, body: String) -> void:
	card_title.text = title
	card_body.text = body
	card_panel.visible = true
	card_panel.modulate.a = 0.0
	var t := _tween("card")
	t.tween_property(card_panel, "modulate:a", 1.0, 1.0)
	await t.finished
	_awaiting_card = true
	await _advance
	_awaiting_card = false
	card_panel.visible = false


func _input(event: InputEvent) -> void:
	if not (in_dialogue or _awaiting_card):
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack_light") \
			or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if in_dialogue and dialogue_text.visible_ratio < 1.0:
			_typing.kill()
			dialogue_text.visible_ratio = 1.0
		else:
			_advance.emit()
