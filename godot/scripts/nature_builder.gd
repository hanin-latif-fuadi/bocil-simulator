class_name NatureBuilder
extends RefCounted

## Builds a lush Studio Ghibli / BotW painterly Indonesian village ecosystem:
## - 1 iconic Hero Ghibli Tree in the open meadow with gnarled purple-brown trunk,
##   outward-normal volumetric cel-shaded crown puffs, leafy fringe cards & root wildflowers.
## - 200+ Ghibli tropical shade trees (purple-brown bark + soft cel-shaded crown puffs + leafy fringe).
## - 2,400+ wind-swept tapered meadow grass tufts (MultiMesh + zero-texture vertex wind GLSL shader).
## - 480+ clustered white daisy & yellow buttercup wildflowers.
## - 260+ rounded cel-shaded Ghibli bushes.
## - 96 coconut palms, 72 banana palms, 52 bamboo clumps, 380+ rice tufts, 115 river boulders.
## - Concrete utility poles + parabolic catenary cables + 22 wrought-iron street lamps.
## All shaders are lightweight and 100% compatible with Godot 4.8 gl_compatibility (Android).


static func build_all(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VillageNature"
	parent.add_child(root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225

	var lamp_lights: Array[OmniLight3D] = []
	var lamp_bulbs: Array[MeshInstance3D] = []
	var sway_nodes: Array[Node3D] = []

	var n_mats := _make_nature_materials(mats)
	var pad_zones := _collect_pad_zones()

	# 0. Iconic Hero Ghibli Tree standing majestically in the open sunny meadow!
	_build_hero_ghibli_tree(root, -11.0, 6.0, n_mats)

	# 1. Coconut palms (96 curved trunks + 10 arched pinnate frond cards + coconuts)
	var coconut_xforms := _scatter_coconuts(rng, pad_zones, 96)
	_build_coconut_multimesh(root, coconut_xforms, n_mats)

	# 2. Tropical Ghibli trees (200 purple-brown branching trunks + cel puffs + leafy fringe)
	var tree_xforms := _scatter_tropical_trees(rng, pad_zones, 200)
	_build_tropical_trees_multimesh(root, tree_xforms, n_mats)

	# 3. Banana palms (72 textured stems + 7 curved wind-split banana leaf cards)
	var banana_xforms := _scatter_bananas(rng, pad_zones, 72)
	_build_bananas_multimesh(root, banana_xforms, n_mats)

	# 4. Bamboo clumps (52 arching culms + feathery bamboo leaf sprays)
	var bamboo_xforms := _scatter_bamboo(rng, pad_zones, 52)
	_build_bamboo_multimesh(root, bamboo_xforms, n_mats)

	# 5. Terraced rice paddy clusters (southeast sawah + backyard sawah behind rumah/kebun)
	var rice_data := _scatter_rice_paddy(rng, pad_zones)
	_build_rice_multimesh(root, rice_data, n_mats)

	# 6. Ghibli rounded cel-shaded bushes (260)
	var bush_xforms := _scatter_bushes(rng, pad_zones, 260)
	_build_bushes_multimesh(root, bush_xforms, n_mats)

	# 7. Wind-swept meadow grass sea (2,400 tapered tufts moving in rolling breeze waves!)
	var grass_xforms := _scatter_grass_tufts(rng, pad_zones, 2400)
	_build_grass_tufts_multimesh(root, grass_xforms, n_mats)

	# 8. Wildflower drifts — white daisies (aster) & yellow buttercups (480 clusters!)
	var flower_data := _scatter_flowers(rng, pad_zones, 480)
	_build_flowers_multimesh(root, flower_data, n_mats)

	# 9. River & hillside boulders (115 textured stones)
	var rock_xforms := _scatter_rocks(rng, pad_zones, 115)
	_build_rocks_multimesh(root, rock_xforms, n_mats)

	# 10. Concrete utility poles + parabolic catenary cables along ROAD_POLYLINES[0] & [1]
	_build_utility_lines(root, n_mats)

	# 11. Wrought-iron village street lamps (22 warm shadow-free OmniLight3D!)
	_build_street_lamps(root, n_mats, lamp_lights, lamp_bulbs)

	# 12. Lightweight locally-pivoted hero sway props
	_build_hero_sway_props(root, n_mats, sway_nodes)

	return {
		"lamp_lights": lamp_lights,
		"lamp_bulbs": lamp_bulbs,
		"sway_nodes": sway_nodes,
	}


# ---------------------------------------------------------------------------
# Painterly Ghibli GLSL Shaders (gl_compatibility Android-safe!)
# ---------------------------------------------------------------------------

static func _make_ghibli_canopy_shader(wind_amp: float, h_min: float, h_max: float, with_instance_col: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back;

uniform vec3 color_highlight : source_color = vec3(0.56, 0.80, 0.30);
uniform vec3 color_mid : source_color = vec3(0.30, 0.58, 0.29);
uniform vec3 color_shadow : source_color = vec3(0.18, 0.36, 0.31);
uniform vec3 shadow_light_tint = vec3(0.36, 0.49, 0.56);
uniform vec3 mid_light_tint = vec3(0.88, 0.94, 0.86);
uniform vec3 hi_light_tint = vec3(1.18, 1.20, 0.88);
uniform float wind_strength = 0.14;
uniform float grad_min = 2.8;
uniform float grad_max = 6.6;
uniform bool use_inst_color = true;

varying float v_grad;
varying float v_dapple;
varying vec3 v_inst;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_fac = clamp((VERTEX.y - grad_min) / max(grad_max - grad_min, 0.5), 0.0, 1.0);
	float sway = sin(TIME * 1.45 + wp.x * 0.22 + wp.z * 0.17) + cos(TIME * 0.95 + wp.z * 0.31) * 0.5;
	float flutter = sin(TIME * 3.1 + VERTEX.x * 1.7 + VERTEX.z * 1.5) * 0.22;
	VERTEX.x += (sway + flutter) * wind_strength * (0.25 + h_fac * 0.75);
	VERTEX.z += sway * wind_strength * 0.45 * (0.25 + h_fac * 0.75);
	v_grad = h_fac;
	v_dapple = sin(wp.x * 1.1 + wp.y * 0.8) * cos(wp.z * 1.05 - wp.y * 0.6);
	v_inst = use_inst_color ? COLOR.rgb : vec3(1.0);
}

void fragment() {
	float t = clamp(v_grad + v_dapple * 0.14, 0.0, 1.0);
	vec3 base = mix(color_shadow, color_mid, smoothstep(0.05, 0.52, t));
	base = mix(base, color_highlight, smoothstep(0.48, 0.95, t));
	ALBEDO = base * v_inst;
	ROUGHNESS = 0.90;
	SPECULAR = 0.10;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0) * mix(0.32, 1.0, ATTENUATION);
		float b1 = smoothstep(0.28, 0.50, lit);
		float b2 = smoothstep(0.68, 0.88, lit);
		vec3 lt = mix(shadow_light_tint, mid_light_tint, b1);
		lt = mix(lt, hi_light_tint, b2);
		DIFFUSE_LIGHT += lt * lc * 0.90;
	} else {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.42)) * nl * 0.80;
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("wind_strength", wind_amp)
	sm.set_shader_parameter("grad_min", h_min)
	sm.set_shader_parameter("grad_max", h_max)
	sm.set_shader_parameter("use_inst_color", with_instance_col)
	return sm


static func _make_ghibli_grass_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;

uniform vec3 root_col : source_color = vec3(0.18, 0.36, 0.27);
uniform vec3 mid_col : source_color = vec3(0.37, 0.62, 0.28);
uniform vec3 tip_col : source_color = vec3(0.76, 0.86, 0.34);
uniform vec3 wave_col : source_color = vec3(0.86, 0.92, 0.42);

varying float v_tip;
varying float v_wave;
varying vec3 v_inst;

void vertex() {
	vec3 origin_w = MODEL_MATRIX[3].xyz;
	float t = clamp(UV.y, 0.0, 1.0);
	float gust = sin(origin_w.x * 0.13 + origin_w.z * 0.09 + TIME * 1.55);
	float rustle = sin(origin_w.x * 0.55 - origin_w.z * 0.42 + TIME * 2.85) * 0.35;
	float bend = (gust * 0.65 + rustle + 0.28) * t * t;
	VERTEX.x += bend * 0.32;
	VERTEX.z += bend * 0.16;
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_tip = t;
	v_wave = smoothstep(0.15, 0.95, gust * 0.5 + 0.5);
	v_inst = COLOR.rgb;
}

void fragment() {
	vec3 col = mix(root_col, mid_col, smoothstep(0.0, 0.55, v_tip));
	col = mix(col, tip_col, smoothstep(0.45, 1.0, v_tip));
	col = mix(col, wave_col, v_wave * v_tip * 0.45);
	ALBEDO = col * v_inst;
	ROUGHNESS = 0.86;
	SPECULAR = 0.12;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0) * mix(0.45, 1.0, ATTENUATION);
		vec3 lt = mix(vec3(0.42, 0.54, 0.58), vec3(1.02, 1.04, 0.86), smoothstep(0.28, 0.72, lit));
		DIFFUSE_LIGHT += lt * lc * 0.90;
	} else {
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.40)) * 0.75;
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


static func _make_ghibli_trunk_shader(base_tex: Texture2D, tint: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;

uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform vec3 tint_col : source_color = vec3(0.46, 0.35, 0.40);
uniform vec3 uv_scale = vec3(1.0, 2.0, 1.0);

void fragment() {
	vec3 tex_c = has_tex ? texture(bark_tex, UV * uv_scale.xy).rgb : vec3(0.75);
	// Soft painterly purple-brown bark tone matching Ghibli anime palette!
	ALBEDO = mix(tex_c * tint_col * 1.45, tint_col, 0.38);
	ROUGHNESS = 0.92;
	SPECULAR = 0.08;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0) * mix(0.32, 1.0, ATTENUATION);
		vec3 lt = mix(vec3(0.36, 0.36, 0.48), vec3(1.05, 0.98, 0.88), smoothstep(0.26, 0.62, lit));
		DIFFUSE_LIGHT += lt * lc * 0.90;
	} else {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.40)) * nl * 0.82;
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tint_col", tint)
	if base_tex != null:
		sm.set_shader_parameter("bark_tex", base_tex)
		sm.set_shader_parameter("has_tex", true)
	return sm


# ---------------------------------------------------------------------------
# Materials Preparation
# ---------------------------------------------------------------------------

static func _make_nature_materials(mats: Dictionary) -> Dictionary:
	var out: Dictionary = {}

	var base_tree_bark := _get_mat(mats, "tree_bark", Color(0.42, 0.32, 0.36), 0.92)
	var base_palm_bark := _get_mat(mats, "palm_bark", Color(0.46, 0.35, 0.32), 0.90)

	# Painterly Ghibli shaders
	out["hero_trunk"] = _make_ghibli_trunk_shader(base_tree_bark.albedo_texture, Color(0.45, 0.34, 0.39))
	out["tree_bark"] = _make_ghibli_trunk_shader(base_tree_bark.albedo_texture, Color(0.44, 0.33, 0.38))
	out["palm_bark"] = _make_ghibli_trunk_shader(base_palm_bark.albedo_texture, Color(0.48, 0.37, 0.34))
	out["hero_canopy"] = _make_ghibli_canopy_shader(0.14, 4.2, 11.4, false)
	out["tree_canopy"] = _make_ghibli_canopy_shader(0.13, 2.8, 6.8, true)
	out["bush_canopy"] = _make_ghibli_canopy_shader(0.06, 0.0, 1.35, true)
	out["meadow_grass"] = _make_ghibli_grass_shader()

	# Warm harmonized secondary flora & props
	out["coconut_fruit"] = _make_color_mat(Color(0.40, 0.31, 0.20), 0.78)
	out["banana_stem"] = _tint_mat(_get_mat(mats, "bamboo", Color(0.42, 0.56, 0.22), 0.78), Color(0.76, 0.96, 0.62), 0.76)

	var base_bamboo := _get_mat(mats, "bamboo", Color(0.52, 0.60, 0.28), 0.72)
	var bamboo_mm := base_bamboo.duplicate() as StandardMaterial3D
	bamboo_mm.vertex_color_use_as_albedo = true
	out["bamboo_culm"] = bamboo_mm

	var base_stone := _get_mat(mats, "stone_foundation", Color(0.52, 0.50, 0.48), 0.90)
	var rock_mm := base_stone.duplicate() as StandardMaterial3D
	rock_mm.uv1_triplanar = true
	rock_mm.uv1_scale = Vector3(0.75, 0.75, 0.75)
	rock_mm.vertex_color_use_as_albedo = true
	out["rock"] = rock_mm

	var base_concrete := _get_mat(mats, "concrete", Color(0.70, 0.69, 0.66), 0.90)
	var pole_mat := base_concrete.duplicate() as StandardMaterial3D
	pole_mat.uv1_triplanar = true
	pole_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	out["concrete_pole"] = pole_mat

	var base_iron := _get_mat(mats, "wrought_iron", Color(0.18, 0.20, 0.22), 0.56, 0.68)
	var iron_mat := base_iron.duplicate() as StandardMaterial3D
	iron_mat.uv1_triplanar = true
	iron_mat.uv1_scale = Vector3(1.2, 1.2, 1.2)
	out["wrought_iron"] = iron_mat

	out["insulator"] = _make_color_mat(Color(0.86, 0.91, 0.93), 0.28, 0.10)
	out["cable"] = _make_color_mat(Color(0.11, 0.11, 0.14), 0.62, 0.20, true)

	# Harmonized alpha-scissor foliage fringe cards
	out["palm_frond"] = _prep_foliage_card(mats, "palm_frond", Color(0.32, 0.58, 0.20), 0.76, true, Color(0.98, 1.02, 0.78))
	out["foliage_fringe"] = _prep_foliage_card(mats, "foliage_cluster", Color(0.28, 0.54, 0.22), 0.84, true, Color(0.94, 1.02, 0.76))
	out["hero_fringe"] = _prep_foliage_card(mats, "foliage_cluster", Color(0.30, 0.56, 0.22), 0.84, false, Color(0.96, 1.04, 0.74))
	out["banana_leaf"] = _prep_foliage_card(mats, "banana_leaf", Color(0.32, 0.62, 0.20), 0.66, true, Color(0.98, 1.02, 0.78))
	out["banana_leaf_hero"] = _prep_foliage_card(mats, "banana_leaf", Color(0.32, 0.62, 0.20), 0.66, false, Color(0.98, 1.02, 0.78))
	out["bamboo_leaf"] = _prep_foliage_card(mats, "bamboo_leaf", Color(0.28, 0.52, 0.20), 0.74, true, Color(0.92, 0.98, 0.74))
	out["rice_stalk"] = _prep_foliage_card(mats, "rice_stalk", Color(0.46, 0.64, 0.20), 0.78, true, Color(0.98, 1.02, 0.76))

	# Flowers (white daisies & yellow buttercups) + green stem dot
	out["flower_petal"] = _make_color_mat(Color(1.0, 1.0, 0.98), 0.72, 0.0, true, true)
	out["flower_center"] = _make_color_mat(Color(0.96, 0.74, 0.14), 0.70, 0.0, false, false)
	return out


static func _prep_foliage_card(
	mats: Dictionary,
	key: String,
	fallback_col: Color,
	rough: float,
	use_instance_color: bool,
	albedo_tint: Color = Color.WHITE
) -> StandardMaterial3D:
	var sm: StandardMaterial3D
	if mats.has(key) and mats[key] is StandardMaterial3D:
		sm = (mats[key] as StandardMaterial3D).duplicate() as StandardMaterial3D
		sm.albedo_color = albedo_tint
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		sm.alpha_scissor_threshold = 0.45
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		sm = _make_color_mat(fallback_col if not use_instance_color else Color.WHITE, rough, 0.0, true, use_instance_color)
	sm.vertex_color_use_as_albedo = use_instance_color
	return sm


static func _tint_mat(src: StandardMaterial3D, tint: Color, rough_override: float = -1.0) -> StandardMaterial3D:
	var dup := src.duplicate() as StandardMaterial3D
	dup.albedo_color = tint
	if rough_override >= 0.0:
		dup.roughness = rough_override
	return dup


static func _get_mat(mats: Dictionary, key: String, fallback_col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	if mats.has(key) and mats[key] is StandardMaterial3D:
		return mats[key] as StandardMaterial3D
	return _make_color_mat(fallback_col, rough, metal)


static func _make_color_mat(col: Color, rough: float = 0.8, metal: float = 0.0, double_sided: bool = false, use_instance_color: bool = false) -> StandardMaterial3D:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.roughness = rough
	sm.metallic = metal
	if double_sided:
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if use_instance_color:
		sm.vertex_color_use_as_albedo = true
	return sm


# ---------------------------------------------------------------------------
# Placement & Exclusion Helpers
# ---------------------------------------------------------------------------

static func _collect_pad_zones() -> Array[Dictionary]:
	var zones: Array[Dictionary] = []
	for loc in TerrainData.LOCATIONS:
		var pr: float = float(loc.pad_r)
		if pr > 0.5:
			zones.append({"x": float(loc.x), "z": float(loc.z), "r": pr + 1.4, "id": str(loc.id)})
		zones.append({"x": float(loc.ix), "z": float(loc.iz), "r": 3.4, "id": str(loc.id) + "_ix"})
	for nh in TerrainData.NEIGHBOR_HOUSES:
		zones.append({"x": float(nh.x), "z": float(nh.z), "r": float(nh.pad_r) + 1.2, "id": "nh"})
	# Protect hero tree, backyard pens, depot galon, lapak jalan, bench/ontel
	zones.append({"x": -11.0, "z": 6.0, "r": 5.8, "id": "hero_ghibli_tree"})
	zones.append({"x": -29.0, "z": -19.2, "r": 5.0, "id": "kandang_ayam"})
	zones.append({"x": -15.5, "z": -21.2, "r": 5.0, "id": "kandang_kambing"})
	zones.append({"x": -14.8, "z": -10.8, "r": 4.2, "id": "depot_galon"})
	zones.append({"x": -3.2, "z": -7.2, "r": 3.6, "id": "lapak_jalan"})
	zones.append({"x": -17.8, "z": -7.8, "r": 3.0, "id": "bench_ontel"})
	return zones


static func _is_inside_pad(x: float, z: float, zones: Array[Dictionary], extra: float = 0.0) -> bool:
	for z_info in zones:
		var dx: float = x - float(z_info.x)
		var dz: float = z - float(z_info.z)
		var r: float = float(z_info.r) + extra
		if dx * dx + dz * dz < r * r:
			return true
	return false


static func _is_in_backyard_sawah(x: float, z: float) -> bool:
	return x > -31.0 and x < -1.0 and z > -37.0 and z < -25.0


static func _is_valid_tree_spot(x: float, z: float, zones: Array[Dictionary], min_road: float = 4.2, min_river: float = 6.2) -> bool:
	if absf(x) > 146.0 or absf(z) > 146.0:
		return false
	if TerrainData.road_distance(x, z) < min_road:
		return false
	if TerrainData.river_distance(x, z) < min_river:
		return false
	if TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z):
		return false
	if TerrainData.get_height(x, z) < TerrainData.WATER_LEVEL + 0.35:
		return false
	if _is_inside_pad(x, z, zones, 0.0):
		return false
	return true


static func _make_multimesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D], colors: Array[Color] = []) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var use_col: bool = colors.size() == xforms.size() and xforms.size() > 0
	mm.use_colors = use_col
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if use_col:
			mm.set_instance_color(i, colors[i])
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2 = Vector2.ZERO, uvb: Vector2 = Vector2.RIGHT, uvc: Vector2 = Vector2.UP) -> void:
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _add_crown_puff(st: SurfaceTool, center: Vector3, radii: Vector3, crown_origin: Vector3) -> void:
	## Rounded volumetric puff whose normals are pushed outward from crown_origin
	## so cel-shading paints soft cohesive Studio Ghibli light/shadow bands across the whole tree!
	var rings: int = 5
	var segs: int = 9
	for r_i in range(rings):
		var v0: float = float(r_i) / float(rings) * PI
		var v1: float = float(r_i + 1) / float(rings) * PI
		for s_i in range(segs):
			var u0: float = float(s_i) / float(segs) * TAU
			var u1: float = float(s_i + 1) / float(segs) * TAU
			var p00 := center + Vector3(sin(v0) * cos(u0) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u0) * radii.z)
			var p10 := center + Vector3(sin(v0) * cos(u1) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u1) * radii.z)
			var p01 := center + Vector3(sin(v1) * cos(u0) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u0) * radii.z)
			var p11 := center + Vector3(sin(v1) * cos(u1) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u1) * radii.z)
			if r_i > 0:
				_tri_puff(st, p00, p01, p10, center, crown_origin)
			if r_i < rings - 1:
				_tri_puff(st, p10, p01, p11, center, crown_origin)


static func _tri_puff(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, puff_center: Vector3, crown_origin: Vector3) -> void:
	for p in [a, b, c]:
		var n_local: Vector3 = (p - puff_center).normalized()
		var n_crown: Vector3 = (p - crown_origin).normalized()
		st.set_normal(n_crown.lerp(n_local, 0.28).normalized())
		st.add_vertex(p)


static func _add_arched_card(
	st: SurfaceTool,
	origin: Vector3,
	yaw: float,
	length: float,
	width: float,
	arch_lift: float,
	droop: float,
	segs: int = 4,
	v_fold: float = 0.08
) -> void:
	var dir := Vector3(cos(yaw), 0.0, sin(yaw))
	var side := Vector3(-sin(yaw), 0.0, cos(yaw))
	var hw: float = width * 0.5
	for s in range(segs):
		var t0: float = float(s) / float(segs)
		var t1: float = float(s + 1) / float(segs)
		var c0 := origin + dir * (t0 * length) + Vector3.UP * (sin(t0 * PI * 0.72) * arch_lift - t0 * t0 * droop)
		var c1 := origin + dir * (t1 * length) + Vector3.UP * (sin(t1 * PI * 0.72) * arch_lift - t1 * t1 * droop)
		var l0 := c0 - side * hw - Vector3.UP * v_fold
		var r0 := c0 + side * hw - Vector3.UP * v_fold
		var l1 := c1 - side * hw - Vector3.UP * v_fold
		var r1 := c1 + side * hw - Vector3.UP * v_fold
		var v0: float = 1.0 - t0
		var v1: float = 1.0 - t1
		_tri(st, l0, c1, c0, Vector2(0.0, v0), Vector2(0.5, v1), Vector2(0.5, v0))
		_tri(st, l0, l1, c1, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(0.5, v1))
		_tri(st, c0, c1, r0, Vector2(0.5, v0), Vector2(0.5, v1), Vector2(1.0, v0))
		_tri(st, r0, c1, r1, Vector2(1.0, v0), Vector2(0.5, v1), Vector2(1.0, v1))


static func _add_cluster_card(st: SurfaceTool, center: Vector3, yaw: float, pitch: float, roll: float, size: float, bow: float = 0.22) -> void:
	var b := Basis.from_euler(Vector3(pitch, yaw, roll))
	var hs: float = size * 0.5
	var p_bl := center + b * Vector3(-hs, -hs, -bow * 0.3)
	var p_br := center + b * Vector3(hs, -hs, -bow * 0.3)
	var p_tl := center + b * Vector3(-hs, hs, -bow * 0.3)
	var p_tr := center + b * Vector3(hs, hs, -bow * 0.3)
	var p_mid := center + b * Vector3(0.0, 0.0, bow)
	_tri(st, p_bl, p_tl, p_mid, Vector2(0.0, 1.0), Vector2(0.0, 0.0), Vector2(0.5, 0.5))
	_tri(st, p_tl, p_tr, p_mid, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 0.5))
	_tri(st, p_tr, p_br, p_mid, Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.5, 0.5))
	_tri(st, p_br, p_bl, p_mid, Vector2(1.0, 1.0), Vector2(0.0, 1.0), Vector2(0.5, 0.5))


static func _add_upright_crossed_card(st: SurfaceTool, base_pos: Vector3, yaw: float, width: float, height: float, flare: float = 0.14) -> void:
	var side := Vector3(cos(yaw), 0.0, sin(yaw))
	var fwd := Vector3(-sin(yaw), 0.0, cos(yaw))
	var hw0: float = width * 0.5
	var hw1: float = width * 0.56
	var bl := base_pos - side * hw0
	var br := base_pos + side * hw0
	var tl := base_pos - side * hw1 + Vector3.UP * height + fwd * flare
	var tr := base_pos + side * hw1 + Vector3.UP * height + fwd * flare
	_tri(st, bl, tl, br, Vector2(0.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 1.0))
	_tri(st, br, tl, tr, Vector2(1.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0))


# ---------------------------------------------------------------------------
# 0. Iconic Hero Ghibli Tree in the open meadow (-11.0, 6.0)
# ---------------------------------------------------------------------------

static func _build_hero_ghibli_tree(parent: Node3D, x: float, z: float, n_mats: Dictionary) -> void:
	var y: float = TerrainData.get_height(x, z) - 0.35
	var tg := Node3D.new()
	tg.name = "HeroGhibliTree"
	tg.position = Vector3(x, y, z)
	parent.add_child(tg)

	# Gnarled flaring roots + sweeping purple-brown boughs
	var tst := SurfaceTool.new()
	tst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(5):
		var ra: float = float(ri) * TAU / 5.0 + 0.25
		_add_taper_cyl_uv(tst, Vector3(cos(ra) * 1.9, -0.2, sin(ra) * 1.9), Vector3(cos(ra) * 0.45, 1.65, sin(ra) * 0.45), 0.36, 0.28, 7)
	_add_taper_cyl_uv(tst, Vector3(0.0, -0.3, 0.0), Vector3(0.18, 2.8, 0.10), 1.05, 0.72, 9)
	_add_taper_cyl_uv(tst, Vector3(0.18, 2.6, 0.10), Vector3(-0.15, 5.2, 0.22), 0.72, 0.48, 8)
	for bi in range(5):
		var ba: float = float(bi) * TAU / 5.0 + 0.4
		var b_mid := Vector3(cos(ba) * 1.65, 5.45 + (bi % 2) * 0.55, sin(ba) * 1.65)
		var b_tip := Vector3(cos(ba) * 3.45, 6.75 + (bi % 2) * 0.65, sin(ba) * 3.45)
		_add_taper_cyl_uv(tst, Vector3(0.0, 4.35, 0.12), b_mid, 0.36, 0.24, 6)
		_add_taper_cyl_uv(tst, b_mid, b_tip, 0.24, 0.12, 5)
	tst.generate_normals()
	var t_mi := MeshInstance3D.new()
	t_mi.mesh = tst.commit()
	t_mi.material_override = n_mats["hero_trunk"]
	tg.add_child(t_mi)

	# Lush volumetric crown puffs with outward-pushed Ghibli normals!
	var cst := SurfaceTool.new()
	cst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var co := Vector3(0.0, 6.9, 0.0)
	_add_crown_puff(cst, Vector3(0.0, 8.6, 0.0), Vector3(3.6, 2.35, 3.5), co)
	_add_crown_puff(cst, Vector3(-2.6, 7.1, 1.4), Vector3(2.85, 1.95, 2.75), co)
	_add_crown_puff(cst, Vector3(2.7, 7.2, -1.2), Vector3(2.75, 1.85, 2.85), co)
	_add_crown_puff(cst, Vector3(1.1, 6.8, 2.6), Vector3(2.65, 1.80, 2.55), co)
	_add_crown_puff(cst, Vector3(-1.3, 6.9, -2.5), Vector3(2.60, 1.85, 2.50), co)
	_add_crown_puff(cst, Vector3(-3.4, 6.4, -0.7), Vector3(2.15, 1.45, 2.20), co)
	_add_crown_puff(cst, Vector3(3.3, 6.5, 1.1), Vector3(2.20, 1.50, 2.15), co)
	_add_crown_puff(cst, Vector3(-0.6, 10.1, 0.4), Vector3(2.55, 1.65, 2.40), co)
	_add_crown_puff(cst, Vector3(1.1, 9.7, -0.6), Vector3(2.15, 1.45, 2.10), co)
	_add_crown_puff(cst, Vector3(0.2, 6.0, 0.1), Vector3(2.90, 1.35, 2.85), co)
	var c_mi := MeshInstance3D.new()
	c_mi.mesh = cst.commit()
	c_mi.material_override = n_mats["hero_canopy"]
	tg.add_child(c_mi)

	# Delicate outer leafy alpha-scissor silhouette fringe cards
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fi in range(12):
		var fa: float = float(fi) * TAU / 12.0
		var r_f: float = 4.2 if fi % 2 == 0 else 3.3
		var yf: float = 6.7 if fi % 2 == 0 else 9.1
		_add_cluster_card(fst, Vector3(cos(fa) * r_f, yf, sin(fa) * r_f), fa + PI * 0.5, -0.35, 0.08 * (fi % 3 - 1), 2.85, 0.35)
	fst.generate_normals()
	var f_mi := MeshInstance3D.new()
	f_mi.mesh = fst.commit()
	f_mi.material_override = n_mats["hero_fringe"]
	tg.add_child(f_mi)

	# Soft mossy rocks nestled around the hero roots
	var r_mesh_st := SurfaceTool.new()
	r_mesh_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_icoball_uv(r_mesh_st, Vector3(2.0, 0.45, 1.1), Vector3(0.85, 0.52, 0.72))
	_add_icoball_uv(r_mesh_st, Vector3(-2.1, 0.38, -0.9), Vector3(0.72, 0.44, 0.65))
	r_mesh_st.generate_normals()
	var r_mi := MeshInstance3D.new()
	r_mi.mesh = r_mesh_st.commit()
	r_mi.material_override = n_mats["rock"]
	tg.add_child(r_mi)


# ---------------------------------------------------------------------------
# 1. Coconut Palms (96 curved trunks + 10 arched pinnate frond cards + coconuts)
# ---------------------------------------------------------------------------

static func _scatter_coconuts(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 28:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < int(target * 0.55):
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(24.0, 92.0)
			x = cos(ang) * dist
			z = sin(ang) * dist
		else:
			x = rng.randf_range(-98.0, 88.0)
			z = rng.randf_range(-78.0, 96.0)
		if not _is_valid_tree_spot(x, z, zones, 4.4, 6.2):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.18
		var s: float = rng.randf_range(0.86, 1.24)
		var rot_y: float = rng.randf_range(0.0, TAU)
		var b := Basis().rotated(Vector3.UP, rot_y).scaled(Vector3(s, s * rng.randf_range(0.92, 1.16), s))
		out.append(Transform3D(b, Vector3(x, y, z)))
	return out


static func _build_coconut_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var trunk_mesh := _create_curved_palm_trunk_mesh()
	var crown_mesh := _create_palm_fronds_mesh()
	var nut_mesh := _create_coconut_cluster_mesh()

	var frond_cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1101
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.88, 1.08)
		frond_cols.append(Color(v * rng.randf_range(0.96, 1.06), v * 1.02, v * rng.randf_range(0.82, 0.94)))

	_make_multimesh(parent, "CoconutTrunks", trunk_mesh, n_mats["palm_bark"], xforms)
	_make_multimesh(parent, "CoconutFronds", crown_mesh, n_mats["palm_frond"], xforms, frond_cols)
	_make_multimesh(parent, "CoconutFruits", nut_mesh, n_mats["coconut_fruit"], xforms)


static func _palm_top_pos(t: float) -> Vector3:
	return Vector3(sin(t * 1.45) * 1.25, t * 8.6, t * t * 0.48)


static func _create_curved_palm_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 10
	var segs: int = 8
	for i in range(rings):
		var t0: float = float(i) / float(rings)
		var t1: float = float(i + 1) / float(rings)
		var c0 := _palm_top_pos(t0)
		var c1 := _palm_top_pos(t1)
		var r0: float = lerpf(0.32, 0.13, t0) * (1.0 + 0.06 * sin(float(i) * 3.1))
		var r1: float = lerpf(0.32, 0.13, t1)
		for j in range(segs):
			var a0: float = float(j) / float(segs) * TAU
			var a1: float = float(j + 1) / float(segs) * TAU
			var u0: float = float(j) / float(segs)
			var u1: float = float(j + 1) / float(segs)
			var p00 := c0 + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
			var p10 := c0 + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
			var p01 := c1 + Vector3(cos(a0) * r1, 0.0, sin(a0) * r1)
			var p11 := c1 + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
			_tri(st, p10, p01, p00, Vector2(u1, t0), Vector2(u0, t1), Vector2(u0, t0))
			_tri(st, p11, p01, p10, Vector2(u1, t1), Vector2(u0, t1), Vector2(u1, t0))
	st.generate_normals()
	return st.commit()


static func _create_palm_fronds_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _palm_top_pos(1.0)
	for f in range(6):
		var yaw: float = float(f) / 6.0 * TAU + 0.18
		_add_arched_card(st, top, yaw, 3.85, 2.35, 1.05, 2.35, 5, 0.16)
	for f in range(4):
		var yaw: float = float(f) / 4.0 * TAU + 0.62
		_add_arched_card(st, top + Vector3.UP * 0.12, yaw, 3.15, 2.05, 1.95, 1.45, 5, 0.12)
	st.generate_normals()
	return st.commit()


static func _create_coconut_cluster_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _palm_top_pos(0.95) + Vector3(0.0, -0.26, 0.0)
	for i in range(5):
		var a: float = float(i) * TAU / 5.0 + 0.3
		var center := top + Vector3(cos(a) * 0.25, -0.06 * (i % 2), sin(a) * 0.25)
		_add_icoball_uv(st, center, Vector3(0.16, 0.19, 0.16))
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 2. Tropical Ghibli Shade Trees (200 cel-shaded puffy crowns + leafy fringe!)
# ---------------------------------------------------------------------------

static func _scatter_tropical_trees(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 30:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < 75:
			x = rng.randf_range(40.0, 126.0)
			z = rng.randf_range(-62.0, 48.0)
		elif out.size() < 145:
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(46.0, 108.0)
			x = cos(ang) * dist
			z = sin(ang) * dist
		else:
			var ang2: float = rng.randf_range(0.0, TAU)
			var dist2: float = rng.randf_range(98.0, 144.0)
			x = cos(ang2) * dist2
			z = sin(ang2) * dist2
		if not _is_valid_tree_spot(x, z, zones, 4.4, 6.2):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.30
		var s: float = rng.randf_range(0.88, 1.65)
		if Vector2(x, z).length() > 96.0:
			s *= 1.25
		var rot_y: float = rng.randf_range(0.0, TAU)
		var b := Basis().rotated(Vector3.UP, rot_y).scaled(Vector3(s, s * rng.randf_range(0.92, 1.18), s))
		out.append(Transform3D(b, Vector3(x, y, z)))
	return out


static func _build_tropical_trees_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var trunk_mesh := _create_branching_trunk_mesh()
	var puff_mesh := _create_ghibli_tree_puffs_mesh()
	var fringe_mesh := _create_ghibli_tree_fringe_mesh()

	var cols: Array[Color] = []
	var f_cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2202
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.88, 1.10)
		var warm: float = rng.randf_range(0.92, 1.12)
		cols.append(Color(v * warm, v * rng.randf_range(0.96, 1.06), v * rng.randf_range(0.88, 1.00)))
		f_cols.append(Color(v * warm, v * 1.04, v * 0.86))

	_make_multimesh(parent, "TropicalTrunks", trunk_mesh, n_mats["tree_bark"], xforms)
	_make_multimesh(parent, "TropicalGhibliCrowns", puff_mesh, n_mats["tree_canopy"], xforms, cols)
	_make_multimesh(parent, "TropicalFoliageFringe", fringe_mesh, n_mats["foliage_fringe"], xforms, f_cols)


static func _create_branching_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_taper_cyl_uv(st, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 1.25, 0.0), 0.62, 0.36, 7)
	_add_taper_cyl_uv(st, Vector3(0.0, 1.15, 0.0), Vector3(0.0, 3.5, 0.0), 0.36, 0.24, 7)
	for i in range(4):
		var a: float = float(i) * TAU / 4.0 + 0.35
		var tip := Vector3(cos(a) * 1.75, 4.70 + (i % 2) * 0.45, sin(a) * 1.75)
		_add_taper_cyl_uv(st, Vector3(0.0, 2.45 + (i % 2) * 0.25, 0.0), tip, 0.19, 0.10, 5)
	st.generate_normals()
	return st.commit()


static func _create_ghibli_tree_puffs_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var co := Vector3(0.0, 4.35, 0.0)
	_add_crown_puff(st, Vector3(0.0, 5.25, 0.0), Vector3(2.35, 1.65, 2.25), co)
	_add_crown_puff(st, Vector3(-1.55, 4.35, 0.65), Vector3(1.85, 1.30, 1.80), co)
	_add_crown_puff(st, Vector3(1.45, 4.40, -0.75), Vector3(1.75, 1.28, 1.80), co)
	_add_crown_puff(st, Vector3(0.25, 4.20, 1.45), Vector3(1.70, 1.22, 1.65), co)
	_add_crown_puff(st, Vector3(-0.35, 4.30, -1.40), Vector3(1.65, 1.20, 1.60), co)
	_add_crown_puff(st, Vector3(0.45, 6.25, 0.22), Vector3(1.55, 1.08, 1.50), co)
	return st.commit()


static func _create_ghibli_tree_fringe_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		_add_cluster_card(st, Vector3(cos(a) * 2.45, 4.35 + (i % 2) * 0.9, sin(a) * 2.45), a + PI * 0.5, -0.35, 0.08 * (i % 2 * 2 - 1), 2.35, 0.28)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 3. Banana Trees (72 textured stems + 7 curved split banana_leaf cards)
# ---------------------------------------------------------------------------

static func _scatter_bananas(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var anchors: Array[Vector2] = [
		Vector2(-26.0, -21.0), Vector2(-13.0, -22.0), Vector2(-33.0, -14.0),
		Vector2(4.0, 15.0), Vector2(36.0, 16.0), Vector2(-48.0, 4.0),
		Vector2(-46.0, -44.0), Vector2(54.0, 28.0), Vector2(-26.0, 52.0),
		Vector2(20.0, 46.0), Vector2(44.0, -32.0),
	]
	var tries: int = 0
	while out.size() < target and tries < target * 30:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < int(target * 0.72):
			var anc: Vector2 = anchors[rng.randi() % anchors.size()]
			x = anc.x + rng.randf_range(-10.0, 10.0)
			z = anc.y + rng.randf_range(-10.0, 10.0)
		else:
			x = rng.randf_range(-62.0, 56.0)
			z = rng.randf_range(-42.0, 62.0)
		if not _is_valid_tree_spot(x, z, zones, 3.8, 5.2):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.12
		var s: float = rng.randf_range(0.84, 1.28)
		var b := Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
		out.append(Transform3D(b, Vector3(x, y, z)))
	return out


static func _build_bananas_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var stem_mesh := _create_banana_stem_mesh()
	var leaf_mesh := _create_banana_leaves_mesh()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3303
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.88, 1.08)
		cols.append(Color(v * rng.randf_range(0.95, 1.06), v * 1.04, v * 0.86))
	_make_multimesh(parent, "BananaStems", stem_mesh, n_mats["banana_stem"], xforms)
	_make_multimesh(parent, "BananaLeaves", leaf_mesh, n_mats["banana_leaf"], xforms, cols)


static func _create_banana_stem_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_taper_cyl_uv(st, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 2.75, 0.0), 0.19, 0.11, 7)
	st.generate_normals()
	return st.commit()


static func _create_banana_leaves_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 2.65, 0.0)
	for i in range(7):
		var yaw: float = float(i) / 7.0 * TAU + (0.18 if i % 2 == 0 else -0.10)
		var length: float = 2.55 if i % 2 == 0 else 2.15
		var lift: float = 1.05 if i % 2 == 0 else 1.48
		var droop: float = 1.55 if i % 2 == 0 else 1.05
		_add_arched_card(st, top, yaw, length, 1.38, lift, droop, 4, 0.09)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 4. Bamboo Clumps (52 arching culms + feathery bamboo_leaf sprays)
# ---------------------------------------------------------------------------

static func _scatter_bamboo(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 40:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < 34:
			var seg_i: int = rng.randi() % (TerrainData.RIVER_PTS.size() - 1)
			var a: Vector2 = TerrainData.RIVER_PTS[seg_i]
			var b: Vector2 = TerrainData.RIVER_PTS[seg_i + 1]
			var pt: Vector2 = a.lerp(b, rng.randf())
			var perp := (b - a).normalized().rotated(PI * 0.5)
			var side_sign: float = -1.0 if rng.randf() < 0.5 else 1.0
			var offset: float = rng.randf_range(6.4, 11.2)
			x = pt.x + perp.x * offset * side_sign
			z = pt.y + perp.y * offset * side_sign
		else:
			x = rng.randf_range(44.0, 74.0)
			z = rng.randf_range(-36.0, 22.0)
		if absf(x) > 138.0 or absf(z) > 138.0:
			continue
		if TerrainData.road_distance(x, z) < 4.2 or TerrainData.river_distance(x, z) < 5.6:
			continue
		if TerrainData.on_bridge(x, z) or _is_inside_pad(x, z, zones, 0.5) or _is_in_backyard_sawah(x, z):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.15
		var s: float = rng.randf_range(0.86, 1.32)
		var b_xf := Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
		out.append(Transform3D(b_xf, Vector3(x, y, z)))
	return out


static func _build_bamboo_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var culm_mesh := _create_bamboo_culms_mesh()
	var leaf_mesh := _create_bamboo_leaves_mesh()
	var culm_cols: Array[Color] = []
	var leaf_cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4404
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.88, 1.08)
		culm_cols.append(Color(v * 0.98, v * 1.04, v * 0.84))
		leaf_cols.append(Color(v * 0.92, v * 1.04, v * 0.86))
	_make_multimesh(parent, "BambooCulms", culm_mesh, n_mats["bamboo_culm"], xforms, culm_cols)
	_make_multimesh(parent, "BambooLeaves", leaf_mesh, n_mats["bamboo_leaf"], xforms, leaf_cols)


static func _create_bamboo_culms_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		var base := Vector3(cos(a) * 0.36, 0.0, sin(a) * 0.36)
		var h: float = 7.6 if i % 2 == 0 else 6.2
		var lean: float = 1.55 if i % 2 == 0 else 1.10
		var mid := base + Vector3(cos(a) * lean * 0.35, h * 0.55, sin(a) * lean * 0.35)
		var tip := base + Vector3(cos(a) * lean, h, sin(a) * lean)
		_add_taper_cyl_uv(st, base, mid, 0.088, 0.072, 6)
		_add_taper_cyl_uv(st, mid, tip, 0.072, 0.038, 6)
	st.generate_normals()
	return st.commit()


static func _create_bamboo_leaves_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		var h: float = 7.4 if i % 2 == 0 else 6.0
		var lean: float = 1.50 if i % 2 == 0 else 1.05
		var top_pt := Vector3(cos(a) * (0.36 + lean), h, sin(a) * (0.36 + lean))
		var mid_pt := Vector3(cos(a) * (0.36 + lean * 0.65), h * 0.78, sin(a) * (0.36 + lean * 0.65))
		_add_arched_card(st, top_pt, a, 2.35, 1.85, 0.65, 1.15, 3, 0.06)
		_add_arched_card(st, top_pt, a + 1.05, 1.95, 1.65, 0.45, 0.95, 3, 0.05)
		_add_arched_card(st, mid_pt, a - 0.85, 2.05, 1.65, 0.45, 1.05, 3, 0.05)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 5. Terraced Rice Paddy (southeast sawah + backyard sawah behind rumah/kebun)
# ---------------------------------------------------------------------------

static func _scatter_rice_paddy(rng: RandomNumberGenerator, zones: Array[Dictionary]) -> Dictionary:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var z: float = 35.0
	while z <= 77.0:
		var x: float = 19.0
		while x <= 67.0:
			var px: float = x + rng.randf_range(-0.45, 0.45)
			var pz: float = z + rng.randf_range(-0.45, 0.45)
			if TerrainData.is_in_sawah(px, pz) and not _is_inside_pad(px, pz, zones, -0.5):
				var py: float = TerrainData.get_height(px, pz) - 0.04
				var s: float = rng.randf_range(0.86, 1.24)
				var xf := Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.90, 1.22), s)), Vector3(px, py, pz))
				xforms.append(xf)
				var gold_t: float = clampf((py - 0.5) * 0.25 + sin(pz * 0.22) * 0.35 + 0.35, 0.0, 1.0)
				colors.append(Color(0.76, 0.96, 0.58).lerp(Color(1.06, 0.92, 0.48), gold_t * 0.85))
			x += 2.35
		z += 2.35
	var bz: float = -36.5
	while bz <= -24.5:
		var bx: float = -26.5
		while bx <= -3.5:
			var px2: float = bx + rng.randf_range(-0.35, 0.35)
			var pz2: float = bz + rng.randf_range(-0.35, 0.35)
			if TerrainData.road_distance(px2, pz2) > 4.2 and not _is_inside_pad(px2, pz2, zones, -0.8):
				var py2: float = TerrainData.get_height(px2, pz2) - 0.02
				var s2: float = rng.randf_range(0.74, 1.08)
				var xf2 := Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s2, s2, s2)), Vector3(px2, py2, pz2))
				xforms.append(xf2)
				colors.append(Color(rng.randf_range(0.74, 0.88), rng.randf_range(0.94, 1.04), rng.randf_range(0.54, 0.68)))
			bx += 2.2
		bz += 2.2
	return {"xforms": xforms, "colors": colors}


static func _build_rice_multimesh(parent: Node3D, data: Dictionary, n_mats: Dictionary) -> void:
	var xforms: Array[Transform3D] = data.xforms
	var colors: Array[Color] = data.colors
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		var yaw: float = float(i) * PI / 3.0 + 0.15
		_add_upright_crossed_card(st, Vector3.ZERO, yaw, 1.15, 0.95, 0.10)
	st.generate_normals()
	_make_multimesh(parent, "SawahRiceTufts", st.commit(), n_mats["rice_stalk"], xforms, colors)


# ---------------------------------------------------------------------------
# 6. Ghibli Rounded Cel-Shaded Bushes (260)
# ---------------------------------------------------------------------------

static func _scatter_bushes(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 25:
		tries += 1
		var x: float = rng.randf_range(-112.0, 118.0)
		var z: float = rng.randf_range(-96.0, 98.0)
		if TerrainData.road_distance(x, z) < 3.1 or TerrainData.river_distance(x, z) < 5.0:
			continue
		if TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z) or _is_inside_pad(x, z, zones, -0.4):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.10
		var s: float = rng.randf_range(0.68, 1.48)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.84, s)), Vector3(x, y, z)))
	return out


static func _build_bushes_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var co := Vector3(0.0, 0.25, 0.0)
	_add_crown_puff(st, Vector3(0.0, 0.45, 0.0), Vector3(0.82, 0.62, 0.78), co)
	_add_crown_puff(st, Vector3(0.46, 0.34, 0.26), Vector3(0.56, 0.44, 0.52), co)
	_add_crown_puff(st, Vector3(-0.42, 0.32, -0.24), Vector3(0.52, 0.40, 0.50), co)
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5505
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.82, 1.08)
		cols.append(Color(v * rng.randf_range(0.92, 1.08), v * 1.02, v * 0.88))
	_make_multimesh(parent, "VillageBushes", st.commit(), n_mats["bush_canopy"], xforms, cols)


# ---------------------------------------------------------------------------
# 7. Wind-Swept Meadow Grass Sea (2,400 tapered tufts, vertex wind shader!)
# ---------------------------------------------------------------------------

static func _scatter_grass_tufts(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 18:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < int(target * 0.55):
			# Extra lush meadow density around the village center & hero tree!
			x = rng.randf_range(-52.0, 48.0)
			z = rng.randf_range(-44.0, 46.0)
		else:
			x = rng.randf_range(-108.0, 108.0)
			z = rng.randf_range(-96.0, 96.0)
		if TerrainData.road_distance(x, z) < 3.0 or TerrainData.river_distance(x, z) < 4.5:
			continue
		if TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z):
			continue
		# Allow grass around the hero tree roots, exclude other building pads
		var dx_h: float = x + 11.0
		var dz_h: float = z - 6.0
		var near_hero: bool = (dx_h * dx_h + dz_h * dz_h) < 34.0 and (dx_h * dx_h + dz_h * dz_h) > 3.2
		if not near_hero and _is_inside_pad(x, z, zones, -1.6):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.03
		var s: float = rng.randf_range(0.75, 1.48)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.82, 1.32), s)), Vector3(x, y, z)))
	return out


static func _build_grass_tufts_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 5 tapered arching grass blades per tuft (UV.y = 0 at root, 1 at tip for vertex wind!)
	for i in range(5):
		var a: float = float(i) * TAU / 5.0 + 0.17
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var h: float = 0.56 + float(i % 2) * 0.18
		var lean: float = 0.18 + float(i % 3) * 0.06
		var base_c := dir * 0.12
		var mid_c := dir * (0.12 + lean * 0.4) + Vector3.UP * (h * 0.55)
		var tip := dir * (0.12 + lean) + Vector3.UP * h
		_tri(st, base_c - side * 0.085, mid_c - side * 0.050, base_c + side * 0.085, Vector2(0, 0), Vector2(0, 0.55), Vector2(1, 0))
		_tri(st, base_c + side * 0.085, mid_c - side * 0.050, mid_c + side * 0.050, Vector2(1, 0), Vector2(0, 0.55), Vector2(1, 0.55))
		_tri(st, mid_c - side * 0.050, tip, mid_c + side * 0.050, Vector2(0, 0.55), Vector2(0.5, 1.0), Vector2(1, 0.55))
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7707
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.86, 1.12)
		cols.append(Color(v * rng.randf_range(0.94, 1.08), v * 1.02, v * rng.randf_range(0.84, 0.98)))
	_make_multimesh(parent, "MeadowGrassSea", st.commit(), n_mats["meadow_grass"], xforms, cols)


# ---------------------------------------------------------------------------
# 8. Wildflower Drifts (480 white aster daisies & yellow buttercups!)
# ---------------------------------------------------------------------------

static func _scatter_flowers(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Dictionary:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var white_daisy := Color(1.0, 0.98, 0.92)
	var cream_daisy := Color(0.98, 0.94, 0.78)
	var yellow_cup := Color(0.99, 0.84, 0.22)
	var tries: int = 0
	var cluster_centers: Array[Vector2] = [
		Vector2(-11.0, 6.0), Vector2(-14.5, 0.5), Vector2(-6.5, 2.0),
		Vector2(-2.0, 10.5), Vector2(-28.0, 2.5), Vector2(4.0, -7.5),
		Vector2(20.0, -8.5), Vector2(-36.0, -14.0), Vector2(-8.0, 16.0),
		Vector2(18.0, 22.0), Vector2(-22.0, 32.0), Vector2(30.0, -24.0),
	]
	while xforms.size() < target and tries < target * 20:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		var is_cluster: bool = out_is_cluster(xforms.size(), target)
		var c_idx: int = 0
		if is_cluster:
			c_idx = rng.randi() % cluster_centers.size()
			var cc: Vector2 = cluster_centers[c_idx]
			x = cc.x + rng.randf_range(-10.5, 10.5)
			z = cc.y + rng.randf_range(-10.5, 10.5)
		else:
			x = rng.randf_range(-78.0, 78.0)
			z = rng.randf_range(-68.0, 74.0)
		if TerrainData.road_distance(x, z) < 2.9 or TerrainData.river_distance(x, z) < 4.5:
			continue
		if TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z):
			continue
		var dx_h: float = x + 11.0
		var dz_h: float = z - 6.0
		var near_hero: bool = (dx_h * dx_h + dz_h * dz_h) < 34.0 and (dx_h * dx_h + dz_h * dz_h) > 3.2
		if not near_hero and _is_inside_pad(x, z, zones, -1.2):
			continue
		var y: float = TerrainData.get_height(x, z) + 0.02
		var s: float = rng.randf_range(0.82, 1.38)
		xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y, z)))
		var roll: float = rng.randf()
		if is_cluster and c_idx % 3 == 1:
			colors.append(yellow_cup if roll < 0.72 else white_daisy)
		else:
			colors.append(white_daisy if roll < 0.56 else (cream_daisy if roll < 0.80 else yellow_cup))
	return {"xforms": xforms, "colors": colors}


static func out_is_cluster(cur: int, target: int) -> bool:
	return cur < int(target * 0.68)


static func _build_flowers_multimesh(parent: Node3D, data: Dictionary, n_mats: Dictionary) -> void:
	var xforms: Array[Transform3D] = data.xforms
	var colors: Array[Color] = data.colors
	if xforms.is_empty():
		return
	var p_st := SurfaceTool.new()
	p_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_st := SurfaceTool.new()
	c_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.34, 0.0),
		Vector3(0.24, 0.28, 0.16),
		Vector3(-0.20, 0.30, -0.15),
	]
	for off in offsets:
		# 5 delicate star-like petals per daisy/buttercup bloom!
		for pi in range(5):
			var pa: float = float(pi) * TAU / 5.0
			var dir := Vector3(cos(pa), 0.12, sin(pa))
			var side := Vector3(-sin(pa), 0.0, cos(pa))
			_tri(p_st, off, off + dir * 0.13 + side * 0.045, off + dir * 0.13 - side * 0.045)
		_add_lowpoly_octa(c_st, off + Vector3.UP * 0.02, 0.045)
	p_st.generate_normals()
	c_st.generate_normals()
	_make_multimesh(parent, "WildFlowersPetals", p_st.commit(), n_mats["flower_petal"], xforms, colors)
	_make_multimesh(parent, "WildFlowersCenters", c_st.commit(), n_mats["flower_center"], xforms)


# ---------------------------------------------------------------------------
# 9. River & Hillside Boulders (115)
# ---------------------------------------------------------------------------

static func _scatter_rocks(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 35:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < 68:
			var seg_i: int = rng.randi() % (TerrainData.RIVER_PTS.size() - 1)
			var a: Vector2 = TerrainData.RIVER_PTS[seg_i]
			var b: Vector2 = TerrainData.RIVER_PTS[seg_i + 1]
			var pt: Vector2 = a.lerp(b, rng.randf())
			var perp := (b - a).normalized().rotated(PI * 0.5)
			var side_sign: float = -1.0 if rng.randf() < 0.5 else 1.0
			var offset: float = rng.randf_range(3.6, 7.6)
			x = pt.x + perp.x * offset * side_sign
			z = pt.y + perp.y * offset * side_sign
		else:
			x = rng.randf_range(-108.0, 112.0)
			z = rng.randf_range(-88.0, 92.0)
		if TerrainData.road_distance(x, z) < 3.4 or TerrainData.on_bridge(x, z):
			continue
		if _is_inside_pad(x, z, zones, 0.0):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.10
		var sx: float = rng.randf_range(0.45, 1.38)
		var sy: float = rng.randf_range(0.32, 0.85)
		var sz: float = rng.randf_range(0.45, 1.28)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, sy, sz)), Vector3(x, y, z)))
	return out


static func _build_rocks_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_icoball_uv(st, Vector3(0.0, 0.35, 0.0), Vector3(0.92, 0.65, 0.84))
	st.generate_normals()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 6606
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.76, 1.08)
		cols.append(Color(v, v * 0.97, v * 0.94))
	_make_multimesh(parent, "RiverRocks", st.commit(), n_mats["rock"], xforms, cols)


# ---------------------------------------------------------------------------
# 10. Concrete Utility Poles + Parabolic Catenary Cables
# ---------------------------------------------------------------------------

static func _build_utility_lines(parent: Node3D, n_mats: Dictionary) -> void:
	var ug := Node3D.new()
	ug.name = "UtilityLines"
	parent.add_child(ug)

	var cable_st := SurfaceTool.new()
	cable_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_cables: bool = false

	for poly_idx in [0, 1]:
		if poly_idx >= TerrainData.ROAD_POLYLINES.size():
			continue
		var poly: Array = TerrainData.ROAD_POLYLINES[poly_idx]
		var poles: Array[Dictionary] = []
		var side_offset: float = 2.95 if poly_idx == 0 else -2.95
		for i in range(poly.size() - 1):
			var p: Vector2 = poly[i]
			var p_next: Vector2 = poly[i + 1]
			var dir := (p_next - p).normalized()
			var perp := dir.rotated(PI * 0.5)
			var wx: float = p.x + perp.x * side_offset
			var wz: float = p.y + perp.y * side_offset
			if TerrainData.river_distance(wx, wz) < 5.0 or TerrainData.on_bridge(wx, wz):
				continue
			var wy: float = TerrainData.get_height(wx, wz)
			var yaw: float = atan2(dir.x, dir.y)
			_add_utility_pole(ug, Vector3(wx, wy, wz), yaw, n_mats)
			poles.append({"pos": Vector3(wx, wy, wz), "right": Vector3(perp.x, 0.0, perp.y)})

		for i in range(poles.size() - 1):
			var pa: Dictionary = poles[i]
			var pb: Dictionary = poles[i + 1]
			var pos_a: Vector3 = pa.pos
			var pos_b: Vector3 = pb.pos
			var dist: float = pos_a.distance_to(pos_b)
			if dist > 42.0:
				continue
			var r_a: Vector3 = pa.right
			var r_b: Vector3 = pb.right
			var sag: float = clampf(dist * 0.045, 0.45, 1.35)
			for wire_off in [-0.62, 0.0, 0.62]:
				var start_pt: Vector3 = pos_a + Vector3.UP * 6.85 + r_a * wire_off
				var end_pt: Vector3 = pos_b + Vector3.UP * 6.85 + r_b * wire_off
				_add_catenary_ribbon(cable_st, start_pt, end_pt, sag, 0.032, 8)
				has_cables = true

	if has_cables:
		cable_st.generate_normals()
		var cm := MeshInstance3D.new()
		cm.name = "UtilityCables"
		cm.mesh = cable_st.commit()
		cm.material_override = n_mats["cable"]
		ug.add_child(cm)


static func _add_utility_pole(parent: Node3D, base_pos: Vector3, yaw: float, n_mats: Dictionary) -> void:
	var pg := Node3D.new()
	pg.position = base_pos
	pg.rotation.y = yaw
	parent.add_child(pg)

	var pole := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.09
	pcm.bottom_radius = 0.16
	pcm.height = 8.6
	pcm.radial_segments = 8
	pole.mesh = pcm
	pole.material_override = n_mats["concrete_pole"]
	pole.position = Vector3(0.0, 2.8, 0.0)
	pg.add_child(pole)

	var arm := MeshInstance3D.new()
	var abm := BoxMesh.new()
	abm.size = Vector3(1.58, 0.10, 0.10)
	arm.mesh = abm
	arm.material_override = n_mats["wrought_iron"]
	arm.position = Vector3(0.0, 6.68, 0.0)
	pg.add_child(arm)

	for ix in [-0.62, 0.0, 0.62]:
		var ins := MeshInstance3D.new()
		var icm := CylinderMesh.new()
		icm.top_radius = 0.055
		icm.bottom_radius = 0.065
		icm.height = 0.16
		icm.radial_segments = 7
		ins.mesh = icm
		ins.material_override = n_mats["insulator"]
		ins.position = Vector3(ix, 6.80, 0.0)
		pg.add_child(ins)


static func _add_catenary_ribbon(st: SurfaceTool, start_pt: Vector3, end_pt: Vector3, sag: float, half_w: float, segs: int) -> void:
	for s in range(segs):
		var t0: float = float(s) / float(segs)
		var t1: float = float(s + 1) / float(segs)
		var p0: Vector3 = start_pt.lerp(end_pt, t0) - Vector3.UP * (4.0 * t0 * (1.0 - t0) * sag)
		var p1: Vector3 = start_pt.lerp(end_pt, t1) - Vector3.UP * (4.0 * t1 * (1.0 - t1) * sag)
		_tri(st, p0 - Vector3.UP * half_w, p1 + Vector3.UP * half_w, p0 + Vector3.UP * half_w)
		_tri(st, p0 - Vector3.UP * half_w, p1 - Vector3.UP * half_w, p1 + Vector3.UP * half_w)
		_tri(st, p0 - Vector3.RIGHT * half_w, p1 + Vector3.RIGHT * half_w, p0 + Vector3.RIGHT * half_w)
		_tri(st, p0 - Vector3.RIGHT * half_w, p1 - Vector3.RIGHT * half_w, p1 + Vector3.RIGHT * half_w)


# ---------------------------------------------------------------------------
# 11. Wrought-Iron Street Lamps (22 warm shadow-free OmniLight3D!)
# ---------------------------------------------------------------------------

static func _build_street_lamps(parent: Node3D, n_mats: Dictionary, lamp_lights: Array[OmniLight3D], lamp_bulbs: Array[MeshInstance3D]) -> void:
	var lg := Node3D.new()
	lg.name = "VillageStreetLamps"
	parent.add_child(lg)

	var lamp_specs: Array = [
		[-56.0, -7.2, 0.0],
		[-40.0, -8.2, 0.0],
		[-28.0, -7.0, 0.0],
		[-14.0, -6.5, 0.0],
		[0.0, -6.0, 0.0],
		[11.0, -5.2, 0.0],
		[22.0, -3.5, 0.0],
		[34.0, -4.5, 0.0],
		[46.0, -8.2, 0.0],
		[6.0, 4.2, PI],
		[26.0, 4.4, PI],
		[-20.8, 3.0, -PI * 0.5],
		[-20.8, 16.5, -PI * 0.5],
		[-16.0, 21.0, PI],
		[-5.5, 20.5, PI],
		[14.0, 17.5, PI],
		[-34.5, -13.5, -0.5],
		[-41.5, -24.0, -0.6],
		[12.5, -12.0, PI * 0.5],
		[13.0, -24.0, PI * 0.5],
		[23.5, -40.0, PI * 0.35],
		[35.5, -55.0, PI * 0.35],
	]

	for spec in lamp_specs:
		var lx: float = float(spec[0])
		var lz: float = float(spec[1])
		var rot_y: float = float(spec[2])
		var ly: float = TerrainData.get_height(lx, lz)
		_add_street_lamp(lg, Vector3(lx, ly, lz), rot_y, n_mats, lamp_lights, lamp_bulbs)


static func _add_street_lamp(parent: Node3D, base_pos: Vector3, rot_y: float, n_mats: Dictionary, lamp_lights: Array[OmniLight3D], lamp_bulbs: Array[MeshInstance3D]) -> void:
	var sg := Node3D.new()
	sg.position = base_pos
	sg.rotation.y = rot_y
	parent.add_child(sg)

	var base := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.14
	bcm.bottom_radius = 0.21
	bcm.height = 1.9
	bcm.radial_segments = 8
	base.mesh = bcm
	base.material_override = n_mats["concrete_pole"]
	base.position = Vector3(0.0, -0.55, 0.0)
	sg.add_child(base)

	var post := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.05
	pcm.bottom_radius = 0.075
	pcm.height = 4.4
	pcm.radial_segments = 8
	post.mesh = pcm
	post.material_override = n_mats["wrought_iron"]
	post.position = Vector3(0.0, 2.4, 0.0)
	sg.add_child(post)

	var arm := MeshInstance3D.new()
	var acm := CylinderMesh.new()
	acm.top_radius = 0.036
	acm.bottom_radius = 0.042
	acm.height = 0.95
	acm.radial_segments = 6
	arm.mesh = acm
	arm.material_override = n_mats["wrought_iron"]
	arm.position = Vector3(0.0, 4.65, 0.36)
	arm.rotation.x = 1.25
	sg.add_child(arm)

	var shade := MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 0.09
	scm.bottom_radius = 0.27
	scm.height = 0.16
	scm.radial_segments = 10
	shade.mesh = scm
	shade.material_override = n_mats["wrought_iron"]
	shade.position = Vector3(0.0, 4.70, 0.78)
	sg.add_child(shade)

	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(1.0, 0.94, 0.78)
	b_mat.emission_enabled = true
	b_mat.emission = Color(1.0, 0.78, 0.42)
	b_mat.emission_energy_multiplier = 0.15
	b_mat.roughness = 0.25

	var bulb := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 0.105
	bsm.height = 0.21
	bsm.radial_segments = 8
	bsm.rings = 5
	bulb.mesh = bsm
	bulb.material_override = b_mat
	bulb.position = Vector3(0.0, 4.56, 0.78)
	sg.add_child(bulb)
	lamp_bulbs.append(bulb)

	var omni := OmniLight3D.new()
	omni.position = Vector3(0.0, 4.35, 0.78)
	omni.light_color = Color(1.0, 0.78, 0.45)
	omni.light_energy = 0.0
	omni.omni_range = 11.5
	omni.omni_attenuation = 1.6
	omni.shadow_enabled = false
	sg.add_child(omni)
	lamp_lights.append(omni)


# ---------------------------------------------------------------------------
# 12. Lightweight Locally-Pivoted Hero Sway Nodes
# ---------------------------------------------------------------------------

static func _build_hero_sway_props(parent: Node3D, n_mats: Dictionary, sway_nodes: Array[Node3D]) -> void:
	var spots: Array[Vector2] = [
		Vector2(-15.5, 4.5), Vector2(-14.5, 13.5), Vector2(-28.5, 5.5),
		Vector2(2.5, 13.5), Vector2(34.5, 14.5), Vector2(-3.0, -10.5),
		Vector2(47.0, -1.5), Vector2(-39.5, -18.0),
	]
	var leaf_mesh := _create_banana_leaves_mesh()
	var stem_mesh := _create_banana_stem_mesh()
	for sp in spots:
		var gy: float = TerrainData.get_height(sp.x, sp.y) - 0.1
		var hn := Node3D.new()
		hn.position = Vector3(sp.x, gy, sp.y)
		hn.scale = Vector3(0.76, 0.76, 0.76)
		var s_mi := MeshInstance3D.new()
		s_mi.mesh = stem_mesh
		s_mi.material_override = n_mats["banana_stem"]
		hn.add_child(s_mi)
		var l_mi := MeshInstance3D.new()
		l_mi.mesh = leaf_mesh
		l_mi.material_override = n_mats["banana_leaf_hero"]
		hn.add_child(l_mi)
		parent.add_child(hn)
		sway_nodes.append(hn)


# ---------------------------------------------------------------------------
# UV-Mapped Low-Poly Geometry Helpers (outward CW winding!)
# ---------------------------------------------------------------------------

static func _add_taper_cyl_uv(st: SurfaceTool, a: Vector3, b: Vector3, r_a: float, r_b: float, segs: int) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var p00 := a + (u * cos(a0) + v * sin(a0)) * r_a
		var p10 := a + (u * cos(a1) + v * sin(a1)) * r_a
		var p01 := b + (u * cos(a0) + v * sin(a0)) * r_b
		var p11 := b + (u * cos(a1) + v * sin(a1)) * r_b
		_tri(st, p10, p01, p00, Vector2(u1, 0.0), Vector2(u0, 1.0), Vector2(u0, 0.0))
		_tri(st, p11, p01, p10, Vector2(u1, 1.0), Vector2(u0, 1.0), Vector2(u1, 0.0))


static func _add_lowpoly_octa(st: SurfaceTool, center: Vector3, r: float) -> void:
	var t := center + Vector3(0.0, r, 0.0)
	var b := center + Vector3(0.0, -r, 0.0)
	var p0 := center + Vector3(r, 0.0, 0.0)
	var p1 := center + Vector3(0.0, 0.0, r)
	var p2 := center + Vector3(-r, 0.0, 0.0)
	var p3 := center + Vector3(0.0, 0.0, -r)
	_tri(st, p1, t, p0)
	_tri(st, p2, t, p1)
	_tri(st, p3, t, p2)
	_tri(st, p0, t, p3)
	_tri(st, p0, b, p1)
	_tri(st, p1, b, p2)
	_tri(st, p2, b, p3)
	_tri(st, p3, b, p0)


static func _add_icoball_uv(st: SurfaceTool, center: Vector3, radii: Vector3) -> void:
	var rings: int = 5
	var segs: int = 8
	for r_i in range(rings):
		var v0: float = float(r_i) / float(rings) * PI
		var v1: float = float(r_i + 1) / float(rings) * PI
		var tv0: float = float(r_i) / float(rings)
		var tv1: float = float(r_i + 1) / float(rings)
		for s_i in range(segs):
			var u0: float = float(s_i) / float(segs) * TAU
			var u1: float = float(s_i + 1) / float(segs) * TAU
			var tu0: float = float(s_i) / float(segs)
			var tu1: float = float(s_i + 1) / float(segs)
			var p00 := center + Vector3(sin(v0) * cos(u0) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u0) * radii.z)
			var p10 := center + Vector3(sin(v0) * cos(u1) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u1) * radii.z)
			var p01 := center + Vector3(sin(v1) * cos(u0) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u0) * radii.z)
			var p11 := center + Vector3(sin(v1) * cos(u1) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u1) * radii.z)
			if r_i > 0:
				_tri(st, p00, p01, p10, Vector2(tu0, tv0), Vector2(tu0, tv1), Vector2(tu1, tv0))
			if r_i < rings - 1:
				_tri(st, p10, p01, p11, Vector2(tu1, tv0), Vector2(tu0, tv1), Vector2(tu1, tv1))
