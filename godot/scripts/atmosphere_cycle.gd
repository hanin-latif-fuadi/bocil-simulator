class_name AtmosphereCycle
extends RefCounted

## Studio Ghibli / BotW painterly anime atmosphere system for Bocil Simulator (Godot 4.8 gl_compatibility).
## Uses a custom procedural GLSL sky shader (ShaderMaterial) with:
## - Cerulean -> pastel -> warm cream horizon sky gradient
## - Giant sunlit volumetric cumulus cloud banks with warm cream tops & lavender-blue shadows
## - Soft drifting upper cirrus wisps & warm sun halo
## - Golden hour apricot sky, Magrib lavender-rose dusk, and starry indigo night with crescent moon
## - Soft cool-shadow DirectionalLight3D and gentle aerial perspective fog

const SKY_SHADER_CODE: String = """
shader_type sky;

uniform vec3 sky_top : source_color = vec3(0.24, 0.56, 0.89);
uniform vec3 sky_mid : source_color = vec3(0.50, 0.75, 0.94);
uniform vec3 sky_horizon : source_color = vec3(0.95, 0.91, 0.79);
uniform vec3 ground_col : source_color = vec3(0.28, 0.42, 0.30);

uniform vec3 cloud_lit : source_color = vec3(1.0, 0.97, 0.90);
uniform vec3 cloud_shadow : source_color = vec3(0.66, 0.69, 0.84);
uniform vec3 sun_dir = vec3(0.45, 0.52, -0.72);
uniform vec3 sun_col : source_color = vec3(1.0, 0.94, 0.76);
uniform vec3 moon_dir = vec3(-0.38, 0.46, -0.80);

uniform float cloud_time = 0.0;
uniform float night_factor = 0.0;
uniform float gold_factor = 0.0;
uniform float cloud_opacity = 0.96;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm4(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p = p * 2.06 + vec2(13.7, 7.3);
		a *= 0.48;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, -1.0, 1.0);
	float hu = max(h, 0.0);

	// 3-stop painterly sky gradient
	vec3 col = mix(sky_horizon, sky_mid, smoothstep(0.0, 0.34, hu));
	col = mix(col, sky_top, smoothstep(0.24, 0.92, hu));

	// Soft ground hemisphere color so Sky ambient lighting looks lush & natural
	if (h < 0.0) {
		col = mix(sky_horizon * 0.92, ground_col, smoothstep(0.0, -0.35, h));
	}

	// Daytime sun disc & warm atmospheric halo
	vec3 sd = normalize(sun_dir);
	float sun_dot = max(dot(dir, sd), 0.0);
	float day_vis = clamp(1.0 - night_factor * 1.35, 0.0, 1.0);
	float sun_glow = pow(sun_dot, 8.0) * (0.28 + gold_factor * 0.32) * day_vis;
	float sun_disc = smoothstep(0.9982, 0.9994, sun_dot) * day_vis;
	col += sun_col * sun_glow;
	col = mix(col, vec3(1.0, 0.98, 0.90), sun_disc * 0.95);

	// Subtle twinkling stars at Magrib/night
	if (night_factor > 0.15 && h > 0.03) {
		vec2 s_uv = dir.xz / (h + 0.32) * 52.0;
		vec2 s_id = floor(s_uv);
		vec2 s_f = fract(s_uv) - 0.5;
		float rnd = hash21(s_id);
		if (rnd > 0.962) {
			float d = length(s_f);
			float twinkle = 0.65 + 0.35 * sin(cloud_time * 3.0 + rnd * 90.0);
			float star = smoothstep(0.16, 0.02, d) * twinkle * smoothstep(0.03, 0.22, h);
			col += vec3(0.92, 0.95, 1.0) * star * smoothstep(0.18, 0.78, night_factor);
		}
	}

	// Crisp anime crescent moon at night
	if (night_factor > 0.25 && h > 0.02) {
		vec3 md = normalize(moon_dir);
		vec3 right_m = normalize(cross(vec3(0.0, 1.0, 0.0), md));
		vec3 up_m = cross(md, right_m);
		float m_dot = dot(dir, md);
		if (m_dot > 0.985) {
			vec2 mp = vec2(dot(dir, right_m), dot(dir, up_m));
			float outer = smoothstep(0.052, 0.046, length(mp));
			float cut = smoothstep(0.044, 0.050, length(mp - vec2(0.022, 0.012)));
			float crescent = outer * cut;
			float moon_halo = exp(-length(mp) * 14.0) * 0.22;
			float m_vis = smoothstep(0.25, 0.75, night_factor);
			col += vec3(0.76, 0.85, 1.0) * moon_halo * m_vis;
			col = mix(col, vec3(0.98, 0.96, 0.84), crescent * m_vis * 0.95);
		}
	}

	// Giant Studio Ghibli cumulus clouds hovering above horizon
	if (h > -0.02) {
		float proj_y = max(h + 0.14, 0.12);
		vec2 p_base = dir.xz / proj_y;

		// Soft drifting high cirrus wisps
		vec2 uv_hi = p_base * 0.55 + vec2(cloud_time * 0.0045, -cloud_time * 0.0022);
		float wisp = fbm4(uv_hi * vec2(1.4, 0.75));
		float wisp_mask = smoothstep(0.56, 0.78, wisp) * smoothstep(0.06, 0.28, h) * (1.0 - smoothstep(0.72, 0.98, h));
		col = mix(col, mix(cloud_shadow, cloud_lit, 0.72), wisp_mask * 0.26 * cloud_opacity);

		// Giant billowing horizon cumulus bank (azimuthal sculpted domes!)
		float az = atan(dir.x, -dir.z);
		float bank_env = sin(az * 2.0 + 0.8) * 0.5 + 0.5;
		float bank_env2 = sin(az * 3.0 - 1.4) * 0.5 + 0.5;
		float bank_top = 0.18 + bank_env * 0.20 + bank_env2 * 0.09;

		vec2 uv_c = vec2(az * 2.35 + cloud_time * 0.006, h * 3.2);
		float c_shape = fbm4(uv_c + vec2(1.7, 0.4));
		float c_detail = fbm4(uv_c * 2.1 - vec2(cloud_time * 0.008, 0.9));
		float billow = c_shape * 0.70 + c_detail * 0.30;

		float height_cut = smoothstep(bank_top + 0.18, bank_top - 0.10, h);
		float horizon_floor = smoothstep(-0.01, 0.065, h);
		float density = billow * height_cut * horizon_floor;
		float cloud_mask = smoothstep(0.28, 0.43, density) * cloud_opacity;

		if (cloud_mask > 0.005) {
			// Sunlit warm cream upper puffs vs cool lavender-blue flat undersides
			float light_sample = fbm4(uv_c + vec2(0.14 * sign(sd.x + 0.01), 0.18));
			float puff_top = smoothstep(0.03, 0.26, h);
			float ridge_lit = clamp((billow - light_sample) * 2.8 + 0.55, 0.0, 1.0);
			float shade_t = clamp(puff_top * 0.58 + ridge_lit * 0.48 + pow(sun_dot, 3.0) * 0.24, 0.0, 1.0);
			shade_t = smoothstep(0.18, 0.86, shade_t);

			vec3 c_col = mix(cloud_shadow, cloud_lit, shade_t);
			// Soft golden rim near sun direction
			float rim = smoothstep(0.43, 0.30, density) * pow(sun_dot, 4.0) * (0.35 + gold_factor * 0.45) * day_vis;
			c_col += sun_col * rim * 0.65;
			// Soft aerial blend right near horizon line
			c_col = mix(sky_horizon, c_col, smoothstep(0.0, 0.09, h));
			col = mix(col, c_col, cloud_mask);
		}
	}

	COLOR = col;
}
"""

# Keyframes sorted by minute of day (0..1440)
const SKY_KEYS: Array[Dictionary] = [
	{
		"m": 0.0,
		"top": Color(0.04, 0.08, 0.22), "mid": Color(0.08, 0.14, 0.32), "hor": Color(0.14, 0.20, 0.38), "gnd": Color(0.05, 0.08, 0.14),
		"cl_lit": Color(0.42, 0.48, 0.68), "cl_sh": Color(0.14, 0.18, 0.34),
		"sun_col": Color(0.56, 0.70, 0.98), "sun_e": 0.30, "amb_e": 0.32,
		"fog_col": Color(0.10, 0.15, 0.30), "fog_d": 0.0032, "night": 1.0, "gold": 0.0, "lamp": 1.0
	},
	{
		"m": 285.0, # 04:45 pre-dawn
		"top": Color(0.08, 0.13, 0.34), "mid": Color(0.18, 0.22, 0.44), "hor": Color(0.36, 0.30, 0.48), "gnd": Color(0.08, 0.10, 0.16),
		"cl_lit": Color(0.62, 0.56, 0.72), "cl_sh": Color(0.22, 0.24, 0.42),
		"sun_col": Color(0.72, 0.76, 0.96), "sun_e": 0.38, "amb_e": 0.36,
		"fog_col": Color(0.24, 0.24, 0.40), "fog_d": 0.0034, "night": 0.82, "gold": 0.20, "lamp": 0.92
	},
	{
		"m": 330.0, # 05:30 Subuh pastel
		"top": Color(0.22, 0.42, 0.74), "mid": Color(0.52, 0.60, 0.82), "hor": Color(0.96, 0.72, 0.60), "gnd": Color(0.22, 0.26, 0.24),
		"cl_lit": Color(1.00, 0.86, 0.78), "cl_sh": Color(0.56, 0.52, 0.72),
		"sun_col": Color(1.00, 0.76, 0.54), "sun_e": 0.78, "amb_e": 0.42,
		"fog_col": Color(0.84, 0.70, 0.66), "fog_d": 0.0030, "night": 0.36, "gold": 0.65, "lamp": 0.45
	},
	{
		"m": 400.0, # 06:40 Pagi lembah berkabut sage-krem
		"top": Color(0.22, 0.46, 0.72), "mid": Color(0.48, 0.68, 0.80), "hor": Color(0.88, 0.83, 0.70), "gnd": Color(0.22, 0.30, 0.20),
		"cl_lit": Color(0.98, 0.94, 0.85), "cl_sh": Color(0.58, 0.64, 0.68),
		"sun_col": Color(1.00, 0.90, 0.70), "sun_e": 1.18, "amb_e": 0.40,
		"fog_col": Color(0.75, 0.80, 0.72), "fog_d": 0.0031, "night": 0.04, "gold": 0.36, "lamp": 0.0
	},
	{
		"m": 520.0, # 08:40 Pagi Rinjani/Raung cerah hangat
		"top": Color(0.22, 0.48, 0.76), "mid": Color(0.48, 0.70, 0.82), "hor": Color(0.90, 0.84, 0.70), "gnd": Color(0.23, 0.32, 0.21),
		"cl_lit": Color(0.99, 0.95, 0.88), "cl_sh": Color(0.58, 0.65, 0.72),
		"sun_col": Color(1.00, 0.92, 0.76), "sun_e": 1.32, "amb_e": 0.42,
		"fog_col": Color(0.75, 0.80, 0.72), "fog_d": 0.0027, "night": 0.0, "gold": 0.16, "lamp": 0.0
	},
	{
		"m": 750.0, # 12:30 Siang biru-teal menuju horizon krem-emas tipis
		"top": Color(0.20, 0.47, 0.78), "mid": Color(0.45, 0.69, 0.84), "hor": Color(0.88, 0.84, 0.74), "gnd": Color(0.24, 0.33, 0.21),
		"cl_lit": Color(0.99, 0.96, 0.90), "cl_sh": Color(0.58, 0.64, 0.73),
		"sun_col": Color(1.00, 0.94, 0.82), "sun_e": 1.38, "amb_e": 0.44,
		"fog_col": Color(0.74, 0.80, 0.74), "fog_d": 0.0026, "night": 0.0, "gold": 0.05, "lamp": 0.0
	},
	{
		"m": 930.0, # 15:30 Sore hangat keemasan awal
		"top": Color(0.25, 0.45, 0.72), "mid": Color(0.62, 0.66, 0.74), "hor": Color(0.95, 0.76, 0.54), "gnd": Color(0.24, 0.28, 0.18),
		"cl_lit": Color(1.00, 0.88, 0.68), "cl_sh": Color(0.58, 0.54, 0.62),
		"sun_col": Color(1.00, 0.78, 0.48), "sun_e": 1.20, "amb_e": 0.38,
		"fog_col": Color(0.86, 0.74, 0.58), "fog_d": 0.0029, "night": 0.0, "gold": 0.72, "lamp": 0.12
	},
	{
		"m": 1005.0, # 16:45 Golden Hour Rinjani (kabut keemasan hangat!)
		"top": Color(0.28, 0.36, 0.60), "mid": Color(0.74, 0.54, 0.48), "hor": Color(0.98, 0.64, 0.38), "gnd": Color(0.21, 0.20, 0.14),
		"cl_lit": Color(1.00, 0.80, 0.50), "cl_sh": Color(0.50, 0.42, 0.56),
		"sun_col": Color(1.00, 0.64, 0.32), "sun_e": 0.96, "amb_e": 0.32,
		"fog_col": Color(0.88, 0.74, 0.56), "fog_d": 0.0032, "night": 0.12, "gold": 1.0, "lamp": 0.54
	},
	{
		"m": 1080.0, # 18:00 Magrib ungu-mawar
		"top": Color(0.18, 0.18, 0.46), "mid": Color(0.46, 0.28, 0.48), "hor": Color(0.90, 0.44, 0.40), "gnd": Color(0.12, 0.12, 0.18),
		"cl_lit": Color(0.96, 0.58, 0.52), "cl_sh": Color(0.30, 0.24, 0.44),
		"sun_col": Color(0.96, 0.48, 0.34), "sun_e": 0.52, "amb_e": 0.28,
		"fog_col": Color(0.48, 0.32, 0.44), "fog_d": 0.0033, "night": 0.58, "gold": 0.55, "lamp": 0.94
	},
	{
		"m": 1135.0, # 18:55 Malam biru indigo mulai
		"top": Color(0.05, 0.10, 0.28), "mid": Color(0.10, 0.17, 0.38), "hor": Color(0.18, 0.25, 0.44), "gnd": Color(0.06, 0.09, 0.16),
		"cl_lit": Color(0.46, 0.52, 0.72), "cl_sh": Color(0.16, 0.20, 0.38),
		"sun_col": Color(0.58, 0.72, 0.98), "sun_e": 0.34, "amb_e": 0.32,
		"fog_col": Color(0.12, 0.18, 0.34), "fog_d": 0.0033, "night": 0.95, "gold": 0.05, "lamp": 1.0
	},
	{
		"m": 1440.0, # 24:00 wrap
		"top": Color(0.04, 0.08, 0.22), "mid": Color(0.08, 0.14, 0.32), "hor": Color(0.14, 0.20, 0.38), "gnd": Color(0.05, 0.08, 0.14),
		"cl_lit": Color(0.42, 0.48, 0.68), "cl_sh": Color(0.14, 0.18, 0.34),
		"sun_col": Color(0.56, 0.70, 0.98), "sun_e": 0.30, "amb_e": 0.32,
		"fog_col": Color(0.10, 0.15, 0.30), "fog_d": 0.0033, "night": 1.0, "gold": 0.0, "lamp": 1.0
	}
]


static func setup(parent: Node3D) -> Dictionary:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky_shader := Shader.new()
	sky_shader.code = SKY_SHADER_CODE

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.78
	env.ambient_light_energy = 0.42

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86

	# Subtle warm bloom for water sun-sparkles & night lamps
	env.glow_enabled = true
	env.glow_intensity = 0.30
	env.glow_strength = 0.68
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Layered sage-cream highland haze (Ref 1 & 2 aerial perspective)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.75, 0.80, 0.72)
	env.fog_density = 0.0027
	env.fog_aerial_perspective = 0.70
	env.fog_sky_affect = 0.18

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.92, 0.76)
	sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_fade_start = 0.82
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.35
	sun.shadow_blur = 1.2
	sun.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	parent.add_child(sun)

	var ctx: Dictionary = {
		"world_env": world_env,
		"env": env,
		"sky_mat": sky_mat,
		"sun_light": sun
	}
	update_time(ctx, 510.0, 0.0)
	return ctx


static func update_time(ctx: Dictionary, minute: float, elapsed: float) -> Dictionary:
	var m: float = fposmod(minute, 1440.0)
	var k0: Dictionary = SKY_KEYS[0]
	var k1: Dictionary = SKY_KEYS[1]
	for i in range(SKY_KEYS.size() - 1):
		var a: Dictionary = SKY_KEYS[i]
		var b: Dictionary = SKY_KEYS[i + 1]
		if m >= float(a.m) and m <= float(b.m):
			k0 = a
			k1 = b
			break

	var span: float = maxf(float(k1.m) - float(k0.m), 0.001)
	var t: float = clampf((m - float(k0.m)) / span, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)

	var sky_top: Color = (k0.top as Color).lerp(k1.top as Color, t)
	var sky_mid: Color = (k0.mid as Color).lerp(k1.mid as Color, t)
	var sky_hor: Color = (k0.hor as Color).lerp(k1.hor as Color, t)
	var sky_gnd: Color = (k0.gnd as Color).lerp(k1.gnd as Color, t)
	var cl_lit: Color = (k0.cl_lit as Color).lerp(k1.cl_lit as Color, t)
	var cl_sh: Color = (k0.cl_sh as Color).lerp(k1.cl_sh as Color, t)
	var sun_col: Color = (k0.sun_col as Color).lerp(k1.sun_col as Color, t)
	var sun_e: float = lerpf(float(k0.sun_e), float(k1.sun_e), t)
	var amb_e: float = lerpf(float(k0.amb_e), float(k1.amb_e), t)
	var fog_col: Color = (k0.fog_col as Color).lerp(k1.fog_col as Color, t)
	var fog_d: float = lerpf(float(k0.fog_d), float(k1.fog_d), t)
	var night_f: float = lerpf(float(k0.night), float(k1.night), t)
	var gold_f: float = lerpf(float(k0.gold), float(k1.gold), t)
	var lamp_p: float = lerpf(float(k0.lamp), float(k1.lamp), t)

	# Sun/moon arc rotation
	var sun: DirectionalLight3D = ctx["sun_light"]
	sun.light_color = sun_col
	sun.light_energy = sun_e
	if m >= 315.0 and m <= 1125.0:
		var day_t: float = clampf((m - 315.0) / (1125.0 - 315.0), 0.0, 1.0)
		var elev: float = -12.0 - sin(day_t * PI) * 54.0
		var azim: float = lerpf(-96.0, 96.0, day_t)
		sun.rotation_degrees = Vector3(elev, azim, 0.0)
	else:
		var night_m: float = fposmod(m - 1125.0, 1440.0)
		var night_t: float = clampf(night_m / 630.0, 0.0, 1.0)
		sun.rotation_degrees = Vector3(-40.0 - sin(night_t * PI) * 18.0, lerpf(145.0, 215.0, night_t), 0.0)

	# Direction pointing TOWARD the light in world space (+Z is light backward in Godot)
	var light_to_sky: Vector3 = sun.global_transform.basis.z.normalized() if sun.is_inside_tree() else sun.transform.basis.z.normalized()

	var sky_mat: ShaderMaterial = ctx["sky_mat"]
	sky_mat.set_shader_parameter("sky_top", sky_top)
	sky_mat.set_shader_parameter("sky_mid", sky_mid)
	sky_mat.set_shader_parameter("sky_horizon", sky_hor)
	sky_mat.set_shader_parameter("ground_col", sky_gnd)
	sky_mat.set_shader_parameter("cloud_lit", cl_lit)
	sky_mat.set_shader_parameter("cloud_shadow", cl_sh)
	sky_mat.set_shader_parameter("sun_col", sun_col)
	sky_mat.set_shader_parameter("sun_dir", light_to_sky)
	sky_mat.set_shader_parameter("night_factor", night_f)
	sky_mat.set_shader_parameter("gold_factor", gold_f)
	sky_mat.set_shader_parameter("cloud_time", elapsed)

	var env: Environment = ctx["env"]
	var mist_wave: float = sin(elapsed * 0.12) * 0.00022
	env.fog_light_color = fog_col
	env.fog_density = clampf(fog_d + mist_wave, 0.0024, 0.0036)
	env.ambient_light_energy = amb_e
	env.tonemap_exposure = lerpf(0.86, 0.94, night_f)

	return {
		"night_factor": night_f,
		"gold_factor": gold_f,
		"lamp_power": lamp_p
	}
