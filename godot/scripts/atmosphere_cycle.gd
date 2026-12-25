class_name AtmosphereCycle
extends RefCounted

## Manages WorldEnvironment, ProceduralSkyMaterial, soft ACES bloom/fog, DirectionalLight3D,
## and smooth Indonesian tropical day-night transitions from Subuh -> Pagi -> Siang ->
## Golden Hour -> Magrib -> Malam biru adem.

# Keyframes sorted by minute of day (0..1440)
const SKY_KEYS: Array[Dictionary] = [
	{
		"m": 0.0,
		"top": Color(0.03, 0.06, 0.16), "hor": Color(0.07, 0.12, 0.26), "gnd": Color(0.03, 0.05, 0.09),
		"sun_col": Color(0.46, 0.60, 0.94), "sun_e": 0.22, "amb_e": 0.16,
		"fog_col": Color(0.06, 0.09, 0.20), "fog_d": 0.0040, "night": 1.0, "gold": 0.0, "lamp": 1.0
	},
	{
		"m": 285.0, # 04:45 pre-dawn
		"top": Color(0.05, 0.09, 0.22), "hor": Color(0.18, 0.18, 0.36), "gnd": Color(0.05, 0.07, 0.12),
		"sun_col": Color(0.58, 0.66, 0.92), "sun_e": 0.28, "amb_e": 0.22,
		"fog_col": Color(0.14, 0.16, 0.30), "fog_d": 0.0048, "night": 0.85, "gold": 0.15, "lamp": 0.95
	},
	{
		"m": 325.0, # 05:25 Subuh
		"top": Color(0.16, 0.28, 0.56), "hor": Color(0.84, 0.52, 0.42), "gnd": Color(0.16, 0.18, 0.16),
		"sun_col": Color(1.00, 0.68, 0.44), "sun_e": 0.62, "amb_e": 0.32,
		"fog_col": Color(0.68, 0.52, 0.48), "fog_d": 0.0046, "night": 0.42, "gold": 0.65, "lamp": 0.55
	},
	{
		"m": 390.0, # 06:30 Pagi cerah berkabut tipis
		"top": Color(0.18, 0.48, 0.84), "hor": Color(0.88, 0.78, 0.64), "gnd": Color(0.24, 0.32, 0.20),
		"sun_col": Color(1.00, 0.88, 0.68), "sun_e": 0.92, "amb_e": 0.42,
		"fog_col": Color(0.76, 0.80, 0.74), "fog_d": 0.0032, "night": 0.05, "gold": 0.38, "lamp": 0.0
	},
	{
		"m": 510.0, # 08:30 Pagi hangat tajam (reference photo match!)
		"top": Color(0.14, 0.46, 0.88), "hor": Color(0.68, 0.82, 0.94), "gnd": Color(0.18, 0.28, 0.16),
		"sun_col": Color(1.00, 0.91, 0.74), "sun_e": 1.34, "amb_e": 0.31,
		"fog_col": Color(0.68, 0.80, 0.90), "fog_d": 0.0017, "night": 0.0, "gold": 0.18, "lamp": 0.0
	},
	{
		"m": 750.0, # 12:30 Siang tropis cerah
		"top": Color(0.12, 0.45, 0.87), "hor": Color(0.64, 0.80, 0.94), "gnd": Color(0.20, 0.30, 0.17),
		"sun_col": Color(1.00, 0.94, 0.82), "sun_e": 1.38, "amb_e": 0.34,
		"fog_col": Color(0.66, 0.78, 0.90), "fog_d": 0.0016, "night": 0.0, "gold": 0.05, "lamp": 0.0
	},
	{
		"m": 930.0, # 15:30 Sore Golden Hour awal
		"top": Color(0.20, 0.44, 0.78), "hor": Color(0.94, 0.70, 0.44), "gnd": Color(0.28, 0.28, 0.18),
		"sun_col": Color(1.00, 0.74, 0.42), "sun_e": 1.08, "amb_e": 0.34,
		"fog_col": Color(0.86, 0.68, 0.48), "fog_d": 0.0024, "night": 0.0, "gold": 0.75, "lamp": 0.15
	},
	{
		"m": 1020.0, # 17:00 Sore Golden Hour puncak
		"top": Color(0.24, 0.30, 0.62), "hor": Color(0.96, 0.54, 0.28), "gnd": Color(0.20, 0.18, 0.12),
		"sun_col": Color(1.00, 0.58, 0.26), "sun_e": 0.86, "amb_e": 0.28,
		"fog_col": Color(0.84, 0.54, 0.36), "fog_d": 0.0032, "night": 0.15, "gold": 1.0, "lamp": 0.62
	},
	{
		"m": 1080.0, # 18:00 Magrib ungu-oranye
		"top": Color(0.14, 0.14, 0.38), "hor": Color(0.82, 0.34, 0.28), "gnd": Color(0.10, 0.10, 0.14),
		"sun_col": Color(0.94, 0.44, 0.28), "sun_e": 0.46, "amb_e": 0.22,
		"fog_col": Color(0.42, 0.28, 0.36), "fog_d": 0.0040, "night": 0.60, "gold": 0.55, "lamp": 0.95
	},
	{
		"m": 1135.0, # 18:55 Malam biru adem mulai
		"top": Color(0.04, 0.08, 0.22), "hor": Color(0.12, 0.18, 0.36), "gnd": Color(0.04, 0.06, 0.12),
		"sun_col": Color(0.48, 0.62, 0.96), "sun_e": 0.25, "amb_e": 0.18,
		"fog_col": Color(0.08, 0.12, 0.24), "fog_d": 0.0040, "night": 0.95, "gold": 0.05, "lamp": 1.0
	},
	{
		"m": 1440.0, # 24:00 wrap back to 0.0
		"top": Color(0.03, 0.06, 0.16), "hor": Color(0.07, 0.12, 0.26), "gnd": Color(0.03, 0.05, 0.09),
		"sun_col": Color(0.46, 0.60, 0.94), "sun_e": 0.22, "amb_e": 0.16,
		"fog_col": Color(0.06, 0.09, 0.20), "fog_d": 0.0040, "night": 1.0, "gold": 0.0, "lamp": 1.0
	}
]


static func setup(parent: Node3D) -> Dictionary:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.46, 0.88)
	sky_mat.sky_horizon_color = Color(0.68, 0.82, 0.94)
	sky_mat.sky_curve = 0.16
	sky_mat.ground_horizon_color = Color(0.56, 0.68, 0.60)
	sky_mat.ground_bottom_color = Color(0.16, 0.24, 0.14)
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 16.0
	sky_mat.sun_curve = 0.08

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.82
	env.ambient_light_energy = 0.31

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.90

	# Subtle warm cinematic bloom for street lamps, house windows, and CRT glow
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_strength = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Valley atmospheric depth fog
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.68, 0.80, 0.90)
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.46
	env.fog_sky_affect = 0.22

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.91, 0.74)
	sun.light_energy = 1.34
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_fade_start = 0.82
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.35
	sun.shadow_blur = 1.25
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	parent.add_child(sun)

	var ctx: Dictionary = {
		"world_env": world_env,
		"env": env,
		"sky_mat": sky_mat,
		"sun_light": sun
	}
	update_time(ctx, 480.0, 0.0)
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
	t = t * t * (3.0 - 2.0 * t) # smoothstep ease

	var sky_top: Color = (k0.top as Color).lerp(k1.top as Color, t)
	var sky_hor: Color = (k0.hor as Color).lerp(k1.hor as Color, t)
	var sky_gnd: Color = (k0.gnd as Color).lerp(k1.gnd as Color, t)
	var sun_col: Color = (k0.sun_col as Color).lerp(k1.sun_col as Color, t)
	var sun_e: float = lerpf(float(k0.sun_e), float(k1.sun_e), t)
	var amb_e: float = lerpf(float(k0.amb_e), float(k1.amb_e), t)
	var fog_col: Color = (k0.fog_col as Color).lerp(k1.fog_col as Color, t)
	var fog_d: float = lerpf(float(k0.fog_d), float(k1.fog_d), t)
	var night_f: float = lerpf(float(k0.night), float(k1.night), t)
	var gold_f: float = lerpf(float(k0.gold), float(k1.gold), t)
	var lamp_p: float = lerpf(float(k0.lamp), float(k1.lamp), t)

	# Subtle breathing valley mist drift
	var mist_wave: float = sin(elapsed * 0.12) * 0.00025
	var sky_mat: ProceduralSkyMaterial = ctx["sky_mat"]
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_hor
	sky_mat.ground_horizon_color = sky_hor.lerp(sky_gnd, 0.45)
	sky_mat.ground_bottom_color = sky_gnd

	var env: Environment = ctx["env"]
	env.fog_light_color = fog_col
	env.fog_density = maxf(0.0014, fog_d + mist_wave)
	env.ambient_light_energy = amb_e
	env.tonemap_exposure = lerpf(0.90, 0.96, night_f)

	# Sun arc during daytime (05:15 -> 18:45), gently shifting to readable moonlight angle at night
	var sun: DirectionalLight3D = ctx["sun_light"]
	sun.light_color = sun_col
	sun.light_energy = sun_e
	if m >= 315.0 and m <= 1125.0:
		var day_t: float = clampf((m - 315.0) / (1125.0 - 315.0), 0.0, 1.0)
		var elev: float = -12.0 - sin(day_t * PI) * 58.0
		var azim: float = lerpf(-98.0, 98.0, day_t)
		sun.rotation_degrees = Vector3(elev, azim, 0.0)
	else:
		# Soft cool moon high enough to sculpt roofs & hillsides at night
		var night_m: float = fposmod(m - 1125.0, 1440.0)
		var night_t: float = clampf(night_m / 630.0, 0.0, 1.0)
		sun.rotation_degrees = Vector3(-42.0 - sin(night_t * PI) * 18.0, lerpf(145.0, 215.0, night_t), 0.0)

	return {
		"night_factor": night_f,
		"gold_factor": gold_f,
		"lamp_power": lamp_p
	}
