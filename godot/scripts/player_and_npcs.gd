class_name PlayerAndNPCs
extends RefCounted

## Stylized yet richly textured 3D Bocil character, village NPCs, sleeping warung cat,
## roaming kampung chickens, stitched-leather soccer ball with slope physics, golden night
## fireflies, and tap-to-walk target ring.
## Lightweight PBR procedural textures (albedo + Sobel normal + roughness) cached locally
## for smooth mobile FPS on Godot 4.8 gl_compatibility.
## Character forward convention: local -Z faces forward (backpack at +Z).

const BALL_RADIUS: float = 0.24
const LAPANGAN_CENTER: Vector2 = Vector2(-34.0, 24.0)
const LAPANGAN_MAX_DIST: float = 15.5
const FIREFLY_COUNT: int = 72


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

	# Budi (kaos biru sporty) at Lapangan Bola — 12:00 to 17:00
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
		# Kandang ayam pen area (x: -31.2..-26.8, z: -20.5..-16.2; hut centered -29.0, -19.2)
		{"home": Vector2(-28.4, -17.3), "mat": mats["feather_white"], "pen": true},
		{"home": Vector2(-29.8, -17.6), "mat": mats["feather_brown"], "pen": true},
		{"home": Vector2(-27.6, -16.8), "mat": mats["feather_dark"], "pen": true},
	]
	var chickens: Array = []
	for i in range(chicken_specs.size()):
		var cs: Dictionary = chicken_specs[i]
		var c_data: Dictionary = _build_chicken(root, shadow_mat, mats, cs["home"], cs["mat"], i, bool(cs["pen"]))
		chickens.append(c_data)

	# 4b. 2 Cute 3D goats (kambing) inside kandang_kambing front pen (x: -17.4..-13.6, z: -20.2..-17.6)
	var goats: Array = [
		_build_goat(root, shadow_mat, mats, Vector2(-16.1, -18.8), 0.55, mats["goat_white"], mats["goat_cream_patch"], 0),
		_build_goat(root, shadow_mat, mats, Vector2(-14.7, -19.2), -0.65, mats["goat_brown"], mats["goat_white"], 1),
	]

	# 5. Kickable stitched-leather soccer ball at Lapangan Bola
	var ball_bundle: Dictionary = _build_soccer_ball(root, shadow_mat, mats["soccer_ball"])
	var ball_mesh: MeshInstance3D = ball_bundle["mesh"]
	var ball_shadow: MeshInstance3D = ball_bundle["shadow"]

	# 6. Golden night fireflies (MultiMeshInstance3D — ultra fast on mobile gl_compatibility)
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


## Helper for main.gd to animate the player limbs, bounce, backpack sway, and ground tilt.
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


## Helper to kick the 3D soccer ball in a horizontal direction.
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
			# Alternate gently between grazing down and looking up cheerfully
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


# --- Lightweight Procedural PBR Texture Generator (Cached & Fast) ---

static func _hash2i(x: int, y: int, seed_v: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_v * 1442695041)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0x7fffffff) / 2147483647.0


static func _make_normal_from_height(hbuf: PackedFloat32Array, w: int, h: int, strength: float) -> ImageTexture:
	var bytes := PackedByteArray()
	bytes.resize(w * h * 3)
	var idx: int = 0
	for y in range(h):
		var ym: int = (y - 1 + h) % h
		var yp: int = (y + 1) % h
		for x in range(w):
			var xm: int = (x - 1 + w) % w
			var xp: int = (x + 1) % w
			var tl: float = hbuf[ym * w + xm]
			var t: float = hbuf[ym * w + x]
			var tr: float = hbuf[ym * w + xp]
			var l: float = hbuf[y * w + xm]
			var r: float = hbuf[y * w + xp]
			var bl: float = hbuf[yp * w + xm]
			var b: float = hbuf[yp * w + x]
			var br: float = hbuf[yp * w + xp]
			var dx: float = (tr + 2.0 * r + br - (tl + 2.0 * l + bl)) * strength
			var dy: float = (bl + 2.0 * b + br - (tl + 2.0 * t + tr)) * strength
			var inv_len: float = 1.0 / sqrt(dx * dx + dy * dy + 1.0)
			bytes[idx] = int(clampf((-dx * inv_len * 0.5 + 0.5) * 255.0, 0.0, 255.0))
			bytes[idx + 1] = int(clampf((-dy * inv_len * 0.5 + 0.5) * 255.0, 0.0, 255.0))
			bytes[idx + 2] = int(clampf((inv_len * 0.5 + 0.5) * 255.0, 0.0, 255.0))
			idx += 3
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, bytes)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_pbr_mat(
	albedo_tex: ImageTexture,
	normal_tex: ImageTexture,
	rough_val: float,
	normal_scale: float = 0.65,
	uv_scale: Vector3 = Vector3.ONE,
	metallic_val: float = 0.0,
	rough_tex: ImageTexture = null
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = albedo_tex
	if normal_tex != null:
		m.normal_enabled = true
		m.normal_texture = normal_tex
		m.normal_scale = normal_scale
	m.roughness = rough_val
	if rough_tex != null:
		m.roughness_texture = rough_tex
	m.metallic = metallic_val
	m.uv1_scale = uv_scale
	return m


static func _gen_weave_pair(base: Color, accent: Color, seed_v: int, cell: int, stripe_mode: int = 0) -> Dictionary:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var hbuf := PackedFloat32Array()
	hbuf.resize(s * s)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var fx: float = float(x % cell) / float(cell)
			var fy: float = float(y % cell) / float(cell)
			var checker: bool = ((x / cell) + (y / cell)) % 2 == 0
			var ridge: float = sin(fx * PI) if checker else sin(fy * PI)
			var noise: float = (_hash2i(x, y, seed_v) - 0.5) * 0.09
			var hv: float = clampf(0.45 + ridge * 0.35 + noise, 0.0, 1.0)
			hbuf[y * s + x] = hv

			var col: Color = base.lerp(accent, ridge * 0.28 + noise * 0.6)
			if stripe_mode == 1:
				# Denim diagonal twill
				var tw: float = sin(float(x + y) * 0.9) * 0.5 + 0.5
				col = base.lerp(accent, tw * 0.35 + noise * 0.5)
				hbuf[y * s + x] = clampf(0.4 + tw * 0.35 + noise, 0.0, 1.0)
			elif stripe_mode == 2:
				# Authentic Indonesian sarung plaid (kotak-kotak)
				var px: int = x % 32
				var py: int = y % 32
				var gx: bool = (px >= 12 and px <= 16) or (px >= 28)
				var gy: bool = (py >= 12 and py <= 16) or (py >= 28)
				var fine_x: bool = (px == 6 or px == 22)
				var fine_y: bool = (py == 6 or py == 22)
				if gx and gy:
					col = base.darkened(0.42)
				elif gx or gy:
					col = base.darkened(0.24)
				elif fine_x or fine_y:
					col = accent
			elif stripe_mode == 3:
				# Subtle baju koko embroidered vertical placket near center
				if absf(float(x) - 64.0) < 4.5 and (y % 12 < 8):
					col = accent.lerp(base, 0.3)

			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3

	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	var a_tex := ImageTexture.create_from_image(a_img)
	var n_tex := _make_normal_from_height(hbuf, s, s, 1.4)
	return {"albedo": a_tex, "normal": n_tex}


static func _gen_skin_tex(base: Color, seed_v: int) -> Dictionary:
	var s: int = 64
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var hbuf := PackedFloat32Array()
	hbuf.resize(s * s)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var n: float = (_hash2i(x, y, seed_v) - 0.5) * 0.045
			var warm_wave: float = sin(float(y) * 0.14 + float(x) * 0.08) * 0.025
			hbuf[y * s + x] = 0.5 + n * 2.5
			var col := Color(
				clampf(base.r + n + warm_wave * 0.7, 0.0, 1.0),
				clampf(base.g + n * 0.8 + warm_wave * 0.3, 0.0, 1.0),
				clampf(base.b + n * 0.7 - warm_wave * 0.2, 0.0, 1.0)
			)
			alb[idx] = int(col.r * 255.0)
			alb[idx + 1] = int(col.g * 255.0)
			alb[idx + 2] = int(col.b * 255.0)
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": _make_normal_from_height(hbuf, s, s, 0.55),
	}


static func _gen_hair_tex() -> Dictionary:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var hbuf := PackedFloat32Array()
	hbuf.resize(s * s)
	var base := Color("#1c1512")
	var hi := Color("#3a2d27")
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var strand: float = sin(float(x) * 1.15 + sin(float(y) * 0.09) * 1.6) * 0.5 + 0.5
			var fine: float = _hash2i(x / 2, y / 12, 91) * 0.4
			var v: float = clampf(strand * 0.65 + fine * 0.35, 0.0, 1.0)
			hbuf[y * s + x] = v
			var col: Color = base.lerp(hi, v * 0.62)
			alb[idx] = int(col.r * 255.0)
			alb[idx + 1] = int(col.g * 255.0)
			alb[idx + 2] = int(col.b * 255.0)
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": _make_normal_from_height(hbuf, s, s, 1.9),
	}


static func _gen_canvas_bag_tex(base: Color, trim: Color) -> Dictionary:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var hbuf := PackedFloat32Array()
	hbuf.resize(s * s)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var weave: float = (sin(float(x) * 1.8) + cos(float(y) * 1.8)) * 0.14
			var n: float = (_hash2i(x, y, 47) - 0.5) * 0.08
			var stitch: bool = (x == 10 or x == 117 or y == 10 or y == 117) and (((x + y) / 4) % 2 == 0)
			var zipper: bool = (y >= 60 and y <= 65 and x > 14 and x < 114)
			var col: Color = base.lerp(trim, clampf(0.18 + weave + n, 0.0, 0.65))
			var hv: float = 0.5 + weave * 0.8 + n
			if stitch:
				col = Color("#fff3cf")
				hv = 0.9
			elif zipper:
				col = Color("#4a3a22") if ((x / 3) % 2 == 0) else Color("#c9b06b")
				hv = 0.25 if ((x / 3) % 2 == 0) else 0.85
			hbuf[y * s + x] = clampf(hv, 0.0, 1.0)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": _make_normal_from_height(hbuf, s, s, 1.8),
	}


static func _gen_leather_tex(base: Color, seed_v: int) -> Dictionary:
	var s: int = 64
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var hbuf := PackedFloat32Array()
	hbuf.resize(s * s)
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var pebble: float = sin(float(x) * 0.85 + _hash2i(x / 3, y / 3, seed_v) * 2.5) * cos(float(y) * 0.85)
			var n: float = (_hash2i(x, y, seed_v + 5) - 0.5) * 0.1
			var hv: float = clampf(0.5 + pebble * 0.28 + n, 0.0, 1.0)
			hbuf[y * s + x] = hv
			var col: Color = base.lightened((hv - 0.5) * 0.16)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": _make_normal_from_height(hbuf, s, s, 1.7),
	}


static func _gen_feather_tex(c1: Color, c2: Color, tip: Color, seed_v: int) -> Dictionary:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var hbuf := PackedFloat32Array()
	hbuf.resize(s * s)
	var idx: int = 0
	for y in range(s):
		var row: int = y / 16
		var fy: float = float(y % 16) / 16.0
		var shift: int = 8 if (row % 2 == 1) else 0
		for x in range(s):
			var fx: float = float((x + shift) % 16) / 16.0 - 0.5
			var arch: float = 1.0 - (fx * fx * 4.0)
			var plume: float = clampf(arch - (1.0 - fy) * 0.45, 0.0, 1.0)
			var rachis: float = 1.0 - smoothstep(0.0, 0.12, absf(fx))
			var tint_v: float = _hash2i((x + shift) / 16, row, seed_v)
			var col: Color = c1.lerp(c2, tint_v)
			if fy > 0.72 and arch > 0.25:
				col = col.lerp(tip, (fy - 0.72) * 2.5)
			col = col.lightened(rachis * 0.14)
			col = col.darkened((1.0 - plume) * 0.28)
			var barb: float = sin(float(x) * 2.2) * 0.05
			hbuf[y * s + x] = clampf(0.25 + plume * 0.58 + rachis * 0.17 + barb, 0.0, 1.0)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": _make_normal_from_height(hbuf, s, s, 2.2),
	}


static func _gen_cat_tabby_tex() -> Dictionary:
	var s: int = 128
	var alb := PackedByteArray()
	alb.resize(s * s * 3)
	var hbuf := PackedFloat32Array()
	hbuf.resize(s * s)
	var orange := Color("#e88a35")
	var stripe := Color("#9e4812")
	var cream := Color("#fae8c8")
	var idx: int = 0
	for y in range(s):
		for x in range(s):
			var u: float = float(x) / float(s)
			var v: float = float(y) / float(s)
			var wave: float = sin(u * TAU * 5.0 + sin(v * TAU * 2.0) * 1.4)
			var stripe_mask: float = smoothstep(0.32, 0.72, wave)
			var fur: float = sin(float(y) * 1.9 + _hash2i(x / 2, y / 6, 77) * 3.1) * 0.5 + 0.5
			var n: float = (_hash2i(x, y, 78) - 0.5) * 0.08
			var col: Color = orange.lerp(stripe, stripe_mask * 0.82)
			# Soft creamy belly gradient near edges
			var cream_m: float = smoothstep(0.75, 0.98, absf(v * 2.0 - 1.0))
			col = col.lerp(cream, cream_m * 0.65)
			col = col.lightened((fur - 0.5) * 0.14 + n)
			hbuf[y * s + x] = clampf(0.4 + fur * 0.42 + n, 0.0, 1.0)
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
	var a_img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": _make_normal_from_height(hbuf, s, s, 2.0),
	}


static func _gen_soccer_ball_mat() -> StandardMaterial3D:
	var w: int = 256
	var h: int = 128
	var alb := PackedByteArray()
	alb.resize(w * h * 3)
	var rgh := PackedByteArray()
	rgh.resize(w * h)
	var hbuf := PackedFloat32Array()
	hbuf.resize(w * h)

	# 12 dodecahedron vertices (pentagon black panel centers on unit sphere)
	var centers: Array[Vector3] = []
	var phi: float = (1.0 + sqrt(5.0)) * 0.5
	var raw_pts: Array[Vector3] = [
		Vector3(0, 1, phi), Vector3(0, -1, phi), Vector3(0, 1, -phi), Vector3(0, -1, -phi),
		Vector3(1, phi, 0), Vector3(-1, phi, 0), Vector3(1, -phi, 0), Vector3(-1, -phi, 0),
		Vector3(phi, 0, 1), Vector3(-phi, 0, 1), Vector3(phi, 0, -1), Vector3(-phi, 0, -1),
	]
	for p in raw_pts:
		centers.append(p.normalized())

	# 20 icosahedron/hex centers (white panels)
	var white_centers: Array[Vector3] = []
	for i in range(centers.size()):
		for j in range(i + 1, centers.size()):
			if centers[i].dot(centers[j]) > 0.4:
				for k in range(j + 1, centers.size()):
					if centers[i].dot(centers[k]) > 0.4 and centers[j].dot(centers[k]) > 0.4:
						white_centers.append((centers[i] + centers[j] + centers[k]).normalized())

	var idx: int = 0
	var p_idx: int = 0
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

			var seam_dist: float = best_d2 - best_d1
			var seam: float = 1.0 - smoothstep(0.0, 0.036, seam_dist)
			var pebble: float = (_hash2i(x, y, 313) - 0.5) * 0.08 + sin(float(x) * 1.4) * cos(float(y) * 1.4) * 0.025
			var base_col: Color = Color("#181a1f") if is_black else Color("#f2f0e9")
			if not is_black:
				base_col = base_col.darkened(maxf(0.0, pebble * 0.6))
			else:
				base_col = base_col.lightened(maxf(0.0, pebble * 0.5))
			# Dark recessed stitching groove
			var col: Color = base_col.lerp(Color("#47443e"), seam * 0.85)
			hbuf[p_idx] = clampf(0.75 - seam * 0.65 + pebble * 0.4, 0.0, 1.0)
			rgh[p_idx] = int(clampf((0.36 + seam * 0.52) * 255.0, 0.0, 255.0))
			alb[idx] = int(clampf(col.r * 255.0, 0.0, 255.0))
			alb[idx + 1] = int(clampf(col.g * 255.0, 0.0, 255.0))
			alb[idx + 2] = int(clampf(col.b * 255.0, 0.0, 255.0))
			idx += 3
			p_idx += 1

	var a_img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, alb)
	a_img.generate_mipmaps()
	var r_img := Image.create_from_data(w, h, false, Image.FORMAT_L8, rgh)
	r_img.generate_mipmaps()
	var n_tex := _make_normal_from_height(hbuf, w, h, 2.8)
	return _make_pbr_mat(
		ImageTexture.create_from_image(a_img),
		n_tex,
		0.85,
		1.0,
		Vector3.ONE,
		0.0,
		ImageTexture.create_from_image(r_img)
	)


static func _build_actor_materials() -> Dictionary:
	var m: Dictionary = {}

	# Skin tones
	var s_light: Dictionary = _gen_skin_tex(Color("#eab890"), 11)
	var s_med: Dictionary = _gen_skin_tex(Color("#e2ac80"), 12)
	var s_tan: Dictionary = _gen_skin_tex(Color("#d49b72"), 13)
	m["skin_light"] = _make_pbr_mat(s_light["albedo"], s_light["normal"], 0.66, 0.35)
	m["skin_medium"] = _make_pbr_mat(s_med["albedo"], s_med["normal"], 0.68, 0.35)
	m["skin_tan"] = _make_pbr_mat(s_tan["albedo"], s_tan["normal"], 0.70, 0.35)

	# Woven fabrics (boosted Bocil red shirt for crisp pop over sandy courtyard)
	var t_red: Dictionary = _gen_weave_pair(Color("#e63529"), Color("#b32018"), 21, 4)
	var t_blue: Dictionary = _gen_weave_pair(Color("#2a6ec4"), Color("#1b4a8c"), 22, 4)
	var t_green: Dictionary = _gen_weave_pair(Color("#389648"), Color("#256931"), 23, 4)
	var t_koko: Dictionary = _gen_weave_pair(Color("#f4f0e6"), Color("#d1c29b"), 24, 4, 3)
	var t_collar: Dictionary = _gen_weave_pair(Color("#f7f4ec"), Color("#ded8cc"), 25, 3)
	var t_denim: Dictionary = _gen_weave_pair(Color("#2557a6"), Color("#183c78"), 26, 4, 1)
	var t_twill: Dictionary = _gen_weave_pair(Color("#2c384a"), Color("#1e2736"), 27, 4, 1)
	var t_khaki: Dictionary = _gen_weave_pair(Color("#8c7758"), Color("#6b5a40"), 28, 4, 1)
	var t_sarung: Dictionary = _gen_weave_pair(Color("#236b48"), Color("#d6b24c"), 29, 4, 2)
	var t_cap: Dictionary = _gen_weave_pair(Color("#c94232"), Color("#8f2c20"), 30, 4)
	var t_peci: Dictionary = _gen_weave_pair(Color("#19191e"), Color("#302d28"), 31, 3)

	m["shirt_red"] = _make_pbr_mat(t_red["albedo"], t_red["normal"], 0.78, 0.55, Vector3(2, 2, 1))
	m["shirt_blue"] = _make_pbr_mat(t_blue["albedo"], t_blue["normal"], 0.78, 0.55, Vector3(2, 2, 1))
	m["shirt_green"] = _make_pbr_mat(t_green["albedo"], t_green["normal"], 0.80, 0.55, Vector3(2, 2, 1))
	m["koko_white"] = _make_pbr_mat(t_koko["albedo"], t_koko["normal"], 0.76, 0.50, Vector3(1, 1, 1))
	m["collar"] = _make_pbr_mat(t_collar["albedo"], t_collar["normal"], 0.80, 0.40)
	m["shorts_denim"] = _make_pbr_mat(t_denim["albedo"], t_denim["normal"], 0.84, 0.65, Vector3(2, 2, 1))
	m["shorts_twill"] = _make_pbr_mat(t_twill["albedo"], t_twill["normal"], 0.82, 0.55, Vector3(2, 2, 1))
	m["shorts_khaki"] = _make_pbr_mat(t_khaki["albedo"], t_khaki["normal"], 0.82, 0.55, Vector3(2, 2, 1))
	m["sarung_plaid"] = _make_pbr_mat(t_sarung["albedo"], t_sarung["normal"], 0.82, 0.55, Vector3(2, 1.5, 1))
	m["cap_red"] = _make_pbr_mat(t_cap["albedo"], t_cap["normal"], 0.80, 0.55)
	m["peci"] = _make_pbr_mat(t_peci["albedo"], t_peci["normal"], 0.90, 0.45)

	# Hair, backpack (bright golden-yellow for instant figure-ground readability), shoes
	var hr: Dictionary = _gen_hair_tex()
	var bg: Dictionary = _gen_canvas_bag_tex(Color("#ffca28"), Color("#d49611"))
	var bg_d: Dictionary = _gen_canvas_bag_tex(Color("#dca116"), Color("#a67308"))
	var sh_l: Dictionary = _gen_leather_tex(Color("#38261d"), 41)
	var sh_sole: Dictionary = _gen_leather_tex(Color("#ece8dc"), 42)
	m["hair"] = _make_pbr_mat(hr["albedo"], hr["normal"], 0.58, 0.72)
	m["bag"] = _make_pbr_mat(bg["albedo"], bg["normal"], 0.76, 0.70)
	m["bag_dark"] = _make_pbr_mat(bg_d["albedo"], bg_d["normal"], 0.80, 0.65)
	m["shoe"] = _make_pbr_mat(sh_l["albedo"], sh_l["normal"], 0.62, 0.60)
	m["sole"] = _make_pbr_mat(sh_sole["albedo"], sh_sole["normal"], 0.76, 0.45)
	m["sock"] = m["collar"]

	# Face accents
	m["eye"] = _make_mat(Color("#14100f"), 0.16)
	m["sparkle"] = _make_mat(Color.WHITE, 0.1, Color.WHITE, 1.0)
	m["blush"] = _make_mat(Color("#e07c74"), 0.85)
	m["gold_trim"] = _make_mat(Color("#e0b84c"), 0.42)
	m["beard"] = _make_pbr_mat(hr["albedo"], hr["normal"], 0.78, 0.85)

	# Animals: chickens, tabby cat & goats (kambing)
	var f_br: Dictionary = _gen_feather_tex(Color("#a85226"), Color("#7d3816"), Color("#d69158"), 51)
	var f_wh: Dictionary = _gen_feather_tex(Color("#ece3d2"), Color("#cfc1a8"), Color("#a89173"), 52)
	var f_dk: Dictionary = _gen_feather_tex(Color("#543622"), Color("#362013"), Color("#b86b35"), 53)
	var cat_t: Dictionary = _gen_cat_tabby_tex()
	var comb_t: Dictionary = _gen_leather_tex(Color("#d93228"), 61)
	var beak_t: Dictionary = _gen_leather_tex(Color("#e8ad28"), 62)
	var g_wh: Dictionary = _gen_leather_tex(Color("#f4efe4"), 71)
	var g_cr: Dictionary = _gen_leather_tex(Color("#d9c7a8"), 72)
	var g_br: Dictionary = _gen_leather_tex(Color("#7a5133"), 73)
	var g_horn: Dictionary = _gen_leather_tex(Color("#b8a88d"), 74)
	var g_hoof: Dictionary = _gen_leather_tex(Color("#2f2620"), 75)

	m["feather_brown"] = _make_pbr_mat(f_br["albedo"], f_br["normal"], 0.86, 0.82, Vector3(2, 2, 1))
	m["feather_white"] = _make_pbr_mat(f_wh["albedo"], f_wh["normal"], 0.86, 0.80, Vector3(2, 2, 1))
	m["feather_dark"] = _make_pbr_mat(f_dk["albedo"], f_dk["normal"], 0.86, 0.82, Vector3(2, 2, 1))
	m["cat_tabby"] = _make_pbr_mat(cat_t["albedo"], cat_t["normal"], 0.88, 0.78)
	m["cat_cream"] = _make_mat(Color("#fae8c8"), 0.88)
	m["cat_pink"] = _make_mat(Color("#e3a39b"), 0.85)
	m["comb"] = _make_pbr_mat(comb_t["albedo"], comb_t["normal"], 0.62, 0.65)
	m["beak"] = _make_pbr_mat(beak_t["albedo"], beak_t["normal"], 0.55, 0.45)
	m["goat_white"] = _make_pbr_mat(g_wh["albedo"], g_wh["normal"], 0.90, 0.85, Vector3(2, 2, 1))
	m["goat_cream_patch"] = _make_pbr_mat(g_cr["albedo"], g_cr["normal"], 0.90, 0.85, Vector3(2, 2, 1))
	m["goat_brown"] = _make_pbr_mat(g_br["albedo"], g_br["normal"], 0.90, 0.85, Vector3(2, 2, 1))
	m["goat_horn"] = _make_pbr_mat(g_horn["albedo"], g_horn["normal"], 0.62, 0.70)
	m["goat_hoof"] = _make_pbr_mat(g_hoof["albedo"], g_hoof["normal"], 0.58, 0.50)

	# Soccer ball
	m["soccer_ball"] = _gen_soccer_ball_mat()

	return m


static func _make_mat(color: Color, rough: float = 0.78, emission: Color = Color.BLACK, emission_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emission_e > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_e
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
			var a: float = clampf((1.0 - smoothstep(0.15, 0.98, d)) * 0.44, 0.0, 0.44)
			img.set_pixel(x, y, Color(0.05, 0.04, 0.02, a))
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

	# Smooth articulated legs with rounded sneakers + rubber soles
	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.115, 0.44, 0.0)
	body_pivot.add_child(leg_l)
	_add_capsule(leg_l, 0.082, 0.22, Vector3(0.0, -0.07, 0.0), shorts_mat)
	_add_capsule(leg_l, 0.056, 0.24, Vector3(0.0, -0.22, 0.0), skin_mat)
	_add_cyl(leg_l, 0.058, 0.056, 0.08, Vector3(0.0, -0.33, 0.0), sock_mat)
	_add_capsule(leg_l, 0.058, 0.19, Vector3(0.0, -0.39, -0.032), shoe_mat, Vector3(1.05, 0.78, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(leg_l, Vector3(0.115, 0.028, 0.20), Vector3(0.0, -0.43, -0.032), sole_mat)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.115, 0.44, 0.0)
	body_pivot.add_child(leg_r)
	_add_capsule(leg_r, 0.082, 0.22, Vector3(0.0, -0.07, 0.0), shorts_mat)
	_add_capsule(leg_r, 0.056, 0.24, Vector3(0.0, -0.22, 0.0), skin_mat)
	_add_cyl(leg_r, 0.058, 0.056, 0.08, Vector3(0.0, -0.33, 0.0), sock_mat)
	_add_capsule(leg_r, 0.058, 0.19, Vector3(0.0, -0.39, -0.032), shoe_mat, Vector3(1.05, 0.78, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(leg_r, Vector3(0.115, 0.028, 0.20), Vector3(0.0, -0.43, -0.032), sole_mat)

	# Shorts hip rounded block
	_add_capsule(body_pivot, 0.16, 0.40, Vector3(0.0, 0.47, 0.0), shorts_mat, Vector3(1.0, 1.0, 0.85), Vector3(0.0, 0.0, PI * 0.5))

	# Smooth woven red t-shirt torso + rounded collar + subtle emblem pocket
	_add_capsule(body_pivot, 0.185, 0.48, Vector3(0.0, 0.72, 0.0), shirt_mat, Vector3(1.16, 1.0, 0.84))
	_add_cyl(body_pivot, 0.115, 0.145, 0.065, Vector3(0.0, 0.93, 0.0), collar_mat)
	_add_box(body_pivot, Vector3(0.08, 0.075, 0.02), Vector3(0.10, 0.77, -0.155), collar_mat)
	_add_box(body_pivot, Vector3(0.08, 0.018, 0.022), Vector3(0.10, 0.795, -0.158), mats["gold_trim"])

	# Rounded arms with short sleeves & hands
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.265, 0.86, 0.0)
	body_pivot.add_child(arm_l)
	_add_sphere(arm_l, 0.082, Vector3(0.0, -0.02, 0.0), shirt_mat, Vector3(0.95, 1.15, 0.95))
	_add_capsule(arm_l, 0.048, 0.24, Vector3(0.0, -0.19, 0.0), skin_mat)
	_add_sphere(arm_l, 0.056, Vector3(0.0, -0.32, 0.0), skin_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.265, 0.86, 0.0)
	body_pivot.add_child(arm_r)
	_add_sphere(arm_r, 0.082, Vector3(0.0, -0.02, 0.0), shirt_mat, Vector3(0.95, 1.15, 0.95))
	_add_capsule(arm_r, 0.048, 0.24, Vector3(0.0, -0.19, 0.0), skin_mat)
	_add_sphere(arm_r, 0.056, Vector3(0.0, -0.32, 0.0), skin_mat)

	# Rounded yellow canvas school backpack (+Z) with zipper pocket, handle & straps
	var bag := Node3D.new()
	bag.position = Vector3(0.0, 0.75, 0.16)
	body_pivot.add_child(bag)
	_add_capsule(bag, 0.12, 0.36, Vector3(0.0, -0.01, 0.05), bag_mat, Vector3(1.38, 1.0, 0.78))
	_add_box(bag, Vector3(0.24, 0.145, 0.07), Vector3(0.0, -0.095, 0.135), bag_dark_mat)
	_add_box(bag, Vector3(0.30, 0.07, 0.14), Vector3(0.0, 0.13, 0.05), bag_dark_mat)
	_add_box(bag, Vector3(0.11, 0.055, 0.03), Vector3(0.0, 0.21, 0.03), bag_dark_mat)
	# Shoulder straps curving over chest
	_add_box(body_pivot, Vector3(0.055, 0.35, 0.035), Vector3(-0.125, 0.75, -0.145), bag_dark_mat, Vector3(0.10, 0.0, 0.0))
	_add_box(body_pivot, Vector3(0.055, 0.35, 0.035), Vector3(0.125, 0.75, -0.145), bag_dark_mat, Vector3(0.10, 0.0, 0.0))

	# Smooth chibi head (facing -Z) with sculpted nose, eyebrows & layered hair tufts
	var head := Node3D.new()
	head.position = Vector3(0.0, 1.18, 0.0)
	body_pivot.add_child(head)
	_add_sphere(head, 0.26, Vector3.ZERO, skin_mat, Vector3(1.04, 0.98, 1.0), 20, 14)
	_add_sphere(head, 0.055, Vector3(-0.26, -0.01, 0.01), skin_mat)
	_add_sphere(head, 0.055, Vector3(0.26, -0.01, 0.01), skin_mat)
	_add_sphere(head, 0.032, Vector3(0.0, -0.042, -0.258), skin_mat, Vector3(0.9, 0.75, 0.85))
	# Hair dome + layered rounded bangs (poni)
	_add_sphere(head, 0.270, Vector3(0.0, 0.058, 0.032), hair_mat, Vector3(1.06, 0.94, 1.03), 20, 14)
	_add_sphere(head, 0.115, Vector3(-0.12, 0.125, -0.20), hair_mat, Vector3(1.1, 0.72, 0.75))
	_add_sphere(head, 0.120, Vector3(0.0, 0.135, -0.215), hair_mat, Vector3(1.05, 0.75, 0.72))
	_add_sphere(head, 0.115, Vector3(0.125, 0.125, -0.195), hair_mat, Vector3(1.1, 0.72, 0.75))
	_add_sphere(head, 0.075, Vector3(-0.215, 0.06, -0.12), hair_mat, Vector3(0.65, 1.15, 0.9))
	_add_sphere(head, 0.075, Vector3(0.215, 0.06, -0.12), hair_mat, Vector3(0.65, 1.15, 0.9))
	# Expressive eyes, dual sparkles, brows, cheeks & smile
	_add_sphere(head, 0.039, Vector3(-0.095, -0.015, -0.236), eye_mat, Vector3(0.9, 1.15, 0.6))
	_add_sphere(head, 0.039, Vector3(0.095, -0.015, -0.236), eye_mat, Vector3(0.9, 1.15, 0.6))
	_add_sphere(head, 0.014, Vector3(-0.082, 0.004, -0.264), sparkle_mat)
	_add_sphere(head, 0.014, Vector3(0.108, 0.004, -0.264), sparkle_mat)
	_add_box(head, Vector3(0.068, 0.015, 0.016), Vector3(-0.095, 0.048, -0.238), hair_mat, Vector3(0.0, 0.0, 0.10))
	_add_box(head, Vector3(0.068, 0.015, 0.016), Vector3(0.095, 0.048, -0.238), hair_mat, Vector3(0.0, 0.0, -0.10))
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
		# Plaid Indonesian sarung skirt with smooth taper
		_add_cyl(body_pivot, 0.195, 0.245, 0.50, Vector3(0.0, 0.28, 0.0), bottom_mat)
		_add_capsule(body_pivot, 0.048, 0.16, Vector3(-0.10, 0.04, -0.02), shoe_mat, Vector3(1.05, 0.65, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
		_add_capsule(body_pivot, 0.048, 0.16, Vector3(0.10, 0.04, -0.02), shoe_mat, Vector3(1.05, 0.65, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
		# Smooth white baju koko with collar rim
		_add_capsule(body_pivot, 0.195, 0.54, Vector3(0.0, 0.72, 0.0), shirt_mat, Vector3(1.12, 1.0, 0.85))
		_add_cyl(body_pivot, 0.115, 0.135, 0.06, Vector3(0.0, 0.94, 0.0), shirt_mat)
	else:
		_add_capsule(body_pivot, 0.058, 0.36, Vector3(-0.11, 0.22, 0.0), skin_mat)
		_add_capsule(body_pivot, 0.058, 0.36, Vector3(0.11, 0.22, 0.0), skin_mat)
		_add_capsule(body_pivot, 0.056, 0.18, Vector3(-0.11, 0.05, -0.03), shoe_mat, Vector3(1.05, 0.76, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
		_add_box(body_pivot, Vector3(0.11, 0.024, 0.19), Vector3(-0.11, 0.015, -0.03), sole_mat)
		_add_capsule(body_pivot, 0.056, 0.18, Vector3(0.11, 0.05, -0.03), shoe_mat, Vector3(1.05, 0.76, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
		_add_box(body_pivot, Vector3(0.11, 0.024, 0.19), Vector3(0.11, 0.015, -0.03), sole_mat)
		_add_capsule(body_pivot, 0.155, 0.39, Vector3(0.0, 0.46, 0.0), bottom_mat, Vector3(1.0, 1.0, 0.86), Vector3(0.0, 0.0, PI * 0.5))
		_add_capsule(body_pivot, 0.18, 0.46, Vector3(0.0, 0.72, 0.0), shirt_mat, Vector3(1.14, 1.0, 0.84))
		_add_cyl(body_pivot, 0.105, 0.135, 0.055, Vector3(0.0, 0.92, 0.0), mats["collar"])

	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.26, 0.86, 0.0)
	body_pivot.add_child(arm_l)
	if is_ustadz:
		_add_capsule(arm_l, 0.062, 0.30, Vector3(0.0, -0.14, 0.0), shirt_mat)
	else:
		_add_sphere(arm_l, 0.078, Vector3(0.0, -0.02, 0.0), shirt_mat)
		_add_capsule(arm_l, 0.048, 0.22, Vector3(0.0, -0.18, 0.0), skin_mat)
	_add_sphere(arm_l, 0.052, Vector3(0.0, -0.30, 0.0), skin_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.26, 0.86, 0.0)
	body_pivot.add_child(arm_r)
	if is_ustadz:
		_add_capsule(arm_r, 0.062, 0.30, Vector3(0.0, -0.14, 0.0), shirt_mat)
	else:
		_add_sphere(arm_r, 0.078, Vector3(0.0, -0.02, 0.0), shirt_mat)
		_add_capsule(arm_r, 0.048, 0.22, Vector3(0.0, -0.18, 0.0), skin_mat)
	_add_sphere(arm_r, 0.052, Vector3(0.0, -0.30, 0.0), skin_mat)

	var head := Node3D.new()
	head.position = Vector3(0.0, 1.16, 0.0)
	body_pivot.add_child(head)
	_add_sphere(head, 0.24, Vector3.ZERO, skin_mat, Vector3(1.02, 0.98, 1.0), 18, 12)
	_add_sphere(head, 0.048, Vector3(-0.24, -0.01, 0.01), skin_mat)
	_add_sphere(head, 0.048, Vector3(0.24, -0.01, 0.01), skin_mat)
	_add_sphere(head, 0.028, Vector3(0.0, -0.036, -0.236), skin_mat)
	_add_sphere(head, 0.034, Vector3(-0.088, -0.01, -0.22), eye_mat)
	_add_sphere(head, 0.034, Vector3(0.088, -0.01, -0.22), eye_mat)
	_add_sphere(head, 0.011, Vector3(-0.078, 0.004, -0.245), sparkle_mat)
	_add_sphere(head, 0.011, Vector3(0.098, 0.004, -0.245), sparkle_mat)
	_add_box(head, Vector3(0.068, 0.015, 0.015), Vector3(0.0, -0.088, -0.23), eye_mat)

	if is_ustadz:
		_add_cyl(head, 0.195, 0.218, 0.155, Vector3(0.0, 0.205, 0.0), mats["peci"])
		_add_sphere(head, 0.095, Vector3(0.0, -0.145, -0.14), mats["beard"], Vector3(1.22, 0.72, 0.68))
	elif has_cap:
		_add_sphere(head, 0.248, Vector3(0.0, 0.058, 0.02), hair_mat, Vector3(1.04, 0.9, 1.02))
		_add_sphere(head, 0.248, Vector3(0.0, 0.14, 0.0), mats["cap_red"], Vector3(1.02, 0.62, 1.02))
		_add_box(head, Vector3(0.28, 0.028, 0.21), Vector3(0.0, 0.135, -0.21), mats["cap_red"])
	else:
		_add_sphere(head, 0.252, Vector3(0.0, 0.058, 0.02), hair_mat, Vector3(1.05, 0.92, 1.02))
		_add_sphere(head, 0.11, Vector3(-0.10, 0.14, -0.18), hair_mat, Vector3(1.05, 0.72, 0.72))
		_add_sphere(head, 0.11, Vector3(0.10, 0.14, -0.18), hair_mat, Vector3(1.05, 0.72, 0.72))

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
	# Sculpted curled tabby torso
	_add_capsule(body, 0.165, 0.50, Vector3(0.0, 0.145, 0.0), tabby_mat, Vector3(1.0, 1.0, 0.95), Vector3(0.0, 0.15, PI * 0.5))
	# Tucked cream paws
	_add_sphere(body, 0.068, Vector3(0.24, 0.068, 0.18), cream_mat, Vector3(1.1, 0.72, 1.0))
	_add_sphere(body, 0.062, Vector3(0.12, 0.065, 0.21), cream_mat, Vector3(1.1, 0.72, 1.0))
	# Head curled peacefully
	_add_sphere(body, 0.152, Vector3(0.24, 0.165, 0.09), tabby_mat, Vector3(1.05, 0.92, 0.98))
	_add_sphere(body, 0.068, Vector3(0.32, 0.115, 0.155), cream_mat, Vector3(1.1, 0.68, 0.85))
	_add_sphere(body, 0.022, Vector3(0.375, 0.128, 0.155), pink_mat)
	# Outer & inner pointy ears
	_add_cyl(body, 0.006, 0.048, 0.095, Vector3(0.22, 0.295, 0.005), tabby_mat)
	_add_cyl(body, 0.006, 0.048, 0.095, Vector3(0.22, 0.295, 0.185), tabby_mat)
	_add_cyl(body, 0.004, 0.028, 0.060, Vector3(0.24, 0.29, 0.01), pink_mat)
	_add_cyl(body, 0.004, 0.028, 0.060, Vector3(0.24, 0.29, 0.18), pink_mat)
	# Closed sleeping eye lines
	_add_box(body, Vector3(0.016, 0.012, 0.052), Vector3(0.365, 0.182, 0.055), dark_mat)
	_add_box(body, Vector3(0.016, 0.012, 0.052), Vector3(0.365, 0.182, 0.145), dark_mat)

	var tail := Node3D.new()
	tail.position = Vector3(-0.24, 0.075, -0.04)
	root.add_child(tail)
	_add_capsule(tail, 0.042, 0.30, Vector3(-0.08, 0.0, 0.12), tabby_mat, Vector3.ONE, Vector3(PI * 0.5, 0.6, 0.0))
	_add_sphere(tail, 0.044, Vector3(-0.18, 0.0, 0.22), cream_mat)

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

	_add_shadow_plane(root, shadow_mat, 0.54)

	var comb_mat: Material = mats["comb"]
	var beak_mat: Material = mats["beak"]
	var eye_mat: Material = mats["eye"]

	# Thin yellow legs
	_add_cyl(root, 0.014, 0.011, 0.19, Vector3(-0.055, 0.095, 0.0), beak_mat)
	_add_cyl(root, 0.014, 0.011, 0.19, Vector3(0.055, 0.095, 0.0), beak_mat)
	# Feathered plump oval body
	_add_sphere(root, 0.165, Vector3(0.0, 0.27, 0.02), feather_mat, Vector3(0.88, 0.85, 1.22), 16, 12)
	# Layered fan tail feathers (+Z back)
	_add_sphere(root, 0.075, Vector3(0.0, 0.37, 0.20), feather_mat, Vector3(0.5, 1.35, 0.9))
	_add_sphere(root, 0.06, Vector3(-0.045, 0.35, 0.21), feather_mat, Vector3(0.45, 1.15, 0.85))
	_add_sphere(root, 0.06, Vector3(0.045, 0.35, 0.21), feather_mat, Vector3(0.45, 1.15, 0.85))

	# Articulated side wings
	var wing_l := Node3D.new()
	wing_l.position = Vector3(-0.13, 0.30, 0.0)
	root.add_child(wing_l)
	_add_sphere(wing_l, 0.085, Vector3(-0.025, -0.025, 0.03), feather_mat, Vector3(0.45, 0.88, 1.32))

	var wing_r := Node3D.new()
	wing_r.position = Vector3(0.13, 0.30, 0.0)
	root.add_child(wing_r)
	_add_sphere(wing_r, 0.085, Vector3(0.025, -0.025, 0.03), feather_mat, Vector3(0.45, 0.88, 1.32))

	# Head pivot (-Z forward) with textured comb, wattle & beak
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.34, -0.13)
	root.add_child(head)
	_add_sphere(head, 0.095, Vector3(0.0, 0.09, -0.02), feather_mat)
	_add_cyl(head, 0.005, 0.032, 0.092, Vector3(0.0, 0.08, -0.13), beak_mat).rotation.x = -PI * 0.5
	_add_sphere(head, 0.024, Vector3(0.0, 0.045, -0.09), comb_mat, Vector3(0.65, 1.15, 0.7))
	_add_sphere(head, 0.038, Vector3(0.0, 0.18, -0.02), comb_mat, Vector3(0.48, 0.85, 1.25))
	_add_sphere(head, 0.016, Vector3(-0.068, 0.105, -0.075), eye_mat)
	_add_sphere(head, 0.016, Vector3(0.068, 0.105, -0.075), eye_mat)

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

	# 4 slender legs with dark hooves
	var leg_coords: Array[Vector3] = [
		Vector3(-0.14, 0.22, -0.24),
		Vector3(0.14, 0.22, -0.24),
		Vector3(-0.14, 0.22, 0.24),
		Vector3(0.14, 0.22, 0.24),
	]
	for lc in leg_coords:
		_add_capsule(root, 0.044, 0.36, lc, coat_mat)
		_add_cyl(root, 0.044, 0.048, 0.065, Vector3(lc.x, 0.032, lc.z), hoof_mat)

	# Body pivot for gentle breathing
	var body := Node3D.new()
	body.position = Vector3(0.0, 0.48, 0.0)
	root.add_child(body)
	_add_capsule(body, 0.21, 0.78, Vector3(0.0, 0.0, 0.0), coat_mat, Vector3(0.95, 0.96, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
	# Cute coat patch over saddle/back
	_add_sphere(body, 0.215, Vector3(0.02, 0.04, 0.04), patch_mat, Vector3(0.96, 0.86, 1.15))

	# Small upward-curling tail (+Z back)
	var tail := Node3D.new()
	tail.position = Vector3(0.0, 0.14, 0.39)
	body.add_child(tail)
	_add_capsule(tail, 0.032, 0.16, Vector3(0.0, 0.05, 0.05), patch_mat, Vector3.ONE, Vector3(-0.65, 0.0, 0.0))

	# Articulated neck & head pivot (-Z forward)
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.10, -0.34)
	body.add_child(head)
	# Neck
	_add_capsule(head, 0.105, 0.32, Vector3(0.0, 0.14, -0.06), coat_mat, Vector3.ONE, Vector3(0.45, 0.0, 0.0))
	# Cranium & muzzle
	_add_sphere(head, 0.145, Vector3(0.0, 0.26, -0.15), coat_mat, Vector3(0.88, 0.92, 1.18))
	_add_capsule(head, 0.075, 0.18, Vector3(0.0, 0.21, -0.26), patch_mat, Vector3(0.92, 0.82, 1.0), Vector3(PI * 0.48, 0.0, 0.0))
	_add_sphere(head, 0.032, Vector3(0.0, 0.20, -0.34), nose_mat, Vector3(1.1, 0.72, 0.75))
	# Cute chin beard tuft
	_add_cyl(head, 0.036, 0.008, 0.11, Vector3(0.0, 0.11, -0.27), patch_mat)
	# Eyes
	_add_sphere(head, 0.022, Vector3(-0.095, 0.285, -0.20), eye_mat)
	_add_sphere(head, 0.022, Vector3(0.095, 0.285, -0.20), eye_mat)
	# Little curved horns
	var hl: MeshInstance3D = _add_cyl(head, 0.008, 0.026, 0.15, Vector3(-0.055, 0.39, -0.11), horn_mat)
	hl.rotation = Vector3(-0.55, 0.0, 0.18)
	var hr: MeshInstance3D = _add_cyl(head, 0.008, 0.026, 0.15, Vector3(0.055, 0.39, -0.11), horn_mat)
	hr.rotation = Vector3(-0.55, 0.0, -0.18)
	# Floppy ears
	var ear_l := Node3D.new()
	ear_l.position = Vector3(-0.11, 0.30, -0.13)
	head.add_child(ear_l)
	_add_capsule(ear_l, 0.028, 0.15, Vector3(-0.06, -0.02, 0.01), patch_mat, Vector3(1.1, 1.0, 0.5), Vector3(0.15, 0.0, 0.95))

	var ear_r := Node3D.new()
	ear_r.position = Vector3(0.11, 0.30, -0.13)
	head.add_child(ear_r)
	_add_capsule(ear_r, 0.028, 0.15, Vector3(0.06, -0.02, 0.01), patch_mat, Vector3(1.1, 1.0, 0.5), Vector3(0.15, 0.0, -0.95))

	return {
		"node": root,
		"body": body,
		"head": head,
		"ear_l": ear_l,
		"ear_r": ear_r,
		"tail": tail,
		"phase": float(index) * 2.4 + 0.5,
	}


static func _build_soccer_ball(parent: Node3D, shadow_mat: StandardMaterial3D, mat: StandardMaterial3D) -> Dictionary:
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
	mat.albedo_color = Color(1.0, 0.86, 0.34, 0.85)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.25)
	mat.emission_energy_multiplier = 1.6

	var mi := MeshInstance3D.new()
	mi.name = "WalkTargetRing"
	mi.mesh = torus
	mi.material_override = mat
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
