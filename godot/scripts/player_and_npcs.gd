class_name PlayerAndNPCs
extends RefCounted

## Studio Ghibli / painterly anime 3D Bocil character, village NPCs, sleeping warung cat,
## roaming kampung chickens (3 road + 3 kandang_ayam), 2 grazing goats (kandang_kambing),
## stitched-leather soccer ball with slope physics, golden night fireflies, and target ring.
## Uses a lightweight soft-stepped cel/painterly spatial shader (gl_compatibility safe)
## preserving all procedural textures with cool slate-blue shadows and subtle warm rim light.
## Character forward convention: local -Z faces forward (explorer backpack at +Z).

const BALL_RADIUS: float = 0.24
const LAPANGAN_CENTER: Vector2 = Vector2(-34.0, 24.0)
const LAPANGAN_MAX_DIST: float = 15.5
const FIREFLY_COUNT: int = 72

const PAINTERLY_SHADER_CODE: String = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec3 shadow_tint : source_color = vec3(0.56, 0.64, 0.78);
uniform vec3 rim_color : source_color = vec3(1.0, 0.94, 0.78);
uniform float rim_strength = 0.24;
uniform vec3 emit_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emit_energy = 0.0;

void fragment() {
	vec3 col = albedo_tint.rgb;
	if (use_tex) {
		col *= texture(albedo_tex, UV * uv_scale).rgb;
	}
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
	if (emit_energy > 0.0) {
		EMISSION = emit_color * emit_energy;
	}
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	float ndl = dot(NORMAL, LIGHT);
	float soft_step = smoothstep(-0.08, 0.22, ndl);
	float lit = soft_step * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		float hi_step = smoothstep(0.62, 0.88, ndl) * ATTENUATION;
		vec3 shade = mix(shadow_tint, vec3(1.0), lit);
		shade += vec3(0.08, 0.06, 0.02) * hi_step;
		float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.2);
		float rim = smoothstep(0.45, 0.85, fresnel) * max(ndl * 0.5 + 0.5, 0.15) * rim_strength;
		DIFFUSE_LIGHT += (shade * lc * 0.96) + (rim_color * lc * rim * 0.65);
	} else {
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.42)) * max(ndl, 0.12) * 0.82;
	}
}"""

static var _cached_shader: Shader = null


static func _get_painterly_shader() -> Shader:
	if _cached_shader == null:
		_cached_shader = Shader.new()
		_cached_shader.code = PAINTERLY_SHADER_CODE
	return _cached_shader


static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "ActorsRoot"
	parent.add_child(root)

	var shadow_mat := _make_blob_shadow_mat()
	var mats: Dictionary = _build_actor_materials()

	# 1. Main Player (Bocil) at Rumah Keluarga interaction point
	var start_x: float = -22.0
	var start_z: float = -6.5
	var start_y: float = TerrainData.get_walk_height(start_x, start_z)
	var player_data: Dictionary = _build_bocil(root, shadow_mat, mats)
	var player_node: Node3D = player_data["node"]
	player_node.name = "PlayerBocil"
	player_node.position = Vector3(start_x, start_y, start_z)
	var player_parts: Dictionary = player_data["parts"]

	# 2. Village NPCs
	var npcs: Dictionary = {}

	# Budi (kaos biru) at Lapangan Bola — 12:00 to 17:00
	var budi_pos := Vector2(-30.5, 21.8)
	var budi_data: Dictionary = _build_npc(
		root, shadow_mat, mats, "NPC_Budi",
		mats["shirt_blue"], mats["shorts_twill"], mats["hair"], mats["skin_medium"],
		false, false
	)
	var budi_node: Node3D = budi_data["node"]
	budi_node.position = Vector3(budi_pos.x, TerrainData.get_walk_height(budi_pos.x, budi_pos.y), budi_pos.y)
	budi_node.rotation.y = 0.85
	npcs["npc_budi"] = {
		"node": budi_node,
		"parts": budi_data["parts"],
		"open_min": 720,
		"close_min": 1020,
		"base_pos": budi_node.position,
		"base_yaw": 0.85,
		"phase": 0.4,
	}

	# Raka (kaos hijau + topi merah) at Rental PS — 12:00 to 17:00
	var raka_pos := Vector2(25.2, 4.8)
	var raka_data: Dictionary = _build_npc(
		root, shadow_mat, mats, "NPC_Raka",
		mats["shirt_green"], mats["shorts_khaki"], mats["hair"], mats["skin_tan"],
		true, false
	)
	var raka_node: Node3D = raka_data["node"]
	raka_node.position = Vector3(raka_pos.x, TerrainData.get_walk_height(raka_pos.x, raka_pos.y), raka_pos.y)
	raka_node.rotation.y = 0.35
	npcs["npc_raka"] = {
		"node": raka_node,
		"parts": raka_data["parts"],
		"open_min": 720,
		"close_min": 1020,
		"base_pos": raka_node.position,
		"base_yaw": 0.35,
		"phase": 1.9,
	}

	# Ustadz (baju koko putih + peci beludru + sarung kotak-kotak) at Mushola — 05:00 to 20:00
	var ustadz_pos := Vector2(-42.5, -22.8)
	var ustadz_data: Dictionary = _build_npc(
		root, shadow_mat, mats, "NPC_Ustadz",
		mats["koko_white"], mats["sarung_plaid"], mats["hair"], mats["skin_tan"],
		false, true
	)
	var ustadz_node: Node3D = ustadz_data["node"]
	ustadz_node.position = Vector3(ustadz_pos.x, TerrainData.get_walk_height(ustadz_pos.x, ustadz_pos.y), ustadz_pos.y)
	ustadz_node.rotation.y = -2.35
	npcs["npc_ustadz"] = {
		"node": ustadz_node,
		"parts": ustadz_data["parts"],
		"open_min": 300,
		"close_min": 1200,
		"base_pos": ustadz_node.position,
		"base_yaw": -2.35,
		"phase": 3.1,
	}

	# 3. Sleeping tabby orange cat beside Warung Bu Siti
	var cat_info: Dictionary = _build_sleeping_cat(root, shadow_mat, mats, Vector2(11.9, 5.8))

	# 4. 6 Roaming kampung chickens (3 village road + 3 backyard kandang_ayam pen)
	var chicken_specs: Array[Dictionary] = [
		{"home": Vector2(-15.5, -4.8), "mat": mats["feather_brown"], "pen": false},
		{"home": Vector2(2.6, -1.6), "mat": mats["feather_white"], "pen": false},
		{"home": Vector2(-4.5, 19.2), "mat": mats["feather_dark"], "pen": false},
		{"home": Vector2(-28.4, -17.3), "mat": mats["feather_white"], "pen": true},
		{"home": Vector2(-29.8, -17.6), "mat": mats["feather_brown"], "pen": true},
		{"home": Vector2(-27.6, -16.8), "mat": mats["feather_dark"], "pen": true},
	]
	var chickens: Array = []
	for i in range(chicken_specs.size()):
		var cs: Dictionary = chicken_specs[i]
		var c_data: Dictionary = _build_chicken(root, shadow_mat, mats, cs["home"], cs["mat"], i, bool(cs["pen"]))
		chickens.append(c_data)

	# 4b. 2 Cute 3D goats (kambing) inside kandang_kambing front pen
	var goats: Array = [
		_build_goat(root, shadow_mat, mats, Vector2(-16.1, -18.8), 0.55, mats["goat_white"], mats["goat_cream_patch"], 0),
		_build_goat(root, shadow_mat, mats, Vector2(-14.7, -19.2), -0.65, mats["goat_brown"], mats["goat_white"], 1),
	]

	# 5. Kickable stitched-leather soccer ball at Lapangan Bola
	var ball_bundle: Dictionary = _build_soccer_ball(root, shadow_mat, mats["soccer_ball"])
	var ball_mesh: MeshInstance3D = ball_bundle["mesh"]
	var ball_shadow: MeshInstance3D = ball_bundle["shadow"]

	# 6. Golden night fireflies
	var firefly_bundle: Dictionary = _build_fireflies(root)
	var fireflies_root: Node3D = firefly_bundle["root"]
	var firefly_mm: MultiMesh = firefly_bundle["multimesh"]
	var firefly_mat: StandardMaterial3D = firefly_bundle["material"]
	var firefly_seeds: Array[Dictionary] = firefly_bundle["seeds"]

	# 7. Ground tap-to-walk target ring
	var target_ring: MeshInstance3D = _build_target_ring(root)

	var state_holder := {
		"cat": cat_info,
		"chickens": chickens,
		"goats": goats,
		"ball": ball_mesh,
		"ball_shadow": ball_shadow,
		"npcs": npcs,
		"firefly_mm": firefly_mm,
		"firefly_mat": firefly_mat,
		"firefly_seeds": firefly_seeds,
		"target_ring": target_ring,
		"player": player_node,
	}

	var update_ambient: Callable = func(dt: float, elapsed: float, minute: float, night_factor: float) -> void:
		_tick_ambient(state_holder, dt, elapsed, minute, night_factor)

	_tick_ambient(state_holder, 0.016, 0.0, 360.0, 0.15)

	return {
		"player": player_node,
		"player_parts": player_parts,
		"npcs": npcs,
		"chickens": chickens,
		"goats": goats,
		"ball": ball_mesh,
		"fireflies": fireflies_root,
		"target_ring": target_ring,
		"update_ambient": update_ambient,
	}


static func animate_player(
	parts: Dictionary,
	speed_ratio: float,
	elapsed: float,
	dt: float,
	slope_normal: Vector3,
	is_moving: bool
) -> void:
	var body_pivot: Node3D = parts.get("body_pivot", null)
	var leg_l: Node3D = parts.get("leg_l", null)
	var leg_r: Node3D = parts.get("leg_r", null)
	var arm_l: Node3D = parts.get("arm_l", null)
	var arm_r: Node3D = parts.get("arm_r", null)
	var head: Node3D = parts.get("head", null)
	var bag: Node3D = parts.get("bag", null)
	var shadow: MeshInstance3D = parts.get("shadow", null)

	if is_moving:
		var freq: float = lerpf(8.5, 13.5, clampf(speed_ratio, 0.0, 1.0))
		var swing: float = sin(elapsed * freq) * lerpf(0.35, 0.72, clampf(speed_ratio, 0.0, 1.0))
		if leg_l:
			leg_l.rotation.x = swing
		if leg_r:
			leg_r.rotation.x = -swing
		if arm_l:
			arm_l.rotation.x = -swing * 0.85
			arm_l.rotation.z = 0.10
		if arm_r:
			arm_r.rotation.x = swing * 0.85
			arm_r.rotation.z = -0.10
		if body_pivot:
			var bob: float = absf(sin(elapsed * freq)) * 0.072 * clampf(speed_ratio, 0.2, 1.0)
			body_pivot.position.y = bob
			body_pivot.rotation.z = sin(elapsed * freq) * 0.045
		if head:
			head.rotation.x = -0.04 + sin(elapsed * freq * 2.0) * 0.025
		if bag:
			bag.rotation.x = absf(cos(elapsed * freq)) * 0.08 + 0.05
	else:
		var t_blend: float = clampf(dt * 10.0, 0.0, 1.0)
		if leg_l:
			leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, t_blend)
		if leg_r:
			leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, t_blend)
		if arm_l:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.0, t_blend)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.08 + sin(elapsed * 2.0) * 0.02, t_blend)
		if arm_r:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.0, t_blend)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.08 - sin(elapsed * 2.0) * 0.02, t_blend)
		if body_pivot:
			body_pivot.position.y = lerpf(body_pivot.position.y, sin(elapsed * 2.2) * 0.015, t_blend)
			body_pivot.rotation.z = lerpf(body_pivot.rotation.z, 0.0, t_blend)
		if head:
			head.rotation.x = lerpf(head.rotation.x, sin(elapsed * 1.4) * 0.025, t_blend)
		if bag:
			bag.rotation.x = lerpf(bag.rotation.x, 0.02, t_blend)

	if shadow != null:
		var n: Vector3 = slope_normal.normalized()
		var up := Vector3.UP
		var tilt_axis: Vector3 = up.cross(n)
		if tilt_axis.length_squared() > 0.0001:
			var angle: float = clampf(acos(clampf(up.dot(n), -1.0, 1.0)), 0.0, 0.55)
			shadow.basis = Basis(tilt_axis.normalized(), angle)
		else:
			shadow.basis = Basis.IDENTITY


static func kick_ball(ball: MeshInstance3D, dir_xz: Vector2, speed: float = 8.5) -> void:
	if ball == null:
		return
	var d: Vector2 = dir_xz
	if d.length_squared() < 0.001:
		d = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	d = d.normalized()
	var vel := Vector3(d.x * speed, clampf(speed * 0.42, 1.8, 4.8), d.y * speed)
	ball.set_meta("vel", vel)


static func _tick_ambient(
	h: Dictionary,
	dt: float,
	elapsed: float,
	minute: float,
	night_factor: float
) -> void:
	var cdt: float = minf(dt, 0.08)

	# 1. NPC schedules & idle breathing
	var npcs: Dictionary = h["npcs"]
	for key in npcs.keys():
		var info: Dictionary = npcs[key]
		var node: Node3D = info["node"]
		var open_m: float = float(info["open_min"])
		var close_m: float = float(info["close_min"])
		var active: bool = minute >= open_m and minute <= close_m
		node.visible = active
		if active:
			var parts: Dictionary = info["parts"]
			var ph: float = float(info["phase"])
			var bp: Node3D = parts.get("body_pivot", null)
			var hd: Node3D = parts.get("head", null)
			var arm_r: Node3D = parts.get("arm_r", null)
			var arm_l: Node3D = parts.get("arm_l", null)
			if bp:
				bp.position.y = sin(elapsed * 2.1 + ph) * 0.018
			if hd:
				hd.rotation.y = sin(elapsed * 0.85 + ph) * 0.22
			if key == "npc_budi" and arm_r:
				arm_r.rotation.x = -0.5 + sin(elapsed * 3.8) * 0.35
			elif key == "npc_raka" and arm_l:
				arm_l.rotation.z = 0.22 + sin(elapsed * 2.6) * 0.1
			elif key == "npc_ustadz" and arm_r:
				arm_r.rotation.x = -0.18 + sin(elapsed * 1.4) * 0.08

	# 2. Sleeping orange cat breathing & slow tail curl
	var cat: Dictionary = h["cat"]
	var cat_body: Node3D = cat.get("body", null)
	var cat_tail: Node3D = cat.get("tail", null)
	if cat_body:
		var br: float = sin(elapsed * 1.9) * 0.045
		cat_body.scale = Vector3(1.0 + br * 0.38, 1.0 + br, 1.0 + br * 0.38)
	if cat_tail:
		cat_tail.rotation.y = sin(elapsed * 1.25) * 0.24

	# 3. Roaming kampung chickens (ground-following get_walk_height + wing flutter)
	var chickens: Array = h["chickens"]
	for c_var in chickens:
		var c: Dictionary = c_var
		var c_node: Node3D = c["node"]
		var c_head: Node3D = c["head"]
		var w_l: Node3D = c.get("wing_l", null)
		var w_r: Node3D = c.get("wing_r", null)
		var c_timer: float = float(c["timer"]) - cdt
		var c_state: String = str(c["state"])
		var pos: Vector2 = c["pos"]
		var home: Vector2 = c["home"]
		var target: Vector2 = c["target"]
		var yaw: float = float(c["yaw"])
		var ph: float = float(c["phase"])

		if c_state == "walk":
			var to_t: Vector2 = target - pos
			var d: float = to_t.length()
			if d < 0.25 or c_timer <= 0.0:
				c["state"] = "peck"
				c["timer"] = randf_range(1.6, 3.6)
			else:
				var dir: Vector2 = to_t / d
				var step: float = float(c["speed"]) * cdt
				pos += dir * minf(step, d)
				var desired_yaw: float = atan2(-dir.x, -dir.y)
				yaw = lerp_angle(yaw, desired_yaw, clampf(cdt * 6.0, 0.0, 1.0))
				c["pos"] = pos
				c["yaw"] = yaw
				c["timer"] = c_timer
				if c_head:
					c_head.rotation.x = sin(elapsed * 11.0 + ph) * 0.16
				if w_l:
					w_l.rotation.z = 0.10 + maxf(0.0, sin(elapsed * 9.0 + ph)) * 0.22
				if w_r:
					w_r.rotation.z = -0.10 - maxf(0.0, sin(elapsed * 9.0 + ph)) * 0.22
				c_node.rotation.z = sin(elapsed * 11.0 + ph) * 0.055
		else:
			c["timer"] = c_timer
			c_node.rotation.z = lerpf(c_node.rotation.z, 0.0, clampf(cdt * 8.0, 0.0, 1.0))
			if w_l:
				w_l.rotation.z = lerpf(w_l.rotation.z, 0.08 + sin(elapsed * 2.5 + ph) * 0.04, clampf(cdt * 6.0, 0.0, 1.0))
			if w_r:
				w_r.rotation.z = lerpf(w_r.rotation.z, -0.08 - sin(elapsed * 2.5 + ph) * 0.04, clampf(cdt * 6.0, 0.0, 1.0))
			if c_head:
				var peck_wave: float = maxf(0.0, sin(elapsed * 7.8 + ph))
				c_head.rotation.x = -0.84 * peck_wave
			if c_timer <= 0.0:
				if bool(c.get("in_pen", false)):
					c["target"] = Vector2(randf_range(-30.7, -27.3), randf_range(-18.0, -16.5))
				else:
					var angle: float = randf() * TAU
					var rad: float = randf_range(1.5, 4.6)
					var next_t: Vector2 = home + Vector2(cos(angle), sin(angle)) * rad
					if TerrainData.river_distance(next_t.x, next_t.y) < 6.5:
						next_t = home
					c["target"] = next_t
				c["state"] = "walk"
				c["timer"] = randf_range(2.2, 5.0)

		var cy: float = TerrainData.get_walk_height(pos.x, pos.y)
		c_node.position = Vector3(pos.x, cy, pos.y)
		c_node.rotation.y = yaw

	# 3b. Goats grazing, head-nodding, ear-twitching & tail-wagging inside kandang_kambing
	var goats: Array = h.get("goats", [])
	for g_var in goats:
		var g: Dictionary = g_var
		var g_body: Node3D = g.get("body", null)
		var g_head: Node3D = g.get("head", null)
		var g_ear_l: Node3D = g.get("ear_l", null)
		var g_ear_r: Node3D = g.get("ear_r", null)
		var g_tail: Node3D = g.get("tail", null)
		var g_ph: float = float(g.get("phase", 0.0))
		if g_body:
			var gbr: float = sin(elapsed * 1.7 + g_ph) * 0.025
			g_body.scale = Vector3(1.0 + gbr * 0.3, 1.0 + gbr, 1.0 + gbr * 0.3)
		if g_head:
			var graze: float = clampf(sin(elapsed * 0.55 + g_ph) * 1.2 + 0.15, -0.2, 1.0)
			g_head.rotation.x = lerpf(0.05, -0.68, graze) + sin(elapsed * 3.8 + g_ph) * 0.045 * graze
			g_head.rotation.y = sin(elapsed * 0.72 + g_ph * 1.5) * 0.22
		if g_ear_l:
			g_ear_l.rotation.z = 0.55 + sin(elapsed * 4.2 + g_ph) * 0.08
		if g_ear_r:
			g_ear_r.rotation.z = -0.55 - sin(elapsed * 4.2 + g_ph + 0.6) * 0.08
		if g_tail:
			g_tail.rotation.y = sin(elapsed * 5.1 + g_ph) * 0.35

	# 4. Soccer ball gentle kick proximity + slope rolling physics
	var ball: MeshInstance3D = h["ball"]
	var ball_shadow: MeshInstance3D = h["ball_shadow"]
	var player: Node3D = h["player"]
	if ball != null:
		var vel: Vector3 = ball.get_meta("vel", Vector3.ZERO)
		var bpos: Vector3 = ball.position

		if player != null:
			var diff_xz := Vector2(bpos.x - player.position.x, bpos.z - player.position.z)
			var dist_p: float = diff_xz.length()
			if dist_p < 0.78 and dist_p > 0.02 and vel.length() < 3.0:
				var push_dir: Vector2 = diff_xz / dist_p
				vel.x += push_dir.x * 5.2
				vel.z += push_dir.y * 5.2
				vel.y = maxf(vel.y, 1.4)

		var ground_y: float = TerrainData.get_walk_height(bpos.x, bpos.z) + BALL_RADIUS
		var normal: Vector3 = TerrainData.get_normal(bpos.x, bpos.z)
		if bpos.y <= ground_y + 0.06:
			vel.x += normal.x * 6.5 * cdt
			vel.z += normal.z * 6.5 * cdt
			var drag: float = exp(-1.65 * cdt)
			vel.x *= drag
			vel.z *= drag
		else:
			vel.y -= 14.5 * cdt

		bpos += vel * cdt
		ground_y = TerrainData.get_walk_height(bpos.x, bpos.z) + BALL_RADIUS

		if bpos.y < ground_y:
			bpos.y = ground_y
			if vel.y < -0.6:
				vel.y = -vel.y * 0.48
			else:
				vel.y = 0.0

		var rel_xz := Vector2(bpos.x - LAPANGAN_CENTER.x, bpos.z - LAPANGAN_CENTER.y)
		if rel_xz.length() > LAPANGAN_MAX_DIST:
			var n_in: Vector2 = -rel_xz.normalized()
			rel_xz = rel_xz.normalized() * LAPANGAN_MAX_DIST
			bpos.x = LAPANGAN_CENTER.x + rel_xz.x
			bpos.z = LAPANGAN_CENTER.y + rel_xz.y
			bpos.y = TerrainData.get_walk_height(bpos.x, bpos.z) + BALL_RADIUS
			var v2 := Vector2(vel.x, vel.z)
			if v2.dot(n_in) < 0.0:
				var refl: Vector2 = v2.bounce(n_in) * 0.65
				vel.x = refl.x
				vel.z = refl.y

		if vel.length_squared() < 0.0025 and bpos.y <= ground_y + 0.02:
			vel = Vector3.ZERO

		ball.position = bpos
		ball.set_meta("vel", vel)

		var hspeed: float = Vector2(vel.x, vel.z).length()
		if hspeed > 0.05:
			var axis := Vector3(vel.z, 0.0, -vel.x).normalized()
			ball.rotate(axis, (hspeed * cdt) / BALL_RADIUS)

		if ball_shadow != null:
			var height_above: float = maxf(0.0, bpos.y - ground_y)
			var s_scale: float = clampf(1.0 - height_above * 0.16, 0.35, 1.0)
			ball_shadow.position = Vector3(bpos.x, ground_y - BALL_RADIUS + 0.04, bpos.z)
			ball_shadow.scale = Vector3(s_scale, 1.0, s_scale)

	# 5. Fireflies glowing softly near sungai, sawah & alas in late afternoon / night
	var ff_mm: MultiMesh = h["firefly_mm"]
	var ff_mat: StandardMaterial3D = h["firefly_mat"]
	var ff_seeds: Array[Dictionary] = h["firefly_seeds"]
	var ff_vis: float = clampf(night_factor * 1.35 + smoothstep(930.0, 1080.0, minute) * 0.45, 0.0, 1.0)
	if ff_mat != null:
		ff_mat.albedo_color = Color(1.0, 0.9, 0.38, ff_vis * 0.92)
		ff_mat.emission_energy_multiplier = 0.2 + ff_vis * 3.8
	if ff_mm != null:
		for i in range(ff_seeds.size()):
			if ff_vis <= 0.02:
				ff_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			var sd: Dictionary = ff_seeds[i]
			var bx: float = float(sd["x"])
			var by: float = float(sd["y"])
			var bz: float = float(sd["z"])
			var ph: float = float(sd["phase"])
			var sp: float = float(sd["speed"])
			var rad: float = float(sd["radius"])
			var px: float = bx + sin(elapsed * sp + ph) * rad
			var pz: float = bz + cos(elapsed * sp * 0.8 + ph * 1.3) * rad
			var py: float = by + sin(elapsed * sp * 1.6 + ph) * 0.45
			var blink: float = 0.45 + 0.55 * sin(elapsed * (2.6 + sp) + ph * 2.1)
			var sc: float = (0.045 + 0.055 * blink) * ff_vis
			ff_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(px, py, pz)))

	# 6. Ground target ring gentle pulse
	var ring: MeshInstance3D = h["target_ring"]
	if ring != null and ring.visible:
		var pulse: float = 0.92 + sin(elapsed * 5.2) * 0.14
		ring.scale = Vector3(pulse, 1.0, pulse)
		var ry: float = TerrainData.get_walk_height(ring.position.x, ring.position.z) + 0.08
		ring.position.y = ry


# --- Lightweight Procedural Painterly Textures & Soft-Matte Ghibli Shader ---

static func _hash2i(x: int, y: int, seed_v: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_v * 1442695041)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0x7fffffff) / 2147483647.0


static func _make_painterly_mat(
	albedo_tex: ImageTexture,
	uv_scale: Vector2 = Vector2.ONE,
	rim_strength: float = 0.24,
	shadow_tint: Color = Color(0.56, 0.64, 0.78),
	emit_col: Color = Color.BLACK,
	emit_e: float = 0.0
) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_painterly_shader()
	sm.set_shader_parameter("albedo_tint", Color.WHITE)
	if albedo_tex != null:
		sm.set_shader_parameter("albedo_tex", albedo_tex)
		sm.set_shader_parameter("use_tex", true)
	else:
		sm.set_shader_parameter("use_tex", false)
	sm.set_shader_parameter("uv_scale", uv_scale)
	sm.set_shader_parameter("shadow_tint", Vector3(shadow_tint.r, shadow_tint.g, shadow_tint.b))
	sm.set_shader_parameter("rim_strength", rim_strength)
	sm.set_shader_parameter("emit_color", Vector3(emit_col.r, emit_col.g, emit_col.b))
	sm.set_shader_parameter("emit_energy", emit_e)
	return sm


static func _make_painterly_color(
	col: Color,
	rim_strength: float = 0.18,
	emit_col: Color = Color.BLACK,
	emit_e: float = 0.0
) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_painterly_shader()
	sm.set_shader_parameter("albedo_tint", col)
	sm.set_shader_parameter("use_tex", false)
	sm.set_shader_parameter("rim_strength", rim_strength)
	sm.set_shader_parameter("emit_color", Vector3(emit_col.r, emit_col.g, emit_col.b))
	sm.set_shader_parameter("emit_energy", emit_e)
	return sm


static func _gen_weave_tex(base: Color, accent: Color, seed_v: int, cell: int, stripe_mode: int = 0) -> ImageTexture:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var fx: float = float(x % cell) / float(cell)
			var fy: float = float(y % cell) / float(cell)
			var checker: bool = ((x / cell) + (y / cell)) % 2 == 0
			var ridge: float = sin(fx * PI) if checker else sin(fy * PI)
			var noise: float = (_hash2i(x, y, seed_v) - 0.5) * 0.08
			var brush: float = sin(float(y) * 0.22 + float(x) * 0.06) * 0.035

			var col: Color = base.lerp(accent, ridge * 0.22 + noise * 0.5 + brush)
			if stripe_mode == 1:
				var tw: float = sin(float(x + y) * 0.9) * 0.5 + 0.5
				col = base.lerp(accent, tw * 0.28 + noise * 0.4)
			elif stripe_mode == 2:
				var px: int = x % 32
				var py: int = y % 32
				var gx: bool = (px >= 12 and px <= 16) or (px >= 28)
				var gy: bool = (py >= 12 and py <= 16) or (py >= 28)
				var fine_x: bool = (px == 6 or px == 22)
				var fine_y: bool = (py == 6 or py == 22)
				if gx and gy:
					col = base.darkened(0.40)
				elif gx or gy:
					col = base.darkened(0.22)
				elif fine_x or fine_y:
					col = accent
			elif stripe_mode == 3:
				if absf(float(x) - 64.0) < 4.5 and (y % 12 < 8):
					col = accent.lerp(base, 0.25)

			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3

	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return ImageTexture.create_from_image(a_img)


static func _gen_skin_tex(base: Color, seed_v: int) -> ImageTexture:
	var s: int = 64
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var n: float = (_hash2i(x, y, seed_v) - 0.5) * 0.035
			var warm_wave: float = sin(float(y) * 0.14 + float(x) * 0.08) * 0.025
			var col := Color(
				clampf(base.r + n + warm_wave * 0.6, 0.0, 1.0),
				clampf(base.g + n * 0.8 + warm_wave * 0.3, 0.0, 1.0),
				clampf(base.b + n * 0.7 - warm_wave * 0.2, 0.0, 1.0)
			)
			alb[idx] = int(col.r * 255.0)
			alb[idx + 1] = int(col.g * 255.0)
			alb[idx + 2] = int(col.b * 255.0)
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return ImageTexture.create_from_image(a_img)


static func _gen_hair_tex() -> ImageTexture:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	# Warm dark espresso-brown painterly hair (harmonizes with Ghibli purple-brown shadows)
	var base := Color("#2a1e1c")
	var hi := Color("#543d38")
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var strand: float = sin(float(x) * 1.05 + sin(float(y) * 0.09) * 1.5) * 0.5 + 0.5
			var fine: float = _hash2i(x / 2, y / 14, 91) * 0.35
			var v: float = clampf(strand * 0.65 + fine * 0.35, 0.0, 1.0)
			var col: Color = base.lerp(hi, v * 0.58)
			alb[idx] = int(col.r * 255.0)
			alb[idx + 1] = int(col.g * 255.0)
			alb[idx + 2] = int(col.b * 255.0)
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return ImageTexture.create_from_image(a_img)


static func _gen_canvas_bag_tex(base: Color, trim: Color) -> ImageTexture:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var weave: float = (sin(float(x) * 1.7) + cos(float(y) * 1.7)) * 0.12
			var n: float = (_hash2i(x, y, 47) - 0.5) * 0.07
			var stitch: bool = (x == 10 or x == 117 or y == 10 or y == 117) and (((x + y) / 4) % 2 == 0)
			var zipper: bool = (y >= 60 and y <= 65 and x > 14 and x < 114)
			var col: Color = base.lerp(trim, clampf(0.18 + weave + n, 0.0, 0.60))
			if stitch:
				col = Color("#fff2d1")
			elif zipper:
				col = Color("#4f3a26") if ((x / 3) % 2 == 0) else Color("#d1b26d")
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return ImageTexture.create_from_image(a_img)


static func _gen_leather_tex(base: Color, seed_v: int) -> ImageTexture:
	var s: int = 64
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var pebble: float = sin(float(x) * 0.8 + _hash2i(x / 3, y / 3, seed_v) * 2.2) * cos(float(y) * 0.8)
			var n: float = (_hash2i(x, y, seed_v + 5) - 0.5) * 0.09
			var hv: float = clampf(0.5 + pebble * 0.24 + n, 0.0, 1.0)
			var col: Color = base.lightened((hv - 0.5) * 0.14)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return ImageTexture.create_from_image(a_img)


static func _gen_feather_tex(c1: Color, c2: Color, tip: Color, seed_v: int) -> ImageTexture:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var idx: int = 0
	for y in range(s):
		var row: int = y / 16
		var fy: float = float(y % 16) / 16.0
		var shift: int = 8 if (row % 2 == 1) else 0
		for x in range(s):
			var fx: float = float((x + shift) % 16) / 16.0 - 0.5
			var arch: float = 1.0 - (fx * fx * 4.0)
			var plume: float = clampf(arch - (1.0 - fy) * 0.42, 0.0, 1.0)
			var rachis: float = 1.0 - smoothstep(0.0, 0.12, absf(fx))
			var tint_v: float = _hash2i((x + shift) / 16, row, seed_v)
			var col: Color = c1.lerp(c2, tint_v)
			if fy > 0.72 and arch > 0.25:
				col = col.lerp(tip, (fy - 0.72) * 2.5)
			col = col.lightened(rachis * 0.12)
			col = col.darkened((1.0 - plume) * 0.22)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return ImageTexture.create_from_image(a_img)


static func _gen_cat_tabby_tex() -> ImageTexture:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var orange := Color("#e88f42")
	var stripe := Color("#a64e1e")
	var cream := Color("#fae9cc")
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var u: float = float(x) / float(s)
			var v: float = float(y) / float(s)
			var wave: float = sin(u * TAU * 5.0 + sin(v * TAU * 2.0) * 1.4)
			var stripe_mask: float = smoothstep(0.32, 0.72, wave)
			var fur: float = sin(float(y) * 1.8 + _hash2i(x / 2, y / 6, 77) * 3.1) * 0.5 + 0.5
			var col: Color = orange.lerp(stripe, stripe_mask * 0.78)
			var cream_m: float = smoothstep(0.75, 0.98, absf(v * 2.0 - 1.0))
			col = col.lerp(cream, cream_m * 0.65)
			col = col.lightened((fur - 0.5) * 0.12)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return ImageTexture.create_from_image(a_img)


static func _gen_soccer_ball_mat() -> Material:
	var w: int = 256
	var h: int = 128
	var alb := PackedByteArray()
	alb.resize(w * h * 3)

	var centers: Array[Vector3] = []
	var phi: float = (1.0 + sqrt(5.0)) * 0.5
	var raw_pts: Array[Vector3] = [
		Vector3(0, 1, phi), Vector3(0, -1, phi), Vector3(0, 1, -phi), Vector3(0, -1, -phi),
		Vector3(1, phi, 0), Vector3(-1, phi, 0), Vector3(1, -phi, 0), Vector3(-1, -phi, 0),
		Vector3(phi, 0, 1), Vector3(-phi, 0, 1), Vector3(phi, 0, -1), Vector3(-phi, 0, -1),
	]
	for p in raw_pts:
		centers.append(p.normalized())

	var white_centers: Array[Vector3] = []
	for i in range(centers.size()):
		for j in range(i + 1, centers.size()):
			if centers[i].dot(centers[j]) > 0.4:
				for k in range(j + 1, centers.size()):
					if centers[i].dot(centers[k]) > 0.4 and centers[j].dot(centers[k]) > 0.4:
						white_centers.append((centers[i] + centers[j] + centers[k]).normalized())

	var idx: int = 0
	for y in range(h):
		var v: float = (float(y) + 0.5) / float(h)
		var theta: float = v * PI
		var sin_t: float = sin(theta)
		var cos_t: float = cos(theta)
		for x in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var ang: float = u * TAU
			var dir := Vector3(sin_t * cos(ang), cos_t, sin_t * sin(ang))

			var best_d1: float = 9.0
			var best_d2: float = 9.0
			var is_black: bool = false
			for c in centers:
				var d: float = acos(clampf(dir.dot(c), -1.0, 1.0))
				if d < best_d1:
					best_d2 = best_d1
					best_d1 = d
					is_black = true
				elif d < best_d2:
					best_d2 = d
			for wc in white_centers:
				var d: float = acos(clampf(dir.dot(wc), -1.0, 1.0))
				if d < best_d1:
					best_d2 = best_d1
					best_d1 = d
					is_black = false
				elif d < best_d2:
					best_d2 = d

			var seam: float = 1.0 - smoothstep(0.0, 0.036, best_d2 - best_d1)
			var base_col: Color = Color("#242830") if is_black else Color("#f4efe3")
			var col: Color = base_col.lerp(Color("#544e44"), seam * 0.85)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3

	var a_img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return _make_painterly_mat(ImageTexture.create_from_image(a_img), Vector2.ONE, 0.25)


static func _build_actor_materials() -> Dictionary:
	var m: Dictionary = {}

	# Soft warm skin tones (cool lavender-slate Ghibli shadows)
	m["skin_light"] = _make_painterly_mat(_gen_skin_tex(Color("#f0c29e"), 11), Vector2.ONE, 0.22, Color(0.68, 0.62, 0.72))
	m["skin_medium"] = _make_painterly_mat(_gen_skin_tex(Color("#e6b28a"), 12), Vector2.ONE, 0.22, Color(0.66, 0.60, 0.70))
	m["skin_tan"] = _make_painterly_mat(_gen_skin_tex(Color("#d89f78"), 13), Vector2.ONE, 0.22, Color(0.62, 0.56, 0.66))

	# Painterly fabrics — warm crimson-terracotta shirt + deep indigo shorts + explorer ochre pack!
	m["shirt_red"] = _make_painterly_mat(_gen_weave_tex(Color("#dc4538"), Color("#a82c26"), 21, 4), Vector2(2, 2), 0.30, Color(0.50, 0.48, 0.66))
	m["shirt_blue"] = _make_painterly_mat(_gen_weave_tex(Color("#3672bf"), Color("#224d8c"), 22, 4), Vector2(2, 2), 0.26)
	m["shirt_green"] = _make_painterly_mat(_gen_weave_tex(Color("#479954"), Color("#2c6b3a"), 23, 4), Vector2(2, 2), 0.26)
	m["koko_white"] = _make_painterly_mat(_gen_weave_tex(Color("#f4efe4"), Color("#cfbd95"), 24, 4, 3), Vector2.ONE, 0.24, Color(0.62, 0.68, 0.80))
	m["collar"] = _make_painterly_mat(_gen_weave_tex(Color("#f7f2e6"), Color("#dbd3c3"), 25, 3), Vector2.ONE, 0.20, Color(0.64, 0.70, 0.82))
	m["shorts_denim"] = _make_painterly_mat(_gen_weave_tex(Color("#2b4d82"), Color("#1b335a"), 26, 4, 1), Vector2(2, 2), 0.24, Color(0.45, 0.52, 0.68))
	m["shorts_twill"] = _make_painterly_mat(_gen_weave_tex(Color("#303d52"), Color("#202938"), 27, 4, 1), Vector2(2, 2), 0.24)
	m["shorts_khaki"] = _make_painterly_mat(_gen_weave_tex(Color("#947c5d"), Color("#705c44"), 28, 4, 1), Vector2(2, 2), 0.24)
	m["sarung_plaid"] = _make_painterly_mat(_gen_weave_tex(Color("#297050"), Color("#dbb858"), 29, 4, 2), Vector2(2, 1.5), 0.22)
	m["cap_red"] = _make_painterly_mat(_gen_weave_tex(Color("#cc4939"), Color("#943025"), 30, 4), Vector2.ONE, 0.26)
	m["peci"] = _make_painterly_mat(_gen_weave_tex(Color("#222026"), Color("#38333a"), 31, 3), Vector2.ONE, 0.22)

	# Warm dark-brown hair, explorer ochre backpack, dark leather straps/shoes
	var hair_tex: ImageTexture = _gen_hair_tex()
	m["hair"] = _make_painterly_mat(hair_tex, Vector2.ONE, 0.34, Color(0.48, 0.44, 0.56))
	m["bag"] = _make_painterly_mat(_gen_canvas_bag_tex(Color("#eba834"), Color("#b87a1c")), Vector2.ONE, 0.30, Color(0.58, 0.56, 0.68))
	m["bag_dark"] = _make_painterly_mat(_gen_canvas_bag_tex(Color("#8c582b"), Color("#5e371a")), Vector2.ONE, 0.24, Color(0.48, 0.46, 0.58))
	m["bedroll"] = _make_painterly_color(Color("#5b8266"), 0.22)
	m["shoe"] = _make_painterly_mat(_gen_leather_tex(Color("#473026"), 41), Vector2.ONE, 0.20)
	m["sole"] = _make_painterly_mat(_gen_leather_tex(Color("#efe8da"), 42), Vector2.ONE, 0.16)
	m["sock"] = m["collar"]

	# Face accents
	m["eye"] = _make_painterly_color(Color("#1d1616"), 0.08)
	m["sparkle"] = _make_painterly_color(Color.WHITE, 0.0, Color.WHITE, 1.0)
	m["blush"] = _make_painterly_color(Color("#e88c82"), 0.12)
	m["gold_trim"] = _make_painterly_color(Color("#e6be57"), 0.32)
	m["beard"] = _make_painterly_mat(hair_tex, Vector2.ONE, 0.18)

	# Animals (soft-matte painterly Ghibli shading!)
	m["feather_brown"] = _make_painterly_mat(_gen_feather_tex(Color("#b05a2d"), Color("#853f1b"), Color("#deb078"), 51), Vector2(2, 2), 0.26)
	m["feather_white"] = _make_painterly_mat(_gen_feather_tex(Color("#f2eadc"), Color("#d6c8b0"), Color("#b39b7d"), 52), Vector2(2, 2), 0.26, Color(0.64, 0.70, 0.80))
	m["feather_dark"] = _make_painterly_mat(_gen_feather_tex(Color("#5e3d2a"), Color("#3e261b"), Color("#bd7340"), 53), Vector2(2, 2), 0.26)
	m["cat_tabby"] = _make_painterly_mat(_gen_cat_tabby_tex(), Vector2.ONE, 0.28)
	m["cat_cream"] = _make_painterly_color(Color("#faebd0"), 0.20, Color.BLACK, 0.0)
	m["cat_pink"] = _make_painterly_color(Color("#e3a39b"), 0.15)
	m["comb"] = _make_painterly_mat(_gen_leather_tex(Color("#d94036"), 61), Vector2.ONE, 0.24)
	m["beak"] = _make_painterly_mat(_gen_leather_tex(Color("#eab334"), 62), Vector2.ONE, 0.20)
	m["goat_white"] = _make_painterly_mat(_gen_leather_tex(Color("#f5efe3"), 71), Vector2(2, 2), 0.28, Color(0.64, 0.70, 0.80))
	m["goat_cream_patch"] = _make_painterly_mat(_gen_leather_tex(Color("#dbc8a8"), 72), Vector2(2, 2), 0.24)
	m["goat_brown"] = _make_painterly_mat(_gen_leather_tex(Color("#805638"), 73), Vector2(2, 2), 0.26)
	m["goat_horn"] = _make_painterly_mat(_gen_leather_tex(Color("#baa98c"), 74), Vector2.ONE, 0.20)
	m["goat_hoof"] = _make_painterly_mat(_gen_leather_tex(Color("#362b26"), 75), Vector2.ONE, 0.16)

	m["soccer_ball"] = _gen_soccer_ball_mat()
	return m


static func _make_blob_shadow_mat() -> StandardMaterial3D:
	var size: int = 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf((1.0 - smoothstep(0.15, 0.98, d)) * 0.36, 0.0, 0.36)
			# Soft cool blue-teal Ghibli shadow instead of harsh black
			img.set_pixel(x, y, Color(0.14, 0.20, 0.26, a))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 1
	return mat


static func _add_shadow_plane(parent: Node3D, mat: StandardMaterial3D, diameter: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(diameter, diameter)
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.035, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, scale_v: Vector3 = Vector3.ONE, segs: int = 16, rings: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi


static func _add_capsule(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, scale_v: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = maxf(height, radius * 2.02)
	cm.radial_segments = 14
	cm.rings = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Smooth organic lathe mesh around +Y axis. profile: Array of Vector2(radius, y).
## Uses CW outward winding for Godot 4 front-faces & smooth generated normals.
static func _add_lathe(
	parent: Node3D,
	profile: Array[Vector2],
	segs: int,
	pos: Vector3,
	mat: Material,
	scale_v: Vector3 = Vector3.ONE,
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = profile.size()
	for r in range(rows - 1):
		var p0: Vector2 = profile[r]
		var p1: Vector2 = profile[r + 1]
		var v0: float = float(r) / float(max(1, rows - 1))
		var v1: float = float(r + 1) / float(max(1, rows - 1))
		for s in range(segs):
			var a0: float = float(s) / float(segs) * TAU
			var a1: float = float(s + 1) / float(segs) * TAU
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			var q00 := Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var q10 := Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var q01 := Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var q11 := Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			if p0.x > 0.0005:
				st.set_uv(Vector2(u0, v0)); st.add_vertex(q00)
				st.set_uv(Vector2(u1, v1)); st.add_vertex(q11)
				st.set_uv(Vector2(u0, v1)); st.add_vertex(q01)
			if p1.x > 0.0005:
				st.set_uv(Vector2(u0, v0)); st.add_vertex(q00)
				st.set_uv(Vector2(u1, v0)); st.add_vertex(q10)
				st.set_uv(Vector2(u1, v1)); st.add_vertex(q11)
			elif p0.x > 0.0005:
				st.set_uv(Vector2(u0, v0)); st.add_vertex(q00)
				st.set_uv(Vector2(u1, v0)); st.add_vertex(q10)
				st.set_uv(Vector2(u0, v1)); st.add_vertex(q01)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## Smooth tapered curved tube along polyline points & radii (CW outward winding).
static func _add_curved_tube(
	parent: Node3D,
	pts: Array[Vector3],
	radii: Array[float],
	segs: int,
	mat: Material,
	cap_end: bool = true
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var up_ref := Vector3.UP
	var n: int = pts.size()
	for i in range(n):
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			tangent = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP
		var ref: Vector3 = Vector3.RIGHT if absf(tangent.dot(up_ref)) > 0.92 else up_ref
		var side: Vector3 = tangent.cross(ref).normalized()
		var binorm: Vector3 = side.cross(tangent).normalized()
		var ring: Array[Vector3] = []
		var r_val: float = radii[i]
		for s in range(segs):
			var a: float = float(s) / float(segs) * TAU
			ring.append(pts[i] + (side * cos(a) + binorm * sin(a)) * r_val)
		rings.append(ring)

	for i in range(n - 1):
		var r0: Array[Vector3] = rings[i]
		var r1: Array[Vector3] = rings[i + 1]
		var v0: float = float(i) / float(max(1, n - 1))
		var v1: float = float(i + 1) / float(max(1, n - 1))
		for s in range(segs):
			var sn: int = (s + 1) % segs
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			# CW outward winding (matching _add_lathe!)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(r0[s])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(r1[sn])
			st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[s])

			st.set_uv(Vector2(u0, v0)); st.add_vertex(r0[s])
			st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[sn])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(r1[sn])

	if cap_end and n >= 2:
		var tip: Vector3 = pts[n - 1]
		var last_r: Array[Vector3] = rings[n - 1]
		for s in range(segs):
			var sn: int = (s + 1) % segs
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(last_r[s])
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(last_r[sn])
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _build_bocil(parent: Node3D, shadow_mat: StandardMaterial3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)

	var shadow: MeshInstance3D = _add_shadow_plane(root, shadow_mat, 1.08)

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var skin_mat: Material = mats["skin_light"]
	var shirt_mat: Material = mats["shirt_red"]
	var collar_mat: Material = mats["collar"]
	var shorts_mat: Material = mats["shorts_denim"]
	var sock_mat: Material = mats["sock"]
	var shoe_mat: Material = mats["shoe"]
	var sole_mat: Material = mats["sole"]
	var hair_mat: Material = mats["hair"]
	var eye_mat: Material = mats["eye"]
	var sparkle_mat: Material = mats["sparkle"]
	var blush_mat: Material = mats["blush"]
	var bag_mat: Material = mats["bag"]
	var bag_dark_mat: Material = mats["bag_dark"]

	# Sculpted legs with cuffed denim hems, tapered calves, ribbed socks & rounded sneakers
	var shorts_cuff: Array[Vector2] = [Vector2(0.088, -0.14), Vector2(0.094, -0.11), Vector2(0.086, -0.02), Vector2(0.072, 0.04)]
	var leg_profile: Array[Vector2] = [Vector2(0.046, -0.34), Vector2(0.056, -0.25), Vector2(0.064, -0.16), Vector2(0.055, -0.10)]
	for side_i in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side_i * 0.115, 0.44, 0.0)
		body_pivot.add_child(leg)
		_add_lathe(leg, shorts_cuff, 12, Vector3.ZERO, shorts_mat)
		_add_lathe(leg, leg_profile, 10, Vector3.ZERO, skin_mat)
		_add_cyl(leg, 0.054, 0.050, 0.075, Vector3(0.0, -0.335, 0.0), sock_mat)
		_add_capsule(leg, 0.056, 0.195, Vector3(0.0, -0.39, -0.032), shoe_mat, Vector3(1.06, 0.78, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
		_add_sphere(leg, 0.058, Vector3(0.0, -0.405, -0.105), sole_mat, Vector3(1.02, 0.52, 0.90))
		_add_box(leg, Vector3(0.114, 0.026, 0.185), Vector3(0.0, -0.43, -0.028), sole_mat)
		if side_i < 0.0:
			leg.set_meta("slot", "leg_l")
		else:
			leg.set_meta("slot", "leg_r")

	var leg_l: Node3D = null
	var leg_r: Node3D = null
	for ch in body_pivot.get_children():
		if ch.get_meta("slot", "") == "leg_l":
			leg_l = ch as Node3D
		elif ch.get_meta("slot", "") == "leg_r":
			leg_r = ch as Node3D

	# Contoured hip shorts + naturally tapered lathe shirt torso (sloping shoulders & soft waist!)
	_add_capsule(body_pivot, 0.165, 0.39, Vector3(0.0, 0.47, 0.0), shorts_mat, Vector3(1.0, 0.95, 0.84), Vector3(0.0, 0.0, PI * 0.5))
	var torso_prof: Array[Vector2] = [
		Vector2(0.02, 0.49), Vector2(0.185, 0.52), Vector2(0.175, 0.62),
		Vector2(0.192, 0.76), Vector2(0.205, 0.86), Vector2(0.145, 0.935), Vector2(0.085, 0.96)
	]
	_add_lathe(body_pivot, torso_prof, 16, Vector3.ZERO, shirt_mat, Vector3(1.12, 1.0, 0.82))
	_add_cyl(body_pivot, 0.108, 0.138, 0.055, Vector3(0.0, 0.94, 0.0), collar_mat)
	_add_cyl(body_pivot, 0.068, 0.072, 0.09, Vector3(0.0, 0.98, 0.0), skin_mat)
	_add_box(body_pivot, Vector3(0.075, 0.072, 0.018), Vector3(0.10, 0.77, -0.158), collar_mat)
	_add_box(body_pivot, Vector3(0.075, 0.018, 0.022), Vector3(0.10, 0.795, -0.160), mats["gold_trim"])

	# Tapered proportional arms with flared short sleeves & rounded hands
	var sleeve_prof: Array[Vector2] = [Vector2(0.078, -0.11), Vector2(0.074, -0.02), Vector2(0.066, 0.04), Vector2(0.01, 0.06)]
	var arm_prof: Array[Vector2] = [Vector2(0.038, -0.29), Vector2(0.044, -0.19), Vector2(0.050, -0.08)]
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.258, 0.865, 0.0)
	body_pivot.add_child(arm_l)
	_add_lathe(arm_l, sleeve_prof, 10, Vector3.ZERO, shirt_mat, Vector3.ONE, Vector3(0.0, 0.0, -0.18))
	_add_lathe(arm_l, arm_prof, 10, Vector3.ZERO, skin_mat)
	_add_sphere(arm_l, 0.050, Vector3(0.0, -0.315, -0.008), skin_mat, Vector3(0.95, 1.05, 0.88))

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.258, 0.865, 0.0)
	body_pivot.add_child(arm_r)
	_add_lathe(arm_r, sleeve_prof, 10, Vector3.ZERO, shirt_mat, Vector3.ONE, Vector3(0.0, 0.0, 0.18))
	_add_lathe(arm_r, arm_prof, 10, Vector3.ZERO, skin_mat)
	_add_sphere(arm_r, 0.050, Vector3(0.0, -0.315, -0.008), skin_mat, Vector3(0.95, 1.05, 0.88))

	# Hero Explorer Backpack (+Z — rich third-person chase silhouette!)
	var bag := Node3D.new()
	bag.position = Vector3(0.0, 0.745, 0.158)
	body_pivot.add_child(bag)
	var pack_prof: Array[Vector2] = [
		Vector2(0.02, -0.175), Vector2(0.145, -0.16), Vector2(0.155, -0.04),
		Vector2(0.145, 0.10), Vector2(0.125, 0.16), Vector2(0.02, 0.175)
	]
	_add_lathe(bag, pack_prof, 14, Vector3(0.0, -0.01, 0.065), bag_mat, Vector3(1.18, 1.0, 0.76))
	# Overhanging curved top flap + side water-bottle pouch + stitched pocket
	_add_capsule(bag, 0.095, 0.34, Vector3(0.0, 0.125, 0.075), bag_dark_mat, Vector3(1.0, 0.65, 1.05), Vector3(0.18, 0.0, PI * 0.5))
	_add_box(bag, Vector3(0.24, 0.145, 0.075), Vector3(0.0, -0.088, 0.145), bag_dark_mat)
	_add_cyl(bag, 0.046, 0.044, 0.14, Vector3(-0.185, -0.06, 0.065), bag_dark_mat)
	_add_cyl(bag, 0.036, 0.036, 0.11, Vector3(-0.185, 0.01, 0.065), mats["collar"])
	_add_cyl(bag, 0.024, 0.026, 0.028, Vector3(-0.185, 0.072, 0.065), mats["shirt_red"])
	# Twin leather buckle straps + brass buckles
	_add_box(bag, Vector3(0.038, 0.25, 0.028), Vector3(-0.082, 0.015, 0.155), bag_dark_mat)
	_add_box(bag, Vector3(0.038, 0.25, 0.028), Vector3(0.082, 0.015, 0.155), bag_dark_mat)
	_add_box(bag, Vector3(0.048, 0.030, 0.036), Vector3(-0.082, -0.025, 0.162), mats["gold_trim"])
	_add_box(bag, Vector3(0.048, 0.030, 0.036), Vector3(0.082, -0.025, 0.162), mats["gold_trim"])
	# Rolled sage picnic mat on top strapped with twin leather rings!
	_add_capsule(bag, 0.056, 0.35, Vector3(0.0, 0.205, 0.06), mats["bedroll"], Vector3.ONE, Vector3(0.0, 0.0, PI * 0.5))
	_add_cyl(bag, 0.061, 0.061, 0.024, Vector3(-0.085, 0.205, 0.06), bag_dark_mat).rotation.z = PI * 0.5
	_add_cyl(bag, 0.061, 0.061, 0.024, Vector3(0.085, 0.205, 0.06), bag_dark_mat).rotation.z = PI * 0.5
	# Front shoulder straps
	_add_curved_tube(body_pivot, [Vector3(-0.12, 0.92, 0.08), Vector3(-0.13, 0.87, -0.10), Vector3(-0.125, 0.65, -0.145)], [0.026, 0.028, 0.024], 6, bag_dark_mat, false)
	_add_curved_tube(body_pivot, [Vector3(0.12, 0.92, 0.08), Vector3(0.13, 0.87, -0.10), Vector3(0.125, 0.65, -0.145)], [0.026, 0.028, 0.024], 6, bag_dark_mat, false)

	# Smooth chibi head (facing -Z) with sculpted layered curved hair locks!
	var head := Node3D.new()
	head.position = Vector3(0.0, 1.19, 0.0)
	body_pivot.add_child(head)
	_add_sphere(head, 0.258, Vector3.ZERO, skin_mat, Vector3(1.04, 0.98, 1.0), 20, 14)
	_add_sphere(head, 0.052, Vector3(-0.256, -0.015, 0.01), skin_mat, Vector3(0.75, 1.05, 0.88))
	_add_sphere(head, 0.052, Vector3(0.256, -0.015, 0.01), skin_mat, Vector3(0.75, 1.05, 0.88))
	_add_sphere(head, 0.030, Vector3(0.0, -0.042, -0.258), skin_mat, Vector3(0.9, 0.72, 0.85))
	# Hair volume + layered sweeping locks (front poni, sides, & nape locks visible from behind!)
	_add_sphere(head, 0.268, Vector3(0.0, 0.062, 0.032), hair_mat, Vector3(1.06, 0.93, 1.04), 20, 14)
	_add_curved_tube(head, [Vector3(0.02, 0.26, 0.02), Vector3(0.05, 0.35, 0.07), Vector3(0.09, 0.33, 0.14)], [0.048, 0.034, 0.008], 7, hair_mat)
	for bk in [-0.14, -0.05, 0.05, 0.14]:
		_add_curved_tube(head, [Vector3(bk * 0.9, 0.11, 0.21), Vector3(bk * 1.05, -0.01, 0.24), Vector3(bk * 0.95, -0.13, 0.21)], [0.068, 0.060, 0.018], 7, hair_mat)
	_add_curved_tube(head, [Vector3(-0.18, 0.16, -0.11), Vector3(-0.14, 0.10, -0.23), Vector3(-0.08, 0.04, -0.24)], [0.068, 0.058, 0.016], 7, hair_mat)
	_add_curved_tube(head, [Vector3(0.0, 0.19, -0.15), Vector3(-0.02, 0.12, -0.25), Vector3(0.02, 0.045, -0.255)], [0.072, 0.062, 0.018], 7, hair_mat)
	_add_curved_tube(head, [Vector3(0.18, 0.16, -0.11), Vector3(0.14, 0.10, -0.23), Vector3(0.08, 0.04, -0.24)], [0.068, 0.058, 0.016], 7, hair_mat)
	_add_curved_tube(head, [Vector3(-0.22, 0.10, -0.06), Vector3(-0.24, -0.02, -0.10), Vector3(-0.21, -0.11, -0.08)], [0.056, 0.046, 0.014], 6, hair_mat)
	_add_curved_tube(head, [Vector3(0.22, 0.10, -0.06), Vector3(0.24, -0.02, -0.10), Vector3(0.21, -0.11, -0.08)], [0.056, 0.046, 0.014], 6, hair_mat)

	# Eyes, dual sparkles, brows, cheeks & smile
	_add_sphere(head, 0.039, Vector3(-0.095, -0.015, -0.236), eye_mat, Vector3(0.9, 1.15, 0.6))
	_add_sphere(head, 0.039, Vector3(0.095, -0.015, -0.236), eye_mat, Vector3(0.9, 1.15, 0.6))
	_add_sphere(head, 0.014, Vector3(-0.082, 0.004, -0.264), sparkle_mat)
	_add_sphere(head, 0.014, Vector3(0.108, 0.004, -0.264), sparkle_mat)
	_add_box(head, Vector3(0.068, 0.014, 0.016), Vector3(-0.095, 0.046, -0.238), hair_mat, Vector3(0.0, 0.0, 0.10))
	_add_box(head, Vector3(0.068, 0.014, 0.016), Vector3(0.095, 0.046, -0.238), hair_mat, Vector3(0.0, 0.0, -0.10))
	_add_sphere(head, 0.036, Vector3(-0.16, -0.068, -0.205), blush_mat, Vector3(1.1, 0.58, 0.4))
	_add_sphere(head, 0.036, Vector3(0.16, -0.068, -0.205), blush_mat, Vector3(1.1, 0.58, 0.4))
	_add_box(head, Vector3(0.072, 0.015, 0.015), Vector3(0.0, -0.098, -0.244), eye_mat)

	return {
		"node": root,
		"parts": {
			"body_pivot": body_pivot,
			"head": head,
			"arm_l": arm_l,
			"arm_r": arm_r,
			"leg_l": leg_l,
			"leg_r": leg_r,
			"bag": bag,
			"shadow": shadow,
		}
	}


static func _build_npc(
	parent: Node3D,
	shadow_mat: StandardMaterial3D,
	mats: Dictionary,
	node_name: String,
	shirt_mat: Material,
	bottom_mat: Material,
	hair_mat: Material,
	skin_mat: Material,
	has_cap: bool,
	is_ustadz: bool
) -> Dictionary:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)

	var shadow: MeshInstance3D = _add_shadow_plane(root, shadow_mat, 1.06)

	var body_pivot := Node3D.new()
	root.add_child(body_pivot)

	var eye_mat: Material = mats["eye"]
	var shoe_mat: Material = mats["shoe"]
	var sole_mat: Material = mats["sole"]
	var sparkle_mat: Material = mats["sparkle"]

	var scale_h: float = 1.18 if is_ustadz else 1.0
	body_pivot.scale = Vector3(scale_h, scale_h, scale_h)

	if is_ustadz:
		var sarung_prof: Array[Vector2] = [Vector2(0.02, 0.03), Vector2(0.245, 0.05), Vector2(0.228, 0.25), Vector2(0.195, 0.50)]
		_add_lathe(body_pivot, sarung_prof, 16, Vector3.ZERO, bottom_mat, Vector3(1.06, 1.0, 0.90))
		_add_capsule(body_pivot, 0.048, 0.16, Vector3(-0.10, 0.04, -0.02), shoe_mat, Vector3(1.05, 0.65, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
		_add_capsule(body_pivot, 0.048, 0.16, Vector3(0.10, 0.04, -0.02), shoe_mat, Vector3(1.05, 0.65, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
		var koko_prof: Array[Vector2] = [Vector2(0.02, 0.44), Vector2(0.215, 0.46), Vector2(0.195, 0.64), Vector2(0.205, 0.85), Vector2(0.138, 0.94), Vector2(0.085, 0.965)]
		_add_lathe(body_pivot, koko_prof, 16, Vector3.ZERO, shirt_mat, Vector3(1.10, 1.0, 0.84))
		_add_cyl(body_pivot, 0.105, 0.130, 0.058, Vector3(0.0, 0.945, 0.0), shirt_mat)
	else:
		var npc_leg_prof: Array[Vector2] = [Vector2(0.044, 0.06), Vector2(0.058, 0.20), Vector2(0.062, 0.34), Vector2(0.052, 0.40)]
		for side_i in [-1.0, 1.0]:
			_add_lathe(body_pivot, npc_leg_prof, 10, Vector3(side_i * 0.11, 0.0, 0.0), skin_mat)
			_add_capsule(body_pivot, 0.055, 0.185, Vector3(side_i * 0.11, 0.048, -0.03), shoe_mat, Vector3(1.05, 0.76, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
			_add_box(body_pivot, Vector3(0.11, 0.024, 0.185), Vector3(side_i * 0.11, 0.015, -0.028), sole_mat)
		_add_capsule(body_pivot, 0.158, 0.38, Vector3(0.0, 0.46, 0.0), bottom_mat, Vector3(1.0, 0.95, 0.85), Vector3(0.0, 0.0, PI * 0.5))
		var torso_p: Array[Vector2] = [Vector2(0.02, 0.49), Vector2(0.180, 0.52), Vector2(0.172, 0.63), Vector2(0.195, 0.85), Vector2(0.138, 0.93), Vector2(0.085, 0.955)]
		_add_lathe(body_pivot, torso_p, 16, Vector3.ZERO, shirt_mat, Vector3(1.10, 1.0, 0.82))
		_add_cyl(body_pivot, 0.105, 0.135, 0.052, Vector3(0.0, 0.928, 0.0), mats["collar"])

	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.255, 0.86, 0.0)
	body_pivot.add_child(arm_l)
	if is_ustadz:
		_add_lathe(arm_l, [Vector2(0.052, -0.27), Vector2(0.064, -0.10), Vector2(0.062, 0.02), Vector2(0.01, 0.05)], 10, Vector3.ZERO, shirt_mat)
	else:
		_add_sphere(arm_l, 0.075, Vector3(0.0, -0.02, 0.0), shirt_mat)
		_add_lathe(arm_l, [Vector2(0.036, -0.28), Vector2(0.046, -0.14), Vector2(0.048, -0.05)], 10, Vector3.ZERO, skin_mat)
	_add_sphere(arm_l, 0.050, Vector3(0.0, -0.30, 0.0), skin_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.255, 0.86, 0.0)
	body_pivot.add_child(arm_r)
	if is_ustadz:
		_add_lathe(arm_r, [Vector2(0.052, -0.27), Vector2(0.064, -0.10), Vector2(0.062, 0.02), Vector2(0.01, 0.05)], 10, Vector3.ZERO, shirt_mat)
	else:
		_add_sphere(arm_r, 0.075, Vector3(0.0, -0.02, 0.0), shirt_mat)
		_add_lathe(arm_r, [Vector2(0.036, -0.28), Vector2(0.046, -0.14), Vector2(0.048, -0.05)], 10, Vector3.ZERO, skin_mat)
	_add_sphere(arm_r, 0.050, Vector3(0.0, -0.30, 0.0), skin_mat)

	var head := Node3D.new()
	head.position = Vector3(0.0, 1.16, 0.0)
	body_pivot.add_child(head)
	_add_sphere(head, 0.24, Vector3.ZERO, skin_mat, Vector3(1.02, 0.98, 1.0), 18, 12)
	_add_sphere(head, 0.046, Vector3(-0.238, -0.01, 0.01), skin_mat, Vector3(0.75, 1.05, 0.88))
	_add_sphere(head, 0.046, Vector3(0.238, -0.01, 0.01), skin_mat, Vector3(0.75, 1.05, 0.88))
	_add_sphere(head, 0.028, Vector3(0.0, -0.036, -0.236), skin_mat)
	_add_sphere(head, 0.034, Vector3(-0.088, -0.01, -0.22), eye_mat)
	_add_sphere(head, 0.034, Vector3(0.088, -0.01, -0.22), eye_mat)
	_add_sphere(head, 0.011, Vector3(-0.078, 0.004, -0.245), sparkle_mat)
	_add_sphere(head, 0.011, Vector3(0.098, 0.004, -0.245), sparkle_mat)
	_add_box(head, Vector3(0.068, 0.015, 0.015), Vector3(0.0, -0.088, -0.23), eye_mat)

	if is_ustadz:
		_add_lathe(head, [Vector2(0.215, 0.125), Vector2(0.205, 0.24), Vector2(0.165, 0.275), Vector2(0.01, 0.285)], 14, Vector3.ZERO, mats["peci"])
		_add_curved_tube(head, [Vector3(0.0, -0.09, -0.20), Vector3(0.0, -0.17, -0.19), Vector3(0.0, -0.22, -0.15)], [0.095, 0.072, 0.028], 8, mats["beard"])
	elif has_cap:
		_add_sphere(head, 0.248, Vector3(0.0, 0.058, 0.02), hair_mat, Vector3(1.04, 0.9, 1.02))
		_add_sphere(head, 0.248, Vector3(0.0, 0.14, 0.0), mats["cap_red"], Vector3(1.02, 0.62, 1.02))
		_add_box(head, Vector3(0.28, 0.026, 0.20), Vector3(0.0, 0.132, -0.21), mats["cap_red"], Vector3(0.12, 0.0, 0.0))
	else:
		_add_sphere(head, 0.252, Vector3(0.0, 0.058, 0.02), hair_mat, Vector3(1.05, 0.92, 1.02))
		for bk in [-0.12, 0.0, 0.12]:
			_add_curved_tube(head, [Vector3(bk, 0.18, -0.11), Vector3(bk * 0.9, 0.12, -0.22), Vector3(bk * 0.7, 0.06, -0.23)], [0.062, 0.050, 0.015], 6, hair_mat)
		for bk2 in [-0.11, 0.0, 0.11]:
			_add_curved_tube(head, [Vector3(bk2, 0.10, 0.20), Vector3(bk2, -0.02, 0.22), Vector3(bk2, -0.11, 0.19)], [0.062, 0.050, 0.014], 6, hair_mat)

	return {
		"node": root,
		"parts": {
			"body_pivot": body_pivot,
			"head": head,
			"arm_l": arm_l,
			"arm_r": arm_r,
			"shadow": shadow,
		}
	}


static func _build_sleeping_cat(parent: Node3D, shadow_mat: StandardMaterial3D, mats: Dictionary, pos_xz: Vector2) -> Dictionary:
	var root := Node3D.new()
	root.name = "CatWarung"
	root.position = Vector3(pos_xz.x, TerrainData.get_walk_height(pos_xz.x, pos_xz.y), pos_xz.y)
	root.rotation.y = -0.6
	parent.add_child(root)

	_add_shadow_plane(root, shadow_mat, 0.98)

	var tabby_mat: Material = mats["cat_tabby"]
	var cream_mat: Material = mats["cat_cream"]
	var pink_mat: Material = mats["cat_pink"]
	var dark_mat: Material = mats["eye"]

	var body := Node3D.new()
	root.add_child(body)
	# Smooth curved sleeping tabby spine curling naturally
	_add_curved_tube(
		body,
		[Vector3(-0.24, 0.13, -0.04), Vector3(-0.08, 0.17, -0.09), Vector3(0.11, 0.16, -0.02), Vector3(0.24, 0.145, 0.08)],
		[0.145, 0.168, 0.158, 0.118],
		12,
		tabby_mat
	)
	_add_sphere(body, 0.066, Vector3(0.24, 0.066, 0.19), cream_mat, Vector3(1.15, 0.68, 0.96))
	_add_sphere(body, 0.060, Vector3(0.12, 0.062, 0.21), cream_mat, Vector3(1.15, 0.68, 0.96))
	_add_sphere(body, 0.148, Vector3(0.24, 0.165, 0.09), tabby_mat, Vector3(1.06, 0.90, 0.98))
	_add_sphere(body, 0.065, Vector3(0.32, 0.115, 0.155), cream_mat, Vector3(1.1, 0.68, 0.85))
	_add_sphere(body, 0.022, Vector3(0.375, 0.128, 0.155), pink_mat)
	# Sculpted sharp pointed ears with pink inner cups
	_add_lathe(body, [Vector2(0.048, 0.0), Vector2(0.032, 0.055), Vector2(0.004, 0.105)], 8, Vector3(0.22, 0.24, 0.005), tabby_mat, Vector3(1.0, 1.0, 0.82), Vector3(-0.18, 0.0, 0.12))
	_add_lathe(body, [Vector2(0.048, 0.0), Vector2(0.032, 0.055), Vector2(0.004, 0.105)], 8, Vector3(0.22, 0.24, 0.185), tabby_mat, Vector3(1.0, 1.0, 0.82), Vector3(0.18, 0.0, 0.12))
	_add_lathe(body, [Vector2(0.028, 0.0), Vector2(0.016, 0.04), Vector2(0.003, 0.072)], 6, Vector3(0.238, 0.25, 0.012), pink_mat, Vector3.ONE, Vector3(-0.18, 0.0, 0.12))
	_add_lathe(body, [Vector2(0.028, 0.0), Vector2(0.016, 0.04), Vector2(0.003, 0.072)], 6, Vector3(0.238, 0.25, 0.178), pink_mat, Vector3.ONE, Vector3(0.18, 0.0, 0.12))
	_add_box(body, Vector3(0.016, 0.012, 0.052), Vector3(0.365, 0.182, 0.055), dark_mat)
	_add_box(body, Vector3(0.016, 0.012, 0.052), Vector3(0.365, 0.182, 0.145), dark_mat)

	# Smooth tapered curling tail wrapping neatly beside paws
	var tail := Node3D.new()
	tail.position = Vector3(-0.23, 0.08, -0.02)
	root.add_child(tail)
	_add_curved_tube(
		tail,
		[Vector3(0.0, 0.02, 0.0), Vector3(-0.11, 0.0, 0.09), Vector3(-0.14, 0.0, 0.22), Vector3(-0.04, 0.0, 0.27)],
		[0.045, 0.040, 0.033, 0.020],
		8,
		tabby_mat
	)
	_add_sphere(tail, 0.024, Vector3(-0.04, 0.0, 0.27), cream_mat)

	return {"root": root, "body": body, "tail": tail}


static func _build_chicken(
	parent: Node3D,
	shadow_mat: StandardMaterial3D,
	mats: Dictionary,
	home: Vector2,
	feather_mat: Material,
	index: int,
	in_pen: bool = false
) -> Dictionary:
	var root := Node3D.new()
	root.name = "Chicken_%d" % index
	root.position = Vector3(home.x, TerrainData.get_walk_height(home.x, home.y), home.y)
	parent.add_child(root)

	_add_shadow_plane(root, shadow_mat, 0.56)

	var comb_mat: Material = mats["comb"]
	var beak_mat: Material = mats["beak"]
	var eye_mat: Material = mats["eye"]

	# Slender legs with tiny splayed toes
	for sx in [-0.055, 0.055]:
		_add_cyl(root, 0.013, 0.010, 0.19, Vector3(sx, 0.095, 0.0), beak_mat)
		_add_box(root, Vector3(0.016, 0.010, 0.075), Vector3(sx, 0.008, -0.025), beak_mat)
		_add_box(root, Vector3(0.014, 0.010, 0.060), Vector3(sx - 0.02, 0.008, -0.018), beak_mat, Vector3(0.0, 0.45, 0.0))
		_add_box(root, Vector3(0.014, 0.010, 0.060), Vector3(sx + 0.02, 0.008, -0.018), beak_mat, Vector3(0.0, -0.45, 0.0))

	# Smooth lathe plump rounded-breast oval body (axis rotated along Z!)
	var chicken_prof: Array[Vector2] = [
		Vector2(0.01, -0.22), Vector2(0.11, -0.17), Vector2(0.155, -0.07),
		Vector2(0.145, 0.05), Vector2(0.105, 0.15), Vector2(0.045, 0.21), Vector2(0.01, 0.23)
	]
	_add_lathe(root, chicken_prof, 14, Vector3(0.0, 0.265, 0.02), feather_mat, Vector3(0.92, 0.94, 1.0), Vector3(PI * 0.5, 0.0, 0.0))

	# Layered 5-feather curved fan tail (+Z back)
	for ft in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		var off_x: float = ft * 0.028
		var lift: float = 0.44 - absf(ft) * 0.032
		_add_curved_tube(
			root,
			[Vector3(off_x * 0.4, 0.30, 0.16), Vector3(off_x * 0.85, 0.37, 0.22), Vector3(off_x * 1.15, lift, 0.28 + (2.0 - absf(ft)) * 0.015)],
			[0.030, 0.036, 0.008],
			6,
			feather_mat
		)

	# Articulated curved side wings
	var wing_l := Node3D.new()
	wing_l.position = Vector3(-0.13, 0.295, 0.0)
	root.add_child(wing_l)
	_add_sphere(wing_l, 0.088, Vector3(-0.022, -0.022, 0.03), feather_mat, Vector3(0.42, 0.86, 1.35))

	var wing_r := Node3D.new()
	wing_r.position = Vector3(0.13, 0.295, 0.0)
	root.add_child(wing_r)
	_add_sphere(wing_r, 0.088, Vector3(0.022, -0.022, 0.03), feather_mat, Vector3(0.42, 0.86, 1.35))

	# Graceful curved neck & head pivot (-Z forward) with 3-lobe serrated comb
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.32, -0.115)
	root.add_child(head)
	_add_curved_tube(head, [Vector3(0.0, -0.03, 0.02), Vector3(0.0, 0.05, -0.025), Vector3(0.0, 0.11, -0.04)], [0.088, 0.070, 0.058], 10, feather_mat, false)
	_add_sphere(head, 0.084, Vector3(0.0, 0.125, -0.045), feather_mat, Vector3(0.95, 0.96, 1.08))
	_add_lathe(head, [Vector2(0.030, 0.0), Vector2(0.018, 0.048), Vector2(0.003, 0.095)], 8, Vector3(0.0, 0.115, -0.11), beak_mat, Vector3(0.85, 1.0, 1.0), Vector3(-PI * 0.48, 0.0, 0.0))
	_add_sphere(head, 0.022, Vector3(0.0, 0.078, -0.11), comb_mat, Vector3(0.62, 1.15, 0.72))
	# 3-lobe serrated red comb
	_add_sphere(head, 0.026, Vector3(0.0, 0.21, -0.085), comb_mat, Vector3(0.48, 0.95, 0.85))
	_add_sphere(head, 0.031, Vector3(0.0, 0.222, -0.045), comb_mat, Vector3(0.48, 1.08, 0.85))
	_add_sphere(head, 0.024, Vector3(0.0, 0.205, -0.005), comb_mat, Vector3(0.48, 0.92, 0.85))
	_add_sphere(head, 0.015, Vector3(-0.062, 0.138, -0.092), eye_mat)
	_add_sphere(head, 0.015, Vector3(0.062, 0.138, -0.092), eye_mat)

	var init_target: Vector2 = Vector2(randf_range(-30.7, -27.3), randf_range(-18.0, -16.5)) if in_pen else (home + Vector2(1.8, 0.6))
	return {
		"node": root,
		"head": head,
		"wing_l": wing_l,
		"wing_r": wing_r,
		"pos": home,
		"home": home,
		"target": init_target,
		"yaw": randf() * TAU,
		"speed": randf_range(0.55, 0.90) if in_pen else randf_range(0.85, 1.25),
		"state": "walk",
		"timer": randf_range(1.2, 3.5),
		"phase": float(index) * 2.1,
		"in_pen": in_pen,
	}


static func _build_goat(
	parent: Node3D,
	shadow_mat: StandardMaterial3D,
	mats: Dictionary,
	pos_xz: Vector2,
	yaw: float,
	coat_mat: Material,
	patch_mat: Material,
	index: int
) -> Dictionary:
	var root := Node3D.new()
	root.name = "Goat_%d" % index
	root.position = Vector3(pos_xz.x, TerrainData.get_walk_height(pos_xz.x, pos_xz.y), pos_xz.y)
	root.rotation.y = yaw
	parent.add_child(root)

	_add_shadow_plane(root, shadow_mat, 1.28)

	var horn_mat: Material = mats["goat_horn"]
	var hoof_mat: Material = mats["goat_hoof"]
	var eye_mat: Material = mats["eye"]
	var nose_mat: Material = mats["cat_pink"]

	# Slender jointed legs (upper thigh/forearm -> knee -> cannon bone -> dark cloven hoof!)
	var leg_specs: Array[Dictionary] = [
		{"x": -0.135, "z": -0.24, "back": false},
		{"x": 0.135, "z": -0.24, "back": false},
		{"x": -0.140, "z": 0.25, "back": true},
		{"x": 0.140, "z": 0.25, "back": true},
	]
	for ls in leg_specs:
		var lx: float = float(ls["x"])
		var lz: float = float(ls["z"])
		var is_bk: bool = bool(ls["back"])
		var knee_z: float = lz + (0.045 if is_bk else -0.02)
		_add_curved_tube(
			root,
			[Vector3(lx, 0.45, lz), Vector3(lx, 0.25, knee_z), Vector3(lx, 0.055, lz)],
			[0.068 if is_bk else 0.055, 0.036, 0.029],
			8,
			coat_mat,
			false
		)
		_add_lathe(root, [Vector2(0.038, 0.0), Vector2(0.034, 0.052), Vector2(0.028, 0.068)], 8, Vector3(lx, 0.0, lz), hoof_mat)

	var body := Node3D.new()
	body.position = Vector3(0.0, 0.49, 0.0)
	root.add_child(body)
	var goat_body_prof: Array[Vector2] = [
		Vector2(0.02, -0.37), Vector2(0.175, -0.30), Vector2(0.205, -0.10),
		Vector2(0.215, 0.10), Vector2(0.195, 0.29), Vector2(0.11, 0.37), Vector2(0.02, 0.40)
	]
	_add_lathe(body, goat_body_prof, 14, Vector3.ZERO, coat_mat, Vector3(0.92, 0.96, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
	_add_sphere(body, 0.205, Vector3(0.015, 0.045, 0.04), patch_mat, Vector3(0.94, 0.85, 1.15))

	# Fluffy upturned curved tail (+Z back)
	var tail := Node3D.new()
	tail.position = Vector3(0.0, 0.13, 0.36)
	body.add_child(tail)
	_add_curved_tube(tail, [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.06, 0.06), Vector3(0.0, 0.14, 0.04)], [0.042, 0.036, 0.016], 7, patch_mat)

	# Articulated curved neck & tapered snout/muzzle (-Z forward)
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.09, -0.31)
	body.add_child(head)
	_add_curved_tube(
		head,
		[Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.12, -0.04), Vector3(0.0, 0.23, -0.11)],
		[0.125, 0.098, 0.085],
		10,
		coat_mat,
		false
	)
	_add_sphere(head, 0.128, Vector3(0.0, 0.255, -0.14), coat_mat, Vector3(0.86, 0.92, 1.08))
	# Smooth tapered goat snout/muzzle
	_add_lathe(
		head,
		[Vector2(0.092, 0.0), Vector2(0.072, 0.09), Vector2(0.052, 0.18), Vector2(0.028, 0.22), Vector2(0.008, 0.23)],
		10,
		Vector3(0.0, 0.245, -0.18),
		patch_mat,
		Vector3(0.92, 1.0, 0.86),
		Vector3(-PI * 0.56, 0.0, 0.0)
	)
	_add_sphere(head, 0.026, Vector3(0.0, 0.20, -0.385), nose_mat, Vector3(1.1, 0.72, 0.72))
	# Chin beard tuft
	_add_curved_tube(head, [Vector3(0.0, 0.165, -0.30), Vector3(0.0, 0.10, -0.29), Vector3(0.0, 0.055, -0.275)], [0.036, 0.026, 0.008], 6, patch_mat)
	_add_sphere(head, 0.022, Vector3(-0.088, 0.28, -0.19), eye_mat)
	_add_sphere(head, 0.022, Vector3(0.088, 0.28, -0.19), eye_mat)

	# Swept-back curved horns
	for sx in [-1.0, 1.0]:
		_add_curved_tube(
			head,
			[Vector3(sx * 0.048, 0.34, -0.13), Vector3(sx * 0.072, 0.42, -0.08), Vector3(sx * 0.095, 0.45, 0.0)],
			[0.026, 0.018, 0.006],
			7,
			horn_mat
		)

	# Drooping curved floppy ears
	var ear_l := Node3D.new()
	ear_l.position = Vector3(-0.095, 0.29, -0.125)
	head.add_child(ear_l)
	_add_curved_tube(ear_l, [Vector3(0.0, 0.0, 0.0), Vector3(-0.065, -0.03, 0.02), Vector3(-0.095, -0.095, 0.04)], [0.032, 0.028, 0.012], 6, patch_mat)

	var ear_r := Node3D.new()
	ear_r.position = Vector3(0.095, 0.29, -0.125)
	head.add_child(ear_r)
	_add_curved_tube(ear_r, [Vector3(0.0, 0.0, 0.0), Vector3(0.065, -0.03, 0.02), Vector3(0.095, -0.095, 0.04)], [0.032, 0.028, 0.012], 6, patch_mat)

	return {
		"node": root,
		"body": body,
		"head": head,
		"ear_l": ear_l,
		"ear_r": ear_r,
		"tail": tail,
		"phase": float(index) * 2.4 + 0.5,
	}


static func _build_soccer_ball(parent: Node3D, shadow_mat: StandardMaterial3D, mat: Material) -> Dictionary:
	var ball := MeshInstance3D.new()
	ball.name = "SoccerBall"
	var sm := SphereMesh.new()
	sm.radius = BALL_RADIUS
	sm.height = BALL_RADIUS * 2.0
	sm.radial_segments = 24
	sm.rings = 16
	ball.mesh = sm
	ball.material_override = mat
	var bx: float = LAPANGAN_CENTER.x
	var bz: float = LAPANGAN_CENTER.y
	ball.position = Vector3(bx, TerrainData.get_walk_height(bx, bz) + BALL_RADIUS, bz)
	ball.set_meta("vel", Vector3.ZERO)
	parent.add_child(ball)

	var shadow: MeshInstance3D = _add_shadow_plane(parent, shadow_mat, 0.64)
	shadow.name = "SoccerBallShadow"
	shadow.position = Vector3(bx, TerrainData.get_walk_height(bx, bz) + 0.04, bz)

	return {"mesh": ball, "shadow": shadow}


static func _build_fireflies(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Fireflies"
	parent.add_child(root)

	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = FIREFLY_COUNT

	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 6
	sphere.rings = 4
	mm.mesh = sphere

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.35, 0.85)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.25)
	mat.emission_energy_multiplier = 3.2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)

	var seeds: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260420

	for i in range(FIREFLY_COUNT):
		var px: float = 0.0
		var pz: float = 0.0
		var zone: int = i % 3
		if zone == 0:
			var idx: int = rng.randi_range(2, TerrainData.RIVER_PTS.size() - 3)
			var p: Vector2 = TerrainData.RIVER_PTS[idx]
			px = p.x + rng.randf_range(-8.0, 8.0)
			pz = p.y + rng.randf_range(-7.0, 7.0)
		elif zone == 1:
			px = rng.randf_range(20.0, 62.0)
			pz = rng.randf_range(36.0, 72.0)
		else:
			px = rng.randf_range(44.0, 74.0)
			pz = rng.randf_range(-24.0, 6.0)

		var py: float = maxf(TerrainData.WATER_LEVEL + 0.6, TerrainData.get_height(px, pz) + rng.randf_range(0.6, 2.3))
		seeds.append({
			"x": px,
			"y": py,
			"z": pz,
			"phase": rng.randf() * TAU,
			"speed": rng.randf_range(0.65, 1.45),
			"radius": rng.randf_range(0.7, 2.2),
		})

	return {
		"root": root,
		"multimesh": mm,
		"material": mat,
		"seeds": seeds,
	}


static func _build_target_ring(parent: Node3D) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.72
	torus.rings = 20
	torus.ring_segments = 8

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.92, 0.55, 0.80)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.86, 0.42)
	mat.emission_energy_multiplier = 1.4

	var mi := MeshInstance3D.new()
	mi.name = "WalkTargetRing"
	mi.mesh = torus
	mi.material_override = mat
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
