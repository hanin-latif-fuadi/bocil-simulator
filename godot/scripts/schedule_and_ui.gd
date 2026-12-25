class_name ScheduleAndUI
extends CanvasLayer

## Cozy Harvest-Moon-inspired wooden & warm cream UI for Bocil Simulator (Godot 4.8).
## Landscape mobile-friendly HUD with Title Screen, Virtual Joystick, Minimap Radar,
## Projected 3D Labels, Schedule Drawer, Curfew Banner, Toast, Bag, Day Summary,
## Activity Modals for all 11 village locations, and safe JSON Save/Load.

signal start_pressed
signal walk_to_requested(x: float, z: float, loc_id: String)
signal garden_changed(garden_dict: Dictionary)
signal camera_mode_toggled
signal camera_yaw_delta(delta: float)
signal zoom_delta(delta: float)
signal speed_changed(mul: float)
signal reset_requested
signal sound_toggled(enabled: bool)

const SAVE_PATH: String = "user://bocil_save.json"

# Warm village wood & cream palette
const COL_CREAM: Color = Color("#fff6e3")
const COL_CREAM_ALT: Color = Color("#f3e3c3")
const COL_WOOD: Color = Color("#5a3921")
const COL_WOOD_DARK: Color = Color("#3e2514")
const COL_TEXT: Color = Color("#3b2516")
const COL_MUTED: Color = Color("#7a5c43")
const COL_TERRACOTTA: Color = Color("#c95f3a")
const COL_TERRACOTTA_HI: Color = Color("#de734b")
const COL_TERRACOTTA_DN: Color = Color("#a84a2b")
const COL_GREEN: Color = Color("#4c8b39")
const COL_GREEN_SOFT: Color = Color("#dff0d6")
const COL_GRAY_CLOSED: Color = Color("#8f877d")
const COL_CURFEW: Color = Color("#b5372a")
const COL_ENERGY: Color = Color("#e39b28")
const COL_MOOD: Color = Color("#e0687d")

const WEEKDAYS: Array[String] = ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"]
const SELL_PRICES: Dictionary = {
	"cabai": 2500,
	"sawi": 2000,
	"ikan": 3000,
	"jambu": 1500,
	"kumbang": 4000,
	"batu": 1000,
}
const ITEM_LABELS: Dictionary = {
	"cabai": "🌶️ Cabai",
	"sawi": "🥬 Sawi",
	"ikan": "🐟 Ikan Kali",
	"jambu": "🍎 Jambu Alas",
	"kumbang": "🪲 Kumbang Tanduk",
	"batu": "🪨 Batu Kali",
	"es_lilin": "🧊 Es Lilin",
	"cilok": "🍢 Cilok",
	"ketapel": "🪃 Ketapel Kayu",
}

var _root: Control
var _labels_layer: Control
var _hud_layer: Control
var _title_overlay: Control
var _reset_title_btn: Button

# Top HUD widgets
var _day_label: Label
var _clock_label: Label
var _phase_label: Label
var _energy_bar: ProgressBar
var _mood_bar: ProgressBar
var _money_label: Label
var _speed_buttons: Dictionary = {}
var _sound_btn: Button
var _cam_btn: Button
var _curfew_banner: PanelContainer
var _curfew_label: Label

# Bottom HUD widgets
var _joystick: _JoystickControl
var _action_btn: Button
var _nearest_loc: Dictionary = {}
var _minimap: _MiniMapControl

# Drawer Jadwal Desa
var _drawer_panel: PanelContainer
var _drawer_list: VBoxContainer
var _drawer_open: bool = false
var _drawer_rows: Dictionary = {}

# Floating 3D projected label buttons
var _label_buttons: Dictionary = {}

# Toast
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

# Modals (Activity / Bag / Day Summary)
var _modal_backdrop: Control
var _modal_card: PanelContainer
var _modal_title: Label
var _modal_subtitle: Label
var _modal_body: VBoxContainer
var _modal_footer: HBoxContainer
var _modal_open: bool = false
var _active_modal_kind: String = ""
var _active_loc: Dictionary = {}
var _active_state: Dictionary = {}
var _active_callbacks: Dictionary = {}

var _sound_on: bool = true
var _is_chase_cam: bool = false
var _current_speed: float = 1.0


func _ready() -> void:
	layer = 10
	_build_ui()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
		elif _toast_timer < 0.35:
			_toast_panel.modulate.a = clampf(_toast_timer / 0.35, 0.0, 1.0)


# --- Public API ---

func get_move_input() -> Vector2:
	if _modal_open or (_title_overlay != null and _title_overlay.visible):
		return Vector2.ZERO
	if _joystick == null:
		return Vector2.ZERO
	return _joystick.output


func is_modal_open() -> bool:
	return _modal_open or (_title_overlay != null and _title_overlay.visible)


func set_title_visible(vis: bool, has_save_data: bool = false) -> void:
	if _title_overlay != null:
		_title_overlay.visible = vis
	if _hud_layer != null:
		_hud_layer.visible = not vis
	if _labels_layer != null:
		_labels_layer.visible = not vis
	if _reset_title_btn != null:
		_reset_title_btn.visible = has_save_data


func refresh_title_save_state() -> void:
	if _reset_title_btn != null:
		_reset_title_btn.visible = has_save()


func set_sound_state(enabled: bool) -> void:
	_sound_on = enabled
	if _sound_btn != null:
		_sound_btn.text = "🔊" if _sound_on else "🔇"


func set_camera_mode_label(is_chase: bool) -> void:
	_is_chase_cam = is_chase
	if _cam_btn != null:
		_cam_btn.text = "🎥 Dekat" if _is_chase_cam else "🎥 2.5D"


func show_toast(msg: String) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = msg
	_toast_panel.modulate.a = 1.0
	_toast_panel.visible = true
	_toast_timer = 2.6


func close_modal() -> void:
	_modal_open = false
	_active_modal_kind = ""
	if _modal_backdrop != null:
		_modal_backdrop.visible = false


func update_hud(state: Dictionary, nearest_loc: Dictionary, screen_labels_data: Array) -> void:
	_active_state = state
	_nearest_loc = nearest_loc

	var day: int = int(state.get("day", 1))
	var minute: float = float(state.get("minute", 360.0))
	var weekday: String = _get_weekday(day)
	var phase: String = _get_phase_name(minute)
	var energy: float = clampf(float(state.get("energy", 100.0)), 0.0, 100.0)
	var mood: float = clampf(float(state.get("mood", 80.0)), 0.0, 100.0)
	var money: int = int(state.get("money", 5000))
	var speed: float = float(state.get("speed_mul", state.get("time_speed", _current_speed)))

	_current_speed = speed
	_day_label.text = "Hari %d • %s" % [day, weekday]
	_clock_label.text = _format_clock(minute)
	_phase_label.text = phase
	_energy_bar.value = energy
	_mood_bar.value = mood
	_money_label.text = "Rp%s" % _format_rupiah(money)

	for sp_val in _speed_buttons.keys():
		var btn: Button = _speed_buttons[sp_val]
		var active: bool = absf(float(sp_val) - speed) < 0.05
		btn.add_theme_stylebox_override("normal", _make_style_btn(COL_TERRACOTTA if active else COL_CREAM_ALT, COL_WOOD, 8))
		btn.add_theme_color_override("font_color", COL_CREAM if active else COL_TEXT)

	# Curfew banner >= 17:00
	if minute >= 1020.0 and not _title_overlay.visible:
		_curfew_banner.visible = true
		if minute >= 1200.0:
			_curfew_label.text = "⚠ Malam sekali! Jam 21:30 Ibu bakal jemput pulang!"
		else:
			_curfew_label.text = "⚠ Sudah jam 5 sore! Rental PS & Sungai tutup. Yuk pulang sebelum 21:30!"
	else:
		_curfew_banner.visible = false

	# Contextual AKSI button
	if not nearest_loc.is_empty():
		var l_id: String = str(nearest_loc.get("id", ""))
		var l_name: String = str(nearest_loc.get("name", ""))
		var l_icon: String = str(nearest_loc.get("icon", "✨"))
		var is_open: bool = _is_location_open(nearest_loc, minute, day)
		_action_btn.disabled = false
		_action_btn.text = "%s\nAKSI" % l_icon
		_action_btn.tooltip_text = l_name
		var col: Color = COL_TERRACOTTA if is_open else COL_GRAY_CLOSED
		_action_btn.add_theme_stylebox_override("normal", _make_style_btn(col, COL_WOOD_DARK, 38))
		_action_btn.modulate.a = 1.0
	else:
		_action_btn.disabled = true
		_action_btn.text = "AKSI"
		_action_btn.add_theme_stylebox_override("normal", _make_style_btn(Color("#a69682"), COL_WOOD, 38))
		_action_btn.modulate.a = 0.65

	# Update minimap radar
	if _minimap != null:
		var px: float = float(state.get("player_x", -22.0))
		var pz: float = float(state.get("player_z", -6.5))
		var pyaw: float = float(state.get("player_yaw", 0.0))
		if state.has("player_pos") and state["player_pos"] is Vector3:
			var pv: Vector3 = state["player_pos"]
			px = pv.x
			pz = pv.z
		_minimap.update_data(px, pz, pyaw, minute, day, str(nearest_loc.get("id", "")))

	# Update schedule drawer open/closed badges
	if _drawer_open:
		for loc in TerrainData.LOCATIONS:
			var id_s: String = str(loc["id"])
			if _drawer_rows.has(id_s):
				var row_badge: Label = _drawer_rows[id_s]["badge"]
				var open_now: bool = _is_location_open(loc, minute, day)
				row_badge.text = "BUKA" if open_now else "TUTUP"
				row_badge.add_theme_color_override("font_color", COL_GREEN if open_now else COL_GRAY_CLOSED)

	# Floating 3D projected labels
	var hide_labels: bool = _modal_open or _title_overlay.visible
	_labels_layer.visible = not hide_labels
	if not hide_labels:
		var seen: Dictionary = {}
		for item_var in screen_labels_data:
			var item: Dictionary = item_var
			var id_s: String = str(item.get("id", ""))
			if id_s.is_empty():
				continue
			seen[id_s] = true
			var btn: Button = _label_buttons.get(id_s, null)
			if btn == null:
				continue
			var vis: bool = bool(item.get("visible", false))
			if not vis:
				btn.visible = false
				continue
			var sp: Vector2 = Vector2.ZERO
			if item.has("screen_pos") and item["screen_pos"] is Vector2:
				sp = item["screen_pos"]
			elif item.has("pos") and item["pos"] is Vector2:
				sp = item["pos"]
			var open_now: bool = bool(item.get("is_open", true))
			var icon_s: String = str(item.get("icon", ""))
			var name_s: String = str(item.get("name", id_s))
			var dot: String = "●"
			btn.text = "%s %s %s" % [dot, icon_s, name_s]
			btn.add_theme_font_size_override("font_size", 10)
			var label_sb := _make_style_panel(
				Color(1.0, 0.98, 0.93, 0.84) if open_now else Color(0.89, 0.86, 0.81, 0.72),
				Color(0.30, 0.55, 0.22, 0.82) if open_now else Color(0.55, 0.52, 0.48, 0.72),
				9, 1
			)
			label_sb.content_margin_left = 7
			label_sb.content_margin_right = 7
			label_sb.content_margin_top = 3
			label_sb.content_margin_bottom = 3
			label_sb.shadow_size = 2
			btn.add_theme_stylebox_override("normal", label_sb)
			btn.add_theme_color_override("font_color", COL_TEXT if open_now else Color("#4f4942"))
			var sz: Vector2 = btn.get_combined_minimum_size()
			btn.size = sz
			btn.position = Vector2(sp.x - sz.x * 0.5, sp.y - sz.y)
			btn.visible = true
			# Store target coordinates for tap-to-walk
			btn.set_meta("tx", float(item.get("x", 0.0)))
			btn.set_meta("tz", float(item.get("z", 0.0)))
		for id_k in _label_buttons.keys():
			if not seen.has(id_k):
				(_label_buttons[id_k] as Button).visible = false


func open_location_modal(loc: Dictionary, state: Dictionary, callbacks: Dictionary) -> void:
	_active_modal_kind = "location"
	_active_loc = loc
	_active_state = state
	_active_callbacks = callbacks
	_ensure_state_defaults(_active_state)
	_modal_open = true
	_drawer_open = false
	_drawer_panel.visible = false
	_modal_backdrop.visible = true
	_rebuild_location_modal()


func open_day_summary(day: int, forced: bool, summary_lines: Array) -> void:
	_active_modal_kind = "summary"
	_modal_open = true
	_drawer_open = false
	_drawer_panel.visible = false
	_modal_backdrop.visible = true
	_clear_modal()

	_modal_title.text = "🌙 Hari %d Selesai" % day
	if forced:
		_modal_subtitle.text = "Jam 21:30! Ibu menjemputmu pulang ke rumah karena sudah kemalaman."
	else:
		_modal_subtitle.text = "Kamu tidur nyenyak di rumah. Besok pagi mulai petualangan baru!"

	if summary_lines.is_empty():
		var empty_lbl := _make_label("Hari yang tenang di desa. Besok main lagi yuk!", 15, COL_MUTED)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_body.add_child(empty_lbl)
	else:
		for line in summary_lines:
			var l := _make_label("• %s" % str(line), 15, COL_TEXT)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_modal_body.add_child(l)

	var next_btn := _make_action_button("☀ Mulai Hari %d" % (day + 1), COL_GREEN)
	next_btn.pressed.connect(func() -> void:
		_play_cb_sfx("tap")
		close_modal()
	)
	_modal_footer.add_child(next_btn)


# --- Safe Save / Load Helpers ---

static func save_game(state: Dictionary) -> bool:
	var clean: Dictionary = {
		"version": 1,
		"day": int(state.get("day", 1)),
		"minute": float(state.get("minute", 360.0)),
		"energy": float(state.get("energy", 100.0)),
		"mood": float(state.get("mood", 80.0)),
		"money": int(state.get("money", 5000)),
		"player_x": float(state.get("player_x", -22.0)),
		"player_z": float(state.get("player_z", -6.5)),
		"player_yaw": float(state.get("player_yaw", 0.0)),
		"inventory": state.get("inventory", {}),
		"garden": state.get("garden", _default_garden()),
		"school_done_day": int(state.get("school_done_day", 0)),
		"sound_enabled": bool(state.get("sound_enabled", true)),
	}
	var json_str: String = JSON.stringify(clean, "\t")
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(json_str)
	f.close()
	return true


static func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# --- UI Construction ---

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "UIRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Layer 1: Projected 3D Labels (under HUD, above 3D world)
	_labels_layer = Control.new()
	_labels_layer.name = "ProjectedLabels"
	_labels_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_labels_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_labels_layer)

	for loc in TerrainData.LOCATIONS:
		var id_s: String = str(loc["id"])
		var btn := Button.new()
		btn.text = "%s %s" % [str(loc["icon"]), str(loc["name"])]
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_stylebox_override("normal", _make_style_panel(Color(1.0, 0.96, 0.89, 0.9), COL_WOOD, 9, 1))
		btn.add_theme_stylebox_override("hover", _make_style_panel(COL_CREAM, COL_TERRACOTTA, 9, 2))
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.visible = false
		btn.set_meta("tx", float(loc.get("ix", loc.get("x", 0.0))))
		btn.set_meta("tz", float(loc.get("iz", loc.get("z", 0.0))))
		btn.pressed.connect(func() -> void:
			var tx: float = float(btn.get_meta("tx", 0.0))
			var tz: float = float(btn.get_meta("tz", 0.0))
			walk_to_requested.emit(tx, tz, id_s)
		)
		_labels_layer.add_child(btn)
		_label_buttons[id_s] = btn

	# Layer 2: Active Gameplay HUD
	_hud_layer = Control.new()
	_hud_layer.name = "GameplayHUD"
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.visible = false
	_root.add_child(_hud_layer)

	_build_top_hud()
	_build_curfew_banner()
	_build_minimap()
	_build_drawer()
	_build_bottom_controls()
	_build_toast()
	_build_modal()

	# Layer 3: Title Screen over live 3D village
	_build_title_screen()


func _build_top_hud() -> void:
	var bar_margin := MarginContainer.new()
	bar_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_margin.add_theme_constant_override("margin_left", 8)
	bar_margin.add_theme_constant_override("margin_right", 8)
	bar_margin.add_theme_constant_override("margin_top", 6)
	bar_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(bar_margin)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 6)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_margin.add_child(top_hbox)

	var hud_bg := Color(1.0, 0.975, 0.92, 0.86)

	# Left: Time & Speed Panel
	var time_panel := PanelContainer.new()
	time_panel.add_theme_stylebox_override("panel", _make_style_panel(hud_bg, Color(0.35, 0.22, 0.13, 0.82), 11, 1))
	time_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	top_hbox.add_child(time_panel)

	var t_hbox := HBoxContainer.new()
	t_hbox.add_theme_constant_override("separation", 6)
	time_panel.add_child(t_hbox)

	var clock_vbox := VBoxContainer.new()
	clock_vbox.add_theme_constant_override("separation", -1)
	t_hbox.add_child(clock_vbox)

	_day_label = _make_label("Hari 1 • Senin", 10, COL_MUTED)
	clock_vbox.add_child(_day_label)

	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 5)
	clock_vbox.add_child(c_row)
	_clock_label = _make_label("06:00", 15, COL_WOOD_DARK)
	c_row.add_child(_clock_label)
	_phase_label = _make_label("Pagi", 11, COL_TERRACOTTA)
	c_row.add_child(_phase_label)

	var spd_hbox := HBoxContainer.new()
	spd_hbox.add_theme_constant_override("separation", 3)
	t_hbox.add_child(spd_hbox)
	var speeds: Array = [
		{"mul": 0.0, "label": "⏸", "tip": "Jeda waktu"},
		{"mul": 1.0, "label": "1×", "tip": "Santai (0.85 mnt/dtk)"},
		{"mul": 3.0, "label": "3×", "tip": "Cepat (3×)"},
		{"mul": 10.0, "label": "10×", "tip": "Ngebut (10×)"},
	]
	for sp in speeds:
		var mul_val: float = float(sp["mul"])
		var sbtn := Button.new()
		sbtn.text = str(sp["label"])
		sbtn.tooltip_text = str(sp["tip"])
		sbtn.custom_minimum_size = Vector2(30, 26)
		sbtn.add_theme_font_size_override("font_size", 10)
		sbtn.add_theme_stylebox_override("normal", _make_style_btn(Color(0.95, 0.89, 0.77, 0.88), COL_WOOD, 7))
		sbtn.add_theme_color_override("font_color", COL_TEXT)
		sbtn.pressed.connect(func() -> void:
			_current_speed = mul_val
			speed_changed.emit(mul_val)
		)
		spd_hbox.add_child(sbtn)
		_speed_buttons[mul_val] = sbtn

	# Center: Stats Panel (Energi, Mood, Uang)
	var stat_panel := PanelContainer.new()
	stat_panel.add_theme_stylebox_override("panel", _make_style_panel(hud_bg, Color(0.35, 0.22, 0.13, 0.82), 11, 1))
	stat_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	top_hbox.add_child(stat_panel)

	var s_hbox := HBoxContainer.new()
	s_hbox.add_theme_constant_override("separation", 8)
	stat_panel.add_child(s_hbox)

	_energy_bar = _add_stat_bar(s_hbox, "⚡", COL_ENERGY, 64)
	_mood_bar = _add_stat_bar(s_hbox, "❤", COL_MOOD, 64)
	_money_label = _make_label("Rp5.000", 13, Color("#2f6f2b"))
	_money_label.custom_minimum_size = Vector2(62, 0)
	s_hbox.add_child(_money_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(spacer)

	# Right: Utility buttons (Jadwal, Tas, Suara, Kamera)
	var util_hbox := HBoxContainer.new()
	util_hbox.add_theme_constant_override("separation", 5)
	util_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(util_hbox)

	var sched_btn := _make_hud_btn("📅 Jadwal")
	sched_btn.pressed.connect(func() -> void:
		_drawer_open = not _drawer_open
		_drawer_panel.visible = _drawer_open
		_play_cb_sfx("tap")
	)
	util_hbox.add_child(sched_btn)

	var bag_btn := _make_hud_btn("🎒 Tas")
	bag_btn.pressed.connect(func() -> void:
		_play_cb_sfx("tap")
		_open_bag_modal()
	)
	util_hbox.add_child(bag_btn)

	_sound_btn = _make_hud_btn("🔊")
	_sound_btn.custom_minimum_size = Vector2(36, 32)
	_sound_btn.pressed.connect(func() -> void:
		_sound_on = not _sound_on
		_sound_btn.text = "🔊" if _sound_on else "🔇"
		sound_toggled.emit(_sound_on)
	)
	util_hbox.add_child(_sound_btn)

	_cam_btn = _make_hud_btn("🎥 2.5D")
	_cam_btn.pressed.connect(func() -> void:
		_is_chase_cam = not _is_chase_cam
		_cam_btn.text = "🎥 Dekat" if _is_chase_cam else "🎥 2.5D"
		camera_mode_toggled.emit()
	)
	util_hbox.add_child(_cam_btn)


func _build_curfew_banner() -> void:
	_curfew_banner = PanelContainer.new()
	_curfew_banner.add_theme_stylebox_override("panel", _make_style_panel(Color(0.71, 0.22, 0.16, 0.90), Color("#6b1b13"), 9, 1))
	_curfew_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_curfew_banner.offset_left = -240
	_curfew_banner.offset_right = 240
	_curfew_banner.offset_top = 54
	_curfew_banner.offset_bottom = 84
	_curfew_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curfew_banner.visible = false
	_hud_layer.add_child(_curfew_banner)

	_curfew_label = _make_label("⚠ Sudah jam 5 sore! Segera pulang!", 12, COL_CREAM)
	_curfew_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_curfew_banner.add_child(_curfew_label)


func _build_minimap() -> void:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", _make_style_panel(Color(0.96, 0.93, 0.85, 0.86), Color(0.35, 0.22, 0.13, 0.82), 11, 2))
	holder.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	holder.offset_left = -120
	holder.offset_right = -8
	holder.offset_top = 50
	holder.offset_bottom = 162
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_layer.add_child(holder)

	_minimap = _MiniMapControl.new()
	_minimap.custom_minimum_size = Vector2(96, 96)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_minimap)


func _build_drawer() -> void:
	_drawer_panel = PanelContainer.new()
	_drawer_panel.add_theme_stylebox_override("panel", _make_style_panel(COL_CREAM, COL_WOOD, 14, 3))
	_drawer_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_drawer_panel.offset_left = -290
	_drawer_panel.offset_right = -142
	_drawer_panel.offset_top = 60
	_drawer_panel.offset_bottom = 440
	_drawer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_drawer_panel.visible = false
	_hud_layer.add_child(_drawer_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_drawer_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := _make_label("📅 Jadwal Desa", 14, COL_WOOD_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close_b := Button.new()
	close_b.text = "✕"
	close_b.custom_minimum_size = Vector2(26, 26)
	close_b.add_theme_stylebox_override("normal", _make_style_btn(COL_CREAM_ALT, COL_WOOD, 6))
	close_b.add_theme_color_override("font_color", COL_TEXT)
	close_b.pressed.connect(func() -> void:
		_drawer_open = false
		_drawer_panel.visible = false
	)
	hdr.add_child(close_b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_drawer_list = VBoxContainer.new()
	_drawer_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_drawer_list)

	for loc in TerrainData.LOCATIONS:
		var id_s: String = str(loc["id"])
		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.add_theme_stylebox_override("normal", _make_style_btn(COL_CREAM_ALT, Color("#b8956a"), 8))
		row_btn.add_theme_stylebox_override("hover", _make_style_btn(Color("#fce8be"), COL_TERRACOTTA, 8))
		row_btn.custom_minimum_size = Vector2(0, 44)
		row_btn.pressed.connect(func() -> void:
			_drawer_open = false
			_drawer_panel.visible = false
			walk_to_requested.emit(float(loc.get("ix", loc["x"])), float(loc.get("iz", loc["z"])), id_s)
		)
		_drawer_list.add_child(row_btn)

		var rh := HBoxContainer.new()
		rh.set_anchors_preset(Control.PRESET_FULL_RECT)
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_theme_constant_override("separation", 6)
		row_btn.add_child(rh)

		var pad := Control.new()
		pad.custom_minimum_size = Vector2(4, 0)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(pad)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_theme_constant_override("separation", 0)
		rh.add_child(info_v)

		var n_lbl := _make_label("%s %s" % [str(loc["icon"]), str(loc["name"])], 11, COL_TEXT)
		info_v.add_child(n_lbl)
		var h_lbl := _make_label(str(loc.get("hours", "")), 10, COL_MUTED)
		info_v.add_child(h_lbl)

		var badge := _make_label("BUKA", 10, COL_GREEN)
		badge.custom_minimum_size = Vector2(44, 0)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rh.add_child(badge)

		_drawer_rows[id_s] = {"button": row_btn, "badge": badge}


func _build_bottom_controls() -> void:
	# Left: Virtual Touch Joystick
	_joystick = _JoystickControl.new()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 18
	_joystick.offset_right = 152
	_joystick.offset_top = -152
	_joystick.offset_bottom = -18
	_joystick.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_layer.add_child(_joystick)

	# Right: Camera yaw + Zoom + Big contextual AKSI button
	var right_box := VBoxContainer.new()
	right_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_box.offset_left = -210
	right_box.offset_right = -16
	right_box.offset_top = -156
	right_box.offset_bottom = -16
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_theme_constant_override("separation", 8)
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(right_box)

	var cam_row := HBoxContainer.new()
	cam_row.alignment = BoxContainer.ALIGNMENT_END
	cam_row.add_theme_constant_override("separation", 6)
	cam_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(cam_row)

	var rot_l := _make_round_ctrl("↺")
	rot_l.pressed.connect(func() -> void: camera_yaw_delta.emit(-0.35))
	cam_row.add_child(rot_l)

	var rot_r := _make_round_ctrl("↻")
	rot_r.pressed.connect(func() -> void: camera_yaw_delta.emit(0.35))
	cam_row.add_child(rot_r)

	var z_out := _make_round_ctrl("−")
	z_out.pressed.connect(func() -> void: zoom_delta.emit(1.0))
	cam_row.add_child(z_out)

	var z_in := _make_round_ctrl("+")
	z_in.pressed.connect(func() -> void: zoom_delta.emit(-1.0))
	cam_row.add_child(z_in)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_END
	act_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(act_row)

	_action_btn = Button.new()
	_action_btn.text = "AKSI"
	_action_btn.custom_minimum_size = Vector2(96, 86)
	_action_btn.add_theme_font_size_override("font_size", 16)
	_action_btn.add_theme_stylebox_override("normal", _make_style_btn(COL_TERRACOTTA, COL_WOOD_DARK, 42))
	_action_btn.add_theme_stylebox_override("hover", _make_style_btn(COL_TERRACOTTA_HI, COL_WOOD_DARK, 42))
	_action_btn.add_theme_stylebox_override("pressed", _make_style_btn(COL_TERRACOTTA_DN, COL_WOOD_DARK, 42))
	_action_btn.add_theme_color_override("font_color", COL_CREAM)
	_action_btn.disabled = true
	_action_btn.pressed.connect(func() -> void:
		if not _nearest_loc.is_empty():
			var cb: Callable = _active_callbacks.get("on_open_nearest", Callable())
			if cb.is_valid():
				cb.call(_nearest_loc)
			else:
				walk_to_requested.emit(float(_nearest_loc.get("ix", _nearest_loc["x"])), float(_nearest_loc.get("iz", _nearest_loc["z"])), str(_nearest_loc["id"]))
	)
	act_row.add_child(_action_btn)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", _make_style_panel(COL_WOOD_DARK, Color("#d4a45a"), 12, 2))
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -220
	_toast_panel.offset_right = 220
	_toast_panel.offset_top = -108
	_toast_panel.offset_bottom = -64
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_hud_layer.add_child(_toast_panel)

	_toast_label = _make_label("", 13, COL_CREAM)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)


func _build_modal() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.14, 0.08, 0.04, 0.56)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	_root.add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_backdrop.add_child(center)

	_modal_card = PanelContainer.new()
	_modal_card.custom_minimum_size = Vector2(510, 290)
	_modal_card.add_theme_stylebox_override("panel", _make_style_panel(COL_CREAM, COL_WOOD, 18, 4))
	_modal_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_modal_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_modal_card.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	hdr.add_child(title_v)

	_modal_title = _make_label("Lokasi", 21, COL_WOOD_DARK)
	title_v.add_child(_modal_title)
	_modal_subtitle = _make_label("", 13, COL_MUTED)
	_modal_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_v.add_child(_modal_subtitle)

	var x_btn := Button.new()
	x_btn.text = "✕"
	x_btn.custom_minimum_size = Vector2(36, 36)
	x_btn.add_theme_stylebox_override("normal", _make_style_btn(COL_CREAM_ALT, COL_WOOD, 10))
	x_btn.add_theme_color_override("font_color", COL_TEXT)
	x_btn.pressed.connect(func() -> void:
		_play_cb_sfx("tap")
		close_modal()
	)
	hdr.add_child(x_btn)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 195)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_modal_body)

	_modal_footer = HBoxContainer.new()
	_modal_footer.alignment = BoxContainer.ALIGNMENT_END
	_modal_footer.add_theme_constant_override("separation", 8)
	vbox.add_child(_modal_footer)


func _build_title_screen() -> void:
	_title_overlay = Control.new()
	_title_overlay.name = "TitleScreen"
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_title_overlay)

	# Subtle warm vignette tint so live 3D village gleams behind
	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.16, 0.10, 0.05, 0.30)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(tint)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	card.add_theme_stylebox_override("panel", _make_style_panel(Color(1.0, 0.965, 0.89, 0.94), COL_WOOD, 22, 4))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	var badge_wrap := CenterContainer.new()
	vbox.add_child(badge_wrap)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _make_style_panel(COL_GREEN, COL_WOOD_DARK, 10, 1))
	badge_wrap.add_child(badge)
	var badge_lbl := _make_label("Godot 4.8 • 3D Open Village", 12, COL_CREAM)
	badge.add_child(badge_lbl)

	var title := _make_label("Bocil Simulator", 38, COL_WOOD_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var desc := _make_label(
		"Hidup santai di desa Indonesia:\nke sekolah, mandi sungai, main PS, berkebun & jaga jam malam!",
		14, COL_MUTED
	)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc)

	var play_btn := Button.new()
	play_btn.text = "▶  Main Sekarang"
	play_btn.custom_minimum_size = Vector2(260, 52)
	play_btn.add_theme_font_size_override("font_size", 19)
	play_btn.add_theme_stylebox_override("normal", _make_style_btn(COL_TERRACOTTA, COL_WOOD_DARK, 14))
	play_btn.add_theme_stylebox_override("hover", _make_style_btn(COL_TERRACOTTA_HI, COL_WOOD_DARK, 14))
	play_btn.add_theme_stylebox_override("pressed", _make_style_btn(COL_TERRACOTTA_DN, COL_WOOD_DARK, 14))
	play_btn.add_theme_color_override("font_color", COL_CREAM)
	play_btn.pressed.connect(func() -> void:
		_title_overlay.visible = false
		_hud_layer.visible = true
		_labels_layer.visible = true
		start_pressed.emit()
	)
	var play_wrap := CenterContainer.new()
	play_wrap.add_child(play_btn)
	vbox.add_child(play_wrap)

	_reset_title_btn = Button.new()
	_reset_title_btn.text = "↺ Reset Hari"
	_reset_title_btn.custom_minimum_size = Vector2(160, 36)
	_reset_title_btn.add_theme_font_size_override("font_size", 13)
	_reset_title_btn.add_theme_stylebox_override("normal", _make_style_btn(COL_CREAM_ALT, COL_WOOD, 10))
	_reset_title_btn.add_theme_color_override("font_color", COL_TEXT)
	_reset_title_btn.visible = has_save()
	_reset_title_btn.pressed.connect(func() -> void:
		delete_save()
		_reset_title_btn.visible = false
		reset_requested.emit()
		show_toast("Data desa direset ke Hari 1!")
	)
	var rst_wrap := CenterContainer.new()
	rst_wrap.add_child(_reset_title_btn)
	vbox.add_child(rst_wrap)


# --- Modals Logic for ALL 11 Locations + Bag ---

func _clear_modal() -> void:
	for c in _modal_body.get_children():
		c.queue_free()
	for c in _modal_footer.get_children():
		c.queue_free()


func _open_bag_modal() -> void:
	_ensure_state_defaults(_active_state)
	_active_modal_kind = "bag"
	_modal_open = true
	_modal_backdrop.visible = true
	_clear_modal()

	_modal_title.text = "🎒 Tas Bocil"
	_modal_subtitle.text = "Uang Jajan: Rp%s  •  Jual hasil kebun/alas di Warung Bu Siti!" % _format_rupiah(int(_active_state.get("money", 0)))

	var inv: Dictionary = _active_state["inventory"]
	var any_item: bool = false
	for k in ITEM_LABELS.keys():
		var count: int = int(inv.get(k, 0))
		if count <= 0:
			continue
		any_item = true
		var row := HBoxContainer.new()
		_modal_body.add_child(row)
		var lbl := _make_label("%s  ×%d" % [str(ITEM_LABELS[k]), count], 15, COL_TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		if k == "es_lilin" or k == "cilok":
			var eat_btn := _make_action_button("Makan", COL_GREEN)
			eat_btn.custom_minimum_size = Vector2(90, 32)
			eat_btn.pressed.connect(func() -> void:
				inv[k] = max(0, int(inv.get(k, 0)) - 1)
				if k == "es_lilin":
					_apply_delta(18.0, 14.0, 0, 10.0, "Makan Es Lilin dingin (+18 Energi, +14 Mood)")
				else:
					_apply_delta(32.0, 16.0, 0, 10.0, "Makan Cilok kenyal (+32 Energi, +16 Mood)")
				_play_cb_sfx("coin")
				_open_bag_modal()
			)
			row.add_child(eat_btn)
		elif SELL_PRICES.has(k):
			var p_lbl := _make_label("Rp%s/bh" % _format_rupiah(int(SELL_PRICES[k])), 13, COL_MUTED)
			row.add_child(p_lbl)

	if not any_item:
		var empty := _make_label("Tas masih kosong. Yuk berkebun, mancing di sungai, atau menjelajah alas!", 14, COL_MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_body.add_child(empty)

	var ok := _make_action_button("Tutup", COL_WOOD)
	ok.pressed.connect(func() -> void: close_modal())
	_modal_footer.add_child(ok)


func _rebuild_location_modal() -> void:
	_clear_modal()
	var loc_id: String = str(_active_loc.get("id", ""))
	var loc_name: String = str(_active_loc.get("name", ""))
	var loc_icon: String = str(_active_loc.get("icon", ""))
	var hours: String = str(_active_loc.get("hours", ""))
	var day: int = int(_active_state.get("day", 1))
	var minute: float = float(_active_state.get("minute", 360.0))
	var is_open: bool = _is_location_open(_active_loc, minute, day)

	_modal_title.text = "%s %s" % [loc_icon, loc_name]
	_modal_subtitle.text = "Jam: %s  •  Sekarang %s (%s)" % [hours, _format_clock(minute), "BUKA" if is_open else "TUTUP"]

	match loc_id:
		"rumah":
			_fill_rumah(minute)
		"kebun":
			_fill_kebun(is_open)
		"sekolah":
			_fill_sekolah(is_open, day)
		"warung":
			_fill_warung(is_open)
		"ps":
			_fill_ps(is_open)
		"posronda":
			_fill_posronda(is_open)
		"lapangan":
			_fill_lapangan(is_open)
		"sungai":
			_fill_sungai(is_open)
		"alas":
			_fill_alas(is_open)
		"mushola":
			_fill_mushola(is_open)
		"bukit":
			_fill_bukit(is_open)
		_:
			_modal_body.add_child(_make_label("Tidak ada aktivitas khusus di sini.", 14, COL_MUTED))

	var close_btn := _make_action_button("Tutup", COL_WOOD)
	close_btn.custom_minimum_size = Vector2(96, 36)
	close_btn.pressed.connect(func() -> void:
		_play_cb_sfx("tap")
		close_modal()
	)
	_modal_footer.add_child(close_btn)


func _fill_rumah(minute: float) -> void:
	_add_modal_info("Rumah keluarga yang hangat. Istirahat kapan saja, atau tidur ganti hari mulai jam 17:00 (auto-jemput Ibu jam 21:30!).")
	_add_modal_choice("🛌 Istirahat Sejenak", "+25 Energi • +30 mnt", COL_GREEN, func() -> void:
		_apply_delta(25.0, 5.0, 0, 30.0, "Istirahat sebentar di rumah")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("😴 Tidur Siang", "+45 Energi • +10 Mood • +60 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(45.0, 10.0, 0, 60.0, "Tidur siang pulas di kamar")
		_play_cb_sfx("sleep")
		_rebuild_location_modal()
	)
	var can_sleep: bool = minute >= 1020.0
	var sleep_btn := _add_modal_choice(
		"🌙 Tidur Ganti Hari",
		"Pulihkan energi & mulai besok pagi!" if can_sleep else "Bisa mulai jam 17:00",
		Color("#3f5b8f") if can_sleep else COL_GRAY_CLOSED,
		func() -> void:
			if not can_sleep:
				_play_cb_sfx("closed")
				show_toast("Belum sore! Tidur malam bisa mulai jam 17:00.")
				return
			_play_cb_sfx("sleep")
			close_modal()
			var on_sleep: Callable = _active_callbacks.get("on_sleep", Callable())
			if on_sleep.is_valid():
				on_sleep.call(false)
	)
	sleep_btn.disabled = false


func _fill_kebun(is_open: bool) -> void:
	var garden: Dictionary = _active_state["garden"]
	var plots: Array = garden["plots"]
	var status_parts: Array[String] = []
	var has_empty: bool = false
	var has_unwatered: bool = false
	var has_ripe: bool = false
	for i in range(plots.size()):
		var p: Dictionary = plots[i]
		var crop: String = str(p.get("crop", ""))
		var stage: int = int(p.get("stage", 0))
		var watered: bool = bool(p.get("watered", false))
		if crop.is_empty():
			status_parts.append("Petak %d: Kosong" % (i + 1))
			has_empty = true
		elif stage >= 3:
			status_parts.append("Petak %d: %s Matang!" % [i + 1, crop.capitalize()])
			has_ripe = true
		else:
			status_parts.append("Petak %d: %s (T%d%s)" % [i + 1, crop.capitalize(), stage, " 💧" if watered else ""])
			if not watered:
				has_unwatered = true

	_add_modal_info("Status Bedengan:\n" + " • ".join(status_parts))
	if not is_open:
		_add_modal_info("Kebun sudah gelap untuk bertani. Kembali jam 05:30–17:00.")
		return

	_add_modal_choice("🌶️ Tanam Cabai", "Rp500 • -8 Energi • +20 mnt" if has_empty else "Semua petak terisi", COL_TERRACOTTA if has_empty else COL_GRAY_CLOSED, func() -> void:
		_plant_crop("cabai", 500)
	)
	_add_modal_choice("🥬 Tanam Sawi", "Rp400 • -8 Energi • +20 mnt" if has_empty else "Semua petak terisi", COL_GREEN if has_empty else COL_GRAY_CLOSED, func() -> void:
		_plant_crop("sawi", 400)
	)
	_add_modal_choice("💧 Siram Tanaman", "Tumbuh lebih cepat • -6 Energi • +15 mnt" if has_unwatered else "Sudah tersiram / kosong", Color("#3b89b8") if has_unwatered else COL_GRAY_CLOSED, func() -> void:
		var count: int = 0
		for p_var in plots:
			var p: Dictionary = p_var
			if not str(p.get("crop", "")).is_empty() and int(p.get("stage", 0)) < 3 and not bool(p.get("watered", false)):
				p["watered"] = true
				p["stage"] = mini(3, int(p.get("stage", 0)) + 1)
				count += 1
		if count > 0:
			garden_changed.emit(garden)
			_apply_delta(-6.0, 5.0, 0, 15.0, "Menyiram %d petak kebun" % count)
			_play_cb_sfx("splash")
		else:
			_play_cb_sfx("closed")
			show_toast("Tidak ada tanaman yang perlu disiram.")
		_rebuild_location_modal()
	)
	_add_modal_choice("🧺 Panen Hasil Matang", "Masuk ke Tas • +10 Mood • +15 mnt" if has_ripe else "Belum ada yang matang", Color("#c98d26") if has_ripe else COL_GRAY_CLOSED, func() -> void:
		var harvested: int = 0
		var inv: Dictionary = _active_state["inventory"]
		for p_var in plots:
			var p: Dictionary = p_var
			if int(p.get("stage", 0)) >= 3 and not str(p.get("crop", "")).is_empty():
				var c: String = str(p["crop"])
				inv[c] = int(inv.get(c, 0)) + 2
				p["crop"] = ""
				p["stage"] = 0
				p["watered"] = false
				harvested += 1
		if harvested > 0:
			garden_changed.emit(garden)
			_apply_delta(-5.0, 12.0, 0, 15.0, "Panen %d petak kebun segar!" % harvested)
			_play_cb_sfx("coin")
		else:
			_play_cb_sfx("closed")
			show_toast("Belum ada tanaman siap panen.")
		_rebuild_location_modal()
	)
	_add_modal_choice("🪣 Timba Air Sumur", "Upah Ibu +Rp1.000 • -14 Energi • +25 mnt", Color("#4e7a99"), func() -> void:
		_apply_delta(-14.0, 2.0, 1000, 25.0, "Timba air sumur (+Rp1.000)")
		_play_cb_sfx("splash")
		_rebuild_location_modal()
	)


func _plant_crop(crop: String, cost: int) -> void:
	if int(_active_state.get("money", 0)) < cost:
		_play_cb_sfx("closed")
		show_toast("Uang jajan kurang untuk beli bibit!")
		return
	var garden: Dictionary = _active_state["garden"]
	var plots: Array = garden["plots"]
	for p_var in plots:
		var p: Dictionary = p_var
		if str(p.get("crop", "")).is_empty():
			p["crop"] = crop
			p["stage"] = 1
			p["watered"] = false
			garden_changed.emit(garden)
			_apply_delta(-8.0, 4.0, -cost, 20.0, "Menanam bibit %s (-Rp%s)" % [crop, _format_rupiah(cost)])
			_play_cb_sfx("tap")
			_rebuild_location_modal()
			return
	_play_cb_sfx("closed")
	show_toast("Semua petak kebun sudah terisi!")


func _fill_sekolah(is_open: bool, day: int) -> void:
	var is_sunday: bool = ((day - 1) % 7) == 6
	if is_sunday:
		_add_modal_info("Hari Minggu — SD Negeri 01 LIBUR! Nikmati hari santai di desa!")
		return
	if not is_open:
		_add_modal_info("Gerbang sekolah tutup! Jam sekolah 07:00–12:00 (Minggu libur).")
		return

	_add_modal_info("Suasana SD Negeri 01 ramai! Bendera Merah Putih berkibar di halaman.")
	var done_today: bool = int(_active_state.get("school_done_day", 0)) == day
	_add_modal_choice("📚 Masuk Belajar", "Bonus rajin +Rp1.500 • +12 Mood • -18 Energi • +60 mnt" if not done_today else "Sudah ikut pelajaran hari ini", COL_GREEN if not done_today else COL_GRAY_CLOSED, func() -> void:
		if done_today:
			_play_cb_sfx("closed")
			show_toast("Kamu sudah belajar hari ini!")
			return
		_active_state["school_done_day"] = day
		_apply_delta(-18.0, 12.0, 1500, 60.0, "Rajin belajar di SD Negeri 01 (+Rp1.500)")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)
	_add_modal_choice("🍢 Jajan Kantin", "Rp1.500 • +20 Energi • +12 Mood • +20 mnt", COL_TERRACOTTA, func() -> void:
		if not _try_spend(1500):
			return
		_apply_delta(20.0, 12.0, 0, 20.0, "Jajan kantin SD")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)
	_add_modal_choice("🏃 Main di Halaman", "+10 Mood • -10 Energi • +25 mnt", Color("#4e7a99"), func() -> void:
		_apply_delta(-10.0, 10.0, 0, 25.0, "Main kejar-kejaran di halaman SD")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_warung(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Warung Bu Siti tutup! Buka setiap hari pukul 06:00–20:00.")
		return
	_add_modal_info("Warung Bu Siti hangat berlampu bohlam. Ada kucing oranye tidur di samping!")
	_add_modal_choice("🧊 Beli Es Lilin (Rp1.000)", "+18 Energi • +14 Mood • +10 mnt", Color("#3b9fb8"), func() -> void:
		if not _try_spend(1000):
			return
		_apply_delta(18.0, 14.0, 0, 10.0, "Beli Es Lilin di Warung Bu Siti")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)
	_add_modal_choice("🍢 Beli Cilok Panas (Rp2.000)", "+32 Energi • +16 Mood • +15 mnt", COL_TERRACOTTA, func() -> void:
		if not _try_spend(2000):
			return
		_apply_delta(32.0, 16.0, 0, 15.0, "Beli Cilok Bu Siti")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)

	var inv: Dictionary = _active_state["inventory"]
	var total_val: int = 0
	for k in SELL_PRICES.keys():
		total_val += int(inv.get(k, 0)) * int(SELL_PRICES[k])

	_add_modal_choice(
		"💰 Jual Semua Hasil Kebun & Alas",
		"Perkiraan +Rp%s" % _format_rupiah(total_val) if total_val > 0 else "Tas tidak punya barang jualan",
		COL_GREEN if total_val > 0 else COL_GRAY_CLOSED,
		func() -> void:
			if total_val <= 0:
				_play_cb_sfx("closed")
				show_toast("Belum ada hasil kebun/alas untuk dijual.")
				return
			for k in SELL_PRICES.keys():
				inv[k] = 0
			_apply_delta(0.0, 8.0, total_val, 15.0, "Jual hasil ke Bu Siti (+Rp%s)" % _format_rupiah(total_val))
			_play_cb_sfx("coin")
			_rebuild_location_modal()
	)


func _fill_ps(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Rolling door Rental PS Bang Jeko TUTUP! Buka jam 12:00–17:00 saja.")
		return
	_add_modal_info("Layar TV tabung biru menyala! Raka sedang menunggu buat mabar!")
	_add_modal_choice("⚽ Main Winning Eleven (Rp2.000)", "+28 Mood • -10 Energi • +45 mnt", Color("#2a5ea8"), func() -> void:
		if not _try_spend(2000):
			return
		_apply_delta(-10.0, 28.0, 0, 45.0, "Mabar Winning Eleven di Rental PS!")
		_play_cb_sfx("ps")
		_rebuild_location_modal()
	)
	_add_modal_choice("🏎️ Main CTR Balapan (Rp2.000)", "+32 Mood • -10 Energi • +45 mnt", COL_TERRACOTTA, func() -> void:
		if not _try_spend(2000):
			return
		_apply_delta(-10.0, 32.0, 0, 45.0, "Balapan CTR seru di Rental PS!")
		_play_cb_sfx("ps")
		_rebuild_location_modal()
	)
	_add_modal_choice("👀 Nonton Teman Main (Gratis)", "+10 Mood • +20 mnt", COL_GREEN, func() -> void:
		_apply_delta(0.0, 10.0, 0, 20.0, "Nonton Raka main PS")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_posronda(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Pos Ronda ramai saat malam mulai jam 17:00–21:00.")
		return
	_add_modal_info("Lentera hangat menyala! Bapak-bapak desa ngobrol seru di Pos Ronda.")
	_add_modal_choice("📖 Dengar Cerita Ronda", "+22 Mood • -5 Energi • +35 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(-5.0, 22.0, 0, 35.0, "Mendengar cerita ronda penuh tawa")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("☕ Teh / Kopi Hangat (Rp500)", "+22 Energi • +10 Mood • +15 mnt", COL_GREEN, func() -> void:
		if not _try_spend(500):
			return
		_apply_delta(22.0, 10.0, 0, 15.0, "Minum hangat di Pos Ronda")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)
	_add_modal_choice("🔔 Pukul Kentongan Bambu", "+8 Mood • +10 mnt", Color("#8a5c2e"), func() -> void:
		_apply_delta(0.0, 8.0, 0, 10.0, "Memukul kentongan! Tong-tong!")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)


func _fill_lapangan(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Lapangan Bola kosong & gelap. Ramai bareng Budi jam 12:00–17:00!")
		return
	_add_modal_info("Budi sudah di lapangan! Yuk tendang bola di rumput desa.")
	_add_modal_choice("⚽ Tendang Bola Bareng Budi", "+18 Mood • -14 Energi • +30 mnt", COL_GREEN, func() -> void:
		_apply_delta(-14.0, 18.0, 0, 30.0, "Latihan tendang bola bareng Budi!")
		_play_cb_sfx("kick")
		var kb: Callable = _active_callbacks.get("on_kick_ball", Callable())
		if kb.is_valid():
			kb.call()
		_rebuild_location_modal()
	)
	_add_modal_choice("🏆 Tanding Bola Sore Seru", "+30 Mood • -24 Energi • +55 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(-24.0, 30.0, 0, 55.0, "Tanding bola sore — GOL!")
		_play_cb_sfx("kick")
		var kb: Callable = _active_callbacks.get("on_kick_ball", Callable())
		if kb.is_valid():
			kb.call()
		_rebuild_location_modal()
	)
	_add_modal_choice("🪑 Istirahat Pinggir Lapangan", "+15 Energi • +15 mnt", Color("#4e7a99"), func() -> void:
		_apply_delta(15.0, 4.0, 0, 15.0, "Duduk santai di pinggir lapangan")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_sungai(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Bahaya! Sungai TUTUP lewat jam 3 sore (buka 07:00–15:00)!")
		return
	_add_modal_info("Air sungai jernih mengalir sejuk di bawah jembatan bambu.")
	_add_modal_choice("💦 Mandi & Berenang Segar", "+28 Mood • +10 Energi • +40 mnt", Color("#2a87b0"), func() -> void:
		_apply_delta(10.0, 28.0, 0, 40.0, "Berenang segar di sungai desa!")
		_play_cb_sfx("splash")
		_rebuild_location_modal()
	)
	_add_modal_choice("🐟 Cari Ikan Kali", "+1 Ikan Kali • -15 Energi • +45 mnt", COL_GREEN, func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		inv["ikan"] = int(inv.get("ikan", 0)) + 1
		_apply_delta(-15.0, 10.0, 0, 45.0, "Dapat 1 Ikan Kali segar!")
		_play_cb_sfx("splash")
		_rebuild_location_modal()
	)
	_add_modal_choice("🪨 Cari Batu Kali Unik", "+1 Batu Kali • -10 Energi • +25 mnt", Color("#75716b"), func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		inv["batu"] = int(inv.get("batu", 0)) + 1
		_apply_delta(-10.0, 6.0, 0, 25.0, "Nemu Batu Kali halus untuk dijual!")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_alas(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Alas (hutan desa) sudah gelap. Jelajah aman jam 08:00–16:30.")
		return
	_add_modal_info("Hutan tropis rimbun di lereng timur! Banyak jambu liar, kumbang tanduk, dan harta bocil!")
	_add_modal_choice("🍎 Petik Jambu Alas", "+1 Jambu Alas • +10 Mood • -12 Energi • +35 mnt", COL_TERRACOTTA, func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		inv["jambu"] = int(inv.get("jambu", 0)) + 1
		_apply_delta(-12.0, 10.0, 0, 35.0, "Dapat Jambu Alas manis!")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("🪲 Cari Kumbang Tanduk", "Peluang langka • -16 Energi • +40 mnt", COL_GREEN, func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		if randf() < 0.62:
			inv["kumbang"] = int(inv.get("kumbang", 0)) + 1
			_apply_delta(-16.0, 20.0, 0, 40.0, "Keren! Menangkap Kumbang Tanduk!")
			_play_cb_sfx("coin")
		else:
			inv["jambu"] = int(inv.get("jambu", 0)) + 1
			_apply_delta(-16.0, 8.0, 0, 40.0, "Belum ketemu kumbang, dapat Jambu Alas.")
			_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("🪙 Cari Koin / Ketapel", "Bonus Rp1.000–Rp3.000 atau Ketapel • -14 Energi • +35 mnt", Color("#c98d26"), func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		if int(inv.get("ketapel", 0)) == 0 and randf() < 0.45:
			inv["ketapel"] = 1
			_apply_delta(-14.0, 22.0, 0, 35.0, "Jackpot! Nemu Ketapel Kayu langka!")
		else:
			var bonus: int = [1000, 1500, 2000, 3000][randi() % 4]
			_apply_delta(-14.0, 12.0, bonus, 35.0, "Nemu koin tersembunyi +Rp%s!" % _format_rupiah(bonus))
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)


func _fill_mushola(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Mushola tutup larut malam. Buka jam 05:00–21:00.")
		return
	_add_modal_info("Mushola Al-Ikhlas di bukit barat terasa tenang & syahdu. Pak Ustadz tersenyum ramah.")
	_add_modal_choice("🕌 Sholat & Tenangkan Hati", "+24 Mood • +12 Energi • +25 mnt", COL_GREEN, func() -> void:
		_apply_delta(12.0, 24.0, 0, 25.0, "Sholat tenang di Mushola Al-Ikhlas")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)
	_add_modal_choice("📖 Ngaji Sore Bareng Ustadz", "+20 Mood • +10 Energi • +40 mnt", Color("#2e6d68"), func() -> void:
		_apply_delta(10.0, 20.0, 0, 40.0, "Ngaji sore bersama Pak Ustadz")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("🥁 Pukul Bedug Lembut", "+8 Mood • +10 mnt", Color("#8a5c2e"), func() -> void:
		_apply_delta(0.0, 8.0, 0, 10.0, "Bedug mushola berbunyi syahdu")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)


func _fill_bukit(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Gardu Pandang Bukit terlalu gelap malam ini. Datang jam 05:30–18:30.")
		return
	_add_modal_info("Dari puncak bukit utara, seluruh lembah desa, sungai, sawah & gunung tampak menakjubkan!")
	_add_modal_choice("🌬️ Nikmati Pemandangan Lembah", "+38 Mood besar • +15 Energi segar • +35 mnt", COL_GREEN, func() -> void:
		_apply_delta(15.0, 38.0, 0, 35.0, "Menikmati angin sejuk puncak bukit (+38 Mood)")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)
	_add_modal_choice("📸 Foto Kenangan Desa", "+30 Mood • +20 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(0.0, 30.0, 0, 20.0, "Cekrek! Foto kenangan lembah desa tersimpan!")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)


func _add_modal_info(text: String) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_style_panel(COL_CREAM_ALT, Color("#c7a67d"), 10, 1))
	var lbl := _make_label(text, 13, COL_TEXT)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(lbl)
	_modal_body.add_child(panel)


func _add_modal_choice(title: String, desc: String, col: Color, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 48)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_stylebox_override("normal", _make_style_btn(col, COL_WOOD_DARK, 11))
	btn.add_theme_stylebox_override("hover", _make_style_btn(col.lightened(0.09), COL_WOOD_DARK, 11))
	btn.add_theme_stylebox_override("pressed", _make_style_btn(col.darkened(0.12), COL_WOOD_DARK, 11))
	btn.pressed.connect(on_press)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hbox)

	var pad_l := Control.new()
	pad_l.custom_minimum_size = Vector2(12, 0)
	pad_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(pad_l)

	var t_lbl := _make_label(title, 14, COL_CREAM)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(t_lbl)

	var d_lbl := _make_label(desc, 11, Color(1.0, 0.96, 0.88, 0.92))
	d_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(d_lbl)

	var pad_r := Control.new()
	pad_r.custom_minimum_size = Vector2(12, 0)
	pad_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(pad_r)

	_modal_body.add_child(btn)
	return btn


func _try_spend(cost: int) -> bool:
	if int(_active_state.get("money", 0)) < cost:
		_play_cb_sfx("closed")
		show_toast("Uang jajan tidak cukup (butuh Rp%s)!" % _format_rupiah(cost))
		return false
	_active_state["money"] = int(_active_state.get("money", 0)) - cost
	return true


func _apply_delta(d_energy: float, d_mood: float, d_money: int, d_min: float, msg: String) -> void:
	_active_state["energy"] = clampf(float(_active_state.get("energy", 100.0)) + d_energy, 0.0, 100.0)
	_active_state["mood"] = clampf(float(_active_state.get("mood", 80.0)) + d_mood, 0.0, 100.0)
	_active_state["money"] = maxi(0, int(_active_state.get("money", 0)) + d_money)

	var adv_cb: Callable = _active_callbacks.get("on_advance_time", Callable())
	if adv_cb.is_valid():
		adv_cb.call(d_min)
	else:
		_active_state["minute"] = float(_active_state.get("minute", 360.0)) + d_min

	var log_cb: Callable = _active_callbacks.get("on_log", Callable())
	if log_cb.is_valid():
		log_cb.call(msg)
	elif _active_state.has("day_log") and _active_state["day_log"] is Array:
		(_active_state["day_log"] as Array).append(msg)

	var save_cb: Callable = _active_callbacks.get("on_save", Callable())
	if save_cb.is_valid():
		save_cb.call()

	show_toast(msg)


func _play_cb_sfx(kind: String) -> void:
	var cb: Callable = _active_callbacks.get("play_sfx", Callable())
	if cb.is_valid():
		cb.call(kind)


# --- Helpers ---

static func _default_garden() -> Dictionary:
	return {
		"plots": [
			{"crop": "cabai", "stage": 1, "watered": false},
			{"crop": "", "stage": 0, "watered": false},
			{"crop": "", "stage": 0, "watered": false},
			{"crop": "", "stage": 0, "watered": false},
		]
	}


static func _ensure_state_defaults(st: Dictionary) -> void:
	if not st.has("inventory") or not (st["inventory"] is Dictionary):
		st["inventory"] = {}
	if not st.has("garden") or not (st["garden"] is Dictionary):
		st["garden"] = _default_garden()
	var g: Dictionary = st["garden"]
	if not g.has("plots") or not (g["plots"] is Array):
		g["plots"] = _default_garden()["plots"]


static func _is_location_open(loc: Dictionary, minute: float, day: int) -> bool:
	var id_s: String = str(loc.get("id", ""))
	if id_s == "sekolah" and ((day - 1) % 7) == 6:
		return false
	var o: float = float(loc.get("open_min", 0))
	var c: float = float(loc.get("close_min", 1440))
	return minute >= o and minute <= c


static func _get_weekday(day: int) -> String:
	return WEEKDAYS[posmod(day - 1, 7)]


static func _get_phase_name(minute: float) -> String:
	if minute < 330.0:
		return "Subuh"
	elif minute < 540.0:
		return "Pagi"
	elif minute < 900.0:
		return "Siang"
	elif minute < 1020.0:
		return "Sore"
	elif minute < 1110.0:
		return "Magrib"
	else:
		return "Malam"


static func _format_clock(minute: float) -> String:
	var m_int: int = int(clampf(minute, 0.0, 1439.0))
	var hh: int = m_int / 60
	var mm: int = m_int % 60
	return "%02d:%02d" % [hh, mm]


static func _format_rupiah(val: int) -> String:
	var s: String = str(absi(val))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "." + out
		out = s[i] + out
		count += 1
	return ("-" if val < 0 else "") + out


func _make_style_panel(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0.18, 0.1, 0.04, 0.16)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 1)
	return sb


func _make_style_btn(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


func _make_label(txt: String, font_size: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_hud_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override("normal", _make_style_btn(Color(1.0, 0.975, 0.92, 0.86), Color(0.35, 0.22, 0.13, 0.82), 9))
	b.add_theme_stylebox_override("hover", _make_style_btn(Color("#fce8be"), COL_TERRACOTTA, 9))
	b.add_theme_stylebox_override("pressed", _make_style_btn(COL_CREAM_ALT, COL_WOOD_DARK, 9))
	b.add_theme_color_override("font_color", COL_TEXT)
	return b


func _make_round_ctrl(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(36, 36)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _make_style_btn(Color(1.0, 0.975, 0.92, 0.84), Color(0.35, 0.22, 0.13, 0.82), 18))
	b.add_theme_stylebox_override("hover", _make_style_btn(COL_CREAM_ALT, COL_TERRACOTTA, 18))
	b.add_theme_color_override("font_color", COL_WOOD_DARK)
	return b


func _make_action_button(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(120, 38)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_stylebox_override("normal", _make_style_btn(col, COL_WOOD_DARK, 10))
	b.add_theme_stylebox_override("hover", _make_style_btn(col.lightened(0.08), COL_WOOD_DARK, 10))
	b.add_theme_color_override("font_color", COL_CREAM)
	return b


func _add_stat_bar(parent: HBoxContainer, icon: String, fill_col: Color, width: float) -> ProgressBar:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	parent.add_child(h)

	var ic := _make_label(icon, 13, COL_WOOD_DARK)
	h.add_child(ic)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 100.0
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(width, 14)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color("#d8c6a6")
	bg_sb.border_color = COL_WOOD
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("background", bg_sb)

	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = fill_col
	fill_sb.set_corner_radius_all(5)
	pb.add_theme_stylebox_override("fill", fill_sb)
	h.add_child(pb)
	return pb


# --- Inner Class: Virtual Touch Joystick (mouse + multi-touch safe) ---

class _JoystickControl extends Control:
	var output: Vector2 = Vector2.ZERO
	var _active_index: int = -1
	var _using_mouse: bool = false
	var _knob_offset: Vector2 = Vector2.ZERO

	func _gui_input(event: InputEvent) -> void:
		var center: Vector2 = size * 0.5
		var max_r: float = minf(size.x, size.y) * 0.36
		if event is InputEventScreenTouch:
			var te: InputEventScreenTouch = event
			if te.pressed and _active_index == -1:
				_active_index = te.index
				_update_knob(te.position - center, max_r)
				accept_event()
			elif not te.pressed and te.index == _active_index:
				_reset()
				accept_event()
		elif event is InputEventScreenDrag:
			var de: InputEventScreenDrag = event
			if de.index == _active_index:
				_update_knob(de.position - center, max_r)
				accept_event()
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed and _active_index == -1:
					_using_mouse = true
					_update_knob(mb.position - center, max_r)
					accept_event()
				elif not mb.pressed and _using_mouse:
					_reset()
					accept_event()
		elif event is InputEventMouseMotion and _using_mouse:
			var mm: InputEventMouseMotion = event
			_update_knob(mm.position - center, max_r)
			accept_event()

	func _update_knob(delta_pos: Vector2, max_r: float) -> void:
		if max_r <= 1.0:
			return
		var len_d: float = delta_pos.length()
		if len_d > max_r:
			delta_pos = delta_pos / len_d * max_r
		_knob_offset = delta_pos
		output = delta_pos / max_r
		queue_redraw()

	func _reset() -> void:
		_active_index = -1
		_using_mouse = false
		_knob_offset = Vector2.ZERO
		output = Vector2.ZERO
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var outer_r: float = minf(size.x, size.y) * 0.46
		var knob_r: float = outer_r * 0.42
		draw_circle(center, outer_r, Color(0.24, 0.14, 0.08, 0.34))
		draw_arc(center, outer_r, 0.0, TAU, 36, Color(1.0, 0.96, 0.89, 0.82), 3.0, true)
		draw_circle(center, outer_r * 0.16, Color(1.0, 0.96, 0.89, 0.25))
		var kp: Vector2 = center + _knob_offset
		draw_circle(kp + Vector2(0, 2), knob_r, Color(0.15, 0.08, 0.04, 0.3))
		draw_circle(kp, knob_r, Color("#c95f3a"))
		draw_arc(kp, knob_r, 0.0, TAU, 24, Color("#fff6e3"), 2.5, true)


# --- Inner Class: Village Radar Mini-Map with Elevation Contours ---

class _MiniMapControl extends Control:
	var _bg_tex: ImageTexture = null
	var _player_x: float = -22.0
	var _player_z: float = -6.5
	var _player_yaw: float = 0.0
	var _minute: float = 360.0
	var _day: int = 1
	var _nearest_id: String = ""

	const MAP_RANGE: float = 95.0

	func _ready() -> void:
		_bake_contour_bg()

	func _bake_contour_bg() -> void:
		var res: int = 64
		var img := Image.create(res, res, false, Image.FORMAT_RGB8)
		for py in range(res):
			for px in range(res):
				var wx: float = ((float(px) / float(res - 1)) * 2.0 - 1.0) * MAP_RANGE
				var wz: float = ((float(py) / float(res - 1)) * 2.0 - 1.0) * MAP_RANGE
				var h: float = TerrainData.get_height(wx, wz)
				if TerrainData.is_in_water(wx, wz):
					img.set_pixel(px, py, Color("#68a7c7"))
				elif TerrainData.is_in_sawah(wx, wz):
					img.set_pixel(px, py, Color("#a7bf63"))
				else:
					var t: float = clampf((h - 0.0) / 14.0, 0.0, 1.0)
					var col := Color("#7ea65c").lerp(Color("#d8c28c"), t)
					# Subtle topographic contour bands for tanjakan/turunan readability
					var band: float = absf(fposmod(h, 2.5) - 1.25)
					if band < 0.14:
						col = col.darkened(0.14)
					img.set_pixel(px, py, col)
		_bg_tex = ImageTexture.create_from_image(img)

	func update_data(px: float, pz: float, pyaw: float, minute: float, day: int, nearest_id: String) -> void:
		_player_x = px
		_player_z = pz
		_player_yaw = pyaw
		_minute = minute
		_day = day
		_nearest_id = nearest_id
		queue_redraw()

	func _w2m(wx: float, wz: float) -> Vector2:
		var u: float = clampf((wx / MAP_RANGE + 1.0) * 0.5, 0.0, 1.0)
		var v: float = clampf((wz / MAP_RANGE + 1.0) * 0.5, 0.0, 1.0)
		return Vector2(u * size.x, v * size.y)

	func _draw() -> void:
		if _bg_tex != null:
			draw_texture_rect(_bg_tex, Rect2(Vector2.ZERO, size), false)

		# River line
		var r_pts := PackedVector2Array()
		for p in TerrainData.RIVER_PTS:
			r_pts.append(_w2m(p.x, p.y))
		if r_pts.size() >= 2:
			draw_polyline(r_pts, Color("#4c98bf"), 3.5, true)

		# Road polylines
		for poly in TerrainData.ROAD_POLYLINES:
			var pts := PackedVector2Array()
			for p in poly:
				pts.append(_w2m(p.x, p.y))
			if pts.size() >= 2:
				draw_polyline(pts, Color("#d4b483"), 2.0, true)

		# Location dots
		for loc in TerrainData.LOCATIONS:
			var id_s: String = str(loc["id"])
			var mp: Vector2 = _w2m(float(loc["x"]), float(loc["z"]))
			var open_now: bool = true
			if id_s == "sekolah" and ((_day - 1) % 7) == 6:
				open_now = false
			else:
				open_now = _minute >= float(loc["open_min"]) and _minute <= float(loc["close_min"])
			var col: Color = Color("#3f9132") if open_now else Color("#7d766e")
			if id_s == _nearest_id:
				draw_circle(mp, 5.2, Color("#f2c230"))
			draw_circle(mp, 3.2, col)

		# Player directional arrow (forward = -Z rotated by yaw)
		var pp: Vector2 = _w2m(_player_x, _player_z)
		var fwd := Vector2(-sin(_player_yaw), -cos(_player_yaw))
		var side := Vector2(-fwd.y, fwd.x)
		var tri := PackedVector2Array([
			pp + fwd * 6.5,
			pp - fwd * 4.0 + side * 4.2,
			pp - fwd * 4.0 - side * 4.2,
		])
		draw_colored_polygon(tri, Color("#d93c30"))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("#fff6e3"), 1.2, true)
