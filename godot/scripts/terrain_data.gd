class_name TerrainData
extends RefCounted

## Single source of truth for Bocil Simulator's vast rolling Indonesian village valley.
## All heights, slopes (tanjakan/turunan), river carving, road grading, flat building pads,
## and distant mountain horizons come from this deterministic math module.

const MAP_SIZE: float = 320.0
const HALF_SIZE: float = 160.0
const PLAYABLE_RADIUS: float = 128.0
const WATER_LEVEL: float = -0.35

# Interactive village locations (world X, Z + desired elevation flattening radius)
const LOCATIONS: Array[Dictionary] = [
	{
		"id": "rumah", "name": "Rumah Keluarga", "icon": "🏠",
		"x": -22.0, "z": -14.0, "ix": -22.0, "iz": -6.5, "radius": 6.5, "pad_r": 9.5,
		"label_y": 5.8, "hours": "Tidur ≥17:00", "open_min": 0, "close_min": 1440
	},
	{
		"id": "kebun", "name": "Kebun & Sumur", "icon": "🌱",
		"x": -8.0, "z": -15.5, "ix": -8.0, "iz": -8.0, "radius": 6.2, "pad_r": 8.0,
		"label_y": 3.8, "hours": "05:30–17:00", "open_min": 330, "close_min": 1020
	},
	{
		"id": "sekolah", "name": "SD Negeri 01", "icon": "🏫",
		"x": 16.0, "z": -34.0, "ix": 16.0, "iz": -23.5, "radius": 8.0, "pad_r": 14.0,
		"label_y": 6.8, "hours": "07:00–12:00", "open_min": 420, "close_min": 720
	},
	{
		"id": "warung", "name": "Warung Bu Siti", "icon": "🏪",
		"x": 8.0, "z": 10.0, "ix": 8.0, "iz": 2.5, "radius": 6.5, "pad_r": 8.5,
		"label_y": 5.0, "hours": "06:00–20:00", "open_min": 360, "close_min": 1200
	},
	{
		"id": "ps", "name": "Rental PS Bang Jeko", "icon": "🎮",
		"x": 28.0, "z": 11.0, "ix": 28.0, "iz": 3.0, "radius": 6.5, "pad_r": 8.5,
		"label_y": 5.2, "hours": "12:00–17:00", "open_min": 720, "close_min": 1020
	},
	{
		"id": "posronda", "name": "Pos Ronda", "icon": "🏮",
		"x": -2.0, "z": 26.0, "ix": -2.0, "iz": 20.0, "radius": 5.8, "pad_r": 6.5,
		"label_y": 4.8, "hours": "17:00–21:00", "open_min": 1020, "close_min": 1260
	},
	{
		"id": "lapangan", "name": "Lapangan Bola", "icon": "⚽",
		"x": -34.0, "z": 24.0, "ix": -27.0, "iz": 19.0, "radius": 8.5, "pad_r": 16.5,
		"label_y": 3.4, "hours": "12:00–17:00", "open_min": 720, "close_min": 1020
	},
	{
		"id": "sungai", "name": "Mandi Sungai", "icon": "🌊",
		"x": -18.5, "z": 9.5, "ix": -18.5, "iz": 4.5, "radius": 6.5, "pad_r": 0.0,
		"label_y": 2.4, "hours": "07:00–15:00", "open_min": 420, "close_min": 900
	},
	{
		"id": "alas", "name": "Alas (Hutan)", "icon": "🌳",
		"x": 58.0, "z": -10.0, "ix": 50.0, "iz": -6.0, "radius": 8.0, "pad_r": 6.0,
		"label_y": 6.0, "hours": "08:00–16:30", "open_min": 480, "close_min": 990
	},
	{
		"id": "mushola", "name": "Mushola Al-Ikhlas", "icon": "🕌",
		"x": -48.0, "z": -28.0, "ix": -40.0, "iz": -21.0, "radius": 7.0, "pad_r": 10.5,
		"label_y": 7.2, "hours": "05:00–21:00", "open_min": 300, "close_min": 1260
	},
	{
		"id": "bukit", "name": "Gardu Pandang Bukit", "icon": "⛰️",
		"x": 42.0, "z": -64.0, "ix": 38.0, "iz": -56.0, "radius": 7.0, "pad_r": 7.5,
		"label_y": 5.5, "hours": "05:30–18:30", "open_min": 330, "close_min": 1110
	}
]

# Additional village houses perched naturally across uphill & downhill terrain
const NEIGHBOR_HOUSES: Array[Dictionary] = [
	{"x": -52.0, "z": -16.5, "rot": 0.25, "pad_r": 8.0, "style": "joglo"},
	{"x": -44.0, "z": -52.0, "rot": -0.4, "pad_r": 8.0, "style": "kampung"},
	{"x": 46.0, "z": 26.0, "rot": 2.9, "pad_r": 8.0, "style": "kampung"},
	{"x": 62.0, "z": -42.0, "rot": -0.9, "pad_r": 8.5, "style": "joglo"},
	{"x": -26.0, "z": 58.0, "rot": 3.05, "pad_r": 8.5, "style": "kampung"},
	{"x": 26.0, "z": 52.0, "rot": -2.5, "pad_r": 8.0, "style": "kampung"}
]

# Main winding road polylines (creates real tanjakan & turunan across the valley!)
const ROAD_POLYLINES: Array = [
	# Main east-west village road climbing gently from west bridge toward uphill Alas
	[
		Vector2(-95, -4), Vector2(-65, -3), Vector2(-42, -5), Vector2(-22, -4),
		Vector2(-4, -3), Vector2(12, -2), Vector2(28, 0), Vector2(44, -4),
		Vector2(62, -10), Vector2(88, -14), Vector2(118, -18)
	],
	# Uphill road to SD Negeri 01 & Bukit Gardu Pandang!
	[
		Vector2(14, -2), Vector2(15, -14), Vector2(16, -24), Vector2(22, -34),
		Vector2(30, -46), Vector2(39, -58), Vector2(52, -74)
	],
	# Branch to Mushola Al-Ikhlas on western rise
	[
		Vector2(-32, -4), Vector2(-38, -14), Vector2(-42, -22), Vector2(-50, -32)
	],
	# Downhill road to bamboo bridge & Lapangan Bola & Pos Ronda
	[
		Vector2(-22, -4), Vector2(-24, 4), Vector2(-24, 15), Vector2(-24, 24),
		Vector2(-12, 24), Vector2(-2, 22), Vector2(12, 20), Vector2(26, 20), Vector2(28, 12)
	],
	# Southern rural track toward downhill rice paddies (sawah)
	[
		Vector2(-2, 22), Vector2(-4, 38), Vector2(4, 52), Vector2(18, 62), Vector2(28, 82)
	]
]

# Meandering valley river polyline
const RIVER_PTS: Array = [
	Vector2(-150, 12), Vector2(-105, 14), Vector2(-68, 12), Vector2(-44, 11),
	Vector2(-24, 10), Vector2(-14, 11), Vector2(-10, 20), Vector2(-12, 34),
	Vector2(-10, 52), Vector2(-14, 78), Vector2(-22, 112), Vector2(-32, 155)
]

# Bridge positions (where roads cross the river)
const BRIDGES: Array[Dictionary] = [
	{"x": -24.0, "z": 10.0, "rot": 0.0, "len": 10.2, "w": 4.4},
	{"x": -10.6, "z": 24.0, "rot": PI * 0.5, "len": 11.6, "w": 4.2}
]

static var _pad_heights: Dictionary = {}
static var _initialized: bool = false

static func _hash2(ix: int, iz: int) -> float:
	var n: int = ix * 374761393 + iz * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0x7fffffff) / 2147483647.0

static func _value_noise(x: float, z: float) -> float:
	var ix: int = int(floor(x))
	var iz: int = int(floor(z))
	var fx: float = x - float(ix)
	var fz: float = z - float(iz)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uz: float = fz * fz * (3.0 - 2.0 * fz)
	var a: float = _hash2(ix, iz)
	var b: float = _hash2(ix + 1, iz)
	var c: float = _hash2(ix, iz + 1)
	var d: float = _hash2(ix + 1, iz + 1)
	return lerp(lerp(a, b, ux), lerp(c, d, ux), uz)

static func fbm(x: float, z: float, octaves: int = 4) -> float:
	var val: float = 0.0
	var amp: float = 0.5
	var freq: float = 1.0
	var norm: float = 0.0
	for i in range(octaves):
		val += (_value_noise(x * freq, z * freq) * 2.0 - 1.0) * amp
		norm += amp
		amp *= 0.5
		freq *= 2.03
	return val / maxf(norm, 0.0001)

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var lsq: float = ab.length_squared()
	if lsq < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / lsq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func river_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best: float = 9999.0
	for i in range(RIVER_PTS.size() - 1):
		var d: float = _seg_dist(p, RIVER_PTS[i], RIVER_PTS[i + 1])
		if d < best:
			best = d
	return best

static func road_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best: float = 9999.0
	for poly in ROAD_POLYLINES:
		for i in range(poly.size() - 1):
			var d: float = _seg_dist(p, poly[i], poly[i + 1])
			if d < best:
				best = d
	return best

static func on_bridge(x: float, z: float) -> bool:
	for br in BRIDGES:
		var dx: float = x - float(br.x)
		var dz: float = z - float(br.z)
		var c: float = cos(-float(br.rot))
		var s: float = sin(-float(br.rot))
		var lx: float = dx * c - dz * s
		var lz: float = dx * s + dz * c
		if absf(lx) < float(br.w) * 0.65 and absf(lz) < float(br.len) * 0.56:
			return true
	return false

static func bridge_deck_height(x: float, z: float) -> float:
	for br in BRIDGES:
		var dx: float = x - float(br.x)
		var dz: float = z - float(br.z)
		var c: float = cos(-float(br.rot))
		var s: float = sin(-float(br.rot))
		var lx: float = dx * c - dz * s
		var lz: float = dx * s + dz * c
		if absf(lx) < float(br.w) * 0.65 and absf(lz) < float(br.len) * 0.56:
			var t: float = clampf(lz / (float(br.len) * 0.5), -1.0, 1.0)
			return 0.85 + cos(t * PI * 0.5) * 0.72
	return WATER_LEVEL

## Base rolling valley height with real uphill slopes (tanjakan) and downhill valleys (turunan)!
static func _raw_terrain_height(x: float, z: float) -> float:
	# Gentle south-downhill to north-uphill gradient (authentic Indonesian mountain village!)
	var north_rise: float = clampf((-z + 10.0) / 85.0, -0.35, 1.35)
	var h: float = 0.9 + north_rise * 7.8

	# Scenic eastern ridge behind Alas forest
	if x > 28.0:
		h += smoothstep(28.0, 125.0, x) * 14.5

	# Western terraced hill near Mushola Al-Ikhlas
	if x < -26.0 and z < 2.0:
		h += smoothstep(-26.0, -90.0, x) * smoothstep(2.0, -52.0, z) * 6.5

	# Rolling hills (tanjakan & turunan) across the entire valley
	h += fbm(x * 0.017 + 3.1, z * 0.017 - 1.7, 4) * 5.2
	h += fbm(x * 0.045 - 2.3, z * 0.045 + 4.8, 3) * 1.15

	# Terraced rice paddy (sawah berundak) region in south-east valley!
	if x > 14.0 and x < 72.0 and z > 30.0 and z < 82.0:
		var sx: float = smoothstep(14.0, 22.0, x) * (1.0 - smoothstep(64.0, 72.0, x))
		var sz: float = smoothstep(30.0, 38.0, z) * (1.0 - smoothstep(74.0, 82.0, z))
		var mask: float = sx * sz
		var terraced: float = round(h * 0.85) / 0.85
		h = lerp(h, terraced, mask * 0.72)

	# Extra scenic hilltop peak for Gardu Pandang Bukit (42, -64)
	var bdist: float = Vector2(x - 42.0, z + 64.0).length()
	if bdist < 32.0:
		h += (1.0 - smoothstep(0.0, 32.0, bdist)) * 6.5

	# Towering distant mountain rim so the world feels completely endless (no cut-off edge!)
	var r: float = Vector2(x, z).length()
	if r > 96.0:
		var m_t: float = smoothstep(96.0, 158.0, r)
		var peak: float = (0.55 + 0.45 * _value_noise(x * 0.035 + 1.2, z * 0.035 + 5.7))
		h += m_t * m_t * 36.0 * peak

	return h

static func _ensure_pads() -> void:
	if _initialized:
		return
	_initialized = true
	for loc in LOCATIONS:
		var pr: float = float(loc.pad_r)
		if pr > 0.5:
			_pad_heights[str(loc.id)] = maxf(0.45, _raw_terrain_height(float(loc.x), float(loc.z)))
	for i in range(NEIGHBOR_HOUSES.size()):
		var nh: Dictionary = NEIGHBOR_HOUSES[i]
		_pad_heights["nh_%d" % i] = maxf(0.45, _raw_terrain_height(float(nh.x), float(nh.z)))

static func get_pad_height(id: String) -> float:
	_ensure_pads()
	return float(_pad_heights.get(id, 0.8))

## Final exact terrain height at any world (x, z)
static func get_height(x: float, z: float) -> float:
	_ensure_pads()
	var h: float = _raw_terrain_height(x, z)

	# Blend smoothly onto flat building pads so houses never float or sink
	for loc in LOCATIONS:
		var pr: float = float(loc.pad_r)
		if pr <= 0.5:
			continue
		var d: float = Vector2(x - float(loc.x), z - float(loc.z)).length()
		if d < pr + 6.5:
			var t: float = 1.0 - smoothstep(pr * 0.65, pr + 6.5, d)
			h = lerp(h, float(_pad_heights[str(loc.id)]), t)

	for i in range(NEIGHBOR_HOUSES.size()):
		var nh: Dictionary = NEIGHBOR_HOUSES[i]
		var pr: float = float(nh.pad_r)
		var d: float = Vector2(x - float(nh.x), z - float(nh.z)).length()
		if d < pr + 5.5:
			var t: float = 1.0 - smoothstep(pr * 0.65, pr + 5.5, d)
			h = lerp(h, float(_pad_heights["nh_%d" % i]), t)

	# Carve natural meandering river channel below WATER_LEVEL
	var rd: float = river_distance(x, z)
	if rd < 7.8:
		var bank_t: float = 1.0 - smoothstep(2.6, 7.8, rd)
		var bed_h: float = WATER_LEVEL - 1.35 + fbm(x * 0.2, z * 0.2, 2) * 0.22
		h = lerp(h, bed_h, bank_t)

	return h

## Walkable surface height (accounts for arched bridges!)
static func get_walk_height(x: float, z: float) -> float:
	if on_bridge(x, z):
		return maxf(get_height(x, z), bridge_deck_height(x, z))
	return get_height(x, z)

static func get_normal(x: float, z: float) -> Vector3:
	var e: float = 0.6
	var hl: float = get_height(x - e, z)
	var hr: float = get_height(x + e, z)
	var hd: float = get_height(x, z - e)
	var hu: float = get_height(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()

static func is_in_sawah(x: float, z: float) -> bool:
	return x > 18.0 and x < 68.0 and z > 34.0 and z < 78.0 and river_distance(x, z) > 8.5 and road_distance(x, z) > 4.2

static func is_in_water(x: float, z: float) -> bool:
	if on_bridge(x, z):
		return false
	return river_distance(x, z) < 5.6 and get_height(x, z) < WATER_LEVEL - 0.15
