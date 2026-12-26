class_name ScheduleAndUI
extends CanvasLayer

## Handcrafted indie-game HUD for Bocil Simulator (Godot 4.8).
## Inspired by Breath of the Wild / A Short Hike / Summer in Mara:
## zero emoji spam, zero thick boxed cards, floating sky typography with soft shadow,
## custom vector icons via _draw(), circular translucent compass minimap, ghost buttons,
## linen-paper modals with 1px umber borders, and full 11-location logic + safe JSON save/load.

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

# Calm Ghibli / Indie Linen & Slate Palette
const COL_IVORY: Color = Color("#f7f2e6")
const COL_IVORY_SOFT: Color = Color(0.97, 0.95, 0.90, 0.80)
const COL_SHADOW: Color = Color(0.08, 0.12, 0.16, 0.78)
const COL_GHOST_BG: Color = Color(0.09, 0.13, 0.16, 0.34)
const COL_GHOST_BG_HI: Color = Color(0.14, 0.20, 0.24, 0.56)
const COL_GHOST_RIM: Color = Color(0.97, 0.95, 0.90, 0.42)

# Modals / Linen paper
const COL_LINEN: Color = Color("#f3ede0")
const COL_LINEN_ALT: Color = Color("#e8dfd0")
const COL_UMBER_LINE: Color = Color("#7a6855")
const COL_INK: Color = Color("#2e241d")
const COL_INK_MUTED: Color = Color("#6b5c4d")

# Accents
const COL_TERRACOTTA: Color = Color("#c46d4c")
const COL_SAGE: Color = Color("#4d7c57")
const COL_SLATE_BLUE: Color = Color("#4d6b85")
const COL_GOLD_BAR: Color = Color("#e8c468")
const COL_CORAL_BAR: Color = Color("#df847e")
const COL_OPEN_DOT: Color = Color("#86d97c")
const COL_CLOSED_DOT: Color = Color("#a8a6a0")
const COL_CURFEW_BG: Color = Color(0.52, 0.15, 0.13, 0.78)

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
	"cabai": "Cabai Segar",
	"sawi": "Sawi Hijau",
	"ikan": "Ikan Kali",
	"jambu": "Jambu Alas",
	"kumbang": "Kumbang Tanduk",
	"batu": "Batu Kali",
	"es_lilin": "Es Lilin",
	"cilok": "Cilok",
	"ketapel": "Ketapel Kayu",
}
const ACTION_VERB: Dictionary = {
	"rumah": "Masuk Rumah",
	"kebun": "Cek Kebun",
	"sekolah": "Masuk Sekolah",
	"warung": "Mampir Warung",
	"ps": "Rental PS",
	"posronda": "Pos Ronda",
	"lapangan": "Main Bola",
	"sungai": "Tepi Sungai",
	"alas": "Masuk Alas",
	"mushola": "Mushola",
	"bukit": "Gardu Pandang",
}

var _root: Control
var _labels_layer: Control
var _hud_layer: Control
var _title_overlay: Control
var _reset_title_btn: Button

# Top-left floating HUD
var _clock_label: Label
var _day_label: Label
var _phase_label: Label
var _energy_bar: ProgressBar
var _mood_bar: ProgressBar
var _money_label: Label
var _speed_buttons: Dictionary = {}

# Top-right compass & ghost icon buttons
var _minimap: _CompassMinimap
var _sound_icon: _VectorIcon
var _sound_btn: Button
var _cam_btn: Button
var _cam_label: Label

# Curfew banner
var _curfew_banner: PanelContainer
var _curfew_label: Label

# Bottom controls
var _joystick: _JoystickControl
var _action_btn: Button
var _nearest_loc: Dictionary = {}

# Schedule Drawer
var _drawer_panel: PanelContainer
var _drawer_list: VBoxContainer
var _drawer_open: bool = false
var _drawer_rows: Dictionary = {}

# Floating 3D projected labels (minimal text + tiny status dot)
var _label_buttons: Dictionary = {}

# Toast
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

# Modals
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
var _is_chase_cam: bool = true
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


# --- Public API (100% preserved contract) ---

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
	if _sound_icon != null:
		_sound_icon.kind = "sound_on" if _sound_on else "sound_off"
		_sound_icon.queue_redraw()


func set_camera_mode_label(is_chase: bool) -> void:
	_is_chase_cam = is_chase
	if _cam_label != null:
		_cam_label.text = "Dekat" if _is_chase_cam else "2.5D"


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
	var minute: float = float(state.get("minute", 510.0))
	var weekday: String = _get_weekday(day)
	var phase: String = _get_phase_name(minute)
	var energy: float = clampf(float(state.get("energy", 100.0)), 0.0, 100.0)
	var mood: float = clampf(float(state.get("mood", 80.0)), 0.0, 100.0)
	var money: int = int(state.get("money", 5000))
	var speed: float = float(state.get("speed_mul", state.get("time_speed", _current_speed)))

	_current_speed = speed
	_clock_label.text = _format_clock(minute)
	_day_label.text = "%s · Hari %d" % [weekday, day]
	_phase_label.text = phase
	_energy_bar.value = energy
	_mood_bar.value = mood
	_money_label.text = "Rp %s" % _format_rupiah(money)

	for sp_val in _speed_buttons.keys():
		var btn: Button = _speed_buttons[sp_val]
		var active: bool = absf(float(sp_val) - speed) < 0.05
		btn.add_theme_color_override("font_color", COL_GOLD_BAR if active else Color(0.95, 0.93, 0.88, 0.62))
		btn.add_theme_color_override("font_hover_color", COL_IVORY)

	# Curfew banner >= 17:00
	if minute >= 1020.0 and not _title_overlay.visible:
		_curfew_banner.visible = true
		if minute >= 1200.0:
			_curfew_label.text = "Sudah malam — Ibu akan menjemput pukul 21:30"
		else:
			_curfew_label.text = "Lewat pukul 17:00 — Rental PS dan sungai sudah tutup"
	else:
		_curfew_banner.visible = false

	# Contextual slender action button — ONLY visible when near a location!
	if not nearest_loc.is_empty():
		var l_id: String = str(nearest_loc.get("id", ""))
		var verb: String = str(ACTION_VERB.get(l_id, str(nearest_loc.get("name", "Aksi"))))
		var is_open: bool = _is_location_open(nearest_loc, minute, day)
		_action_btn.visible = true
		_action_btn.disabled = false
		_action_btn.text = verb if is_open else "%s (Tutup)" % verb
		var bg: Color = Color(0.77, 0.43, 0.30, 0.88) if is_open else Color(0.24, 0.25, 0.26, 0.62)
		_action_btn.add_theme_stylebox_override("normal", _make_flat_box(bg, COL_GHOST_RIM, 18, 1, 16, 8))
	else:
		_action_btn.visible = false
		_action_btn.disabled = true

	# Circular compass minimap
	if _minimap != null:
		var px: float = float(state.get("player_x", -22.0))
		var pz: float = float(state.get("player_z", -6.5))
		var pyaw: float = float(state.get("player_yaw", 0.0))
		if state.has("player_pos") and state["player_pos"] is Vector3:
			var pv: Vector3 = state["player_pos"]
			px = pv.x
			pz = pv.z
		_minimap.update_data(px, pz, pyaw, minute, day, str(nearest_loc.get("id", "")))

	# Drawer badges
	if _drawer_open:
		for loc in TerrainData.LOCATIONS:
			var id_s: String = str(loc["id"])
			if _drawer_rows.has(id_s):
				var row_badge: Label = _drawer_rows[id_s]["badge"]
				var open_now: bool = _is_location_open(loc, minute, day)
				row_badge.text = "Buka" if open_now else "Tutup"
				row_badge.add_theme_color_override("font_color", COL_OPEN_DOT if open_now else COL_CLOSED_DOT)

	# Floating 3D projected labels — minimal crisp text + tiny status dot, no cartoon pills!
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
			var name_s: String = str(item.get("name", id_s))
			btn.text = name_s
			var dot: ColorRect = btn.get_meta("dot_node", null)
			if dot != null:
				dot.color = COL_OPEN_DOT if open_now else COL_CLOSED_DOT
			btn.add_theme_color_override("font_color", COL_IVORY if open_now else Color(0.84, 0.84, 0.82, 0.72))
			var sz: Vector2 = btn.get_combined_minimum_size()
			btn.size = sz
			btn.position = Vector2(sp.x - sz.x * 0.5, sp.y - sz.y)
			btn.visible = true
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

	_modal_title.text = "Hari %d Selesai" % day
	if forced:
		_modal_subtitle.text = "Pukul 21:30 — Ibu menjemputmu pulang karena sudah terlalu malam."
	else:
		_modal_subtitle.text = "Tidur yang nyenyak di rumah. Esok pagi cerita berlanjut."

	if summary_lines.is_empty():
		var empty_lbl := _make_label("Hari yang tenang di lembah desa.", 14, COL_INK_MUTED)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_body.add_child(empty_lbl)
	else:
		for line in summary_lines:
			var l := _make_label("— %s" % str(line), 14, COL_INK)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_modal_body.add_child(l)

	var next_btn := _make_modal_btn("Mulai Hari %d" % (day + 1), COL_SAGE)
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
		"minute": float(state.get("minute", 510.0)),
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

	# Layer 1: Minimal floating 3D projected labels
	_labels_layer = Control.new()
	_labels_layer.name = "ProjectedLabels"
	_labels_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_labels_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_labels_layer)

	for loc in TerrainData.LOCATIONS:
		var id_s: String = str(loc["id"])
		var btn := Button.new()
		btn.text = str(loc["name"])
		btn.add_theme_font_size_override("font_size", 11)
		var empty_sb := StyleBoxEmpty.new()
		empty_sb.content_margin_left = 12
		empty_sb.content_margin_right = 6
		empty_sb.content_margin_top = 2
		empty_sb.content_margin_bottom = 2
		var hover_sb := _make_flat_box(Color(0.10, 0.14, 0.18, 0.42), Color(0.97, 0.95, 0.90, 0.45), 10, 1, 12, 2)
		btn.add_theme_stylebox_override("normal", empty_sb)
		btn.add_theme_stylebox_override("hover", hover_sb)
		btn.add_theme_stylebox_override("pressed", hover_sb)
		btn.add_theme_color_override("font_color", COL_IVORY)
		btn.add_theme_color_override("font_shadow_color", COL_SHADOW)
		btn.add_theme_constant_override("shadow_offset_x", 0)
		btn.add_theme_constant_override("shadow_offset_y", 2)
		btn.add_theme_constant_override("shadow_outline_size", 5)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.visible = false
		btn.set_meta("tx", float(loc.get("ix", loc.get("x", 0.0))))
		btn.set_meta("tz", float(loc.get("iz", loc.get("z", 0.0))))

		var dot := ColorRect.new()
		dot.color = COL_OPEN_DOT
		dot.size = Vector2(5, 5)
		dot.position = Vector2(3, 8)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(dot)
		btn.set_meta("dot_node", dot)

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

	_build_top_left_hud()
	_build_top_right_hud()
	_build_curfew_banner()
	_build_drawer()
	_build_bottom_controls()
	_build_toast()
	_build_modal()

	# Layer 3: Borderless floating Title Screen over live sky & meadow
	_build_title_screen()


func _build_top_left_hud() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.offset_left = 18
	box.offset_top = 14
	box.offset_right = 320
	box.offset_bottom = 96
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(box)

	# Row 1: Clock + Day + Phase + subtle inline speed toggles
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	row1.alignment = BoxContainer.ALIGNMENT_BEGIN
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row1)

	_clock_label = _make_sky_label("08:30", 22, COL_IVORY)
	row1.add_child(_clock_label)

	var meta_v := VBoxContainer.new()
	meta_v.add_theme_constant_override("separation", -2)
	meta_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_child(meta_v)

	_day_label = _make_sky_label("Senin · Hari 1", 11, COL_IVORY_SOFT)
	meta_v.add_child(_day_label)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_v.add_child(sub_row)

	_phase_label = _make_sky_label("Pagi", 10, Color(0.98, 0.90, 0.72, 0.92))
	sub_row.add_child(_phase_label)

	var dot_sep := _make_sky_label("·", 10, Color(0.95, 0.93, 0.88, 0.45))
	sub_row.add_child(dot_sep)

	var speeds: Array = [
		{"mul": 0.0, "label": "||", "tip": "Jeda waktu"},
		{"mul": 1.0, "label": "1×", "tip": "Normal"},
		{"mul": 3.0, "label": "3×", "tip": "Cepat"},
		{"mul": 10.0, "label": "10×", "tip": "Ngebut"},
	]
	for sp in speeds:
		var mul_val: float = float(sp["mul"])
		var sbtn := Button.new()
		sbtn.text = str(sp["label"])
		sbtn.tooltip_text = str(sp["tip"])
		sbtn.flat = true
		sbtn.add_theme_font_size_override("font_size", 10)
		sbtn.add_theme_color_override("font_color", COL_GOLD_BAR if absf(mul_val - 1.0) < 0.05 else Color(0.95, 0.93, 0.88, 0.62))
		sbtn.add_theme_color_override("font_shadow_color", COL_SHADOW)
		sbtn.add_theme_constant_override("shadow_offset_x", 0)
		sbtn.add_theme_constant_override("shadow_offset_y", 2)
		sbtn.add_theme_constant_override("shadow_outline_size", 5)
		sbtn.custom_minimum_size = Vector2(20, 16)
		var eb := StyleBoxEmpty.new()
		sbtn.add_theme_stylebox_override("normal", eb)
		sbtn.add_theme_stylebox_override("hover", eb)
		sbtn.add_theme_stylebox_override("pressed", eb)
		sbtn.add_theme_stylebox_override("focus", eb)
		sbtn.pressed.connect(func() -> void:
			_current_speed = mul_val
			speed_changed.emit(mul_val)
		)
		sub_row.add_child(sbtn)
		_speed_buttons[mul_val] = sbtn

	# Row 2: Two ultra-slim 4px bars + Rp pocket money directly floating
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	row2.alignment = BoxContainer.ALIGNMENT_BEGIN
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row2)

	_energy_bar = _add_slim_bar(row2, "bolt", COL_GOLD_BAR, 62)
	_mood_bar = _add_slim_bar(row2, "heart", COL_CORAL_BAR, 62)
	_money_label = _make_sky_label("Rp 5.000", 12, Color("#f7f2e6"))
	row2.add_child(_money_label)


func _build_top_right_hud() -> void:
	var col_box := VBoxContainer.new()
	col_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	col_box.offset_left = -168
	col_box.offset_right = -16
	col_box.offset_top = 14
	col_box.offset_bottom = 176
	col_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	col_box.add_theme_constant_override("separation", 8)
	col_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(col_box)

	# Row 1: Circular compass minimap aligned right
	var mm_row := HBoxContainer.new()
	mm_row.alignment = BoxContainer.ALIGNMENT_END
	mm_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col_box.add_child(mm_row)

	_minimap = _CompassMinimap.new()
	_minimap.custom_minimum_size = Vector2(92, 92)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm_row.add_child(_minimap)

	# Row 2: 4 circular translucent ghost icon buttons
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 6)
	btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col_box.add_child(btn_row)

	var sched_btn := _make_ghost_circle_btn("calendar", "Jadwal")
	sched_btn.pressed.connect(func() -> void:
		_drawer_open = not _drawer_open
		_drawer_panel.visible = _drawer_open
		_play_cb_sfx("tap")
	)
	btn_row.add_child(sched_btn)

	var bag_btn := _make_ghost_circle_btn("bag", "Tas")
	bag_btn.pressed.connect(func() -> void:
		_play_cb_sfx("tap")
		_open_bag_modal()
	)
	btn_row.add_child(bag_btn)

	var cam_wrap := _make_ghost_circle_btn("cam", "Kamera")
	_cam_btn = cam_wrap
	_cam_btn.pressed.connect(func() -> void:
		_is_chase_cam = not _is_chase_cam
		set_camera_mode_label(_is_chase_cam)
		camera_mode_toggled.emit()
	)
	btn_row.add_child(cam_wrap)

	_cam_label = _make_sky_label("Dekat", 9, COL_IVORY_SOFT)
	_cam_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cam_label.visible = false
	btn_row.add_child(_cam_label)

	_sound_btn = _make_ghost_circle_btn("sound_on", "Suara")
	_sound_icon = _sound_btn.get_meta("icon_node", null)
	_sound_btn.pressed.connect(func() -> void:
		_sound_on = not _sound_on
		set_sound_state(_sound_on)
		sound_toggled.emit(_sound_on)
	)
	btn_row.add_child(_sound_btn)


func _build_curfew_banner() -> void:
	_curfew_banner = PanelContainer.new()
	_curfew_banner.add_theme_stylebox_override("panel", _make_flat_box(COL_CURFEW_BG, Color(0.95, 0.78, 0.72, 0.45), 14, 1, 14, 4))
	_curfew_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_curfew_banner.offset_left = -210
	_curfew_banner.offset_right = 210
	_curfew_banner.offset_top = 18
	_curfew_banner.offset_bottom = 44
	_curfew_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curfew_banner.visible = false
	_hud_layer.add_child(_curfew_banner)

	_curfew_label = _make_label("Lewat pukul 17:00 — waktunya pulang", 11, COL_IVORY)
	_curfew_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_curfew_banner.add_child(_curfew_label)


func _build_drawer() -> void:
	_drawer_panel = PanelContainer.new()
	_drawer_panel.add_theme_stylebox_override("panel", _make_flat_box(Color(0.09, 0.13, 0.16, 0.74), COL_GHOST_RIM, 12, 1, 12, 10))
	_drawer_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_drawer_panel.offset_left = -268
	_drawer_panel.offset_right = -18
	_drawer_panel.offset_top = 156
	_drawer_panel.offset_bottom = 436
	_drawer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_drawer_panel.visible = false
	_hud_layer.add_child(_drawer_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_drawer_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := _make_label("Jadwal Desa", 13, COL_IVORY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close_b := Button.new()
	close_b.text = "×"
	close_b.flat = true
	close_b.custom_minimum_size = Vector2(24, 24)
	close_b.add_theme_font_size_override("font_size", 16)
	close_b.add_theme_color_override("font_color", COL_IVORY_SOFT)
	close_b.pressed.connect(func() -> void:
		_drawer_open = false
		_drawer_panel.visible = false
	)
	hdr.add_child(close_b)

	var line := ColorRect.new()
	line.color = Color(0.97, 0.95, 0.90, 0.18)
	line.custom_minimum_size = Vector2(0, 1)
	vbox.add_child(line)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_drawer_list = VBoxContainer.new()
	_drawer_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_drawer_list)

	for loc in TerrainData.LOCATIONS:
		var id_s: String = str(loc["id"])
		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var n_sb := _make_flat_box(Color(1, 1, 1, 0.0), Color(0, 0, 0, 0), 6, 0, 4, 2)
		var h_sb := _make_flat_box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 6, 0, 4, 2)
		row_btn.add_theme_stylebox_override("normal", n_sb)
		row_btn.add_theme_stylebox_override("hover", h_sb)
		row_btn.add_theme_stylebox_override("pressed", h_sb)
		row_btn.custom_minimum_size = Vector2(0, 34)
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

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_theme_constant_override("separation", -1)
		rh.add_child(info_v)

		info_v.add_child(_make_label(str(loc["name"]), 11, COL_IVORY))
		info_v.add_child(_make_label(str(loc.get("hours", "")), 9, Color(0.92, 0.90, 0.85, 0.62)))

		var badge := _make_label("Buka", 10, COL_OPEN_DOT)
		badge.custom_minimum_size = Vector2(36, 0)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rh.add_child(badge)

		_drawer_rows[id_s] = {"button": row_btn, "badge": badge}


func _build_bottom_controls() -> void:
	# Bottom-left: ultra-subtle translucent joystick (appears clearly when touched)
	_joystick = _JoystickControl.new()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 20
	_joystick.offset_right = 144
	_joystick.offset_top = -144
	_joystick.offset_bottom = -20
	_joystick.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_layer.add_child(_joystick)

	# Bottom-right: subtle camera controls + contextual action button ONLY when near a location
	var right_box := VBoxContainer.new()
	right_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_box.offset_left = -220
	right_box.offset_right = -18
	right_box.offset_top = -112
	right_box.offset_bottom = -18
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_theme_constant_override("separation", 8)
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(right_box)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_END
	act_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(act_row)

	_action_btn = Button.new()
	_action_btn.text = "Masuk"
	_action_btn.visible = false
	_action_btn.disabled = true
	_action_btn.add_theme_font_size_override("font_size", 13)
	_action_btn.add_theme_stylebox_override("normal", _make_flat_box(Color(0.77, 0.43, 0.30, 0.88), COL_GHOST_RIM, 18, 1, 16, 8))
	_action_btn.add_theme_stylebox_override("hover", _make_flat_box(Color(0.84, 0.49, 0.35, 0.94), COL_IVORY, 18, 1, 16, 8))
	_action_btn.add_theme_stylebox_override("pressed", _make_flat_box(Color(0.65, 0.34, 0.22, 0.95), COL_IVORY, 18, 1, 16, 8))
	_action_btn.add_theme_color_override("font_color", COL_IVORY)
	_action_btn.pressed.connect(func() -> void:
		if not _nearest_loc.is_empty():
			var cb: Callable = _active_callbacks.get("on_open_nearest", Callable())
			if cb.is_valid():
				cb.call(_nearest_loc)
			else:
				walk_to_requested.emit(float(_nearest_loc.get("ix", _nearest_loc["x"])), float(_nearest_loc.get("iz", _nearest_loc["z"])), str(_nearest_loc["id"]))
	)
	act_row.add_child(_action_btn)

	var cam_row := HBoxContainer.new()
	cam_row.alignment = BoxContainer.ALIGNMENT_END
	cam_row.add_theme_constant_override("separation", 5)
	cam_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(cam_row)

	var rot_l := _make_ghost_small("↺")
	rot_l.pressed.connect(func() -> void: camera_yaw_delta.emit(-0.35))
	cam_row.add_child(rot_l)

	var rot_r := _make_ghost_small("↻")
	rot_r.pressed.connect(func() -> void: camera_yaw_delta.emit(0.35))
	cam_row.add_child(rot_r)

	var z_out := _make_ghost_small("−")
	z_out.pressed.connect(func() -> void: zoom_delta.emit(1.0))
	cam_row.add_child(z_out)

	var z_in := _make_ghost_small("+")
	z_in.pressed.connect(func() -> void: zoom_delta.emit(-1.0))
	cam_row.add_child(z_in)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", _make_flat_box(Color(0.11, 0.14, 0.17, 0.78), COL_GHOST_RIM, 14, 1, 16, 6))
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -200
	_toast_panel.offset_right = 200
	_toast_panel.offset_top = -76
	_toast_panel.offset_bottom = -42
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_hud_layer.add_child(_toast_panel)

	_toast_label = _make_label("", 12, COL_IVORY)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)


func _build_modal() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.08, 0.10, 0.12, 0.48)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	_root.add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_backdrop.add_child(center)

	# Clean warm linen paper modal with subtle 1px umber hairline border
	_modal_card = PanelContainer.new()
	_modal_card.custom_minimum_size = Vector2(490, 270)
	_modal_card.add_theme_stylebox_override("panel", _make_flat_box(COL_LINEN, COL_UMBER_LINE, 10, 1, 22, 18))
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

	_modal_title = _make_label("Lokasi", 20, COL_INK)
	title_v.add_child(_modal_title)
	_modal_subtitle = _make_label("", 12, COL_INK_MUTED)
	_modal_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_v.add_child(_modal_subtitle)

	var x_btn := Button.new()
	x_btn.text = "×"
	x_btn.flat = true
	x_btn.custom_minimum_size = Vector2(30, 30)
	x_btn.add_theme_font_size_override("font_size", 20)
	x_btn.add_theme_color_override("font_color", COL_INK_MUTED)
	x_btn.add_theme_color_override("font_hover_color", COL_INK)
	x_btn.pressed.connect(func() -> void:
		_play_cb_sfx("tap")
		close_modal()
	)
	hdr.add_child(x_btn)

	var div := ColorRect.new()
	div.color = Color(0.48, 0.41, 0.33, 0.28)
	div.custom_minimum_size = Vector2(0, 1)
	vbox.add_child(div)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 178)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 7)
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

	# Very delicate vertical atmospheric gradient — leaves the sunlit meadow & clouds wide open!
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = -36
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	var title := _make_sky_label("Bocil Simulator", 46, COL_IVORY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 8)
	title.add_theme_color_override("font_shadow_color", Color(0.08, 0.14, 0.22, 0.80))
	vbox.add_child(title)

	var desc := _make_sky_label("Cerita masa kecil di lembah desa", 15, Color(0.98, 0.96, 0.90, 0.96))
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_constant_override("shadow_offset_x", 0)
	desc.add_theme_constant_override("shadow_offset_y", 2)
	desc.add_theme_constant_override("shadow_outline_size", 5)
	desc.add_theme_color_override("font_shadow_color", Color(0.08, 0.14, 0.22, 0.78))
	vbox.add_child(desc)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(gap)

	var play_btn := Button.new()
	play_btn.text = "Mulai"
	play_btn.custom_minimum_size = Vector2(180, 44)
	play_btn.add_theme_font_size_override("font_size", 16)
	play_btn.add_theme_stylebox_override("normal", _make_flat_box(Color(0.77, 0.43, 0.30, 0.92), Color(0.98, 0.95, 0.88, 0.78), 22, 1, 28, 8))
	play_btn.add_theme_stylebox_override("hover", _make_flat_box(Color(0.84, 0.49, 0.35, 0.97), COL_IVORY, 22, 1, 28, 8))
	play_btn.add_theme_stylebox_override("pressed", _make_flat_box(Color(0.66, 0.35, 0.23, 0.98), COL_IVORY, 22, 1, 28, 8))
	play_btn.add_theme_color_override("font_color", COL_IVORY)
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
	_reset_title_btn.text = "Ulang dari Hari 1"
	_reset_title_btn.flat = true
	_reset_title_btn.add_theme_font_size_override("font_size", 11)
	_reset_title_btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 0.88))
	_reset_title_btn.add_theme_color_override("font_shadow_color", COL_SHADOW)
	_reset_title_btn.add_theme_constant_override("shadow_offset_x", 0)
	_reset_title_btn.add_theme_constant_override("shadow_offset_y", 2)
	_reset_title_btn.add_theme_constant_override("shadow_outline_size", 5)
	var empty_r := StyleBoxEmpty.new()
	_reset_title_btn.add_theme_stylebox_override("normal", empty_r)
	_reset_title_btn.add_theme_stylebox_override("hover", empty_r)
	_reset_title_btn.visible = has_save()
	_reset_title_btn.pressed.connect(func() -> void:
		delete_save()
		_reset_title_btn.visible = false
		reset_requested.emit()
		show_toast("Cerita desa dimulai ulang dari Hari 1")
	)
	var rst_wrap := CenterContainer.new()
	rst_wrap.add_child(_reset_title_btn)
	vbox.add_child(rst_wrap)


# --- Modals Logic for ALL 11 Locations + Bag (clean copy, zero emoji spam) ---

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

	_modal_title.text = "Tas"
	_modal_subtitle.text = "Uang jajan: Rp %s  ·  Hasil kebun dan alas bisa dijual di Warung Bu Siti" % _format_rupiah(int(_active_state.get("money", 0)))

	var inv: Dictionary = _active_state["inventory"]
	var any_item: bool = false
	for k in ITEM_LABELS.keys():
		var count: int = int(inv.get(k, 0))
		if count <= 0:
			continue
		any_item = true
		var row := HBoxContainer.new()
		_modal_body.add_child(row)
		var lbl := _make_label("%s  ×%d" % [str(ITEM_LABELS[k]), count], 14, COL_INK)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		if k == "es_lilin" or k == "cilok":
			var eat_btn := _make_modal_btn("Makan", COL_SAGE)
			eat_btn.custom_minimum_size = Vector2(84, 30)
			eat_btn.pressed.connect(func() -> void:
				inv[k] = max(0, int(inv.get(k, 0)) - 1)
				if k == "es_lilin":
					_apply_delta(18.0, 14.0, 0, 10.0, "Makan Es Lilin dingin (+18 Energi, +14 Mood)")
				else:
					_apply_delta(32.0, 16.0, 0, 10.0, "Makan Cilok hangat (+32 Energi, +16 Mood)")
				_play_cb_sfx("coin")
				_open_bag_modal()
			)
			row.add_child(eat_btn)
		elif SELL_PRICES.has(k):
			var p_lbl := _make_label("Rp %s" % _format_rupiah(int(SELL_PRICES[k])), 12, COL_INK_MUTED)
			row.add_child(p_lbl)

	if not any_item:
		var empty := _make_label("Tas masih kosong. Coba berkebun, turun ke sungai, atau jelajah alas.", 13, COL_INK_MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_body.add_child(empty)

	var ok := _make_modal_btn("Tutup", COL_UMBER_LINE)
	ok.pressed.connect(func() -> void: close_modal())
	_modal_footer.add_child(ok)


func _rebuild_location_modal() -> void:
	_clear_modal()
	var loc_id: String = str(_active_loc.get("id", ""))
	var loc_name: String = str(_active_loc.get("name", ""))
	var hours: String = str(_active_loc.get("hours", ""))
	var day: int = int(_active_state.get("day", 1))
	var minute: float = float(_active_state.get("minute", 510.0))
	var is_open: bool = _is_location_open(_active_loc, minute, day)

	_modal_title.text = loc_name
	_modal_subtitle.text = "%s  ·  Sekarang %s (%s)" % [hours, _format_clock(minute), "Buka" if is_open else "Tutup"]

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
			_modal_body.add_child(_make_label("Tidak ada aktivitas khusus di sini.", 13, COL_INK_MUTED))

	var close_btn := _make_modal_btn("Tutup", COL_UMBER_LINE)
	close_btn.custom_minimum_size = Vector2(92, 34)
	close_btn.pressed.connect(func() -> void:
		_play_cb_sfx("tap")
		close_modal()
	)
	_modal_footer.add_child(close_btn)


func _fill_rumah(minute: float) -> void:
	_add_modal_info("Rumah keluarga yang tenang. Bisa istirahat kapan saja, atau tidur ganti hari mulai pukul 17:00.")
	_add_modal_choice("Istirahat Sejenak", "+25 Energi · +30 mnt", COL_SAGE, func() -> void:
		_apply_delta(25.0, 5.0, 0, 30.0, "Istirahat sebentar di rumah")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("Tidur Siang", "+45 Energi · +10 Mood · +60 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(45.0, 10.0, 0, 60.0, "Tidur siang pulas di kamar")
		_play_cb_sfx("sleep")
		_rebuild_location_modal()
	)
	var can_sleep: bool = minute >= 1020.0
	_add_modal_choice(
		"Tidur Ganti Hari",
		"Pulihkan energi ke besok pagi" if can_sleep else "Mulai pukul 17:00",
		COL_SLATE_BLUE if can_sleep else COL_CLOSED_DOT,
		func() -> void:
			if not can_sleep:
				_play_cb_sfx("closed")
				show_toast("Belum sore. Tidur malam bisa mulai pukul 17:00.")
				return
			_play_cb_sfx("sleep")
			close_modal()
			var on_sleep: Callable = _active_callbacks.get("on_sleep", Callable())
			if on_sleep.is_valid():
				on_sleep.call(false)
	)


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
			status_parts.append("Petak %d kosong" % (i + 1))
			has_empty = true
		elif stage >= 3:
			status_parts.append("Petak %d %s siap panen" % [i + 1, crop.capitalize()])
			has_ripe = true
		else:
			status_parts.append("Petak %d %s (T%d%s)" % [i + 1, crop.capitalize(), stage, " tersiram" if watered else ""])
			if not watered:
				has_unwatered = true

	_add_modal_info("Bedengan: " + " · ".join(status_parts))
	if not is_open:
		_add_modal_info("Kebun sudah gelap. Kembali pukul 05:30–17:00.")
		return

	_add_modal_choice("Tanam Cabai", "Rp 500 · -8 Energi" if has_empty else "Semua petak terisi", COL_TERRACOTTA if has_empty else COL_CLOSED_DOT, func() -> void:
		_plant_crop("cabai", 500)
	)
	_add_modal_choice("Tanam Sawi", "Rp 400 · -8 Energi" if has_empty else "Semua petak terisi", COL_SAGE if has_empty else COL_CLOSED_DOT, func() -> void:
		_plant_crop("sawi", 400)
	)
	_add_modal_choice("Siram Tanaman", "Percepat tumbuh · -6 Energi" if has_unwatered else "Sudah tersiram", COL_SLATE_BLUE if has_unwatered else COL_CLOSED_DOT, func() -> void:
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
	_add_modal_choice("Panen Hasil Matang", "Masuk ke Tas · +12 Mood" if has_ripe else "Belum ada yang matang", Color("#b88535") if has_ripe else COL_CLOSED_DOT, func() -> void:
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
			_apply_delta(-5.0, 12.0, 0, 15.0, "Panen %d petak kebun segar" % harvested)
			_play_cb_sfx("coin")
		else:
			_play_cb_sfx("closed")
			show_toast("Belum ada tanaman siap panen.")
		_rebuild_location_modal()
	)
	_add_modal_choice("Timba Air Sumur", "+Rp 1.000 · -14 Energi", COL_SLATE_BLUE, func() -> void:
		_apply_delta(-14.0, 2.0, 1000, 25.0, "Timba air sumur (+Rp 1.000)")
		_play_cb_sfx("splash")
		_rebuild_location_modal()
	)


func _plant_crop(crop: String, cost: int) -> void:
	if int(_active_state.get("money", 0)) < cost:
		_play_cb_sfx("closed")
		show_toast("Uang jajan kurang untuk beli bibit.")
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
			_apply_delta(-8.0, 4.0, -cost, 20.0, "Menanam bibit %s (-Rp %s)" % [crop, _format_rupiah(cost)])
			_play_cb_sfx("tap")
			_rebuild_location_modal()
			return
	_play_cb_sfx("closed")
	show_toast("Semua petak kebun sudah terisi.")


func _fill_sekolah(is_open: bool, day: int) -> void:
	var is_sunday: bool = ((day - 1) % 7) == 6
	if is_sunday:
		_add_modal_info("Hari Minggu — SD Negeri 01 libur. Nikmati hari santai di desa.")
		return
	if not is_open:
		_add_modal_info("Gerbang sekolah tutup. Jam masuk 07:00–12:00 (Minggu libur).")
		return

	_add_modal_info("Halaman SD Negeri 01 ramai. Bendera Merah Putih berkibar diterpa angin pagi.")
	var done_today: bool = int(_active_state.get("school_done_day", 0)) == day
	_add_modal_choice("Masuk Belajar", "+Rp 1.500 · +12 Mood · +60 mnt" if not done_today else "Sudah belajar hari ini", COL_SAGE if not done_today else COL_CLOSED_DOT, func() -> void:
		if done_today:
			_play_cb_sfx("closed")
			show_toast("Kamu sudah ikut pelajaran hari ini.")
			return
		_active_state["school_done_day"] = day
		_apply_delta(-18.0, 12.0, 1500, 60.0, "Rajin belajar di SD Negeri 01 (+Rp 1.500)")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)
	_add_modal_choice("Jajan Kantin", "Rp 1.500 · +20 Energi · +12 Mood", COL_TERRACOTTA, func() -> void:
		if not _try_spend(1500):
			return
		_apply_delta(20.0, 12.0, 0, 20.0, "Jajan kantin SD")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)
	_add_modal_choice("Main di Halaman", "+10 Mood · -10 Energi", COL_SLATE_BLUE, func() -> void:
		_apply_delta(-10.0, 10.0, 0, 25.0, "Main di halaman SD")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_warung(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Warung Bu Siti tutup. Buka setiap hari pukul 06:00–20:00.")
		return
	_add_modal_info("Warung Bu Siti terasa hangat dengan toples kerupuk dan kucing oranye yang tidur di samping.")
	_add_modal_choice("Es Lilin", "Rp 1.000 · +18 Energi · +14 Mood", COL_SLATE_BLUE, func() -> void:
		if not _try_spend(1000):
			return
		_apply_delta(18.0, 14.0, 0, 10.0, "Beli Es Lilin di Warung Bu Siti")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)
	_add_modal_choice("Cilok Panas", "Rp 2.000 · +32 Energi · +16 Mood", COL_TERRACOTTA, func() -> void:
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
		"Jual Hasil Kebun dan Alas",
		"+Rp %s" % _format_rupiah(total_val) if total_val > 0 else "Belum ada barang jualan",
		COL_SAGE if total_val > 0 else COL_CLOSED_DOT,
		func() -> void:
			if total_val <= 0:
				_play_cb_sfx("closed")
				show_toast("Belum ada hasil kebun atau alas untuk dijual.")
				return
			for k in SELL_PRICES.keys():
				inv[k] = 0
			_apply_delta(0.0, 8.0, total_val, 15.0, "Jual hasil ke Bu Siti (+Rp %s)" % _format_rupiah(total_val))
			_play_cb_sfx("coin")
			_rebuild_location_modal()
	)


func _fill_ps(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Rolling door Rental PS Bang Jeko tutup. Buka pukul 12:00–17:00.")
		return
	_add_modal_info("Layar TV tabung menyala biru. Raka sedang menunggu untuk main bersama.")
	_add_modal_choice("Main Winning Eleven", "Rp 2.000 · +28 Mood · +45 mnt", COL_SLATE_BLUE, func() -> void:
		if not _try_spend(2000):
			return
		_apply_delta(-10.0, 28.0, 0, 45.0, "Mabar Winning Eleven di Rental PS")
		_play_cb_sfx("ps")
		_rebuild_location_modal()
	)
	_add_modal_choice("Main CTR Balapan", "Rp 2.000 · +32 Mood · +45 mnt", COL_TERRACOTTA, func() -> void:
		if not _try_spend(2000):
			return
		_apply_delta(-10.0, 32.0, 0, 45.0, "Balapan CTR seru di Rental PS")
		_play_cb_sfx("ps")
		_rebuild_location_modal()
	)
	_add_modal_choice("Nonton Teman Main", "Gratis · +10 Mood · +20 mnt", COL_SAGE, func() -> void:
		_apply_delta(0.0, 10.0, 0, 20.0, "Nonton Raka main PS")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_posronda(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Pos Ronda ramai mulai pukul 17:00–21:00.")
		return
	_add_modal_info("Lentera hangat menyala. Warga desa berbagi cerita malam di pos ronda.")
	_add_modal_choice("Dengar Cerita Ronda", "+22 Mood · -5 Energi · +35 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(-5.0, 22.0, 0, 35.0, "Mendengar cerita ronda penuh tawa")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("Teh Hangat", "Rp 500 · +22 Energi · +10 Mood", COL_SAGE, func() -> void:
		if not _try_spend(500):
			return
		_apply_delta(22.0, 10.0, 0, 15.0, "Minum teh hangat di Pos Ronda")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)
	_add_modal_choice("Pukul Kentongan", "+8 Mood · +10 mnt", COL_UMBER_LINE, func() -> void:
		_apply_delta(0.0, 8.0, 0, 10.0, "Memukul kentongan bambu")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)


func _fill_lapangan(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Lapangan kosong. Ramai bersama Budi pukul 12:00–17:00.")
		return
	_add_modal_info("Budi sudah menunggu di tengah lapangan. Angin sore pas untuk main bola.")
	_add_modal_choice("Tendang Bola Bareng Budi", "+18 Mood · -14 Energi · +30 mnt", COL_SAGE, func() -> void:
		_apply_delta(-14.0, 18.0, 0, 30.0, "Latihan tendang bola bersama Budi")
		_play_cb_sfx("kick")
		var kb: Callable = _active_callbacks.get("on_kick_ball", Callable())
		if kb.is_valid():
			kb.call()
		_rebuild_location_modal()
	)
	_add_modal_choice("Tanding Bola Sore", "+30 Mood · -24 Energi · +55 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(-24.0, 30.0, 0, 55.0, "Tanding bola sore di lapangan")
		_play_cb_sfx("kick")
		var kb: Callable = _active_callbacks.get("on_kick_ball", Callable())
		if kb.is_valid():
			kb.call()
		_rebuild_location_modal()
	)
	_add_modal_choice("Istirahat di Pinggir", "+15 Energi · +15 mnt", COL_SLATE_BLUE, func() -> void:
		_apply_delta(15.0, 4.0, 0, 15.0, "Duduk santai di pinggir lapangan")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_sungai(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Sungai tutup lewat pukul 15:00 (buka 07:00–15:00).")
		return
	_add_modal_info("Air sungai jernih mengalir tenang di bawah jembatan bambu.")
	_add_modal_choice("Mandi dan Berenang", "+28 Mood · +10 Energi · +40 mnt", COL_SLATE_BLUE, func() -> void:
		_apply_delta(10.0, 28.0, 0, 40.0, "Berenang segar di sungai desa")
		_play_cb_sfx("splash")
		_rebuild_location_modal()
	)
	_add_modal_choice("Cari Ikan Kali", "+1 Ikan Kali · -15 Energi", COL_SAGE, func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		inv["ikan"] = int(inv.get("ikan", 0)) + 1
		_apply_delta(-15.0, 10.0, 0, 45.0, "Dapat 1 Ikan Kali segar")
		_play_cb_sfx("splash")
		_rebuild_location_modal()
	)
	_add_modal_choice("Kumpul Batu Kali", "+1 Batu Kali · -10 Energi", COL_UMBER_LINE, func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		inv["batu"] = int(inv.get("batu", 0)) + 1
		_apply_delta(-10.0, 6.0, 0, 25.0, "Menemukan Batu Kali halus")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)


func _fill_alas(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Alas sudah gelap. Jelajah aman pukul 08:00–16:30.")
		return
	_add_modal_info("Hutan desa rimbun di lereng timur dengan jambu liar dan kumbang tanduk.")
	_add_modal_choice("Petik Jambu Alas", "+1 Jambu Alas · +10 Mood · -12 Energi", COL_TERRACOTTA, func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		inv["jambu"] = int(inv.get("jambu", 0)) + 1
		_apply_delta(-12.0, 10.0, 0, 35.0, "Dapat Jambu Alas manis")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("Cari Kumbang Tanduk", "Peluang langka · -16 Energi", COL_SAGE, func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		if randf() < 0.62:
			inv["kumbang"] = int(inv.get("kumbang", 0)) + 1
			_apply_delta(-16.0, 20.0, 0, 40.0, "Menangkap Kumbang Tanduk")
			_play_cb_sfx("coin")
		else:
			inv["jambu"] = int(inv.get("jambu", 0)) + 1
			_apply_delta(-16.0, 8.0, 0, 40.0, "Belum ketemu kumbang, dapat Jambu Alas")
			_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("Cari Koin / Ketapel", "Bonus Rp 1.000–3.000 · -14 Energi", Color("#b88535"), func() -> void:
		var inv: Dictionary = _active_state["inventory"]
		if int(inv.get("ketapel", 0)) == 0 and randf() < 0.45:
			inv["ketapel"] = 1
			_apply_delta(-14.0, 22.0, 0, 35.0, "Menemukan Ketapel Kayu")
		else:
			var bonus: int = [1000, 1500, 2000, 3000][randi() % 4]
			_apply_delta(-14.0, 12.0, bonus, 35.0, "Menemukan koin (+Rp %s)" % _format_rupiah(bonus))
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)


func _fill_mushola(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Mushola tutup larut malam. Buka pukul 05:00–21:00.")
		return
	_add_modal_info("Mushola Al-Ikhlas di bukit barat terasa sejuk dan damai. Pak Ustadz menyapa ramah.")
	_add_modal_choice("Sholat dan Tenangkan Hati", "+24 Mood · +12 Energi · +25 mnt", COL_SAGE, func() -> void:
		_apply_delta(12.0, 24.0, 0, 25.0, "Sholat tenang di Mushola Al-Ikhlas")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)
	_add_modal_choice("Ngaji Sore Bareng Ustadz", "+20 Mood · +10 Energi · +40 mnt", COL_SLATE_BLUE, func() -> void:
		_apply_delta(10.0, 20.0, 0, 40.0, "Ngaji sore bersama Pak Ustadz")
		_play_cb_sfx("tap")
		_rebuild_location_modal()
	)
	_add_modal_choice("Pukul Bedug Lembut", "+8 Mood · +10 mnt", COL_UMBER_LINE, func() -> void:
		_apply_delta(0.0, 8.0, 0, 10.0, "Suara bedug terdengar lembut")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)


func _fill_bukit(is_open: bool) -> void:
	if not is_open:
		_add_modal_info("Gardu Pandang Bukit terlalu gelap malam ini. Datang pukul 05:30–18:30.")
		return
	_add_modal_info("Dari puncak bukit utara, seluruh lembah desa, sungai, sawah, dan awan tampak luas.")
	_add_modal_choice("Nikmati Angin Lembah", "+38 Mood · +15 Energi · +35 mnt", COL_SAGE, func() -> void:
		_apply_delta(15.0, 38.0, 0, 35.0, "Menikmati angin sejuk puncak bukit")
		_play_cb_sfx("bell")
		_rebuild_location_modal()
	)
	_add_modal_choice("Simpan Foto Kenangan", "+30 Mood · +20 mnt", COL_TERRACOTTA, func() -> void:
		_apply_delta(0.0, 30.0, 0, 20.0, "Foto kenangan lembah desa tersimpan")
		_play_cb_sfx("coin")
		_rebuild_location_modal()
	)


func _add_modal_info(text: String) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_flat_box(COL_LINEN_ALT, Color(0.48, 0.41, 0.33, 0.22), 6, 1, 12, 8))
	var lbl := _make_label(text, 12, COL_INK)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(lbl)
	_modal_body.add_child(panel)


func _add_modal_choice(title: String, desc: String, col: Color, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 42)
	btn.add_theme_stylebox_override("normal", _make_flat_box(col, Color(0.2, 0.16, 0.12, 0.18), 7, 1, 0, 0))
	btn.add_theme_stylebox_override("hover", _make_flat_box(col.lightened(0.08), Color(0.2, 0.16, 0.12, 0.28), 7, 1, 0, 0))
	btn.add_theme_stylebox_override("pressed", _make_flat_box(col.darkened(0.10), Color(0.2, 0.16, 0.12, 0.32), 7, 1, 0, 0))
	btn.pressed.connect(on_press)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hbox)

	var pad_l := Control.new()
	pad_l.custom_minimum_size = Vector2(14, 0)
	pad_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(pad_l)

	var t_lbl := _make_label(title, 13, COL_IVORY)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(t_lbl)

	var d_lbl := _make_label(desc, 11, Color(0.98, 0.96, 0.90, 0.88))
	d_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(d_lbl)

	var pad_r := Control.new()
	pad_r.custom_minimum_size = Vector2(14, 0)
	pad_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(pad_r)

	_modal_body.add_child(btn)
	return btn


func _try_spend(cost: int) -> bool:
	if int(_active_state.get("money", 0)) < cost:
		_play_cb_sfx("closed")
		show_toast("Uang jajan tidak cukup (butuh Rp %s)." % _format_rupiah(cost))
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
		_active_state["minute"] = float(_active_state.get("minute", 510.0)) + d_min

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
	return minute >= float(loc.get("open_min", 0)) and minute <= float(loc.get("close_min", 1440))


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
	return "%02d:%02d" % [m_int / 60, m_int % 60]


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


func _make_flat_box(bg: Color, border: Color, radius: int, bw: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_label(txt: String, font_size: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_sky_label(txt: String, font_size: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", COL_SHADOW)
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_constant_override("shadow_outline_size", 5)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_ghost_circle_btn(icon_kind: String, tip: String) -> Button:
	var b := Button.new()
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(32, 32)
	b.add_theme_stylebox_override("normal", _make_flat_box(COL_GHOST_BG, COL_GHOST_RIM, 16, 1, 0, 0))
	b.add_theme_stylebox_override("hover", _make_flat_box(COL_GHOST_BG_HI, COL_IVORY, 16, 1, 0, 0))
	b.add_theme_stylebox_override("pressed", _make_flat_box(COL_GHOST_BG_HI, COL_IVORY, 16, 1, 0, 0))
	var ic := _VectorIcon.new()
	ic.kind = icon_kind
	ic.tint = COL_IVORY
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	b.set_meta("icon_node", ic)
	return b


func _make_ghost_small(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(28, 28)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_stylebox_override("normal", _make_flat_box(Color(0.09, 0.13, 0.16, 0.28), Color(0.97, 0.95, 0.90, 0.36), 14, 1, 0, 0))
	b.add_theme_stylebox_override("hover", _make_flat_box(COL_GHOST_BG_HI, COL_IVORY, 14, 1, 0, 0))
	b.add_theme_color_override("font_color", COL_IVORY)
	return b


func _make_modal_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(110, 34)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_stylebox_override("normal", _make_flat_box(col, Color(0, 0, 0, 0.15), 7, 1, 14, 6))
	b.add_theme_stylebox_override("hover", _make_flat_box(col.lightened(0.08), Color(0, 0, 0, 0.22), 7, 1, 14, 6))
	b.add_theme_color_override("font_color", COL_IVORY)
	return b


func _add_slim_bar(parent: HBoxContainer, icon_kind: String, fill_col: Color, width: float) -> ProgressBar:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)

	var ic := _VectorIcon.new()
	ic.kind = icon_kind
	ic.tint = fill_col
	ic.custom_minimum_size = Vector2(12, 12)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 100.0
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(width, 4)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.10, 0.14, 0.18, 0.42)
	bg_sb.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("background", bg_sb)

	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = fill_col
	fill_sb.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("fill", fill_sb)
	h.add_child(pb)
	return pb


# --- Custom Minimal Vector Icons (Zero Emojis!) ---

class _VectorIcon extends Control:
	var kind: String = "bolt"
	var tint: Color = Color.WHITE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var s: float = minf(size.x, size.y) * 0.30
		match kind:
			"bolt":
				var pts := PackedVector2Array([
					c + Vector2(s * 0.15, -s * 1.1),
					c + Vector2(-s * 0.65, s * 0.05),
					c + Vector2(-s * 0.05, s * 0.05),
					c + Vector2(-s * 0.25, s * 1.1),
					c + Vector2(s * 0.65, -s * 0.10),
					c + Vector2(s * 0.05, -s * 0.10),
				])
				draw_colored_polygon(pts, tint)
			"heart":
				draw_circle(c + Vector2(-s * 0.42, -s * 0.25), s * 0.48, tint)
				draw_circle(c + Vector2(s * 0.42, -s * 0.25), s * 0.48, tint)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-s * 0.88, -s * 0.10),
					c + Vector2(s * 0.88, -s * 0.10),
					c + Vector2(0.0, s * 0.95),
				]), tint)
			"calendar":
				var r := Rect2(c - Vector2(s * 0.72, s * 0.62), Vector2(s * 1.44, s * 1.32))
				draw_rect(r, tint, false, 1.4)
				draw_line(r.position + Vector2(0, s * 0.42), r.position + Vector2(r.size.x, s * 0.42), tint, 1.2)
				draw_line(r.position + Vector2(s * 0.38, -s * 0.24), r.position + Vector2(s * 0.38, s * 0.12), tint, 1.4)
				draw_line(r.position + Vector2(s * 1.06, -s * 0.24), r.position + Vector2(s * 1.06, s * 0.12), tint, 1.4)
			"bag":
				var r := Rect2(c - Vector2(s * 0.64, s * 0.45), Vector2(s * 1.28, s * 1.18))
				draw_rect(r, tint, false, 1.4)
				draw_arc(c + Vector2(0, -s * 0.45), s * 0.34, PI, TAU, 12, tint, 1.4, true)
			"cam":
				var r := Rect2(c - Vector2(s * 0.78, s * 0.48), Vector2(s * 1.56, s * 1.05))
				draw_rect(r, tint, false, 1.35)
				draw_circle(c + Vector2(0, s * 0.04), s * 0.30, tint)
			"sound_on":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-s * 0.68, -s * 0.26),
					c + Vector2(-s * 0.30, -s * 0.26),
					c + Vector2(s * 0.12, -s * 0.65),
					c + Vector2(s * 0.12, s * 0.65),
					c + Vector2(-s * 0.30, s * 0.26),
					c + Vector2(-s * 0.68, s * 0.26),
				]), tint)
				draw_arc(c + Vector2(s * 0.12, 0), s * 0.38, -0.75, 0.75, 10, tint, 1.3, true)
				draw_arc(c + Vector2(s * 0.12, 0), s * 0.66, -0.75, 0.75, 10, tint, 1.2, true)
			"sound_off":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-s * 0.68, -s * 0.26),
					c + Vector2(-s * 0.30, -s * 0.26),
					c + Vector2(s * 0.12, -s * 0.65),
					c + Vector2(s * 0.12, s * 0.65),
					c + Vector2(-s * 0.30, s * 0.26),
					c + Vector2(-s * 0.68, s * 0.26),
				]), Color(tint.r, tint.g, tint.b, 0.55))
				draw_line(c + Vector2(s * 0.32, -s * 0.32), c + Vector2(s * 0.76, s * 0.32), tint, 1.4)
				draw_line(c + Vector2(s * 0.76, -s * 0.32), c + Vector2(s * 0.32, s * 0.32), tint, 1.4)


# --- Inner Class: Subtle Translucent Virtual Touch Joystick ---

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
		var outer_r: float = minf(size.x, size.y) * 0.44
		var knob_r: float = outer_r * 0.36
		var active: bool = _active_index != -1 or _using_mouse
		var ring_a: float = 0.72 if active else 0.24
		var fill_a: float = 0.26 if active else 0.08
		draw_circle(center, outer_r, Color(0.08, 0.12, 0.16, fill_a))
		draw_arc(center, outer_r, 0.0, TAU, 36, Color(0.97, 0.95, 0.90, ring_a), 1.5, true)
		var kp: Vector2 = center + _knob_offset
		draw_circle(kp, knob_r, Color(0.97, 0.95, 0.90, 0.78 if active else 0.22))


# --- Inner Class: Circular Translucent Compass Mini-Map (BotW-inspired!) ---

class _CompassMinimap extends Control:
	var _player_x: float = -22.0
	var _player_z: float = -6.5
	var _player_yaw: float = 0.0
	var _minute: float = 510.0
	var _day: int = 1
	var _nearest_id: String = ""

	const MAP_RANGE: float = 82.0

	func update_data(px: float, pz: float, pyaw: float, minute: float, day: int, nearest_id: String) -> void:
		_player_x = px
		_player_z = pz
		_player_yaw = pyaw
		_minute = minute
		_day = day
		_nearest_id = nearest_id
		queue_redraw()

	func _w2c(wx: float, wz: float, center: Vector2, rad: float) -> Vector2:
		var rel := Vector2(wx - _player_x, wz - _player_z) / MAP_RANGE
		var dist: float = rel.length()
		if dist > 0.92:
			rel = rel / dist * 0.92
		return center + rel * rad

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var rad: float = minf(size.x, size.y) * 0.46

		# Translucent slate disc + delicate 1px ivory compass rim
		draw_circle(center, rad, Color(0.08, 0.13, 0.17, 0.42))
		draw_arc(center, rad, 0.0, TAU, 48, Color(0.97, 0.95, 0.90, 0.52), 1.2, true)
		draw_arc(center, rad * 0.52, 0.0, TAU, 32, Color(0.97, 0.95, 0.90, 0.12), 1.0, true)

		# Subtle river ribbon clipped radially
		var r_pts := PackedVector2Array()
		for p in TerrainData.RIVER_PTS:
			var cp: Vector2 = _w2c(p.x, p.y, center, rad)
			if cp.distance_to(center) < rad * 0.96:
				r_pts.append(cp)
		if r_pts.size() >= 2:
			draw_polyline(r_pts, Color(0.45, 0.78, 0.92, 0.65), 2.2, true)

		# Subtle roads
		for poly in TerrainData.ROAD_POLYLINES:
			var pts := PackedVector2Array()
			for p in poly:
				var cp: Vector2 = _w2c(p.x, p.y, center, rad)
				if cp.distance_to(center) < rad * 0.94:
					pts.append(cp)
			if pts.size() >= 2:
				draw_polyline(pts, Color(0.95, 0.90, 0.78, 0.34), 1.2, true)

		# Location dots
		for loc in TerrainData.LOCATIONS:
			var id_s: String = str(loc["id"])
			var mp: Vector2 = _w2c(float(loc["x"]), float(loc["z"]), center, rad)
			var open_now: bool = true
			if id_s == "sekolah" and ((_day - 1) % 7) == 6:
				open_now = false
			else:
				open_now = _minute >= float(loc["open_min"]) and _minute <= float(loc["close_min"])
			var col: Color = Color("#86d97c") if open_now else Color(0.75, 0.75, 0.72, 0.55)
			if id_s == _nearest_id:
				draw_circle(mp, 4.0, Color("#f2cf6c"))
			draw_circle(mp, 2.3, col)

		# Crisp north tick at top rim
		draw_line(center + Vector2(0, -rad - 2), center + Vector2(0, -rad + 5), Color("#f2cf6c"), 1.6)
		var f: Font = ThemeDB.fallback_font
		if f != null:
			draw_string(f, center + Vector2(-3.5, -rad + 14), "U", HORIZONTAL_ALIGNMENT_CENTER, -1, 9, Color(0.97, 0.95, 0.90, 0.85))

		# Player directional arrow at center (forward = -Z rotated by yaw)
		var fwd := Vector2(-sin(_player_yaw), -cos(_player_yaw))
		var side := Vector2(-fwd.y, fwd.x)
		var tri := PackedVector2Array([
			center + fwd * 6.0,
			center - fwd * 3.8 + side * 3.8,
			center - fwd * 3.8 - side * 3.8,
		])
		draw_colored_polygon(tri, Color("#f7f2e6"))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.14, 0.18, 0.22, 0.7), 1.0, true)
