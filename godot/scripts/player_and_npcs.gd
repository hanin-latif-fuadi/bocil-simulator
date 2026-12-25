class_name PlayerAndNPCs
extends RefCounted

## Stylized 3D Bocil character, village NPCs, sleeping warung cat, roaming kampung chickens,
## kickable soccer ball with slope physics, golden night fireflies, and tap-to-walk target ring.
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

	# 1. Main Player (Bocil) at Rumah Keluarga interaction point
	var start_x: float = -22.0
	var start_z: float = -6.5
	var start_y: float = TerrainData.get_walk_height(start_x, start_z)
	var player_data: Dictionary = _build_bocil(root, shadow_mat)
	var player_node: Node3D = player_data["node"]
	player_node.name = "PlayerBocil"
	player_node.position = Vector3(start_x, start_y, start_z)
	var player_parts: Dictionary = player_data["parts"]

	# 2. Village NPCs
	var npcs: Dictionary = {}

	# Budi (kaos biru) at Lapangan Bola — 12:00 to 17:00
	var budi_pos := Vector2(-30.5, 21.8)
	var budi_data: Dictionary = _build_npc(
		root, shadow_mat, "NPC_Budi",
		Color("#2b6fc7"), Color("#2c384a"), Color("#1e1a18"),
		Color("#e5b289"), false, false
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

	# Raka (kaos hijau) at Rental PS — 12:00 to 17:00
	var raka_pos := Vector2(25.2, 4.8)
	var raka_data: Dictionary = _build_npc(
		root, shadow_mat, "NPC_Raka",
		Color("#3a9848"), Color("#806e54"), Color("#231c17"),
		Color("#e0aa80"), true, false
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

	# Ustadz (baju koko putih + peci + sarung) at Mushola Al-Ikhlas — 05:00 to 20:00
	var ustadz_pos := Vector2(-42.5, -22.8)
	var ustadz_data: Dictionary = _build_npc(
		root, shadow_mat, "NPC_Ustadz",
		Color("#f4f1ea"), Color("#236b48"), Color("#19191d"),
		Color("#d6a37c"), false, true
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

	# 3. Sleeping orange cat beside Warung Bu Siti
	var cat_info: Dictionary = _build_sleeping_cat(root, shadow_mat, Vector2(11.9, 5.8))

	# 4. 3 Roaming kampung chickens
	var chicken_homes: Array[Vector2] = [
		Vector2(-15.5, -4.8),
		Vector2(2.6, -1.6),
		Vector2(-4.5, 19.2),
	]
	var chicken_colors: Array[Color] = [
		Color("#b05a2c"),
		Color("#e8dcc8"),
		Color("#6b4428"),
	]
	var chickens: Array = []
	for i in range(chicken_homes.size()):
		var c_data: Dictionary = _build_chicken(root, shadow_mat, chicken_homes[i], chicken_colors[i], i)
		chickens.append(c_data)

	# 5. Kickable black-and-white soccer ball at Lapangan Bola
	var ball_bundle: Dictionary = _build_soccer_ball(root, shadow_mat)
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

	# Ambient animation & physics update callable
	var state_holder := {
		"cat": cat_info,
		"chickens": chickens,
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

	# Initial visibility pass for daytime start (06:00)
	_tick_ambient(state_holder, 0.016, 0.0, 360.0, 0.15)

	return {
		"player": player_node,
		"player_parts": player_parts,
		"npcs": npcs,
		"chickens": chickens,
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
			var bob: float = absf(sin(elapsed * freq)) * 0.075 * clampf(speed_ratio, 0.2, 1.0)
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

	# Softly tilt blob shadow to align with terrain slope (uphill/downhill tanjakan/turunan)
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

	# 2. Sleeping orange cat breathing & tail curl
	var cat: Dictionary = h["cat"]
	var cat_body: Node3D = cat.get("body", null)
	var cat_tail: Node3D = cat.get("tail", null)
	if cat_body:
		var br: float = sin(elapsed * 1.9) * 0.045
		cat_body.scale = Vector3(1.0 + br * 0.4, 1.0 + br, 1.0 + br * 0.4)
	if cat_tail:
		cat_tail.rotation.y = sin(elapsed * 1.35) * 0.22

	# 3. Roaming kampung chickens (ground-following get_walk_height)
	var chickens: Array = h["chickens"]
	for c_var in chickens:
		var c: Dictionary = c_var
		var c_node: Node3D = c["node"]
		var c_head: Node3D = c["head"]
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
				c_node.rotation.z = sin(elapsed * 11.0 + ph) * 0.06
		else:
			c["timer"] = c_timer
			c_node.rotation.z = lerpf(c_node.rotation.z, 0.0, clampf(cdt * 8.0, 0.0, 1.0))
			if c_head:
				var peck_wave: float = maxf(0.0, sin(elapsed * 7.5 + ph))
				c_head.rotation.x = -0.82 * peck_wave
			if c_timer <= 0.0:
				var angle: float = randf() * TAU
				var rad: float = randf_range(1.5, 4.6)
				var next_t: Vector2 = home + Vector2(cos(angle), sin(angle)) * rad
				# Keep chickens out of river
				if TerrainData.river_distance(next_t.x, next_t.y) < 6.5:
					next_t = home
				c["target"] = next_t
				c["state"] = "walk"
				c["timer"] = randf_range(2.2, 5.0)

		var cy: float = TerrainData.get_walk_height(pos.x, pos.y)
		c_node.position = Vector3(pos.x, cy, pos.y)
		c_node.rotation.y = yaw

	# 4. Soccer ball gentle kick proximity + slope rolling physics
	var ball: MeshInstance3D = h["ball"]
	var ball_shadow: MeshInstance3D = h["ball_shadow"]
	var player: Node3D = h["player"]
	if ball != null:
		var vel: Vector3 = ball.get_meta("vel", Vector3.ZERO)
		var bpos: Vector3 = ball.position

		# Subtle bump kick if player walks right into the ball
		if player != null:
			var diff_xz := Vector2(bpos.x - player.position.x, bpos.z - player.position.z)
			var dist_p: float = diff_xz.length()
			if dist_p < 0.78 and dist_p > 0.02 and vel.length() < 3.0:
				var push_dir: Vector2 = diff_xz / dist_p
				vel.x += push_dir.x * 5.2
				vel.z += push_dir.y * 5.2
				vel.y = maxf(vel.y, 1.4)

		# Apply terrain slope gravity when ball is near the ground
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

		# Soft boundary around Lapangan Bola so ball doesn't roll down into river forever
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

		# Spin ball visually along rolling direction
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


static func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, scale_v: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 14
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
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


static func _build_bocil(parent: Node3D, shadow_mat: StandardMaterial3D) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)

	var shadow: MeshInstance3D = _add_shadow_plane(root, shadow_mat, 1.05)

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var skin_mat := _make_mat(Color("#e8b68c"), 0.68)
	var shirt_mat := _make_mat(Color("#d93c30"), 0.72)
	var collar_mat := _make_mat(Color("#f7f4ec"), 0.75)
	var shorts_mat := _make_mat(Color("#2457a8"), 0.76)
	var sock_mat := _make_mat(Color("#f2f0eb"), 0.80)
	var shoe_mat := _make_mat(Color("#36261d"), 0.70)
	var hair_mat := _make_mat(Color("#1f1916"), 0.65)
	var eye_mat := _make_mat(Color("#151110"), 0.25)
	var sparkle_mat := _make_mat(Color.WHITE, 0.2, Color.WHITE, 0.9)
	var blush_mat := _make_mat(Color("#e07c74"), 0.8)
	var bag_mat := _make_mat(Color("#f2c230"), 0.62)
	var bag_dark_mat := _make_mat(Color("#cc9714"), 0.68)

	# Legs
	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.12, 0.44, 0.0)
	body_pivot.add_child(leg_l)
	_add_box(leg_l, Vector3(0.15, 0.16, 0.16), Vector3(0.0, -0.07, 0.0), shorts_mat)
	_add_cyl(leg_l, 0.055, 0.05, 0.18, Vector3(0.0, -0.22, 0.0), skin_mat)
	_add_cyl(leg_l, 0.056, 0.054, 0.08, Vector3(0.0, -0.33, 0.0), sock_mat)
	_add_box(leg_l, Vector3(0.13, 0.08, 0.21), Vector3(0.0, -0.40, -0.035), shoe_mat)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.12, 0.44, 0.0)
	body_pivot.add_child(leg_r)
	_add_box(leg_r, Vector3(0.15, 0.16, 0.16), Vector3(0.0, -0.07, 0.0), shorts_mat)
	_add_cyl(leg_r, 0.055, 0.05, 0.18, Vector3(0.0, -0.22, 0.0), skin_mat)
	_add_cyl(leg_r, 0.056, 0.054, 0.08, Vector3(0.0, -0.33, 0.0), sock_mat)
	_add_box(leg_r, Vector3(0.13, 0.08, 0.21), Vector3(0.0, -0.40, -0.035), shoe_mat)

	# Shorts hip block
	_add_box(body_pivot, Vector3(0.40, 0.18, 0.26), Vector3(0.0, 0.47, 0.0), shorts_mat)

	# Red t-shirt torso + white collar
	_add_box(body_pivot, Vector3(0.42, 0.40, 0.27), Vector3(0.0, 0.72, 0.0), shirt_mat)
	_add_cyl(body_pivot, 0.12, 0.14, 0.06, Vector3(0.0, 0.93, 0.0), collar_mat)

	# Arms
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.26, 0.87, 0.0)
	body_pivot.add_child(arm_l)
	_add_box(arm_l, Vector3(0.13, 0.14, 0.13), Vector3(0.0, -0.05, 0.0), shirt_mat)
	_add_cyl(arm_l, 0.048, 0.042, 0.24, Vector3(0.0, -0.21, 0.0), skin_mat)
	_add_sphere(arm_l, 0.052, Vector3(0.0, -0.34, 0.0), skin_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.26, 0.87, 0.0)
	body_pivot.add_child(arm_r)
	_add_box(arm_r, Vector3(0.13, 0.14, 0.13), Vector3(0.0, -0.05, 0.0), shirt_mat)
	_add_cyl(arm_r, 0.048, 0.042, 0.24, Vector3(0.0, -0.21, 0.0), skin_mat)
	_add_sphere(arm_r, 0.052, Vector3(0.0, -0.34, 0.0), skin_mat)

	# Yellow school backpack on the back (+Z)
	var bag := Node3D.new()
	bag.position = Vector3(0.0, 0.76, 0.16)
	body_pivot.add_child(bag)
	_add_box(bag, Vector3(0.32, 0.34, 0.16), Vector3(0.0, -0.02, 0.05), bag_mat)
	_add_box(bag, Vector3(0.25, 0.14, 0.06), Vector3(0.0, -0.10, 0.14), bag_dark_mat)
	_add_box(bag, Vector3(0.33, 0.08, 0.17), Vector3(0.0, 0.12, 0.05), bag_dark_mat)
	# Shoulder straps
	_add_box(body_pivot, Vector3(0.055, 0.38, 0.04), Vector3(-0.13, 0.74, -0.135), bag_dark_mat)
	_add_box(body_pivot, Vector3(0.055, 0.38, 0.04), Vector3(0.13, 0.74, -0.135), bag_dark_mat)

	# Chibi Head (facing -Z)
	var head := Node3D.new()
	head.position = Vector3(0.0, 1.18, 0.0)
	body_pivot.add_child(head)
	_add_sphere(head, 0.26, Vector3.ZERO, skin_mat, Vector3(1.04, 0.98, 1.0))
	# Ears
	_add_sphere(head, 0.055, Vector3(-0.26, -0.01, 0.01), skin_mat)
	_add_sphere(head, 0.055, Vector3(0.26, -0.01, 0.01), skin_mat)
	# Hair dome + back + bangs (berponi)
	_add_sphere(head, 0.268, Vector3(0.0, 0.055, 0.03), hair_mat, Vector3(1.06, 0.94, 1.03))
	_add_box(head, Vector3(0.46, 0.11, 0.10), Vector3(0.0, 0.12, -0.20), hair_mat, Vector3(0.15, 0.0, 0.0))
	_add_box(head, Vector3(0.13, 0.12, 0.08), Vector3(-0.16, 0.09, -0.22), hair_mat, Vector3(0.12, 0.0, -0.14))
	_add_box(head, Vector3(0.13, 0.12, 0.08), Vector3(0.16, 0.09, -0.22), hair_mat, Vector3(0.12, 0.0, 0.14))
	_add_box(head, Vector3(0.09, 0.10, 0.07), Vector3(0.0, 0.095, -0.235), hair_mat, Vector3(0.18, 0.0, 0.05))
	# Eyes & sparkles
	_add_sphere(head, 0.038, Vector3(-0.095, -0.015, -0.235), eye_mat, Vector3(0.9, 1.15, 0.6))
	_add_sphere(head, 0.038, Vector3(0.095, -0.015, -0.235), eye_mat, Vector3(0.9, 1.15, 0.6))
	_add_sphere(head, 0.013, Vector3(-0.082, 0.002, -0.262), sparkle_mat)
	_add_sphere(head, 0.013, Vector3(0.108, 0.002, -0.262), sparkle_mat)
	# Cheeks & tiny smile
	_add_sphere(head, 0.036, Vector3(-0.16, -0.068, -0.205), blush_mat, Vector3(1.1, 0.6, 0.4))
	_add_sphere(head, 0.036, Vector3(0.16, -0.068, -0.205), blush_mat, Vector3(1.1, 0.6, 0.4))
	_add_box(head, Vector3(0.075, 0.016, 0.015), Vector3(0.0, -0.095, -0.245), eye_mat)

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
	node_name: String,
	shirt_color: Color,
	bottom_color: Color,
	hair_color: Color,
	skin_color: Color,
	has_cap: bool,
	is_ustadz: bool
) -> Dictionary:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)

	var shadow: MeshInstance3D = _add_shadow_plane(root, shadow_mat, 1.02)

	var body_pivot := Node3D.new()
	root.add_child(body_pivot)

	var skin_mat := _make_mat(skin_color, 0.68)
	var shirt_mat := _make_mat(shirt_color, 0.74)
	var bottom_mat := _make_mat(bottom_color, 0.78)
	var hair_mat := _make_mat(hair_color, 0.68)
	var eye_mat := _make_mat(Color("#151110"), 0.25)
	var shoe_mat := _make_mat(Color("#2d221c"), 0.72)

	var scale_h: float = 1.18 if is_ustadz else 1.0
	body_pivot.scale = Vector3(scale_h, scale_h, scale_h)

	if is_ustadz:
		# Sarung skirt
		_add_cyl(body_pivot, 0.20, 0.24, 0.48, Vector3(0.0, 0.28, 0.0), bottom_mat)
		_add_box(body_pivot, Vector3(0.11, 0.06, 0.18), Vector3(-0.10, 0.04, -0.02), shoe_mat)
		_add_box(body_pivot, Vector3(0.11, 0.06, 0.18), Vector3(0.10, 0.04, -0.02), shoe_mat)
		# Long baju koko
		_add_box(body_pivot, Vector3(0.42, 0.48, 0.28), Vector3(0.0, 0.72, 0.0), shirt_mat)
		_add_box(body_pivot, Vector3(0.05, 0.28, 0.02), Vector3(0.0, 0.76, -0.145), _make_mat(Color("#d9d0bd")))
	else:
		_add_cyl(body_pivot, 0.065, 0.06, 0.36, Vector3(-0.11, 0.22, 0.0), skin_mat)
		_add_cyl(body_pivot, 0.065, 0.06, 0.36, Vector3(0.11, 0.22, 0.0), skin_mat)
		_add_box(body_pivot, Vector3(0.12, 0.08, 0.20), Vector3(-0.11, 0.04, -0.03), shoe_mat)
		_add_box(body_pivot, Vector3(0.12, 0.08, 0.20), Vector3(0.11, 0.04, -0.03), shoe_mat)
		_add_box(body_pivot, Vector3(0.39, 0.20, 0.25), Vector3(0.0, 0.46, 0.0), bottom_mat)
		_add_box(body_pivot, Vector3(0.41, 0.39, 0.26), Vector3(0.0, 0.72, 0.0), shirt_mat)

	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.26, 0.87, 0.0)
	body_pivot.add_child(arm_l)
	_add_box(arm_l, Vector3(0.12, 0.14 if not is_ustadz else 0.28, 0.12), Vector3(0.0, -0.09 if is_ustadz else -0.05, 0.0), shirt_mat)
	_add_sphere(arm_l, 0.05, Vector3(0.0, -0.28, 0.0), skin_mat)

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.26, 0.87, 0.0)
	body_pivot.add_child(arm_r)
	_add_box(arm_r, Vector3(0.12, 0.14 if not is_ustadz else 0.28, 0.12), Vector3(0.0, -0.09 if is_ustadz else -0.05, 0.0), shirt_mat)
	_add_sphere(arm_r, 0.05, Vector3(0.0, -0.28, 0.0), skin_mat)

	var head := Node3D.new()
	head.position = Vector3(0.0, 1.16, 0.0)
	body_pivot.add_child(head)
	_add_sphere(head, 0.24, Vector3.ZERO, skin_mat, Vector3(1.02, 0.98, 1.0))
	_add_sphere(head, 0.032, Vector3(-0.088, -0.01, -0.22), eye_mat)
	_add_sphere(head, 0.032, Vector3(0.088, -0.01, -0.22), eye_mat)
	_add_box(head, Vector3(0.07, 0.015, 0.015), Vector3(0.0, -0.088, -0.23), eye_mat)

	if is_ustadz:
		# Black velvet peci cap + gentle beard
		_add_cyl(head, 0.20, 0.22, 0.16, Vector3(0.0, 0.21, 0.0), _make_mat(Color("#19191d"), 0.88))
		_add_sphere(head, 0.10, Vector3(0.0, -0.15, -0.14), _make_mat(Color("#2d2a28")), Vector3(1.2, 0.75, 0.65))
	elif has_cap:
		_add_sphere(head, 0.248, Vector3(0.0, 0.06, 0.02), hair_mat, Vector3(1.04, 0.9, 1.02))
		var cap_mat := _make_mat(Color("#d94c38"), 0.68)
		_add_cyl(head, 0.22, 0.24, 0.14, Vector3(0.0, 0.18, 0.0), cap_mat)
		_add_box(head, Vector3(0.28, 0.03, 0.22), Vector3(0.0, 0.13, -0.21), cap_mat)
	else:
		_add_sphere(head, 0.252, Vector3(0.0, 0.055, 0.02), hair_mat, Vector3(1.05, 0.92, 1.02))
		_add_box(head, Vector3(0.38, 0.09, 0.09), Vector3(0.0, 0.12, -0.18), hair_mat)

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


static func _build_sleeping_cat(parent: Node3D, shadow_mat: StandardMaterial3D, pos_xz: Vector2) -> Dictionary:
	var root := Node3D.new()
	root.name = "CatWarung"
	root.position = Vector3(pos_xz.x, TerrainData.get_walk_height(pos_xz.x, pos_xz.y), pos_xz.y)
	root.rotation.y = -0.6
	parent.add_child(root)

	_add_shadow_plane(root, shadow_mat, 0.95)

	var orange_mat := _make_mat(Color("#e88a35"), 0.85)
	var stripe_mat := _make_mat(Color("#b85d19"), 0.85)
	var cream_mat := _make_mat(Color("#fae8c8"), 0.85)
	var dark_mat := _make_mat(Color("#2a1d14"), 0.6)

	var body := Node3D.new()
	root.add_child(body)
	_add_sphere(body, 0.24, Vector3(0.0, 0.14, 0.0), orange_mat, Vector3(1.3, 0.68, 1.0))
	_add_box(body, Vector3(0.08, 0.12, 0.32), Vector3(-0.08, 0.22, 0.0), stripe_mat)
	_add_box(body, Vector3(0.08, 0.12, 0.32), Vector3(0.08, 0.22, 0.0), stripe_mat)
	# Head curled on paws
	_add_sphere(body, 0.15, Vector3(0.24, 0.16, 0.10), orange_mat, Vector3(1.05, 0.92, 0.98))
	_add_sphere(body, 0.07, Vector3(0.32, 0.11, 0.16), cream_mat, Vector3(1.1, 0.7, 0.8))
	# Pointy ears
	_add_cyl(body, 0.005, 0.045, 0.09, Vector3(0.22, 0.29, 0.01), orange_mat)
	_add_cyl(body, 0.005, 0.045, 0.09, Vector3(0.22, 0.29, 0.18), orange_mat)
	# Sleeping eyes
	_add_box(body, Vector3(0.015, 0.012, 0.05), Vector3(0.36, 0.18, 0.06), dark_mat)
	_add_box(body, Vector3(0.015, 0.012, 0.05), Vector3(0.36, 0.18, 0.15), dark_mat)

	var tail := Node3D.new()
	tail.position = Vector3(-0.24, 0.08, -0.04)
	root.add_child(tail)
	_add_box(tail, Vector3(0.26, 0.075, 0.075), Vector3(-0.08, 0.0, 0.14), stripe_mat, Vector3(0.0, 0.55, 0.0))
	_add_sphere(tail, 0.042, Vector3(-0.18, 0.0, 0.22), cream_mat)

	return {"root": root, "body": body, "tail": tail}


static func _build_chicken(
	parent: Node3D,
	shadow_mat: StandardMaterial3D,
	home: Vector2,
	feather_color: Color,
	index: int
) -> Dictionary:
	var root := Node3D.new()
	root.name = "Chicken_%d" % index
	root.position = Vector3(home.x, TerrainData.get_walk_height(home.x, home.y), home.y)
	parent.add_child(root)

	_add_shadow_plane(root, shadow_mat, 0.52)

	var body_mat := _make_mat(feather_color, 0.85)
	var comb_mat := _make_mat(Color("#d93228"), 0.6)
	var beak_mat := _make_mat(Color("#ebb02a"), 0.6)
	var leg_mat := _make_mat(Color("#d99c26"), 0.7)
	var eye_mat := _make_mat(Color("#121212"), 0.25)

	# Legs
	_add_cyl(root, 0.014, 0.012, 0.18, Vector3(-0.055, 0.09, 0.0), leg_mat)
	_add_cyl(root, 0.014, 0.012, 0.18, Vector3(0.055, 0.09, 0.0), leg_mat)
	# Body
	_add_sphere(root, 0.16, Vector3(0.0, 0.27, 0.02), body_mat, Vector3(0.88, 0.86, 1.2))
	# Tail feathers (+Z back)
	_add_box(root, Vector3(0.08, 0.16, 0.12), Vector3(0.0, 0.36, 0.19), body_mat, Vector3(-0.45, 0.0, 0.0))

	# Head pivot (-Z forward)
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.34, -0.13)
	root.add_child(head)
	_add_sphere(head, 0.095, Vector3(0.0, 0.09, -0.02), body_mat)
	_add_cyl(head, 0.005, 0.032, 0.09, Vector3(0.0, 0.08, -0.13), beak_mat).rotation.x = -PI * 0.5
	_add_box(head, Vector3(0.03, 0.065, 0.09), Vector3(0.0, 0.18, -0.02), comb_mat)
	_add_sphere(head, 0.015, Vector3(-0.065, 0.105, -0.075), eye_mat)
	_add_sphere(head, 0.015, Vector3(0.065, 0.105, -0.075), eye_mat)

	return {
		"node": root,
		"head": head,
		"pos": home,
		"home": home,
		"target": home + Vector2(1.8, 0.6),
		"yaw": randf() * TAU,
		"speed": randf_range(0.85, 1.25),
		"state": "walk",
		"timer": randf_range(1.2, 3.5),
		"phase": float(index) * 2.1,
	}


static func _build_soccer_ball(parent: Node3D, shadow_mat: StandardMaterial3D) -> Dictionary:
	var w: int = 128
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var spots: Array[Vector2] = [
		Vector2(0.15, 0.30), Vector2(0.45, 0.25), Vector2(0.75, 0.32),
		Vector2(0.30, 0.65), Vector2(0.60, 0.68), Vector2(0.90, 0.64),
		Vector2(0.50, 0.06), Vector2(0.50, 0.94),
	]
	for y in range(h):
		for x in range(w):
			var u: float = float(x) / float(w)
			var v: float = float(y) / float(h)
			var best_d: float = 9.0
			for sp in spots:
				var dx: float = absf(u - sp.x)
				dx = minf(dx, 1.0 - dx)
				var dy: float = absf(v - sp.y)
				var d: float = sqrt(dx * dx * 3.2 + dy * dy)
				if d < best_d:
					best_d = d
			if best_d < 0.13:
				img.set_pixel(x, y, Color("#181a1c"))
			elif best_d < 0.145:
				img.set_pixel(x, y, Color("#9ca1a6"))
			else:
				img.set_pixel(x, y, Color("#f5f5f2"))

	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.42

	var ball := MeshInstance3D.new()
	ball.name = "SoccerBall"
	var sm := SphereMesh.new()
	sm.radius = BALL_RADIUS
	sm.height = BALL_RADIUS * 2.0
	sm.radial_segments = 18
	sm.rings = 12
	ball.mesh = sm
	ball.material_override = mat
	var bx: float = LAPANGAN_CENTER.x
	var bz: float = LAPANGAN_CENTER.y
	ball.position = Vector3(bx, TerrainData.get_walk_height(bx, bz) + BALL_RADIUS, bz)
	ball.set_meta("vel", Vector3.ZERO)
	parent.add_child(ball)

	var shadow: MeshInstance3D = _add_shadow_plane(parent, shadow_mat, 0.62)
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
			# Along river bank (sungai)
			var idx: int = rng.randi_range(2, TerrainData.RIVER_PTS.size() - 3)
			var p: Vector2 = TerrainData.RIVER_PTS[idx]
			px = p.x + rng.randf_range(-8.0, 8.0)
			pz = p.y + rng.randf_range(-7.0, 7.0)
		elif zone == 1:
			# Over terraced rice paddies (sawah)
			px = rng.randf_range(20.0, 62.0)
			pz = rng.randf_range(36.0, 72.0)
		else:
			# Edge of Alas forest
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
