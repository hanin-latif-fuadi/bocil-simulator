class_name TerrainBuilder
extends RefCounted

## Builds the 320m x 320m Indonesian village valley terrain, heightmap collision,
## raised dirt road ribbons, animated meandering river, flooded terraced sawah pools,
## arched bamboo/wooden bridges, soccer pitch surface, and distant misty mountain rings.

const GRID_RES: int = 160
const ROAD_HALF_W: float = 2.45
const ROAD_SKIRT_W: float = 3.25
const ROAD_SAMPLE_STEP: float = 1.85
const RIVER_HALF_W: float = 6.2
const RIVER_SAMPLE_STEP: float = 2.6

const TERRAIN_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_grass_tex = false;
uniform vec3 olive_moss : source_color = vec3(0.42, 0.50, 0.19);
uniform vec3 deep_turf : source_color = vec3(0.21, 0.34, 0.13);
uniform vec3 dry_ochre : source_color = vec3(0.56, 0.43, 0.19);
uniform vec3 shadow_tint : source_color = vec3(0.24, 0.33, 0.32);
uniform float wind_speed = 0.55;

varying vec3 v_world_pos;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.17);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base_col = COLOR.rgb;
	// Detect turf/meadow so dirt paths, river pebbles, and volcanic rock keep their true tones
	float grass_mask = clamp((base_col.g - base_col.r * 0.86) * 4.2, 0.0, 1.0);

	// 3-scale grass/moss sampling for crisp close-up turf stipple (Ref 1 Rinjani)
	float macro_tex = 0.5;
	float micro_tex = 0.5;
	if (has_grass_tex) {
		vec3 t_macro = texture(grass_tex, v_world_pos.xz * 0.19).rgb;
		vec3 t_micro = texture(grass_tex, v_world_pos.xz * 0.68).rgb;
		vec3 t_stip = texture(grass_tex, v_world_pos.xz * 1.45 + vec2(0.37, -0.21)).rgb;
		macro_tex = dot(t_macro, vec3(0.30, 0.52, 0.18));
		micro_tex = dot(t_micro, vec3(0.30, 0.52, 0.18));
		float stip_lum = dot(t_stip, vec3(0.30, 0.52, 0.18));
		float grain = macro_tex * 0.40 + micro_tex * 0.34 + stip_lum * 0.26;
		vec3 tex_blend = mix(mix(t_macro, t_micro, 0.42), t_stip, 0.28);
		float fine_n = (vn(v_world_pos.xz * 3.8) - 0.5) * 0.12;
		base_col = mix(base_col, base_col * mix(vec3(0.66), vec3(1.28), smoothstep(0.11, 0.68, grain + fine_n)), 0.84);
		base_col = mix(base_col, tex_blend * 1.14, 0.34 * grass_mask);
	}

	// Organic upland moss/dry-grass patchiness matching GoldenTussocks
	float patch_n = vn(v_world_pos.xz * 0.055) * 0.65 + vn(v_world_pos.xz * 0.16 + vec2(4.2, -3.1)) * 0.35;
	float dry_mask = smoothstep(0.58, 0.82, patch_n) * grass_mask;
	vec3 turf_col = mix(deep_turf, olive_moss, clamp(macro_tex * 1.35 + (patch_n - 0.5) * 0.4, 0.0, 1.0));
	turf_col = mix(turf_col, dry_ochre, dry_mask * 0.56);

	// Subtle slow wind shimmer across open meadow turf
	float wave = sin(v_world_pos.x * 0.068 + v_world_pos.z * 0.052 - TIME * wind_speed) * 0.5 + 0.5;
	float wave_b = sin(v_world_pos.x * -0.041 + v_world_pos.z * 0.088 - TIME * (wind_speed * 0.78) + 1.9) * 0.5 + 0.5;
	float gust = smoothstep(0.32, 0.86, wave * 0.60 + wave_b * 0.40);
	turf_col *= mix(0.95, 1.10, gust);

	ALBEDO = mix(base_col, mix(base_col, turf_col, 0.52), grass_mask);
	ROUGHNESS = mix(0.92, 0.96, grass_mask);
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		// Smooth wrapped Burley lighting for long crisp hillside shadows (Ref 1 & 2)
		float wrap = clamp((ndl + 0.22) / 1.22, 0.0, 1.0);
		float att = smoothstep(0.08, 0.82, ATTENUATION);
		float lit_fac = smoothstep(0.0, 0.78, wrap) * att;
		vec3 lit = ALBEDO * lc * 1.06;
		vec3 sh = ALBEDO * shadow_tint * lc * 1.18;
		DIFFUSE_LIGHT += mix(sh, lit, lit_fac);
	} else {
		// Clamped warm point lights at night so lamps never blow out terrain
		float p_ndl = clamp((ndl + 0.15) / 1.15, 0.0, 1.0);
		DIFFUSE_LIGHT += ALBEDO * min(lc * ATTENUATION, vec3(0.42)) * p_ndl;
	}
}
"""

const ROAD_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D road_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_norm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_road_tex = false;
uniform bool has_road_norm = false;
uniform vec3 road_tint : source_color = vec3(0.52, 0.38, 0.25);
uniform vec3 moss_edge_col : source_color = vec3(0.24, 0.36, 0.14);
uniform vec3 shadow_tint : source_color = vec3(0.24, 0.33, 0.32);

varying vec3 v_world_pos;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.17);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_p = vec2(UV.x, UV.y * 1.15);
	vec3 tex_c = vec3(0.56, 0.41, 0.27);
	if (has_road_tex) {
		tex_c = texture(road_tex, uv_p).rgb;
	}
	// Rich brown-ochre road blending natural texture variation with damp tire/foot tracks (Ref 2)
	float n_macro = vn(v_world_pos.xz * 0.24);
	float n_grit = vn(v_world_pos.xz * 1.65);
	float rut_l = exp(-pow((UV.x - 0.34) / 0.10, 2.0));
	float rut_r = exp(-pow((UV.x - 0.66) / 0.10, 2.0));
	float damp_mid = clamp(rut_l + rut_r + exp(-pow((UV.x - 0.50) / 0.18, 2.0)) * 0.25, 0.0, 1.0);

	vec3 col = mix(tex_c * 0.92, road_tint * (0.86 + n_macro * 0.30), 0.44);
	col *= mix(1.0, 0.78, damp_mid * (0.55 + n_grit * 0.35));
	// Tiny lighter sandy pebbles scattered across track
	float peb = smoothstep(0.76, 0.92, n_grit);
	col = mix(col, vec3(0.60, 0.49, 0.36), peb * 0.35);

	// Fine granular mossy edge cutout so dirt road crumbles organically into grass & ferns
	float edge_d = min(UV.x, 1.0 - UV.x);
	float edge_n = (vn(v_world_pos.xz * 2.1) - 0.5) * 0.10 + (vn(v_world_pos.xz * 5.6) - 0.5) * 0.065 + (vn(v_world_pos.xz * 11.4) - 0.5) * 0.035;
	float edge_mask = edge_d + edge_n;
	float moss_blend = 1.0 - smoothstep(0.07, 0.22, edge_mask);
	col = mix(col, moss_edge_col * (0.86 + n_macro * 0.30), moss_blend * 0.86);

	ALPHA = smoothstep(0.045, 0.095, edge_mask);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.74, damp_mid * 0.55);
	METALLIC = 0.0;
	if (has_road_norm) {
		NORMAL_MAP = texture(road_norm, uv_p).rgb;
		NORMAL_MAP_DEPTH = 1.15;
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / 3.14159265;
	if (LIGHT_IS_DIRECTIONAL) {
		float wrap = clamp((ndl + 0.20) / 1.20, 0.0, 1.0);
		float att = smoothstep(0.08, 0.82, ATTENUATION);
		vec3 lit = ALBEDO * lc * 1.04;
		vec3 sh = ALBEDO * shadow_tint * lc * 1.15;
		DIFFUSE_LIGHT += mix(sh, lit, smoothstep(0.0, 0.78, wrap) * att);
	} else {
		DIFFUSE_LIGHT += ALBEDO * min(lc * ATTENUATION, vec3(0.42)) * clamp((ndl + 0.15) / 1.15, 0.0, 1.0);
	}
}
"""

const WATER_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform sampler2D water_norm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_water_norm = false;
uniform vec3 deep_col : source_color = vec3(0.07, 0.23, 0.27);
uniform vec3 shallow_col : source_color = vec3(0.32, 0.30, 0.20);
uniform vec3 sky_reflect_col : source_color = vec3(0.68, 0.78, 0.82);
uniform float flow_time = 0.0;
uniform float flow_speed = 0.12;
uniform float is_sawah = 0.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = v_world_pos.xz * 0.16 + vec2(flow_time * flow_speed * 0.28, flow_time * flow_speed);
	vec2 uv2 = v_world_pos.xz * 0.31 + vec2(-flow_time * flow_speed * 0.42, flow_time * flow_speed * 0.65);
	if (has_water_norm) {
		vec3 n1 = texture(water_norm, uv1).rgb;
		vec3 n2 = texture(water_norm, uv2).rgb;
		NORMAL_MAP = mix(n1, n2, 0.50);
		NORMAL_MAP_DEPTH = mix(0.42, 0.24, is_sawah);
	}

	// Shallow brown-clear bank edge -> deep teal-slate river center
	float edge_f = 1.0;
	if (is_sawah < 0.5) {
		float d_edge = min(UV.x, 1.0 - UV.x);
		edge_f = smoothstep(0.02, 0.34, d_edge);
	}
	vec3 water_base = mix(shallow_col, deep_col, edge_f);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.6);
	vec3 col = mix(water_base, sky_reflect_col, fresnel * 0.56);

	ALBEDO = col;
	ALPHA = mix(mix(0.62, 0.88, edge_f), 0.72, is_sawah);
	ROUGHNESS = 0.06;
	METALLIC = 0.18;
	SPECULAR = 0.85;
}

void light() {
	vec3 lc = LIGHT_COLOR / 3.14159265;
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ALBEDO * lc * (0.25 + ndl * 0.85) * ATTENUATION;
		// Crisp sunlit water sparkles like mountain lake in Ref 1 (Rinjani)
		vec3 h = normalize(LIGHT + VIEW);
		float spec = pow(max(dot(NORMAL, h), 0.0), 96.0) * 1.45;
		float broad = pow(max(dot(NORMAL, h), 0.0), 18.0) * 0.18;
		SPECULAR_LIGHT += LIGHT_COLOR * (spec + broad) * ATTENUATION;
	} else {
		DIFFUSE_LIGHT += ALBEDO * min(lc * ATTENUATION, vec3(0.42)) * ndl;
	}
}
"""


static func _get_tex(mats: Dictionary, key: String) -> Texture2D:
	if mats.has(key) and mats[key] is Texture2D:
		return mats[key]
	if mats.has("textures") and mats["textures"] is Dictionary:
		var td: Dictionary = mats["textures"]
		if td.has(key) and td[key] is Texture2D:
			return td[key]
	return null


static func _get_mat(mats: Dictionary, key: String, fallback_col: Color, rough: float = 0.85) -> StandardMaterial3D:
	if mats.has(key) and mats[key] is StandardMaterial3D:
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = fallback_col
	m.roughness = rough
	return m


static func _sample_catmull_rom(pts: Array, step_len: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = pts.size()
	if n < 2:
		return out
	for i in range(n - 1):
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, n - 1)]
		var dist: float = p1.distance_to(p2)
		var segs: int = maxi(2, int(ceil(dist / step_len)))
		for s in range(segs):
			var t: float = float(s) / float(segs)
			var t2: float = t * t
			var t3: float = t2 * t
			var pos: Vector2 = 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			out.append(pos)
	out.append(pts[n - 1])
	return out


static func _nearest_pad_blend(x: float, z: float) -> float:
	var best: float = 0.0
	for loc in TerrainData.LOCATIONS:
		var pr: float = float(loc.pad_r)
		if pr <= 0.5 or str(loc.id) == "lapangan" or str(loc.id) == "alas":
			continue
		var d: float = Vector2(x - float(loc.x), z - float(loc.z)).length()
		if d < pr:
			var t: float = 1.0 - smoothstep(pr * 0.35, pr, d)
			if t > best:
				best = t
	return best


static func _vertex_color(x: float, z: float, h: float, n: Vector3) -> Color:
	var macro: float = TerrainData.fbm(x * 0.032 + 1.4, z * 0.032 - 2.1, 3) * 0.5 + 0.5
	var micro: float = TerrainData.fbm(x * 0.095 - 4.2, z * 0.095 + 3.3, 2) * 0.5 + 0.5

	# Natural Indonesian upland moss/olive turf (Ref 1 Rinjani & Ref 2 Raung)
	var col_lush := Color(0.36, 0.44, 0.17).lerp(Color(0.19, 0.30, 0.12), macro)
	col_lush = col_lush.lerp(Color(0.49, 0.44, 0.19), smoothstep(0.56, 0.90, micro) * 0.42)
	var col: Color = col_lush

	# Olive-golden wet rice paddy region (sawah berundak)
	if TerrainData.is_in_sawah(x, z):
		var paddy_t: float = 0.72
		var sawah_col := Color(0.44, 0.49, 0.20).lerp(Color(0.31, 0.39, 0.16), micro)
		col = col.lerp(sawah_col, paddy_t)

	# Warm brown-ochre compacted soil under building pads
	var pad_t: float = _nearest_pad_blend(x, z)
	if pad_t > 0.01:
		col = col.lerp(Color(0.54, 0.40, 0.26), pad_t * 0.56)

	# Road edge warm brown-ochre blending beneath textured 3D road ribbons (skip inside soccer pitch!)
	var in_pitch: bool = x > -45.4 and x < -22.8 and z > 16.2 and z < 31.8
	var rd: float = TerrainData.road_distance(x, z)
	if rd < 4.5 and not in_pitch:
		var rt: float = 1.0 - smoothstep(1.8, 4.5, rd)
		col = col.lerp(Color(0.52, 0.38, 0.25), rt * 0.88)

	# Riverbank damp earth & dark wet river pebbles
	var rvd: float = TerrainData.river_distance(x, z)
	if rvd < 9.2 or h < TerrainData.WATER_LEVEL + 0.55:
		var bank_t: float = 1.0 - smoothstep(3.6, 9.2, rvd)
		var wet_t: float = 1.0 - smoothstep(TerrainData.WATER_LEVEL - 0.15, TerrainData.WATER_LEVEL + 0.65, h)
		var sand_col := Color(0.50, 0.40, 0.28)
		var pebble_col := Color(0.24, 0.26, 0.23)
		col = col.lerp(sand_col, clampf(bank_t * 0.82, 0.0, 1.0))
		col = col.lerp(pebble_col, clampf(wet_t * 0.86, 0.0, 1.0))

	# Steep volcanic rock/cliff slopes (gray-green basalt & moss)
	var slope: float = 1.0 - clampf(n.y, 0.0, 1.0)
	if slope > 0.16:
		var cliff_t: float = smoothstep(0.16, 0.42, slope)
		var rock_col := Color(0.32, 0.33, 0.30).lerp(Color(0.24, 0.27, 0.26), macro)
		col = col.lerp(rock_col, cliff_t * 0.88)

	# Distant mountain jungle & cool blue-sage hazy volcanic peaks
	var dist_r: float = Vector2(x, z).length()
	if dist_r > 88.0 or h > 13.0:
		var m_t: float = maxf(smoothstep(88.0, 148.0, dist_r), smoothstep(13.0, 32.0, h))
		var ridge_col := Color(0.24, 0.35, 0.28).lerp(Color(0.34, 0.41, 0.44), smoothstep(18.0, 38.0, h))
		col = col.lerp(ridge_col, m_t * 0.80)

	return col


static func _build_terrain_mesh(parent: Node3D, mats: Dictionary) -> MeshInstance3D:
	var n_v: int = GRID_RES + 1
	var step: float = TerrainData.MAP_SIZE / float(GRID_RES)
	var half: float = TerrainData.HALF_SIZE

	var heights := PackedFloat32Array()
	heights.resize(n_v * n_v)
	var normals: Array[Vector3] = []
	normals.resize(n_v * n_v)
	var colors: Array[Color] = []
	colors.resize(n_v * n_v)

	for gz in range(n_v):
		var z: float = -half + float(gz) * step
		for gx in range(n_v):
			var x: float = -half + float(gx) * step
			var idx: int = gz * n_v + gx
			var h: float = TerrainData.get_height(x, z)
			var nm: Vector3 = TerrainData.get_normal(x, z)
			heights[idx] = h
			normals[idx] = nm
			colors[idx] = _vertex_color(x, z, h, nm)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv_tile: float = 1.0 / 9.0
	for gz in range(GRID_RES):
		var z0: float = -half + float(gz) * step
		var z1: float = z0 + step
		for gx in range(GRID_RES):
			var x0: float = -half + float(gx) * step
			var x1: float = x0 + step
			var i00: int = gz * n_v + gx
			var i10: int = i00 + 1
			var i01: int = i00 + n_v
			var i11: int = i01 + 1

			# Godot 4 clockwise winding for front faces pointing +Y
			st.set_color(colors[i00])
			st.set_normal(normals[i00])
			st.set_uv(Vector2(x0 * uv_tile, z0 * uv_tile))
			st.add_vertex(Vector3(x0, heights[i00], z0))

			st.set_color(colors[i10])
			st.set_normal(normals[i10])
			st.set_uv(Vector2(x1 * uv_tile, z0 * uv_tile))
			st.add_vertex(Vector3(x1, heights[i10], z0))

			st.set_color(colors[i01])
			st.set_normal(normals[i01])
			st.set_uv(Vector2(x0 * uv_tile, z1 * uv_tile))
			st.add_vertex(Vector3(x0, heights[i01], z1))

			st.set_color(colors[i10])
			st.set_normal(normals[i10])
			st.set_uv(Vector2(x1 * uv_tile, z0 * uv_tile))
			st.add_vertex(Vector3(x1, heights[i10], z0))

			st.set_color(colors[i11])
			st.set_normal(normals[i11])
			st.set_uv(Vector2(x1 * uv_tile, z1 * uv_tile))
			st.add_vertex(Vector3(x1, heights[i11], z1))

			st.set_color(colors[i01])
			st.set_normal(normals[i01])
			st.set_uv(Vector2(x0 * uv_tile, z1 * uv_tile))
			st.add_vertex(Vector3(x0, heights[i01], z1))

	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "ValleyTerrain"
	mi.mesh = mesh

	var t_shader := Shader.new()
	t_shader.code = TERRAIN_SHADER_CODE
	var t_mat := ShaderMaterial.new()
	t_mat.shader = t_shader
	var grass_tex: Texture2D = _get_tex(mats, "grass")
	if grass_tex != null:
		t_mat.set_shader_parameter("grass_tex", grass_tex)
		t_mat.set_shader_parameter("has_grass_tex", true)
	mi.material_override = t_mat
	parent.add_child(mi)

	# Precision HeightMapShape3D collision matching the 320x320 valley
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	var col_shape := CollisionShape3D.new()
	var hshape := HeightMapShape3D.new()
	hshape.map_width = n_v
	hshape.map_depth = n_v
	hshape.map_data = heights
	col_shape.shape = hshape
	col_shape.scale = Vector3(step, 1.0, step)
	body.add_child(col_shape)
	parent.add_child(body)

	return mi


static func _build_roads(parent: Node3D, mats: Dictionary) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv_v_scale: float = 0.20

	for poly in TerrainData.ROAD_POLYLINES:
		var pts: PackedVector2Array = _sample_catmull_rom(poly, ROAD_SAMPLE_STEP)
		if pts.size() < 2:
			continue
		var dist_acc: float = 0.0
		var rings: Array[Array] = []
		var valid: Array[bool] = []
		var uvs_v: PackedFloat32Array = PackedFloat32Array()

		for idx in range(pts.size()):
			var p: Vector2 = pts[idx]
			# Skirt cleanly east around Lapangan Bola east goal line (x=-23.25)
			if p.x < -19.8 and p.y > 15.6 and p.y < 27.6:
				var shift_t: float = smoothstep(15.6, 18.2, p.y) * (1.0 - smoothstep(24.6, 27.6, p.y))
				p.x = lerpf(p.x, -19.8, shift_t)
			if idx > 0:
				dist_acc += p.distance_to(pts[idx - 1])
			var p_prev: Vector2 = pts[maxi(idx - 1, 0)]
			var p_next: Vector2 = pts[mini(idx + 1, pts.size() - 1)]
			var dir: Vector2 = (p_next - p_prev)
			if dir.length_squared() < 0.0001:
				dir = Vector2(1.0, 0.0)
			else:
				dir = dir.normalized()
			var right := Vector2(-dir.y, dir.x)

			var rvd: float = TerrainData.river_distance(p.x, p.y)
			valid.append(rvd > 3.25)

			# 5-point beveled cross-section: left skirt, left shoulder bevel, crown (+0.23), right shoulder, right skirt
			var offsets: Array[float] = [-ROAD_SKIRT_W, -ROAD_HALF_W, 0.0, ROAD_HALF_W, ROAD_SKIRT_W]
			var lifts: Array[float] = [-0.35, 0.16, 0.23, 0.16, -0.35]
			var row_pts: Array = []
			for k in range(5):
				var wx: float = p.x + right.x * offsets[k]
				var wz: float = p.y + right.y * offsets[k]
				var wy: float = TerrainData.get_height(wx, wz) + lifts[k]
				row_pts.append(Vector3(wx, wy, wz))
			rings.append(row_pts)
			uvs_v.append(dist_acc * uv_v_scale)

		var u_coords: Array[float] = [0.0, 0.14, 0.50, 0.86, 1.0]
		for i in range(rings.size() - 1):
			if not valid[i] or not valid[i + 1]:
				continue
			var r0: Array = rings[i]
			var r1: Array = rings[i + 1]
			var v0: float = uvs_v[i]
			var v1: float = uvs_v[i + 1]
			for s in range(4):
				var a: Vector3 = r0[s]
				var b: Vector3 = r0[s + 1]
				var c: Vector3 = r1[s]
				var d: Vector3 = r1[s + 1]
				var ua: float = u_coords[s]
				var ub: float = u_coords[s + 1]
				var n_raw: Vector3 = TerrainData.get_normal((a.x + d.x) * 0.5, (a.z + d.z) * 0.5)
				var n_avg: Vector3 = n_raw.lerp(Vector3.UP, 0.22).normalized()

				# Godot 4 front-face winding is CW looking down (+Y normal): (a, c, b) and (b, c, d)
				st.set_normal(n_avg)
				st.set_uv(Vector2(ua, v0))
				st.add_vertex(a)
				st.set_normal(n_avg)
				st.set_uv(Vector2(ua, v1))
				st.add_vertex(c)
				st.set_normal(n_avg)
				st.set_uv(Vector2(ub, v0))
				st.add_vertex(b)

				st.set_normal(n_avg)
				st.set_uv(Vector2(ub, v0))
				st.add_vertex(b)
				st.set_normal(n_avg)
				st.set_uv(Vector2(ua, v1))
				st.add_vertex(c)
				st.set_normal(n_avg)
				st.set_uv(Vector2(ub, v1))
				st.add_vertex(d)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "VillageDirtRoads"
	mi.mesh = mesh

	var r_shader := Shader.new()
	r_shader.code = ROAD_SHADER_CODE
	var road_mat := ShaderMaterial.new()
	road_mat.shader = r_shader
	var r_tex: Texture2D = _get_tex(mats, "dirt_road")
	if r_tex != null:
		road_mat.set_shader_parameter("road_tex", r_tex)
		road_mat.set_shader_parameter("has_road_tex", true)
	var r_norm: Texture2D = _get_tex(mats, "dirt_road_normal")
	if r_norm != null:
		road_mat.set_shader_parameter("road_norm", r_norm)
		road_mat.set_shader_parameter("has_road_norm", true)
	mi.material_override = road_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _build_river(parent: Node3D, mats: Dictionary) -> Dictionary:
	var pts: PackedVector2Array = _sample_catmull_rom(TerrainData.RIVER_PTS, RIVER_SAMPLE_STEP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist_acc: float = 0.0
	var lefts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var vs: PackedFloat32Array = PackedFloat32Array()

	for i in range(pts.size()):
		var p: Vector2 = pts[i]
		if i > 0:
			dist_acc += p.distance_to(pts[i - 1])
		var prev_p: Vector2 = pts[maxi(i - 1, 0)]
		var next_p: Vector2 = pts[mini(i + 1, pts.size() - 1)]
		var dir: Vector2 = (next_p - prev_p).normalized()
		var right := Vector2(-dir.y, dir.x)
		var w: float = RIVER_HALF_W + sin(dist_acc * 0.09) * 0.65
		lefts.append(Vector3(p.x - right.x * w, TerrainData.WATER_LEVEL, p.y - right.y * w))
		rights.append(Vector3(p.x + right.x * w, TerrainData.WATER_LEVEL, p.y + right.y * w))
		vs.append(dist_acc * 0.14)

	for i in range(pts.size() - 1):
		var a: Vector3 = lefts[i]
		var b: Vector3 = rights[i]
		var c: Vector3 = lefts[i + 1]
		var d: Vector3 = rights[i + 1]
		var v0: float = vs[i]
		var v1: float = vs[i + 1]

		# Godot 4 CW front-face winding pointing +Y
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(a)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(c)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(b)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(b)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(c)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(d)

	st.generate_tangents()
	var w_shader := Shader.new()
	w_shader.code = WATER_SHADER_CODE
	var water_mat := ShaderMaterial.new()
	water_mat.shader = w_shader
	water_mat.set_shader_parameter("is_sawah", 0.0)
	water_mat.set_shader_parameter("flow_speed", 0.14)
	var wn: Texture2D = _get_tex(mats, "water_normal")
	if wn != null:
		water_mat.set_shader_parameter("water_norm", wn)
		water_mat.set_shader_parameter("has_water_norm", true)

	var mi := MeshInstance3D.new()
	mi.name = "VillageRiver"
	mi.mesh = st.commit()
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return {"mesh": mi, "mat": water_mat}


static func _build_bridges(parent: Node3D, mats: Dictionary) -> Array[Node3D]:
	var wood_mat: StandardMaterial3D = _get_mat(mats, "wood_plank", Color(0.50, 0.32, 0.18), 0.76)
	var bamboo_mat: StandardMaterial3D = _get_mat(mats, "bamboo", Color(0.70, 0.63, 0.34), 0.58)
	var nodes: Array[Node3D] = []

	for bi in range(TerrainData.BRIDGES.size()):
		var br: Dictionary = TerrainData.BRIDGES[bi]
		var bx: float = float(br.x)
		var bz: float = float(br.z)
		var brot: float = float(br.rot)
		var blen: float = float(br.len)
		var bw: float = float(br.w)

		var root := Node3D.new()
		root.name = "Bridge_%d" % bi
		root.position = Vector3(bx, 0.0, bz)
		root.rotation.y = brot
		parent.add_child(root)
		nodes.append(root)

		var deck_fn := func(lz: float) -> float:
			var t: float = clampf(lz / (blen * 0.5), -1.0, 1.0)
			return 0.85 + cos(t * PI * 0.5) * 0.72

		# Arched deck planks matching TerrainData.bridge_deck_height
		var plank_count: int = 18
		var plank_depth: float = (blen / float(plank_count)) * 0.90
		var plank_mesh := BoxMesh.new()
		plank_mesh.size = Vector3(bw, 0.12, plank_depth)
		for pi in range(plank_count):
			var u: float = (float(pi) + 0.5) / float(plank_count)
			var lz: float = lerpf(-blen * 0.5, blen * 0.5, u)
			var y: float = deck_fn.call(lz)
			var y_prev: float = deck_fn.call(lz - 0.25)
			var y_next: float = deck_fn.call(lz + 0.25)
			var slope_ang: float = atan2(y_next - y_prev, 0.5)

			var pmi := MeshInstance3D.new()
			pmi.mesh = plank_mesh
			pmi.material_override = wood_mat
			pmi.position = Vector3(0.0, y - 0.05, lz)
			pmi.rotation.x = -slope_ang
			root.add_child(pmi)

		# Longitudinal arched beams beneath planks
		var seg_count: int = 10
		var seg_len: float = blen / float(seg_count)
		for side in [-1.0, 1.0]:
			var sx: float = side * (bw * 0.40)
			for si in range(seg_count):
				var z0: float = lerpf(-blen * 0.5, blen * 0.5, float(si) / float(seg_count))
				var z1: float = z0 + seg_len
				var y0: float = deck_fn.call(z0) - 0.20
				var y1: float = deck_fn.call(z1) - 0.20
				var bm := BoxMesh.new()
				var dlen: float = Vector2(seg_len, y1 - y0).length()
				bm.size = Vector3(0.22, 0.24, dlen + 0.06)
				var bmi := MeshInstance3D.new()
				bmi.mesh = bm
				bmi.material_override = wood_mat
				bmi.position = Vector3(sx, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
				bmi.rotation.x = -atan2(y1 - y0, seg_len)
				root.add_child(bmi)

		# Support pilings plunging solidly into the riverbed + handrail posts + curved rails
		var post_t_list: Array[float] = [-0.96, -0.58, -0.20, 0.20, 0.58, 0.96]
		var top_rail_pts: Array = [[], []]
		var mid_rail_pts: Array = [[], []]

		for side_i in range(2):
			var side: float = -1.0 if side_i == 0 else 1.0
			var sx: float = side * (bw * 0.48)
			for ti in range(post_t_list.size()):
				var lz: float = post_t_list[ti] * (blen * 0.5)
				var deck_y: float = deck_fn.call(lz)
				# Compute world position of piling base so it always anchors below riverbed
				var wx: float = bx + sx * cos(brot) + lz * sin(brot)
				var wz: float = bz - sx * sin(brot) + lz * cos(brot)
				var ground_y: float = TerrainData.get_height(wx, wz) - 1.1
				var top_y: float = deck_y + 0.98
				var total_h: float = maxf(top_y - ground_y, 2.2)

				var post_mesh := CylinderMesh.new()
				post_mesh.top_radius = 0.085
				post_mesh.bottom_radius = 0.105
				post_mesh.height = total_h
				post_mesh.radial_segments = 8
				var post := MeshInstance3D.new()
				post.mesh = post_mesh
				post.material_override = bamboo_mat
				post.position = Vector3(sx, ground_y + total_h * 0.5, lz)
				root.add_child(post)

				top_rail_pts[side_i].append(Vector3(sx, deck_y + 0.90, lz))
				mid_rail_pts[side_i].append(Vector3(sx, deck_y + 0.48, lz))

			# Connect handrail poles between posts
			for rail_set in [top_rail_pts[side_i], mid_rail_pts[side_i]]:
				for ri in range(rail_set.size() - 1):
					var p0: Vector3 = rail_set[ri]
					var p1: Vector3 = rail_set[ri + 1]
					var diff: Vector3 = p1 - p0
					var rlen: float = diff.length()
					var pole := CylinderMesh.new()
					pole.top_radius = 0.055
					pole.bottom_radius = 0.055
					pole.height = rlen + 0.08
					pole.radial_segments = 6
					var rmi := MeshInstance3D.new()
					rmi.mesh = pole
					rmi.material_override = bamboo_mat
					rmi.position = (p0 + p1) * 0.5
					rmi.basis = Basis.looking_at(diff.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
					root.add_child(rmi)

		# Smooth approach ramps & threshold aprons connecting bridge ends flush to raised dirt road (+0.21m)
		for end_sign in [-1.0, 1.0]:
			var is_b1_west: bool = (bi == 1 and end_sign < 0.0)
			var ramp_ext: float = 1.55 if is_b1_west else 2.45
			var lip_depth: float = 0.42 if is_b1_west else 0.85
			var lip_off: float = 0.10 if is_b1_west else 0.22
			var lz_end: float = end_sign * (blen * 0.5)
			var y_end: float = deck_fn.call(lz_end)
			var lz_out: float = end_sign * (blen * 0.5 + ramp_ext)
			var wx_out: float = bx + lz_out * sin(brot)
			var wz_out: float = bz + lz_out * cos(brot)
			var y_out: float = TerrainData.get_height(wx_out, wz_out) + 0.21
			var ramp_dx: float = absf(lz_out - lz_end)
			var ramp_dy: float = y_out - y_end
			var ramp_len: float = Vector2(ramp_dx, ramp_dy).length()
			var ramp_mesh := BoxMesh.new()
			ramp_mesh.size = Vector3(bw + 0.26, 0.28, ramp_len + 0.28)
			var ramp := MeshInstance3D.new()
			ramp.mesh = ramp_mesh
			ramp.material_override = wood_mat
			ramp.position = Vector3(0.0, (y_end + y_out) * 0.5 - 0.13, (lz_end + lz_out) * 0.5)
			var dir_z: float = signf(lz_out - lz_end)
			ramp.rotation.x = -atan2(ramp_dy, ramp_dx) * dir_z
			root.add_child(ramp)

			# Solid timber threshold lip hugging the dirt road surface seamlessly
			var lip_mesh := BoxMesh.new()
			lip_mesh.size = Vector3(bw + 0.34, 0.16, lip_depth)
			var lip := MeshInstance3D.new()
			lip.mesh = lip_mesh
			lip.material_override = wood_mat
			lip.position = Vector3(0.0, y_out - 0.08, lz_out + end_sign * lip_off)
			root.add_child(lip)

			# Stone/timber abutment footing anchored cleanly into the riverbank underneath the ramp
			var abut_mesh := BoxMesh.new()
			abut_mesh.size = Vector3(bw + 0.48, 1.35, 1.15)
			var abut := MeshInstance3D.new()
			abut.mesh = abut_mesh
			abut.material_override = _get_mat(mats, "stone_foundation", Color(0.45, 0.43, 0.38), 0.88)
			abut.position = Vector3(0.0, y_end - 0.72, lz_end + end_sign * 0.35)
			root.add_child(abut)

	return nodes


static func _build_soccer_pitch(parent: Node3D, mats: Dictionary) -> MeshInstance3D:
	var pad_y: float = TerrainData.get_pad_height("lapangan")
	var loc_x: float = -34.0
	var loc_z: float = 24.0
	for loc in TerrainData.LOCATIONS:
		if str(loc.id) == "lapangan":
			loc_x = float(loc.x)
			loc_z = float(loc.z)
			break

	var plane := PlaneMesh.new()
	plane.size = Vector2(21.5, 14.5)
	var mi := MeshInstance3D.new()
	mi.name = "SoccerPitch"
	mi.mesh = plane
	mi.position = Vector3(loc_x, pad_y + 0.085, loc_z)
	mi.material_override = _get_mat(mats, "pitch_soccer", Color(0.24, 0.54, 0.20), 0.88)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _build_sawah_water(parent: Node3D, mats: Dictionary) -> Material:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bund_st := SurfaceTool.new()
	bund_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cell_w: float = 6.2
	var cell_d: float = 5.8
	var x_start: float = 20.0
	var z_start: float = 36.0
	var nx: int = 7
	var nz: int = 7
	var has_pool: bool = false

	for gz in range(nz):
		for gx in range(nx):
			var cx: float = x_start + (float(gx) + 0.5) * cell_w
			var cz: float = z_start + (float(gz) + 0.5) * cell_d
			if not TerrainData.is_in_sawah(cx, cz):
				continue
			var c_h: float = TerrainData.get_height(cx, cz)
			var h_l: float = TerrainData.get_height(cx - cell_w * 0.35, cz)
			var h_r: float = TerrainData.get_height(cx + cell_w * 0.35, cz)
			var h_d: float = TerrainData.get_height(cx, cz - cell_d * 0.35)
			var h_u: float = TerrainData.get_height(cx, cz + cell_d * 0.35)
			var max_spread: float = maxf(maxf(absf(h_l - h_r), absf(h_d - h_u)), absf(c_h - (h_l + h_r + h_d + h_u) * 0.25))
			if max_spread > 1.35:
				continue
			var wy: float = c_h + 0.08
			var hw: float = cell_w * 0.44
			var hd: float = cell_d * 0.44
			var a := Vector3(cx - hw, wy, cz - hd)
			var b := Vector3(cx + hw, wy, cz - hd)
			var c := Vector3(cx - hw, wy, cz + hd)
			var d := Vector3(cx + hw, wy, cz + hd)
			var u0: float = float(gx) * 0.65
			var v0: float = float(gz) * 0.65

			# CW front-face winding pointing +Y
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(a)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0, v0 + 0.65))
			st.add_vertex(c)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0 + 0.65, v0))
			st.add_vertex(b)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0 + 0.65, v0))
			st.add_vertex(b)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0, v0 + 0.65))
			st.add_vertex(c)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0 + 0.65, v0 + 0.65))
			st.add_vertex(d)
			has_pool = true

			var rim_h: float = 0.24
			var rim_w: float = 0.28
			var sides: Array = [
				[Vector3(cx - hw, wy - 0.12, cz - hd), Vector3(cx + hw, wy - 0.12, cz - hd), Vector3(0.0, 0.0, rim_w)],
				[Vector3(cx - hw, wy - 0.12, cz + hd), Vector3(cx + hw, wy - 0.12, cz + hd), Vector3(0.0, 0.0, -rim_w)],
				[Vector3(cx - hw, wy - 0.12, cz - hd), Vector3(cx - hw, wy - 0.12, cz + hd), Vector3(rim_w, 0.0, 0.0)]
			]
			for sdef in sides:
				var p0: Vector3 = sdef[0]
				var p1: Vector3 = sdef[1]
				var off: Vector3 = sdef[2]
				var t0: Vector3 = p0 + Vector3(0.0, rim_h, 0.0)
				var t1: Vector3 = p1 + Vector3(0.0, rim_h, 0.0)
				var t2: Vector3 = t0 + off
				var t3: Vector3 = t1 + off
				bund_st.set_normal(Vector3.UP)
				bund_st.add_vertex(t0)
				bund_st.set_normal(Vector3.UP)
				bund_st.add_vertex(t2)
				bund_st.set_normal(Vector3.UP)
				bund_st.add_vertex(t1)
				bund_st.set_normal(Vector3.UP)
				bund_st.add_vertex(t1)
				bund_st.set_normal(Vector3.UP)
				bund_st.add_vertex(t2)
				bund_st.set_normal(Vector3.UP)
				bund_st.add_vertex(t3)

	var sw_shader := Shader.new()
	sw_shader.code = WATER_SHADER_CODE
	var sw_mat := ShaderMaterial.new()
	sw_mat.shader = sw_shader
	sw_mat.set_shader_parameter("is_sawah", 1.0)
	sw_mat.set_shader_parameter("flow_speed", 0.04)
	sw_mat.set_shader_parameter("deep_col", Color(0.14, 0.28, 0.24))
	sw_mat.set_shader_parameter("shallow_col", Color(0.24, 0.28, 0.18))
	var wn: Texture2D = _get_tex(mats, "water_normal")
	if wn != null:
		sw_mat.set_shader_parameter("water_norm", wn)
		sw_mat.set_shader_parameter("has_water_norm", true)

	if has_pool:
		st.generate_tangents()
		var sw_mi := MeshInstance3D.new()
		sw_mi.name = "SawahWater"
		sw_mi.mesh = st.commit()
		sw_mi.material_override = sw_mat
		sw_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(sw_mi)

		var bund_mi := MeshInstance3D.new()
		bund_mi.name = "SawahBunds"
		bund_mi.mesh = bund_st.commit()
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.26, 0.30, 0.15)
		bmat.roughness = 0.95
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bund_mi.material_override = bmat
		bund_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(bund_mi)

	return sw_mat


static func _build_mountain_mist(parent: Node3D) -> Node3D:
	var mist_root := Node3D.new()
	mist_root.name = "MountainMistRings"
	parent.add_child(mist_root)

	var ring_defs: Array[Dictionary] = [
		{"r_in": 108.0, "r_out": 158.0, "y": 14.5, "alpha": 0.14, "col": Color(0.84, 0.90, 0.94)},
		{"r_in": 124.0, "r_out": 168.0, "y": 23.0, "alpha": 0.18, "col": Color(0.88, 0.92, 0.96)},
		{"r_in": 136.0, "r_out": 182.0, "y": 33.0, "alpha": 0.12, "col": Color(0.92, 0.95, 0.98)}
	]
	var segs: int = 48

	for ri in range(ring_defs.size()):
		var rd: Dictionary = ring_defs[ri]
		var r_in: float = float(rd.r_in)
		var r_out: float = float(rd.r_out)
		var ry: float = float(rd.y)
		var col: Color = rd.col
		var max_a: float = float(rd.alpha)

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var a0: float = float(i) / float(segs) * TAU
			var a1: float = float(i + 1) / float(segs) * TAU
			var w0: float = sin(a0 * 3.0 + float(ri)) * 2.4
			var w1: float = sin(a1 * 3.0 + float(ri)) * 2.4

			var p0 := Vector3(cos(a0) * r_in, ry + w0, sin(a0) * r_in)
			var p1 := Vector3(cos(a1) * r_in, ry + w1, sin(a1) * r_in)
			var p2 := Vector3(cos(a0) * r_out, ry + w0 + 4.5, sin(a0) * r_out)
			var p3 := Vector3(cos(a1) * r_out, ry + w1 + 4.5, sin(a1) * r_out)

			var c_in := Color(col.r, col.g, col.b, 0.0)
			var c_out := Color(col.r, col.g, col.b, max_a)

			st.set_color(c_in)
			st.add_vertex(p0)
			st.set_color(c_in)
			st.add_vertex(p1)
			st.set_color(c_out)
			st.add_vertex(p2)

			st.set_color(c_in)
			st.add_vertex(p1)
			st.set_color(c_out)
			st.add_vertex(p3)
			st.set_color(c_out)
			st.add_vertex(p2)

		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

		var mi := MeshInstance3D.new()
		mi.name = "MistRing_%d" % ri
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_root.add_child(mi)

	return mist_root


static func _build_courtyard_aprons(parent: Node3D, mats: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CourtyardAprons"
	parent.add_child(root)

	var apron_defs: Array[Dictionary] = [
		{"id": "rumah", "cx": -22.0, "cz": -14.0, "rx": 11.4, "rz": 8.6},
		{"id": "kebun", "cx": -8.0, "cz": -15.5, "rx": 8.4, "rz": 7.4},
		{"id": "warung", "cx": 8.0, "cz": 10.0, "rx": 8.2, "rz": 7.2},
		{"id": "ps", "cx": 28.0, "cz": 11.0, "rx": 7.8, "rz": 6.8}
	]

	var mat: StandardMaterial3D = _get_mat(mats, "dirt_road", Color(0.52, 0.38, 0.25), 0.90).duplicate()
	mat.albedo_color = Color(0.76, 0.68, 0.56)
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var segs: int = 28
	var uv_s: float = 0.14

	for ad in apron_defs:
		var cx: float = float(ad.cx)
		var cz: float = float(ad.cz)
		var rx: float = float(ad.rx)
		var rz: float = float(ad.rz)
		var pad_y: float = TerrainData.get_pad_height(str(ad.id))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

		var center_v := Vector3(cx, pad_y + 0.10, cz)
		var inner_ring: Array[Vector3] = []
		var skirt_ring: Array[Vector3] = []
		for i in range(segs):
			var ang: float = float(i) / float(segs) * TAU
			var wobble: float = 1.0 + sin(ang * 3.0 + cx * 0.3) * 0.06 + cos(ang * 5.0 - cz * 0.2) * 0.035
			var ix: float = cx + cos(ang) * rx * 0.84 * wobble
			var iz: float = cz + sin(ang) * rz * 0.84 * wobble
			var iy: float = maxf(pad_y + 0.095, TerrainData.get_height(ix, iz) + 0.095)
			inner_ring.append(Vector3(ix, iy, iz))

			var sx: float = cx + cos(ang) * rx * 1.04 * wobble
			var sz: float = cz + sin(ang) * rz * 1.04 * wobble
			var sy: float = TerrainData.get_height(sx, sz) - 0.24
			skirt_ring.append(Vector3(sx, sy, sz))

		for i in range(segs):
			var ni: int = (i + 1) % segs
			var p0: Vector3 = inner_ring[i]
			var p1: Vector3 = inner_ring[ni]
			var s0: Vector3 = skirt_ring[i]
			var s1: Vector3 = skirt_ring[ni]

			# Top fan (Godot CW winding pointing +Y)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(center_v.x * uv_s, center_v.z * uv_s))
			st.add_vertex(center_v)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p0.x * uv_s, p0.z * uv_s))
			st.add_vertex(p0)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p1.x * uv_s, p1.z * uv_s))
			st.add_vertex(p1)

			# Beveled outer skirt tucked neatly beneath surrounding grass
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p0.x * uv_s, p0.z * uv_s))
			st.add_vertex(p0)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s0.x * uv_s, s0.z * uv_s))
			st.add_vertex(s0)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p1.x * uv_s, p1.z * uv_s))
			st.add_vertex(p1)

			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p1.x * uv_s, p1.z * uv_s))
			st.add_vertex(p1)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s0.x * uv_s, s0.z * uv_s))
			st.add_vertex(s0)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s1.x * uv_s, s1.z * uv_s))
			st.add_vertex(s1)

		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.name = "Apron_" + str(ad.id)
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

	return root


static func _build_backyard_sawah(parent: Node3D, sawah_water_mat: Material, mats: Dictionary) -> Node3D:
	# 3 terraced reflective rice paddy plots directly behind rumah & kebun (visible from hero camera!)
	var root := Node3D.new()
	root.name = "BackyardSawahPlots"
	parent.add_child(root)

	var plot_defs: Array[Dictionary] = [
		{"cx": -26.0, "cz": -30.5, "w": 8.2, "d": 6.4},
		{"cx": -16.2, "cz": -31.2, "w": 8.6, "d": 6.6},
		{"cx": -6.2, "cz": -30.2, "w": 8.2, "d": 6.4}
	]

	var bund_mat := StandardMaterial3D.new()
	bund_mat.albedo_color = Color(0.32, 0.44, 0.20)
	bund_mat.roughness = 0.94
	var grass_src: StandardMaterial3D = _get_mat(mats, "grass", Color(0.32, 0.48, 0.20), 0.92)
	if grass_src.normal_enabled and grass_src.normal_texture != null:
		bund_mat.normal_enabled = true
		bund_mat.normal_texture = grass_src.normal_texture
		bund_mat.normal_scale = 0.75

	var mud_mat := StandardMaterial3D.new()
	mud_mat.albedo_color = Color(0.24, 0.22, 0.16)
	mud_mat.roughness = 0.96

	var water_st := SurfaceTool.new()
	water_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for pi in range(plot_defs.size()):
		var pd: Dictionary = plot_defs[pi]
		var cx: float = float(pd.cx)
		var cz: float = float(pd.cz)
		var hw: float = float(pd.w) * 0.5
		var hd: float = float(pd.d) * 0.5

		# Sample corners so water sits flat & retaining bund walls sink solidly into the north slope
		var h0: float = TerrainData.get_height(cx - hw, cz - hd)
		var h1: float = TerrainData.get_height(cx + hw, cz - hd)
		var h2: float = TerrainData.get_height(cx - hw, cz + hd)
		var h3: float = TerrainData.get_height(cx + hw, cz + hd)
		var hc: float = TerrainData.get_height(cx, cz)
		var wy: float = maxf(hc, (h0 + h1 + h2 + h3) * 0.25) + 0.16
		var min_h: float = minf(minf(h0, h1), minf(h2, h3))
		var bund_top: float = wy + 0.22
		var bund_bot: float = min_h - 1.35
		var bund_h: float = maxf(bund_top - bund_bot, 0.9)
		var bund_cy: float = bund_bot + bund_h * 0.5
		var bw: float = 0.42

		# Water quad (CW outward pointing +Y)
		var a := Vector3(cx - hw, wy, cz - hd)
		var b := Vector3(cx + hw, wy, cz - hd)
		var c := Vector3(cx - hw, wy, cz + hd)
		var d := Vector3(cx + hw, wy, cz + hd)
		var u0: float = float(pi) * 0.5
		water_st.set_normal(Vector3.UP)
		water_st.set_uv(Vector2(u0, 0.0))
		water_st.add_vertex(a)
		water_st.set_normal(Vector3.UP)
		water_st.set_uv(Vector2(u0, 1.0))
		water_st.add_vertex(c)
		water_st.set_normal(Vector3.UP)
		water_st.set_uv(Vector2(u0 + 1.0, 0.0))
		water_st.add_vertex(b)
		water_st.set_normal(Vector3.UP)
		water_st.set_uv(Vector2(u0 + 1.0, 0.0))
		water_st.add_vertex(b)
		water_st.set_normal(Vector3.UP)
		water_st.set_uv(Vector2(u0, 1.0))
		water_st.add_vertex(c)
		water_st.set_normal(Vector3.UP)
		water_st.set_uv(Vector2(u0 + 1.0, 1.0))
		water_st.add_vertex(d)

		# Submerged muddy bed so reflective water looks rich and deep
		var bed_mesh := BoxMesh.new()
		bed_mesh.size = Vector3(float(pd.w), 0.16, float(pd.d))
		var bed := MeshInstance3D.new()
		bed.mesh = bed_mesh
		bed.material_override = mud_mat
		bed.position = Vector3(cx, wy - 0.18, cz)
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bed)

		# 4 tidy grass/earth pematang retaining bund walls
		var bund_specs: Array = [
			[Vector3(cx, bund_cy, cz - hd - bw * 0.3), Vector3(float(pd.w) + bw * 1.4, bund_h, bw)],
			[Vector3(cx, bund_cy, cz + hd + bw * 0.3), Vector3(float(pd.w) + bw * 1.4, bund_h, bw)],
			[Vector3(cx - hw - bw * 0.3, bund_cy, cz), Vector3(bw, bund_h, float(pd.d) + bw * 0.8)],
			[Vector3(cx + hw + bw * 0.3, bund_cy, cz), Vector3(bw, bund_h, float(pd.d) + bw * 0.8)]
		]
		for bs in bund_specs:
			var bm := BoxMesh.new()
			bm.size = bs[1]
			var bmi := MeshInstance3D.new()
			bmi.mesh = bm
			bmi.material_override = bund_mat
			bmi.position = bs[0]
			root.add_child(bmi)

	water_st.generate_tangents()
	var wmi := MeshInstance3D.new()
	wmi.name = "BackyardSawahWater"
	wmi.mesh = water_st.commit()
	wmi.material_override = sawah_water_mat
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wmi)

	return root


static func _build_riverbank_stones(parent: Node3D, mats: Dictionary) -> MultiMeshInstance3D:
	var stone_mat: StandardMaterial3D = _get_mat(mats, "stone_foundation", Color(0.46, 0.45, 0.41), 0.82).duplicate()
	stone_mat.uv1_triplanar = true
	stone_mat.roughness = 0.72
	stone_mat.albedo_color = Color(0.92, 0.91, 0.86)
	stone_mat.vertex_color_use_as_albedo = true

	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 0.62
	sph.radial_segments = 10
	sph.rings = 6

	var rng := RandomNumberGenerator.new()
	rng.seed = 202606

	var xforms: Array[Transform3D] = []
	var tints: Array[Color] = []

	# Smooth stepping pebbles leading from north bank down to Mandi Sungai (-18.5, 9.5)
	var step_pts: Array[Vector2] = [
		Vector2(-18.6, 5.2), Vector2(-18.1, 5.9), Vector2(-18.8, 6.6),
		Vector2(-18.3, 7.3), Vector2(-18.7, 8.0), Vector2(-18.2, 8.7)
	]
	for sp in step_pts:
		var sy: float = TerrainData.get_height(sp.x, sp.y)
		var sx: float = rng.randf_range(0.55, 0.82)
		var sz: float = rng.randf_range(0.48, 0.72)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, 0.28, sz))
		xforms.append(Transform3D(basis, Vector3(sp.x, sy - 0.01, sp.y)))
		tints.append(Color(0.84, 0.80, 0.72).lerp(Color(0.68, 0.68, 0.64), rng.randf()))

	# Sculpted rounded river boulders & shore pebbles around Mandi Sungai and bridge abutments
	var anchors: Array[Vector2] = [
		Vector2(-20.4, 7.2), Vector2(-16.2, 6.8), Vector2(-15.0, 9.8),
		Vector2(-21.6, 13.8), Vector2(-15.2, 14.0), Vector2(-27.8, 7.2),
		Vector2(-27.2, 13.6), Vector2(-7.8, 20.6), Vector2(-13.8, 20.2),
		Vector2(-13.6, 27.6), Vector2(-7.6, 27.4)
	]
	for anc in anchors:
		var cluster_n: int = rng.randi_range(2, 3)
		for ci in range(cluster_n):
			var px: float = anc.x + rng.randf_range(-1.3, 1.3)
			var pz: float = anc.y + rng.randf_range(-1.2, 1.2)
			if TerrainData.on_bridge(px, pz):
				continue
			var py: float = TerrainData.get_height(px, pz)
			var s_main: float = rng.randf_range(0.55, 1.25) if ci == 0 else rng.randf_range(0.32, 0.68)
			var sy_sc: float = s_main * rng.randf_range(0.42, 0.66)
			var rot := Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.0, TAU), rng.randf_range(-0.14, 0.14))
			var basis := Basis.from_euler(rot).scaled(Vector3(s_main * rng.randf_range(0.85, 1.25), sy_sc, s_main * rng.randf_range(0.82, 1.18)))
			var y_pos: float = maxf(py, TerrainData.WATER_LEVEL - 0.18) - sy_sc * 0.18
			xforms.append(Transform3D(basis, Vector3(px, y_pos, pz)))
			var mossy: bool = py < TerrainData.WATER_LEVEL + 0.35
			var col := Color(0.54, 0.58, 0.52) if mossy else Color(0.68, 0.66, 0.60)
			tints.append(col.lerp(Color(0.44, 0.48, 0.48), rng.randf_range(0.0, 0.45)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sph
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, tints[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "RiverbankStones"
	mmi.multimesh = mm
	mmi.material_override = stone_mat
	parent.add_child(mmi)
	return mmi


## Public entry point called by main.gd.
static func build(parent: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "TerrainRoot"
	parent.add_child(root)

	var terrain_mesh: MeshInstance3D = _build_terrain_mesh(root, mats)
	_build_roads(root, mats)
	_build_courtyard_aprons(root, mats)
	var river: Dictionary = _build_river(root, mats)
	var bridge_nodes: Array[Node3D] = _build_bridges(root, mats)
	_build_riverbank_stones(root, mats)
	_build_soccer_pitch(root, mats)
	var sawah_water_mat: Material = _build_sawah_water(root, mats)
	_build_backyard_sawah(root, sawah_water_mat, mats)
	var mist_root: Node3D = _build_mountain_mist(root)

	return {
		"terrain_mesh": terrain_mesh,
		"water_mesh": river["mesh"],
		"water_mat": river["mat"],
		"sawah_water_mat": sawah_water_mat,
		"bridge_nodes": bridge_nodes,
		"mist_root": mist_root,
		"water_time": 0.0
	}


## Animates scrolling water ripples for the meandering river and flooded sawah pools.
static func update(ctx: Dictionary, dt: float) -> void:
	var wt: float = float(ctx.get("water_time", 0.0)) + dt
	ctx["water_time"] = wt
	if ctx.has("water_mat"):
		var wm: Variant = ctx["water_mat"]
		if wm is ShaderMaterial:
			(wm as ShaderMaterial).set_shader_parameter("flow_time", wt)
		elif wm is StandardMaterial3D:
			(wm as StandardMaterial3D).uv1_offset.y += dt * 0.14
			(wm as StandardMaterial3D).uv1_offset.x += dt * 0.025
	if ctx.has("sawah_water_mat"):
		var sm: Variant = ctx["sawah_water_mat"]
		if sm is ShaderMaterial:
			(sm as ShaderMaterial).set_shader_parameter("flow_time", wt)
		elif sm is StandardMaterial3D:
			(sm as StandardMaterial3D).uv1_offset.x += dt * 0.02
			(sm as StandardMaterial3D).uv1_offset.y += dt * 0.014
	if ctx.has("mist_root") and ctx["mist_root"] is Node3D:
		var mr: Node3D = ctx["mist_root"]
		mr.rotation.y += dt * 0.008
