class_name ArchitectureBuilder
extends RefCounted

## Builds realistic 3D Indonesian village architecture, interactive location props,
## neighbor houses, soccer goals, village gate (gapura), and dynamic garden/shutter/flag hooks.
## Uses full PBR textures (dark_wood, concrete, corrugated_metal, mushola_dome, wrought_iron,
## plaster_wall, roof_genteng, brick_well, stone_foundation, bamboo, wood_plank, soil_tilled)
## with safe fallbacks and triplanar tiling so zero flat/stretched surfaces remain.
## Every structure sits on TerrainData.get_pad_height(id) with a stone foundation reaching -3.5m.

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

	var shared_win_mat := _make_window_mat(Color(0.20, 0.24, 0.30), Color(1.0, 0.78, 0.42), 0.16)
	var shared_school_win_mat := _make_window_mat(Color(0.24, 0.34, 0.40), Color(1.0, 0.88, 0.62), 0.08)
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

	var rumah_loc := _find_loc("rumah")
	if not rumah_loc.is_empty():
		_build_rumah_keluarga(root, float(rumah_loc.x), float(rumah_loc.z), TerrainData.get_pad_height("rumah"), ctx)

	var kebun_loc := _find_loc("kebun")
	var garden_slots: Array[Dictionary] = []
	if not kebun_loc.is_empty():
		garden_slots = _build_kebun_dan_sumur(root, float(kebun_loc.x), float(kebun_loc.z), TerrainData.get_pad_height("kebun"), ctx)

	var flag_node: Node3D = null
	var sekolah_loc := _find_loc("sekolah")
	if not sekolah_loc.is_empty():
		flag_node = _build_sekolah(root, float(sekolah_loc.x), float(sekolah_loc.z), TerrainData.get_pad_height("sekolah"), ctx)

	var warung_loc := _find_loc("warung")
	if not warung_loc.is_empty():
		_build_warung(root, float(warung_loc.x), float(warung_loc.z), TerrainData.get_pad_height("warung"), ctx)

	var ps_shutter: Node3D = null
	var ps_light: OmniLight3D = null
	var ps_loc := _find_loc("ps")
	if not ps_loc.is_empty():
		var ps_res := _build_rental_ps(root, float(ps_loc.x), float(ps_loc.z), TerrainData.get_pad_height("ps"), ctx)
		ps_shutter = ps_res.shutter
		ps_light = ps_res.light

	var pos_loc := _find_loc("posronda")
	if not pos_loc.is_empty():
		_build_pos_ronda(root, float(pos_loc.x), float(pos_loc.z), TerrainData.get_pad_height("posronda"), ctx)

	var lap_loc := _find_loc("lapangan")
	if not lap_loc.is_empty():
		_build_lapangan_goals(root, float(lap_loc.x), float(lap_loc.z), TerrainData.get_pad_height("lapangan"), ctx)

	var mush_loc := _find_loc("mushola")
	if not mush_loc.is_empty():
		_build_mushola(root, float(mush_loc.x), float(mush_loc.z), TerrainData.get_pad_height("mushola"), ctx)

	var bukit_loc := _find_loc("bukit")
	if not bukit_loc.is_empty():
		_build_gardu_pandang(root, float(bukit_loc.x), float(bukit_loc.z), TerrainData.get_pad_height("bukit"), ctx)

	_build_gapura_alas(root, ctx)

	# Micro-storytelling village yard props matching reference photo
	_build_kandang_ayam(root, -29.0, -19.2, ctx)
	_build_kandang_kambing(root, -15.5, -21.2, ctx)
	_build_depot_galon(root, -14.8, -10.8, ctx)
	_build_lapak_jalan(root, -3.2, -7.2, ctx)
	_build_batu_pijakan_dan_sepeda(root, ctx)

	for i in range(TerrainData.NEIGHBOR_HOUSES.size()):
		var nh: Dictionary = TerrainData.NEIGHBOR_HOUSES[i]
		var nh_y: float = TerrainData.get_pad_height("nh_%d" % i)
		_build_neighbor_house(root, float(nh.x), nh_y, float(nh.z), float(nh.rot), str(nh.style), ctx, i)

	var update_garden_cb := func(garden_dict: Dictionary) -> void:
		_apply_garden_state(garden_slots, garden_dict, m)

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
# PBR Material Preparation (Triplanar variants + crisp fallbacks)
# ---------------------------------------------------------------------------

static func _prepare_materials(mats: Dictionary) -> Dictionary:
	var out: Dictionary = {}

	# Base PBR materials from TexturesPBR (with safe fallback colors)
	var base_roof := _get_mat(mats, "roof_genteng", Color(0.62, 0.24, 0.14), 0.78)
	var base_plaster := _get_mat(mats, "plaster_wall", Color(0.91, 0.86, 0.74), 0.88)
	var base_brick := _get_mat(mats, "brick_well", Color(0.60, 0.26, 0.18), 0.86)
	var base_stone := _get_mat(mats, "stone_foundation", Color(0.46, 0.43, 0.39), 0.90)
	var base_wood := _get_mat(mats, "wood_plank", Color(0.46, 0.29, 0.15), 0.78)
	var base_dark_wood := _get_mat(mats, "dark_wood", Color(0.28, 0.17, 0.09), 0.68)
	var base_bamboo := _get_mat(mats, "bamboo", Color(0.60, 0.54, 0.25), 0.70)
	var base_concrete := _get_mat(mats, "concrete", Color(0.70, 0.69, 0.65), 0.88)
	var base_corrugated := _get_mat(mats, "corrugated_metal", Color(0.54, 0.58, 0.62), 0.42, 0.72)
	var base_dome := _get_mat(mats, "mushola_dome", Color(0.14, 0.48, 0.35), 0.30, 0.22)
	var base_iron := _get_mat(mats, "wrought_iron", Color(0.16, 0.17, 0.19), 0.46, 0.82)
	var base_soil := _get_mat(mats, "soil_tilled", Color(0.26, 0.17, 0.10), 0.96)
	var base_roof_blue := _get_mat(mats, "roof_blue", Color(0.18, 0.56, 0.88), 0.56, 0.12)
	var base_roof_green := _get_mat(mats, "roof_green", Color(0.15, 0.52, 0.30), 0.58, 0.08)
	var base_woven_bamboo := _get_mat(mats, "woven_bamboo", Color(0.68, 0.52, 0.28), 0.84)
	var base_thatched := _get_mat(mats, "thatched_roof", Color(0.58, 0.45, 0.24), 0.94)

	out["grass"] = _get_mat(mats, "grass", Color(0.24, 0.48, 0.19), 0.92)
	out["dirt_road"] = _get_mat(mats, "dirt_road", Color(0.84, 0.63, 0.42), 0.92)
	out["pitch_soccer"] = _get_mat(mats, "pitch_soccer", Color(0.20, 0.48, 0.18), 0.90)
	out["ps_sign"] = _get_mat(mats, "ps_sign", Color(0.12, 0.35, 0.88), 0.42)
	out["school_sign"] = _get_mat(mats, "school_sign", Color(0.15, 0.38, 0.22), 0.52)
	out["warung_sign"] = _get_mat(mats, "warung_sign", Color(0.84, 0.45, 0.14), 0.52)
	out["mushola_sign"] = _get_mat(mats, "mushola_sign", Color(0.14, 0.44, 0.30), 0.48)
	out["alas_sign"] = _get_mat(mats, "alas_sign", Color(0.36, 0.24, 0.12), 0.72)

	# Mature weathered Indonesian rural materials harmonizing with v0.7 semi-realistic environment
	out["roof_genteng"] = _tint_variant(base_roof, Color(0.92, 0.80, 0.72), 0.90, 0.0)
	out["roof_blue"] = _tint_variant(base_roof_blue, Color(0.76, 0.82, 0.88), 0.88, 0.0)
	out["roof_green"] = _tint_variant(base_roof_green, Color(0.78, 0.86, 0.76), 0.88, 0.0)
	out["thatched_roof"] = _tint_variant(base_thatched, Color(0.92, 0.86, 0.74), 0.96, 0.0)
	out["brick_well"] = _tint_variant(base_brick, Color(0.90, 0.82, 0.76), 0.92, 0.0)
	out["mushola_dome"] = _tint_variant(base_dome, Color(0.84, 0.92, 0.84), 0.56, 0.14)
	out["bamboo"] = _tint_variant(base_bamboo, Color(0.92, 0.88, 0.76), 0.88, 0.0)

	# Triplanar PBR variants with natural weathered tones
	out["roof_canopy"] = _tint_triplanar_variant(base_roof, Color(0.92, 0.80, 0.72), Vector3(0.45, 0.45, 0.45), 0.90)
	out["roof_blue_canopy"] = _tint_triplanar_variant(base_roof_blue, Color(0.76, 0.82, 0.88), Vector3(0.45, 0.45, 0.45), 0.88)
	out["roof_green_canopy"] = _tint_triplanar_variant(base_roof_green, Color(0.78, 0.86, 0.76), Vector3(0.45, 0.45, 0.45), 0.88)
	out["woven_bamboo"] = _tint_triplanar_variant(base_woven_bamboo, Color(0.92, 0.86, 0.74), Vector3(0.68, 0.68, 0.68), 0.90)
	out["thatched_canopy"] = _tint_triplanar_variant(base_thatched, Color(0.92, 0.86, 0.74), Vector3(0.55, 0.55, 0.55), 0.96)
	out["plaster_wall"] = _tint_triplanar_variant(base_plaster, Color(0.94, 0.90, 0.82), Vector3(0.34, 0.34, 0.34), 0.92)
	out["brick_wall"] = _tint_triplanar_variant(base_brick, Color(0.90, 0.82, 0.76), Vector3(0.42, 0.42, 0.42), 0.92)
	out["stone_foundation"] = _tint_triplanar_variant(base_stone, Color(0.84, 0.82, 0.78), Vector3(0.44, 0.44, 0.44), 0.94)
	out["step_stone"] = _tint_triplanar_variant(base_stone, Color(1.16, 1.12, 1.00), Vector3(0.85, 0.85, 0.85), 0.92)
	out["wood_plank"] = _tint_triplanar_variant(base_wood, Color(0.90, 0.82, 0.74), Vector3(0.55, 0.55, 0.55), 0.90)
	out["wood_dark"] = _tint_triplanar_variant(base_dark_wood, Color(0.92, 0.82, 0.76), Vector3(0.65, 0.65, 0.65), 0.90)
	out["wood_trim"] = _tint_triplanar_variant(base_dark_wood, Color(1.08, 0.98, 0.88), Vector3(0.75, 0.75, 0.75), 0.90)
	out["concrete"] = _tint_triplanar_variant(base_concrete, Color(0.88, 0.86, 0.80), Vector3(0.32, 0.32, 0.32), 0.92)
	out["concrete_tile"] = _tint_triplanar_variant(base_concrete, Color(0.98, 0.94, 0.86), Vector3(0.52, 0.52, 0.52), 0.88)
	out["white_paint"] = _tint_triplanar_variant(base_plaster, Color(0.96, 0.94, 0.88), Vector3(0.55, 0.55, 0.55), 0.88)
	out["school_green"] = _tint_triplanar_variant(base_plaster, Color(0.18, 0.38, 0.26), Vector3(0.45, 0.45, 0.45), 0.88)
	out["mushola_trim"] = _tint_triplanar_variant(base_plaster, Color(0.20, 0.46, 0.34), Vector3(0.45, 0.45, 0.45), 0.88)
	out["blue_wall"] = _tint_triplanar_variant(base_plaster, Color(0.72, 0.80, 0.86), Vector3(0.36, 0.36, 0.36), 0.90)
	out["shutter_metal"] = _tint_variant(base_corrugated, Color(0.88, 0.90, 0.92), 0.64, 0.44)
	out["corrugated_silver"] = _tint_variant(base_corrugated, Color(0.92, 0.94, 0.98), 0.60, 0.46)
	out["blue_canopy"] = _tint_variant(base_corrugated, Color(0.22, 0.48, 0.78), 0.66, 0.22)
	out["metal_dark"] = _tint_triplanar_variant(base_iron, Color(0.92, 0.90, 0.94), Vector3(1.1, 1.1, 1.1), 0.70)
	out["ridge_clay"] = _tint_triplanar_variant(base_roof, Color(0.78, 0.64, 0.54), Vector3(0.85, 0.85, 0.85), 0.90)
	out["ridge_blue"] = _tint_triplanar_variant(base_roof_blue, Color(0.72, 0.78, 0.86), Vector3(0.85, 0.85, 0.85), 0.86)
	out["ridge_green"] = _tint_triplanar_variant(base_roof_green, Color(0.72, 0.84, 0.74), Vector3(0.85, 0.85, 0.85), 0.86)
	out["soil_tilled"] = _triplanar_variant(base_soil, Vector3(0.75, 0.75, 0.75))
	out["shutter_green"] = _tint_triplanar_variant(base_dark_wood, Color(0.26, 0.48, 0.36), Vector3(0.95, 0.95, 0.95), 0.88)
	out["shutter_teak"] = _tint_triplanar_variant(base_dark_wood, Color(0.84, 0.70, 0.58), Vector3(0.95, 0.95, 0.95), 0.88)
	out["chalkboard"] = _tint_triplanar_variant(base_concrete, Color(0.14, 0.20, 0.18), Vector3(1.0, 1.0, 1.0), 0.92)
	out["terracotta_pot"] = _tint_triplanar_variant(base_roof, Color(0.94, 0.80, 0.68), Vector3(1.2, 1.2, 1.2), 0.88)
	out["tikar_mat"] = _tint_triplanar_variant(base_bamboo, Color(1.02, 0.92, 0.70), Vector3(1.4, 1.4, 1.4), 0.92)

	# Striped canvas awnings (weathered warm cotton)
	out["awning_red_white"] = _make_striped_awning_mat(Color(0.74, 0.20, 0.18), Color(0.92, 0.88, 0.80))
	out["awning_blue_white"] = _make_striped_awning_mat(Color(0.18, 0.42, 0.72), Color(0.92, 0.90, 0.82))

	# Small prop & accent materials
	out["bike_teal"] = _make_color_mat(Color(0.12, 0.64, 0.62), 0.26, 0.68)
	out["bike_chrome"] = _make_color_mat(Color(0.86, 0.88, 0.90), 0.20, 0.90)
	out["bike_tire"] = _make_color_mat(Color(0.12, 0.12, 0.14), 0.86, 0.05)
	out["hay_yellow"] = _make_color_mat(Color(0.88, 0.72, 0.26), 0.94)
	out["drum_blue"] = _make_color_mat(Color(0.10, 0.44, 0.86), 0.34, 0.22)
	out["gold_brass"] = _make_color_mat(Color(0.88, 0.70, 0.24), 0.24, 0.88)
	out["smoke_mat"] = _make_smoke_material()
	out["leaf_green"] = _make_color_mat(Color(0.20, 0.50, 0.18), 0.78)
	out["leaf_bright"] = _make_color_mat(Color(0.32, 0.66, 0.20), 0.74)
	out["chili_red"] = _make_color_mat(Color(0.88, 0.14, 0.12), 0.34)
	out["sawi_green"] = _make_color_mat(Color(0.36, 0.74, 0.22), 0.62)
	out["flower_pink"] = _make_color_mat(Color(0.92, 0.30, 0.44), 0.62)
	out["flower_yellow"] = _make_color_mat(Color(0.96, 0.80, 0.18), 0.58)
	out["rope"] = _make_color_mat(Color(0.66, 0.54, 0.34), 0.92)
	out["galon_blue"] = _make_color_mat(Color(0.24, 0.62, 0.96, 0.80), 0.12, 0.06)
	out["galon_blue"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["water_well"] = _make_color_mat(Color(0.08, 0.36, 0.46, 0.88), 0.06, 0.14)
	out["water_well"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["crt_glow"] = _make_window_mat(Color(0.18, 0.54, 0.98), Color(0.24, 0.70, 1.0), 2.6)
	out["dark_interior"] = _make_color_mat(Color(0.06, 0.06, 0.09), 0.96)
	out["flag_red"] = _make_color_mat(Color(0.84, 0.11, 0.12), 0.76)
	out["flag_red"].cull_mode = BaseMaterial3D.CULL_DISABLED
	out["flag_white"] = _make_color_mat(Color(0.97, 0.97, 0.95), 0.76)
	out["flag_white"].cull_mode = BaseMaterial3D.CULL_DISABLED
	out["goal_net"] = _make_net_material()
	out["jar_glass"] = _make_color_mat(Color(0.86, 0.94, 0.97, 0.56), 0.10, 0.05)
	out["jar_glass"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["kerupuk"] = _make_color_mat(Color(0.94, 0.85, 0.60), 0.78)
	out["bedug_skin"] = _make_color_mat(Color(0.82, 0.70, 0.50), 0.72)
	out["wudhu_water"] = _make_color_mat(Color(0.20, 0.58, 0.74, 0.70), 0.08, 0.10)
	out["wudhu_water"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out["stool_red"] = _make_color_mat(Color(0.82, 0.18, 0.16), 0.36)
	out["stool_blue"] = _make_color_mat(Color(0.14, 0.40, 0.82), 0.36)
	out["watering_can"] = _make_color_mat(Color(0.22, 0.58, 0.42), 0.34, 0.42)
	out["poster_1"] = _make_color_mat(Color(0.92, 0.34, 0.18), 0.55)
	out["poster_2"] = _make_color_mat(Color(0.96, 0.78, 0.20), 0.55)
	out["clothes_colors"] = [
		_make_color_mat(Color(0.88, 0.20, 0.20), 0.84),
		_make_color_mat(Color(0.16, 0.54, 0.90), 0.84),
		_make_color_mat(Color(0.96, 0.78, 0.14), 0.84),
		_make_color_mat(Color(0.96, 0.95, 0.92), 0.84),
		_make_color_mat(Color(0.24, 0.72, 0.36), 0.84),
	]
	out["sachet_colors"] = [
		_make_color_mat(Color(0.92, 0.20, 0.16), 0.42),
		_make_color_mat(Color(0.96, 0.76, 0.12), 0.42),
		_make_color_mat(Color(0.18, 0.68, 0.28), 0.42),
		_make_color_mat(Color(0.18, 0.44, 0.90), 0.42),
		_make_color_mat(Color(0.92, 0.44, 0.12), 0.42),
		_make_color_mat(Color(0.76, 0.22, 0.74), 0.42),
	]
	return out


static func _triplanar_variant(src: StandardMaterial3D, scale_vec: Vector3) -> StandardMaterial3D:
	var dup := src.duplicate() as StandardMaterial3D
	dup.uv1_triplanar = true
	dup.uv1_triplanar_sharpness = 4.0
	dup.uv1_scale = scale_vec
	return dup


static func _tint_triplanar_variant(src: StandardMaterial3D, tint: Color, scale_vec: Vector3, rough_override: float = -1.0) -> StandardMaterial3D:
	var dup := _triplanar_variant(src, scale_vec)
	dup.albedo_color = tint
	if rough_override >= 0.0:
		dup.roughness = rough_override
	return dup


static func _tint_variant(src: StandardMaterial3D, tint: Color, rough_override: float = -1.0, metal_override: float = -1.0) -> StandardMaterial3D:
	var dup := src.duplicate() as StandardMaterial3D
	dup.albedo_color = tint
	if rough_override >= 0.0:
		dup.roughness = rough_override
	if metal_override >= 0.0:
		dup.metallic = metal_override
	return dup


static func _get_mat(mats: Dictionary, key: String, fallback_col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	if mats.has(key) and mats[key] is StandardMaterial3D:
		return mats[key] as StandardMaterial3D
	return _make_color_mat(fallback_col, rough, metal)


static func _make_color_mat(col: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.roughness = rough
	sm.metallic = metal
	return sm


static func _make_window_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = albedo
	sm.roughness = 0.16
	sm.metallic = 0.14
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
				img.set_pixel(x, y, Color(0.96, 0.96, 0.94, 0.76))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sm.alpha_scissor_threshold = 0.35
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.roughness = 0.85
	sm.uv1_scale = Vector3(3.0, 2.0, 1.0)
	return sm


static func _make_striped_awning_mat(col_a: Color, col_b: Color) -> StandardMaterial3D:
	var w: int = 128
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var stripe: int = (x / 16) % 2
			var base: Color = col_a if stripe == 0 else col_b
			var seam: float = 0.90 if (x % 16 == 0 or x % 16 == 15) else 1.0
			var edge_shade: float = lerpf(1.04, 0.86, float(y) / float(h))
			img.set_pixel(x, y, Color(base.r * seam * edge_shade, base.g * seam * edge_shade, base.b * seam * edge_shade, 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.roughness = 0.82
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.uv1_scale = Vector3(2.0, 1.0, 1.0)
	return sm


static func _make_smoke_material() -> StandardMaterial3D:
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half + 0.5) / half
			var dy: float = (float(y) - half + 0.5) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - r, 0.0, 1.0), 1.7) * 0.52
			img.set_pixel(x, y, Color(0.95, 0.95, 0.97, a))
	var tex := ImageTexture.create_from_image(img)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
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


static func _add_sloped_canopy(parent: Node3D, width: float, depth: float, pos: Vector3, tilt_x: float, roof_mat: Material, trim_mat: Material, rafter_count: int = 4) -> void:
	var cg := Node3D.new()
	cg.position = pos
	cg.rotation.x = tilt_x
	parent.add_child(cg)
	_add_box(cg, Vector3(width, 0.14, depth), Vector3.ZERO, roof_mat)
	# Front & side fascia boards (lisplang)
	_add_box(cg, Vector3(width + 0.08, 0.18, 0.08), Vector3(0.0, -0.02, depth * 0.5), trim_mat)
	_add_box(cg, Vector3(0.08, 0.16, depth), Vector3(-width * 0.5, -0.02, 0.0), trim_mat)
	_add_box(cg, Vector3(0.08, 0.16, depth), Vector3(width * 0.5, -0.02, 0.0), trim_mat)
	# Exposed wooden rafters underneath
	if rafter_count >= 2:
		for i in range(rafter_count):
			var t: float = float(i) / float(rafter_count - 1)
			var rx: float = lerpf(-width * 0.44, width * 0.44, t)
			_add_box(cg, Vector3(0.09, 0.10, depth - 0.12), Vector3(rx, -0.10, 0.0), trim_mat)


static func _add_scalloped_valance(parent: Node3D, width: float, pos: Vector3, mat: Material, scallops: int = 10) -> void:
	var vg := Node3D.new()
	vg.position = pos
	parent.add_child(vg)
	var step_w: float = width / float(scallops)
	for i in range(scallops):
		var sx: float = -width * 0.5 + (float(i) + 0.5) * step_w
		var tab := _add_cyl(vg, step_w * 0.48, step_w * 0.48, 0.04, Vector3(sx, -0.10, 0.0), mat, 10, Vector3(PI * 0.5, 0.0, 0.0))
		tab.scale = Vector3(1.0, 1.0, 0.85)
	_add_box(vg, Vector3(width, 0.14, 0.04), Vector3(0.0, -0.02, 0.0), mat)


static func _add_splayed_stool(parent: Node3D, pos: Vector3, mat: Material) -> void:
	var sg := Node3D.new()
	sg.position = pos
	parent.add_child(sg)
	_add_cyl(sg, 0.18, 0.19, 0.045, Vector3(0.0, 0.42, 0.0), mat, 10)
	for lx in [-0.11, 0.11]:
		for lz in [-0.11, 0.11]:
			_add_cyl(sg, 0.022, 0.018, 0.44, Vector3(lx * 1.15, 0.21, lz * 1.15), mat, 6, Vector3(signf(lz) * 0.12, 0.0, -signf(lx) * 0.12))


static func _add_gable_roof(
	parent: Node3D,
	width: float,
	depth: float,
	peak_h: float,
	base_y: float,
	overhang: float,
	mats: Dictionary,
	wall_mat: Material = null,
	roof_mat_override: Material = null,
	ridge_mat_override: Material = null
) -> void:
	var r_mat: Material = roof_mat_override if roof_mat_override != null else mats["roof_genteng"]
	var rg_mat: Material = ridge_mat_override if ridge_mat_override != null else mats["ridge_clay"]
	var hw: float = width * 0.5 + overhang
	var hd: float = depth * 0.5 + overhang
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var fl := Vector3(-hw, base_y, hd)
	var fr := Vector3(hw, base_y, hd)
	var rl := Vector3(-hw, base_y + peak_h, 0.0)
	var rr := Vector3(hw, base_y + peak_h, 0.0)
	var uv_x: float = hw * 0.65
	var uv_y: float = sqrt(hd * hd + peak_h * peak_h) * 0.65
	_tri(st, fl, rl, fr, Vector2(0, uv_y), Vector2(0, 0), Vector2(uv_x, uv_y))
	_tri(st, fr, rl, rr, Vector2(uv_x, uv_y), Vector2(0, 0), Vector2(uv_x, 0))

	var bl := Vector3(-hw, base_y, -hd)
	var br := Vector3(hw, base_y, -hd)
	_tri(st, br, rr, bl, Vector2(0, uv_y), Vector2(0, 0), Vector2(uv_x, uv_y))
	_tri(st, bl, rr, rl, Vector2(uv_x, uv_y), Vector2(0, 0), Vector2(uv_x, 0))

	_tri(st, fl, fr, bl, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
	_tri(st, fr, br, bl, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

	st.generate_normals()
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = st.commit()
	roof_mi.material_override = r_mat
	parent.add_child(roof_mi)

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
		for sgn in [-1.0, 1.0]:
			_add_box(parent, Vector3(0.08, 0.34, 0.68), Vector3(sgn * (g_hw + 0.03), base_y + peak_h * 0.42, 0.0), mats["wood_dark"])

	_add_box(parent, Vector3(hw * 2.0 + 0.14, 0.22, 0.30), Vector3(0.0, base_y + peak_h + 0.06, 0.0), rg_mat)
	# Sculpted ridge finials (mahkota nok wuwungan)
	for sgn in [-1.0, 1.0]:
		_add_cyl(parent, 0.06, 0.15, 0.34, Vector3(sgn * (hw + 0.02), base_y + peak_h + 0.24, 0.0), rg_mat, 8)
		_add_sphere(parent, 0.08, Vector3(sgn * (hw + 0.02), base_y + peak_h + 0.44, 0.0), rg_mat, Vector3.ONE, 8)
	_add_box(parent, Vector3(hw * 2.0 + 0.08, 0.20, 0.09), Vector3(0.0, base_y - 0.04, hd), mats["wood_dark"])
	_add_box(parent, Vector3(hw * 2.0 + 0.08, 0.20, 0.09), Vector3(0.0, base_y - 0.04, -hd), mats["wood_dark"])
	# Exposed rafter tails (ujung kasau) lining both eaves
	var r_count: int = maxi(4, int(width / 1.15))
	for ri in range(r_count):
		var rx: float = lerpf(-hw + 0.35, hw - 0.35, float(ri) / float(maxi(1, r_count - 1)))
		_add_box(parent, Vector3(0.09, 0.11, 0.34), Vector3(rx, base_y - 0.06, hd - 0.14), mats["wood_trim"], Vector3(0.28, 0.0, 0.0))
		_add_box(parent, Vector3(0.09, 0.11, 0.34), Vector3(rx, base_y - 0.06, -hd + 0.14), mats["wood_trim"], Vector3(-0.28, 0.0, 0.0))


static func _add_hip_roof(
	parent: Node3D,
	width: float,
	depth: float,
	peak_h: float,
	base_y: float,
	ridge_len: float,
	mats: Dictionary,
	roof_mat_override: Material = null,
	ridge_mat_override: Material = null
) -> void:
	var r_mat: Material = roof_mat_override if roof_mat_override != null else mats["roof_genteng"]
	var rg_mat: Material = ridge_mat_override if ridge_mat_override != null else mats["ridge_clay"]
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

	var sx: float = hw * 0.60
	var sy: float = sqrt(hd * hd + peak_h * peak_h) * 0.60
	_tri(st, fl, rl, fr, Vector2(0, sy), Vector2(0.15 * sx, 0), Vector2(sx, sy))
	_tri(st, fr, rl, rr, Vector2(sx, sy), Vector2(0.15 * sx, 0), Vector2(0.85 * sx, 0))
	_tri(st, br, rr, bl, Vector2(0, sy), Vector2(0.15 * sx, 0), Vector2(sx, sy))
	_tri(st, bl, rr, rl, Vector2(sx, sy), Vector2(0.15 * sx, 0), Vector2(0.85 * sx, 0))
	_tri(st, bl, rl, fl, Vector2(0, sy), Vector2(sx * 0.35, 0), Vector2(sx * 0.7, sy))
	_tri(st, fr, rr, br, Vector2(0, sy), Vector2(sx * 0.35, 0), Vector2(sx * 0.7, sy))
	_tri(st, fl, fr, bl, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
	_tri(st, fr, br, bl, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = r_mat
	parent.add_child(mi)

	if ridge_len > 0.15:
		_add_box(parent, Vector3(ridge_len + 0.18, 0.20, 0.28), Vector3(0.0, base_y + peak_h + 0.05, 0.0), rg_mat)
		for sgn in [-1.0, 1.0]:
			_add_cyl(parent, 0.055, 0.14, 0.28, Vector3(sgn * hr, base_y + peak_h + 0.22, 0.0), rg_mat, 8)
			_add_sphere(parent, 0.075, Vector3(sgn * hr, base_y + peak_h + 0.38, 0.0), rg_mat, Vector3.ONE, 8)
	else:
		_add_cyl(parent, 0.06, 0.26, 0.42, Vector3(0.0, base_y + peak_h + 0.18, 0.0), rg_mat, 8)
		_add_sphere(parent, 0.09, Vector3(0.0, base_y + peak_h + 0.42, 0.0), rg_mat, Vector3.ONE, 8)
	_add_hip_rib(parent, fl, rl, rg_mat)
	_add_hip_rib(parent, fr, rr, rg_mat)
	_add_hip_rib(parent, bl, rl, rg_mat)
	_add_hip_rib(parent, br, rr, rg_mat)

	_add_box(parent, Vector3(width + 0.08, 0.18, 0.09), Vector3(0.0, base_y - 0.03, hd), mats["wood_dark"])
	_add_box(parent, Vector3(width + 0.08, 0.18, 0.09), Vector3(0.0, base_y - 0.03, -hd), mats["wood_dark"])
	_add_box(parent, Vector3(0.09, 0.18, depth + 0.08), Vector3(-hw, base_y - 0.03, 0.0), mats["wood_dark"])
	_add_box(parent, Vector3(0.09, 0.18, depth + 0.08), Vector3(hw, base_y - 0.03, 0.0), mats["wood_dark"])
	# Exposed rafter tails (ujung kasau) around all 4 eaves
	var rx_n: int = maxi(4, int(width / 1.25))
	for ri in range(rx_n):
		var rx: float = lerpf(-hw + 0.45, hw - 0.45, float(ri) / float(maxi(1, rx_n - 1)))
		_add_box(parent, Vector3(0.08, 0.10, 0.30), Vector3(rx, base_y - 0.06, hd - 0.13), mats["wood_trim"], Vector3(0.24, 0.0, 0.0))
		_add_box(parent, Vector3(0.08, 0.10, 0.30), Vector3(rx, base_y - 0.06, -hd + 0.13), mats["wood_trim"], Vector3(-0.24, 0.0, 0.0))
	var rz_n: int = maxi(3, int(depth / 1.35))
	for ri in range(rz_n):
		var rz: float = lerpf(-hd + 0.45, hd - 0.45, float(ri) / float(maxi(1, rz_n - 1)))
		_add_box(parent, Vector3(0.30, 0.10, 0.08), Vector3(-hw + 0.13, base_y - 0.06, rz), mats["wood_trim"], Vector3(0.0, 0.0, -0.24))
		_add_box(parent, Vector3(0.30, 0.10, 0.08), Vector3(hw - 0.13, base_y - 0.06, rz), mats["wood_trim"], Vector3(0.0, 0.0, 0.24))


static func _add_lathe_mesh(parent: Node3D, profile: Array[Vector2], pos: Vector3, mat: Material, segs: int = 14) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size() - 1):
		var r0: float = profile[i].x
		var y0: float = profile[i].y
		var r1: float = profile[i + 1].x
		var y1: float = profile[i + 1].y
		var v0: float = float(i) / float(maxi(1, profile.size() - 1))
		var v1: float = float(i + 1) / float(maxi(1, profile.size() - 1))
		for j in range(segs):
			var a0: float = float(j) / float(segs) * TAU
			var a1: float = float(j + 1) / float(segs) * TAU
			var u0: float = float(j) / float(segs)
			var u1: float = float(j + 1) / float(segs)
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			_tri(st, p10, p01, p00, Vector2(u1, v0), Vector2(u0, v1), Vector2(u0, v0))
			_tri(st, p11, p01, p10, Vector2(u1, v1), Vector2(u0, v1), Vector2(u1, v0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_hip_rib(parent: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	var diff := b - a
	var length: float = diff.length()
	if length < 0.2:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.13, length)
	mi.mesh = bm
	mi.material_override = mat
	var mid := (a + b) * 0.5 + Vector3.UP * 0.05
	mi.position = mid
	var up := Vector3.UP
	var fwd := diff.normalized()
	var right := up.cross(fwd).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	var real_up := fwd.cross(right).normalized()
	mi.basis = Basis(right, real_up, fwd)
	parent.add_child(mi)


static func _add_signboard(parent: Node3D, w: float, h: float, pos: Vector3, mat: Material, border_mat: Material, rot_y: float = 0.0) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	_add_box(g, Vector3(w + 0.20, h + 0.20, 0.11), Vector3.ZERO, border_mat)
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	face.mesh = qm
	face.material_override = mat
	face.position = Vector3(0.0, 0.0, 0.065)
	g.add_child(face)
	return g


static func _add_framed_window(
	parent: Node3D,
	w: float,
	h: float,
	pos: Vector3,
	rot_y: float,
	win_mat: Material,
	frame_mat: Material,
	iron_mat: Material,
	has_bars: bool = true,
	shutter_mat: Material = null,
	hood_mat: Material = null
) -> void:
	var wg := Node3D.new()
	wg.position = pos
	wg.rotation.y = rot_y
	parent.add_child(wg)
	# Glass pane
	_add_box(wg, Vector3(w, h, 0.06), Vector3.ZERO, win_mat)
	# Thick wooden frame + projecting sill
	_add_box(wg, Vector3(w + 0.18, 0.11, 0.16), Vector3(0.0, h * 0.5 + 0.03, 0.03), frame_mat)
	_add_box(wg, Vector3(w + 0.28, 0.13, 0.24), Vector3(0.0, -h * 0.5 - 0.04, 0.06), frame_mat)
	_add_box(wg, Vector3(0.10, h + 0.10, 0.16), Vector3(-w * 0.5 - 0.03, 0.0, 0.03), frame_mat)
	_add_box(wg, Vector3(0.10, h + 0.10, 0.16), Vector3(w * 0.5 + 0.03, 0.0, 0.03), frame_mat)
	# Wooden cross mullions
	_add_box(wg, Vector3(0.045, h, 0.10), Vector3.ZERO, frame_mat)
	_add_box(wg, Vector3(w, 0.045, 0.10), Vector3.ZERO, frame_mat)
	# Wrought-iron security bars (teralis)
	if has_bars:
		for bx in [-w * 0.28, 0.0, w * 0.28]:
			_add_cyl(wg, 0.015, 0.015, h, Vector3(bx, 0.0, 0.055), iron_mat, 6)
	# Optional open louvered wooden shutters (daun jendela krepyak + iron strap hinges!)
	if shutter_mat != null:
		var sw: float = w * 0.36
		for sgn in [-1.0, 1.0]:
			var sx_sh: float = sgn * (w * 0.5 + sw * 0.5 + 0.08)
			_add_box(wg, Vector3(sw, h + 0.04, 0.055), Vector3(sx_sh, 0.0, 0.08), shutter_mat)
			for slat_i in range(5):
				var sy_s: float = lerpf(-0.36, 0.36, float(slat_i) / 4.0) * h
				_add_box(wg, Vector3(sw - 0.06, 0.038, 0.075), Vector3(sx_sh, sy_s, 0.088), frame_mat, Vector3(0.28, 0.0, 0.0))
			for hy in [-0.30 * h, 0.30 * h]:
				_add_box(wg, Vector3(0.11, 0.042, 0.095), Vector3(sgn * (w * 0.5 + 0.07), hy, 0.082), iron_mat)
	# Optional small rain hood / awning (topi jendela)
	if hood_mat != null:
		_add_box(wg, Vector3(w + 0.52, 0.08, 0.42), Vector3(0.0, h * 0.5 + 0.18, 0.18), hood_mat, Vector3(0.28, 0.0, 0.0))


static func _add_hanging_lamp(parent: Node3D, pos: Vector3, light_color: Color, range_m: float, ctx: Dictionary, with_omni: bool = true) -> void:
	var mats: Dictionary = ctx.mats
	_add_cyl(parent, 0.016, 0.016, 0.28, pos + Vector3(0.0, 0.22, 0.0), mats["metal_dark"], 6)
	# Flared lathe-profiled conical enamel bell shade (double-sided)
	var shade_mat := (mats["metal_dark"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shade_prof: Array[Vector2] = [
		Vector2(0.26, 0.0),
		Vector2(0.24, 0.025),
		Vector2(0.15, 0.085),
		Vector2(0.08, 0.145),
		Vector2(0.04, 0.19),
	]
	_add_lathe_mesh(parent, shade_prof, pos + Vector3(0.0, 0.01, 0.0), shade_mat, 12)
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
	# Curved lathe-profiled terracotta flower pot!
	var pot_prof: Array[Vector2] = [
		Vector2(0.14, 0.0),
		Vector2(0.18, 0.08),
		Vector2(0.24, 0.22),
		Vector2(0.25, 0.30),
		Vector2(0.28, 0.33),
		Vector2(0.27, 0.38),
		Vector2(0.21, 0.38),
	]
	_add_lathe_mesh(parent, pot_prof, pos, mats["terracotta_pot"], 12)
	_add_cyl(parent, 0.22, 0.22, 0.04, pos + Vector3(0.0, 0.35, 0.0), mats["soil_tilled"], 10)
	_add_sphere(parent, 0.20, pos + Vector3(0.0, 0.52, 0.0), mats["leaf_green"], Vector3(1.12, 0.80, 1.12), 10)
	_add_sphere(parent, 0.14, pos + Vector3(0.12, 0.62, 0.08), mats["leaf_bright"], Vector3.ONE, 8)
	_add_sphere(parent, 0.12, pos + Vector3(-0.11, 0.58, -0.06), mats["leaf_green"], Vector3.ONE, 8)
	for foff in [Vector3(-0.08, 0.68, 0.10), Vector3(0.12, 0.61, -0.09), Vector3(0.02, 0.72, -0.02)]:
		_add_sphere(parent, 0.068, pos + foff, flower_mat, Vector3(1.1, 0.65, 1.1), 7)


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
		_add_cyl(parent, 0.048, 0.058, 1.40, Vector3(wx - parent.position.x, gy + 0.44, wz - parent.position.z), mats["bamboo"], 7)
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
		for ry in [0.42, 0.84]:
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

	_add_foundation(g, 8.2, 7.6, 0.48, mats["stone_foundation"], 0.45)

	# Main plaster body + stone wainscoting + corner pilasters
	_add_box(g, Vector3(7.6, 3.1, 5.4), Vector3(0.0, 0.48 + 1.55, -0.5), mats["plaster_wall"])
	_add_box(g, Vector3(7.76, 0.60, 5.56), Vector3(0.0, 0.48 + 0.30, -0.5), mats["stone_foundation"])
	_add_box(g, Vector3(7.84, 0.09, 5.64), Vector3(0.0, 1.10, -0.5), mats["concrete"])
	for cx in [-3.80, 3.80]:
		for cz in [-3.18, 2.18]:
			_add_box(g, Vector3(0.24, 3.14, 0.24), Vector3(cx, 2.04, cz), mats["concrete"])

	# Front wooden porch (teras) + concrete edge trim + stone steps
	_add_box(g, Vector3(7.8, 0.14, 2.3), Vector3(0.0, 0.50, 3.15), mats["wood_plank"])
	_add_box(g, Vector3(7.88, 0.16, 0.12), Vector3(0.0, 0.49, 4.30), mats["concrete"])
	_add_box(g, Vector3(2.4, 0.28, 0.72), Vector3(0.0, 0.28, 4.55), mats["stone_foundation"])
	_add_box(g, Vector3(2.5, 0.08, 0.78), Vector3(0.0, 0.42, 4.55), mats["concrete"])
	_add_box(g, Vector3(2.6, 0.18, 0.65), Vector3(0.0, 0.09, 5.10), mats["stone_foundation"])

	# Carved dark teak porch pillars + concrete plinths + railings
	for px in [-3.5, -1.35, 1.35, 3.5]:
		_add_box(g, Vector3(0.28, 0.32, 0.28), Vector3(px, 0.68, 4.10), mats["stone_foundation"])
		_add_box(g, Vector3(0.32, 0.08, 0.32), Vector3(px, 0.85, 4.10), mats["concrete"])
		_add_box(g, Vector3(0.16, 2.35, 0.16), Vector3(px, 2.02, 4.10), mats["wood_dark"])
	_add_box(g, Vector3(2.05, 0.10, 0.12), Vector3(-2.42, 1.24, 4.10), mats["wood_dark"])
	_add_box(g, Vector3(2.05, 0.10, 0.12), Vector3(2.42, 1.24, 4.10), mats["wood_dark"])
	for rx in [-3.1, -2.7, -2.3, -1.9, 1.9, 2.3, 2.7, 3.1]:
		_add_box(g, Vector3(0.06, 0.66, 0.06), Vector3(rx, 0.88, 4.10), mats["wood_plank"])

	# Framed teak paneled front door + transom vent
	_add_box(g, Vector3(1.26, 2.32, 0.14), Vector3(0.0, 1.66, 2.21), mats["wood_dark"])
	_add_box(g, Vector3(0.98, 2.06, 0.16), Vector3(0.0, 1.56, 2.23), mats["wood_plank"])
	_add_box(g, Vector3(0.32, 0.72, 0.18), Vector3(-0.22, 2.05, 2.24), mats["wood_dark"])
	_add_box(g, Vector3(0.32, 0.72, 0.18), Vector3(0.22, 2.05, 2.24), mats["wood_dark"])
	_add_box(g, Vector3(0.32, 0.72, 0.18), Vector3(-0.22, 1.12, 2.24), mats["wood_dark"])
	_add_box(g, Vector3(0.32, 0.72, 0.18), Vector3(0.22, 1.12, 2.24), mats["wood_dark"])
	_add_box(g, Vector3(1.06, 0.24, 0.12), Vector3(0.0, 2.72, 2.22), ctx.window_mat)
	_add_sphere(g, 0.045, Vector3(0.35, 1.48, 2.33), mats["gold_brass"], Vector3.ONE, 6)

	# Framed glowing windows with wrought-iron teralis, shutters & hoods
	_add_framed_window(g, 1.32, 1.22, Vector3(-2.35, 1.95, 2.22), 0.0, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_teak"], null)
	_add_framed_window(g, 1.32, 1.22, Vector3(2.35, 1.95, 2.22), 0.0, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_teak"], null)
	_add_framed_window(g, 1.15, 1.10, Vector3(-3.82, 1.95, -0.5), -PI * 0.5, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_teak"], mats["roof_canopy"])
	_add_framed_window(g, 1.15, 1.10, Vector3(3.82, 1.95, -0.5), PI * 0.5, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_teak"], mats["roof_canopy"])

	# Layered Hip/Limas terracotta main roof + raftered porch canopy
	var roof_node := Node3D.new()
	roof_node.position = Vector3(0.0, 0.0, -0.5)
	g.add_child(roof_node)
	_add_hip_roof(roof_node, 9.2, 6.8, 2.55, 3.55, 3.6, mats)
	_add_sloped_canopy(g, 8.6, 2.85, Vector3(0.0, 3.22, 3.35), 0.24, mats["roof_canopy"], mats["wood_dark"], 5)

	# White-brick chimney on back-left roof slope + wispy animated smoke (CPUParticles3D)
	var ch_pos := Vector3(-2.45, 5.25, -1.65)
	_add_box(g, Vector3(0.76, 1.55, 0.76), ch_pos, mats["white_paint"])
	_add_box(g, Vector3(0.92, 0.16, 0.92), ch_pos + Vector3(0.0, 0.80, 0.0), mats["ridge_clay"])
	_add_box(g, Vector3(0.56, 0.12, 0.56), ch_pos + Vector3(0.0, 0.90, 0.0), mats["dark_interior"])
	var smoke := CPUParticles3D.new()
	smoke.name = "ChimneySmoke"
	smoke.position = ch_pos + Vector3(0.0, 1.02, 0.0)
	smoke.amount = 14
	smoke.lifetime = 3.4
	smoke.preprocess = 1.6
	smoke.direction = Vector3(0.28, 1.0, 0.12)
	smoke.spread = 18.0
	smoke.initial_velocity_min = 0.65
	smoke.initial_velocity_max = 1.15
	smoke.gravity = Vector3(0.18, 0.22, 0.08)
	smoke.scale_amount_min = 0.35
	smoke.scale_amount_max = 1.05
	var sq := QuadMesh.new()
	sq.size = Vector2(0.85, 0.85)
	sq.material = mats["smoke_mat"]
	smoke.mesh = sq
	var grad := Gradient.new()
	grad.add_point(0.0, Color(0.96, 0.95, 0.94, 0.0))
	grad.add_point(0.22, Color(0.96, 0.95, 0.94, 0.55))
	grad.add_point(0.75, Color(0.92, 0.92, 0.95, 0.28))
	grad.add_point(1.0, Color(0.92, 0.92, 0.95, 0.0))
	smoke.color_ramp = grad
	g.add_child(smoke)

	# Colorful flower pots on porch & flanking stone steps
	_add_potted_plant(g, Vector3(-3.1, 0.56, 3.65), mats, mats["flower_pink"])
	_add_potted_plant(g, Vector3(3.1, 0.56, 3.65), mats, mats["flower_yellow"])
	_add_potted_plant(g, Vector3(-1.35, 0.56, 3.65), mats, mats["flower_pink"])
	_add_potted_plant(g, Vector3(1.55, 0.10, 4.95), mats, mats["flower_yellow"])
	_add_potted_plant(g, Vector3(-1.55, 0.10, 4.95), mats, mats["flower_pink"])

	# Porch gutter pipe (talang air pipa) + vertical downspout on corner
	_add_cyl(g, 0.055, 0.055, 8.65, Vector3(0.0, 2.86, 4.78), mats["metal_dark"], 8, Vector3(0.0, 0.0, PI * 0.5))
	_add_cyl(g, 0.045, 0.045, 2.85, Vector3(3.96, 1.48, 2.18), mats["metal_dark"], 8)

	# 2 cozy rattan/wood porch chairs + small round tea table with teapot & cup!
	var ptable := Node3D.new()
	ptable.position = Vector3(2.35, 0.57, 3.12)
	g.add_child(ptable)
	_add_cyl(ptable, 0.34, 0.34, 0.05, Vector3(0.0, 0.54, 0.0), mats["wood_dark"], 12)
	_add_cyl(ptable, 0.05, 0.08, 0.54, Vector3(0.0, 0.27, 0.0), mats["wood_trim"], 8)
	_add_cyl(ptable, 0.22, 0.24, 0.04, Vector3(0.0, 0.02, 0.0), mats["wood_dark"], 10)
	_add_sphere(ptable, 0.09, Vector3(-0.08, 0.63, 0.0), mats["terracotta_pot"], Vector3(1.1, 0.9, 1.1), 8)
	_add_cyl(ptable, 0.04, 0.035, 0.07, Vector3(0.11, 0.60, 0.06), mats["white_paint"], 8)
	for sgn in [-1.0, 1.0]:
		var ch := Node3D.new()
		ch.position = Vector3(sgn * 0.72, 0.0, 0.05)
		ch.rotation.y = -sgn * 1.25
		ptable.add_child(ch)
		_add_box(ch, Vector3(0.46, 0.06, 0.44), Vector3(0.0, 0.38, 0.0), mats["woven_bamboo"])
		_add_box(ch, Vector3(0.46, 0.44, 0.06), Vector3(0.0, 0.62, -0.20), mats["woven_bamboo"], Vector3(-0.14, 0.0, 0.0))
		for lx in [-0.18, 0.18]:
			for lz in [-0.16, 0.16]:
				_add_cyl(ch, 0.025, 0.022, 0.38, Vector3(lx, 0.19, lz), mats["wood_dark"], 6)

	# Clothesline (jemuran baju warna-warni) beside west wall
	var jl := Node3D.new()
	jl.position = Vector3(-5.6, 0.0, 0.4)
	g.add_child(jl)
	_add_cyl(jl, 0.045, 0.055, 1.85, Vector3(0.0, 0.72, -1.4), mats["bamboo"], 7)
	_add_cyl(jl, 0.045, 0.055, 1.85, Vector3(0.0, 0.72, 1.4), mats["bamboo"], 7)
	_add_cyl(jl, 0.015, 0.015, 2.85, Vector3(0.0, 1.50, 0.0), mats["rope"], 6, Vector3(PI * 0.5, 0.0, 0.0))
	var clothes_cols: Array = mats["clothes_colors"]
	for i in range(5):
		var cz: float = -1.04 + float(i) * 0.52
		_add_box(jl, Vector3(0.05, 0.58, 0.38), Vector3(0.0, 1.19, cz), clothes_cols[i % clothes_cols.size()])

	_add_hanging_lamp(g, Vector3(0.0, 2.95, 3.35), Color(1.0, 0.78, 0.42), 10.5, ctx, true)

	# Bamboo fence framing the unified family yard (rumah + kandang ayam + side edges)
	_add_bamboo_fence(g, -31.4, -20.8, -17.6, -20.8, y, mats)
	_add_bamboo_fence(g, -31.4, -20.8, -31.4, -9.2, y, mats)
	_add_bamboo_fence(g, -31.4, -9.2, -24.4, -9.2, y, mats)
	_add_bamboo_fence(g, -19.8, -9.2, -17.2, -9.2, y, mats)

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

	var garden_slots: Array[Dictionary] = []
	for b in range(3):
		var bz: float = -2.2 + float(b) * 2.2
		var bx: float = -1.6
		var bed := Node3D.new()
		bed.position = Vector3(bx, 0.0, bz)
		g.add_child(bed)
		_add_foundation(bed, 4.2, 1.45, 0.22, mats["stone_foundation"])
		_add_box(bed, Vector3(4.2, 0.28, 0.14), Vector3(0.0, 0.22, 0.66), mats["wood_plank"])
		_add_box(bed, Vector3(4.2, 0.28, 0.14), Vector3(0.0, 0.22, -0.66), mats["wood_plank"])
		_add_box(bed, Vector3(0.14, 0.28, 1.32), Vector3(-2.03, 0.22, 0.0), mats["wood_plank"])
		_add_box(bed, Vector3(0.14, 0.28, 1.32), Vector3(2.03, 0.22, 0.0), mats["wood_plank"])
		# Corner dark-wood stakes
		for sx_c in [-2.05, 2.05]:
			for sz_c in [-0.68, 0.68]:
				_add_box(bed, Vector3(0.10, 0.36, 0.10), Vector3(sx_c, 0.24, sz_c), mats["wood_dark"])
		# Tilled soil bed with raised furrow ridges
		_add_box(bed, Vector3(3.92, 0.12, 1.18), Vector3(0.0, 0.24, 0.0), mats["soil_tilled"])
		_add_box(bed, Vector3(3.75, 0.06, 0.36), Vector3(0.0, 0.30, -0.26), mats["soil_tilled"])
		_add_box(bed, Vector3(3.75, 0.06, 0.36), Vector3(0.0, 0.30, 0.26), mats["soil_tilled"])

		for s in range(2):
			var sx: float = -0.95 + float(s) * 1.9
			var slot_root := Node3D.new()
			slot_root.position = Vector3(sx, 0.31, 0.0)
			bed.add_child(slot_root)
			garden_slots.append({"root": slot_root, "built_key": ""})

	# Watering can prop beside bed 1
	var wc := Node3D.new()
	wc.position = Vector3(1.1, 0.0, 2.2)
	wc.rotation.y = -0.6
	g.add_child(wc)
	_add_cyl(wc, 0.16, 0.17, 0.28, Vector3(0.0, 0.14, 0.0), mats["watering_can"], 10)
	_add_cyl(wc, 0.025, 0.035, 0.28, Vector3(0.20, 0.20, 0.0), mats["watering_can"], 6, Vector3(0.0, 0.0, -0.85))
	_add_box(wc, Vector3(0.04, 0.20, 0.10), Vector3(-0.19, 0.18, 0.0), mats["metal_dark"])

	# Round brick well (Sumur Bata Bulat)
	var w := Node3D.new()
	w.name = "SumurBata"
	w.position = Vector3(3.2, 0.0, -0.6)
	g.add_child(w)

	_add_cyl(w, 1.50, 1.60, 0.16 - FOUNDATION_DEPTH, Vector3(0.0, FOUNDATION_DEPTH + (0.16 - FOUNDATION_DEPTH) * 0.5, 0.0), mats["stone_foundation"], 16)
	# Concrete wet splash apron ring
	_add_cyl(w, 1.62, 1.68, 0.06, Vector3(0.0, 0.16, 0.0), mats["concrete"], 16)

	var wall_mesh := _make_hollow_cyl(0.95, 0.72, 1.05, 18)
	var wall_mi := MeshInstance3D.new()
	wall_mi.mesh = wall_mesh
	wall_mi.material_override = mats["brick_well"]
	wall_mi.position = Vector3(0.0, 0.12, 0.0)
	w.add_child(wall_mi)

	var lip_mesh := _make_hollow_cyl(1.08, 0.68, 0.18, 18)
	var lip_mi := MeshInstance3D.new()
	lip_mi.mesh = lip_mesh
	lip_mi.material_override = mats["concrete"]
	lip_mi.position = Vector3(0.0, 1.15, 0.0)
	w.add_child(lip_mi)

	_add_cyl(w, 0.71, 0.71, 0.06, Vector3(0.0, 0.72, 0.0), mats["water_well"], 16)

	for px in [-0.98, 0.98]:
		_add_box(w, Vector3(0.15, 2.38, 0.15), Vector3(px, 1.55, 0.0), mats["wood_dark"])
		_add_box(w, Vector3(0.09, 0.68, 0.09), Vector3(px * 0.80, 2.32, 0.0), mats["wood_trim"], Vector3(0.0, 0.0, -signf(px) * 0.72))

	_add_gable_roof(w, 2.35, 1.95, 0.88, 2.55, 0.35, mats, null)

	# Rotary wooden windlass crank (kerek kayu putar) + coiled rope spool!
	_add_cyl(w, 0.045, 0.045, 2.26, Vector3(0.08, 2.18, 0.0), mats["wood_dark"], 8, Vector3(0.0, 0.0, PI * 0.5))
	_add_cyl(w, 0.13, 0.13, 0.62, Vector3(0.0, 2.18, 0.0), mats["rope"], 12, Vector3(0.0, 0.0, PI * 0.5))
	for sx_f in [-0.33, 0.33]:
		_add_cyl(w, 0.18, 0.18, 0.05, Vector3(sx_f, 2.18, 0.0), mats["wood_dark"], 12, Vector3(0.0, 0.0, PI * 0.5))
	# Crank arm & wooden grip handle on right side
	_add_box(w, Vector3(0.05, 0.36, 0.06), Vector3(1.20, 2.34, 0.0), mats["metal_dark"])
	_add_cyl(w, 0.032, 0.032, 0.24, Vector3(1.32, 2.50, 0.0), mats["wood_trim"], 8, Vector3(0.0, 0.0, PI * 0.5))
	# Rope hanging down to bucket + iron-hooped bucket with arched handle!
	_add_cyl(w, 0.016, 0.016, 0.62, Vector3(0.0, 1.84, 0.0), mats["rope"], 6)
	_add_cyl(w, 0.21, 0.16, 0.34, Vector3(0.0, 1.24, 0.0), mats["wood_plank"], 10)
	_add_cyl(w, 0.20, 0.20, 0.032, Vector3(0.0, 1.36, 0.0), mats["metal_dark"], 10)
	_add_cyl(w, 0.18, 0.18, 0.032, Vector3(0.0, 1.15, 0.0), mats["metal_dark"], 10)
	var bh_tm := TorusMesh.new()
	bh_tm.inner_radius = 0.17; bh_tm.outer_radius = 0.195; bh_tm.rings = 14; bh_tm.ring_segments = 6
	var bh_mi := MeshInstance3D.new()
	bh_mi.mesh = bh_tm; bh_mi.material_override = mats["metal_dark"]
	bh_mi.position = Vector3(0.0, 1.38, 0.0); bh_mi.rotation.x = PI * 0.5; bh_mi.scale = Vector3(1.0, 1.0, 0.85)
	w.add_child(bh_mi)

	# Gerobak dorong drum air biru + spare bucket beside the well!
	var cart := Node3D.new()
	cart.name = "GerobakDrumAir"
	cart.position = Vector3(2.85, 0.12, 1.85)
	cart.rotation.y = 0.42
	g.add_child(cart)
	_add_box(cart, Vector3(0.95, 0.08, 1.15), Vector3(0.0, 0.36, 0.0), mats["wood_plank"])
	for hx in [-0.40, 0.40]:
		_add_box(cart, Vector3(0.07, 0.08, 1.85), Vector3(hx, 0.36, 0.25), mats["wood_dark"])
		_add_box(cart, Vector3(0.06, 0.32, 0.06), Vector3(hx, 0.18, 0.65), mats["wood_dark"])
	for wx in [-0.54, 0.54]:
		_add_cyl(cart, 0.28, 0.28, 0.08, Vector3(wx, 0.28, -0.18), mats["bike_tire"], 12, Vector3(0.0, 0.0, PI * 0.5))
		_add_cyl(cart, 0.16, 0.16, 0.10, Vector3(wx, 0.28, -0.18), mats["wood_dark"], 8, Vector3(0.0, 0.0, PI * 0.5))
	# Strapped blue water drum
	_add_cyl(cart, 0.32, 0.32, 0.86, Vector3(0.0, 0.82, -0.05), mats["drum_blue"], 14)
	_add_cyl(cart, 0.33, 0.33, 0.04, Vector3(0.0, 0.58, -0.05), mats["metal_dark"], 14)
	_add_cyl(cart, 0.33, 0.33, 0.04, Vector3(0.0, 1.06, -0.05), mats["metal_dark"], 14)
	# Spare wooden water bucket on ground next to well apron
	_add_cyl(w, 0.20, 0.15, 0.32, Vector3(-1.35, 0.32, 0.92), mats["wood_plank"], 10)
	_add_cyl(w, 0.19, 0.19, 0.03, Vector3(-1.35, 0.42, 0.92), mats["metal_dark"], 10)

	_add_bamboo_fence(g, x - 4.4, z - 4.2, x + 5.2, z - 4.2, y, mats)
	_add_bamboo_fence(g, x - 4.4, z - 4.2, x - 4.4, z + 3.4, y, mats)
	_add_bamboo_fence(g, x + 5.2, z - 4.2, x + 5.2, z + 2.8, y, mats)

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

		var o00 := Vector3(c0 * outer_r, 0.0, s0 * outer_r)
		var o10 := Vector3(c1 * outer_r, 0.0, s1 * outer_r)
		var o01 := Vector3(c0 * outer_r, height, s0 * outer_r)
		var o11 := Vector3(c1 * outer_r, height, s1 * outer_r)
		_tri(st, o10, o01, o00, Vector2(u1, 0), Vector2(u0, 1), Vector2(u0, 0))
		_tri(st, o11, o01, o10, Vector2(u1, 1), Vector2(u0, 1), Vector2(u1, 0))

		var i00 := Vector3(c0 * inner_r, 0.0, s0 * inner_r)
		var i10 := Vector3(c1 * inner_r, 0.0, s1 * inner_r)
		var i01 := Vector3(c0 * inner_r, height, s0 * inner_r)
		var i11 := Vector3(c1 * inner_r, height, s1 * inner_r)
		_tri(st, i00, i01, i10, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 0))
		_tri(st, i10, i01, i11, Vector2(u1, 0), Vector2(u0, 1), Vector2(u1, 1))

		_tri(st, i01, i11, o01, Vector2(u0, 0), Vector2(u1, 0), Vector2(u0, 0.4))
		_tri(st, o01, i11, o11, Vector2(u0, 0.4), Vector2(u1, 0), Vector2(u1, 0.4))

	st.generate_normals()
	return st.commit()


static func _apply_garden_state(slots: Array[Dictionary], garden_dict: Dictionary, mats: Dictionary) -> void:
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
				_add_cyl(root, 0.02, 0.025, 0.22, Vector3(px, 0.11, pz), mats["leaf_bright"], 6)
				_add_sphere(root, 0.08, Vector3(px + 0.05, 0.22, pz), mats["leaf_bright"], Vector3(1.2, 0.45, 0.7), 6)
				_add_sphere(root, 0.07, Vector3(px - 0.05, 0.20, pz), mats["leaf_green"], Vector3(1.2, 0.45, 0.7), 6)
			elif stg == 2:
				_add_cyl(root, 0.03, 0.04, 0.40, Vector3(px, 0.20, pz), mats["leaf_green"], 6)
				_add_sphere(root, 0.22, Vector3(px, 0.36, pz), mats["leaf_green"], Vector3(1.05, 0.9, 1.05), 7)
				_add_sphere(root, 0.16, Vector3(px + 0.08, 0.48, pz - 0.06), mats["leaf_bright"], Vector3.ONE, 7)
			else:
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

	_add_foundation(g, 18.4, 8.2, 0.52, mats["stone_foundation"], -0.2)

	_add_box(g, Vector3(17.8, 3.6, 5.8), Vector3(0.0, 0.52 + 1.8, -1.2), mats["plaster_wall"])
	_add_box(g, Vector3(17.92, 1.15, 5.92), Vector3(0.0, 0.52 + 0.575, -1.2), mats["school_green"])
	_add_box(g, Vector3(18.02, 0.09, 6.02), Vector3(0.0, 1.70, -1.2), mats["concrete"])

	# Serambi corridor floor with textured concrete tiles + wide steps
	_add_box(g, Vector3(18.0, 0.14, 2.5), Vector3(0.0, 0.54, 2.85), mats["concrete_tile"])
	_add_box(g, Vector3(3.4, 0.28, 0.8), Vector3(0.0, 0.30, 4.35), mats["concrete"])
	_add_box(g, Vector3(3.6, 0.16, 0.7), Vector3(0.0, 0.08, 4.95), mats["concrete"])

	var pillar_xs: Array[float] = [-8.4, -5.8, -3.2, -1.5, 1.5, 3.2, 5.8, 8.4]
	for px in pillar_xs:
		_add_box(g, Vector3(0.34, 0.32, 0.34), Vector3(px, 0.72, 3.92), mats["school_green"])
		_add_box(g, Vector3(0.24, 2.85, 0.24), Vector3(px, 2.28, 3.92), mats["white_paint"])
		_add_box(g, Vector3(0.32, 0.12, 0.32), Vector3(px, 3.68, 3.92), mats["concrete"])
	for seg in [[-7.1, 2.4], [-4.5, 2.4], [-2.35, 1.5], [2.35, 1.5], [4.5, 2.4], [7.1, 2.4]]:
		_add_box(g, Vector3(float(seg[1]), 0.80, 0.18), Vector3(float(seg[0]), 0.96, 3.92), mats["plaster_wall"])
		_add_box(g, Vector3(float(seg[1]) + 0.08, 0.11, 0.24), Vector3(float(seg[0]), 1.38, 3.92), mats["school_green"])

	# Entrance planter pots
	_add_potted_plant(g, Vector3(-2.1, 0.10, 4.55), mats, mats["flower_yellow"])
	_add_potted_plant(g, Vector3(2.1, 0.10, 4.55), mats, mats["flower_pink"])

	# Framed double doors
	_add_box(g, Vector3(2.02, 2.48, 0.14), Vector3(0.0, 1.78, 1.72), mats["wood_dark"])
	_add_box(g, Vector3(0.84, 2.26, 0.16), Vector3(-0.44, 1.72, 1.74), mats["school_green"])
	_add_box(g, Vector3(0.84, 2.26, 0.16), Vector3(0.44, 1.72, 1.74), mats["school_green"])
	_add_sphere(g, 0.045, Vector3(-0.10, 1.62, 1.84), mats["gold_brass"], Vector3.ONE, 6)
	_add_sphere(g, 0.045, Vector3(0.10, 1.62, 1.84), mats["gold_brass"], Vector3.ONE, 6)

	# 6 large framed classroom windows
	for wx in [-7.1, -4.5, -2.25, 2.25, 4.5, 7.1]:
		_add_framed_window(g, 1.52, 1.55, Vector3(wx, 2.42, 1.72), 0.0, ctx.school_window_mat, mats["white_paint"], mats["metal_dark"], false, mats["shutter_green"], null)

	# School brass hanging bell (lonceng sekolah)
	_add_cyl(g, 0.014, 0.014, 0.25, Vector3(-1.32, 3.22, 3.55), mats["metal_dark"], 6)
	_add_cyl(g, 0.06, 0.14, 0.22, Vector3(-1.32, 3.00, 3.55), mats["gold_brass"], 10)

	# Main terracotta gable roof + raftered corridor awning
	var main_roof := Node3D.new()
	main_roof.position = Vector3(0.0, 0.0, -1.2)
	g.add_child(main_roof)
	_add_gable_roof(main_roof, 18.6, 6.4, 2.75, 4.10, 0.65, mats, mats["plaster_wall"])
	_add_sloped_canopy(g, 19.2, 3.15, Vector3(0.0, 3.75, 2.95), 0.22, mats["roof_canopy"], mats["wood_dark"], 9)
	_add_cyl(g, 0.055, 0.055, 19.25, Vector3(0.0, 3.38, 4.54), mats["metal_dark"], 8, Vector3(0.0, 0.0, PI * 0.5))
	for dx_p in [-9.05, 9.05]:
		_add_cyl(g, 0.045, 0.045, 3.35, Vector3(dx_p, 1.72, 1.72), mats["metal_dark"], 8)

	_add_signboard(g, 4.8, 1.0, Vector3(0.0, 4.30, 4.05), mats["school_sign"], mats["white_paint"], 0.0)

	# Concrete ceremony courtyard (halaman upacara)
	_add_box(g, Vector3(15.6, 0.12, 6.6), Vector3(0.0, 0.02, 8.2), mats["concrete"])
	_add_box(g, Vector3(15.9, 0.14, 0.22), Vector3(0.0, 0.04, 11.45), mats["white_paint"])

	# Flagpole + Merah Putih flag
	var pole_pos := Vector3(-5.0, 0.08, 8.0)
	_add_box(g, Vector3(1.18, 0.34, 1.18), pole_pos + Vector3(0.0, 0.17, 0.0), mats["concrete"])
	_add_box(g, Vector3(0.76, 0.46, 0.76), pole_pos + Vector3(0.0, 0.50, 0.0), mats["school_green"])
	_add_cyl(g, 0.045, 0.075, 7.6, pole_pos + Vector3(0.0, 4.2, 0.0), mats["white_paint"], 10)
	_add_cyl(g, 0.08, 0.08, 0.12, pole_pos + Vector3(0.0, 0.76, 0.0), mats["metal_dark"], 8)
	_add_sphere(g, 0.10, pole_pos + Vector3(0.0, 8.05, 0.0), mats["gold_brass"], Vector3.ONE, 8)

	var flag_node := Node3D.new()
	flag_node.name = "MerahPutihFlag"
	flag_node.position = pole_pos + Vector3(0.05, 7.45, 0.0)
	g.add_child(flag_node)
	_add_box(flag_node, Vector3(1.85, 0.52, 0.03), Vector3(0.925, 0.26, 0.0), mats["flag_red"])
	_add_box(flag_node, Vector3(1.85, 0.52, 0.03), Vector3(0.925, -0.26, 0.0), mats["flag_white"])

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
	g.rotation.y = PI
	parent.add_child(g)

	_add_foundation(g, 6.2, 4.8, 0.36, mats["stone_foundation"], 0.1)

	_add_box(g, Vector3(5.6, 2.65, 0.22), Vector3(0.0, 0.36 + 1.325, -1.75), mats["wood_plank"])
	_add_box(g, Vector3(0.22, 2.65, 3.5), Vector3(-2.70, 0.36 + 1.325, -0.10), mats["wood_plank"])
	_add_box(g, Vector3(0.22, 2.65, 3.5), Vector3(2.70, 0.36 + 1.325, -0.10), mats["wood_plank"])
	_add_box(g, Vector3(5.4, 0.96, 0.22), Vector3(0.0, 0.36 + 0.48, 1.55), mats["plaster_wall"])
	_add_box(g, Vector3(5.46, 0.24, 0.26), Vector3(0.0, 0.48, 1.55), mats["brick_wall"])
	_add_box(g, Vector3(5.65, 0.11, 0.72), Vector3(0.0, 1.36, 1.62), mats["wood_dark"])

	_add_box(g, Vector3(5.2, 2.4, 0.1), Vector3(0.0, 1.56, -1.62), mats["wood_dark"])
	for sy in [1.15, 1.85]:
		_add_box(g, Vector3(4.8, 0.08, 0.42), Vector3(0.0, sy, -1.35), mats["wood_plank"])
	var jar_lids: Array = mats["sachet_colors"]
	for j in range(5):
		var jx: float = -1.8 + float(j) * 0.9
		_add_cyl(g, 0.18, 0.18, 0.40, Vector3(jx, 2.09, -1.30), mats["jar_glass"], 10)
		_add_cyl(g, 0.13, 0.13, 0.24, Vector3(jx, 2.03, -1.30), mats["kerupuk"], 8)
		_add_cyl(g, 0.19, 0.19, 0.07, Vector3(jx, 2.31, -1.30), jar_lids[j % jar_lids.size()], 10)
	for k in range(2):
		var kx: float = -1.85 + float(k) * 0.52
		_add_cyl(g, 0.17, 0.17, 0.38, Vector3(kx, 1.60, 1.62), mats["jar_glass"], 10)
		_add_cyl(g, 0.18, 0.18, 0.06, Vector3(kx, 1.81, 1.62), jar_lids[(k + 2) % jar_lids.size()], 10)

	# Hanging rentengan sachets
	var sachet_cols: Array = mats["sachet_colors"]
	for col_i in range(7):
		var sx: float = -1.65 + float(col_i) * 0.58
		for row_i in range(4):
			var sy: float = 2.52 - float(row_i) * 0.23
			_add_box(g, Vector3(0.18, 0.19, 0.04), Vector3(sx, sy, 1.72), sachet_cols[(col_i + row_i) % sachet_cols.size()])

	# Menu chalkboard hanging beside right post
	_add_box(g, Vector3(0.76, 0.98, 0.08), Vector3(2.55, 1.82, 1.88), mats["wood_dark"])
	_add_box(g, Vector3(0.64, 0.84, 0.10), Vector3(2.55, 1.82, 1.89), mats["chalkboard"])

	_add_gable_roof(g, 6.0, 4.2, 1.65, 3.00, 0.55, mats, mats["wood_plank"], mats["roof_blue"], mats["ridge_blue"])
	_add_sloped_canopy(g, 6.6, 1.98, Vector3(0.0, 2.75, 2.38), 0.28, mats["awning_red_white"], mats["wood_dark"], 5)
	_add_scalloped_valance(g, 6.5, Vector3(0.0, 2.45, 3.32), mats["awning_red_white"], 11)
	_add_splayed_stool(g, Vector3(2.2, 0.02, 2.65), mats["stool_red"])
	for px in [-2.65, 2.65]:
		_add_box(g, Vector3(0.13, 2.45, 0.13), Vector3(px, 1.56, 3.12), mats["wood_dark"])
		_add_box(g, Vector3(0.24, 0.26, 0.24), Vector3(px, 0.20, 3.12), mats["stone_foundation"])

	_add_signboard(g, 3.8, 0.85, Vector3(0.0, 3.22, 2.65), mats["warung_sign"], mats["wood_dark"], 0.0)

	# Long wooden bench outside
	_add_box(g, Vector3(2.8, 0.09, 0.42), Vector3(0.0, 0.48, 2.65), mats["wood_plank"])
	_add_box(g, Vector3(0.12, 0.46, 0.36), Vector3(-1.1, 0.23, 2.65), mats["wood_dark"])
	_add_box(g, Vector3(0.12, 0.46, 0.36), Vector3(1.1, 0.23, 2.65), mats["wood_dark"])

	# Aqua galons & wooden crates
	_add_cyl(g, 0.19, 0.19, 0.46, Vector3(3.32, 0.23, 0.4), mats["galon_blue"], 10)
	_add_cyl(g, 0.06, 0.09, 0.12, Vector3(3.32, 0.50, 0.4), mats["blue_canopy"], 8)
	_add_cyl(g, 0.19, 0.19, 0.46, Vector3(3.32, 0.23, -0.15), mats["galon_blue"], 10)
	_add_cyl(g, 0.06, 0.09, 0.12, Vector3(3.32, 0.50, -0.15), mats["blue_canopy"], 8)
	_add_box(g, Vector3(0.68, 0.45, 0.52), Vector3(-3.32, 0.225, 0.2), mats["wood_plank"])
	_add_box(g, Vector3(0.58, 0.38, 0.44), Vector3(-3.32, 0.64, 0.2), mats["wood_trim"], Vector3(0.0, 0.22, 0.0))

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
	g.rotation.y = PI
	parent.add_child(g)

	_add_foundation(g, 6.2, 5.2, 0.36, mats["stone_foundation"], 0.0)

	_add_box(g, Vector3(5.8, 3.05, 0.28), Vector3(0.0, 0.36 + 1.525, -2.1), mats["blue_wall"])
	_add_box(g, Vector3(0.32, 3.05, 4.5), Vector3(-2.74, 0.36 + 1.525, 0.0), mats["blue_wall"])
	_add_box(g, Vector3(0.32, 3.05, 4.5), Vector3(2.74, 0.36 + 1.525, 0.0), mats["blue_wall"])
	_add_box(g, Vector3(5.8, 0.68, 0.36), Vector3(0.0, 3.08, 2.08), mats["concrete"])
	_add_box(g, Vector3(0.65, 2.40, 0.32), Vector3(-2.42, 1.56, 2.08), mats["blue_wall"])
	_add_box(g, Vector3(0.65, 2.40, 0.32), Vector3(2.42, 1.56, 2.08), mats["blue_wall"])
	# Game posters on pilasters
	_add_box(g, Vector3(0.42, 0.62, 0.04), Vector3(-2.42, 1.75, 2.26), mats["poster_1"])
	_add_box(g, Vector3(0.42, 0.62, 0.04), Vector3(2.42, 1.75, 2.26), mats["poster_2"])
	# AC outdoor unit on side wall
	_add_box(g, Vector3(0.32, 0.52, 0.72), Vector3(3.04, 2.25, -0.5), mats["concrete"])
	_add_cyl(g, 0.20, 0.20, 0.04, Vector3(3.21, 2.25, -0.5), mats["metal_dark"], 10, Vector3(0.0, 0.0, PI * 0.5))

	# Dark interior recess
	_add_box(g, Vector3(5.1, 2.8, 3.8), Vector3(0.0, 1.76, -0.15), mats["dark_interior"])

	# Interior TV rack & 2 glowing CRT TVs
	_add_box(g, Vector3(4.2, 0.62, 0.65), Vector3(0.0, 0.67, -1.45), mats["wood_dark"])
	for tx in [-1.15, 1.15]:
		_add_box(g, Vector3(0.88, 0.72, 0.62), Vector3(tx, 1.34, -1.45), mats["metal_dark"])
		_add_box(g, Vector3(0.72, 0.54, 0.05), Vector3(tx, 1.36, -1.12), mats["crt_glow"])
		_add_box(g, Vector3(0.34, 0.08, 0.24), Vector3(tx + 0.58, 1.02, -1.32), mats["shutter_metal"])
	_add_splayed_stool(g, Vector3(-1.15, 0.36, 0.35), mats["stool_red"])
	_add_splayed_stool(g, Vector3(1.15, 0.36, 0.35), mats["stool_blue"])

	# Wrought-iron shutter guide rails
	_add_box(g, Vector3(0.08, 2.42, 0.14), Vector3(-2.10, 1.56, 2.12), mats["metal_dark"])
	_add_box(g, Vector3(0.08, 2.42, 0.14), Vector3(2.10, 1.56, 2.12), mats["metal_dark"])

	# Rolling door logam (corrugated_metal PBR shutter, pivoted at TOP y=2.74!)
	var shutter := Node3D.new()
	shutter.name = "PSShutter"
	shutter.position = Vector3(0.0, 2.74, 2.06)
	g.add_child(shutter)
	_add_box(shutter, Vector3(4.18, 2.38, 0.06), Vector3(0.0, -1.19, 0.0), mats["shutter_metal"])
	# Bottom iron handle bar
	_add_box(shutter, Vector3(4.20, 0.10, 0.12), Vector3(0.0, -2.34, 0.03), mats["metal_dark"])
	_add_box(g, Vector3(4.48, 0.34, 0.34), Vector3(0.0, 2.84, 2.22), mats["metal_dark"])

	var ps_light := OmniLight3D.new()
	ps_light.position = Vector3(0.0, 1.85, 0.35)
	ps_light.light_color = Color(0.32, 0.72, 1.0)
	ps_light.light_energy = 1.6
	ps_light.omni_range = 8.5
	ps_light.omni_attenuation = 1.4
	ps_light.shadow_enabled = false
	g.add_child(ps_light)

	_add_hip_roof(g, 6.8, 5.4, 1.65, 3.40, 2.6, mats)
	# Corrugated blue awning canopy with wrought-iron side struts
	_add_sloped_canopy(g, 6.4, 1.70, Vector3(0.0, 2.95, 2.92), 0.22, mats["blue_canopy"], mats["metal_dark"], 4)

	_add_signboard(g, 3.8, 0.78, Vector3(0.0, 3.30, 3.58), mats["ps_sign"], mats["metal_dark"], 0.0)
	_add_box(g, Vector3(0.10, 1.25, 0.10), Vector3(-1.4, 4.35, 1.2), mats["metal_dark"])
	_add_box(g, Vector3(0.10, 1.25, 0.10), Vector3(1.4, 4.35, 1.2), mats["metal_dark"])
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

	_add_foundation(g, 4.2, 4.2, 0.16, mats["stone_foundation"])

	_add_box(g, Vector3(3.8, 0.16, 3.8), Vector3(0.0, 0.72, 0.0), mats["wood_plank"])
	_add_box(g, Vector3(3.1, 0.04, 3.1), Vector3(0.0, 0.82, 0.0), mats["tikar_mat"])

	_add_box(g, Vector3(1.6, 0.34, 0.55), Vector3(0.0, 0.34, 2.08), mats["wood_dark"])
	_add_box(g, Vector3(1.75, 0.14, 0.65), Vector3(0.0, 0.08, 2.38), mats["stone_foundation"])

	for px in [-1.72, 1.72]:
		for pz in [-1.72, 1.72]:
			_add_box(g, Vector3(0.28, 0.28, 0.28), Vector3(px, 0.28, pz), mats["stone_foundation"])
			_add_box(g, Vector3(0.18, 2.88, 0.18), Vector3(px, 1.60, pz), mats["wood_dark"])

	for r_y in [1.18, 1.52]:
		_add_box(g, Vector3(3.45, 0.09, 0.09), Vector3(0.0, r_y, -1.72), mats["bamboo"])
		_add_box(g, Vector3(0.09, 0.09, 3.45), Vector3(-1.72, r_y, 0.0), mats["bamboo"])
		_add_box(g, Vector3(0.09, 0.09, 3.45), Vector3(1.72, r_y, 0.0), mats["bamboo"])

	# Hanging bamboo kentongan + striker
	var kent := Node3D.new()
	kent.position = Vector3(1.72, 2.15, 1.88)
	g.add_child(kent)
	_add_cyl(kent, 0.015, 0.015, 0.32, Vector3(0.0, 0.22, 0.0), mats["rope"], 6)
	_add_cyl(kent, 0.10, 0.10, 0.68, Vector3(0.0, -0.22, 0.0), mats["bamboo"], 10)
	_add_box(kent, Vector3(0.04, 0.38, 0.08), Vector3(0.0, -0.22, 0.08), mats["wood_dark"])
	_add_cyl(kent, 0.022, 0.025, 0.34, Vector3(0.20, -0.24, 0.0), mats["wood_trim"], 6, Vector3(0.0, 0.0, 0.22))

	_add_hip_roof(g, 5.2, 5.2, 1.75, 2.98, 0.0, mats)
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

	_add_cyl(gg, 0.06, 0.06, gh, Vector3(-hw, gh * 0.5, 0.0), mats["white_paint"], 8)
	_add_cyl(gg, 0.06, 0.06, gh, Vector3(hw, gh * 0.5, 0.0), mats["white_paint"], 8)
	_add_cyl(gg, 0.06, 0.06, gw + 0.12, Vector3(0.0, gh, 0.0), mats["white_paint"], 8, Vector3(0.0, 0.0, PI * 0.5))

	_add_cyl(gg, 0.04, 0.04, gd, Vector3(-hw, 0.04, -gd * 0.5), mats["white_paint"], 6, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(gg, 0.04, 0.04, gd, Vector3(hw, 0.04, -gd * 0.5), mats["white_paint"], 6, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(gg, 0.04, 0.04, gw, Vector3(0.0, 0.04, -gd), mats["white_paint"], 6, Vector3(0.0, 0.0, PI * 0.5))
	var slope_len: float = sqrt(gh * gh + gd * gd)
	var slope_ang: float = atan2(gd, gh)
	_add_cyl(gg, 0.04, 0.04, slope_len, Vector3(-hw, gh * 0.5, -gd * 0.5), mats["white_paint"], 6, Vector3(slope_ang, 0.0, 0.0))
	_add_cyl(gg, 0.04, 0.04, slope_len, Vector3(hw, gh * 0.5, -gd * 0.5), mats["white_paint"], 6, Vector3(slope_ang, 0.0, 0.0))

	var net_mat: Material = mats["goal_net"]
	var back_net := MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(gw, slope_len)
	back_net.mesh = bq
	back_net.material_override = net_mat
	back_net.position = Vector3(0.0, gh * 0.5, -gd * 0.5)
	back_net.rotation.x = slope_ang - PI * 0.5
	gg.add_child(back_net)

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
	g.rotation.y = atan2(8.0, 7.0)
	parent.add_child(g)

	_add_foundation(g, 9.2, 8.8, 0.52, mats["stone_foundation"], 0.2)

	_add_box(g, Vector3(6.6, 3.25, 5.8), Vector3(0.0, 0.52 + 1.625, -0.7), mats["plaster_wall"])
	_add_box(g, Vector3(6.74, 0.48, 5.94), Vector3(0.0, 0.76, -0.7), mats["mushola_trim"])
	_add_box(g, Vector3(6.78, 0.22, 5.98), Vector3(0.0, 3.65, -0.7), mats["mushola_trim"])

	_add_box(g, Vector3(6.8, 0.14, 2.35), Vector3(0.0, 0.54, 3.35), mats["concrete_tile"])
	_add_box(g, Vector3(2.8, 0.28, 0.75), Vector3(0.0, 0.28, 4.78), mats["concrete"])
	_add_box(g, Vector3(3.1, 0.16, 0.65), Vector3(0.0, 0.08, 5.32), mats["concrete"])

	for px in [-3.1, -1.35, 1.35, 3.1]:
		_add_box(g, Vector3(0.32, 0.26, 0.32), Vector3(px, 0.68, 4.28), mats["mushola_trim"])
		_add_box(g, Vector3(0.22, 2.65, 0.22), Vector3(px, 2.08, 4.28), mats["white_paint"])
		_add_box(g, Vector3(0.30, 0.10, 0.30), Vector3(px, 3.38, 4.28), mats["concrete"])
		# Curved veranda decorative brackets (tiang serambi lengkung)
		for bsgn in [-1.0, 1.0]:
			if (px < -3.0 and bsgn < 0.0) or (px > 3.0 and bsgn > 0.0):
				continue
			_add_box(g, Vector3(0.10, 0.42, 0.14), Vector3(px + bsgn * 0.22, 3.12, 4.28), mats["mushola_trim"], Vector3(0.0, 0.0, -bsgn * 0.72))

	# Wooden shoe rack + 3 pairs of neat colorful sandals beside the steps!
	var s_rack := Node3D.new()
	s_rack.position = Vector3(2.25, 0.61, 3.55)
	g.add_child(s_rack)
	_add_box(s_rack, Vector3(1.15, 0.05, 0.34), Vector3(0.0, 0.12, 0.0), mats["wood_plank"])
	_add_box(s_rack, Vector3(1.15, 0.05, 0.34), Vector3(0.0, 0.36, 0.0), mats["wood_plank"])
	for rx in [-0.54, 0.54]:
		_add_box(s_rack, Vector3(0.05, 0.44, 0.32), Vector3(rx, 0.22, 0.0), mats["wood_dark"])
	var sandal_cols: Array = [mats["stool_blue"], mats["stool_red"], mats["hay_yellow"]]
	for si in range(3):
		var sx_s: float = -0.34 + float(si) * 0.34
		var sy_s: float = 0.17 if si % 2 == 0 else 0.41
		_add_box(s_rack, Vector3(0.09, 0.035, 0.22), Vector3(sx_s - 0.06, sy_s, 0.0), sandal_cols[si])
		_add_box(s_rack, Vector3(0.09, 0.035, 0.22), Vector3(sx_s + 0.06, sy_s, 0.0), sandal_cols[si])

	# Arched doorway
	_add_box(g, Vector3(1.56, 2.18, 0.14), Vector3(0.0, 1.62, 2.22), mats["wood_dark"])
	_add_box(g, Vector3(1.26, 2.02, 0.16), Vector3(0.0, 1.56, 2.24), mats["mushola_trim"])
	_add_cyl(g, 0.76, 0.76, 0.16, Vector3(0.0, 2.66, 2.23), ctx.window_mat, 14, Vector3(PI * 0.5, 0.0, 0.0))

	# Arched glowing side windows
	for side_sign in [-1.0, 1.0]:
		var sx: float = side_sign * 3.32
		var ry: float = side_sign * PI * 0.5
		for wz in [-1.9, 0.5]:
			_add_framed_window(g, 0.96, 1.25, Vector3(sx, 1.98, wz), ry, ctx.window_mat, mats["mushola_trim"], mats["metal_dark"], false)
			_add_cyl(g, 0.48, 0.48, 0.12, Vector3(sx, 2.60, wz), ctx.window_mat, 12, Vector3(0.0, 0.0, PI * 0.5))

	# Tiered Javanese roof (atap tumpang) + smooth 12-ring lathe onion dome (kubah bawang mulus!)
	var r_node := Node3D.new()
	r_node.position = Vector3(0.0, 0.0, -0.7)
	g.add_child(r_node)
	_add_hip_roof(r_node, 8.2, 7.6, 1.65, 3.74, 0.0, mats, mats["roof_green"], mats["ridge_green"])
	_add_box(r_node, Vector3(3.4, 0.55, 3.4), Vector3(0.0, 5.15, 0.0), mats["plaster_wall"])
	_add_box(r_node, Vector3(3.52, 0.14, 3.52), Vector3(0.0, 5.42, 0.0), mats["mushola_trim"])
	_add_hip_roof(r_node, 4.4, 4.4, 1.15, 5.44, 0.0, mats, mats["roof_green"], mats["ridge_green"])
	_add_cyl(r_node, 0.96, 1.08, 0.24, Vector3(0.0, 6.08, 0.0), mats["concrete"], 16)
	var dome_prof: Array[Vector2] = [
		Vector2(0.86, 0.00),
		Vector2(0.98, 0.18),
		Vector2(1.08, 0.40),
		Vector2(1.10, 0.64),
		Vector2(1.04, 0.88),
		Vector2(0.92, 1.10),
		Vector2(0.76, 1.30),
		Vector2(0.58, 1.48),
		Vector2(0.40, 1.64),
		Vector2(0.24, 1.78),
		Vector2(0.11, 1.92),
		Vector2(0.02, 2.04),
	]
	_add_lathe_mesh(r_node, dome_prof, Vector3(0.0, 6.18, 0.0), mats["mushola_dome"], 18)
	_add_cyl(r_node, 0.035, 0.085, 0.72, Vector3(0.0, 8.48, 0.0), mats["gold_brass"], 8)
	_add_sphere(r_node, 0.13, Vector3(0.0, 8.32, 0.0), mats["gold_brass"], Vector3.ONE, 8)
	_add_sphere(r_node, 0.10, Vector3(0.0, 8.84, 0.0), mats["gold_brass"], Vector3.ONE, 8)

	_add_sloped_canopy(g, 7.4, 2.75, Vector3(0.0, 3.42, 3.48), 0.22, mats["roof_green_canopy"], mats["wood_dark"], 5)

	# Hanging bedug drum
	var bed := Node3D.new()
	bed.position = Vector3(-2.35, 0.61, 3.25)
	g.add_child(bed)
	for lx in [-0.35, 0.35]:
		for lz in [-0.35, 0.35]:
			_add_box(bed, Vector3(0.10, 1.15, 0.10), Vector3(lx, 0.57, lz), mats["wood_dark"])
	_add_cyl(bed, 0.30, 0.30, 0.88, Vector3(0.0, 0.90, 0.0), mats["wood_plank"], 12, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(bed, 0.29, 0.29, 0.04, Vector3(0.0, 0.90, 0.44), mats["bedug_skin"], 12, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(bed, 0.29, 0.29, 0.04, Vector3(0.0, 0.90, -0.44), mats["bedug_skin"], 12, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(bed, 0.305, 0.305, 0.04, Vector3(0.0, 0.90, 0.30), mats["metal_dark"], 12, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(bed, 0.305, 0.305, 0.04, Vector3(0.0, 0.90, -0.30), mats["metal_dark"], 12, Vector3(PI * 0.5, 0.0, 0.0))

	# Stone ablution (tempat wudhu)
	var wu := Node3D.new()
	wu.position = Vector3(4.35, 0.0, 1.15)
	g.add_child(wu)
	_add_foundation(wu, 1.65, 3.1, 0.22, mats["stone_foundation"])
	_add_box(wu, Vector3(0.24, 1.15, 2.95), Vector3(-0.68, 0.65, 0.0), mats["concrete"])
	_add_box(wu, Vector3(1.15, 0.08, 2.8), Vector3(0.0, 0.20, 0.0), mats["wudhu_water"])
	for fz in [-0.85, 0.0, 0.85]:
		_add_cyl(wu, 0.03, 0.03, 0.28, Vector3(-0.46, 0.92, fz), mats["gold_brass"], 6, Vector3(0.0, 0.0, PI * 0.5))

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
	g.rotation.y = atan2(-4.0, 8.0)
	parent.add_child(g)

	_add_foundation(g, 5.2, 5.2, 0.26, mats["stone_foundation"])

	for px in [-2.1, 2.1]:
		for pz in [-2.1, 2.1]:
			_add_box(g, Vector3(0.24, 6.25, 0.24), Vector3(px, 3.2, pz), mats["wood_dark"])
			_add_box(g, Vector3(0.46, 0.34, 0.46), Vector3(px, 0.38, pz), mats["concrete"])

	_add_box(g, Vector3(4.6, 0.16, 4.6), Vector3(0.0, 0.68, 0.0), mats["wood_plank"])

	for side_z in [-2.1, 2.1]:
		_add_box(g, Vector3(4.5, 0.12, 0.10), Vector3(0.0, 2.05, side_z), mats["wood_trim"], Vector3(0.0, 0.0, 0.56))
		_add_box(g, Vector3(4.5, 0.12, 0.10), Vector3(0.0, 2.05, side_z), mats["wood_trim"], Vector3(0.0, 0.0, -0.56))
	for side_x in [-2.1, 2.1]:
		_add_box(g, Vector3(0.10, 0.12, 4.5), Vector3(side_x, 2.05, 0.0), mats["wood_trim"], Vector3(0.56, 0.0, 0.0))
		_add_box(g, Vector3(0.10, 0.12, 4.5), Vector3(side_x, 2.05, 0.0), mats["wood_trim"], Vector3(-0.56, 0.0, 0.0))

	_add_box(g, Vector3(5.0, 0.18, 5.0), Vector3(0.0, 3.45, 0.0), mats["wood_plank"])
	for rz in [-2.38, 2.38]:
		_add_box(g, Vector3(4.9, 0.10, 0.10), Vector3(0.0, 4.48, rz), mats["wood_dark"])
		_add_box(g, Vector3(4.9, 0.08, 0.08), Vector3(0.0, 4.02, rz), mats["bamboo"])
	for rx in [-2.38, 2.38]:
		_add_box(g, Vector3(0.10, 0.10, 4.9), Vector3(rx, 4.48, 0.0), mats["wood_dark"])
		_add_box(g, Vector3(0.08, 0.08, 4.9), Vector3(rx, 4.02, 0.0), mats["bamboo"])
	_add_box(g, Vector3(3.6, 0.10, 0.45), Vector3(0.0, 3.96, -2.02), mats["wood_plank"])

	# Brass lookout binoculars stand on front rail
	_add_cyl(g, 0.04, 0.05, 1.05, Vector3(0.95, 4.05, 2.05), mats["metal_dark"], 8)
	_add_cyl(g, 0.07, 0.05, 0.34, Vector3(0.95, 4.62, 2.12), mats["gold_brass"], 8, Vector3(PI * 0.5, 0.0, 0.0))

	for st_i in range(9):
		var t: float = float(st_i) / 8.0
		_add_box(g, Vector3(1.15, 0.10, 0.34), Vector3(0.0, 0.78 + t * 2.6, 3.55 - t * 2.4), mats["wood_plank"])
	for rail_x in [-0.62, 0.62]:
		_add_box(g, Vector3(0.09, 0.12, 3.65), Vector3(rail_x, 2.02, 2.35), mats["wood_dark"], Vector3(0.84, 0.0, 0.0))

	_add_hip_roof(g, 5.8, 5.8, 1.75, 6.18, 0.0, mats)
	_add_hanging_lamp(g, Vector3(0.0, 5.65, 0.0), Color(1.0, 0.80, 0.42), 12.0, ctx, true)

	_add_collider(ctx, x, z, 2.4, 2.4, g.rotation.y)


# ---------------------------------------------------------------------------
# 10. Gapura Desa (Alas Entrance)
# ---------------------------------------------------------------------------

static func _build_gapura_alas(parent: Node3D, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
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

	for px in [-2.6, 2.6]:
		var p_node := Node3D.new()
		p_node.position = Vector3(px, 0.0, 0.0)
		g.add_child(p_node)
		_add_foundation(p_node, 1.25, 1.25, 0.55, mats["stone_foundation"])
		_add_box(p_node, Vector3(0.95, 3.25, 0.95), Vector3(0.0, 0.55 + 1.625, 0.0), mats["brick_wall"])
		_add_box(p_node, Vector3(1.14, 0.24, 1.14), Vector3(0.0, 1.95, 0.0), mats["concrete"])
		_add_box(p_node, Vector3(1.20, 0.24, 1.20), Vector3(0.0, 3.78, 0.0), mats["concrete"])
		_add_hip_roof(p_node, 1.65, 1.65, 0.72, 3.90, 0.0, mats)

	_add_box(g, Vector3(6.4, 0.34, 0.42), Vector3(0.0, 3.45, 0.0), mats["wood_dark"])
	_add_box(g, Vector3(5.6, 0.14, 0.28), Vector3(0.0, 3.12, 0.0), mats["bamboo"])
	_add_gable_roof(g, 6.8, 1.45, 0.58, 3.68, 0.25, mats, null)

	_add_signboard(g, 3.0, 0.85, Vector3(0.0, 3.38, -0.32), mats["alas_sign"], mats["wood_dark"], PI)


# ---------------------------------------------------------------------------
# 11. Neighbor Houses (joglo & kampung)
# ---------------------------------------------------------------------------

static func _build_neighbor_house(parent: Node3D, x: float, y: float, z: float, rot: float, style: String, ctx: Dictionary, house_idx: int = 0) -> void:
	var mats: Dictionary = ctx.mats
	var g := Node3D.new()
	g.name = "Neighbor_%s_%d" % [style, house_idx]
	g.position = Vector3(x, y, z)
	g.rotation.y = rot
	parent.add_child(g)

	# Colorful Indonesian village roofs: mix terracotta, emerald green, and sky blue!
	var roof_mat: Material = mats["roof_genteng"]
	var canopy_mat: Material = mats["roof_canopy"]
	var ridge_mat: Material = mats["ridge_clay"]
	if house_idx == 1 or house_idx == 4:
		roof_mat = mats["roof_green"]
		canopy_mat = mats["roof_green_canopy"]
		ridge_mat = mats["ridge_green"]
	elif house_idx == 2:
		roof_mat = mats["roof_blue"]
		canopy_mat = mats["roof_blue_canopy"]
		ridge_mat = mats["ridge_blue"]

	if style == "joglo":
		_add_foundation(g, 8.6, 7.6, 0.48, mats["stone_foundation"], 0.3)
		_add_box(g, Vector3(7.6, 2.85, 5.2), Vector3(0.0, 0.48 + 1.425, -0.8), mats["wood_plank"])
		_add_box(g, Vector3(7.72, 0.65, 5.32), Vector3(0.0, 0.80, -0.8), mats["stone_foundation"])
		_add_box(g, Vector3(7.8, 0.12, 2.4), Vector3(0.0, 0.50, 2.9), mats["concrete_tile"])
		for px in [-3.4, -1.25, 1.25, 3.4]:
			_add_box(g, Vector3(0.28, 0.26, 0.28), Vector3(px, 0.66, 3.85), mats["stone_foundation"])
			_add_box(g, Vector3(0.22, 2.45, 0.22), Vector3(px, 1.88, 3.85), mats["wood_dark"])
		_add_box(g, Vector3(1.18, 2.08, 0.14), Vector3(0.0, 1.54, 1.82), mats["wood_dark"])
		_add_framed_window(g, 1.15, 1.10, Vector3(-2.35, 1.85, 1.82), 0.0, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_teak"], null)
		_add_framed_window(g, 1.15, 1.10, Vector3(2.35, 1.85, 1.82), 0.0, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_teak"], null)
		_add_hip_roof(g, 9.8, 9.0, 1.55, 3.12, 2.2, mats, roof_mat, ridge_mat)
		_add_hip_roof(g, 4.4, 3.8, 1.95, 4.50, 1.3, mats, roof_mat, ridge_mat)
		_add_potted_plant(g, Vector3(-3.0, 0.56, 3.4), mats, mats["flower_yellow"])
		_add_hanging_lamp(g, Vector3(0.0, 2.75, 2.8), Color(1.0, 0.78, 0.42), 9.0, ctx, false)
		_add_collider(ctx, x, z, 4.2, 3.6, rot)
	else:
		_add_foundation(g, 6.8, 5.8, 0.42, mats["stone_foundation"], 0.1)
		_add_box(g, Vector3(6.2, 2.8, 4.6), Vector3(0.0, 0.42 + 1.4, -0.2), mats["plaster_wall"])
		_add_box(g, Vector3(6.32, 0.60, 4.72), Vector3(0.0, 0.72, -0.2), mats["brick_wall"])
		_add_box(g, Vector3(6.36, 0.08, 4.76), Vector3(0.0, 1.04, -0.2), mats["concrete"])
		_add_box(g, Vector3(1.10, 1.98, 0.14), Vector3(0.0, 1.40, 2.12), mats["wood_dark"])
		_add_box(g, Vector3(0.88, 1.86, 0.16), Vector3(0.0, 1.38, 2.13), mats["wood_plank"])
		_add_framed_window(g, 1.05, 1.05, Vector3(-1.9, 1.78, 2.12), 0.0, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_green"], null)
		_add_framed_window(g, 1.05, 1.05, Vector3(1.9, 1.78, 2.12), 0.0, ctx.window_mat, mats["wood_dark"], mats["metal_dark"], true, mats["shutter_green"], null)
		_add_gable_roof(g, 6.8, 5.2, 1.95, 3.22, 0.55, mats, mats["plaster_wall"], roof_mat, ridge_mat)
		_add_sloped_canopy(g, 6.4, 1.45, Vector3(0.0, 2.65, 2.72), 0.25, canopy_mat, mats["wood_dark"], 4)
		_add_potted_plant(g, Vector3(-1.9, 0.02, 2.85), mats, mats["flower_pink"])
		_add_hanging_lamp(g, Vector3(0.0, 2.30, 2.55), Color(1.0, 0.78, 0.42), 8.5, ctx, false)
		_add_collider(ctx, x, z, 3.2, 2.6, rot)


# ---------------------------------------------------------------------------
# 12. Micro-Storytelling Diorama Props (Reference Photo Match!)
# ---------------------------------------------------------------------------

static func _build_kandang_ayam(parent: Node3D, x: float, z: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var y: float = TerrainData.get_height(x, z)
	var g := Node3D.new()
	g.name = "KandangAyam"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	# Deep stone footings under raised coop stilts
	_add_foundation(g, 2.6, 2.2, 0.14, mats["stone_foundation"])

	# Raised wooden coop house (stilt panggung)
	for px in [-1.05, 1.05]:
		for pz in [-0.85, 0.85]:
			_add_box(g, Vector3(0.14, 1.95, 0.14), Vector3(px, 1.05, pz), mats["wood_dark"])
	_add_box(g, Vector3(2.4, 0.12, 2.0), Vector3(0.0, 0.65, 0.0), mats["wood_plank"])
	# Slat wood coop walls + dark interior recess
	_add_box(g, Vector3(2.2, 1.25, 1.75), Vector3(0.0, 1.32, 0.0), mats["woven_bamboo"])
	_add_box(g, Vector3(0.68, 0.72, 0.10), Vector3(0.0, 1.08, 0.88), mats["dark_interior"])
	_add_box(g, Vector3(0.78, 0.08, 0.14), Vector3(0.0, 1.46, 0.90), mats["wood_dark"])
	# Wooden ramp ladder down to chicken yard
	_add_box(g, Vector3(0.56, 0.07, 1.25), Vector3(0.0, 0.40, 1.42), mats["wood_plank"], Vector3(0.50, 0.0, 0.0))
	for rung in range(4):
		var t: float = float(rung) / 3.0
		_add_box(g, Vector3(0.56, 0.05, 0.06), Vector3(0.0, 0.62 - t * 0.44, 1.00 + t * 0.82), mats["wood_dark"])

	# Warm thatched straw gable roof (thatched_roof PBR!)
	_add_gable_roof(g, 2.65, 2.25, 0.88, 1.92, 0.35, mats, mats["wood_plank"], mats["thatched_roof"], mats["wood_dark"])

	# Chicken feeder & water trough in front yard
	_add_box(g, Vector3(0.95, 0.16, 0.30), Vector3(0.85, 0.18, 2.15), mats["wood_plank"])
	_add_box(g, Vector3(0.82, 0.10, 0.20), Vector3(0.85, 0.24, 2.15), mats["hay_yellow"])
	_add_cyl(g, 0.22, 0.18, 0.18, Vector3(-0.92, 0.19, 2.05), mats["terracotta_pot"], 10)
	_add_cyl(g, 0.19, 0.19, 0.04, Vector3(-0.92, 0.26, 2.05), mats["wudhu_water"], 10)

	# Low bamboo fence closing chicken yard front edge (leaving side opening)
	_add_bamboo_fence(g, x - 2.2, z + 3.0, x + 1.4, z + 3.0, y, mats, 1.2)
	_add_bamboo_fence(g, x + 2.2, z - 1.3, x + 2.2, z + 2.2, y, mats, 1.2)

	_add_collider(ctx, x, z, 1.35, 1.15)


static func _build_kandang_kambing(parent: Node3D, x: float, z: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var y: float = TerrainData.get_height(x, z)
	var g := Node3D.new()
	g.name = "KandangKambing"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	# Deep stone base foundation
	_add_foundation(g, 3.4, 2.4, 0.12, mats["stone_foundation"])

	# Open-sided teak goat shed + back woven bamboo windbreak wall
	for px in [-1.52, 0.0, 1.52]:
		for pz in [-0.98, 0.98]:
			if px == 0.0 and pz > 0.0:
				continue
			_add_box(g, Vector3(0.16, 2.25, 0.16), Vector3(px, 1.18, pz), mats["wood_dark"])
	_add_box(g, Vector3(3.12, 1.65, 0.12), Vector3(0.0, 0.96, -0.98), mats["woven_bamboo"])
	_add_box(g, Vector3(0.12, 1.40, 1.98), Vector3(-1.52, 0.84, 0.0), mats["woven_bamboo"])
	_add_box(g, Vector3(0.12, 1.40, 1.98), Vector3(1.52, 0.84, 0.0), mats["woven_bamboo"])
	# Floor bedding straw inside shed
	_add_box(g, Vector3(2.95, 0.12, 1.85), Vector3(0.0, 0.16, 0.0), mats["hay_yellow"])

	# Thatched straw gable roof (thatched_roof PBR!) + exposed wooden purlins/battens
	_add_gable_roof(g, 3.45, 2.45, 0.98, 2.18, 0.42, mats, mats["wood_dark"], mats["thatched_roof"], mats["wood_dark"])
	for py_o in [2.42, 2.86]:
		var dz_p: float = lerpf(1.42, 0.42, (py_o - 2.18) / 0.98)
		_add_box(g, Vector3(4.25, 0.06, 0.06), Vector3(0.0, py_o, dz_p), mats["bamboo"])
		_add_box(g, Vector3(4.25, 0.06, 0.06), Vector3(0.0, py_o, -dz_p), mats["bamboo"])

	# Wooden feed manger filled with golden hay + twine-bound hay bale outside
	_add_box(g, Vector3(1.65, 0.42, 0.48), Vector3(0.0, 0.34, 1.48), mats["wood_plank"])
	_add_box(g, Vector3(1.48, 0.24, 0.38), Vector3(0.0, 0.56, 1.48), mats["hay_yellow"])
	var bale := Node3D.new()
	bale.position = Vector3(1.22, 0.36, 1.92)
	bale.rotation.y = 0.25
	g.add_child(bale)
	_add_box(bale, Vector3(0.85, 0.52, 0.62), Vector3.ZERO, mats["hay_yellow"])
	for rx_b in [-0.22, 0.22]:
		_add_box(bale, Vector3(0.035, 0.54, 0.64), Vector3(rx_b, 0.0, 0.0), mats["rope"])

	# Bamboo goat pen fence enclosing front area (x: -17.4..-13.6, z: -20.2..-17.6)
	_add_bamboo_fence(g, x - 1.9, z + 0.9, x - 1.9, z + 3.6, y, mats, 1.2)
	_add_bamboo_fence(g, x + 1.9, z + 0.9, x + 1.9, z + 3.6, y, mats, 1.2)
	_add_bamboo_fence(g, x - 1.9, z + 3.6, x + 1.9, z + 3.6, y, mats, 1.2)

	_add_collider(ctx, x, z, 1.75, 1.30)


static func _build_depot_galon(parent: Node3D, x: float, z: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var y: float = TerrainData.get_height(x, z)
	var g := Node3D.new()
	g.name = "DepotGalon"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	# Foundation slightly proud so it meets the +0.10m sandy yard apron cleanly
	_add_foundation(g, 3.1, 2.1, 0.18, mats["stone_foundation"])
	_add_box(g, Vector3(3.0, 0.10, 2.0), Vector3(0.0, 0.19, 0.0), mats["concrete"])

	# Woven bamboo lower walls + dark teak posts
	_add_box(g, Vector3(2.85, 1.05, 0.12), Vector3(0.0, 0.72, -0.88), mats["woven_bamboo"])
	_add_box(g, Vector3(2.85, 1.05, 0.12), Vector3(0.0, 0.72, 0.88), mats["woven_bamboo"])
	_add_box(g, Vector3(0.12, 1.05, 1.80), Vector3(-1.38, 0.72, 0.0), mats["woven_bamboo"])
	_add_box(g, Vector3(0.12, 1.05, 1.80), Vector3(1.38, 0.72, 0.0), mats["woven_bamboo"])
	for px in [-1.36, 1.36]:
		for pz in [-0.86, 0.86]:
			_add_box(g, Vector3(0.12, 2.15, 0.12), Vector3(px, 1.24, pz), mats["wood_dark"])

	# Slanted corrugated silver roof!
	_add_sloped_canopy(g, 3.35, 2.45, Vector3(0.0, 2.28, 0.0), 0.20, mats["corrugated_silver"], mats["metal_dark"], 4)

	# Rack + 10 stacked transparent blue aqua galon jugs!
	_add_box(g, Vector3(2.55, 0.09, 0.92), Vector3(0.0, 0.92, 0.15), mats["wood_plank"])
	for tier in range(2):
		var gy_pos: float = 0.48 if tier == 0 else 1.22
		for gi in range(5):
			var gx_pos: float = -0.96 + float(gi) * 0.48
			var gz_pos: float = 0.56 if tier == 0 else 0.16
			_add_cyl(g, 0.17, 0.17, 0.42, Vector3(gx_pos, gy_pos, gz_pos), mats["galon_blue"], 10)
			_add_cyl(g, 0.055, 0.08, 0.11, Vector3(gx_pos, gy_pos + 0.25, gz_pos), mats["blue_canopy"], 8)

	# Wooden compost crates beside kiosk
	_add_box(g, Vector3(0.62, 0.46, 0.48), Vector3(1.92, 0.34, -0.35), mats["wood_plank"])
	_add_box(g, Vector3(0.54, 0.36, 0.42), Vector3(1.92, 0.74, -0.35), mats["wood_trim"], Vector3(0.0, 0.18, 0.0))

	_add_collider(ctx, x, z, 1.55, 1.05)


static func _build_lapak_jalan(parent: Node3D, x: float, z: float, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats
	var y: float = TerrainData.get_height(x, z)
	var g := Node3D.new()
	g.name = "LapakJalan"
	g.position = Vector3(x, y, z)
	parent.add_child(g)

	_add_foundation(g, 2.8, 1.6, 0.14, mats["stone_foundation"])
	# Wooden stall counter + corner posts
	_add_box(g, Vector3(2.55, 0.92, 0.85), Vector3(0.0, 0.58, 0.0), mats["wood_plank"])
	_add_box(g, Vector3(2.68, 0.09, 1.02), Vector3(0.0, 1.06, 0.02), mats["wood_dark"])
	for px in [-1.22, 1.22]:
		_add_box(g, Vector3(0.10, 2.30, 0.10), Vector3(px, 1.25, -0.38), mats["wood_dark"])
		_add_box(g, Vector3(0.10, 2.00, 0.10), Vector3(px, 1.12, 0.40), mats["wood_dark"])

	# Crisp blue-white striped canopy + scalloped valance!
	_add_sloped_canopy(g, 3.05, 1.85, Vector3(0.0, 2.28, 0.12), 0.26, mats["awning_blue_white"], mats["wood_dark"], 3)
	_add_scalloped_valance(g, 3.0, Vector3(0.0, 2.02, 1.01), mats["awning_blue_white"], 7)

	# Colorful produce/snack baskets on counter
	var basket_cols: Array = [mats["chili_red"], mats["hay_yellow"], mats["sawi_green"], mats["flower_pink"]]
	for bi in range(4):
		var bx: float = -0.84 + float(bi) * 0.56
		_add_cyl(g, 0.22, 0.17, 0.18, Vector3(bx, 1.18, 0.04), mats["bamboo"], 8)
		_add_sphere(g, 0.17, Vector3(bx, 1.27, 0.04), basket_cols[bi], Vector3(1.0, 0.55, 1.0), 7)

	# Splayed-leg plastic stool beside stall
	_add_splayed_stool(g, Vector3(1.62, 0.08, 0.18), mats["stool_blue"])
	_add_hanging_lamp(g, Vector3(0.0, 1.98, 0.22), Color(1.0, 0.80, 0.44), 7.5, ctx, false)

	_add_collider(ctx, x, z, 1.35, 0.70)


static func _build_batu_pijakan_dan_sepeda(parent: Node3D, ctx: Dictionary) -> void:
	var mats: Dictionary = ctx.mats

	# 8 oval flat grey-cream stepping stones (batu pijakan) curving from Sumur -> Rumah steps!
	var stone_pts: Array[Vector2] = [
		Vector2(-5.2, -13.8),
		Vector2(-6.8, -12.4),
		Vector2(-9.0, -10.9),
		Vector2(-11.4, -9.8),
		Vector2(-13.8, -9.2),
		Vector2(-16.2, -8.9),
		Vector2(-18.6, -8.8),
		Vector2(-20.8, -8.8),
	]
	var sg := Node3D.new()
	sg.name = "BatuPijakan"
	parent.add_child(sg)
	for i in range(stone_pts.size()):
		var pt: Vector2 = stone_pts[i]
		var sy: float = TerrainData.get_height(pt.x, pt.y) + 0.12
		var stone := _add_cyl(sg, 0.48, 0.54, 0.12, Vector3(pt.x, sy, pt.y), mats["step_stone"], 10)
		stone.scale = Vector3(1.25 if i % 2 == 0 else 1.08, 1.0, 0.82 if i % 2 == 0 else 0.94)
		stone.rotation.y = 0.28 * float(i) - 0.5

	# Cozy yard wooden bench + 3D Sepeda Ontel (toska teal vintage bicycle!)
	var bx: float = -17.8
	var bz: float = -7.8
	var by: float = TerrainData.get_height(bx, bz) + 0.10
	var bg := Node3D.new()
	bg.name = "YardBenchAndOntel"
	bg.position = Vector3(bx, by, bz)
	parent.add_child(bg)

	# Wooden bench facing +Z
	_add_box(bg, Vector3(1.85, 0.08, 0.44), Vector3(-0.65, 0.46, 0.0), mats["wood_plank"])
	_add_box(bg, Vector3(1.85, 0.32, 0.06), Vector3(-0.65, 0.78, -0.20), mats["wood_plank"])
	for lx in [-1.42, 0.12]:
		_add_box(bg, Vector3(0.09, 0.46, 0.38), Vector3(lx, 0.23, 0.0), mats["wood_dark"])
		_add_box(bg, Vector3(0.07, 0.82, 0.07), Vector3(lx, 0.41, -0.20), mats["wood_dark"])

	# Vintage 3D Sepeda Ontel parked right beside the bench!
	var bk := Node3D.new()
	bk.name = "SepedaOntel"
	bk.position = Vector3(0.95, 0.0, 0.18)
	bk.rotation.y = -0.35
	bk.rotation.z = 0.08 # resting gently on kickstand!
	bg.add_child(bk)

	# Two wheels (rear z=-0.56, front z=+0.56) with hollow TorusMesh tires & crossed spokes!
	for wz in [-0.56, 0.56]:
		var tire := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.285
		tm.outer_radius = 0.345
		tm.rings = 16
		tm.ring_segments = 8
		tire.mesh = tm
		tire.material_override = mats["bike_tire"]
		tire.position = Vector3(0.0, 0.34, wz)
		tire.rotation = Vector3(0.0, 0.0, PI * 0.5)
		bk.add_child(tire)
		_add_cyl(bk, 0.055, 0.055, 0.09, Vector3(0.0, 0.34, wz), mats["bike_chrome"], 8, Vector3(0.0, 0.0, PI * 0.5))
		for sp in range(3):
			_add_box(bk, Vector3(0.018, 0.56, 0.018), Vector3(0.0, 0.34, wz), mats["bike_chrome"], Vector3(float(sp) * PI / 3.0, 0.0, 0.0))
		# Curved mudguard fender (spakbor) arching cleanly over the top half of each wheel
		for fi in range(5):
			var fa: float = lerpf(-0.95, 0.95, float(fi) / 4.0)
			_add_box(bk, Vector3(0.085, 0.025, 0.16), Vector3(0.0, 0.34 + cos(fa) * 0.375, wz + sin(fa) * 0.375), mats["bike_teal"], Vector3(fa, 0.0, 0.0))

	# Teal diamond frame tubes
	_add_cyl(bk, 0.026, 0.026, 0.68, Vector3(0.0, 0.68, 0.04), mats["bike_teal"], 6, Vector3(PI * 0.5, 0.0, 0.0)) # top tube
	_add_cyl(bk, 0.026, 0.026, 0.66, Vector3(0.0, 0.50, 0.22), mats["bike_teal"], 6, Vector3(-0.78, 0.0, 0.0)) # down tube
	_add_cyl(bk, 0.026, 0.026, 0.62, Vector3(0.0, 0.56, -0.26), mats["bike_teal"], 6, Vector3(-0.20, 0.0, 0.0)) # seat tube
	_add_cyl(bk, 0.024, 0.024, 0.52, Vector3(0.0, 0.52, -0.44), mats["bike_teal"], 6, Vector3(0.55, 0.0, 0.0)) # seat stay
	_add_cyl(bk, 0.024, 0.024, 0.62, Vector3(0.0, 0.64, 0.46), mats["bike_teal"], 6, Vector3(-0.28, 0.0, 0.0)) # front fork
	# Handlebars + dark rubber grips + vintage chrome headlamp + leather saddle + rear rack + front woven basket
	_add_cyl(bk, 0.022, 0.022, 0.54, Vector3(0.0, 0.96, 0.36), mats["bike_chrome"], 6, Vector3(0.0, 0.0, PI * 0.5))
	for gx in [-0.27, 0.27]:
		_add_cyl(bk, 0.030, 0.030, 0.12, Vector3(gx, 0.96, 0.36), mats["bike_tire"], 6, Vector3(0.0, 0.0, PI * 0.5))
	_add_cyl(bk, 0.055, 0.045, 0.10, Vector3(0.0, 0.80, 0.72), mats["bike_chrome"], 10, Vector3(PI * 0.5, 0.0, 0.0))
	_add_sphere(bk, 0.046, Vector3(0.0, 0.80, 0.77), mats["white_paint"], Vector3(1.0, 1.0, 0.5), 8)
	_add_box(bk, Vector3(0.20, 0.08, 0.28), Vector3(0.0, 0.88, -0.32), mats["wood_dark"])
	_add_box(bk, Vector3(0.20, 0.04, 0.38), Vector3(0.0, 0.72, -0.58), mats["metal_dark"])
	_add_box(bk, Vector3(0.32, 0.22, 0.26), Vector3(0.0, 0.84, 0.56), mats["woven_bamboo"])
	# Kickstand
	_add_cyl(bk, 0.015, 0.015, 0.38, Vector3(-0.14, 0.16, -0.18), mats["metal_dark"], 5, Vector3(0.0, 0.0, 0.48))

