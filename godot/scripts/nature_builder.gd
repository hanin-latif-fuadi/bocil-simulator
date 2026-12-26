class_name NatureBuilder
extends RefCounted

## Builds a semi-realistic Indonesian indie 3D ecosystem (Rinjani / Raung reference match):
## - ZERO solid puff-ball / broccoli spheres on trees or bushes!
## - HeroGhibliTree & 200 Tropical Trees: slender curved dark-brown bark trunks with clear
##   primary & secondary branches + pure alpha-scissor foliage_cluster canopies (inner darker
##   emerald shadow cards + outer sunlit olive cards, spherical outward crown normals!).
## - VillageFerns (~800 clumps): pinnate tropical ferns lining both sides of dirt roads,
##   Alas trails, riverbanks & boulder edges.
## - GoldenTussocks (~1,050 clumps): organic FBM patches of amber/golden-orange dry meadow
##   grass (alang-alang) sweeping across open hillsides & sawah borders.
## - MeadowGrassSea (~4,400 short fine tufts, 0.18-0.34m): dense olive/moss/emerald turf blades
##   swaying in rolling wind waves.
## - VillageBushes (~280): pure multi-angled alpha-scissor foliage cards (zero solid spheres!).
## - RiverRocks + roadside boulders (~165): angular volcanic stone with green moss caps (world-up shader!).
## - 96 coconuts (bulbous base + 12 fronds), 72 bananas (hanging jantung pisang!), 52 ringed bamboo,
##   380 sawah rice tufts, 650 wildflowers with curved stems.
## - Realistic PLN utility poles (spawn sightline kept clear!) + 22 gooseneck street lamps.
## All custom spatial shaders divide LIGHT_COLOR by PI (3.14159265) and clamp night point lights <= 0.42.


static func build_all(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "VillageNature"
	parent.add_child(root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226

	var lamp_lights: Array[OmniLight3D] = []
	var lamp_bulbs: Array[MeshInstance3D] = []
	var sway_nodes: Array[Node3D] = []

	var n_mats := _make_nature_materials(mats)
	var pad_zones := _collect_pad_zones()

	# 0. Iconic tall woodland Hero Tree (-11.0, 6.0) — pure alpha-scissor airy canopy!
	_build_hero_tree(root, -11.0, 6.0, n_mats)

	# 1. Coconut palms (96 bulbous-base curved trunks + 12 sweeping fronds)
	var coconut_xforms := _scatter_coconuts(rng, pad_zones, 96)
	_build_coconut_multimesh(root, coconut_xforms, n_mats)

	# 2. Tropical woodland trees (200 slender curved trunks + pure alpha-scissor leaf cards!)
	var tree_xforms := _scatter_tropical_trees(rng, pad_zones, 200)
	_build_tropical_trees_multimesh(root, tree_xforms, n_mats)

	# 3. Banana palms (72 stems + 7 split leaf cards + hanging jantung pisang)
	var banana_xforms := _scatter_bananas(rng, pad_zones, 72)
	_build_bananas_multimesh(root, banana_xforms, n_mats)

	# 4. Bamboo clumps (52 arching ringed culms + feathery bamboo leaf sprays)
	var bamboo_xforms := _scatter_bamboo(rng, pad_zones, 52)
	_build_bamboo_multimesh(root, bamboo_xforms, n_mats)

	# 5. Terraced rice paddy clusters (southeast sawah + backyard sawah behind rumah/kebun)
	var rice_data := _scatter_rice_paddy(rng, pad_zones)
	_build_rice_multimesh(root, rice_data, n_mats)

	# 6. Pure alpha-scissor layered bushes (280 clumps, zero solid spheres!)
	var bush_xforms := _scatter_bushes(rng, pad_zones, 280)
	_build_bushes_multimesh(root, bush_xforms, n_mats)

	# 7. NEW (Ref 2): Tropical ferns hugging roadsides, riverbanks, Alas & boulders (~820 clumps!)
	var fern_xforms := _scatter_ferns(rng, pad_zones, 820)
	_build_ferns_multimesh(root, fern_xforms, n_mats)

	# 8. NEW (Ref 1): Golden/amber dry grass tussocks / alang-alang (~1,050 clumped patches!)
	var tussock_data := _scatter_golden_tussocks(rng, pad_zones, 1050)
	_build_golden_tussocks_multimesh(root, tussock_data, n_mats)

	# 9. Short dense olive/moss/emerald meadow turf grass (4,400 short tufts!)
	var grass_xforms := _scatter_grass_tufts(rng, pad_zones, 4400)
	_build_grass_tufts_multimesh(root, grass_xforms, n_mats)

	# 10. Wildflower drifts (650 clusters: curved green stems + tilted 5-petal blooms)
	var flower_data := _scatter_flowers(rng, pad_zones, 650)
	_build_flowers_multimesh(root, flower_data, n_mats)

	# 11. Angular mossy volcanic rocks (165: riverbanks, dirt roadsides & forest outcrops!)
	var rock_xforms := _scatter_rocks(rng, pad_zones, 165)
	_build_rocks_multimesh(root, rock_xforms, n_mats)

	# 12. Realistic PLN concrete utility poles (keeping default spawn sightline clear!)
	_build_utility_lines(root, n_mats)

	# 13. Sculpted gooseneck wrought-iron street lamps (22 warm shadow-free OmniLight3D)
	_build_street_lamps(root, n_mats, lamp_lights, lamp_bulbs)

	# 14. Lightweight locally-pivoted hero sway props
	_build_hero_sway_props(root, n_mats, sway_nodes)

	return {
		"lamp_lights": lamp_lights,
		"lamp_bulbs": lamp_bulbs,
		"sway_nodes": sway_nodes,
	}


# ---------------------------------------------------------------------------
# Semi-Realistic GLSL Shaders (LIGHT_COLOR / PI + point-light clamp <= 0.42!)
# ---------------------------------------------------------------------------

static func _make_foliage_card_shader(
	tex: Texture2D,
	tint_dark: Color,
	tint_lit: Color,
	wind_amp: float,
	h_min: float,
	h_max: float,
	use_inst_color: bool,
	alpha_cut: float = 0.42
) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_tex = false;
uniform vec3 tint_dark : source_color = vec3(0.54, 0.62, 0.46);
uniform vec3 tint_lit : source_color = vec3(1.06, 1.04, 0.78);
uniform vec3 fallback_col : source_color = vec3(0.28, 0.42, 0.18);
uniform float alpha_cut = 0.42;
uniform float wind_strength = 0.10;
uniform float grad_min = 0.0;
uniform float grad_max = 6.5;
uniform bool use_inst_color = true;

varying float v_grad;
varying vec3 v_inst;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_fac = clamp((VERTEX.y - grad_min) / max(grad_max - grad_min, 0.4), 0.0, 1.0);
	float sway = sin(TIME * 1.45 + wp.x * 0.25 + wp.z * 0.19) + cos(TIME * 0.92 + wp.z * 0.33) * 0.45;
	float flutter = sin(TIME * 3.1 + VERTEX.x * 2.1 + VERTEX.z * 1.9) * 0.18;
	VERTEX.x += (sway + flutter) * wind_strength * (0.20 + h_fac * 0.80);
	VERTEX.z += sway * wind_strength * 0.42 * (0.20 + h_fac * 0.80);
	v_grad = h_fac;
	v_inst = use_inst_color ? COLOR.rgb : vec3(1.0);
}

void fragment() {
	vec3 base = fallback_col;
	if (has_tex) {
		vec4 tex = texture(leaf_tex, UV);
		if (tex.a < alpha_cut) {
			discard;
		}
		base = tex.rgb;
	}
	ALBEDO = base * mix(tint_dark, tint_lit, v_grad) * v_inst;
	ROUGHNESS = 0.86;
	SPECULAR = 0.12;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float ndl = dot(NORMAL, LIGHT);
		float wrap = clamp((ndl + 0.38) / 1.38, 0.0, 1.0);
		float sun_f = wrap * mix(0.28, 1.0, ATTENUATION);
		vec3 shadow_col = vec3(0.26, 0.36, 0.34);
		vec3 lit_col = vec3(1.16, 1.08, 0.86);
		DIFFUSE_LIGHT += mix(shadow_col, lit_col, sun_f) * lc;
	} else {
		float nl = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.42)) * nl;
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if tex != null:
		sm.set_shader_parameter("leaf_tex", tex)
		sm.set_shader_parameter("has_tex", true)
	sm.set_shader_parameter("tint_dark", tint_dark)
	sm.set_shader_parameter("tint_lit", tint_lit)
	sm.set_shader_parameter("alpha_cut", alpha_cut)
	sm.set_shader_parameter("wind_strength", wind_amp)
	sm.set_shader_parameter("grad_min", h_min)
	sm.set_shader_parameter("grad_max", h_max)
	sm.set_shader_parameter("use_inst_color", use_inst_color)
	return sm


static func _make_realistic_bark_shader(base_tex: Texture2D, tint: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;

uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform vec3 tint_col : source_color = vec3(0.32, 0.24, 0.18);
uniform vec3 moss_col : source_color = vec3(0.20, 0.30, 0.12);
uniform vec2 uv_scale = vec2(1.0, 2.2);

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	vec3 tex_c = has_tex ? texture(bark_tex, UV * uv_scale).rgb : vec3(0.55);
	vec3 bark = tex_c * tint_col * 1.65;
	float moss_m = (1.0 - smoothstep(0.0, 1.65, v_local_y)) * 0.42;
	ALBEDO = mix(bark, moss_col, moss_m);
	ROUGHNESS = 0.94;
	SPECULAR = 0.08;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
		float sf = wrap * mix(0.24, 1.0, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.24, 0.28, 0.28), vec3(1.10, 1.02, 0.86), sf) * lc;
	} else {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.42)) * nl;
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


static func _make_mossy_rock_shader(stone_tex: Texture2D) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;

uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform vec3 rock_tint : source_color = vec3(0.42, 0.39, 0.35);
uniform vec3 moss_col : source_color = vec3(0.21, 0.33, 0.13);

varying vec3 v_world_pos;
varying vec3 v_world_n;
varying vec3 v_inst;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_inst = COLOR.rgb;
}

void fragment() {
	vec3 tc = vec3(0.5);
	if (has_tex) {
		vec3 w = abs(v_world_n);
		w /= max(w.x + w.y + w.z, 0.001);
		vec3 cx = texture(stone_tex, v_world_pos.yz * 0.65).rgb;
		vec3 cy = texture(stone_tex, v_world_pos.xz * 0.65).rgb;
		vec3 cz = texture(stone_tex, v_world_pos.xy * 0.65).rgb;
		tc = cx * w.x + cy * w.y + cz * w.z;
	}
	vec3 rock = tc * rock_tint * 1.55 * v_inst;
	float moss_noise = sin(v_world_pos.x * 2.1) * cos(v_world_pos.z * 1.9) * 0.12;
	float moss_mask = smoothstep(0.46, 0.78, v_world_n.y + moss_noise);
	ALBEDO = mix(rock, moss_col * (0.85 + 0.30 * tc.g), moss_mask * 0.85);
	ROUGHNESS = mix(0.88, 0.96, moss_mask);
	SPECULAR = mix(0.16, 0.06, moss_mask);
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp((dot(NORMAL, LIGHT) + 0.18) / 1.18, 0.0, 1.0);
		float sf = wrap * mix(0.24, 1.0, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.22, 0.27, 0.29), vec3(1.12, 1.04, 0.88), sf) * lc;
	} else {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.42)) * nl;
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if stone_tex != null:
		sm.set_shader_parameter("stone_tex", stone_tex)
		sm.set_shader_parameter("has_tex", true)
	return sm


static func _make_meadow_grass_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;

uniform vec3 root_col : source_color = vec3(0.13, 0.21, 0.09);
uniform vec3 mid_col : source_color = vec3(0.25, 0.37, 0.14);
uniform vec3 tip_col : source_color = vec3(0.45, 0.54, 0.20);
uniform vec3 wave_col : source_color = vec3(0.56, 0.60, 0.23);

varying float v_tip;
varying float v_wave;
varying vec3 v_inst;

void vertex() {
	vec3 origin_w = MODEL_MATRIX[3].xyz;
	float t = clamp(UV.y, 0.0, 1.0);
	float gust = sin(origin_w.x * 0.15 + origin_w.z * 0.11 + TIME * 1.45);
	float rustle = sin(origin_w.x * 0.62 - origin_w.z * 0.48 + TIME * 2.75) * 0.28;
	float bend = (gust * 0.62 + rustle + 0.18) * t * t;
	VERTEX.x += bend * 0.16;
	VERTEX.z += bend * 0.09;
	VERTEX.y -= abs(bend) * 0.03;
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_tip = t;
	v_wave = smoothstep(0.20, 0.94, gust * 0.5 + 0.5);
	v_inst = COLOR.rgb;
}

void fragment() {
	vec3 col = mix(root_col, mid_col, smoothstep(0.0, 0.55, v_tip));
	col = mix(col, tip_col, smoothstep(0.48, 1.0, v_tip));
	col = mix(col, wave_col, v_wave * v_tip * 0.38);
	ALBEDO = col * v_inst;
	ROUGHNESS = 0.88;
	SPECULAR = 0.10;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
		float sf = wrap * mix(0.32, 1.0, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.25, 0.34, 0.31), vec3(1.14, 1.08, 0.84), sf) * lc;
	} else {
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.42)) * 0.65;
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


static func _make_tussock_blade_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;

uniform vec3 root_col : source_color = vec3(0.22, 0.24, 0.11);
uniform vec3 mid_col : source_color = vec3(0.62, 0.42, 0.16);
uniform vec3 tip_col : source_color = vec3(0.88, 0.66, 0.28);

varying float v_tip;
varying vec3 v_inst;

void vertex() {
	vec3 origin_w = MODEL_MATRIX[3].xyz;
	float t = clamp(UV.y, 0.0, 1.0);
	float gust = sin(origin_w.x * 0.16 + origin_w.z * 0.12 + TIME * 1.65);
	float bend = (gust * 0.60 + 0.20) * t * t;
	VERTEX.x += bend * 0.22;
	VERTEX.z += bend * 0.12;
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_tip = t;
	v_inst = COLOR.rgb;
}

void fragment() {
	vec3 col = mix(root_col, mid_col, smoothstep(0.0, 0.50, v_tip));
	col = mix(col, tip_col, smoothstep(0.45, 1.0, v_tip));
	ALBEDO = col * v_inst;
	ROUGHNESS = 0.86;
	SPECULAR = 0.12;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
		float sf = wrap * mix(0.32, 1.0, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.26, 0.31, 0.29), vec3(1.18, 1.08, 0.84), sf) * lc;
	} else {
		DIFFUSE_LIGHT += min(lc * ATTENUATION, vec3(0.42)) * 0.65;
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


# ---------------------------------------------------------------------------
# Materials Preparation
# ---------------------------------------------------------------------------

static func _make_nature_materials(mats: Dictionary) -> Dictionary:
	var out: Dictionary = {}

	var base_tree_bark := _get_mat(mats, "tree_bark", Color(0.32, 0.24, 0.18), 0.94)
	var base_palm_bark := _get_mat(mats, "palm_bark", Color(0.36, 0.28, 0.20), 0.92)
	var base_stone := _get_mat(mats, "stone_foundation", Color(0.42, 0.39, 0.35), 0.90)

	var tex_foliage := _get_tex(mats, "foliage_cluster")
	var tex_palm := _get_tex(mats, "palm_frond")
	var tex_fern := _get_tex(mats, "fern_frond")
	if tex_fern == null:
		tex_fern = tex_palm
	var tex_tussock := _get_tex(mats, "tussock_grass")
	var tex_banana := _get_tex(mats, "banana_leaf")
	var tex_bamboo := _get_tex(mats, "bamboo_leaf")
	var tex_rice := _get_tex(mats, "rice_stalk")

	# Dark natural weathered bark (with subtle mossy base!)
	out["hero_trunk"] = _make_realistic_bark_shader(base_tree_bark.albedo_texture, Color(0.30, 0.22, 0.16))
	out["tree_bark"] = _make_realistic_bark_shader(base_tree_bark.albedo_texture, Color(0.32, 0.24, 0.18))
	out["palm_bark"] = _make_realistic_bark_shader(base_palm_bark.albedo_texture, Color(0.38, 0.30, 0.22))

	# Pure alpha-scissor airy canopies (inner shaded emerald vs outer olive sunlit!)
	out["canopy_inner"] = _make_foliage_card_shader(tex_foliage, Color(0.42, 0.52, 0.34), Color(0.66, 0.74, 0.48), 0.09, 2.8, 6.2, true, 0.42)
	out["canopy_outer"] = _make_foliage_card_shader(tex_foliage, Color(0.64, 0.72, 0.44), Color(1.06, 1.04, 0.74), 0.12, 3.2, 6.8, true, 0.40)
	out["hero_canopy_inner"] = _make_foliage_card_shader(tex_foliage, Color(0.40, 0.50, 0.32), Color(0.68, 0.76, 0.48), 0.10, 4.4, 9.6, false, 0.42)
	out["hero_canopy_outer"] = _make_foliage_card_shader(tex_foliage, Color(0.64, 0.72, 0.44), Color(1.08, 1.06, 0.76), 0.14, 5.0, 11.2, false, 0.40)

	# Pure alpha-scissor bushes
	out["bush_inner"] = _make_foliage_card_shader(tex_foliage, Color(0.38, 0.48, 0.30), Color(0.64, 0.72, 0.46), 0.05, 0.0, 1.1, true, 0.42)
	out["bush_outer"] = _make_foliage_card_shader(tex_foliage, Color(0.58, 0.68, 0.40), Color(0.96, 0.98, 0.68), 0.07, 0.2, 1.4, true, 0.40)

	# Tropical ferns (Ref 2 — lush olive-emerald pinnate fronds hugging dirt roads!)
	out["fern_frond"] = _make_foliage_card_shader(tex_fern, Color(0.48, 0.62, 0.32), Color(0.98, 1.04, 0.68), 0.08, 0.0, 0.95, true, 0.38)

	# Golden amber alang-alang tussocks (Ref 1 — uses tussock_grass texture if provided, else curved blade shader!)
	if tex_tussock != null:
		out["tussock"] = _make_foliage_card_shader(tex_tussock, Color(0.68, 0.62, 0.44), Color(1.00, 0.90, 0.66), 0.10, 0.0, 0.95, true, 0.36)
		out["tussock_uses_tex"] = true
	else:
		out["tussock"] = _make_tussock_blade_shader()
		out["tussock_uses_tex"] = false

	# Short fine olive/moss/emerald meadow turf grass (Ref 1!)
	out["meadow_grass"] = _make_meadow_grass_shader()

	# Moss-capped volcanic rocks (Ref 2!)
	out["rock"] = _make_mossy_rock_shader(base_stone.albedo_texture)

	# Harmonized natural Indonesian secondary flora
	out["palm_frond"] = _make_foliage_card_shader(tex_palm, Color(0.48, 0.58, 0.34), Color(0.94, 0.98, 0.68), 0.11, 7.0, 10.5, true, 0.40)
	out["banana_leaf"] = _make_foliage_card_shader(tex_banana, Color(0.46, 0.54, 0.30), Color(0.78, 0.84, 0.56), 0.09, 2.0, 4.2, true, 0.40)
	out["banana_leaf_hero"] = _make_foliage_card_shader(tex_banana, Color(0.46, 0.54, 0.30), Color(0.78, 0.84, 0.56), 0.09, 2.0, 4.2, false, 0.40)
	out["bamboo_leaf"] = _make_foliage_card_shader(tex_bamboo, Color(0.48, 0.58, 0.34), Color(0.92, 0.96, 0.68), 0.10, 4.5, 8.2, true, 0.40)
	out["rice_stalk"] = _make_foliage_card_shader(tex_rice, Color(0.62, 0.72, 0.40), Color(1.04, 1.00, 0.66), 0.08, 0.0, 0.95, true, 0.38)

	out["coconut_fruit"] = _make_color_mat(Color(0.36, 0.27, 0.15), 0.80)
	out["banana_stem"] = _tint_mat(_get_mat(mats, "bamboo", Color(0.38, 0.48, 0.20), 0.80), Color(0.74, 0.88, 0.58), 0.78)
	out["banana_heart"] = _make_color_mat(Color(0.46, 0.15, 0.22), 0.68)

	var base_bamboo := _get_mat(mats, "bamboo", Color(0.46, 0.52, 0.24), 0.76)
	var bamboo_mm := base_bamboo.duplicate() as StandardMaterial3D
	bamboo_mm.vertex_color_use_as_albedo = true
	out["bamboo_culm"] = bamboo_mm

	var base_concrete := _get_mat(mats, "concrete", Color(0.66, 0.65, 0.62), 0.90)
	var pole_mat := base_concrete.duplicate() as StandardMaterial3D
	pole_mat.uv1_triplanar = true
	pole_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	out["concrete_pole"] = pole_mat

	var base_iron := _get_mat(mats, "wrought_iron", Color(0.18, 0.20, 0.22), 0.58, 0.65)
	var iron_mat := base_iron.duplicate() as StandardMaterial3D
	iron_mat.uv1_triplanar = true
	iron_mat.uv1_scale = Vector3(1.2, 1.2, 1.2)
	out["wrought_iron"] = iron_mat

	out["transformer_grey"] = _make_color_mat(Color(0.40, 0.44, 0.46), 0.56, 0.52)
	out["insulator_brown"] = _make_color_mat(Color(0.48, 0.26, 0.15), 0.26, 0.10)
	out["insulator_white"] = _make_color_mat(Color(0.86, 0.89, 0.91), 0.26, 0.08)
	out["cable"] = _make_color_mat(Color(0.10, 0.10, 0.12), 0.64, 0.18, true)
	out["glass_cover"] = _make_color_mat(Color(0.95, 0.96, 0.90, 0.34), 0.14, 0.05)
	out["glass_cover"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	out["flower_stem"] = _make_color_mat(Color(0.22, 0.38, 0.16), 0.88, 0.0, true, false)
	out["flower_petal"] = _make_color_mat(Color(0.98, 0.96, 0.92), 0.78, 0.0, true, true)
	out["flower_center"] = _make_color_mat(Color(0.92, 0.68, 0.14), 0.74, 0.0, false, false)
	return out


static func _get_tex(mats: Dictionary, key: String) -> Texture2D:
	if mats.has(key) and mats[key] is StandardMaterial3D:
		return (mats[key] as StandardMaterial3D).albedo_texture
	if mats.has(key) and mats[key] is Texture2D:
		return mats[key] as Texture2D
	return null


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
	zones.append({"x": -11.0, "z": 6.0, "r": 5.8, "id": "hero_tree"})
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


# ---------------------------------------------------------------------------
# Organic Geometry Helpers (Bezier Tubes, Foliage Spherical-Normal Cards, Angular Rocks)
# ---------------------------------------------------------------------------

static func _add_spherical_leaf_card(
	st: SurfaceTool,
	center: Vector3,
	crown_origin: Vector3,
	yaw: float,
	pitch: float,
	roll: float,
	size: float,
	bow: float = 0.24
) -> void:
	## Slightly bowed alpha-scissor leaf cluster card with normals pushed outward
	## from crown_origin so airy layered canopies shade seamlessly like AA indie trees!
	var b := Basis.from_euler(Vector3(pitch, yaw, roll))
	var hs: float = size * 0.5
	var p_bl := center + b * Vector3(-hs, -hs, -bow * 0.35)
	var p_br := center + b * Vector3(hs, -hs, -bow * 0.35)
	var p_tl := center + b * Vector3(-hs, hs, -bow * 0.35)
	var p_tr := center + b * Vector3(hs, hs, -bow * 0.35)
	var p_mid := center + b * Vector3(0.0, 0.0, bow)
	_tri_spherical_uv(st, p_bl, p_tl, p_mid, Vector2(0.0, 1.0), Vector2(0.0, 0.0), Vector2(0.5, 0.5), crown_origin)
	_tri_spherical_uv(st, p_tl, p_tr, p_mid, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 0.5), crown_origin)
	_tri_spherical_uv(st, p_tr, p_br, p_mid, Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.5, 0.5), crown_origin)
	_tri_spherical_uv(st, p_br, p_bl, p_mid, Vector2(1.0, 1.0), Vector2(0.0, 1.0), Vector2(0.5, 0.5), crown_origin)


static func _tri_spherical_uv(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	uva: Vector2, uvb: Vector2, uvc: Vector2,
	crown_origin: Vector3
) -> void:
	st.set_uv(uva); st.set_normal((a - crown_origin).normalized()); st.add_vertex(a)
	st.set_uv(uvb); st.set_normal((b - crown_origin).normalized()); st.add_vertex(b)
	st.set_uv(uvc); st.set_normal((c - crown_origin).normalized()); st.add_vertex(c)


static func _fbm_rock_disp(dir: Vector3, seed_phase: float) -> float:
	# Slightly angular volcanic rock silhouette (Ref 2!)
	var n: float = sin(dir.x * 3.8 + seed_phase) * cos(dir.z * 3.2 - seed_phase * 0.6) * 0.19
	n += absf(sin(dir.y * 4.5 + dir.x * 2.7 + seed_phase * 1.2)) * 0.12 - 0.05
	n += cos(dir.z * 5.8 - dir.y * 4.1 + seed_phase * 0.4) * 0.07
	return 1.0 + n


static func _add_angular_rock(st: SurfaceTool, center: Vector3, radii: Vector3, rings: int = 7, segs: int = 10, seed_phase: float = 0.0) -> void:
	for r_i in range(rings):
		var v0: float = float(r_i) / float(rings) * PI
		var v1: float = float(r_i + 1) / float(rings) * PI
		for s_i in range(segs):
			var u0: float = float(s_i) / float(segs) * TAU
			var u1: float = float(s_i + 1) / float(segs) * TAU
			var d00 := Vector3(sin(v0) * cos(u0), cos(v0), sin(v0) * sin(u0))
			var d10 := Vector3(sin(v0) * cos(u1), cos(v0), sin(v0) * sin(u1))
			var d01 := Vector3(sin(v1) * cos(u0), cos(v1), sin(v1) * sin(u0))
			var d11 := Vector3(sin(v1) * cos(u1), cos(v1), sin(v1) * sin(u1))
			var p00 := center + Vector3(d00.x * radii.x, d00.y * radii.y, d00.z * radii.z) * _fbm_rock_disp(d00, seed_phase)
			var p10 := center + Vector3(d10.x * radii.x, d10.y * radii.y, d10.z * radii.z) * _fbm_rock_disp(d10, seed_phase)
			var p01 := center + Vector3(d01.x * radii.x, d01.y * radii.y, d01.z * radii.z) * _fbm_rock_disp(d01, seed_phase)
			var p11 := center + Vector3(d11.x * radii.x, d11.y * radii.y, d11.z * radii.z) * _fbm_rock_disp(d11, seed_phase)
			if r_i > 0:
				_tri(st, p00, p01, p10)
			if r_i < rings - 1:
				_tri(st, p10, p01, p11)


static func _add_curved_tube_uv(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	r_start: float,
	r_end: float,
	length_segs: int = 7,
	radial_segs: int = 8,
	v_tile: float = 1.0
) -> void:
	var prev_ring: Array[Vector3] = []
	var prev_t: float = 0.0
	for i in range(length_segs + 1):
		var t: float = float(i) / float(length_segs)
		var omt: float = 1.0 - t
		var pt: Vector3 = p0 * (omt * omt) + p1 * (2.0 * omt * t) + p2 * (t * t)
		var tang: Vector3 = ((p1 - p0) * (2.0 * omt) + (p2 - p1) * (2.0 * t)).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3.UP
		var ref := Vector3.RIGHT if absf(tang.x) < 0.8 else Vector3.FORWARD
		var u_ax := tang.cross(ref).normalized()
		var v_ax := tang.cross(u_ax).normalized()
		var rad: float = lerpf(r_start, r_end, t)
		var ring: Array[Vector3] = []
		for j in range(radial_segs):
			var a: float = float(j) / float(radial_segs) * TAU
			ring.append(pt + (u_ax * cos(a) + v_ax * sin(a)) * rad)
		if i > 0:
			var v0: float = prev_t * v_tile
			var v1: float = t * v_tile
			for j in range(radial_segs):
				var jn: int = (j + 1) % radial_segs
				var u0: float = float(j) / float(radial_segs)
				var u1: float = float(j + 1) / float(radial_segs)
				_tri(st, prev_ring[jn], ring[j], prev_ring[j], Vector2(u1, v0), Vector2(u0, v1), Vector2(u0, v0))
				_tri(st, ring[jn], ring[j], prev_ring[jn], Vector2(u1, v1), Vector2(u0, v1), Vector2(u1, v0))
		prev_ring = ring
		prev_t = t


static func _add_lathe_mesh(st: SurfaceTool, profile: Array[Vector2], segs: int = 14) -> void:
	for i in range(profile.size() - 1):
		var r0: float = profile[i].x
		var y0: float = profile[i].y
		var r1: float = profile[i + 1].x
		var y1: float = profile[i + 1].y
		for j in range(segs):
			var a0: float = float(j) / float(segs) * TAU
			var a1: float = float(j + 1) / float(segs) * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			_tri(st, p10, p01, p00)
			_tri(st, p11, p01, p10)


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


static func _add_upright_crossed_card(st: SurfaceTool, base_pos: Vector3, yaw: float, width: float, height: float, flare: float = 0.14) -> void:
	var side := Vector3(cos(yaw), 0.0, sin(yaw))
	var fwd := Vector3(-sin(yaw), 0.0, cos(yaw))
	var hw0: float = width * 0.5
	var hw1: float = width * 0.58
	var bl := base_pos - side * hw0
	var br := base_pos + side * hw0
	var tl := base_pos - side * hw1 + Vector3.UP * height + fwd * flare
	var tr := base_pos + side * hw1 + Vector3.UP * height + fwd * flare
	_tri(st, bl, tl, br, Vector2(0.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 1.0))
	_tri(st, br, tl, tr, Vector2(1.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0))


# ---------------------------------------------------------------------------
# 0. Iconic Woodland Hero Tree (-11.0, 6.0) — PURE Alpha-Scissor Airy Canopy!
# ---------------------------------------------------------------------------

static func _build_hero_tree(parent: Node3D, x: float, z: float, n_mats: Dictionary) -> void:
	var y: float = TerrainData.get_height(x, z) - 0.30
	var tg := Node3D.new()
	tg.name = "HeroGhibliTree"
	tg.position = Vector3(x, y, z)
	parent.add_child(tg)

	# Slender natural dark-brown curved trunk + gnarled buttress roots + 6 boughs + 12 twigs!
	var tst := SurfaceTool.new()
	tst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(5):
		var ra: float = float(ri) * TAU / 5.0 + 0.25
		_add_curved_tube_uv(
			tst,
			Vector3(cos(ra) * 1.95, -0.35, sin(ra) * 1.95),
			Vector3(cos(ra) * 0.92, 0.38, sin(ra) * 0.92),
			Vector3(cos(ra) * 0.28, 1.95, sin(ra) * 0.28),
			0.19, 0.28, 6, 7, 1.2
		)
	_add_curved_tube_uv(tst, Vector3(0.0, -0.35, 0.0), Vector3(0.28, 2.8, 0.14), Vector3(-0.14, 5.65, 0.16), 0.72, 0.34, 8, 10, 2.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var inner_st := SurfaceTool.new()
	inner_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_st := SurfaceTool.new()
	outer_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown_origin := Vector3(0.0, 6.8, 0.0)

	for bi in range(6):
		var ba: float = float(bi) * TAU / 6.0 + 0.32
		var b_start := Vector3(-0.06, 4.15 + (bi % 2) * 0.45, 0.10)
		var b_ctrl := Vector3(cos(ba) * 1.75, 5.95 + (bi % 2) * 0.35, sin(ba) * 1.75)
		var b_end := Vector3(cos(ba) * 3.85, 7.15 + (bi % 3) * 0.52, sin(ba) * 3.85)
		_add_curved_tube_uv(tst, b_start, b_ctrl, b_end, 0.26, 0.09, 6, 6, 1.6)
		# 2 clear secondary forks per bough!
		for si in range(2):
			var sa: float = ba + (0.58 if si == 0 else -0.52)
			var fork_start: Vector3 = b_ctrl.lerp(b_end, 0.45 + float(si) * 0.25)
			var fork_end: Vector3 = fork_start + Vector3(cos(sa) * 1.85, 1.35 + float(si) * 0.55, sin(sa) * 1.85)
			_add_curved_tube_uv(tst, fork_start, fork_start.lerp(fork_end, 0.5) + Vector3.UP * 0.35, fork_end, 0.11, 0.045, 4, 5, 1.0)

			# Place airy inner shaded alpha-scissor leaf cards around fork!
			for ci in range(2):
				var off_i := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.5, 0.6), rng.randf_range(-0.9, 0.9))
				_add_spherical_leaf_card(inner_st, fork_start.lerp(fork_end, 0.55) + off_i, crown_origin, rng.randf_range(0, TAU), rng.randf_range(-0.65, 0.45), rng.randf_range(-0.4, 0.4), rng.randf_range(2.6, 3.2), 0.28)
			# Outer sunlit olive-emerald leaf cards!
			for co_i in range(3):
				var off_o := Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-0.4, 1.1), rng.randf_range(-1.2, 1.2))
				_add_spherical_leaf_card(outer_st, fork_end + off_o, crown_origin, rng.randf_range(0, TAU), rng.randf_range(-0.75, 0.35), rng.randf_range(-0.45, 0.45), rng.randf_range(2.4, 3.1), 0.32)

	# Upper central crown cards filling the dappled canopy top cleanly
	for ti in range(4):
		var ta: float = float(ti) * TAU / 4.0
		_add_spherical_leaf_card(inner_st, Vector3(cos(ta) * 1.2, 8.8, sin(ta) * 1.2), crown_origin, ta, -0.55, 0.2, 3.2, 0.30)
	for to_i in range(6):
		var ta2: float = float(to_i) * TAU / 6.0 + 0.3
		_add_spherical_leaf_card(outer_st, Vector3(cos(ta2) * 1.5, 9.8 + (to_i % 2) * 0.8, sin(ta2) * 1.5), crown_origin, ta2, -0.85, 0.15, 2.9, 0.34)

	tst.generate_normals()
	var t_mi := MeshInstance3D.new()
	t_mi.mesh = tst.commit()
	t_mi.material_override = n_mats["hero_trunk"]
	tg.add_child(t_mi)

	var in_mi := MeshInstance3D.new()
	in_mi.mesh = inner_st.commit()
	in_mi.material_override = n_mats["hero_canopy_inner"]
	tg.add_child(in_mi)

	var out_mi := MeshInstance3D.new()
	out_mi.mesh = outer_st.commit()
	out_mi.material_override = n_mats["hero_canopy_outer"]
	tg.add_child(out_mi)

	# Mossy angular volcanic boulders nestled at the hero tree roots
	var r_st := SurfaceTool.new()
	r_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_angular_rock(r_st, Vector3(2.15, 0.40, 1.15), Vector3(0.90, 0.50, 0.72), 7, 10, 1.2)
	_add_angular_rock(r_st, Vector3(-2.15, 0.35, -0.95), Vector3(0.75, 0.42, 0.65), 7, 10, 3.7)
	r_st.generate_normals()
	var r_mi := MeshInstance3D.new()
	r_mi.mesh = r_st.commit()
	r_mi.material_override = n_mats["rock"]
	tg.add_child(r_mi)


# ---------------------------------------------------------------------------
# 1. Coconut Palms (96 bulbous-base curved trunks + 12 sweeping fronds)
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
		var b := Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.16), s))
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
		var v: float = rng.randf_range(0.82, 1.06)
		frond_cols.append(Color(v * rng.randf_range(0.90, 1.02), v * rng.randf_range(0.94, 1.02), v * rng.randf_range(0.76, 0.88)))

	_make_multimesh(parent, "CoconutTrunks", trunk_mesh, n_mats["palm_bark"], xforms)
	_make_multimesh(parent, "CoconutFronds", crown_mesh, n_mats["palm_frond"], xforms, frond_cols)
	_make_multimesh(parent, "CoconutFruits", nut_mesh, n_mats["coconut_fruit"], xforms)


static func _palm_top_pos(t: float) -> Vector3:
	return Vector3(sin(t * 1.48) * 1.32, t * 8.7, t * t * 0.50)


static func _create_curved_palm_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 12
	var segs: int = 8
	for i in range(rings):
		var t0: float = float(i) / float(rings)
		var t1: float = float(i + 1) / float(rings)
		var c0 := _palm_top_pos(t0)
		var c1 := _palm_top_pos(t1)
		var r0: float = lerpf(0.28, 0.12, t0) + 0.22 * exp(-t0 * 8.5) + 0.015 * sin(float(i) * 3.1)
		var r1: float = lerpf(0.28, 0.12, t1) + 0.22 * exp(-t1 * 8.5)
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
	for f in range(7):
		var yaw: float = float(f) / 7.0 * TAU + 0.16
		_add_arched_card(st, top, yaw, 4.05, 2.35, 1.02, 2.55, 5, 0.16)
	for f in range(5):
		var yaw: float = float(f) / 5.0 * TAU + 0.54
		_add_arched_card(st, top + Vector3.UP * 0.15, yaw, 3.25, 2.05, 2.05, 1.48, 5, 0.12)
	st.generate_normals()
	return st.commit()


static func _create_coconut_cluster_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _palm_top_pos(0.95) + Vector3(0.0, -0.26, 0.0)
	for i in range(5):
		var a: float = float(i) * TAU / 5.0 + 0.3
		_add_angular_rock(st, top + Vector3(cos(a) * 0.25, -0.06 * (i % 2), sin(a) * 0.25), Vector3(0.14, 0.17, 0.14), 5, 7, float(i))
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 2. Tropical Woodland Trees (200 slender curved trunks + PURE alpha-scissor cards!)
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
		var b := Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.22), s))
		out.append(Transform3D(b, Vector3(x, y, z)))
	return out


static func _build_tropical_trees_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var meshes := _create_woodland_tree_meshes()

	var cols_in: Array[Color] = []
	var cols_out: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2202
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.78, 1.06)
		var warm: float = rng.randf_range(0.90, 1.12)
		cols_in.append(Color(v * 0.90, v * 0.98, v * 0.80))
		cols_out.append(Color(v * warm, v * 1.02, v * 0.78))

	_make_multimesh(parent, "TropicalTrunks", meshes["trunk"], n_mats["tree_bark"], xforms)
	# Keep historical node names for QA compatibility, now 100% alpha-scissor leaf cards!
	_make_multimesh(parent, "TropicalGhibliCrowns", meshes["inner"], n_mats["canopy_inner"], xforms, cols_in)
	_make_multimesh(parent, "TropicalFoliageFringe", meshes["outer"], n_mats["canopy_outer"], xforms, cols_out)


static func _create_woodland_tree_meshes() -> Dictionary:
	var tst := SurfaceTool.new()
	tst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var in_st := SurfaceTool.new()
	in_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out_st := SurfaceTool.new()
	out_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4041
	var crown_origin := Vector3(0.0, 4.9, 0.0)

	# Slender natural buttress roots + gently curving dark brown trunk (Ref 2!)
	for ri in range(3):
		var ra: float = float(ri) * TAU / 3.0 + 0.3
		_add_curved_tube_uv(tst, Vector3(cos(ra) * 0.92, -0.18, sin(ra) * 0.92), Vector3(cos(ra) * 0.45, 0.32, sin(ra) * 0.45), Vector3(cos(ra) * 0.16, 1.35, sin(ra) * 0.16), 0.12, 0.18, 4, 6, 1.0)
	_add_curved_tube_uv(tst, Vector3(0.0, -0.18, 0.0), Vector3(0.22, 2.0, 0.09), Vector3(-0.10, 4.05, 0.10), 0.38, 0.18, 6, 7, 2.0)

	# 5 primary boughs + secondary forks -> 18 inner cards + 20 outer sunlit cards!
	for i in range(5):
		var a: float = float(i) * TAU / 5.0 + 0.25
		var b_start := Vector3(0.0, 2.75 + (i % 2) * 0.42, 0.04)
		var b_ctrl := Vector3(cos(a) * 1.15, 4.25 + (i % 2) * 0.30, sin(a) * 1.15)
		var b_end := Vector3(cos(a) * 2.45, 5.15 + (i % 3) * 0.42, sin(a) * 2.45)
		_add_curved_tube_uv(tst, b_start, b_ctrl, b_end, 0.14, 0.055, 5, 5, 1.2)
		var s_end: Vector3 = b_end + Vector3(cos(a + 0.55) * 0.95, 0.95, sin(a + 0.55) * 0.95)
		_add_curved_tube_uv(tst, b_ctrl.lerp(b_end, 0.5), b_end + Vector3.UP * 0.45, s_end, 0.065, 0.032, 3, 4, 0.8)

		# Inner shaded leaf cards (3 per bough = 15)
		for ci in range(3):
			var p_in := b_ctrl.lerp(b_end, 0.35 + float(ci) * 0.3) + Vector3(rng.randf_range(-0.65, 0.65), rng.randf_range(-0.4, 0.5), rng.randf_range(-0.65, 0.65))
			_add_spherical_leaf_card(in_st, p_in, crown_origin, rng.randf_range(0, TAU), rng.randf_range(-0.65, 0.45), rng.randf_range(-0.35, 0.35), rng.randf_range(2.1, 2.65), 0.24)
		# Outer sunlit leaf cards (3 per bough = 15)
		for co_i in range(3):
			var p_out := b_end.lerp(s_end, float(co_i) * 0.45) + Vector3(rng.randf_range(-0.85, 0.85), rng.randf_range(-0.3, 0.85), rng.randf_range(-0.85, 0.85))
			_add_spherical_leaf_card(out_st, p_out, crown_origin, rng.randf_range(0, TAU), rng.randf_range(-0.75, 0.35), rng.randf_range(-0.4, 0.4), rng.randf_range(2.0, 2.6), 0.28)

	# Crown center & top airy cards (3 inner + 5 outer = 38 cards total!)
	for k in range(3):
		var ka: float = float(k) * TAU / 3.0
		_add_spherical_leaf_card(in_st, Vector3(cos(ka) * 0.8, 5.85, sin(ka) * 0.8), crown_origin, ka, -0.45, 0.2, 2.45, 0.26)
	for k in range(5):
		var ka2: float = float(k) * TAU / 5.0 + 0.3
		_add_spherical_leaf_card(out_st, Vector3(cos(ka2) * 1.15, 6.45 + (k % 2) * 0.55, sin(ka2) * 1.15), crown_origin, ka2, -0.82, 0.15, 2.35, 0.28)

	tst.generate_normals()
	return {
		"trunk": tst.commit(),
		"inner": in_st.commit(),
		"outer": out_st.commit(),
	}


# ---------------------------------------------------------------------------
# 3. Banana Trees (72 stems + 7 split leaves + hanging jantung pisang!)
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
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y, z)))
	return out


static func _build_bananas_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var stem_mesh := _create_banana_stem_mesh()
	var leaf_mesh := _create_banana_leaves_mesh()
	var heart_mesh := _create_banana_heart_mesh()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3303
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.82, 1.04)
		cols.append(Color(v * rng.randf_range(0.92, 1.04), v * 1.00, v * 0.78))
	_make_multimesh(parent, "BananaStems", stem_mesh, n_mats["banana_stem"], xforms)
	_make_multimesh(parent, "BananaLeaves", leaf_mesh, n_mats["banana_leaf"], xforms, cols)
	_make_multimesh(parent, "BananaHearts", heart_mesh, n_mats["banana_heart"], xforms)


static func _create_banana_stem_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_curved_tube_uv(st, Vector3(0.0, 0.0, 0.0), Vector3(0.08, 1.35, 0.04), Vector3(0.0, 2.75, 0.0), 0.21, 0.11, 6, 8, 1.5)
	st.generate_normals()
	return st.commit()


static func _create_banana_leaves_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 2.65, 0.0)
	for i in range(7):
		var yaw: float = float(i) / 7.0 * TAU + (0.18 if i % 2 == 0 else -0.10)
		_add_arched_card(st, top, yaw, 2.55 if i % 2 == 0 else 2.15, 1.38, 1.05 if i % 2 == 0 else 1.48, 1.55 if i % 2 == 0 else 1.05, 4, 0.09)
	st.generate_normals()
	return st.commit()


static func _create_banana_heart_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_curved_tube_uv(st, Vector3(0.05, 2.52, 0.0), Vector3(0.32, 2.38, 0.0), Vector3(0.42, 1.98, 0.0), 0.04, 0.03, 4, 5, 1.0)
	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof: Array[Vector2] = [Vector2(0.01, 1.58), Vector2(0.11, 1.72), Vector2(0.14, 1.88), Vector2(0.08, 2.00), Vector2(0.01, 2.04)]
	_add_lathe_mesh(bst, prof, 8)
	var arr := bst.commit().surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(0, verts.size(), 3):
		_tri(st, verts[i] + Vector3(0.42, 0.0, 0.0), verts[i + 1] + Vector3(0.42, 0.0, 0.0), verts[i + 2] + Vector3(0.42, 0.0, 0.0))
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 4. Bamboo Clumps (52 arching culms with raised node rings!)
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
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y, z)))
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
		var v: float = rng.randf_range(0.84, 1.04)
		culm_cols.append(Color(v * 0.94, v * 1.00, v * 0.78))
		leaf_cols.append(Color(v * 0.88, v * 0.98, v * 0.76))
	_make_multimesh(parent, "BambooCulms", culm_mesh, n_mats["bamboo_culm"], xforms, culm_cols)
	_make_multimesh(parent, "BambooLeaves", leaf_mesh, n_mats["bamboo_leaf"], xforms, leaf_cols)


static func _create_bamboo_culms_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		var h: float = 7.6 if i % 2 == 0 else 6.2
		var lean: float = 1.65 if i % 2 == 0 else 1.15
		var p0 := Vector3(cos(a) * 0.36, 0.0, sin(a) * 0.36)
		var p1 := p0 + Vector3(cos(a) * lean * 0.28, h * 0.52, sin(a) * lean * 0.28)
		var p2 := p0 + Vector3(cos(a) * lean, h, sin(a) * lean)
		_add_curved_tube_uv(st, p0, p1, p2, 0.092, 0.038, 7, 6, 3.0)
		for nk in range(1, 6):
			var nt: float = float(nk) / 6.0
			var omt: float = 1.0 - nt
			var np: Vector3 = p0 * (omt * omt) + p1 * (2.0 * omt * nt) + p2 * (nt * nt)
			var nr: float = lerpf(0.092, 0.038, nt) + 0.018
			_add_curved_tube_uv(st, np - Vector3.UP * 0.03, np, np + Vector3.UP * 0.03, nr, nr, 1, 6, 0.2)
	st.generate_normals()
	return st.commit()


static func _create_bamboo_leaves_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		var h: float = 7.4 if i % 2 == 0 else 6.0
		var lean: float = 1.55 if i % 2 == 0 else 1.08
		var top_pt := Vector3(cos(a) * (0.36 + lean), h, sin(a) * (0.36 + lean))
		var mid_pt := Vector3(cos(a) * (0.36 + lean * 0.65), h * 0.78, sin(a) * (0.36 + lean * 0.65))
		_add_arched_card(st, top_pt, a, 2.35, 1.85, 0.65, 1.15, 3, 0.06)
		_add_arched_card(st, top_pt, a + 1.05, 1.95, 1.65, 0.45, 0.95, 3, 0.05)
		_add_arched_card(st, mid_pt, a - 0.85, 2.05, 1.65, 0.45, 1.05, 3, 0.05)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 5. Terraced Rice Paddy (southeast sawah + backyard sawah)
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
				xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.90, 1.22), s)), Vector3(px, py, pz)))
				var gold_t: float = clampf((py - 0.5) * 0.25 + sin(pz * 0.22) * 0.35 + 0.35, 0.0, 1.0)
				colors.append(Color(0.72, 0.88, 0.52).lerp(Color(1.04, 0.88, 0.42), gold_t * 0.88))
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
				xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s2, s2, s2)), Vector3(px2, py2, pz2)))
				colors.append(Color(rng.randf_range(0.70, 0.86), rng.randf_range(0.88, 1.00), rng.randf_range(0.50, 0.64)))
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
		_add_upright_crossed_card(st, Vector3.ZERO, float(i) * PI / 3.0 + 0.15, 1.15, 0.95, 0.10)
	st.generate_normals()
	_make_multimesh(parent, "SawahRiceTufts", st.commit(), n_mats["rice_stalk"], xforms, colors)


# ---------------------------------------------------------------------------
# 6. PURE Alpha-Scissor Layered Bushes (280 clumps, zero solid spheres!)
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
		var y: float = TerrainData.get_height(x, z) - 0.12
		var s: float = rng.randf_range(0.75, 1.48)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.88, s)), Vector3(x, y, z)))
	return out


static func _build_bushes_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var in_st := SurfaceTool.new()
	in_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out_st := SurfaceTool.new()
	out_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var co := Vector3(0.0, 0.25, 0.0)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0
		_add_spherical_leaf_card(in_st, Vector3(cos(a) * 0.30, 0.44, sin(a) * 0.30), co, a + PI * 0.5, -0.35, 0.1, 1.15, 0.16)
		_add_spherical_leaf_card(out_st, Vector3(cos(a + 0.4) * 0.52, 0.56 + (i % 2) * 0.18, sin(a + 0.4) * 0.52), co, a + 0.4 + PI * 0.5, -0.52, -0.1, 1.18, 0.18)

	var cols_in: Array[Color] = []
	var cols_out: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5505
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.76, 1.04)
		cols_in.append(Color(v * 0.88, v * 0.96, v * 0.78))
		cols_out.append(Color(v * rng.randf_range(0.92, 1.08), v * 1.00, v * 0.78))
	_make_multimesh(parent, "VillageBushes", in_st.commit(), n_mats["bush_inner"], xforms, cols_in)
	_make_multimesh(parent, "VillageBushesFringe", out_st.commit(), n_mats["bush_outer"], xforms, cols_out)


# ---------------------------------------------------------------------------
# 7. NEW (Ref 2): Tropical Ferns lining dirt roadsides & forest edges (~820!)
# ---------------------------------------------------------------------------

static func _scatter_ferns(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 26:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < int(target * 0.62):
			# Lush ferns framing left & right edges of EVERY dirt road!
			var poly: Array = TerrainData.ROAD_POLYLINES[rng.randi() % TerrainData.ROAD_POLYLINES.size()]
			var si: int = rng.randi() % (poly.size() - 1)
			var pa: Vector2 = poly[si]
			var pb: Vector2 = poly[si + 1]
			var pt: Vector2 = pa.lerp(pb, rng.randf())
			var perp := (pb - pa).normalized().rotated(PI * 0.5)
			var side_sign: float = -1.0 if rng.randf() < 0.5 else 1.0
			var off: float = rng.randf_range(2.35, 5.4)
			x = pt.x + perp.x * off * side_sign
			z = pt.y + perp.y * off * side_sign
		elif out.size() < int(target * 0.85):
			# Moist ferns hugging riverbanks & Alas forest floor
			var seg_i: int = rng.randi() % (TerrainData.RIVER_PTS.size() - 1)
			var a: Vector2 = TerrainData.RIVER_PTS[seg_i]
			var b: Vector2 = TerrainData.RIVER_PTS[seg_i + 1]
			var pt2: Vector2 = a.lerp(b, rng.randf())
			var perp2 := (b - a).normalized().rotated(PI * 0.5)
			var off2: float = rng.randf_range(4.6, 8.8) * (-1.0 if rng.randf() < 0.5 else 1.0)
			x = pt2.x + perp2.x * off2
			z = pt2.y + perp2.y * off2
		else:
			x = rng.randf_range(36.0, 92.0)
			z = rng.randf_range(-48.0, 32.0)
		if absf(x) > 128.0 or absf(z) > 128.0:
			continue
		if TerrainData.road_distance(x, z) < 2.25 or TerrainData.river_distance(x, z) < 4.3:
			continue
		if TerrainData.on_bridge(x, z) or TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z):
			continue
		if _is_inside_pad(x, z, zones, -1.8):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.04
		var s: float = rng.randf_range(0.68, 1.32)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s)), Vector3(x, y, z)))
	return out


static func _build_ferns_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(8):
		var yaw: float = float(i) * TAU / 8.0 + 0.14
		var length: float = 1.05 if i % 2 == 0 else 0.82
		var lift: float = 0.56 if i % 2 == 0 else 0.48
		var droop: float = 0.52 if i % 2 == 0 else 0.36
		_add_arched_card(st, Vector3.UP * 0.06, yaw, length, 0.56, lift, droop, 4, 0.04)
	st.generate_normals()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 8108
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.76, 1.04)
		cols.append(Color(v * rng.randf_range(0.92, 1.06), v * 1.02, v * rng.randf_range(0.76, 0.90)))
	_make_multimesh(parent, "VillageFerns", st.commit(), n_mats["fern_frond"], xforms, cols)


# ---------------------------------------------------------------------------
# 8. NEW (Ref 1): Golden/Amber Dry Grass Tussocks / Alang-Alang (~1,050!)
# ---------------------------------------------------------------------------

static func _scatter_golden_tussocks(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Dictionary:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var uses_tex: bool = false
	var tries: int = 0
	var amber := Color(0.76, 0.58, 0.25)
	var golden := Color(0.68, 0.54, 0.26)
	var dry_olive := Color(0.58, 0.46, 0.22)

	while xforms.size() < target and tries < target * 22:
		tries += 1
		var x: float = rng.randf_range(-92.0, 96.0)
		var z: float = rng.randf_range(-82.0, 88.0)
		# Organic clumped patchiness (Ref 1 golden tussock drifts!)
		var patch: float = sin(x * 0.095 + 1.2) * cos(z * 0.088 - 0.7) + sin((x + z) * 0.055) * 0.55
		if patch < -0.15 and rng.randf() < 0.78:
			continue
		if TerrainData.road_distance(x, z) < 2.8 or TerrainData.river_distance(x, z) < 4.4:
			continue
		if TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z):
			continue
		var dx_h: float = x + 11.0
		var dz_h: float = z - 6.0
		var near_hero: bool = (dx_h * dx_h + dz_h * dz_h) < 30.0 and (dx_h * dx_h + dz_h * dz_h) > 3.0
		if not near_hero and _is_inside_pad(x, z, zones, -1.6):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.03
		var s: float = rng.randf_range(0.74, 1.38)
		xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.82, 1.28), s)), Vector3(x, y, z)))
		var roll: float = rng.randf()
		var c: Color = amber if roll < 0.42 else (golden if roll < 0.78 else dry_olive)
		colors.append(c)
	return {"xforms": xforms, "colors": colors, "uses_tex": uses_tex}


static func _build_golden_tussocks_multimesh(parent: Node3D, data: Dictionary, n_mats: Dictionary) -> void:
	var xforms: Array[Transform3D] = data.xforms
	var colors: Array[Color] = data.colors
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if bool(n_mats.get("tussock_uses_tex", false)):
		for i in range(4):
			_add_upright_crossed_card(st, Vector3.ZERO, float(i) * PI / 4.0 + 0.12, 0.92, 0.78, 0.12)
		st.generate_normals()
	else:
		# 7 slender arching golden-orange tussock blades per clump
		for i in range(7):
			var a: float = float(i) * TAU / 7.0 + 0.2
			var dir := Vector3(cos(a), 0.0, sin(a))
			var side := Vector3(-sin(a), 0.0, cos(a))
			var h: float = 0.56 + float(i % 3) * 0.16
			var droop: float = 0.24 + float(i % 2) * 0.14
			var p0 := dir * 0.08
			var p1 := dir * (0.08 + droop * 0.25) + Vector3.UP * (h * 0.45)
			var p2 := dir * (0.08 + droop * 0.70) + Vector3.UP * (h * 0.80)
			var p3 := dir * (0.08 + droop * 1.25) + Vector3.UP * (h * 0.92)
			var w0 := 0.036; var w1 := 0.025; var w2 := 0.014
			_tri(st, p0 - side * w0, p1 - side * w1, p0 + side * w0, Vector2(0, 0.0), Vector2(0, 0.38), Vector2(1, 0.0))
			_tri(st, p0 + side * w0, p1 - side * w1, p1 + side * w1, Vector2(1, 0.0), Vector2(0, 0.38), Vector2(1, 0.38))
			_tri(st, p1 - side * w1, p2 - side * w2, p1 + side * w1, Vector2(0, 0.38), Vector2(0, 0.74), Vector2(1, 0.38))
			_tri(st, p1 + side * w1, p2 - side * w2, p2 + side * w2, Vector2(1, 0.38), Vector2(0, 0.74), Vector2(1, 0.74))
			_tri(st, p2 - side * w2, p3, p2 + side * w2, Vector2(0, 0.74), Vector2(0.5, 1.0), Vector2(1, 0.74))
	_make_multimesh(parent, "GoldenTussocks", st.commit(), n_mats["tussock"], xforms, colors)


# ---------------------------------------------------------------------------
# 9. Short Fine Olive/Moss/Emerald Meadow Turf Grass (4,400 tufts, 0.18-0.34m!)
# ---------------------------------------------------------------------------

static func _scatter_grass_tufts(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 18:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < int(target * 0.60):
			x = rng.randf_range(-56.0, 50.0)
			z = rng.randf_range(-46.0, 48.0)
		else:
			x = rng.randf_range(-110.0, 110.0)
			z = rng.randf_range(-98.0, 98.0)
		if TerrainData.road_distance(x, z) < 2.65 or TerrainData.river_distance(x, z) < 4.3:
			continue
		if TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z):
			continue
		var dx_h: float = x + 11.0
		var dz_h: float = z - 6.0
		var near_hero: bool = (dx_h * dx_h + dz_h * dz_h) < 34.0 and (dx_h * dx_h + dz_h * dz_h) > 3.0
		if not near_hero and _is_inside_pad(x, z, zones, -1.6):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.02
		var s: float = rng.randf_range(0.76, 1.38)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.84, 1.24), s)), Vector3(x, y, z)))
	return out


static func _build_grass_tufts_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Short dense natural blades (~0.18-0.34m, slender, NOT giant spiky triangles!)
	for i in range(7):
		var a: float = float(i) * TAU / 7.0 + 0.14
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var h: float = 0.18 + float(i % 3) * 0.08
		var droop: float = 0.10 + float(i % 2) * 0.06
		var p0 := dir * 0.08
		var p1 := dir * (0.08 + droop * 0.25) + Vector3.UP * (h * 0.44)
		var p2 := dir * (0.08 + droop * 0.65) + Vector3.UP * (h * 0.80)
		var p3 := dir * (0.08 + droop * 1.15) + Vector3.UP * (h * 0.96)
		var w0 := 0.028; var w1 := 0.020; var w2 := 0.011
		_tri(st, p0 - side * w0, p1 - side * w1, p0 + side * w0, Vector2(0, 0.0), Vector2(0, 0.36), Vector2(1, 0.0))
		_tri(st, p0 + side * w0, p1 - side * w1, p1 + side * w1, Vector2(1, 0.0), Vector2(0, 0.36), Vector2(1, 0.36))
		_tri(st, p1 - side * w1, p2 - side * w2, p1 + side * w1, Vector2(0, 0.36), Vector2(0, 0.72), Vector2(1, 0.36))
		_tri(st, p1 + side * w1, p2 - side * w2, p2 + side * w2, Vector2(1, 0.36), Vector2(0, 0.72), Vector2(1, 0.72))
		_tri(st, p2 - side * w2, p3, p2 + side * w2, Vector2(0, 0.72), Vector2(0.5, 1.0), Vector2(1, 0.72))
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7707
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.76, 1.08)
		cols.append(Color(v * rng.randf_range(0.90, 1.08), v * 1.00, v * rng.randf_range(0.72, 0.90)))
	_make_multimesh(parent, "MeadowGrassSea", st.commit(), n_mats["meadow_grass"], xforms, cols)


# ---------------------------------------------------------------------------
# 10. Wildflower Drifts (650 clusters: curved stems + tilted 5-petal blooms)
# ---------------------------------------------------------------------------

static func _scatter_flowers(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Dictionary:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var white_daisy := Color(0.98, 0.96, 0.90)
	var cream_daisy := Color(0.96, 0.90, 0.72)
	var yellow_cup := Color(0.96, 0.78, 0.20)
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
		var is_cluster: bool = xforms.size() < int(target * 0.68)
		var c_idx: int = 0
		if is_cluster:
			c_idx = rng.randi() % cluster_centers.size()
			var cc: Vector2 = cluster_centers[c_idx]
			x = cc.x + rng.randf_range(-11.5, 11.5)
			z = cc.y + rng.randf_range(-11.5, 11.5)
		else:
			x = rng.randf_range(-80.0, 80.0)
			z = rng.randf_range(-70.0, 76.0)
		if TerrainData.road_distance(x, z) < 2.9 or TerrainData.river_distance(x, z) < 4.5:
			continue
		if TerrainData.is_in_sawah(x, z) or _is_in_backyard_sawah(x, z):
			continue
		var dx_h: float = x + 11.0
		var dz_h: float = z - 6.0
		var near_hero: bool = (dx_h * dx_h + dz_h * dz_h) < 34.0 and (dx_h * dx_h + dz_h * dz_h) > 3.2
		if not near_hero and _is_inside_pad(x, z, zones, -1.2):
			continue
		var y: float = TerrainData.get_height(x, z) + 0.01
		var s: float = rng.randf_range(0.76, 1.24)
		xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y, z)))
		var roll: float = rng.randf()
		if is_cluster and c_idx % 3 == 1:
			colors.append(yellow_cup if roll < 0.72 else white_daisy)
		else:
			colors.append(white_daisy if roll < 0.56 else (cream_daisy if roll < 0.80 else yellow_cup))
	return {"xforms": xforms, "colors": colors}


static func _build_flowers_multimesh(parent: Node3D, data: Dictionary, n_mats: Dictionary) -> void:
	var xforms: Array[Transform3D] = data.xforms
	var colors: Array[Color] = data.colors
	if xforms.is_empty():
		return
	var s_st := SurfaceTool.new()
	s_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p_st := SurfaceTool.new()
	p_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_st := SurfaceTool.new()
	c_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var specs: Array = [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.04, 0.30, 0.02), Vector3(0.14, 0.0, 0.08)],
		[Vector3(0.16, 0.0, 0.12), Vector3(0.24, 0.24, 0.18), Vector3(-0.18, 0.0, 0.20)],
		[Vector3(-0.14, 0.0, -0.10), Vector3(-0.22, 0.27, -0.18), Vector3(0.22, 0.0, -0.15)],
	]
	for sp in specs:
		var base_p: Vector3 = sp[0]
		var top_p: Vector3 = sp[1]
		var tilt_eul: Vector3 = sp[2]
		_add_curved_tube_uv(s_st, base_p, (base_p + top_p) * 0.5 + Vector3(0.02, 0.04, 0.0), top_p, 0.014, 0.009, 3, 4, 1.0)
		var b := Basis.from_euler(tilt_eul)
		for pi in range(5):
			var pa: float = float(pi) * TAU / 5.0
			var dir: Vector3 = b * Vector3(cos(pa), 0.14, sin(pa))
			var side: Vector3 = b * Vector3(-sin(pa), 0.0, cos(pa))
			_tri(p_st, top_p, top_p + dir * 0.115 + side * 0.038, top_p + dir * 0.115 - side * 0.038)
		_add_lowpoly_octa(c_st, top_p + b * Vector3(0.0, 0.018, 0.0), 0.038)
	s_st.generate_normals()
	p_st.generate_normals()
	c_st.generate_normals()
	_make_multimesh(parent, "WildFlowersStems", s_st.commit(), n_mats["flower_stem"], xforms)
	_make_multimesh(parent, "WildFlowersPetals", p_st.commit(), n_mats["flower_petal"], xforms, colors)
	_make_multimesh(parent, "WildFlowersCenters", c_st.commit(), n_mats["flower_center"], xforms)


# ---------------------------------------------------------------------------
# 11. Angular Moss-Capped Volcanic Rocks (165: river, roadsides & forest!)
# ---------------------------------------------------------------------------

static func _scatter_rocks(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 35:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < 78:
			var seg_i: int = rng.randi() % (TerrainData.RIVER_PTS.size() - 1)
			var a: Vector2 = TerrainData.RIVER_PTS[seg_i]
			var b: Vector2 = TerrainData.RIVER_PTS[seg_i + 1]
			var pt: Vector2 = a.lerp(b, rng.randf())
			var perp := (b - a).normalized().rotated(PI * 0.5)
			var offset: float = rng.randf_range(3.6, 7.6) * (-1.0 if rng.randf() < 0.5 else 1.0)
			x = pt.x + perp.x * offset
			z = pt.y + perp.y * offset
		elif out.size() < 125:
			# Mossy boulders hugging dirt roadsides (Ref 2!)
			var poly: Array = TerrainData.ROAD_POLYLINES[rng.randi() % TerrainData.ROAD_POLYLINES.size()]
			var si: int = rng.randi() % (poly.size() - 1)
			var pa: Vector2 = poly[si]
			var pb: Vector2 = poly[si + 1]
			var pt2: Vector2 = pa.lerp(pb, rng.randf())
			var perp2 := (pb - pa).normalized().rotated(PI * 0.5)
			var off2: float = rng.randf_range(2.6, 5.2) * (-1.0 if rng.randf() < 0.5 else 1.0)
			x = pt2.x + perp2.x * off2
			z = pt2.y + perp2.y * off2
		else:
			x = rng.randf_range(-108.0, 112.0)
			z = rng.randf_range(-88.0, 92.0)
		if TerrainData.road_distance(x, z) < 2.45 or TerrainData.on_bridge(x, z):
			continue
		if _is_inside_pad(x, z, zones, 0.0):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.12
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
	_add_angular_rock(st, Vector3(0.0, 0.35, 0.0), Vector3(0.92, 0.64, 0.84), 7, 10, 2.1)
	st.generate_normals()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 6606
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.76, 1.08)
		cols.append(Color(v, v * 0.97, v * 0.94))
	_make_multimesh(parent, "RiverRocks", st.commit(), n_mats["rock"], xforms, cols)


# ---------------------------------------------------------------------------
# 12. PLN Utility Poles (spawn sightline kept CLEAR!)
# ---------------------------------------------------------------------------

static func _build_utility_lines(parent: Node3D, n_mats: Dictionary) -> void:
	var ug := Node3D.new()
	ug.name = "UtilityLines"
	parent.add_child(ug)

	var cable_st := SurfaceTool.new()
	cable_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_cables: bool = false
	var spawn_cam_center := Vector2(-19.0, -2.0)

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
			# Never block the default spawn camera / player sightline!
			if Vector2(wx, wz).distance_to(spawn_cam_center) < 9.5:
				continue
			if TerrainData.river_distance(wx, wz) < 5.0 or TerrainData.on_bridge(wx, wz):
				continue
			var wy: float = TerrainData.get_height(wx, wz)
			var yaw: float = atan2(dir.x, dir.y)
			var with_trafo: bool = (poly_idx == 0 and (i == 4 or i == 6))
			_add_utility_pole(ug, Vector3(wx, wy, wz), yaw, n_mats, with_trafo)
			poles.append({"pos": Vector3(wx, wy, wz), "right": Vector3(perp.x, 0.0, perp.y)})

		for i in range(poles.size() - 1):
			var pa: Dictionary = poles[i]
			var pb: Dictionary = poles[i + 1]
			var pos_a: Vector3 = pa.pos
			var pos_b: Vector3 = pb.pos
			var dist: float = pos_a.distance_to(pos_b)
			if dist > 48.0:
				continue
			var r_a: Vector3 = pa.right
			var r_b: Vector3 = pb.right
			var sag: float = clampf(dist * 0.048, 0.45, 1.55)
			for wire_off in [-0.68, 0.0, 0.68]:
				_add_catenary_ribbon(cable_st, pos_a + Vector3.UP * 7.05 + r_a * wire_off, pos_b + Vector3.UP * 7.05 + r_b * wire_off, sag, 0.017, 10)
				has_cables = true

	if has_cables:
		cable_st.generate_normals()
		var cm := MeshInstance3D.new()
		cm.name = "UtilityCables"
		cm.mesh = cable_st.commit()
		cm.material_override = n_mats["cable"]
		ug.add_child(cm)


static func _add_utility_pole(parent: Node3D, base_pos: Vector3, yaw: float, n_mats: Dictionary, with_transformer: bool) -> void:
	var pg := Node3D.new()
	pg.position = base_pos
	pg.rotation.y = yaw
	parent.add_child(pg)

	var collar := MeshInstance3D.new()
	var ccm := CylinderMesh.new()
	ccm.top_radius = 0.25; ccm.bottom_radius = 0.30; ccm.height = 0.85; ccm.radial_segments = 8
	collar.mesh = ccm; collar.material_override = n_mats["rock"]; collar.position = Vector3(0.0, -0.05, 0.0)
	pg.add_child(collar)

	var pole := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.13; pcm.bottom_radius = 0.22; pcm.height = 9.0; pcm.radial_segments = 10
	pole.mesh = pcm; pole.material_override = n_mats["concrete_pole"]; pole.position = Vector3(0.0, 3.0, 0.0)
	pg.add_child(pole)

	for r_i in range(8):
		var rung := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(0.20, 0.032, 0.032)
		rung.mesh = rbm; rung.material_override = n_mats["wrought_iron"]
		rung.position = Vector3(0.22 if r_i % 2 == 0 else -0.22, 2.0 + float(r_i) * 0.62, 0.0)
		pg.add_child(rung)

	for z_off in [-0.15, 0.15]:
		var arm := MeshInstance3D.new()
		var abm := BoxMesh.new()
		abm.size = Vector3(1.82, 0.09, 0.07)
		arm.mesh = abm; arm.material_override = n_mats["wrought_iron"]; arm.position = Vector3(0.0, 6.84, z_off)
		pg.add_child(arm)
	for sgn in [-1.0, 1.0]:
		var brace := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(0.045, 0.85, 0.045)
		brace.mesh = bbm; brace.material_override = n_mats["wrought_iron"]
		brace.position = Vector3(sgn * 0.42, 6.50, 0.0); brace.rotation.z = sgn * 0.86
		pg.add_child(brace)

	for ix in [-0.68, 0.0, 0.68]:
		for ring_i in range(3):
			var disc := MeshInstance3D.new()
			var dcm := CylinderMesh.new()
			var rad: float = 0.088 if ring_i == 0 else (0.072 if ring_i == 1 else 0.052)
			dcm.top_radius = rad * 0.72; dcm.bottom_radius = rad; dcm.height = 0.065; dcm.radial_segments = 8
			disc.mesh = dcm
			disc.material_override = n_mats["insulator_brown"] if ring_i != 1 else n_mats["insulator_white"]
			disc.position = Vector3(ix, 6.92 + float(ring_i) * 0.055, 0.0)
			pg.add_child(disc)

	if with_transformer:
		var tg := Node3D.new()
		tg.position = Vector3(0.0, 5.25, 0.56)
		pg.add_child(tg)
		var drum := MeshInstance3D.new()
		var tcm := CylinderMesh.new()
		tcm.top_radius = 0.34; tcm.bottom_radius = 0.34; tcm.height = 0.96; tcm.radial_segments = 12
		drum.mesh = tcm; drum.material_override = n_mats["transformer_grey"]
		tg.add_child(drum)
		for fi in range(6):
			var fa: float = float(fi) * TAU / 6.0
			var fin := MeshInstance3D.new()
			var fbm := BoxMesh.new()
			fbm.size = Vector3(0.04, 0.82, 0.16)
			fin.mesh = fbm; fin.material_override = n_mats["transformer_grey"]
			fin.position = Vector3(cos(fa) * 0.38, 0.0, sin(fa) * 0.38); fin.rotation.y = -fa + PI * 0.5
			tg.add_child(fin)
		for by in [-0.28, 0.28]:
			var br := MeshInstance3D.new()
			var brbm := BoxMesh.new()
			brbm.size = Vector3(0.32, 0.08, 0.44)
			br.mesh = brbm; br.material_override = n_mats["wrought_iron"]; br.position = Vector3(0.0, by, -0.34)
			tg.add_child(br)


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
# 13. Sculpted Gooseneck Wrought-Iron Street Lamps (22)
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
		_add_street_lamp(lg, Vector3(lx, TerrainData.get_height(lx, lz), lz), rot_y, n_mats, lamp_lights, lamp_bulbs)


static func _add_street_lamp(parent: Node3D, base_pos: Vector3, rot_y: float, n_mats: Dictionary, lamp_lights: Array[OmniLight3D], lamp_bulbs: Array[MeshInstance3D]) -> void:
	var sg := Node3D.new()
	sg.position = base_pos
	sg.rotation.y = rot_y
	parent.add_child(sg)

	var b1 := MeshInstance3D.new()
	var b1m := CylinderMesh.new()
	b1m.top_radius = 0.20; b1m.bottom_radius = 0.26; b1m.height = 1.65; b1m.radial_segments = 8
	b1.mesh = b1m; b1.material_override = n_mats["concrete_pole"]; b1.position = Vector3(0.0, -0.58, 0.0)
	sg.add_child(b1)
	var b2 := MeshInstance3D.new()
	var b2m := CylinderMesh.new()
	b2m.top_radius = 0.14; b2m.bottom_radius = 0.19; b2m.height = 0.28; b2m.radial_segments = 8
	b2.mesh = b2m; b2.material_override = n_mats["concrete_pole"]; b2.position = Vector3(0.0, 0.36, 0.0)
	sg.add_child(b2)

	var post := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.048; pcm.bottom_radius = 0.082; pcm.height = 4.10; pcm.radial_segments = 10
	post.mesh = pcm; post.material_override = n_mats["wrought_iron"]; post.position = Vector3(0.0, 2.52, 0.0)
	sg.add_child(post)

	var col_ring := MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 0.095; crm.bottom_radius = 0.095; crm.height = 0.08; crm.radial_segments = 10
	col_ring.mesh = crm; col_ring.material_override = n_mats["wrought_iron"]; col_ring.position = Vector3(0.0, 1.35, 0.0)
	sg.add_child(col_ring)

	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_curved_tube_uv(gst, Vector3(0.0, 4.50, 0.0), Vector3(0.0, 5.25, 0.34), Vector3(0.0, 4.78, 0.90), 0.046, 0.032, 7, 7, 1.0)
	gst.generate_normals()
	var arm := MeshInstance3D.new()
	arm.mesh = gst.commit(); arm.material_override = n_mats["wrought_iron"]
	sg.add_child(arm)

	var sst := SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s_prof: Array[Vector2] = [Vector2(0.32, 0.0), Vector2(0.30, 0.02), Vector2(0.19, 0.08), Vector2(0.11, 0.16), Vector2(0.05, 0.24)]
	_add_lathe_mesh(sst, s_prof, 12)
	sst.generate_normals()
	var shade_mat := (n_mats["wrought_iron"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shade := MeshInstance3D.new()
	shade.mesh = sst.commit(); shade.material_override = shade_mat; shade.position = Vector3(0.0, 4.56, 0.90)
	sg.add_child(shade)

	var globe := MeshInstance3D.new()
	var gsm := SphereMesh.new()
	gsm.radius = 0.145; gsm.height = 0.26; gsm.radial_segments = 10; gsm.rings = 6
	globe.mesh = gsm; globe.material_override = n_mats["glass_cover"]; globe.position = Vector3(0.0, 4.49, 0.90)
	sg.add_child(globe)

	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(1.0, 0.94, 0.78)
	b_mat.emission_enabled = true
	b_mat.emission = Color(1.0, 0.78, 0.42)
	b_mat.emission_energy_multiplier = 0.15
	b_mat.roughness = 0.25

	var bulb := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 0.085; bsm.height = 0.17; bsm.radial_segments = 8; bsm.rings = 5
	bulb.mesh = bsm; bulb.material_override = b_mat; bulb.position = Vector3(0.0, 4.50, 0.90)
	sg.add_child(bulb)
	lamp_bulbs.append(bulb)

	var omni := OmniLight3D.new()
	omni.position = Vector3(0.0, 4.30, 0.90)
	omni.light_color = Color(1.0, 0.78, 0.45)
	omni.light_energy = 0.0
	omni.omni_range = 11.5
	omni.omni_attenuation = 1.6
	omni.shadow_enabled = false
	sg.add_child(omni)
	lamp_lights.append(omni)


# ---------------------------------------------------------------------------
# 14. Lightweight Locally-Pivoted Hero Sway Nodes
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
		s_mi.mesh = stem_mesh; s_mi.material_override = n_mats["banana_stem"]
		hn.add_child(s_mi)
		var l_mi := MeshInstance3D.new()
		l_mi.mesh = leaf_mesh; l_mi.material_override = n_mats["banana_leaf_hero"]
		hn.add_child(l_mi)
		parent.add_child(hn)
		sway_nodes.append(hn)


static func _add_lowpoly_octa(st: SurfaceTool, center: Vector3, r: float) -> void:
	var t := center + Vector3(0.0, r, 0.0)
	var b := center + Vector3(0.0, -r, 0.0)
	var p0 := center + Vector3(r, 0.0, 0.0)
	var p1 := center + Vector3(0.0, 0.0, r)
	var p2 := center + Vector3(-r, 0.0, 0.0)
	var p3 := center + Vector3(0.0, 0.0, -r)
	_tri(st, p1, t, p0); _tri(st, p2, t, p1); _tri(st, p3, t, p2); _tri(st, p0, t, p3)
	_tri(st, p0, b, p1); _tri(st, p1, b, p2); _tri(st, p2, b, p3); _tri(st, p3, b, p0)
