class_name ArchitectureBuilder
extends RefCounted

## Builds all 3D Indonesian village architecture, interactive location props,
## neighbor houses, soccer goals, village gate (gapura), and dynamic garden/shutter/flag hooks.
## Every structure sits on TerrainData.get_pad_height(id) with a stone foundation reaching -3.5m
## so zero buildings ever float on slopes (tanjakan/turunan).

const FOUNDATION_DEPTH: float = -3.5


static func build_all(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VillageArchitecture"
	parent.add_child(root)

	var m := _prepare_materials(mats)

	var lamp_lights: Array[OmniLight3D] = []
	var lamp_bulbs: Array[MeshInstance3D] = []
	var window_mats: Array[StandardMaterial3D] = []
	var school_window_mats: Array[StandardMaterial3D] = []
	var colliders: Array[Dictionary] = []

	var shared_win_mat := _make_window_mat(Color(0.24, 0.28, 0.34), Color(1.0, 0.78, 0.42), 0.15)
	var shared_school_win_mat := _make_window_mat(Color(0.28, 0.38, 0.44), Color(1.0, 0.88, 0.62), 0.08)
	window_mats.append(shared_win_mat)
	school_window_mats.append(shared_school_win_mat)

	var ctx := {
		"mats": m,
		"lamp_lights": lamp_lights,
		"lamp_bulbs": lamp_bulbs,
		"window_mat": shared_win_mat,
		"school_window_mat": shared_school_win_mat,
		"colliders": colliders,
	}

	# 1. Rumah Keluarga
	var rumah_loc := _find_loc("rumah")
	if not rumah_loc.is_empty():
		_build_rumah_keluarga(root, float(rumah_loc.x), float(rumah_loc.z), TerrainData.get_pad_height("rumah"), ctx)

	# 2. Kebun & Sumur
	var kebun_loc := _find_loc("kebun")
	var garden_slots: Array[Dictionary] = []
	if not kebun_loc.is_empty():
		garden_slots = _build_kebun_dan_sumur(root, float(kebun_loc.x), float(kebun_loc.z), TerrainData.get_pad_height("kebun"), ctx)

	# 3. SD Negeri 01
	var flag_node: Node3D = null
	var sekolah_loc := _find_loc("sekolah")
	if not sekolah_loc.is_empty():
		flag_node = _build_sekolah(root, float(sekolah_loc.x), float(sekolah_loc.z), TerrainData.get_pad_height("sekolah"), ctx)

	# 4. Warung Bu Siti (faces -Z toward main road and interaction point)
	var warung_loc := _find_loc("warung")
	if not warung_loc.is_empty():
		_build_warung(root, float(warung_loc.x), float(warung_loc.z), TerrainData.get_pad_height("warung"), ctx)

	# 5. Rental PS Bang Jeko (faces -Z toward road)
	var ps_shutter: Node3D = null
	var ps_light: OmniLight3D = null
	var ps_loc := _find_loc("ps")
	if not ps_loc.is_empty():
		var ps_res := _build_rental_ps(root, float(ps_loc.x), float(ps_loc.z), TerrainData.get_pad_height("ps"), ctx)
		ps_shutter = ps_res.shutter
		ps_light = ps_res.light

	# 6. Pos Ronda (faces -Z toward road)
	var pos_loc := _find_loc("posronda")
	if not pos_loc.is_empty():
		_build_pos_ronda(root, float(pos_loc.x), float(pos_loc.z), TerrainData.get_pad_height("posronda"), ctx)

	# 7. Lapangan Bola (2 goals with transparent wire netting)
	var lap_loc := _find_loc("lapangan")
	if not lap_loc.is_empty():
		_build_lapangan_goals(root, float(lap_loc.x), float(lap_loc.z), TerrainData.get_pad_height("lapangan"), ctx)

	# 8. Mushola Al-Ikhlas
	var mush_loc := _find_loc("mushola")
	if not mush_loc.is_empty():
		_build_mushola(root, float(mush_loc.x), float(mush_loc.z), TerrainData.get_pad_height("mushola"), ctx)

	# 9. Gardu Pandang Bukit (2-tier lookout tower)
	var bukit_loc := _find_loc("bukit")
	if not bukit_loc.is_empty():
		_build_gardu_pandang(root, float(bukit_loc.x), float(bukit_loc.z), TerrainData.get_pad_height("bukit"), ctx)

	# 10. Gapura Desa (Alas entrance along road)
	_build_gapura_alas(root, ctx)

	# 11. 6 Neighbor Houses across slopes (joglo & kampung styles)
	for i in range(TerrainData.NEIGHBOR_HOUSES.size()):
		var nh: Dictionary = TerrainData.NEIGHBOR_HOUSES[i]
		var nh_y: float = TerrainData.get_pad_height("nh_%d" % i)
		_build_neighbor_house(root, float(nh.x), nh_y, float(nh.z), float(nh.rot), str(nh.style), ctx)

	# Dynamic garden updater closure
	var update_garden_cb := func(garden_dict: Dictionary) -> void:
		_apply_garden_state(garden_slots, garden_dict, m)

	# Initialize garden with empty stage
	_apply_garden_state(garden_slots, {}, m)

	return {
		"lamp_lights": lamp_lights,
		"lamp_bulbs": lamp_bulbs,
		"window_mats": window_mats,
		"school_window_mats": school_window_mats,
		"ps_shutter": ps_shutter,
		"ps_light": ps_light,
		"flag_node": flag_node,
		"update_garden": update_garden_cb,
		"colliders": colliders,
	}


# ---------------------------------------------------------------------------
# Materials & Fallbacks
# ---------------------------------------------------------------------------

static func _prepare_materials(mats: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	out["grass"] = _get_mat(mats, "grass", Color(0.28, 0.50, 0.22), 0.92)
	out["dirt_road"] = _get_mat(mats, "dirt_road", Color(0.55, 0.42, 0.28), 0.94)
	out["roof_genteng"] = _get_mat(mats, "roof_genteng", Color(0.68, 0.29, 0.17), 0.78)
	out["plaster_wall"] = _get_mat(mats, "plaster_wall", Color(0.92, 0.87, 0.76), 0.88)
	out["brick_well"] = _get_mat(mats, "brick_well", Color(0.62, 0.28, 0.20), 0.86)
	out["stone_foundation"] = _get_mat(mats, "stone_foundation", Color(0.46, 0.44, 0.40), 0.90)
	out["wood_plank"] = _get_mat(mats, "wood_plank", Color(0.48, 0.30, 0.16), 0.80)
	out["bamboo"] = _get_mat(mats, "bamboo", Color(0.62, 0.54, 0.26), 0.72)
	out["soil_tilled"] = _get_mat(mats, "soil_tilled", Color(0.28, 0.18, 0.11), 0.96)
	out["pitch_soccer"] = _get_mat(mats, "pitch_soccer", Color(0.22, 0.52, 0.20), 0.90)
	out["ps_sign"] = _get_mat(mats, "ps_sign", Color(0.12, 0.35, 0.88), 0.45)
	out["school_sign"] = _get_mat(mats, "school_sign", Color(0.15, 0.38, 0.22), 0.55)
	out["warung_sign"] = _get_mat(mats, "warung_sign", Color(0.84, 0.45, 0.14), 0.55)
	out["mushola_sign"] = _get_mat(mats, "mushola_sign", Color(0.14, 0.44, 0.30), 0.50)
	out["alas_sign"] = _get_mat(mats, "alas_sign", Color(0.36, 0.24, 0.12), 0.75)

	# Extra architectural accent materials
	out["wood_dark"] = _make_color_mat(Color(0.29, 0.17, 0.09), 0.82)
	out["wood_trim"] = _make_color_mat(Color(0.38, 0.22, 0.11), 0.78)
	out["school_green"] = _make_color_mat(Color(0.14, 0.37, 0.24), 0.76)
	out["white_paint"] = _make_color_mat(Color(0.95, 0.94, 0.90), 0.70)
	out["cement"] = _make_color_mat(Color(0.72, 0.71, 0.67), 0.90)
	out["ridge_clay"] = _make_color_mat(Color(0.54, 0.22, 0.13), 0.82)
	out["metal_dark"] = _make_color_mat(Color(0.20, 0.22, 0.25), 0.42, 0.75)
	out["shutter_metal"] = _make_color_mat(Color(0.48, 0.52, 0.56), 0.46, 0.70)
	out["blue_canopy"] = _make_color_mat(Color(0.10, 0.38, 0.78), 0.52, 0.15)
	out["blue_wall"] = _make_color_mat(Color(0.78, 0.86, 0.94), 0.84)
	out["dome_green"] = _make_color_mat(Color(0.16, 0.48, 0.36), 0.38, 0.35)
	out["gold_brass"] = _make_color_mat(Color(0.88, 0.70, 0.24), 0.28, 0.82)
	out["mushola_trim"] = _make_color_mat(Color(0.20, 0.52, 0.38), 0.74)
	out["leaf_green"] = _make_color_mat(Color(0.20, 0.54, 0.20), 0.80)
	out["leaf_bright"] = _make_color_mat(Color(0.32, 0.68, 0.22), 0.76)
	out["chili_red"] = _make_color_mat(Color(0.88, 0.14, 0.12), 0.38)
	out["sawi_green"] = _make_color_mat(Color(0.38, 0.76, 0.24), 0.65)
	out["flower_pink"] = _make_color_mat(Color(0.92, 0.32, 0.46), 0.65)
	out["flower_yellow"] = _make_color_mat(Color(0.96, 0.80, 0.18), 0.62)
	out["rope"] = _make_color_mat(Color(0.68, 0.56, 0.36), 0.92)
	out["galon_blue"] = _make_color_mat(Color(0.28, 0.62, 0.92, 0.78), 0.14, 0.05)
	out["galon_blue"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["water_well"] = _make_color_mat(Color(0.10, 0.38, 0.48, 0.88), 0.08, 0.12)
	out["water_well"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["crt_glow"] = _make_window_mat(Color(0.18, 0.52, 0.96), Color(0.24, 0.68, 1.0), 2.4)
	out["dark_interior"] = _make_color_mat(Color(0.06, 0.06, 0.09), 0.96)
	out["flag_red"] = _make_color_mat(Color(0.84, 0.11, 0.12), 0.78)
	out["flag_red"].cull_mode = BaseMaterial3D.CULL_DISABLED
	out["flag_white"] = _make_color_mat(Color(0.97, 0.97, 0.95), 0.78)
	out["flag_white"].cull_mode = BaseMaterial3D.CULL_DISABLED
	out["goal_net"] = _make_net_material()
	out["jar_glass"] = _make_color_mat(Color(0.86, 0.93, 0.96, 0.58), 0.12)
	out["jar_glass"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["kerupuk"] = _make_color_mat(Color(0.94, 0.86, 0.64), 0.78)
	out["tikar_mat"] = _make_color_mat(Color(0.76, 0.64, 0.38), 0.88)
	out["bedug_skin"] = _make_color_mat(Color(0.82, 0.70, 0.52), 0.74)
	out["terracotta_pot"] = _make_color_mat(Color(0.72, 0.34, 0.20), 0.80)
	out["wudhu_water"] = _make_color_mat(Color(0.22, 0.58, 0.72, 0.68), 0.10)
	out["wudhu_water"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["sign_border"] = _make_color_mat(Color(0.26, 0.15, 0.08), 0.80)
	out["concrete_tile"] = _make_color_mat(Color(0.82, 0.79, 0.73), 0.86)
	out["stool_red"] = _make_color_mat(Color(0.82, 0.20, 0.18), 0.42)
	out["stool_blue"] = _make_color_mat(Color(0.16, 0.42, 0.82), 0.42)
	out["clothes_colors"] = [
		_make_color_mat(Color(0.88, 0.24, 0.24), 0.85),
		_make_color_mat(Color(0.22, 0.56, 0.86), 0.85),
		_make_color_mat(Color(0.94, 0.78, 0.20), 0.85),
		_make_color_mat(Color(0.94, 0.94, 0.92), 0.85),
	]
	out["sachet_colors"] = [
		_make_color_mat(Color(0.92, 0.20, 0.16), 0.45),
		_make_color_mat(Color(0.96, 0.76, 0.12), 0.45),
		_make_color_mat(Color(0.18, 0.68, 0.28), 0.45),
		_make_color_mat(Color(0.18, 0.44, 0.90), 0.45),
		_make_color_mat(Color(0.92, 0.44, 0.12), 0.45),
		_make_color_mat(Color(0.76, 0.22, 0.74), 0.45),
	]
	return out


static func _get_mat(mats: Dictionary, key: String, fallback_col: Color, rough: float) -> StandardMaterial3D:
	if mats.has(key) and mats[key] is StandardMaterial3D:
		return mats[key] as StandardMaterial3D
	return _make_color_mat(fallback_col, rough)


static func _make_color_mat(col: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.roughness = rough
	sm.metallic = metal
	return sm


static func _make_window_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = albedo
	sm.roughness = 0.18
	sm.metallic = 0.10
	sm.emission_enabled = true
	sm.emission = emission
	sm.emission_energy_multiplier = energy
	return sm


static func _make_net_material() -> StandardMaterial3D:
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(sz):
		for x in range(sz):
			var gx: int = (x + y) % 12
			var gy: int = (x - y + 256) % 12
			if gx <= 1 or gy <= 1:
				img.set_pixel(x, y, Color(0.96, 0.96, 0.94, 0.72))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.roughness = 0.85
	sm.uv1_scale = Vector3(3.0, 2.0, 1.0)
	return sm


static func _find_loc(loc_id: String) -> Dictionary:
	for loc in TerrainData.LOCATIONS:
		if str(loc.id) == loc_id:
			return loc
	return {}


# ---------------------------------------------------------------------------
# Mesh Helpers
# ---------------------------------------------------------------------------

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


static func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, segs: int = 12, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, scale_vec: Vector3 = Vector3.ONE, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = max(4, segs / 2)
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_vec
	parent.add_child(mi)
	return mi


static func _add_collider(ctx: Dictionary, cx: float, cz: float, half_x: float, half_z: float, rot_y: float = 0.0) -> void:
	var c: float = absf(cos(rot_y))
	var s: float = absf(sin(rot_y))
	var rx: float = half_x * c + half_z * s
	var rz: float = half_x * s + half_z * c
	var cols: Array[Dictionary] = ctx.colliders
	cols.append({
		"min_x": cx - rx,
		"max_x": cx + rx,
		"min_z": cz - rz,
		"max_z": cz + rz,
	})


static func _add_foundation(parent: Node3D, w: float, d: float, top_y: float, mat: Material, offset_z: float = 0.0) -> void:
	var h: float = top_y - FOUNDATION_DEPTH
	_add_box(parent, Vector3(w, h, d), Vector3(0.0, FOUNDATION_DEPTH + h * 0.5, offset_z), mat)


static func _add_gable_roof(parent: Node3D, width: float, depth: float, peak_h: float, base_y: float, overhang: float, mats: Dictionary, wall_mat: Material = null) -> void:
	var hw: float = width * 0.5 + overhang
	var hd: float = depth * 0.5 + overhang
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Front slope (+Z)
	var fl := Vector3(-hw, base_y, hd)
	var fr := Vector3(hw, base_y, hd)
	var rl := Vector3(-hw, base_y + peak_h, 0.0)
	var rr := Vector3(hw, base_y + peak_h, 0.0)
	var uv_x: float = hw * 0.5
	var uv_y: float = sqrt(hd * hd + peak_h * peak_h) * 0.5
	_tri(st, fl, rl, fr, Vector2(0, uv_y), Vector2(0, 0), Vector2(uv_x, uv_y))
	_tri(st, fr, rl, rr, Vector2(uv_x, uv_y), Vector2(0, 0), Vector2(uv_x, 0))

	# Back slope (-Z)
	var bl := Vector3(-hw, base_y, -hd)
	var br := Vector3(hw, base_y, -hd)
	_tri(st, br, rr, bl, Vector2(0, uv_y), Vector2(0, 0), Vector2(uv_x, uv_y))
	_tri(st, bl, rr, rl, Vector2(uv_x, uv_y), Vector2(0, 0), Vector2(uv_x, 0))

	# Underside soffit (closes the roof cleanly)
	_tri(st, fl, fr, bl, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
	_tri(st, fr, br, bl, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

	st.generate_normals()
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = st.commit()
	roof_mi.material_override = mats["roof_genteng"]
	parent.add_child(roof_mi)

	# Triangular gable walls (if wall_mat passed)
	if wall_mat != null:
		var g_hw: float = width * 0.5 - 0.02
		var g_hd: float = depth * 0.5 - 0.02
		var gst := SurfaceTool.new()
		gst.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tri(gst, Vector3(-g_hw, base_y, g_hd), Vector3(-g_hw, base_y, -g_hd), Vector3(-g_hw, base_y + peak_h - 0.04, 0.0), Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1))
		_tri(gst, Vector3(g_hw, base_y, -g_hd), Vector3(g_hw, base_y, g_hd), Vector3(g_hw, base_y + peak_h - 0.04, 0.0), Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1))
		gst.generate_normals()
		var g_mi := MeshInstance3D.new()
		g_mi.mesh = gst.commit()
		g_mi.material_override = wall_mat
		parent.add_child(g_mi)

	# Ridge cap (nok bubungan)
	_add_box(parent, Vector3(hw * 2.0 + 0.14, 0.20, 0.28), Vector3(0.0, base_y + peak_h + 0.06, 0.0), mats["ridge_clay"])
	# Fascia boards (lisplang)
	_add_box(parent, Vector3(hw * 2.0 + 0.06, 0.18, 0.08), Vector3(0.0, base_y - 0.04, hd), mats["wood_trim"])
	_add_box(parent, Vector3(hw * 2.0 + 0.06, 0.18, 0.08), Vector3(0.0, base_y - 0.04, -hd), mats["wood_trim"])


static func _add_hip_roof(parent: Node3D, width: float, depth: float, peak_h: float, base_y: float, ridge_len: float, mats: Dictionary) -> void:
	var hw: float = width * 0.5
	var hd: float = depth * 0.5
	var hr: float = minf(ridge_len * 0.5, hw * 0.92)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var fl := Vector3(-hw, base_y, hd)
	var fr := Vector3(hw, base_y, hd)
	var br := Vector3(hw, base_y, -hd)
	var bl := Vector3(-hw, base_y, -hd)
	var rl := Vector3(-hr, base_y + peak_h, 0.0)
	var rr := Vector3(hr, base_y + peak_h, 0.0)

	var sx: float = hw * 0.45
	var sy: float = sqrt(hd * hd + peak_h * peak_h) * 0.45
	# Front
	_tri(st, fl, rl, fr, Vector2(0, sy), Vector2(0.15 * sx, 0), Vector2(sx, sy))
	_tri(st, fr, rl, rr, Vector2(sx, sy), Vector2(0.15 * sx, 0), Vector2(0.85 * sx, 0))
	# Back
	_tri(st, br, rr, bl, Vector2(0, sy), Vector2(0.15 * sx, 0), Vector2(sx, sy))
	_tri(st, bl, rr, rl, Vector2(sx, sy), Vector2(0.15 * sx, 0), Vector2(0.85 * sx, 0))
	# Left & Right hips
	_tri(st, bl, rl, fl, Vector2(0, sy), Vector2(sx * 0.35, 0), Vector2(sx * 0.7, sy))
	_tri(st, fr, rr, br, Vector2(0, sy), Vector2(sx * 0.35, 0), Vector2(sx * 0.7, sy))
	# Underside
	_tri(st, fl, fr, bl, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
	_tri(st, fr, br, bl, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mats["roof_genteng"]
	parent.add_child(mi)

	# Ridge cap
	if ridge_len > 0.15:
		_add_box(parent, Vector3(ridge_len + 0.14, 0.18, 0.24), Vector3(0.0, base_y + peak_h + 0.05, 0.0), mats["ridge_clay"])
	else:
		_add_cyl(parent, 0.05, 0.24, 0.38, Vector3(0.0, base_y + peak_h + 0.16, 0.0), mats["ridge_clay"], 8)
	# Fascia perimeter
	_add_box(parent, Vector3(width + 0.06, 0.16, 0.08), Vector3(0.0, base_y - 0.03, hd), mats["wood_trim"])
	_add_box(parent, Vector3(width + 0.06, 0.16, 0.08), Vector3(0.0, base_y - 0.03, -hd), mats["wood_trim"])
	_add_box(parent, Vector3(0.08, 0.16, depth + 0.06), Vector3(-hw, base_y - 0.03, 0.0), mats["wood_trim"])
	_add_box(parent, Vector3(0.08, 0.16, depth + 0.06), Vector3(hw, base_y - 0.03, 0.0), mats["wood_trim"])


static func _add_signboard(parent: Node3D, w: float, h: float, pos: Vector3, mat: Material, border_mat: Material, rot_y: float = 0.0) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	_add_box(g, Vector3(w + 0.16, h + 0.16, 0.10), Vector3.ZERO, border_mat)
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	face.mesh = qm
	face.material_override = mat
	face.position = Vector3(0.0, 0.0, 0.06)
	g.add_child(face)
	return g


static func _add_framed_window(parent: Node3D, w: float, h: float, pos: Vector3, rot_y: float, win_mat: Material, frame_mat: Material, has_bars: bool = true) -> void:
	var wg := Node3D.new()
	wg.position = pos
	wg.rotation.y = rot_y
	parent.add_child(wg)
	# Glass pane
	_add_box(wg, Vector3(w, h, 0.06), Vector3.ZERO, win_mat)
	# Frame (top, bottom sill, left, right)
	_add_box(wg, Vector3(w + 0.16, 0.10, 0.14), Vector3(0.0, h * 0.5 + 0.02, 0.02), frame_mat)
	_add_box(wg, Vector3(w + 0.24, 0.12, 0.22), Vector3(0.0, -h * 0.5 - 0.03, 0.05), frame_mat)
	_add_box(wg, Vector3(0.09, h + 0.08, 0.14), Vector3(-w * 0.5 - 0.02, 0.0, 0.02), frame_mat)
	_add_box(wg, Vector3(0.09, h + 0.08, 0.14), Vector3(w * 0.5 + 0.02, 0.0, 0.02), frame_mat)
	# Cross mullion / teralis bars
	_add_box(wg, Vector3(0.04, h, 0.09), Vector3.ZERO, frame_mat)
	_add_box(wg, Vector3(w, 0.04, 0.09), Vector3.ZERO, frame_mat)
	if has_bars:
		_add_box(wg, Vector3(0.025, h, 0.11), Vector3(-w * 0.24, 0.0, 0.03), frame_mat)
		_add_box(wg, Vector3(0.025, h, 0.11), Vector3(w * 0.24, 0.0, 0.03), frame_mat)


static func _add_hanging_lamp(parent: Node3D, pos: Vector3, light_color: Color, range_m: float, ctx: Dictionary, with_omni: bool = true) -> void:
	var mats: Dictionary = ctx.mats
	# Cord & shade
	_add_cyl(parent, 0.015, 0.015, 0.26, pos + Vector3(0.0, 0.22, 0.0), mats["metal_dark"], 6)
	_add_cyl(parent, 0.08, 0.22, 0.12, pos + Vector3(0.0, 0.07, 0.0), mats["metal_dark"], 10)
	# Glowing bulb
	var bulb_mat := _make_window_mat(Color(1.0, 0.96, 0.84), light_color, 0.2)
	var bulb := _add_sphere(parent, 0.085, pos + Vector3(0.0, -0.02, 0.0), bulb_mat, Vector3.ONE, 8)
	var bulbs: Array[MeshInstance3D] = ctx.lamp_bulbs
	bulbs.append(bulb)

	if with_omni:
		var omni := OmniLight3D.new()
		omni.position = pos + Vector3(0.0, -0.18, 0.0)
		omni.light_color = light_color
		omni.light_energy = 0.0
		omni.omni_range = range_m
		omni.omni_attenuation = 1.5
		omni.shadow_enabled = false
		parent.add_child(omni)
		var lights: Array[OmniLight3D] = ctx.lamp_lights
		lights.append(omni)


static func _add_potted_plant(parent: Node3D, pos: Vector3, mats: Dictionary, flower_mat: Material) -> void:
	_add_cyl(parent, 0.24, 0.17, 0.34, pos + Vector3(0.0, 0.17, 0.0), mats["terracotta_pot"], 10)
	_add_cyl(parent, 0.21, 0.21, 0.04, pos + Vector3(0.0, 0.33, 0.0), mats["soil_tilled"], 10)
	_add_sphere(parent, 0.24, pos + Vector3(0.0, 0.52, 0.0), mats["leaf_green"], Vector3(1.1, 0.85, 1.1), 8)
	_add_sphere(parent, 0.14, pos + Vector3(0.10, 0.64, 0.08), mats["leaf_bright"], Vector3.ONE, 7)
	_add_sphere(parent, 0.08, pos + Vector3(-0.08, 0.68, 0.10), flower_mat, Vector3.ONE, 6)
	_add_sphere(parent, 0.07, pos + Vector3(0.12, 0.60, -0.09), flower_mat, Vector3.ONE, 6)


static func _add_bamboo_fence(parent: Node3D, x0: float, z0: float, x1: float, z1: float, base_y: float, mats: Dictionary, post_step: float = 1.6) -> void:
	var p0 := Vector2(x0, z0)
	var p1 := Vector2(x1, z1)
	var dist: float = p0.distance_to(p1)
	var steps: int = maxi(2, int(ceil(dist / post_step)))
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var wx: float = lerp(x0, x1, t)
		var wz: float = lerp(z0, z1, t)
		var gy: float = TerrainData.get_height(wx, wz) - base_y
		_add_cyl(parent, 0.045, 0.055, 1.35, Vector3(wx - (parent.position.x), gy + 0.42, wz - (parent.position.z)), mats["bamboo"], 7)
	for i in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var ax: float = lerp(x0, x1, t0)
		var az: float = lerp(z0, z1, t0)
		var bx: float = lerp(x0, x1, t1)
		var bz: float = lerp(z0, z1, t1)
		var ga: float = TerrainData.get_height(ax, az) - base_y
		var gb: float = TerrainData.get_height(bx, bz) - base_y
		var mx: float = (ax + bx) * 0.5 - parent.position.x
		var mz: float = (az + bz) * 0.5 - parent.position.z
		var my: float = (ga + gb) * 0.5
		var yaw: float = atan2(bx - ax, bz - az)
		var pitch: float = -atan2(gb - ga, Vector2(bx - ax, bz - az).length())
		var seg_len: float = Vector3(bx - ax, gb - ga, bz - az).length()
		for ry in [0.42, 0.82]:
			_add_cyl(parent, 0.032, 0.032, seg_len, Vector3(mx, my + ry, mz), mats["bamboo"], 6, Vector3(PI * 0.5 + pitch, yaw, 0.0))


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2) -> void:
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)


# ---------------------------------------------------------------------------
# 1. Rumah Keluarga
# ---------------------------------------------------------------------------

static func _build_rumah_keluarga(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "RumahKeluarga"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	# Deep stone foundation under house + porch
	_add_foundation(g, 8.2, 7.6, 0.48, mats["stone_foundation"], 0.45)

	# Main plaster body
	_add_box(g, Vector3(7.6, 3.1, 5.4), Vector3(0.0, 0.48 + 1.55, -0.5), mats["plaster_wall"])
	# Lower stone wainscoting trim band
	_add_box(g, Vector3(7.72, 0.55, 5.52), Vector3(0.0, 0.48 + 0.275, -0.5), mats["stone_foundation"])

	# Front wooden porch (teras)
	_add_box(g, Vector3(7.8, 0.14, 2.3), Vector3(0.0, 0.50, 3.15), mats["wood_plank"])
	# Stone steps leading down front
	_add_box(g, Vector3(2.4, 0.28, 0.72), Vector3(0.0, 0.28, 4.55), mats["stone_foundation"])
	_add_box(g, Vector3(2.6, 0.18, 0.65), Vector3(0.0, 0.09, 5.10), mats["stone_foundation"])

	# Porch pillars + low wooden railing
	for px in [-3.5, -1.35, 1.35, 3.5]:
		_add_box(g, Vector3(0.24, 0.26, 0.24), Vector3(px, 0.66, 4.10), mats["stone_foundation"])
		_add_box(g, Vector3(0.16, 2.45, 0.16), Vector3(px, 1.98, 4.10), mats["wood_dark"])
	# Porch side railings
	_add_box(g, Vector3(2.05, 0.09, 0.10), Vector3(-2.42, 1.24, 4.10), mats["wood_trim"])
	_add_box(g, Vector3(2.05, 0.09, 0.10), Vector3(2.42, 1.24, 4.10), mats["wood_trim"])
	for rx in [-3.1, -2.7, -2.3, -1.9, 1.9, 2.3, 2.7, 3.1]:
		_add_box(g, Vector3(0.06, 0.66, 0.06), Vector3(rx, 0.88, 4.10), mats["wood_plank"])

	# Framed paneled front door
	_add_box(g, Vector3(1.18, 2.22, 0.10), Vector3(0.0, 1.62, 2.21), mats["wood_dark"])
	_add_box(g, Vector3(0.96, 2.04, 0.12), Vector3(0.0, 1.56, 2.22), mats["wood_plank"])
	_add_box(g, Vector3(0.32, 0.72, 0.14), Vector3(-0.22, 2.05, 2.23), mats["wood_dark"])
	_add_box(g, Vector3(0.32, 0.72, 0.14), Vector3(0.22, 2.05, 2.23), mats["wood_dark"])
	_add_box(g, Vector3(0.32, 0.72, 0.14), Vector3(-0.22, 1.12, 2.23), mats["wood_dark"])
	_add_box(g, Vector3(0.32, 0.72, 0.14), Vector3(0.22, 1.12, 2.23), mats["wood_dark"])
	_add_sphere(g, 0.045, Vector3(0.35, 1.48, 2.30), mats["gold_brass"], Vector3.ONE, 6)

	# 2 glowing front windows with shutters/bars + 2 side windows
	_add_framed_window(g, 1.35, 1.25, Vector3(-2.35, 1.95, 2.22), 0.0, ctx.window_mat, mats["wood_dark"], true)
	_add_framed_window(g, 1.35, 1.25, Vector3(2.35, 1.95, 2.22), 0.0, ctx.window_mat, mats["wood_dark"], true)
	_add_framed_window(g, 1.15, 1.10, Vector3(-3.82, 1.95, -0.5), -PI * 0.5, ctx.window_mat, mats["wood_dark"], true)
	_add_framed_window(g, 1.15, 1.10, Vector3(3.82, 1.95, -0.5), PI * 0.5, ctx.window_mat, mats["wood_dark"], true)

	# Layered Hip/Limas terracotta main roof + lower porch canopy
	var roof_node := Node3D.new()
	roof_node.position = Vector3(0.0, 0.0, -0.5)
	g.add_child(roof_node)
	_add_hip_roof(roof_node, 9.2, 6.8, 2.55, 3.55, 3.6, mats)
	# Porch lean-to canopy roof
	var canopy := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(8.5, 0.18, 2.8)
	canopy.mesh = cbm
	canopy.material_override = mats["roof_genteng"]
	canopy.position = Vector3(0.0, 3.22, 3.35)
	canopy.rotation.x = 0.24
	g.add_child(canopy)

	# Flower pots on the porch
	_add_potted_plant(g, Vector3(-3.1, 0.56, 3.65), mats, mats["flower_pink"])
	_add_potted_plant(g, Vector3(3.1, 0.56, 3.65), mats, mats["flower_yellow"])
	_add_potted_plant(g, Vector3(-1.35, 0.56, 3.65), mats, mats["flower_pink"])

	# Small clothesline (jemuran baju) to the west side of the house
	var jl := Node3D.new()
	jl.position = Vector3(-5.6, 0.0, -0.2)
	g.add_child(jl)
	_add_cyl(jl, 0.045, 0.055, 1.85, Vector3(0.0, 0.72, -1.2), mats["bamboo"], 7)
	_add_cyl(jl, 0.045, 0.055, 1.85, Vector3(0.0, 0.72, 1.2), mats["bamboo"], 7)
	_add_cyl(jl, 0.015, 0.015, 2.45, Vector3(0.0, 1.50, 0.0), mats["rope"], 6, Vector3(PI * 0.5, 0.0, 0.0))
	var clothes_cols: Array = mats["clothes_colors"]
	for i in range(4):
		var cz: float = -0.82 + float(i) * 0.55
		_add_box(jl, Vector3(0.05, 0.56, 0.40), Vector3(0.0, 1.20, cz), clothes_cols[i % clothes_cols.size()])

	# Porch hanging lamp
	_add_hanging_lamp(g, Vector3(0.0, 2.95, 3.35), Color(1.0, 0.78, 0.42), 10.5, ctx, true)

	# Bamboo fence following terrain around yard (with open front gate at interaction side)
	_add_bamboo_fence(g, x - 6.8, z - 4.8, x + 5.8, z - 4.8, y, mats)
	_add_bamboo_fence(g, x - 6.8, z - 4.8, x - 6.8, z + 4.8, y, mats)
	_add_bamboo_fence(g, x - 6.8, z + 4.8, x - 2.0, z + 4.8, y, mats)
	_add_bamboo_fence(g, x + 2.0, z + 4.8, x + 5.8, z + 4.8, y, mats)

	_add_collider(ctx, x, z - 0.5, 4.1, 3.2)


# ---------------------------------------------------------------------------
# 2. Kebun & Sumur
# ---------------------------------------------------------------------------

static func _build_kebun_dan_sumur(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> Array[Dictionary]:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "KebunDanSumur"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	# 3 raised wooden garden beds with rich tilled soil
	var garden_slots: Array[Dictionary] = []
	for b in range(3):
		var bz: float = -2.2 + float(b) * 2.2
		var bx: float = -1.6
		var bed := Node3D.new()
		bed.position = Vector3(bx, 0.0, bz)
		g.add_child(bed)
		_add_foundation(bed, 4.2, 1.45, 0.22, mats["stone_foundation"])
		# Wooden border planks
		_add_box(bed, Vector3(4.2, 0.26, 0.14), Vector3(0.0, 0.22, 0.66), mats["wood_plank"])
		_add_box(bed, Vector3(4.2, 0.26, 0.14), Vector3(0.0, 0.22, -0.66), mats["wood_plank"])
		_add_box(bed, Vector3(0.14, 0.26, 1.32), Vector3(-2.03, 0.22, 0.0), mats["wood_plank"])
		_add_box(bed, Vector3(0.14, 0.26, 1.32), Vector3(2.03, 0.22, 0.0), mats["wood_plank"])
		# Tilled soil surface
		_add_box(bed, Vector3(3.92, 0.12, 1.18), Vector3(0.0, 0.24, 0.0), mats["soil_tilled"])

		# 2 crop slots per bed (6 total)
		for s in range(2):
			var sx: float = -0.95 + float(s) * 1.9
			var slot_root := Node3D.new()
			slot_root.position = Vector3(sx, 0.30, 0.0)
			bed.add_child(slot_root)
			garden_slots.append({"root": slot_root, "built_key": ""})

	# Round brick well (Sumur Bata Bulat) on the right side
	var w := Node3D.new()
	w.name = "SumurBata"
	w.position = Vector3(3.2, 0.0, -0.6)
	g.add_child(w)

	# Deep foundation plinth
	_add_cyl(w, 1.45, 1.55, 0.15 - FOUNDATION_DEPTH, Vector3(0.0, FOUNDATION_DEPTH + (0.15 - FOUNDATION_DEPTH) * 0.5, 0.0), mats["stone_foundation"], 16)

	# Hollow brick cylinder wall + stone lip ring
	var wall_mesh := _make_hollow_cyl(0.95, 0.72, 1.05, 18)
	var wall_mi := MeshInstance3D.new()
	wall_mi.mesh = wall_mesh
	wall_mi.material_override = mats["brick_well"]
	wall_mi.position = Vector3(0.0, 0.12, 0.0)
	w.add_child(wall_mi)

	var lip_mesh := _make_hollow_cyl(1.06, 0.68, 0.16, 18)
	var lip_mi := MeshInstance3D.new()
	lip_mi.mesh = lip_mesh
	lip_mi.material_override = mats["stone_foundation"]
	lip_mi.position = Vector3(0.0, 1.15, 0.0)
	w.add_child(lip_mi)

	# Shimmering water surface inside well
	_add_cyl(w, 0.71, 0.71, 0.06, Vector3(0.0, 0.72, 0.0), mats["water_well"], 16)

	# 2 sturdy wooden roof posts
	for px in [-0.98, 0.98]:
		_add_box(w, Vector3(0.14, 2.35, 0.14), Vector3(px, 1.55, 0.0), mats["wood_dark"])
		# Diagonal strut
		_add_box(w, Vector3(0.09, 0.65, 0.09), Vector3(px * 0.80, 2.32, 0.0), mats["wood_plank"], Vector3(0.0, 0.0, -signf(px) * 0.72))

	# Small terracotta gable roof over the well
	_add_gable_roof(w, 2.3, 1.9, 0.88, 2.55, 0.35, mats, null)

	# Pulley bar, rope, and wooden bucket
	_add_cyl(w, 0.045, 0.045, 1.98, Vector3(0.0, 2.18, 0.0), mats["wood_trim"], 8, Vector3(0.0, 0.0, PI * 0.5))
	_add_cyl(w, 0.14, 0.14, 0.08, Vector3(0.0, 2.18, 0.0), mats["metal_dark"], 12, Vector3(0.0, 0.0, PI * 0.5))
	_add_cyl(w, 0.016, 0.016, 0.78, Vector3(0.0, 1.72, 0.0), mats["rope"], 6)
	# Wooden bucket sitting at rim level
	_add_cyl(w, 0.21, 0.16, 0.34, Vector3(0.0, 1.24, 0.0), mats["wood_plank"], 10)
	_add_cyl(w, 0.20, 0.20, 0.03, Vector3(0.0, 1.36, 0.0), mats["metal_dark"], 10)
	_add_cyl(w, 0.18, 0.18, 0.03, Vector3(0.0, 1.15, 0.0), mats["metal_dark"], 10)

	# Low bamboo garden fence on back & sides
	_add_bamboo_fence(g, x - 4.4, z - 4.2, x + 5.2, z - 4.2, y, mats)
	_add_bamboo_fence(g, x - 4.4, z - 4.2, x - 4.4, z + 3.4, y, mats)
	_add_bamboo_fence(g, x + 5.2, z - 4.2, x + 5.2, z + 2.8, y, mats)

	# Only well has a tight collider so player can walk around garden beds freely
	_add_collider(ctx, x + 3.2, z - 0.6, 1.05, 1.05)
	return garden_slots


static func _make_hollow_cyl(outer_r: float, inner_r: float, height: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)
		var u0: float = float(i) / float(segs) * 3.0
		var u1: float = float(i + 1) / float(segs) * 3.0

		# Outer wall (CW viewed from outside)
		var o00 := Vector3(c0 * outer_r, 0.0, s0 * outer_r)
		var o10 := Vector3(c1 * outer_r, 0.0, s1 * outer_r)
		var o01 := Vector3(c0 * outer_r, height, s0 * outer_r)
		var o11 := Vector3(c1 * outer_r, height, s1 * outer_r)
		_tri(st, o10, o01, o00, Vector2(u1, 0), Vector2(u0, 1), Vector2(u0, 0))
		_tri(st, o11, o01, o10, Vector2(u1, 1), Vector2(u0, 1), Vector2(u1, 0))

		# Inner wall (CW viewed from inside)
		var i00 := Vector3(c0 * inner_r, 0.0, s0 * inner_r)
		var i10 := Vector3(c1 * inner_r, 0.0, s1 * inner_r)
		var i01 := Vector3(c0 * inner_r, height, s0 * inner_r)
		var i11 := Vector3(c1 * inner_r, height, s1 * inner_r)
		_tri(st, i00, i01, i10, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 0))
		_tri(st, i10, i01, i11, Vector2(u1, 0), Vector2(u0, 1), Vector2(u1, 1))

		# Top rim (CW viewed from +Y above)
		_tri(st, i01, i11, o01, Vector2(u0, 0), Vector2(u1, 0), Vector2(u0, 0.4))
		_tri(st, o01, i11, o11, Vector2(u0, 0.4), Vector2(u1, 0), Vector2(u1, 0.4))

	st.generate_normals()
	return st.commit()


static func _apply_garden_state(slots: Array[Dictionary], garden_dict: Dictionary, mats: Dictionary) -> void:
	# Flexibly accept multiple data schemas: plots Array, keyed int/str dicts, or single stage/crop
	var parsed: Array[Dictionary] = []
	for _i in range(slots.size()):
		parsed.append({"crop": "cabai", "stage": 0})

	if garden_dict.has("plots") and garden_dict["plots"] is Array:
		var arr: Array = garden_dict["plots"]
		for i in range(mini(arr.size(), parsed.size())):
			var entry = arr[i]
			if entry is Dictionary:
				parsed[i] = {
					"crop": str(entry.get("crop", entry.get("type", entry.get("kind", "cabai")))).to_lower(),
					"stage": int(entry.get("stage", entry.get("growth", 0))),
				}
	elif garden_dict.has("stage"):
		var stg: int = int(garden_dict.get("stage", 0))
		var crp: String = str(garden_dict.get("crop", "cabai")).to_lower()
		for i in range(parsed.size()):
			parsed[i] = {"crop": crp, "stage": stg}
	else:
		var idx: int = 0
		for k in garden_dict.keys():
			if idx >= parsed.size():
				break
			var val = garden_dict[k]
			if val is Dictionary:
				var slot_i: int = idx
				if str(k).is_valid_int():
					slot_i = clampi(int(str(k)), 0, parsed.size() - 1)
				parsed[slot_i] = {
					"crop": str(val.get("crop", val.get("type", "cabai"))).to_lower(),
					"stage": int(val.get("stage", val.get("growth", 0))),
				}
			elif val is int or val is float:
				var ck: String = "sawi" if str(k).to_lower().find("sawi") >= 0 else "cabai"
				if str(k).is_valid_int():
					var slot_n: int = clampi(int(str(k)), 0, parsed.size() - 1)
					parsed[slot_n] = {"crop": "sawi" if slot_n >= 3 else "cabai", "stage": int(val)}
				else:
					var count: int = clampi(int(val), 0, 3)
					var base: int = 3 if ck == "sawi" else 0
					for j in range(count):
						if base + j < parsed.size():
							parsed[base + j] = {"crop": ck, "stage": 3}
			idx += 1

	for i in range(slots.size()):
		var slot: Dictionary = slots[i]
		var info: Dictionary = parsed[i]
		var stg: int = clampi(int(info.stage), 0, 3)
		var crp: String = str(info.crop)
		var key: String = "%s_%d" % [crp, stg]
		if str(slot.built_key) == key:
			continue
		slot.built_key = key
		var root: Node3D = slot.root
		for ch in root.get_children():
			ch.queue_free()

		if stg <= 0:
			continue
		var is_sawi: bool = crp.find("sawi") >= 0
		for p in range(3):
			var px: float = -0.52 + float(p) * 0.52
			var pz: float = (0.18 if p % 2 == 0 else -0.18)
			if stg == 1:
				# Small green seedling sprouts
				_add_cyl(root, 0.02, 0.025, 0.22, Vector3(px, 0.11, pz), mats["leaf_bright"], 6)
				_add_sphere(root, 0.08, Vector3(px + 0.05, 0.22, pz), mats["leaf_bright"], Vector3(1.2, 0.45, 0.7), 6)
				_add_sphere(root, 0.07, Vector3(px - 0.05, 0.20, pz), mats["leaf_green"], Vector3(1.2, 0.45, 0.7), 6)
			elif stg == 2:
				# Lush leafy bushes
				_add_cyl(root, 0.03, 0.04, 0.40, Vector3(px, 0.20, pz), mats["leaf_green"], 6)
				_add_sphere(root, 0.22, Vector3(px, 0.36, pz), mats["leaf_green"], Vector3(1.05, 0.9, 1.05), 7)
				_add_sphere(root, 0.16, Vector3(px + 0.08, 0.48, pz - 0.06), mats["leaf_bright"], Vector3.ONE, 7)
			else:
				# Stage 3: ripe harvest!
				if is_sawi:
					for lf in range(5):
						var ang: float = float(lf) / 5.0 * TAU
						_add_sphere(root, 0.19, Vector3(px + cos(ang) * 0.12, 0.28, pz + sin(ang) * 0.12), mats["sawi_green"], Vector3(0.95, 1.35, 0.55), 7)
					_add_sphere(root, 0.15, Vector3(px, 0.30, pz), mats["leaf_bright"], Vector3(0.9, 1.2, 0.9), 7)
				else:
					_add_cyl(root, 0.035, 0.045, 0.58, Vector3(px, 0.29, pz), mats["leaf_green"], 6)
					_add_sphere(root, 0.26, Vector3(px, 0.52, pz), mats["leaf_green"], Vector3(1.1, 0.95, 1.1), 8)
					for ch_i in range(4):
						var ca: float = float(ch_i) * 1.55 + float(p) * 0.8
						_add_cyl(root, 0.015, 0.048, 0.18, Vector3(px + cos(ca) * 0.20, 0.42 + (ch_i % 2) * 0.14, pz + sin(ca) * 0.20), mats["chili_red"], 6, Vector3(0.25, ca, 0.15))


# ---------------------------------------------------------------------------
# 3. SD Negeri 01
# ---------------------------------------------------------------------------

static func _build_sekolah(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> Node3D:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "SDNegeri01"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	# Deep stone foundation for whole school + corridor
	_add_foundation(g, 18.4, 8.2, 0.52, mats["stone_foundation"], -0.2)

	# Main cream plaster building
	_add_box(g, Vector3(17.8, 3.6, 5.8), Vector3(0.0, 0.52 + 1.8, -1.2), mats["plaster_wall"])
	# Classic Indonesian SD dark green lower wainscoting band
	_add_box(g, Vector3(17.92, 1.15, 5.92), Vector3(0.0, 0.52 + 0.575, -1.2), mats["school_green"])

	# Front corridor veranda (serambi)
	_add_box(g, Vector3(18.0, 0.14, 2.5), Vector3(0.0, 0.54, 2.85), mats["concrete_tile"])
	# Wide entrance steps
	_add_box(g, Vector3(3.4, 0.28, 0.8), Vector3(0.0, 0.30, 4.35), mats["cement"])
	_add_box(g, Vector3(3.6, 0.16, 0.7), Vector3(0.0, 0.08, 4.95), mats["cement"])

	# 8 crisp white corridor pillars + low parapet walls
	var pillar_xs: Array[float] = [-8.4, -5.8, -3.2, -1.5, 1.5, 3.2, 5.8, 8.4]
	for px in pillar_xs:
		_add_box(g, Vector3(0.32, 0.30, 0.32), Vector3(px, 0.72, 3.92), mats["school_green"])
		_add_box(g, Vector3(0.24, 2.85, 0.24), Vector3(px, 2.28, 3.92), mats["white_paint"])
	# Parapet walls between pillars (leaving central doorway gap)
	for seg in [[-7.1, 2.4], [-4.5, 2.4], [-2.35, 1.5], [2.35, 1.5], [4.5, 2.4], [7.1, 2.4]]:
		_add_box(g, Vector3(float(seg[1]), 0.80, 0.18), Vector3(float(seg[0]), 0.96, 3.92), mats["plaster_wall"])
		_add_box(g, Vector3(float(seg[1]) + 0.08, 0.10, 0.24), Vector3(float(seg[0]), 1.38, 3.92), mats["school_green"])

	# Green double doors centered
	_add_box(g, Vector3(1.92, 2.42, 0.12), Vector3(0.0, 1.78, 1.72), mats["wood_dark"])
	_add_box(g, Vector3(0.84, 2.26, 0.14), Vector3(-0.44, 1.72, 1.74), mats["school_green"])
	_add_box(g, Vector3(0.84, 2.26, 0.14), Vector3(0.44, 1.72, 1.74), mats["school_green"])
	_add_sphere(g, 0.045, Vector3(-0.10, 1.62, 1.82), mats["gold_brass"], Vector3.ONE, 6)
	_add_sphere(g, 0.045, Vector3(0.10, 1.62, 1.82), mats["gold_brass"], Vector3.ONE, 6)

	# 6 large glass classroom windows on the front wall
	for wx in [-7.1, -4.5, -2.25, 2.25, 4.5, 7.1]:
		_add_framed_window(g, 1.52, 1.55, Vector3(wx, 2.42, 1.72), 0.0, ctx.school_window_mat, mats["white_paint"], false)

	# Layered long terracotta gable roof + corridor overhang
	var main_roof := Node3D.new()
	main_roof.position = Vector3(0.0, 0.0, -1.2)
	g.add_child(main_roof)
	_add_gable_roof(main_roof, 18.6, 6.4, 2.75, 4.10, 0.65, mats, mats["plaster_wall"])
	# Front corridor awning roof
	var c_roof := MeshInstance3D.new()
	var c_box := BoxMesh.new()
	c_box.size = Vector3(19.2, 0.18, 3.1)
	c_roof.mesh = c_box
	c_roof.material_override = mats["roof_genteng"]
	c_roof.position = Vector3(0.0, 3.75, 2.95)
	c_roof.rotation.x = 0.22
	g.add_child(c_roof)

	# School signboard over center entrance
	_add_signboard(g, 4.8, 1.0, Vector3(0.0, 4.30, 4.05), mats["school_sign"], mats["white_paint"], 0.0)

	# Cement ceremony courtyard (halaman upacara)
	_add_box(g, Vector3(15.6, 0.12, 6.6), Vector3(0.0, 0.02, 8.2), mats["cement"])
	_add_box(g, Vector3(15.9, 0.14, 0.22), Vector3(0.0, 0.04, 11.45), mats["white_paint"])

	# Flagpole + Merah Putih flag (origin at pole attachment edge for smooth waving!)
	var pole_pos := Vector3(-5.0, 0.08, 8.0)
	_add_box(g, Vector3(1.15, 0.32, 1.15), pole_pos + Vector3(0.0, 0.16, 0.0), mats["white_paint"])
	_add_box(g, Vector3(0.75, 0.45, 0.75), pole_pos + Vector3(0.0, 0.50, 0.0), mats["school_green"])
	_add_cyl(g, 0.045, 0.075, 7.6, pole_pos + Vector3(0.0, 4.2, 0.0), mats["white_paint"], 10)
	_add_sphere(g, 0.10, pole_pos + Vector3(0.0, 8.05, 0.0), mats["gold_brass"], Vector3.ONE, 8)

	var flag_node := Node3D.new()
	flag_node.name = "MerahPutihFlag"
	flag_node.position = pole_pos + Vector3(0.05, 7.45, 0.0)
	g.add_child(flag_node)
	_add_box(flag_node, Vector3(1.85, 0.52, 0.03), Vector3(0.925, 0.26, 0.0), mats["flag_red"])
	_add_box(flag_node, Vector3(1.85, 0.52, 0.03), Vector3(0.925, -0.26, 0.0), mats["flag_white"])

	# Porch hanging bulb (warm glow after dusk)
	_add_hanging_lamp(g, Vector3(0.0, 3.30, 3.1), Color(1.0, 0.86, 0.58), 11.0, ctx, false)

	_add_collider(ctx, x, z - 1.2, 9.1, 3.2)
	return flag_node


# ---------------------------------------------------------------------------
# 4. Warung Bu Siti
# ---------------------------------------------------------------------------

static func _build_warung(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "WarungBuSiti"
	g.position = Vector3(x, y, z)
	# Rotated 180° so open storefront faces -Z toward road & interaction point (8, 2.5)
	g.rotation.y = PI
	parent.add_child(g)

	# Deep stone foundation
	_add_foundation(g, 6.2, 4.8, 0.36, mats["stone_foundation"], 0.1)

	# Main wooden walls (back + sides + lower counter)
	_add_box(g, Vector3(5.6, 2.65, 0.22), Vector3(0.0, 0.36 + 1.325, -1.75), mats["wood_plank"])
	_add_box(g, Vector3(0.22, 2.65, 3.5), Vector3(-2.70, 0.36 + 1.325, -0.10), mats["wood_plank"])
	_add_box(g, Vector3(0.22, 2.65, 3.5), Vector3(2.70, 0.36 + 1.325, -0.10), mats["wood_plank"])
	# Lower front counter wall + plank top
	_add_box(g, Vector3(5.4, 0.96, 0.22), Vector3(0.0, 0.36 + 0.48, 1.55), mats["plaster_wall"])
	_add_box(g, Vector3(5.6, 0.10, 0.68), Vector3(0.0, 1.36, 1.62), mats["wood_trim"])

	# Dark cozy interior backing
	_add_box(g, Vector3(5.2, 2.4, 0.1), Vector3(0.0, 1.56, -1.62), mats["wood_dark"])
	# Display shelves with kerupuk jars
	for sy in [1.15, 1.85]:
		_add_box(g, Vector3(4.8, 0.08, 0.42), Vector3(0.0, sy, -1.35), mats["wood_plank"])
	var jar_lids: Array = mats["sachet_colors"]
	for j in range(5):
		var jx: float = -1.8 + float(j) * 0.9
		_add_cyl(g, 0.18, 0.18, 0.40, Vector3(jx, 2.09, -1.30), mats["jar_glass"], 10)
		_add_cyl(g, 0.13, 0.13, 0.24, Vector3(jx, 2.03, -1.30), mats["kerupuk"], 8)
		_add_cyl(g, 0.19, 0.19, 0.07, Vector3(jx, 2.31, -1.30), jar_lids[j % jar_lids.size()], 10)
	# Countertop kerupuk jars
	for k in range(2):
		var kx: float = -1.85 + float(k) * 0.52
		_add_cyl(g, 0.17, 0.17, 0.38, Vector3(kx, 1.60, 1.62), mats["jar_glass"], 10)
		_add_cyl(g, 0.18, 0.18, 0.06, Vector3(kx, 1.81, 1.62), jar_lids[(k + 2) % jar_lids.size()], 10)

	# Hanging colorful rentengan sachets across the front opening
	var sachet_cols: Array = mats["sachet_colors"]
	for col_i in range(7):
		var sx: float = -1.65 + float(col_i) * 0.58
		for row_i in range(4):
			var sy: float = 2.52 - float(row_i) * 0.23
			_add_box(g, Vector3(0.18, 0.19, 0.04), Vector3(sx, sy, 1.72), sachet_cols[(col_i + row_i) % sachet_cols.size()])

	# Gable terracotta roof + front awning canopy
	_add_gable_roof(g, 6.0, 4.2, 1.65, 3.00, 0.55, mats, mats["wood_plank"])
	var awning := MeshInstance3D.new()
	var abm := BoxMesh.new()
	abm.size = Vector3(6.6, 0.14, 1.95)
	awning.mesh = abm
	awning.material_override = mats["roof_genteng"]
	awning.position = Vector3(0.0, 2.75, 2.38)
	awning.rotation.x = 0.28
	g.add_child(awning)
	# Awning posts
	for px in [-2.65, 2.65]:
		_add_box(g, Vector3(0.12, 2.45, 0.12), Vector3(px, 1.56, 3.12), mats["wood_dark"])

	# Warung signboard above awning
	_add_signboard(g, 3.8, 0.85, Vector3(0.0, 3.22, 2.65), mats["warung_sign"], mats["wood_dark"], 0.0)

	# Long wooden bench outside
	_add_box(g, Vector3(2.8, 0.09, 0.42), Vector3(0.0, 0.48, 2.65), mats["wood_plank"])
	_add_box(g, Vector3(0.12, 0.46, 0.36), Vector3(-1.1, 0.23, 2.65), mats["wood_dark"])
	_add_box(g, Vector3(0.12, 0.46, 0.36), Vector3(1.1, 0.23, 2.65), mats["wood_dark"])

	# Aqua galon water jugs & wooden crates on the side
	_add_cyl(g, 0.19, 0.19, 0.46, Vector3(3.32, 0.23, 0.4), mats["galon_blue"], 10)
	_add_cyl(g, 0.06, 0.09, 0.12, Vector3(3.32, 0.50, 0.4), mats["blue_canopy"], 8)
	_add_cyl(g, 0.19, 0.19, 0.46, Vector3(3.32, 0.23, -0.15), mats["galon_blue"], 10)
	_add_cyl(g, 0.06, 0.09, 0.12, Vector3(3.32, 0.50, -0.15), mats["blue_canopy"], 8)
	_add_box(g, Vector3(0.68, 0.45, 0.52), Vector3(-3.32, 0.225, 0.2), mats["wood_plank"])
	_add_box(g, Vector3(0.58, 0.38, 0.44), Vector3(-3.32, 0.64, 0.2), mats["wood_trim"], Vector3(0.0, 0.22, 0.0))

	# Warm glowing hanging bohlam
	_add_hanging_lamp(g, Vector3(0.0, 2.38, 2.08), Color(1.0, 0.76, 0.38), 10.5, ctx, true)

	_add_collider(ctx, x, z + 0.1, 3.0, 2.2)


# ---------------------------------------------------------------------------
# 5. Rental PS Bang Jeko
# ---------------------------------------------------------------------------

static func _build_rental_ps(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "RentalPS"
	g.position = Vector3(x, y, z)
	# Rotated 180° so rolling door & ps_sign face -Z toward road & interaction point (28, 3)
	g.rotation.y = PI
	parent.add_child(g)

	# Deep stone foundation
	_add_foundation(g, 6.2, 5.2, 0.36, mats["stone_foundation"], 0.0)

	# Exterior walls (solid left, right, back, upper lintel; recessed open storefront)
	_add_box(g, Vector3(5.8, 3.05, 0.28), Vector3(0.0, 0.36 + 1.525, -2.1), mats["blue_wall"])
	_add_box(g, Vector3(0.32, 3.05, 4.5), Vector3(-2.74, 0.36 + 1.525, 0.0), mats["blue_wall"])
	_add_box(g, Vector3(0.32, 3.05, 4.5), Vector3(2.74, 0.36 + 1.525, 0.0), mats["blue_wall"])
	_add_box(g, Vector3(5.8, 0.68, 0.36), Vector3(0.0, 3.08, 2.08), mats["blue_canopy"])
	# Side front pilasters framing the rolling door
	_add_box(g, Vector3(0.65, 2.40, 0.32), Vector3(-2.42, 1.56, 2.08), mats["blue_wall"])
	_add_box(g, Vector3(0.65, 2.40, 0.32), Vector3(2.42, 1.56, 2.08), mats["blue_wall"])
	# Dark interior recess
	_add_box(g, Vector3(5.1, 2.8, 3.8), Vector3(0.0, 1.76, -0.15), mats["dark_interior"])

	# Interior TV rack & 2 glowing CRT TVs!
	_add_box(g, Vector3(4.2, 0.62, 0.65), Vector3(0.0, 0.67, -1.45), mats["wood_dark"])
	for tx in [-1.15, 1.15]:
		# CRT cabinet
		_add_box(g, Vector3(0.88, 0.72, 0.62), Vector3(tx, 1.34, -1.45), mats["metal_dark"])
		# Glowing blue screen
		_add_box(g, Vector3(0.72, 0.54, 0.05), Vector3(tx, 1.36, -1.12), mats["crt_glow"])
		# Console box on rack
		_add_box(g, Vector3(0.34, 0.08, 0.24), Vector3(tx + 0.58, 1.02, -1.32), mats["shutter_metal"])
	# 2 small plastic stools (red & blue)
	_add_cyl(g, 0.20, 0.22, 0.44, Vector3(-1.15, 0.58, 0.35), mats["stool_red"], 8)
	_add_cyl(g, 0.20, 0.22, 0.44, Vector3(1.15, 0.58, 0.35), mats["stool_blue"], 8)

	# Rolling door logam (shutter) — pivoted at TOP of doorway (y = 2.74) extending down 2.38m!
	# Works cleanly with BOTH scale.y (1.0 closed -> 0.12 open) AND position.y lifting!
	var shutter := Node3D.new()
	shutter.name = "PSShutter"
	shutter.position = Vector3(0.0, 2.74, 2.06)
	g.add_child(shutter)
	_add_box(shutter, Vector3(4.18, 2.38, 0.06), Vector3(0.0, -1.19, 0.0), mats["shutter_metal"])
	for rib in range(10):
		var ry: float = -0.14 - float(rib) * 0.23
		_add_box(shutter, Vector3(4.20, 0.05, 0.10), Vector3(0.0, ry, 0.0), mats["metal_dark"])
	# Shutter drum housing box
	_add_box(g, Vector3(4.42, 0.32, 0.32), Vector3(0.0, 2.84, 2.22), mats["metal_dark"])

	# Cool CRT blue interior OmniLight3D
	var ps_light := OmniLight3D.new()
	ps_light.position = Vector3(0.0, 1.85, 0.35)
	ps_light.light_color = Color(0.32, 0.72, 1.0)
	ps_light.light_energy = 1.6
	ps_light.omni_range = 8.5
	ps_light.omni_attenuation = 1.4
	ps_light.shadow_enabled = false
	g.add_child(ps_light)

	# Terracotta hip roof + bold blue storefront canopy
	_add_hip_roof(g, 6.8, 5.4, 1.65, 3.40, 2.6, mats)
	var b_canopy := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(6.4, 0.12, 1.65)
	b_canopy.mesh = bbm
	b_canopy.material_override = mats["blue_canopy"]
	b_canopy.position = Vector3(0.0, 2.95, 2.92)
	b_canopy.rotation.x = 0.22
	g.add_child(b_canopy)

	# Front sign + rooftop bright billboard sign
	_add_signboard(g, 3.8, 0.78, Vector3(0.0, 3.30, 3.55), mats["ps_sign"], mats["metal_dark"], 0.0)
	# Rooftop sign frame
	_add_box(g, Vector3(0.10, 1.2, 0.10), Vector3(-1.4, 4.35, 1.2), mats["metal_dark"])
	_add_box(g, Vector3(0.10, 1.2, 0.10), Vector3(1.4, 4.35, 1.2), mats["metal_dark"])
	_add_signboard(g, 3.6, 1.15, Vector3(0.0, 5.02, 1.28), mats["ps_sign"], mats["metal_dark"], 0.0)

	_add_collider(ctx, x, z, 3.0, 2.4)
	return {"shutter": shutter, "light": ps_light}


# ---------------------------------------------------------------------------
# 6. Pos Ronda
# ---------------------------------------------------------------------------

static func _build_pos_ronda(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "PosRonda"
	g.position = Vector3(x, y, z)
	g.rotation.y = PI
	parent.add_child(g)

	# Stone foundation plinth going deep into slope
	_add_foundation(g, 4.2, 4.2, 0.16, mats["stone_foundation"])

	# Elevated timber floor (saung panggung) + woven tikar mat
	_add_box(g, Vector3(3.8, 0.16, 3.8), Vector3(0.0, 0.72, 0.0), mats["wood_plank"])
	_add_box(g, Vector3(3.1, 0.04, 3.1), Vector3(0.0, 0.82, 0.0), mats["tikar_mat"])

	# Front step up to platform
	_add_box(g, Vector3(1.6, 0.34, 0.55), Vector3(0.0, 0.34, 2.08), mats["wood_dark"])

	# 4 corner sturdy posts (extending from foundation to roof eaves)
	for px in [-1.72, 1.72]:
		for pz in [-1.72, 1.72]:
			_add_box(g, Vector3(0.18, 2.95, 0.18), Vector3(px, 1.56, pz), mats["wood_dark"])

	# Bamboo backrest railings on 3 sides
	for r_y in [1.18, 1.52]:
		_add_box(g, Vector3(3.45, 0.09, 0.09), Vector3(0.0, r_y, -1.72), mats["bamboo"])
		_add_box(g, Vector3(0.09, 0.09, 3.45), Vector3(-1.72, r_y, 0.0), mats["bamboo"])
		_add_box(g, Vector3(0.09, 0.09, 3.45), Vector3(1.72, r_y, 0.0), mats["bamboo"])

	# Hanging bamboo kentongan on front-right post
	var kent := Node3D.new()
	kent.position = Vector3(1.72, 2.15, 1.88)
	g.add_child(kent)
	_add_cyl(kent, 0.015, 0.015, 0.32, Vector3(0.0, 0.22, 0.0), mats["rope"], 6)
	_add_cyl(kent, 0.10, 0.10, 0.68, Vector3(0.0, -0.22, 0.0), mats["bamboo"], 10)
	_add_box(kent, Vector3(0.04, 0.38, 0.08), Vector3(0.0, -0.22, 0.08), mats["wood_dark"])
	# Kentongan striker stick beside it
	_add_cyl(kent, 0.022, 0.025, 0.34, Vector3(0.20, -0.24, 0.0), mats["wood_trim"], 6, Vector3(0.0, 0.0, 0.22))

	# Pyramid terracotta roof (limas/piramid)
	_add_hip_roof(g, 5.2, 5.2, 1.75, 2.98, 0.0, mats)

	# Warm hanging lantern (OmniLight3D)
	_add_hanging_lamp(g, Vector3(0.0, 2.48, 0.0), Color(1.0, 0.72, 0.32), 11.5, ctx, true)

	_add_collider(ctx, x, z, 2.0, 2.0)


# ---------------------------------------------------------------------------
# 7. Lapangan Bola (2 goals with transparent wire nets)
# ---------------------------------------------------------------------------

static func _build_lapangan_goals(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "LapanganGoals"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	# Place 2 goals facing each other along X axis
	_build_single_goal(g, Vector3(-10.8, 0.0, 0.0), PI * 0.5, mats)
	_build_single_goal(g, Vector3(10.8, 0.0, 0.0), -PI * 0.5, mats)


static func _build_single_goal(parent: Node3D, pos: Vector3, rot_y: float, mats: Dictionary) -> void:
	var gg := Node3D.new()
	gg.position = pos
	gg.rotation.y = rot_y
	parent.add_child(gg)

	var gw: float = 4.6
	var gh: float = 2.25
	var gd: float = 1.45
	var hw: float = gw * 0.5

	# Posts & crossbar (crisp white metal)
	_add_cyl(gg, 0.06, 0.06, gh, Vector3(-hw, gh * 0.5, 0.0), mats["white_paint"], 8)
	_add_cyl(gg, 0.06, 0.06, gh, Vector3(hw, gh * 0.5, 0.0), mats["white_paint"], 8)
	_add_cyl(gg, 0.06, 0.06, gw + 0.12, Vector3(0.0, gh, 0.0), mats["white_paint"], 8, Vector3(0.0, 0.0, PI * 0.5))

	# Rear support bars
	_add_cyl(gg, 0.04, 0.04, gd, Vector3(-hw, 0.04, -gd * 0.5), mats["white_paint"], 6, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(gg, 0.04, 0.04, gd, Vector3(hw, 0.04, -gd * 0.5), mats["white_paint"], 6, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(gg, 0.04, 0.04, gw, Vector3(0.0, 0.04, -gd), mats["white_paint"], 6, Vector3(0.0, 0.0, PI * 0.5))
	var slope_len: float = sqrt(gh * gh + gd * gd)
	var slope_ang: float = atan2(gd, gh)
	_add_cyl(gg, 0.04, 0.04, slope_len, Vector3(-hw, gh * 0.5, -gd * 0.5), mats["white_paint"], 6, Vector3(slope_ang, 0.0, 0.0))
	_add_cyl(gg, 0.04, 0.04, slope_len, Vector3(hw, gh * 0.5, -gd * 0.5), mats["white_paint"], 6, Vector3(slope_ang, 0.0, 0.0))

	# Wire mesh net panels (back, left, right, top)
	var net_mat: Material = mats["goal_net"]
	var back_net := MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(gw, slope_len)
	back_net.mesh = bq
	back_net.material_override = net_mat
	back_net.position = Vector3(0.0, gh * 0.5, -gd * 0.5)
	back_net.rotation.x = slope_ang - PI * 0.5
	gg.add_child(back_net)

	# Side triangular nets
	for side_sign in [-1.0, 1.0]:
		var sx: float = side_sign * hw
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tri(st, Vector3(sx, 0.0, 0.0), Vector3(sx, gh, 0.0), Vector3(sx, 0.0, -gd), Vector2(0, 0), Vector2(0, 1), Vector2(1, 0))
		st.generate_normals()
		var sn := MeshInstance3D.new()
		sn.mesh = st.commit()
		sn.material_override = net_mat
		gg.add_child(sn)


# ---------------------------------------------------------------------------
# 8. Mushola Al-Ikhlas
# ---------------------------------------------------------------------------

static func _build_mushola(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "MusholaAlIkhlas"
	g.position = Vector3(x, y, z)
	# Face toward interaction point (-40, -21)
	g.rotation.y = atan2(8.0, 7.0)
	parent.add_child(g)

	# Deep stone foundation + raised veranda
	_add_foundation(g, 9.2, 8.8, 0.52, mats["stone_foundation"], 0.2)

	# Main sanctuary walls
	_add_box(g, Vector3(6.6, 3.25, 5.8), Vector3(0.0, 0.52 + 1.625, -0.7), mats["plaster_wall"])
	# Sage-green decorative horizontal bands
	_add_box(g, Vector3(6.74, 0.48, 5.94), Vector3(0.0, 0.76, -0.7), mats["mushola_trim"])
	_add_box(g, Vector3(6.76, 0.22, 5.96), Vector3(0.0, 3.65, -0.7), mats["mushola_trim"])

	# Front serambi veranda floor & steps
	_add_box(g, Vector3(6.8, 0.14, 2.35), Vector3(0.0, 0.54, 3.35), mats["concrete_tile"])
	_add_box(g, Vector3(2.8, 0.28, 0.75), Vector3(0.0, 0.28, 4.78), mats["stone_foundation"])
	_add_box(g, Vector3(3.1, 0.16, 0.65), Vector3(0.0, 0.08, 5.32), mats["stone_foundation"])

	# White serambi pillars
	for px in [-3.1, -1.35, 1.35, 3.1]:
		_add_box(g, Vector3(0.30, 0.24, 0.30), Vector3(px, 0.68, 4.28), mats["mushola_trim"])
		_add_box(g, Vector3(0.22, 2.65, 0.22), Vector3(px, 2.08, 4.28), mats["white_paint"])

	# Front arched entrance doorway
	_add_box(g, Vector3(1.52, 2.15, 0.12), Vector3(0.0, 1.62, 2.22), mats["wood_dark"])
	_add_box(g, Vector3(1.26, 2.02, 0.14), Vector3(0.0, 1.56, 2.24), mats["mushola_trim"])
	_add_cyl(g, 0.76, 0.76, 0.16, Vector3(0.0, 2.66, 2.23), ctx.window_mat, 14, Vector3(PI * 0.5, 0.0, 0.0))

	# Arched glowing side windows
	for side_sign in [-1.0, 1.0]:
		var sx: float = side_sign * 3.32
		var ry: float = side_sign * PI * 0.5
		for wz in [-1.9, 0.5]:
			_add_framed_window(g, 0.96, 1.25, Vector3(sx, 1.98, wz), ry, ctx.window_mat, mats["mushola_trim"], false)
			_add_cyl(g, 0.48, 0.48, 0.12, Vector3(sx, 2.60, wz), ctx.window_mat, 12, Vector3(0.0, 0.0, PI * 0.5))

	# Tiered Javanese roof (atap tumpang) + graceful green-grey dome (kubah) + brass crescent finial!
	var r_node := Node3D.new()
	r_node.position = Vector3(0.0, 0.0, -0.7)
	g.add_child(r_node)
	_add_hip_roof(r_node, 8.2, 7.6, 1.65, 3.74, 0.0, mats)
	_add_box(r_node, Vector3(3.4, 0.55, 3.4), Vector3(0.0, 5.15, 0.0), mats["plaster_wall"])
	_add_box(r_node, Vector3(3.52, 0.14, 3.52), Vector3(0.0, 5.42, 0.0), mats["mushola_trim"])
	_add_hip_roof(r_node, 4.4, 4.4, 1.15, 5.44, 0.0, mats)
	# Dome + finial
	_add_sphere(r_node, 1.02, Vector3(0.0, 6.45, 0.0), mats["dome_green"], Vector3(1.0, 1.12, 1.0), 16)
	_add_cyl(r_node, 0.04, 0.10, 0.72, Vector3(0.0, 7.78, 0.0), mats["gold_brass"], 8)
	_add_sphere(r_node, 0.14, Vector3(0.0, 7.62, 0.0), mats["gold_brass"], Vector3.ONE, 8)
	_add_sphere(r_node, 0.12, Vector3(0.0, 8.15, 0.0), mats["gold_brass"], Vector3.ONE, 8)

	# Serambi canopy roof
	var sc := MeshInstance3D.new()
	var scbm := BoxMesh.new()
	scbm.size = Vector3(7.4, 0.16, 2.7)
	sc.mesh = scbm
	sc.material_override = mats["roof_genteng"]
	sc.position = Vector3(0.0, 3.42, 3.48)
	sc.rotation.x = 0.22
	g.add_child(sc)

	# Small hanging bedug drum on wooden frame on serambi corner
	var bed := Node3D.new()
	bed.position = Vector3(-2.35, 0.61, 3.25)
	g.add_child(bed)
	_add_box(bed, Vector3(0.10, 1.15, 0.10), Vector3(-0.35, 0.57, -0.35), mats["wood_dark"])
	_add_box(bed, Vector3(0.10, 1.15, 0.10), Vector3(0.35, 0.57, -0.35), mats["wood_dark"])
	_add_box(bed, Vector3(0.10, 1.15, 0.10), Vector3(-0.35, 0.57, 0.35), mats["wood_dark"])
	_add_box(bed, Vector3(0.10, 1.15, 0.10), Vector3(0.35, 0.57, 0.35), mats["wood_dark"])
	_add_cyl(bed, 0.30, 0.30, 0.88, Vector3(0.0, 0.90, 0.0), mats["wood_plank"], 12, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(bed, 0.29, 0.29, 0.04, Vector3(0.0, 0.90, 0.44), mats["bedug_skin"], 12, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(bed, 0.29, 0.29, 0.04, Vector3(0.0, 0.90, -0.44), mats["bedug_skin"], 12, Vector3(PI * 0.5, 0.0, 0.0))

	# Stone ablution (tempat wudhu) on the right side
	var wu := Node3D.new()
	wu.position = Vector3(4.35, 0.0, 1.15)
	g.add_child(wu)
	_add_foundation(wu, 1.65, 3.1, 0.22, mats["stone_foundation"])
	_add_box(wu, Vector3(0.24, 1.15, 2.95), Vector3(-0.68, 0.65, 0.0), mats["stone_foundation"])
	_add_box(wu, Vector3(1.15, 0.08, 2.8), Vector3(0.0, 0.20, 0.0), mats["wudhu_water"])
	for fz in [-0.85, 0.0, 0.85]:
		_add_cyl(wu, 0.03, 0.03, 0.28, Vector3(-0.46, 0.92, fz), mats["gold_brass"], 6, Vector3(0.0, 0.0, PI * 0.5))

	# Mushola signboard & warm porch lantern
	_add_signboard(g, 4.0, 0.88, Vector3(0.0, 3.92, 4.45), mats["mushola_sign"], mats["mushola_trim"], 0.0)
	_add_hanging_lamp(g, Vector3(0.0, 3.05, 3.55), Color(1.0, 0.82, 0.48), 11.5, ctx, true)

	_add_collider(ctx, x, z, 3.9, 3.6, g.rotation.y)


# ---------------------------------------------------------------------------
# 9. Gardu Pandang Bukit (2-tier wooden lookout tower)
# ---------------------------------------------------------------------------

static func _build_gardu_pandang(parent: Node3D, x: float, z: float, y: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "GarduPandangBukit"
	g.position = Vector3(x, y, z)
	# Face roughly toward valley center (-X, +Z)
	g.rotation.y = atan2(-4.0, 8.0)
	parent.add_child(g)

	# Deep stone foundation plinth
	_add_foundation(g, 5.2, 5.2, 0.26, mats["stone_foundation"])

	# 4 tall corner timber posts reaching upper deck roof
	for px in [-2.1, 2.1]:
		for pz in [-2.1, 2.1]:
			_add_box(g, Vector3(0.24, 6.25, 0.24), Vector3(px, 3.2, pz), mats["wood_dark"])
			_add_box(g, Vector3(0.46, 0.34, 0.46), Vector3(px, 0.38, pz), mats["stone_foundation"])

	# Tier 1 deck (lower platform with bench)
	_add_box(g, Vector3(4.6, 0.16, 4.6), Vector3(0.0, 0.68, 0.0), mats["wood_plank"])

	# Cross X-bracing between ground & tier 2
	for side_z in [-2.1, 2.1]:
		_add_box(g, Vector3(4.5, 0.12, 0.10), Vector3(0.0, 2.05, side_z), mats["wood_trim"], Vector3(0.0, 0.0, 0.56))
		_add_box(g, Vector3(4.5, 0.12, 0.10), Vector3(0.0, 2.05, side_z), mats["wood_trim"], Vector3(0.0, 0.0, -0.56))
	for side_x in [-2.1, 2.1]:
		_add_box(g, Vector3(0.10, 0.12, 4.5), Vector3(side_x, 2.05, 0.0), mats["wood_trim"], Vector3(0.56, 0.0, 0.0))
		_add_box(g, Vector3(0.10, 0.12, 4.5), Vector3(side_x, 2.05, 0.0), mats["wood_trim"], Vector3(-0.56, 0.0, 0.0))

	# Tier 2 upper viewing deck (~3.45m high!)
	_add_box(g, Vector3(5.0, 0.18, 5.0), Vector3(0.0, 3.45, 0.0), mats["wood_plank"])
	# Sturdy railings all around upper deck
	for rz in [-2.38, 2.38]:
		_add_box(g, Vector3(4.9, 0.10, 0.10), Vector3(0.0, 4.48, rz), mats["wood_trim"])
		_add_box(g, Vector3(4.9, 0.08, 0.08), Vector3(0.0, 4.02, rz), mats["bamboo"])
	for rx in [-2.38, 2.38]:
		_add_box(g, Vector3(0.10, 0.10, 4.9), Vector3(rx, 4.48, 0.0), mats["wood_trim"])
		_add_box(g, Vector3(0.08, 0.08, 4.9), Vector3(rx, 4.02, 0.0), mats["bamboo"])
	# Built-in upper bench along back rail
	_add_box(g, Vector3(3.6, 0.10, 0.45), Vector3(0.0, 3.96, -2.02), mats["wood_plank"])

	# Angled wooden stairs climbing from front-right up to tier 2
	for st_i in range(9):
		var t: float = float(st_i) / 8.0
		_add_box(g, Vector3(1.15, 0.10, 0.34), Vector3(0.0, 0.78 + t * 2.6, 3.55 - t * 2.4), mats["wood_plank"])
	for rail_x in [-0.62, 0.62]:
		_add_box(g, Vector3(0.09, 0.12, 3.65), Vector3(rail_x, 2.02, 2.35), mats["wood_dark"], Vector3(0.84, 0.0, 0.0))

	# Tier 2 shade pyramid terracotta roof
	_add_hip_roof(g, 5.8, 5.8, 1.75, 6.18, 0.0, mats)
	# Warm lookout lantern
	_add_hanging_lamp(g, Vector3(0.0, 5.65, 0.0), Color(1.0, 0.80, 0.42), 12.0, ctx, true)

	_add_collider(ctx, x, z, 2.4, 2.4, g.rotation.y)


# ---------------------------------------------------------------------------
# 10. Gapura Desa (Alas Entrance)
# ---------------------------------------------------------------------------

static func _build_gapura_alas(parent: Node3D, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	# Straddles ROAD_POLYLINES[0] between (44, -4) and (62, -10)
	var gx: float = 51.0
	var gz: float = -6.33
	var gy: float = TerrainData.get_height(gx, gz)
	var road_dir := Vector2(18.0, -6.0).normalized()
	var gate_rot: float = atan2(road_dir.x, road_dir.y)

	var g := Node3D.new()
	g.name = "GapuraAlas"
	g.position = Vector3(gx, gy, gz)
	g.rotation.y = gate_rot
	parent.add_child(g)

	# Twin brick-and-plaster pillars spaced 5.2m apart so player walks straight through
	for px in [-2.6, 2.6]:
		var p_node := Node3D.new()
		p_node.position = Vector3(px, 0.0, 0.0)
		g.add_child(p_node)
		_add_foundation(p_node, 1.25, 1.25, 0.55, mats["stone_foundation"])
		_add_box(p_node, Vector3(0.95, 3.25, 0.95), Vector3(0.0, 0.55 + 1.625, 0.0), mats["brick_well"])
		_add_box(p_node, Vector3(1.12, 0.24, 1.12), Vector3(0.0, 1.95, 0.0), mats["white_paint"])
		_add_box(p_node, Vector3(1.18, 0.24, 1.18), Vector3(0.0, 3.78, 0.0), mats["white_paint"])
		_add_hip_roof(p_node, 1.65, 1.65, 0.72, 3.90, 0.0, mats)

	# Overhead bamboo/timber crossbeam arch + small terracotta cap rooflet
	_add_box(g, Vector3(6.4, 0.34, 0.42), Vector3(0.0, 3.45, 0.0), mats["wood_dark"])
	_add_box(g, Vector3(5.6, 0.14, 0.28), Vector3(0.0, 3.12, 0.0), mats["bamboo"])
	_add_gable_roof(g, 6.8, 1.45, 0.58, 3.68, 0.25, mats, null)

	# Clear wooden alas_sign facing back toward village (-Z local)
	_add_signboard(g, 3.0, 0.85, Vector3(0.0, 3.38, -0.32), mats["alas_sign"], mats["wood_dark"], PI)


# ---------------------------------------------------------------------------
# 11. Neighbor Houses (joglo & kampung)
# ---------------------------------------------------------------------------

static func _build_neighbor_house(parent: Node3D, x: float, y: float, z: float, rot: float, style: String, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "Neighbor_%s" % style
	g.position = Vector3(x, y, z)
	g.rotation.y = rot
	parent.add_child(g)

	if style == "joglo":
		_add_foundation(g, 8.6, 7.6, 0.48, mats["stone_foundation"], 0.3)
		# Main dark teak & cream house body
		_add_box(g, Vector3(7.6, 2.85, 5.2), Vector3(0.0, 0.48 + 1.425, -0.8), mats["wood_plank"])
		_add_box(g, Vector3(7.72, 0.65, 5.32), Vector3(0.0, 0.80, -0.8), mats["stone_foundation"])
		# Open front pendopo porch
		_add_box(g, Vector3(7.8, 0.12, 2.4), Vector3(0.0, 0.50, 2.9), mats["concrete_tile"])
		for px in [-3.4, -1.25, 1.25, 3.4]:
			_add_box(g, Vector3(0.22, 2.55, 0.22), Vector3(px, 1.82, 3.85), mats["wood_dark"])
		# Door & glowing windows
		_add_box(g, Vector3(1.15, 2.05, 0.12), Vector3(0.0, 1.54, 1.82), mats["wood_dark"])
		_add_framed_window(g, 1.15, 1.10, Vector3(-2.35, 1.85, 1.82), 0.0, ctx.window_mat, mats["wood_dark"], true)
		_add_framed_window(g, 1.15, 1.10, Vector3(2.35, 1.85, 1.82), 0.0, ctx.window_mat, mats["wood_dark"], true)
		# Classic stepped Joglo roof!
		_add_hip_roof(g, 9.8, 9.0, 1.55, 3.12, 2.2, mats)
		_add_hip_roof(g, 4.4, 3.8, 1.95, 4.50, 1.3, mats)
		_add_potted_plant(g, Vector3(-3.0, 0.56, 3.4), mats, mats["flower_yellow"])
		_add_hanging_lamp(g, Vector3(0.0, 2.75, 2.8), Color(1.0, 0.78, 0.42), 9.0, ctx, false)
		_add_collider(ctx, x, z, 4.2, 3.6, rot)
	else:
		# Charming kampung gable house
		_add_foundation(g, 6.8, 5.8, 0.42, mats["stone_foundation"], 0.1)
		_add_box(g, Vector3(6.2, 2.8, 4.6), Vector3(0.0, 0.42 + 1.4, -0.2), mats["plaster_wall"])
		_add_box(g, Vector3(6.3, 0.55, 4.7), Vector3(0.0, 0.70, -0.2), mats["brick_well"])
		_add_box(g, Vector3(1.05, 1.95, 0.12), Vector3(0.0, 1.40, 2.12), mats["wood_plank"])
		_add_framed_window(g, 1.05, 1.05, Vector3(-1.9, 1.78, 2.12), 0.0, ctx.window_mat, mats["wood_dark"], true)
		_add_framed_window(g, 1.05, 1.05, Vector3(1.9, 1.78, 2.12), 0.0, ctx.window_mat, mats["wood_dark"], true)
		_add_gable_roof(g, 6.8, 5.2, 1.95, 3.22, 0.55, mats, mats["plaster_wall"])
		# Small front awning
		var aw := MeshInstance3D.new()
		var abm := BoxMesh.new()
		abm.size = Vector3(6.4, 0.14, 1.4)
		aw.mesh = abm
		aw.material_override = mats["roof_genteng"]
		aw.position = Vector3(0.0, 2.65, 2.72)
		aw.rotation.x = 0.25
		g.add_child(aw)
		_add_hanging_lamp(g, Vector3(0.0, 2.30, 2.55), Color(1.0, 0.78, 0.42), 8.5, ctx, false)
		_add_collider(ctx, x, z, 3.2, 2.6, rot)
