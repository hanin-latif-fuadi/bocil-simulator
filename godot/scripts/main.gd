extends Node3D

## Main orchestrator for Bocil Simulator (Godot 4.8).
## Wires together procedural PBR terrain, dynamic atmosphere, detailed Indonesian village
## architecture, MultiMesh tropical nature, terrain-following player/NPCs, audio, and UI.

var _mats: Dictionary = {}
var _terrain_ctx: Dictionary = {}
var _atmo_ctx: Dictionary = {}
var _arch_ctx: Dictionary = {}
var _nature_ctx: Dictionary = {}
var _life_ctx: Dictionary = {}

var _audio: AudioSynth
var _ui: ScheduleAndUI
var _camera: Camera3D

var _state: Dictionary = {}
var _started: bool = false
var _elapsed: float = 0.0
var _speed_mul: float = 1.0
var _hud_timer: float = 0.0

# Camera rig (default: low-horizon Ghibli 3P adventure view; toggleable to 2.5D diorama)
var _chase_mode: bool = true
var _cam_yaw: float = -0.18
var _cam_zoom: float = 1.0
var _cam_focus: Vector3 = Vector3(-18.0, 2.0, -6.5)

# Player navigation
var _player_pos: Vector3 = Vector3(-18.0, 2.0, -6.5)
var _player_yaw: float = 0.0
var _tap_target: Vector2 = Vector2.ZERO
var _has_tap_target: bool = false
var _pending_loc_id: String = ""
var _colliders: Array[Dictionary] = []

# Combined night lighting arrays
var _lamp_lights: Array[OmniLight3D] = []
var _lamp_bulbs: Array[MeshInstance3D] = []
var _window_mats: Array[StandardMaterial3D] = []
var _school_window_mats: Array[StandardMaterial3D] = []
var _sway_nodes: Array[Node3D] = []
var _last_curfew_day: int = 0
var _ui_callbacks: Dictionary = {}


func _ready() -> void:
	_state = ScheduleAndUI.load_game()
	_sanitize_state()

	# 1. Procedural PBR textures & materials
	_mats = TexturesPBR.build_materials()

	# 2. Vast 320m x 320m rolling terrain, roads, animated river, bridges, sawah, misty mountains
	_terrain_ctx = TerrainBuilder.build(self, _mats)

	# 3. Dynamic tropical sky, sun shadow, ACES tonemap, exponential fog
	_atmo_ctx = AtmosphereCycle.setup(self)

	# 4. Grounded Indonesian village architecture + 6 neighbor houses + Gapura
	_arch_ctx = ArchitectureBuilder.build_all(self, _mats)
	_colliders = _arch_ctx.get("colliders", [])
	_append_typed_lights(_arch_ctx.get("lamp_lights", []))
	_append_typed_bulbs(_arch_ctx.get("lamp_bulbs", []))
	for wm in _arch_ctx.get("window_mats", []):
		if wm is StandardMaterial3D:
			_window_mats.append(wm)
	for sm in _arch_ctx.get("school_window_mats", []):
		if sm is StandardMaterial3D:
			_school_window_mats.append(sm)

	# 5. MultiMesh lush tropical nature, sawah rice stalks, electric poles/cables, streetlamps
	_nature_ctx = NatureBuilder.build_all(self, _mats)
	_append_typed_lights(_nature_ctx.get("lamp_lights", []))
	_append_typed_bulbs(_nature_ctx.get("lamp_bulbs", []))
	for sn in _nature_ctx.get("sway_nodes", []):
		if sn is Node3D:
			_sway_nodes.append(sn)

	# 6. Player, NPC friends, chickens, sleeping cat, kickable soccer ball, fireflies
	_life_ctx = PlayerAndNPCs.build(self)
	_player_pos = Vector3(float(_state.get("player_x", -18.0)), 0.0, float(_state.get("player_z", -6.5)))
	_player_pos.y = TerrainData.get_walk_height(_player_pos.x, _player_pos.z)
	_player_yaw = float(_state.get("player_yaw", 0.0))
	var pnode: Node3D = _life_ctx["player"]
	pnode.position = _player_pos
	pnode.rotation.y = _player_yaw

	# Sync initial 3D garden crops
	if _arch_ctx.has("update_garden"):
		var ug: Callable = _arch_ctx["update_garden"]
		if ug.is_valid():
			ug.call(_state["garden"])

	# 7. Camera
	_camera = Camera3D.new()
	_camera.fov = 46.0
	_camera.near = 0.4
	_camera.far = 420.0
	add_child(_camera)
	_camera.make_current()
	_cam_focus = _player_pos + Vector3(0.0, 1.5, 0.0)
	var init_dist: float = 9.5 * _cam_zoom
	var ix_cam: float = _cam_focus.x + sin(_cam_yaw) * init_dist
	var iz_cam: float = _cam_focus.z + cos(_cam_yaw) * init_dist
	_camera.position = Vector3(ix_cam, maxf(_cam_focus.y + 1.8, TerrainData.get_height(ix_cam, iz_cam) + 2.0), iz_cam)
	_camera.look_at(_cam_focus + Vector3(-sin(_cam_yaw) * 14.0, 1.2, -cos(_cam_yaw) * 14.0), Vector3.UP)

	# 8. Procedural Audio
	_audio = AudioSynth.new()
	add_child(_audio)
	_audio.set_enabled(bool(_state.get("sound_enabled", true)))

	# 9. UI & Schedule Layer
	_ui = ScheduleAndUI.new()
	add_child(_ui)
	_ui_callbacks = {
		"play_sfx": func(k: String) -> void: _audio.play_sfx(k),
		"on_advance_time": func(mins: float) -> void: _advance_minutes(mins),
		"on_sleep": func(forced: bool) -> void: _sleep_next_day(forced),
		"on_save": func() -> void: _save_now(),
		"on_kick_ball": func() -> void: _kick_soccer_ball(),
		"on_log": func(msg: String) -> void: _ui.show_toast(msg),
		"on_open_nearest": func() -> void: _open_nearest_modal(),
	}

	_ui.start_pressed.connect(_on_start_pressed)
	_ui.walk_to_requested.connect(_on_walk_to_requested)
	_ui.garden_changed.connect(_on_garden_changed)
	_ui.camera_mode_toggled.connect(_on_camera_mode_toggled)
	_ui.camera_yaw_delta.connect(func(d: float) -> void: _cam_yaw += d)
	_ui.zoom_delta.connect(func(d: float) -> void: _cam_zoom = clampf(_cam_zoom + d, 0.55, 1.65))
	_ui.speed_changed.connect(func(m: float) -> void:
		_speed_mul = m
		_state["speed_mul"] = m
		_state["time_speed"] = m
	)
	_ui.reset_requested.connect(_on_reset_requested)
	_ui.sound_toggled.connect(func(en: bool) -> void:
		_audio.set_enabled(en)
		_state["sound_enabled"] = en
		_save_now()
	)

	_ui.set_sound_state(bool(_state.get("sound_enabled", true)))
	_ui.set_camera_mode_label(_chase_mode)
	_ui.set_title_visible(true, ScheduleAndUI.has_save())

	# Apply initial lighting state immediately
	AtmosphereCycle.update_time(_atmo_ctx, float(_state.get("minute", 420.0)), 0.0)


func _sanitize_state() -> void:
	if not _state.has("garden") or not (_state["garden"] is Dictionary):
		_state["garden"] = {"plots": [
			{"crop": "cabai", "stage": 1, "watered": false},
			{"crop": "sawi", "stage": 2, "watered": false},
			{"crop": "", "stage": 0, "watered": false},
			{"crop": "", "stage": 0, "watered": false},
			{"crop": "", "stage": 0, "watered": false},
			{"crop": "", "stage": 0, "watered": false},
		]}
	if not _state.has("inventory") or not (_state["inventory"] is Dictionary):
		_state["inventory"] = {}
	if not _state.has("minute"):
		_state["minute"] = 390.0 # 06:30 crisp village morning
	if not _state.has("day"):
		_state["day"] = 1
	if not _state.has("money"):
		_state["money"] = 5000
	if not _state.has("energy"):
		_state["energy"] = 92.0
	if not _state.has("mood"):
		_state["mood"] = 85.0
	if not _state.has("player_x"):
		_state["player_x"] = -18.0
	if not _state.has("player_z"):
		_state["player_z"] = -6.5
	if not _state.has("day_log"):
		_state["day_log"] = []


func _append_typed_lights(arr: Variant) -> void:
	if arr is Array:
		for l in arr:
			if l is OmniLight3D:
				_lamp_lights.append(l)


func _append_typed_bulbs(arr: Variant) -> void:
	if arr is Array:
		for b in arr:
			if b is MeshInstance3D:
				_lamp_bulbs.append(b)


func _on_start_pressed() -> void:
	_started = true
	_audio.play_sfx("bell")
	_ui.set_title_visible(false, ScheduleAndUI.has_save())
	_ui.show_toast("Selamat pagi di Desa Bocil! Jelajahi tanjakan, turunan, sawah & alas!")
	_push_hud()


func _on_walk_to_requested(x: float, z: float, loc_id: String) -> void:
	_tap_target = Vector2(clampf(x, -118.0, 118.0), clampf(z, -118.0, 118.0))
	_has_tap_target = true
	_pending_loc_id = loc_id
	var ring: MeshInstance3D = _life_ctx.get("target_ring")
	if ring != null:
		ring.position = Vector3(_tap_target.x, TerrainData.get_walk_height(_tap_target.x, _tap_target.y) + 0.14, _tap_target.y)
		ring.visible = true


func _clear_tap_target() -> void:
	_has_tap_target = false
	_pending_loc_id = ""
	var ring: MeshInstance3D = _life_ctx.get("target_ring")
	if ring != null:
		ring.visible = false


func _on_garden_changed(garden_dict: Dictionary) -> void:
	_state["garden"] = garden_dict
	if _arch_ctx.has("update_garden"):
		var ug: Callable = _arch_ctx["update_garden"]
		if ug.is_valid():
			ug.call(garden_dict)
	_save_now()


func _on_camera_mode_toggled() -> void:
	_chase_mode = not _chase_mode
	_ui.set_camera_mode_label(_chase_mode)
	_audio.play_sfx("tap")


func _on_reset_requested() -> void:
	ScheduleAndUI.delete_save()
	_state = ScheduleAndUI.load_game()
	_sanitize_state()
	_player_pos = Vector3(float(_state["player_x"]), TerrainData.get_walk_height(float(_state["player_x"]), float(_state["player_z"])), float(_state["player_z"]))
	_life_ctx["player"].position = _player_pos
	_on_garden_changed(_state["garden"])
	_ui.refresh_title_save_state()
	_ui.show_toast("Progres direset ke Hari 1.")


func _save_now() -> void:
	_state["player_x"] = _player_pos.x
	_state["player_z"] = _player_pos.z
	_state["player_yaw"] = _player_yaw
	_state["player_pos"] = {"x": _player_pos.x, "z": _player_pos.z}
	ScheduleAndUI.save_game(_state)


func _advance_minutes(delta: float) -> void:
	var min_now: float = float(_state.get("minute", 390.0)) + delta
	_state["minute"] = min_now
	var day: int = int(_state.get("day", 1))
	if min_now >= 1020.0 and _last_curfew_day != day:
		_last_curfew_day = day
		_audio.play_sfx("bell")
	if min_now >= 1290.0 and not _ui.is_modal_open(): # 21:30 auto curfew
		_sleep_next_day(true)


func _sleep_next_day(forced: bool) -> void:
	_audio.play_sfx("sleep")
	var summary: Array[String] = []
	var garden: Dictionary = _state["garden"]
	var grew_count: int = 0
	var ripe_count: int = 0
	if garden.has("plots") and garden["plots"] is Array:
		for p_var in garden["plots"]:
			if p_var is Dictionary:
				var p: Dictionary = p_var
				var crop: String = str(p.get("crop", ""))
				var stage: int = int(p.get("stage", 0))
				if not crop.is_empty() and stage > 0 and stage < 3 and bool(p.get("watered", false)):
					stage += 1
					p["stage"] = stage
					grew_count += 1
					if stage >= 3:
						ripe_count += 1
				p["watered"] = false
	_on_garden_changed(garden)
	if ripe_count > 0:
		summary.append("🧺 %d tanaman kebun SIAP PANEN!" % ripe_count)
	elif grew_count > 0:
		summary.append("🌱 %d tanaman kebun tumbuh makin besar!" % grew_count)

	var allowance: int = 1500 if forced else 3000
	_state["money"] = int(_state.get("money", 0)) + allowance
	summary.append("💰 Uang jajan pagi: +Rp%s" % str(allowance))

	var next_day: int = int(_state.get("day", 1)) + 1
	_state["day"] = next_day
	_state["minute"] = 360.0 # 06:00
	_state["energy"] = 76.0 if forced else 96.0
	_state["mood"] = clampf(float(_state.get("mood", 80.0)) + (-8.0 if forced else 10.0), 0.0, 100.0)
	_state["day_log"] = []

	_player_pos = Vector3(-22.0, TerrainData.get_walk_height(-22.0, -6.5), -6.5)
	_life_ctx["player"].position = _player_pos
	_clear_tap_target()
	_save_now()
	_ui.open_day_summary(next_day, forced, summary)


func _kick_soccer_ball() -> void:
	var ball: MeshInstance3D = _life_ctx.get("ball")
	if ball == null:
		return
	var dir := Vector2(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6))
	if dir.length_squared() < 0.05:
		dir = Vector2.RIGHT
	PlayerAndNPCs.kick_ball(ball, dir.normalized(), 9.5)
	_audio.play_sfx("kick")


func _find_nearest_location() -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 9999.0
	for loc in TerrainData.LOCATIONS:
		var d: float = Vector2(_player_pos.x - float(loc.ix), _player_pos.z - float(loc.iz)).length()
		if d <= float(loc.radius) and d < best_d:
			best = loc
			best_d = d
	return best


func _open_nearest_modal() -> void:
	var near: Dictionary = _find_nearest_location()
	if not near.is_empty():
		_ui.open_location_modal(near, _state, _ui_callbacks)


func _is_blocked(nx: float, nz: float) -> bool:
	if Vector2(nx, nz).length() > TerrainData.PLAYABLE_RADIUS:
		return true
	if TerrainData.is_in_water(nx, nz):
		return true
	for col in _colliders:
		if nx > float(col.min_x) - 0.6 and nx < float(col.max_x) + 0.6 and nz > float(col.min_z) - 0.6 and nz < float(col.max_z) + 0.6:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not _started or _ui.is_modal_open():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_zoom = clampf(_cam_zoom - 0.1, 0.55, 1.65)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_zoom = clampf(_cam_zoom + 0.1, 0.55, 1.65)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_raycast_ground_tap(event.position)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_open_nearest_modal()
		elif event.keycode == KEY_Q:
			_cam_yaw -= 0.25
		elif event.keycode == KEY_R:
			_cam_yaw += 0.25


func _raycast_ground_tap(screen_pos: Vector2) -> void:
	if _camera == null:
		return
	var from: Vector3 = _camera.project_ray_origin(screen_pos)
	var dir: Vector3 = _camera.project_ray_normal(screen_pos)
	var space_state := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 260.0)
	var hit: Dictionary = space_state.intersect_ray(q)
	if not hit.is_empty():
		var p: Vector3 = hit["position"]
		_on_walk_to_requested(p.x, p.z, "")


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_elapsed += dt

	# Animate terrain water, sawah shimmer, distant mist
	TerrainBuilder.update(_terrain_ctx, dt)

	# Auto clock when playing (Harvest Moon cozy pacing: ~10 game min per 11.8s at 1x)
	if _started and not _ui.is_modal_open() and _speed_mul > 0.0:
		_advance_minutes(dt * 0.85 * _speed_mul)

	var min_now: float = float(_state.get("minute", 390.0))

	# Dynamic atmosphere & solar arc
	var atmo: Dictionary = AtmosphereCycle.update_time(_atmo_ctx, min_now, _elapsed)
	var lamp_power: float = float(atmo.get("lamp_power", 0.0))
	var night_factor: float = float(atmo.get("night_factor", 0.0))

	# Warm glowing streetlamps, porch bulbs, pos ronda lantern, windows!
	for l in _lamp_lights:
		l.light_color = Color(1.0, 0.68, 0.28)
		l.omni_range = 16.0
		l.omni_attenuation = 1.35
		l.light_energy = lamp_power * 5.2
	for b in _lamp_bulbs:
		if b.material_override is StandardMaterial3D:
			var bm: StandardMaterial3D = b.material_override
			bm.emission_energy_multiplier = 0.2 + lamp_power * 4.2
	for wm in _window_mats:
		wm.emission_energy_multiplier = lamp_power * 3.8
	var school_lit: float = 0.85 if (min_now >= 420.0 and min_now < 720.0) else 0.0
	for sm in _school_window_mats:
		sm.emission_energy_multiplier = school_lit

	# Rental PS rolling shutter opens 12:00-17:00
	var ps_open: bool = min_now >= 720.0 and min_now < 1020.0
	var ps_shutter: Node3D = _arch_ctx.get("ps_shutter")
	if ps_shutter != null:
		ps_shutter.scale.y = lerpf(ps_shutter.scale.y, 0.14 if ps_open else 1.0, minf(1.0, dt * 4.0))
	var ps_light: OmniLight3D = _arch_ctx.get("ps_light")
	if ps_light != null:
		ps_light.light_energy = 3.2 if ps_open else 0.0

	# Waving Merah Putih flag & gentle foliage sway
	var flag: Node3D = _arch_ctx.get("flag_node")
	if flag != null:
		flag.rotation.y = sin(_elapsed * 3.4) * 0.2
	for i in range(_sway_nodes.size()):
		var sn: Node3D = _sway_nodes[i]
		sn.rotation.z = sin(_elapsed * 1.4 + float(i) * 1.3) * 0.035

	# Player movement (joystick + keyboard + tap-to-walk)
	var move_2d: Vector2 = Vector2.ZERO
	var is_world_dir: bool = false
	if _started and not _ui.is_modal_open():
		var ui_in: Vector2 = _ui.get_move_input()
		if ui_in.length() > 0.08:
			move_2d = ui_in
			_clear_tap_target()
		else:
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				move_2d.y -= 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				move_2d.y += 1.0
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				move_2d.x -= 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				move_2d.x += 1.0
			if move_2d.length() > 0.08:
				_clear_tap_target()
			elif _has_tap_target:
				var dvec := Vector2(_tap_target.x - _player_pos.x, _tap_target.y - _player_pos.z)
				if dvec.length() < 1.1:
					var target_id: String = _pending_loc_id
					_clear_tap_target()
					if not target_id.is_empty():
						for loc in TerrainData.LOCATIONS:
							if str(loc.id) == target_id:
								_ui.open_location_modal(loc, _state, _ui_callbacks)
								break
				else:
					move_2d = dvec.normalized()
					is_world_dir = true

	var is_moving: bool = move_2d.length() > 0.08
	if is_moving:
		if move_2d.length() > 1.0:
			move_2d = move_2d.normalized()
		var wx: float = move_2d.x
		var wz: float = move_2d.y
		if not is_world_dir:
			# Rotate manual joystick/WASD input relative to camera yaw
			var c: float = cos(_cam_yaw)
			var s: float = sin(_cam_yaw)
			wx = move_2d.x * c + move_2d.y * s
			wz = -move_2d.x * s + move_2d.y * c
		var spd: float = 10.5
		var nx: float = _player_pos.x + wx * spd * dt
		var nz: float = _player_pos.z + wz * spd * dt
		if not _is_blocked(nx, _player_pos.z):
			_player_pos.x = nx
		if not _is_blocked(_player_pos.x, nz):
			_player_pos.z = nz
		_player_yaw = lerp_angle(_player_yaw, atan2(-wx, -wz), minf(1.0, dt * 11.0))

	_player_pos.y = TerrainData.get_walk_height(_player_pos.x, _player_pos.z)
	var pnode: Node3D = _life_ctx["player"]
	pnode.position = _player_pos
	pnode.rotation.y = _player_yaw

	var slope_n: Vector3 = TerrainData.get_normal(_player_pos.x, _player_pos.z)
	PlayerAndNPCs.animate_player(_life_ctx["player_parts"], move_2d.length(), _elapsed, dt, slope_n, is_moving)

	# Ambient NPCs, chickens, ball slope rolling, fireflies
	var upd_amb: Callable = _life_ctx.get("update_ambient")
	if upd_amb.is_valid():
		upd_amb.call(dt, _elapsed, min_now, night_factor)

	# Smooth camera rig (Low-horizon Ghibli 3P Adventure View vs 2.5D Diorama)
	var target_focus: Vector3 = _player_pos + Vector3(0.0, 1.5, 0.0)
	if not _started:
		# Scenic title framing: Bocil standing amid wildflowers looking across hero tree & rolling hills toward painted cumulus sky
		target_focus = _player_pos + Vector3(0.0, 1.5, 0.0)
	_cam_focus = _cam_focus.lerp(target_focus, minf(1.0, dt * 5.5))

	if _chase_mode:
		var dist3p: float = 9.5 * _cam_zoom
		var cx: float = _cam_focus.x + sin(_cam_yaw) * dist3p
		var cz: float = _cam_focus.z + cos(_cam_yaw) * dist3p
		var cy: float = maxf(_cam_focus.y + 1.45 * _cam_zoom, TerrainData.get_height(cx, cz) + 1.75)
		var lead_yaw: float = _cam_yaw if _started else (_cam_yaw + sin(_elapsed * 0.14) * 0.08)
		var look_pt := Vector3(
			_cam_focus.x - sin(lead_yaw) * 14.0,
			_cam_focus.y + 1.15,
			_cam_focus.z - cos(lead_yaw) * 14.0
		)
		_camera.fov = lerpf(_camera.fov, 46.0, minf(1.0, dt * 6.0))
		_camera.position = _camera.position.lerp(Vector3(cx, cy, cz), minf(1.0, dt * 6.0))
		_camera.look_at(look_pt, Vector3.UP)
	else:
		var dist: float = 48.0 * _cam_zoom
		var pitch_h: float = dist * 0.62
		var cam_pos := Vector3(
			_cam_focus.x + sin(_cam_yaw) * dist,
			maxf(_cam_focus.y + pitch_h, TerrainData.get_height(_cam_focus.x + sin(_cam_yaw) * dist, _cam_focus.z + cos(_cam_yaw) * dist) + 3.5),
			_cam_focus.z + cos(_cam_yaw) * dist
		)
		_camera.fov = lerpf(_camera.fov, 34.0, minf(1.0, dt * 6.0))
		_camera.position = _camera.position.lerp(cam_pos, minf(1.0, dt * 6.0))
		_camera.look_at(_cam_focus, Vector3.UP)

	# Throttled HUD & projected 3D labels
	_hud_timer += dt
	if _started and _hud_timer >= 0.06:
		_hud_timer = 0.0
		_push_hud()


func _push_hud() -> void:
	_state["player_x"] = _player_pos.x
	_state["player_z"] = _player_pos.z
	_state["player_pos"] = {"x": _player_pos.x, "z": _player_pos.z}
	var near: Dictionary = _find_nearest_location()
	var near_id: String = str(near.get("id", ""))
	var labels: Array[Dictionary] = []
	var min_now: float = float(_state.get("minute", 390.0))
	var is_sunday: bool = ((int(_state.get("day", 1)) - 1) % 7) == 6
	var show_range: float = 28.0 if _chase_mode else 42.0
	for loc in TerrainData.LOCATIONS:
		var lx: float = float(loc.x)
		var lz: float = float(loc.z)
		var dist_p: float = Vector2(_player_pos.x - float(loc.ix), _player_pos.z - float(loc.iz)).length()
		var world_pt := Vector3(lx, TerrainData.get_walk_height(lx, lz) + float(loc.label_y), lz)
		var behind: bool = _camera.is_position_behind(world_pt)
		var spos: Vector2 = _camera.unproject_position(world_pt)
		var open: bool = (min_now >= float(loc.open_min) and min_now < float(loc.close_min)) or str(loc.id) == "rumah"
		if str(loc.id) == "sekolah" and is_sunday:
			open = false
		var is_near_or_close: bool = (str(loc.id) == near_id) or (dist_p <= show_range)
		labels.append({
			"id": str(loc.id),
			"name": str(loc.name),
			"icon": str(loc.icon),
			"screen_pos": spos,
			"visible": (not behind) and (not _ui.is_modal_open()) and is_near_or_close,
			"is_open": open,
			"x": float(loc.ix),
			"z": float(loc.iz),
		})
	_ui.update_hud(_state, near, labels)
