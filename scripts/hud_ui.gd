class_name HudUI
extends CanvasLayer

signal play_pressed
signal restart_pressed
signal full_reset_pressed
signal mute_pressed
signal touch_move_changed(dir: float)
signal touch_jump_pressed
signal touch_jump_released

var root_ctrl: Control
var hud_bar: Control
var title_overlay: Control
var win_overlay: Control
var credits_overlay: Control
var touch_layer: Control

var lbl_deaths: Label
var lbl_timer: Label
var lbl_coins: Label
var lbl_best: Label
var lbl_toast: Label
var btn_mute: Button
var btn_touch_toggle: Button
var lbl_win_stats: Label
var lbl_credits_body: RichTextLabel

var pad_left: Panel
var pad_right: Panel
var pad_jump: Panel

var touch_controls_on: bool = false
var _is_playing: bool = false
var _toast_timer: float = 0.0
var _active_fingers: Dictionary = {} # finger_idx -> "left" | "right" | "jump"

func _ready() -> void:
	touch_controls_on = DisplayServer.is_touchscreen_available()
	_build_ui()
	_refresh_touch_visibility()

func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# --- TOP HUD ---
	hud_bar = Control.new()
	hud_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_bar.custom_minimum_size = Vector2(0, 64)
	hud_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(hud_bar)

	var left_stats := HBoxContainer.new()
	left_stats.position = Vector2(18, 12)
	left_stats.add_theme_constant_override("separation", 18)
	left_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_bar.add_child(left_stats)

	lbl_deaths = _make_hud_label("DEATHS: 0", Color(1.0, 0.48, 0.48))
	lbl_timer = _make_hud_label("0.0s", Color(1.0, 1.0, 1.0))
	lbl_coins = _make_hud_label("COINS: 0/5", Color(1.0, 0.85, 0.25))
	lbl_best = _make_hud_label("BEST: --", Color(0.55, 0.90, 1.0))
	left_stats.add_child(lbl_deaths)
	left_stats.add_child(lbl_timer)
	left_stats.add_child(lbl_coins)
	left_stats.add_child(lbl_best)

	var right_btns := HBoxContainer.new()
	right_btns.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_btns.offset_left = -280
	right_btns.offset_right = -16
	right_btns.offset_top = 10
	right_btns.offset_bottom = 52
	right_btns.alignment = BoxContainer.ALIGNMENT_END
	right_btns.add_theme_constant_override("separation", 8)
	hud_bar.add_child(right_btns)

	btn_touch_toggle = _make_small_btn("TOUCH", func():
		touch_controls_on = not touch_controls_on
		_clear_touches()
		_refresh_touch_visibility()
	)
	var btn_retry := _make_small_btn("RETRY", func(): restart_pressed.emit())
	btn_mute = _make_small_btn("SFX", func(): mute_pressed.emit())
	var btn_cred := _make_small_btn("INFO", func(): credits_overlay.visible = true)
	right_btns.add_child(btn_touch_toggle)
	right_btns.add_child(btn_retry)
	right_btns.add_child(btn_mute)
	right_btns.add_child(btn_cred)

	# --- TAUNT TOAST ---
	lbl_toast = Label.new()
	lbl_toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lbl_toast.offset_top = 74
	lbl_toast.offset_bottom = 122
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_font_size_override("font_size", 28)
	lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.94, 0.35))
	lbl_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14))
	lbl_toast.add_theme_constant_override("outline_size", 8)
	lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_toast.visible = false
	root_ctrl.add_child(lbl_toast)

	# --- MULTI-TOUCH CONTROLS ---
	touch_layer = Control.new()
	touch_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(touch_layer)

	pad_left = _make_touch_pad("◀")
	pad_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pad_left.offset_left = 20
	pad_left.offset_right = 112
	pad_left.offset_top = -114
	pad_left.offset_bottom = -22
	touch_layer.add_child(pad_left)

	pad_right = _make_touch_pad("▶")
	pad_right.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pad_right.offset_left = 128
	pad_right.offset_right = 220
	pad_right.offset_top = -114
	pad_right.offset_bottom = -22
	touch_layer.add_child(pad_right)

	pad_jump = _make_touch_pad("JUMP", Color(0.95, 0.32, 0.34, 0.50))
	pad_jump.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pad_jump.offset_left = -150
	pad_jump.offset_right = -24
	pad_jump.offset_top = -132
	pad_jump.offset_bottom = -22
	touch_layer.add_child(pad_jump)

	# --- TITLE OVERLAY ---
	title_overlay = _make_dim_panel()
	var tbox := VBoxContainer.new()
	tbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tbox.add_theme_constant_override("separation", 16)
	tbox.set_anchors_preset(Control.PRESET_CENTER)
	tbox.offset_left = -280
	tbox.offset_right = 280
	tbox.offset_top = -180
	tbox.offset_bottom = 180
	title_overlay.add_child(tbox)

	var title_lbl := Label.new()
	title_lbl.text = "TRUST ISSUES"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 58)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.2))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.1, 0.18))
	title_lbl.add_theme_constant_override("outline_size", 12)
	tbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "LEVEL 1  •  TOTALLY FAIR 2.5D PLATFORMER"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 18)
	sub_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	tbox.add_child(sub_lbl)

	var play_btn := _make_big_btn("PLAY NOW", Color(0.20, 0.78, 0.44), func(): play_pressed.emit())
	tbox.add_child(play_btn)

	var cred_btn := _make_big_btn("CREDITS & CONTROLS", Color(0.24, 0.42, 0.68), func(): credits_overlay.visible = true)
	tbox.add_child(cred_btn)

	root_ctrl.add_child(title_overlay)

	# --- WIN OVERLAY ---
	win_overlay = _make_dim_panel()
	win_overlay.visible = false
	var wbox := VBoxContainer.new()
	wbox.alignment = BoxContainer.ALIGNMENT_CENTER
	wbox.add_theme_constant_override("separation", 14)
	wbox.set_anchors_preset(Control.PRESET_CENTER)
	wbox.offset_left = -260
	wbox.offset_right = 260
	wbox.offset_top = -180
	wbox.offset_bottom = 180
	win_overlay.add_child(wbox)

	var wtitle := Label.new()
	wtitle.text = "LEVEL 1 CLEARED!"
	wtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wtitle.add_theme_font_size_override("font_size", 46)
	wtitle.add_theme_color_override("font_color", Color(1.0, 0.85, 0.22))
	wbox.add_child(wtitle)

	lbl_win_stats = Label.new()
	lbl_win_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_win_stats.add_theme_font_size_override("font_size", 22)
	lbl_win_stats.add_theme_color_override("font_color", Color.WHITE)
	wbox.add_child(lbl_win_stats)

	wbox.add_child(_make_big_btn("SPEEDRUN AGAIN", Color(0.20, 0.78, 0.44), func(): full_reset_pressed.emit()))
	wbox.add_child(_make_big_btn("CREDITS", Color(0.24, 0.42, 0.68), func(): credits_overlay.visible = true))
	root_ctrl.add_child(win_overlay)

	# --- CREDITS OVERLAY ---
	credits_overlay = _make_dim_panel()
	credits_overlay.visible = false
	var cpanel := PanelContainer.new()
	cpanel.set_anchors_preset(Control.PRESET_CENTER)
	cpanel.offset_left = -310
	cpanel.offset_right = 310
	cpanel.offset_top = -220
	cpanel.offset_bottom = 220
	var cstyle := StyleBoxFlat.new()
	cstyle.bg_color = Color(0.09, 0.14, 0.23, 0.96)
	cstyle.corner_radius_top_left = 14
	cstyle.corner_radius_top_right = 14
	cstyle.corner_radius_bottom_left = 14
	cstyle.corner_radius_bottom_right = 14
	cstyle.content_margin_left = 20
	cstyle.content_margin_right = 20
	cstyle.content_margin_top = 18
	cstyle.content_margin_bottom = 18
	cpanel.add_theme_stylebox_override("panel", cstyle)
	credits_overlay.add_child(cpanel)

	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 12)
	cpanel.add_child(cbox)

	lbl_credits_body = RichTextLabel.new()
	lbl_credits_body.bbcode_enabled = true
	lbl_credits_body.fit_content = false
	lbl_credits_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_credits_body.add_theme_font_size_override("normal_font_size", 15)
	cbox.add_child(lbl_credits_body)

	cbox.add_child(_make_big_btn("CLOSE", Color(0.85, 0.28, 0.30), func(): credits_overlay.visible = false))
	root_ctrl.add_child(credits_overlay)

func _make_hud_label(txt: String, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _make_small_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	return b

func _make_big_btn(txt: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(260, 52)
	b.add_theme_font_size_override("font_size", 20)
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.corner_radius_top_left = 10
	st.corner_radius_top_right = 10
	st.corner_radius_bottom_left = 10
	st.corner_radius_bottom_right = 10
	b.add_theme_stylebox_override("normal", st)
	b.pressed.connect(cb)
	return b

func _make_dim_panel() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.color = Color(0.05, 0.09, 0.16, 0.72)
	return r

func _make_touch_pad(txt: String, col: Color = Color(1.0, 1.0, 1.0, 0.28)) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.border_width_left = 2
	st.border_width_right = 2
	st.border_width_top = 2
	st.border_width_bottom = 2
	st.border_color = Color(1.0, 1.0, 1.0, 0.55)
	st.corner_radius_top_left = 18
	st.corner_radius_top_right = 18
	st.corner_radius_bottom_left = 18
	st.corner_radius_bottom_right = 18
	p.add_theme_stylebox_override("panel", st)

	var l := Label.new()
	l.text = txt
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p

func set_credits_text(bbcode: String) -> void:
	lbl_credits_body.text = bbcode

func set_muted(muted: bool) -> void:
	btn_mute.text = "MUTE" if muted else "SFX"

func set_mode(playing: bool, show_title: bool, show_win: bool) -> void:
	_is_playing = playing
	title_overlay.visible = show_title
	win_overlay.visible = show_win
	if not playing:
		_clear_touches()
	_refresh_touch_visibility()

func _refresh_touch_visibility() -> void:
	touch_layer.visible = touch_controls_on and _is_playing
	btn_touch_toggle.text = "TOUCH*" if touch_controls_on else "TOUCH"

func update_stats(deaths: int, elapsed: float, coins: int, best_time: float) -> void:
	lbl_deaths.text = "DEATHS: %d" % deaths
	lbl_timer.text = "%.1fs" % elapsed
	lbl_coins.text = "COINS: %d/5" % coins
	lbl_best.text = "BEST: %.1fs" % best_time if best_time > 0.0 else "BEST: --"

func show_toast(msg: String, duration: float = 2.0) -> void:
	lbl_toast.text = msg
	lbl_toast.visible = true
	_toast_timer = duration

func show_win_summary(deaths: int, elapsed: float, coins: int, best_time: float, rank: String) -> void:
	lbl_win_stats.text = "Time: %.2fs   |   Best: %.2fs\nDeaths: %d   |   Coins: %d/5\nRank: %s" % [
		elapsed, best_time, deaths, coins, rank
	]

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			lbl_toast.visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear_touches()

func _clear_touches() -> void:
	_active_fingers.clear()
	touch_move_changed.emit(0.0)
	touch_jump_released.emit()

func _hit_pad(pos: Vector2) -> String:
	if pad_left.get_global_rect().has_point(pos):
		return "left"
	if pad_right.get_global_rect().has_point(pos):
		return "right"
	if pad_jump.get_global_rect().has_point(pos):
		return "jump"
	return ""

func _apply_touch_state() -> void:
	var has_l := false
	var has_r := false
	var has_j := false
	for k in _active_fingers.keys():
		var a := String(_active_fingers[k])
		if a == "left":
			has_l = true
		elif a == "right":
			has_r = true
		elif a == "jump":
			has_j = true
	var dir := 0.0
	if has_l and not has_r:
		dir = -1.0
	elif has_r and not has_l:
		dir = 1.0
	touch_move_changed.emit(dir)
	if has_j:
		touch_jump_pressed.emit()
	else:
		touch_jump_released.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if not touch_controls_on:
			touch_controls_on = true
			_refresh_touch_visibility()
		if not _is_playing or credits_overlay.visible:
			return
		if te.pressed:
			var pad := _hit_pad(te.position)
			if pad != "":
				_active_fingers[te.index] = pad
				_apply_touch_state()
		else:
			if _active_fingers.has(te.index):
				_active_fingers.erase(te.index)
				_apply_touch_state()
	elif event is InputEventScreenDrag and _is_playing and not credits_overlay.visible:
		var de := event as InputEventScreenDrag
		if _active_fingers.has(de.index):
			var pad := _hit_pad(de.position)
			if pad == "":
				_active_fingers.erase(de.index)
			else:
				_active_fingers[de.index] = pad
			_apply_touch_state()