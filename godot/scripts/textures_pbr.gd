class_name TexturesPBR
extends RefCounted

## Fast procedural PBR texture & material generator for Bocil Simulator (Godot 4.8 gl_compatibility).
## Generates 256x256 seamless PBR surfaces (albedo + Sobel normal + roughness), crisp 512x192
## village signboards, and alpha-scissor RGBA foliage cards with bleed-filled transparent borders
## to eliminate mipmap fringing on Android GPUs.

const TEX_SIZE: int = 256
const SIGN_W: int = 512
const SIGN_H: int = 192
const ALAS_SIGN_H: int = 160
const NOISE_MASK: int = 63
const NOISE_SIZE: int = 64

# Compact 5x7 uppercase bitmap font (each row is a 5-bit mask, MSB on left)
const FONT_5X7: Dictionary = {
	" ": [0, 0, 0, 0, 0, 0, 0],
	"A": [14, 17, 17, 31, 17, 17, 17],
	"B": [30, 17, 17, 30, 17, 17, 30],
	"C": [14, 17, 16, 16, 16, 17, 14],
	"D": [30, 17, 17, 17, 17, 17, 30],
	"E": [31, 16, 16, 30, 16, 16, 31],
	"F": [31, 16, 16, 30, 16, 16, 16],
	"G": [14, 17, 16, 23, 17, 17, 15],
	"H": [17, 17, 17, 31, 17, 17, 17],
	"I": [14, 4, 4, 4, 4, 4, 14],
	"J": [7, 2, 2, 2, 18, 18, 12],
	"K": [17, 18, 20, 24, 20, 18, 17],
	"L": [16, 16, 16, 16, 16, 16, 31],
	"M": [17, 27, 21, 21, 17, 17, 17],
	"N": [17, 25, 21, 19, 17, 17, 17],
	"O": [14, 17, 17, 17, 17, 17, 14],
	"P": [30, 17, 17, 30, 16, 16, 16],
	"Q": [14, 17, 17, 17, 21, 18, 13],
	"R": [30, 17, 17, 30, 20, 18, 17],
	"S": [15, 16, 16, 14, 1, 1, 30],
	"T": [31, 4, 4, 4, 4, 4, 4],
	"U": [17, 17, 17, 17, 17, 17, 14],
	"V": [17, 17, 17, 17, 17, 10, 4],
	"W": [17, 17, 17, 21, 21, 27, 17],
	"X": [17, 17, 10, 4, 10, 17, 17],
	"Y": [17, 17, 10, 4, 4, 4, 4],
	"Z": [31, 1, 2, 4, 8, 16, 31],
	"0": [14, 17, 19, 21, 25, 17, 14],
	"1": [4, 12, 4, 4, 4, 4, 14],
	"2": [14, 17, 1, 6, 8, 16, 31],
	"3": [30, 1, 1, 14, 1, 1, 30],
	"4": [2, 6, 10, 18, 31, 2, 2],
	"5": [31, 16, 30, 1, 1, 17, 14],
	"6": [14, 16, 30, 17, 17, 17, 14],
	"7": [31, 1, 2, 4, 8, 8, 8],
	"8": [14, 17, 17, 14, 17, 17, 14],
	"9": [14, 17, 17, 15, 1, 1, 14],
	"-": [0, 0, 0, 31, 0, 0, 0],
	".": [0, 0, 0, 0, 0, 12, 12],
	">": [16, 8, 4, 2, 4, 8, 16],
	"→": [0, 4, 2, 31, 2, 4, 0]
}

static var _lut: PackedFloat32Array = PackedFloat32Array()

static func _ensure_lut() -> void:
	if _lut.size() == NOISE_SIZE * NOISE_SIZE:
		return
	_lut.resize(NOISE_SIZE * NOISE_SIZE)
	for iy in range(NOISE_SIZE):
		for ix in range(NOISE_SIZE):
			var n: int = ix * 374761393 + iy * 668265263 + 1442695041
			n = (n ^ (n >> 13)) * 1274126177
			_lut[iy * NOISE_SIZE + ix] = float((n ^ (n >> 16)) & 0x7fffffff) / 2147483647.0


static func _hash(ix: int, iy: int, seed_val: int) -> float:
	var n: int = ix * 374761393 + iy * 668265263 + seed_val * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0x7fffffff) / 2147483647.0


static func _make_tex(w: int, h: int, buf: PackedByteArray) -> ImageTexture:
	var img: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Builds a tileable 2-octave or 3-octave noise field using fast bilinear LUT taps.
static func _build_noise_field(s: int, base_p: int, ox: int, oy: int, three_oct: bool = true) -> PackedFloat32Array:
	_ensure_lut()
	var out := PackedFloat32Array()
	out.resize(s * s)
	var lut: PackedFloat32Array = _lut
	var inv_s: float = 1.0 / float(s)
	var p0: float = float(base_p)
	var p1: float = float(base_p * 2)
	var p2: float = float(base_p * 4)

	for y in range(s):
		var v: float = float(y) * inv_s
		var fy0: float = v * p0
		var iy0: int = int(fy0)
		var ty0: float = fy0 - float(iy0)
		var y0a: int = ((iy0 + oy) & NOISE_MASK) * NOISE_SIZE
		var y0b: int = ((iy0 + oy + 1) & NOISE_MASK) * NOISE_SIZE

		var fy1: float = v * p1
		var iy1: int = int(fy1)
		var ty1: float = fy1 - float(iy1)
		var y1a: int = ((iy1 + oy + 17) & NOISE_MASK) * NOISE_SIZE
		var y1b: int = ((iy1 + oy + 18) & NOISE_MASK) * NOISE_SIZE

		var fy2: float = v * p2
		var iy2: int = int(fy2)
		var ty2: float = fy2 - float(iy2)
		var y2a: int = ((iy2 + oy + 37) & NOISE_MASK) * NOISE_SIZE
		var y2b: int = ((iy2 + oy + 38) & NOISE_MASK) * NOISE_SIZE

		var row_off: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var fx0: float = u * p0
			var ix0: int = int(fx0)
			var tx0: float = fx0 - float(ix0)
			var x0a: int = (ix0 + ox) & NOISE_MASK
			var x0b: int = (ix0 + ox + 1) & NOISE_MASK
			var n0: float = lerpf(lerpf(lut[y0a + x0a], lut[y0a + x0b], tx0), lerpf(lut[y0b + x0a], lut[y0b + x0b], tx0), ty0)

			var fx1: float = u * p1
			var ix1: int = int(fx1)
			var tx1: float = fx1 - float(ix1)
			var x1a: int = (ix1 + ox + 13) & NOISE_MASK
			var x1b: int = (ix1 + ox + 14) & NOISE_MASK
			var n1: float = lerpf(lerpf(lut[y1a + x1a], lut[y1a + x1b], tx1), lerpf(lut[y1b + x1a], lut[y1b + x1b], tx1), ty1)

			if three_oct:
				var fx2: float = u * p2
				var ix2: int = int(fx2)
				var tx2: float = fx2 - float(ix2)
				var x2a: int = (ix2 + ox + 29) & NOISE_MASK
				var x2b: int = (ix2 + ox + 30) & NOISE_MASK
				var n2: float = lerpf(lerpf(lut[y2a + x2a], lut[y2a + x2b], tx2), lerpf(lut[y2b + x2a], lut[y2b + x2b], tx2), ty2)
				out[row_off + x] = n0 * 0.56 + n1 * 0.29 + n2 * 0.15
			else:
				out[row_off + x] = n0 * 0.66 + n1 * 0.34
	return out


## Generates a tangent-space normal map from a scalar heightmap using a 3x3 Sobel filter.
static func _sobel_normal_tex(hmap: PackedFloat32Array, w: int, h: int, strength: float, tileable: bool) -> ImageTexture:
	var buf := PackedByteArray()
	buf.resize(w * h * 4)
	for y in range(h):
		var ym: int = ((y - 1 + h) % h) if tileable else maxi(y - 1, 0)
		var yp: int = ((y + 1) % h) if tileable else mini(y + 1, h - 1)
		var rm: int = ym * w
		var rc: int = y * w
		var rp: int = yp * w
		for x in range(w):
			var xm: int = ((x - 1 + w) % w) if tileable else maxi(x - 1, 0)
			var xp: int = ((x + 1) % w) if tileable else mini(x + 1, w - 1)
			var tl: float = hmap[rm + xm]
			var tc: float = hmap[rm + x]
			var tr: float = hmap[rm + xp]
			var ml: float = hmap[rc + xm]
			var mr: float = hmap[rc + xp]
			var bl: float = hmap[rp + xm]
			var bc: float = hmap[rp + x]
			var br: float = hmap[rp + xp]
			var nx: float = ((tl + 2.0 * ml + bl) - (tr + 2.0 * mr + br)) * strength
			var ny: float = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * strength
			var inv_l: float = 1.0 / sqrt(nx * nx + ny * ny + 1.0)
			var o: int = (rc + x) * 4
			buf[o] = clampi(int((nx * inv_l * 0.5 + 0.5) * 255.0), 0, 255)
			buf[o + 1] = clampi(int((ny * inv_l * 0.5 + 0.5) * 255.0), 0, 255)
			buf[o + 2] = clampi(int((inv_l * 0.5 + 0.5) * 255.0), 0, 255)
			buf[o + 3] = 255
	return _make_tex(w, h, buf)


# ── Material helpers ─────────────────────────────────────────────────────────

static func make_pbr_mat(
	albedo: Texture2D,
	normal: Texture2D = null,
	rough: Texture2D = null,
	uv_scale: Vector3 = Vector3.ONE,
	roughness_val: float = 0.85,
	metallic_val: float = 0.0,
	normal_scale: float = 1.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.uv1_scale = uv_scale
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	if normal != null:
		mat.normal_enabled = true
		mat.normal_texture = normal
		mat.normal_scale = normal_scale
	if rough != null:
		mat.roughness_texture = rough
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat


static func make_foliage_mat(
	albedo: Texture2D,
	normal: Texture2D = null,
	rough: Texture2D = null,
	roughness_val: float = 0.72,
	normal_scale: float = 0.65
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = roughness_val
	mat.metallic = 0.0
	if normal != null:
		mat.normal_enabled = true
		mat.normal_texture = normal
		mat.normal_scale = normal_scale
	if rough != null:
		mat.roughness_texture = rough
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat


# ── Core surface generators (256x256 seamless) ───────────────────────────────

static func _gen_grass() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 5, 3, 7, false)
	var nf2: PackedFloat32Array = _build_noise_field(s, 18, 21, 33, false)
	var lut: PackedFloat32Array = _lut
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)

	for y in range(s):
		var ro: int = y * s
		var ly: int = (y & NOISE_MASK) * NOISE_SIZE
		var ly2: int = ((y >> 1) & NOISE_MASK) * NOISE_SIZE
		var ly3: int = (((y * 2) + 11) & NOISE_MASK) * NOISE_SIZE
		for x in range(s):
			var i: int = ro + x
			var o: int = i * 4
			var macro: float = nf1[i]
			var mid: float = nf2[i]
			var stipple: float = lut[ly + ((x * 2) & NOISE_MASK)] * 0.45 + lut[ly2 + ((x * 3 + 7) & NOISE_MASK)] * 0.30 + lut[ly3 + ((x * 3 + 19) & NOISE_MASK)] * 0.25
			var dry: float = clampf((mid - 0.58) * 3.2, 0.0, 1.0)
			var humus: float = clampf((macro - 0.70) * 4.2, 0.0, 1.0)

			# Rinjani dense mossy olive-emerald turf (zero lime/mint flatness)
			var r: float = 0.16 + macro * 0.13 + (mid - 0.5) * 0.08 + (stipple - 0.5) * 0.11
			var g: float = 0.24 + macro * 0.16 + (mid - 0.5) * 0.09 + (stipple - 0.5) * 0.12
			var b: float = 0.09 + macro * 0.05 + (stipple - 0.5) * 0.04
			if dry > 0.0:
				# Dry golden-ochre grass flecks woven through moss
				r = lerpf(r, 0.52, dry * 0.44)
				g = lerpf(g, 0.41, dry * 0.34)
				b = lerpf(b, 0.17, dry * 0.26)
			if humus > 0.0:
				# Dark soil micro-patches
				r = lerpf(r, 0.23, humus * 0.58)
				g = lerpf(g, 0.16, humus * 0.58)
				b = lerpf(b, 0.09, humus * 0.52)

			hmap[i] = 0.20 + mid * 0.28 + stipple * 0.52 - humus * 0.22
			var rv: int = clampi(int((0.86 + dry * 0.08 + humus * 0.06 - stipple * 0.10) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 3.4, true), "rough": _make_tex(s, s, rgh)}


static func _gen_dirt_road() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 6, 11, 29, false)
	var nf2: PackedFloat32Array = _build_noise_field(s, 22, 41, 13, false)
	var lut: PackedFloat32Array = _lut
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var wob: float = sin(v * TAU) * 0.018 + sin(v * TAU * 3.0) * 0.008
		var ro: int = y * s
		var ly: int = (y & NOISE_MASK) * NOISE_SIZE
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var base: float = nf1[i]
			var grit: float = nf2[i]
			var fine_sand: float = lut[ly + ((x * 2 + 5) & NOISE_MASK)]
			var peb: float = clampf((grit - 0.67) * 5.6, 0.0, 1.0)
			var dl: float = (u + wob - 0.29) / 0.095
			var dr: float = (u + wob - 0.71) / 0.095
			var track: float = clampf(exp(-dl * dl) + exp(-dr * dr), 0.0, 1.0)
			var edge: float = minf(minf(u, 1.0 - u) * 6.2, 1.0)
			var moss_edge: float = clampf((1.0 - edge) * (0.45 + grit * 0.75), 0.0, 1.0)

			# Raung damp brown-ochre forest trail with compacted darker ruts & scattered gravel
			var r: float = (0.48 + base * 0.14 + (grit - 0.5) * 0.10 + (fine_sand - 0.5) * 0.06) * lerpf(1.0, 0.76, track * 0.75)
			var g: float = (0.35 + base * 0.11 + (grit - 0.5) * 0.08 + (fine_sand - 0.5) * 0.04) * lerpf(1.0, 0.74, track * 0.75)
			var b: float = (0.22 + base * 0.08 + (grit - 0.5) * 0.06 + (fine_sand - 0.5) * 0.03) * lerpf(1.0, 0.72, track * 0.75)
			if moss_edge > 0.0:
				r = lerpf(r, 0.23, moss_edge * 0.62)
				g = lerpf(g, 0.29, moss_edge * 0.62)
				b = lerpf(b, 0.13, moss_edge * 0.58)
			if peb > 0.0:
				var pv: float = 0.52 + fine_sand * 0.22
				r = lerpf(r, pv, peb * 0.62)
				g = lerpf(g, pv * 0.92, peb * 0.62)
				b = lerpf(b, pv * 0.80, peb * 0.62)

			hmap[i] = 0.44 + base * 0.20 + grit * 0.20 + fine_sand * 0.10 + peb * 0.46 - track * 0.22
			var rv: int = clampi(int((0.90 - track * 0.20 - peb * 0.14) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 3.6, true), "rough": _make_tex(s, s, rgh)}


static func _gen_tiled_roof(c_low: Color, c_high: Color, moss_col: Color, moss_amt: float, rough_base: float, normal_str: float, seed_off: int) -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 51 + seed_off, 19 + seed_off, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var ry: float = float(y) * inv_s * 6.0
		var row_i: int = int(ry)
		var lv: float = ry - float(row_i)
		var lip: float = clampf(lv * 5.2, 0.0, 1.0)
		var row_shift: float = 0.5 if (row_i & 1) == 1 else 0.0
		var ro: int = y * s
		for x in range(s):
			var rx: float = float(x) * inv_s * 8.0 + row_shift
			var col_i: int = int(rx)
			var lu: float = rx - float(col_i)
			var i: int = ro + x
			var o: int = i * 4
			var tv: float = _lut[((row_i * 7 + 5 + seed_off) & NOISE_MASK) * NOISE_SIZE + ((col_i * 11 + 3 + seed_off) & NOISE_MASK)]
			var n: float = nf[i]
			var arch: float = sin(lu * PI)
			var side_seam: float = minf(minf(lu, 1.0 - lu) * 12.0, 1.0)
			var shade: float = lerpf(0.40, 1.0, lip) * lerpf(0.72, 1.0, side_seam) * (0.80 + arch * 0.28)
			var moss: float = clampf((n - 0.58) * 2.8, 0.0, 1.0) * clampf((lv - 0.48) * 2.0, 0.0, 1.0) * moss_amt

			var r: float = (lerpf(c_low.r, c_high.r, tv) + (n - 0.5) * 0.07) * shade
			var g: float = (lerpf(c_low.g, c_high.g, tv) + (n - 0.5) * 0.05) * shade
			var b: float = (lerpf(c_low.b, c_high.b, tv) + (n - 0.5) * 0.04) * shade
			if moss > 0.0:
				r = lerpf(r, moss_col.r, moss)
				g = lerpf(g, moss_col.g, moss)
				b = lerpf(b, moss_col.b, moss)

			hmap[i] = arch * 0.68 * side_seam + lv * 0.30 + n * 0.08 - (1.0 - lip) * 0.44
			var rv: int = clampi(int((rough_base + n * 0.12 + moss * 0.18) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, normal_str, true), "rough": _make_tex(s, s, rgh)}


static func _gen_roof_genteng() -> Dictionary:
	# Bright vivid orange-red Javanese terracotta clay tiles (reference photo match!)
	return _gen_tiled_roof(Color(0.68, 0.24, 0.11), Color(0.86, 0.38, 0.17), Color(0.24, 0.28, 0.12), 0.34, 0.66, 4.4, 0)


static func _gen_roof_blue() -> Dictionary:
	# Bright sky-blue painted genteng tiles for Warung Bu Siti & kiosk accents
	return _gen_tiled_roof(Color(0.14, 0.44, 0.72), Color(0.28, 0.62, 0.88), Color(0.12, 0.32, 0.48), 0.20, 0.46, 4.2, 13)


static func _gen_roof_green() -> Dictionary:
	# Rich emerald-green painted genteng tiles for Mushola & neighbor roof variety
	return _gen_tiled_roof(Color(0.10, 0.38, 0.23), Color(0.19, 0.56, 0.35), Color(0.10, 0.26, 0.13), 0.22, 0.48, 4.2, 29)


static func _gen_woven_bamboo() -> Dictionary:
	# Golden-brown traditional Indonesian bilik/gedek herringbone woven bamboo wall
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 10, 23, 5, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var sy: float = v * 12.0
		var ry: int = int(sy)
		var ly: float = sy - float(ry)
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var sx: float = u * 12.0
			var rx: int = int(sx)
			var lx: float = sx - float(rx)
			var i: int = ro + x
			var o: int = i * 4
			var n: float = nf[i]
			var over_h: bool = ((rx + ry) & 1) == 0
			var edge_h: float = minf(minf(ly, 1.0 - ly) * 8.0, 1.0)
			var edge_v: float = minf(minf(lx, 1.0 - lx) * 8.0, 1.0)
			var arch: float = sin((lx if over_h else ly) * PI)
			var strip_h: float = _lut[((ry * 5 + 3) & NOISE_MASK) * NOISE_SIZE + ((rx * 9 + 7) & NOISE_MASK)]
			var mask: float = edge_h * edge_v
			var sh: float = lerpf(0.38, 1.06, mask) * (0.76 + arch * 0.28)
			var tone: float = (0.04 if over_h else -0.04) + (strip_h - 0.5) * 0.14 + (n - 0.5) * 0.06
			var r: float = (0.64 + tone) * sh
			var g: float = (0.47 + tone * 0.85) * sh
			var b: float = (0.24 + tone * 0.55) * sh
			hmap[i] = mask * (0.35 + arch * 0.55) + n * 0.10
			var rv: int = clampi(int((0.68 + (1.0 - mask) * 0.22) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 4.0, true), "rough": _make_tex(s, s, rgh)}


static func _gen_thatched_roof() -> Dictionary:
	# Layered warm golden-brown rumbia/ijuk straw thatch for chicken & goat pens
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 6, 37, 15, false)
	var lut: PackedFloat32Array = _lut
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ry: float = v * 5.0
		var row_i: int = int(ry)
		var lv: float = ry - float(row_i)
		var lip: float = clampf(lv * 4.5, 0.0, 1.0)
		var ro: int = y * s
		var ly: int = ((y >> 1) & NOISE_MASK) * NOISE_SIZE
		for x in range(s):
			var i: int = ro + x
			var o: int = i * 4
			var n: float = nf[i]
			var stalk: float = lut[ly + (((x * 3) + row_i * 11) & NOISE_MASK)]
			var fine: float = lut[((y & NOISE_MASK) * NOISE_SIZE) + ((x * 5 + 17) & NOISE_MASK)]
			var sh: float = lerpf(0.36, 1.04, lip) * (0.76 + stalk * 0.34)
			var r: float = (0.58 + stalk * 0.22 + (n - 0.5) * 0.12) * sh
			var g: float = (0.43 + stalk * 0.17 + (n - 0.5) * 0.10) * sh
			var b: float = (0.20 + stalk * 0.09 + (n - 0.5) * 0.06) * sh
			hmap[i] = stalk * 0.55 + fine * 0.22 + lv * 0.25 - (1.0 - lip) * 0.38
			var rv: int = clampi(int((0.88 + (1.0 - stalk) * 0.08) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 4.4, true), "rough": _make_tex(s, s, rgh)}


static func _gen_plaster_wall() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 5, 9, 43)
	var nf2: PackedFloat32Array = _build_noise_field(s, 16, 27, 17, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ro: int = y * s
		for x in range(s):
			var i: int = ro + x
			var o: int = i * 4
			var broad: float = nf1[i]
			var fine: float = nf2[i]
			var damp: float = clampf((v - 0.56 + (broad - 0.5) * 0.24) * 2.5, 0.0, 1.0)
			var r: float = 0.83 + broad * 0.09 + (fine - 0.5) * 0.04
			var g: float = 0.79 + broad * 0.10 + (fine - 0.5) * 0.04
			var b: float = 0.70 + broad * 0.10 + (fine - 0.5) * 0.04
			if damp > 0.0:
				r = lerpf(r, 0.50, damp * 0.48)
				g = lerpf(g, 0.52, damp * 0.42)
				b = lerpf(b, 0.41, damp * 0.50)

			hmap[i] = 0.5 + (broad - 0.5) * 0.22 + (fine - 0.5) * 0.24
			var rv: int = clampi(int((0.86 + (fine - 0.5) * 0.08 - damp * 0.12) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 1.5, true), "rough": _make_tex(s, s, rgh)}


static func _gen_brick_well() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 10, 17, 53, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var ry: float = float(y) * inv_s * 10.0
		var row_i: int = int(ry)
		var lv: float = ry - float(row_i)
		var ev: float = clampf((minf(lv, 1.0 - lv) - 0.05) * 10.0, 0.0, 1.0)
		var shift: float = 0.5 if (row_i & 1) == 1 else 0.0
		var ro: int = y * s
		for x in range(s):
			var rx: float = float(x) * inv_s * 4.0 + shift
			var col_i: int = int(rx)
			var lu: float = rx - float(col_i)
			var i: int = ro + x
			var o: int = i * 4
			var eu: float = clampf((minf(lu, 1.0 - lu) - 0.025) * 20.0, 0.0, 1.0)
			var bmask: float = ev * eu
			var bh: float = _lut[((row_i * 13 + 7) & NOISE_MASK) * NOISE_SIZE + ((col_i * 17 + 5) & NOISE_MASK)]
			var gr: float = nf[i]
			var moss: float = clampf((gr - 0.62) * 3.8, 0.0, 1.0) * (1.0 - bmask * 0.7)

			var r: float = lerpf(0.56, 0.52 + bh * 0.19 + (gr - 0.5) * 0.10, bmask)
			var g: float = lerpf(0.54, 0.22 + bh * 0.10 + (gr - 0.5) * 0.06, bmask)
			var b: float = lerpf(0.49, 0.16 + bh * 0.08 + (gr - 0.5) * 0.05, bmask)
			if moss > 0.0:
				r = lerpf(r, 0.22, moss * 0.55)
				g = lerpf(g, 0.34, moss * 0.55)
				b = lerpf(b, 0.16, moss * 0.45)

			hmap[i] = bmask * 0.72 + gr * 0.28
			var rv: int = clampi(int(lerpf(0.95, 0.80, bmask) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 3.8, true), "rough": _make_tex(s, s, rgh)}


static func _gen_stone_foundation() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 12, 23, 39, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	var gc: int = 6
	var pts_x := PackedFloat32Array(); pts_x.resize(gc * gc)
	var pts_y := PackedFloat32Array(); pts_y.resize(gc * gc)
	var pts_t := PackedFloat32Array(); pts_t.resize(gc * gc)
	for cy in range(gc):
		for cx in range(gc):
			var idx: int = cy * gc + cx
			pts_x[idx] = (float(cx) + 0.16 + 0.68 * _hash(cx, cy, 401)) / float(gc)
			pts_y[idx] = (float(cy) + 0.16 + 0.68 * _hash(cx, cy, 409)) / float(gc)
			pts_t[idx] = _hash(cx, cy, 421)

	for y in range(s):
		var v: float = float(y) * inv_s
		var bcy: int = int(v * float(gc))
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var bcx: int = int(u * float(gc))
			var d1: float = 9.0
			var d2: float = 9.0
			var bt: float = 0.5
			for oy in range(-1, 2):
				var ncy: int = (bcy + oy + gc) % gc
				var prow: int = ncy * gc
				for ox in range(-1, 2):
					var ncx: int = (bcx + ox + gc) % gc
					var pidx: int = prow + ncx
					var dx: float = u - pts_x[pidx]
					var dy: float = v - pts_y[pidx]
					if dx > 0.5: dx -= 1.0
					elif dx < -0.5: dx += 1.0
					if dy > 0.5: dy -= 1.0
					elif dy < -0.5: dy += 1.0
					var dd: float = dx * dx + dy * dy * 1.15
					if dd < d1:
						d2 = d1; d1 = dd; bt = pts_t[pidx]
					elif dd < d2:
						d2 = dd

			var r1: float = sqrt(d1)
			var r2: float = sqrt(d2)
			var sm: float = clampf(((r2 - r1) - 0.014) * 30.0, 0.0, 1.0)
			var i: int = ro + x
			var o: int = i * 4
			var gr: float = nf[i]
			var dome: float = clampf(1.0 - r1 * 8.4, 0.0, 1.0)
			var facet: float = clampf((r2 - r1) * 9.5, 0.0, 1.0)
			var sh: float = 0.78 + dome * 0.18 + facet * 0.16
			# Volcanic gray-brown angular rock (Raung roadside boulders)
			var sr: float = (0.31 + bt * 0.16 + (gr - 0.5) * 0.12) * sh
			var sg: float = (0.29 + bt * 0.14 + (gr - 0.5) * 0.11) * sh
			var sb: float = (0.26 + bt * 0.11 + (gr - 0.5) * 0.09) * sh
			var r: float = lerpf(0.18, sr, sm)
			var g: float = lerpf(0.19, sg, sm)
			var b: float = lerpf(0.16, sb, sm)
			var moss: float = clampf((gr - 0.58) * 3.6, 0.0, 1.0) * lerpf(1.0, 0.45, sm)
			if moss > 0.0:
				r = lerpf(r, 0.19, moss * 0.65)
				g = lerpf(g, 0.30, moss * 0.65)
				b = lerpf(b, 0.13, moss * 0.58)

			hmap[i] = sm * (0.42 + dome * 0.30 + facet * 0.24) + gr * 0.20
			var rv: int = clampi(int(lerpf(0.95, 0.78, sm) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 5.0, true), "rough": _make_tex(s, s, rgh)}


static func _gen_wood_plank() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 4, 31, 11, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var py: float = float(y) * inv_s * 5.0
		var pid: int = int(py)
		var lv: float = py - float(pid)
		var p_tint: float = _hash(0, pid, 503)
		var p_off: float = _hash(3, pid, 509)
		var seam: float = minf(minf(lv, 1.0 - lv) * 18.0, 1.0)
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var gw: float = sin((lv * 18.0 + nf[i] * 3.1 + u * 2.0) * PI) * 0.5 + 0.5
			var ju: float = fposmod(u + p_off, 1.0)
			var mask: float = seam * minf(minf(ju, 1.0 - ju) * 65.0, 1.0)
			var sh: float = lerpf(0.32, 1.0, mask)
			var r: float = (0.44 + p_tint * 0.16 + (gw - 0.5) * 0.13) * sh
			var g: float = (0.27 + p_tint * 0.12 + (gw - 0.5) * 0.09) * sh
			var b: float = (0.14 + p_tint * 0.08 + (gw - 0.5) * 0.05) * sh

			hmap[i] = mask * (0.55 + gw * 0.30)
			var rv: int = clampi(int((0.66 + (1.0 - gw) * 0.16 + (1.0 - mask) * 0.14) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 3.0, true), "rough": _make_tex(s, s, rgh)}


static func _gen_dark_wood() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 5, 19, 47, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var py: float = float(y) * inv_s * 6.0
		var pid: int = int(py)
		var lv: float = py - float(pid)
		var p_tint: float = _hash(2, pid, 557)
		var seam: float = minf(minf(lv, 1.0 - lv) * 22.0, 1.0)
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var gw: float = sin((lv * 22.0 + nf[i] * 3.8 + u * 2.0) * PI) * 0.5 + 0.5
			var sh: float = lerpf(0.36, 1.0, seam)
			# Rich oiled dark teak (kayu jati tua)
			var r: float = (0.24 + p_tint * 0.09 + (gw - 0.5) * 0.09) * sh
			var g: float = (0.14 + p_tint * 0.06 + (gw - 0.5) * 0.05) * sh
			var b: float = (0.08 + p_tint * 0.03 + (gw - 0.5) * 0.03) * sh

			hmap[i] = seam * (0.58 + gw * 0.30)
			var rv: int = clampi(int((0.48 + (1.0 - gw) * 0.14 + (1.0 - seam) * 0.22) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.8, true), "rough": _make_tex(s, s, rgh)}


static func _gen_palm_bark() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 13, 37, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var n: float = nf[i]
			var ring_y: float = fposmod(v * 14.0 + (n - 0.5) * 0.42, 1.0)
			var ridge: float = clampf(sin(ring_y * PI), 0.0, 1.0)
			var crack: float = sin((u * 28.0 + n * 4.8) * TAU) * 0.5 + 0.5
			var moss_p: float = clampf((n - 0.56) * 3.4, 0.0, 1.0) * clampf(v * 1.4, 0.0, 1.0) * (1.0 - ridge * 0.55)
			var sh: float = 0.50 + ridge * 0.48 + (crack - 0.5) * 0.20
			var r: float = (0.31 + n * 0.10) * sh
			var g: float = (0.27 + n * 0.09) * sh
			var b: float = (0.22 + n * 0.07) * sh
			if moss_p > 0.0:
				r = lerpf(r, 0.17, moss_p * 0.62)
				g = lerpf(g, 0.27, moss_p * 0.62)
				b = lerpf(b, 0.12, moss_p * 0.55)

			hmap[i] = ridge * 0.66 + crack * 0.20 + n * 0.14
			var rv: int = clampi(int((0.90 - ridge * 0.08 + (1.0 - crack) * 0.08) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 4.6, true), "rough": _make_tex(s, s, rgh)}


static func _gen_tree_bark() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 6, 41, 23, false)
	var nf2: PackedFloat32Array = _build_noise_field(s, 18, 9, 57, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var n1: float = nf1[i]
			var n2: float = nf2[i]
			var furrow: float = sin((u * 14.0 + n1 * 1.55 + sin(v * TAU) * 0.25) * TAU) * 0.5 + 0.5
			furrow = furrow * furrow
			var moss: float = clampf((n1 - 0.50) * 3.0, 0.0, 1.0) * (1.0 - furrow * 0.62) * (0.45 + v * 0.65)
			var sh: float = 0.42 + furrow * 0.62 + (n2 - 0.5) * 0.16
			# Raung dark gray-brown deeply fissured tropical bark
			var r: float = (0.24 + n2 * 0.08) * sh
			var g: float = (0.20 + n2 * 0.07) * sh
			var b: float = (0.16 + n2 * 0.05) * sh
			if moss > 0.0:
				r = lerpf(r, 0.16, moss * 0.68)
				g = lerpf(g, 0.28, moss * 0.68)
				b = lerpf(b, 0.12, moss * 0.56)

			hmap[i] = furrow * 0.74 + n2 * 0.26
			var rv: int = clampi(int((0.93 - furrow * 0.09) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 5.2, true), "rough": _make_tex(s, s, rgh)}


static func _gen_concrete() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 6, 3, 49)
	var nf2: PackedFloat32Array = _build_noise_field(s, 20, 29, 11, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)

	for i in range(s * s):
		var o: int = i * 4
		var b1: float = nf1[i]
		var b2: float = nf2[i]
		var moss: float = clampf((b1 - 0.68) * 3.4, 0.0, 1.0)
		var base: float = 0.54 + (b1 - 0.5) * 0.16 + (b2 - 0.5) * 0.12
		var r: float = base
		var g: float = base + 0.005
		var b: float = base - 0.015
		if moss > 0.0:
			r = lerpf(r, 0.30, moss * 0.42)
			g = lerpf(g, 0.38, moss * 0.42)
			b = lerpf(b, 0.24, moss * 0.38)
		hmap[i] = 0.5 + (b1 - 0.5) * 0.32 + (b2 - 0.5) * 0.42
		var rv: int = clampi(int((0.86 + (b2 - 0.5) * 0.12) * 255.0), 0, 255)
		col[o] = clampi(int(r * 255.0), 0, 255)
		col[o + 1] = clampi(int(g * 255.0), 0, 255)
		col[o + 2] = clampi(int(b * 255.0), 0, 255)
		col[o + 3] = 255
		rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.6, true), "rough": _make_tex(s, s, rgh)}


static func _gen_corrugated_metal() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 10, 5, 19, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var rib: float = sin(v * 18.0 * TAU) * 0.5 + 0.5
		var slat: float = minf(fposmod(v * 18.0, 1.0) * 14.0, 1.0)
		var ro: int = y * s
		for x in range(s):
			var i: int = ro + x
			var o: int = i * 4
			var n: float = nf[i]
			var rust: float = clampf((n - 0.72) * 3.5, 0.0, 1.0)
			var sh: float = (0.70 + rib * 0.36) * lerpf(0.75, 1.0, slat)
			var r: float = (0.56 + (n - 0.5) * 0.09) * sh
			var g: float = (0.59 + (n - 0.5) * 0.09) * sh
			var b: float = (0.62 + (n - 0.5) * 0.09) * sh
			if rust > 0.0:
				r = lerpf(r, 0.44, rust * 0.45)
				g = lerpf(g, 0.25, rust * 0.45)
				b = lerpf(b, 0.14, rust * 0.45)
			hmap[i] = rib * 0.80 + n * 0.12 - (1.0 - slat) * 0.25
			var rv: int = clampi(int((0.40 + (1.0 - rib) * 0.12 + rust * 0.35) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 4.5, true), "rough": _make_tex(s, s, rgh)}


static func _gen_mushola_dome() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 17, 7, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var dv: float = v * 10.0
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var du: float = u * 10.0
			var i: int = ro + x
			var o: int = i * 4
			# Diamond ceramic mosque dome tile pattern
			var a: float = fposmod(du + dv, 1.0)
			var b_t: float = fposmod(du - dv + 10.0, 1.0)
			var seam: float = minf(minf(minf(a, 1.0 - a), minf(b_t, 1.0 - b_t)) * 18.0, 1.0)
			var tid_x: int = int(floor(du + dv))
			var tid_y: int = int(floor(du - dv + 10.0))
			var tv: float = _lut[(tid_y & NOISE_MASK) * NOISE_SIZE + (tid_x & NOISE_MASK)]
			var n: float = nf[i]
			var is_gold: bool = (tid_x + tid_y) % 4 == 0 and tv > 0.62

			var r: float = lerpf(0.08, 0.06 + tv * 0.06, seam)
			var g: float = lerpf(0.24, 0.36 + tv * 0.16 + (n - 0.5) * 0.06, seam)
			var b: float = lerpf(0.16, 0.22 + tv * 0.10, seam)
			if is_gold and seam > 0.5:
				r = 0.78; g = 0.68; b = 0.24
			if seam < 0.35:
				r = 0.62; g = 0.58; b = 0.34 # subtle warm gold-tinted grout

			hmap[i] = seam * 0.75 + n * 0.12
			var rv: int = clampi(int(lerpf(0.68, 0.26, seam) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.8, true), "rough": _make_tex(s, s, rgh)}


static func _gen_wrought_iron() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 14, 31, 41, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)

	for i in range(s * s):
		var o: int = i * 4
		var n: float = nf[i]
		var rust: float = clampf((n - 0.70) * 3.8, 0.0, 1.0)
		var base: float = 0.14 + (n - 0.5) * 0.07
		var r: float = base + rust * 0.22
		var g: float = base + rust * 0.08
		var b: float = base + 0.015
		hmap[i] = 0.5 + (n - 0.5) * 0.65
		var rv: int = clampi(int((0.52 + rust * 0.34 + (n - 0.5) * 0.10) * 255.0), 0, 255)
		col[o] = clampi(int(r * 255.0), 0, 255)
		col[o + 1] = clampi(int(g * 255.0), 0, 255)
		col[o + 2] = clampi(int(b * 255.0), 0, 255)
		col[o + 3] = 255
		rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.2, true), "rough": _make_tex(s, s, rgh)}


static func _gen_bamboo() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 5, 61, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var sx: float = u * 4.0
			var sid: int = int(sx)
			var lu: float = sx - float(sid)
			var i: int = ro + x
			var o: int = i * 4
			var st: float = _hash(sid, 1, 601)
			var noff: float = _hash(sid, 7, 607) * 0.8
			var rnd: float = sin(lu * PI)
			var ny: float = fposmod(v * 3.0 + noff, 1.0)
			var nd1: float = (ny - 0.5) / 0.045
			var nring: float = exp(-nd1 * nd1)
			var fib: float = nf[i]

			var r: float = (0.58 + st * 0.16) * (0.64 + rnd * 0.42) + (fib - 0.5) * 0.05
			var g: float = (0.54 + st * 0.15) * (0.64 + rnd * 0.42) + (fib - 0.5) * 0.05
			var b: float = (0.26 + st * 0.11) * (0.62 + rnd * 0.42) + (fib - 0.5) * 0.04
			if nring > 0.02:
				r = lerpf(r, 0.36, nring * 0.72)
				g = lerpf(g, 0.28, nring * 0.72)
				b = lerpf(b, 0.15, nring * 0.72)

			hmap[i] = rnd * 0.65 + nring * 0.28 + fib * 0.08
			var rv: int = clampi(int((0.46 + nring * 0.28) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 3.6, true), "rough": _make_tex(s, s, rgh)}


static func _gen_water_normal() -> ImageTexture:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 43, 21, false)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var w1: float = sin((u * 4.0 + v * 2.0) * TAU) * 0.24
			var w2: float = sin((u * -3.0 + v * 5.0) * TAU + 1.2) * 0.18
			var w3: float = sin((u * 7.0 - v * 6.0) * TAU + 2.5) * 0.11
			hmap[i] = 0.5 + w1 + w2 + w3 + (nf[i] - 0.5) * 0.65

	return _sobel_normal_tex(hmap, s, s, 2.9, true)


static func _gen_soil_tilled() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 14, 15, 49, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ro: int = y * s
		for x in range(s):
			var i: int = ro + x
			var o: int = i * 4
			var gr: float = nf[i]
			var fur: float = sin((v * 8.0 + (gr - 0.5) * 0.12) * TAU) * 0.5 + 0.5
			var sh: float = 0.62 + fur * 0.50
			var r: float = (0.29 + (gr - 0.5) * 0.10) * sh
			var g: float = (0.20 + (gr - 0.5) * 0.08) * sh
			var b: float = (0.12 + (gr - 0.5) * 0.05) * sh

			hmap[i] = fur * 0.64 + gr * 0.36
			var rv: int = clampi(int((0.90 - (1.0 - fur) * 0.16) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 3.8, true), "rough": _make_tex(s, s, rgh)}


static func _gen_pitch_soccer() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 14, 7, 19, false)
	var col := PackedByteArray(); col.resize(s * s * 4)
	var rgh := PackedByteArray(); rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array(); hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var dv: float = v - 0.5
		var in_y: bool = v >= 0.055 and v <= 0.945
		var top_or_bot: bool = absf(v - 0.055) < 0.014 or absf(v - 0.945) < 0.014
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var stripe: float = 1.0 if (int(u * 10.0) & 1) == 0 else 0.0
			var gr: float = nf[i]
			var r: float = 0.17 + stripe * 0.07 + (gr - 0.5) * 0.06
			var g: float = 0.44 + stripe * 0.10 + (gr - 0.5) * 0.07
			var b: float = 0.13 + stripe * 0.05 + (gr - 0.5) * 0.04

			var dcx: float = (u - 0.5) * 1.45
			var dc: float = sqrt(dcx * dcx + dv * dv)
			var dlx: float = (u - 0.08) * 1.45
			var drx: float = (u - 0.92) * 1.45
			var dl: float = dlx * dlx + dv * dv
			var dr: float = drx * drx + dv * dv
			var wear: float = maxf(exp(-dc * dc * 220.0) * 0.34, maxf(exp(-dl * 140.0), exp(-dr * 140.0)) * 0.50)
			if wear > 0.02:
				r = lerpf(r, 0.56, wear)
				g = lerpf(g, 0.44, wear)
				b = lerpf(b, 0.27, wear)

			var line: bool = false
			if u >= 0.045 and u <= 0.955 and in_y:
				if top_or_bot or absf(u - 0.045) < 0.011 or absf(u - 0.955) < 0.011 or absf(u - 0.5) < 0.010:
					line = true
				elif absf(dc - 0.16) < 0.013 or dc < 0.022:
					line = true
				elif v >= 0.24 and v <= 0.76 and ((u <= 0.185 and (absf(u - 0.185) < 0.011 or absf(v - 0.24) < 0.014 or absf(v - 0.76) < 0.014)) or (u >= 0.815 and (absf(u - 0.815) < 0.011 or absf(v - 0.24) < 0.014 or absf(v - 0.76) < 0.014))):
					line = true
				elif v >= 0.36 and v <= 0.64 and ((u <= 0.105 and (absf(u - 0.105) < 0.011 or absf(v - 0.36) < 0.014 or absf(v - 0.64) < 0.014)) or (u >= 0.895 and (absf(u - 0.895) < 0.011 or absf(v - 0.36) < 0.014 or absf(v - 0.64) < 0.014))):
					line = true

			if line:
				r = 0.93; g = 0.94; b = 0.90

			hmap[i] = 0.45 + gr * 0.35 - wear * 0.12 + (0.06 if line else 0.0)
			var rv: int = clampi(int((0.84 + (0.08 if line else 0.0)) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv; rgh[o + 1] = rv; rgh[o + 2] = rv; rgh[o + 3] = 255

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 1.8, false), "rough": _make_tex(s, s, rgh)}


# ── Alpha-scissor foliage cards (256x256 RGBA, mipmap bleed color filled!) ──

static func _init_card_buffers(s: int, bleed_r: int, bleed_g: int, bleed_b: int) -> Dictionary:
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
	hmap.fill(0.25)
	for i in range(s * s):
		var o: int = i * 4
		col[o] = bleed_r
		col[o + 1] = bleed_g
		col[o + 2] = bleed_b
		col[o + 3] = 0
	return {"col": col, "hmap": hmap}


static func _plot_leaf_ellipse(
	col: PackedByteArray,
	hmap: PackedFloat32Array,
	s: int,
	cx: float,
	cy: float,
	rx: float,
	ry: float,
	ang: float,
	cr: float,
	cg: float,
	cb: float,
	pointy: float = 0.35
) -> void:
	var ca: float = cos(ang)
	var sa: float = sin(ang)
	var pad: int = int(ceil(maxf(rx, ry))) + 2
	var x0: int = maxi(0, int(cx) - pad)
	var x1: int = mini(s - 1, int(cx) + pad)
	var y0: int = maxi(0, int(cy) - pad)
	var y1: int = mini(s - 1, int(cy) + pad)
	var inv_rx: float = 1.0 / maxf(rx, 0.5)
	var inv_ry: float = 1.0 / maxf(ry, 0.5)

	for py in range(y0, y1 + 1):
		var dy: float = float(py) - cy
		var ro: int = py * s
		for px in range(x0, x1 + 1):
			var dx: float = float(px) - cx
			var lx: float = (dx * ca + dy * sa) * inv_rx
			var ly: float = (-dx * sa + dy * ca) * inv_ry
			if absf(ly) > 1.0:
				continue
			# Pointed leaf silhouette narrowing toward tip (+ly) & stem (-ly)
			var width_scale: float = maxf(0.05, 1.0 - pointy * absf(ly))
			var ax: float = lx / width_scale
			var d2: float = ax * ax + ly * ly
			if d2 > 1.0:
				continue
			var idx: int = ro + px
			var o: int = idx * 4
			# Midrib highlight & subtle tip brightening
			var midrib: float = exp(-ax * ax * 36.0) * 0.16
			var shade: float = 0.78 + (1.0 - d2) * 0.24 + ly * 0.10 + midrib
			col[o] = clampi(int(cr * shade * 255.0), 0, 255)
			col[o + 1] = clampi(int(cg * shade * 255.0), 0, 255)
			col[o + 2] = clampi(int(cb * shade * 255.0), 0, 255)
			col[o + 3] = 255
			hmap[idx] = maxf(hmap[idx], 0.45 + (1.0 - d2) * 0.35 + midrib * 0.4)


static func _gen_palm_frond() -> Dictionary:
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 48, 86, 26)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	# Central rachis stem (bottom v=1 -> top tip v=0.04)
	for py in range(10, s):
		var t: float = float(s - py) / fs
		var hw: float = lerpf(4.2, 0.9, t)
		var cx: float = fs * 0.5 + sin(t * PI) * 2.0
		for px in range(maxi(0, int(cx - hw)), mini(s, int(cx + hw + 1.0))):
			var idx: int = py * s + px
			var o: int = idx * 4
			col[o] = 108; col[o + 1] = 126; col[o + 2] = 44; col[o + 3] = 255
			hmap[idx] = 0.85

	# 32 pairs of tapering pinnate palm leaflets
	var pairs: int = 32
	for pi in range(pairs):
		var t: float = float(pi) / float(pairs - 1) # 0=base, 1=tip
		var py: float = lerpf(fs * 0.93, fs * 0.06, t)
		var env: float = sin(pow(t, 0.72) * PI)
		var leaflet_len: float = lerpf(24.0, 114.0, env) * (0.92 + _hash(pi, 3, 701) * 0.14)
		var lw: float = lerpf(3.2, 5.4, env)
		for side in [-1.0, 1.0]:
			var tilt: float = side * lerpf(1.12, 0.42, t) + (_hash(pi, int(side + 2.0), 709) - 0.5) * 0.10
			var dx: float = sin(tilt) * leaflet_len * 0.50
			var dy: float = -cos(tilt) * leaflet_len * 0.50
			var tint: float = 0.84 + t * 0.24 + (_hash(pi, int(side + 5.0), 719) - 0.5) * 0.12
			_plot_leaf_ellipse(
				col, hmap, s,
				fs * 0.5 + dx, py + dy,
				lw, leaflet_len * 0.54,
				tilt,
				0.20 * tint, 0.45 * tint, 0.13 * tint, 0.65
			)

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.2, false)}


static func _gen_foliage_cluster() -> Dictionary:
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 38, 62, 22)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	# Forked dark woody twigs supporting the leaf spray
	for k in range(6):
		var a: float = -1.18 + float(k) * 0.47
		var lmax: int = 92
		for d in range(lmax):
			var px: int = clampi(int(fs * 0.5 + sin(a) * float(d)), 0, s - 1)
			var py: int = clampi(int(fs * 0.86 - cos(a) * float(d)), 0, s - 1)
			var idx: int = py * s + px
			var o: int = idx * 4
			col[o] = 62; col[o + 1] = 48; col[o + 2] = 30; col[o + 3] = 255
			hmap[idx] = 0.58

	# Two passes: deep forest emerald interior + crisp sunlit olive individual leaves with airy gaps
	for pass_i in range(2):
		var count: int = 34 if pass_i == 0 else 42
		for li in range(count):
			var seed_k: int = li + pass_i * 130
			var rad: float = (0.10 + 0.34 * sqrt(_hash(seed_k, 1, 809))) * fs
			var theta: float = _hash(seed_k, 2, 811) * TAU
			var cx: float = fs * 0.5 + cos(theta) * rad
			var cy: float = fs * 0.48 + sin(theta) * rad * 0.90
			var rx: float = lerpf(8.5, 13.8, _hash(seed_k, 3, 821))
			var ry: float = rx * lerpf(1.75, 2.35, _hash(seed_k, 4, 823))
			var ang: float = theta + PI * 0.5 + (_hash(seed_k, 5, 827) - 0.5) * 1.25
			var v_sun: float = 0.68 if pass_i == 0 else (1.00 + _hash(seed_k, 6, 829) * 0.28)
			var warm_shift: float = _hash(seed_k, 10, 863)
			var cr: float = lerpf(0.14, 0.26, warm_shift) * v_sun
			var cg: float = lerpf(0.28, 0.39, warm_shift) * v_sun
			var cb: float = lerpf(0.09, 0.13, warm_shift) * v_sun
			_plot_leaf_ellipse(col, hmap, s, cx, cy, rx, ry, ang, cr, cg, cb, 0.62)

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 3.2, false)}


static func _gen_banana_leaf() -> Dictionary:
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 48, 76, 30)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	# Characteristic wind splits on left/right edges
	var tear_vs: Array[float] = [0.22, 0.37, 0.51, 0.66, 0.79]
	var tear_sides: Array[float] = [-1.0, 1.0, -1.0, 1.0, -1.0]

	for py in range(8, s - 6):
		var v: float = float(py) / fs # 0=tip, 1=base
		var env: float = sin(pow(clampf((v - 0.03) / 0.93, 0.0, 1.0), 0.78) * PI)
		var half_w: float = env * fs * 0.36
		if half_w < 1.5:
			continue
		var ro: int = py * s
		for px in range(maxi(0, int(fs * 0.5 - half_w)), mini(s, int(fs * 0.5 + half_w + 1.0))):
			var dx: float = float(px) - fs * 0.5
			var adx: float = absf(dx)
			var u_rel: float = adx / half_w

			# Cut authentic narrow wind tears partway in from edge
			var cut: bool = false
			for ti in range(tear_vs.size()):
				if dx * tear_sides[ti] > 0.0 and u_rel > 0.24:
					var tv: float = tear_vs[ti] + (u_rel - 0.24) * 0.055
					if absf(v - tv) < 0.011:
						cut = true
						break
			if cut:
				continue

			var midrib: float = exp(-(adx * adx) / 14.0)
			var lat_vein: float = sin((v * 58.0 - u_rel * 4.5) * TAU) * 0.5 + 0.5
			var idx: int = ro + px
			var o: int = idx * 4
			# Mature tropical olive-green (less neon lime, harmonizes with Raung forest)
			var r: float = lerpf(0.17, 0.41, midrib) + (lat_vein - 0.5) * 0.035 + (1.0 - v) * 0.04
			var g: float = lerpf(0.32, 0.51, midrib) + (lat_vein - 0.5) * 0.045 + (1.0 - v) * 0.04
			var b_c: float = lerpf(0.12, 0.21, midrib)
			var edge_ao: float = 0.88 + (1.0 - u_rel * u_rel) * 0.14
			col[o] = clampi(int(r * edge_ao * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * edge_ao * 255.0), 0, 255)
			col[o + 2] = clampi(int(b_c * edge_ao * 255.0), 0, 255)
			col[o + 3] = 255
			hmap[idx] = 0.50 + midrib * 0.35 + lat_vein * 0.08 - u_rel * 0.12

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.5, false)}


static func _gen_bamboo_leaf() -> Dictionary:
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 46, 86, 28)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	# 5 delicate arching bamboo twigs fanning out
	var twig_angs: Array[float] = [-0.65, -0.32, 0.0, 0.30, 0.62]
	for ti in range(twig_angs.size()):
		var ta: float = twig_angs[ti]
		for d in range(140):
			var t: float = float(d) / 140.0
			var curve: float = t * t * 0.35 * signf(ta)
			var px: int = clampi(int(fs * 0.5 + sin(ta + curve) * float(d)), 0, s - 1)
			var py: int = clampi(int(fs * 0.90 - cos(ta + curve) * float(d)), 0, s - 1)
			var idx: int = py * s + px
			var o: int = idx * 4
			col[o] = 92; col[o + 1] = 104; col[o + 2] = 44; col[o + 3] = 255
			hmap[idx] = 0.62

		# Slender lance-shaped leaves clustered along each twig
		for li in range(9):
			var lt: float = 0.32 + float(li) * 0.082
			var dist: float = lt * 138.0
			var curve: float = lt * lt * 0.35 * signf(ta)
			var ox: float = fs * 0.5 + sin(ta + curve) * dist
			var oy: float = fs * 0.90 - cos(ta + curve) * dist
			var side: float = -1.0 if (li & 1) == 0 else 1.0
			var lang: float = ta + side * (0.65 + _hash(ti, li, 907) * 0.45)
			var llen: float = lerpf(32.0, 56.0, _hash(ti + 9, li, 911))
			var tint: float = 0.86 + lt * 0.24
			_plot_leaf_ellipse(
				col, hmap, s,
				ox + sin(lang) * llen * 0.42,
				oy - cos(lang) * llen * 0.42,
				5.8, llen * 0.52,
				lang,
				0.21 * tint, 0.44 * tint, 0.14 * tint, 0.68
			)

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 1.9, false)}


static func _gen_grass_blade() -> Dictionary:
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 48, 66, 22)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	var count: int = 38
	for bi in range(count):
		var base_x: float = lerpf(fs * 0.14, fs * 0.86, _hash(bi, 1, 941))
		var h_px: float = lerpf(fs * 0.40, fs * 0.88, _hash(bi, 2, 947))
		var lean: float = (_hash(bi, 3, 953) - 0.5) * 92.0
		var w0: float = lerpf(2.2, 4.2, _hash(bi, 4, 967))
		var tint: float = 0.78 + _hash(bi, 5, 971) * 0.32
		var is_dry: bool = _hash(bi, 6, 977) > 0.78
		var steps: int = int(h_px)
		for st_i in range(steps):
			var t: float = float(st_i) / maxf(float(steps - 1), 1.0)
			var cx: float = base_x + lean * t * t
			var cy: float = fs - 1.0 - float(st_i)
			var hw: float = maxf(0.55, w0 * (1.0 - t * 0.90))
			var py: int = int(cy)
			if py < 0 or py >= s:
				continue
			var cr: int
			var cg: int
			var cb: int
			if is_dry:
				cr = clampi(int(lerpf(0.24, 0.58, t) * tint * 255.0), 0, 255)
				cg = clampi(int(lerpf(0.22, 0.46, t) * tint * 255.0), 0, 255)
				cb = clampi(int(lerpf(0.08, 0.16, t) * tint * 255.0), 0, 255)
			else:
				cr = clampi(int(lerpf(0.11, 0.31, t) * tint * 255.0), 0, 255)
				cg = clampi(int(lerpf(0.19, 0.42, t) * tint * 255.0), 0, 255)
				cb = clampi(int(lerpf(0.06, 0.12, t) * tint * 255.0), 0, 255)
			var ro: int = py * s
			for px in range(maxi(0, int(cx - hw)), mini(s, int(cx + hw + 1.0))):
				var idx: int = ro + px
				var o: int = idx * 4
				col[o] = cr; col[o + 1] = cg; col[o + 2] = cb; col[o + 3] = 255
				hmap[idx] = 0.35 + t * 0.48

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.2, false)}


static func _gen_fern_frond() -> Dictionary:
	# Raung roadside tropical pinnate fern frond (17 pairs of tapering pointed leaflets)
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 36, 68, 22)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	# Gently curving central rachis stem (base v=1 -> apex v=0.04)
	for py in range(10, s):
		var t: float = float(s - py) / fs
		var hw: float = lerpf(3.2, 0.7, t)
		var cx: float = fs * 0.5 + sin(t * PI) * 5.0
		for px in range(maxi(0, int(cx - hw)), mini(s, int(cx + hw + 1.0))):
			var idx: int = py * s + px
			var o: int = idx * 4
			col[o] = 54; col[o + 1] = 84; col[o + 2] = 32; col[o + 3] = 255
			hmap[idx] = 0.86

	var pairs: int = 17
	for pi in range(pairs):
		var t: float = float(pi) / float(pairs - 1)
		var py: float = lerpf(fs * 0.90, fs * 0.08, t)
		var cx_stem: float = fs * 0.5 + sin(t * PI) * 5.0
		var env: float = sin(pow(t, 0.62) * PI * 0.92 + 0.12)
		var pinna_len: float = lerpf(22.0, 96.0, env) * (0.94 + _hash(pi, 3, 1021) * 0.12)
		var pw: float = lerpf(4.8, 10.2, env)
		for side in [-1.0, 1.0]:
			var tilt: float = side * lerpf(1.22, 0.44, t) + (_hash(pi, int(side + 2.0), 1031) - 0.5) * 0.06
			var dx: float = sin(tilt) * pinna_len * 0.48
			var dy: float = -cos(tilt) * pinna_len * 0.48
			var tint: float = 0.82 + t * 0.28 + (_hash(pi, int(side + 5.0), 1033) - 0.5) * 0.10
			_plot_leaf_ellipse(
				col, hmap, s,
				cx_stem + dx, py + dy,
				pw, pinna_len * 0.54,
				tilt,
				0.18 * tint, 0.37 * tint, 0.11 * tint, 0.66
			)
			# Subtle serrated sub-lobes along larger lower/middle pinnae
			if env > 0.55:
				for sub in [0.35, 0.62]:
					var sx: float = cx_stem + sin(tilt) * pinna_len * sub
					var sy: float = py - cos(tilt) * pinna_len * sub
					_plot_leaf_ellipse(
						col, hmap, s,
						sx, sy,
						pw * 0.88, pinna_len * 0.20,
						tilt + side * 0.28,
						0.22 * tint, 0.42 * tint, 0.13 * tint, 0.55
					)

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.8, false)}


static func _gen_tussock_grass() -> Dictionary:
	# Rinjani warm golden-straw / amber-ochre dry alang-alang tussock grass clump
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 148, 122, 62)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	var count: int = 30
	for bi in range(count):
		var base_x: float = lerpf(fs * 0.28, fs * 0.72, _hash(bi, 1, 1103))
		var h_px: float = lerpf(fs * 0.52, fs * 0.94, _hash(bi, 2, 1109))
		var fan: float = (base_x - fs * 0.5) * 2.1 + (_hash(bi, 3, 1117) - 0.5) * 68.0
		var w0: float = lerpf(2.8, 5.2, _hash(bi, 4, 1123))
		var tint: float = 0.84 + _hash(bi, 5, 1129) * 0.28
		var steps: int = int(h_px)
		for st_i in range(steps):
			var t: float = float(st_i) / maxf(float(steps - 1), 1.0)
			var cx: float = base_x + fan * t * t
			var cy: float = fs - 1.0 - float(st_i) + fan * fan * t * t * t * 0.0022
			var hw: float = maxf(0.55, w0 * (1.0 - t * 0.88))
			var py: int = int(cy)
			if py < 0 or py >= s:
				continue
			# Dark olive-brown root -> muted golden straw mid -> warm amber-ochre wispy tip
			var r: float = lerpf(0.27, 0.79, pow(t, 0.65)) * tint
			var g: float = lerpf(0.24, 0.64, t) * tint
			var bl: float = lerpf(0.11, 0.30, t * t) * tint
			var cr: int = clampi(int(r * 255.0), 0, 255)
			var cg: int = clampi(int(g * 255.0), 0, 255)
			var cb: int = clampi(int(bl * 255.0), 0, 255)
			var ro: int = py * s
			for px in range(maxi(0, int(cx - hw)), mini(s, int(cx + hw + 1.0))):
				var idx: int = ro + px
				var o: int = idx * 4
				col[o] = cr; col[o + 1] = cg; col[o + 2] = cb; col[o + 3] = 255
				hmap[idx] = 0.34 + t * 0.52

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.3, false)}


static func _gen_rice_stalk() -> Dictionary:
	var s: int = TEX_SIZE
	var b: Dictionary = _init_card_buffers(s, 72, 108, 30)
	var col: PackedByteArray = b["col"]
	var hmap: PackedFloat32Array = b["hmap"]
	var fs: float = float(s)

	var stalks: int = 18
	for si in range(stalks):
		var base_x: float = lerpf(fs * 0.22, fs * 0.78, _hash(si, 1, 983))
		var h_px: float = lerpf(fs * 0.62, fs * 0.92, _hash(si, 2, 991))
		var lean: float = (_hash(si, 3, 997) - 0.5) * 108.0
		var steps: int = int(h_px)
		for st_i in range(steps):
			var t: float = float(st_i) / maxf(float(steps - 1), 1.0)
			var cx: float = base_x + lean * t * t
			var cy: float = fs - 1.0 - float(st_i)
			var py: int = int(cy)
			if py < 0 or py >= s:
				continue
			var hw: float = lerpf(2.8, 1.1, t)
			var ro: int = py * s
			var cr: int = clampi(int(lerpf(0.18, 0.74, t * t) * 255.0), 0, 255)
			var cg: int = clampi(int(lerpf(0.42, 0.68, t) * 255.0), 0, 255)
			var cb: int = clampi(int(lerpf(0.11, 0.16, t) * 255.0), 0, 255)
			for px in range(maxi(0, int(cx - hw)), mini(s, int(cx + hw + 1.0))):
				var idx: int = ro + px
				var o: int = idx * 4
				col[o] = cr; col[o + 1] = cg; col[o + 2] = cb; col[o + 3] = 255
				hmap[idx] = 0.48 + t * 0.25

		# Drooping golden rice grain panicle cluster at tip
		var tx: float = base_x + lean
		var ty: float = fs - h_px
		for gi in range(6):
			var gt: float = float(gi) / 5.0
			var gx: float = tx + signf(lean + 0.01) * gt * 18.0
			var gy: float = ty + gt * gt * 22.0
			_plot_leaf_ellipse(col, hmap, s, gx, gy, 3.8, 6.2, 0.35 * signf(lean + 0.01), 0.86, 0.74, 0.22, 0.45)

	return {"albedo": _make_tex(s, s, col), "normal": _sobel_normal_tex(hmap, s, s, 2.0, false)}


# ── Signboard generator with crisp 5x7 bitmap typography ─────────────────────

static func _fill_rect(buf: PackedByteArray, hmap: PackedFloat32Array, w: int, h: int, x0: int, y0: int, rw: int, rh: int, rb: int, gb: int, bb: int, hv: float) -> void:
	var xe: int = mini(x0 + rw, w)
	var ye: int = mini(y0 + rh, h)
	var xs: int = maxi(x0, 0)
	var ys: int = maxi(y0, 0)
	for py in range(ys, ye):
		var ro: int = py * w
		for px in range(xs, xe):
			var idx: int = ro + px
			var o: int = idx * 4
			buf[o] = rb; buf[o + 1] = gb; buf[o + 2] = bb; buf[o + 3] = 255
			hmap[idx] = hv


static func _draw_text(
	buf: PackedByteArray,
	hmap: PackedFloat32Array,
	w: int,
	h: int,
	text: String,
	cy: int,
	scale: int,
	fg: Color,
	shadow_col: Color,
	letter_gap: int = 1
) -> void:
	var upper: String = text.to_upper()
	var step_x: int = (5 + letter_gap) * scale
	var total_w: int = upper.length() * step_x - letter_gap * scale
	var start_x: int = (w - total_w) / 2
	var start_y: int = cy - (7 * scale) / 2
	var sh_off: int = maxi(2, scale / 2)

	var sr: int = clampi(int(shadow_col.r * 255.0), 0, 255)
	var sg: int = clampi(int(shadow_col.g * 255.0), 0, 255)
	var sb: int = clampi(int(shadow_col.b * 255.0), 0, 255)
	var fr: int = clampi(int(fg.r * 255.0), 0, 255)
	var fg_b: int = clampi(int(fg.g * 255.0), 0, 255)
	var fb: int = clampi(int(fg.b * 255.0), 0, 255)

	for ci in range(upper.length()):
		var ch: String = upper.substr(ci, 1)
		if not FONT_5X7.has(ch):
			continue
		var rows: Array = FONT_5X7[ch]
		var gx: int = start_x + ci * step_x
		for ry in range(7):
			var bits: int = int(rows[ry])
			for rx in range(5):
				if (bits & (1 << (4 - rx))) != 0:
					_fill_rect(buf, hmap, w, h, gx + rx * scale + sh_off, start_y + ry * scale + sh_off, scale, scale, sr, sg, sb, 0.45)

	for ci in range(upper.length()):
		var ch: String = upper.substr(ci, 1)
		if not FONT_5X7.has(ch):
			continue
		var rows: Array = FONT_5X7[ch]
		var gx: int = start_x + ci * step_x
		for ry in range(7):
			var bits: int = int(rows[ry])
			for rx in range(5):
				if (bits & (1 << (4 - rx))) != 0:
					_fill_rect(buf, hmap, w, h, gx + rx * scale, start_y + ry * scale, scale, scale, fr, fg_b, fb, 0.90)


static func _gen_sign(
	text: String,
	bg_top: Color,
	bg_bot: Color,
	border_col: Color,
	text_col: Color,
	shadow_col: Color,
	w: int = SIGN_W,
	h: int = SIGN_H,
	scale: int = 8,
	wood_grain: bool = false,
	accent_top: Color = Color(0, 0, 0, 0),
	sub_text: String = "",
	sub_scale: int = 4
) -> Dictionary:
	var col := PackedByteArray(); col.resize(w * h * 4)
	var rgh := PackedByteArray(); rgh.resize(w * h * 4)
	var hmap := PackedFloat32Array(); hmap.resize(w * h)
	var br_in: Color = border_col.lightened(0.18)
	var has_acc: bool = accent_top.a > 0.01

	var b_r: int = clampi(int(border_col.r * 255.0), 0, 255)
	var b_g: int = clampi(int(border_col.g * 255.0), 0, 255)
	var b_b: int = clampi(int(border_col.b * 255.0), 0, 255)
	var bi_r: int = clampi(int(br_in.r * 255.0), 0, 255)
	var bi_g: int = clampi(int(br_in.g * 255.0), 0, 255)
	var bi_b: int = clampi(int(br_in.b * 255.0), 0, 255)
	var ac_r: int = clampi(int(accent_top.r * 255.0), 0, 255)
	var ac_g: int = clampi(int(accent_top.g * 255.0), 0, 255)
	var ac_b: int = clampi(int(accent_top.b * 255.0), 0, 255)

	for y in range(h):
		var v: float = float(y) / float(h)
		var base_r: float = lerpf(bg_top.r, bg_bot.r, v)
		var base_g: float = lerpf(bg_top.g, bg_bot.g, v)
		var base_b: float = lerpf(bg_top.b, bg_bot.b, v)
		var streak: float = sin(v * 82.0) * 0.05 if wood_grain else 0.0
		var cr: int = clampi(int((base_r + streak) * 255.0), 0, 255)
		var cg: int = clampi(int((base_g + streak * 0.8) * 255.0), 0, 255)
		var cb: int = clampi(int((base_b + streak * 0.5) * 255.0), 0, 255)
		var rv_row: int = 186 if wood_grain else 96
		var is_b1_y: bool = y < 10 or y >= h - 10
		var is_b2_y: bool = (not wood_grain) and (y < 18 or y >= h - 18)
		var is_acc_y: bool = has_acc and y >= 18 and y < 30
		var ro: int = y * w
		for x in range(w):
			var idx: int = ro + x
			var o: int = idx * 4
			if is_b1_y or x < 10 or x >= w - 10:
				col[o] = b_r; col[o + 1] = b_g; col[o + 2] = b_b; col[o + 3] = 255
				rgh[o] = 104; rgh[o + 1] = 104; rgh[o + 2] = 104; rgh[o + 3] = 255
				hmap[idx] = 0.78
			elif (not wood_grain) and (is_b2_y or x < 18 or x >= w - 18):
				col[o] = bi_r; col[o + 1] = bi_g; col[o + 2] = bi_b; col[o + 3] = 255
				rgh[o] = 108; rgh[o + 1] = 108; rgh[o + 2] = 108; rgh[o + 3] = 255
				hmap[idx] = 0.62
			elif is_acc_y:
				col[o] = ac_r; col[o + 1] = ac_g; col[o + 2] = ac_b; col[o + 3] = 255
				rgh[o] = 96; rgh[o + 1] = 96; rgh[o + 2] = 96; rgh[o + 3] = 255
				hmap[idx] = 0.58
			else:
				col[o] = cr; col[o + 1] = cg; col[o + 2] = cb; col[o + 3] = 255
				rgh[o] = rv_row; rgh[o + 1] = rv_row; rgh[o + 2] = rv_row; rgh[o + 3] = 255
				hmap[idx] = 0.50 + streak * 1.4

	if sub_text.is_empty():
		_draw_text(col, hmap, w, h, text, h / 2 + 2, scale, text_col, shadow_col)
	else:
		_draw_text(col, hmap, w, h, text, int(float(h) * 0.42), scale, text_col, shadow_col)
		_draw_text(col, hmap, w, h, sub_text, int(float(h) * 0.74), sub_scale, border_col.lightened(0.45), shadow_col)

	return {"albedo": _make_tex(w, h, col), "normal": _sobel_normal_tex(hmap, w, h, 2.2, false), "rough": _make_tex(w, h, rgh)}


# ── Public API ───────────────────────────────────────────────────────────────

## Generates raw ImageTexture maps for all PBR surfaces, signboards, and alpha-scissor foliage cards.
static func generate_textures() -> Dictionary:
	_ensure_lut()
	var out: Dictionary = {}
	var names: Array[String] = [
		"grass", "dirt_road", "roof_genteng", "roof_blue", "roof_green",
		"woven_bamboo", "thatched_roof", "plaster_wall", "brick_well",
		"stone_foundation", "wood_plank", "dark_wood", "palm_bark", "tree_bark",
		"concrete", "corrugated_metal", "mushola_dome", "wrought_iron",
		"bamboo", "soil_tilled", "pitch_soccer"
	]
	for nm in names:
		var pack: Dictionary
		match nm:
			"grass": pack = _gen_grass()
			"dirt_road": pack = _gen_dirt_road()
			"roof_genteng": pack = _gen_roof_genteng()
			"roof_blue": pack = _gen_roof_blue()
			"roof_green": pack = _gen_roof_green()
			"woven_bamboo": pack = _gen_woven_bamboo()
			"thatched_roof": pack = _gen_thatched_roof()
			"plaster_wall": pack = _gen_plaster_wall()
			"brick_well": pack = _gen_brick_well()
			"stone_foundation": pack = _gen_stone_foundation()
			"wood_plank": pack = _gen_wood_plank()
			"dark_wood": pack = _gen_dark_wood()
			"palm_bark": pack = _gen_palm_bark()
			"tree_bark": pack = _gen_tree_bark()
			"concrete": pack = _gen_concrete()
			"corrugated_metal": pack = _gen_corrugated_metal()
			"mushola_dome": pack = _gen_mushola_dome()
			"wrought_iron": pack = _gen_wrought_iron()
			"bamboo": pack = _gen_bamboo()
			"soil_tilled": pack = _gen_soil_tilled()
			"pitch_soccer": pack = _gen_pitch_soccer()
		out[nm] = pack["albedo"]
		out[nm + "_normal"] = pack["normal"]
		out[nm + "_rough"] = pack["rough"]

	out["water_normal"] = _gen_water_normal()

	# Alpha-scissor foliage cards
	var foliage_names: Array[String] = [
		"palm_frond", "foliage_cluster", "banana_leaf", "bamboo_leaf",
		"grass_blade", "fern_frond", "tussock_grass", "rice_stalk"
	]
	for fn in foliage_names:
		var fp: Dictionary
		match fn:
			"palm_frond": fp = _gen_palm_frond()
			"foliage_cluster": fp = _gen_foliage_cluster()
			"banana_leaf": fp = _gen_banana_leaf()
			"bamboo_leaf": fp = _gen_bamboo_leaf()
			"grass_blade": fp = _gen_grass_blade()
			"fern_frond": fp = _gen_fern_frond()
			"tussock_grass": fp = _gen_tussock_grass()
			"rice_stalk": fp = _gen_rice_stalk()
		out[fn] = fp["albedo"]
		out[fn + "_normal"] = fp["normal"]

	out["rock"] = out["stone_foundation"]
	out["rock_normal"] = out["stone_foundation_normal"]
	out["rock_rough"] = out["stone_foundation_rough"]

	var signs: Dictionary = {
		"ps_sign": _gen_sign(
			"PS RENTAL",
			Color(0.06, 0.24, 0.68), Color(0.03, 0.12, 0.42),
			Color(1.0, 0.84, 0.10), Color(1.0, 0.90, 0.18), Color(0.02, 0.06, 0.22),
			SIGN_W, SIGN_H, 8, false, Color(0.15, 0.62, 1.0), "BANG JEKO", 4
		),
		"school_sign": _gen_sign(
			"SD NEGERI 01",
			Color(0.95, 0.94, 0.88), Color(0.86, 0.85, 0.78),
			Color(0.10, 0.40, 0.22), Color(0.08, 0.30, 0.16), Color(0.65, 0.66, 0.60),
			SIGN_W, SIGN_H, 6, false, Color(0.82, 0.16, 0.14)
		),
		"warung_sign": _gen_sign(
			"WARUNG BU SITI",
			Color(0.76, 0.22, 0.15), Color(0.56, 0.14, 0.10),
			Color(0.98, 0.82, 0.34), Color(1.0, 0.95, 0.76), Color(0.28, 0.06, 0.04),
			SIGN_W, SIGN_H, 5, false, Color(0.96, 0.72, 0.22), "JAJAN & ES", 4
		),
		"mushola_sign": _gen_sign(
			"MUSHOLA",
			Color(0.06, 0.36, 0.22), Color(0.03, 0.22, 0.14),
			Color(0.88, 0.72, 0.26), Color(0.98, 0.92, 0.70), Color(0.02, 0.11, 0.06),
			SIGN_W, SIGN_H, 7, false, Color(0.86, 0.72, 0.28), "AL-IKHLAS", 5
		),
		"alas_sign": _gen_sign(
			"ALAS DESA →",
			Color(0.47, 0.31, 0.17), Color(0.34, 0.21, 0.11),
			Color(0.22, 0.13, 0.07), Color(0.96, 0.89, 0.70), Color(0.14, 0.08, 0.04),
			SIGN_W, ALAS_SIGN_H, 7, true
		)
	}
	for sk in signs.keys():
		var sp: Dictionary = signs[sk]
		out[sk] = sp["albedo"]
		out[sk + "_normal"] = sp["normal"]
		out[sk + "_rough"] = sp["rough"]

	return out


## Builds ready-to-use StandardMaterial3D dictionary for TerrainBuilder, ArchitectureBuilder & NatureBuilder.
## Also stores "water_normal" (ImageTexture) and "textures" (all raw ImageTextures).
static func build_materials() -> Dictionary:
	var t: Dictionary = generate_textures()
	var stone_mat: StandardMaterial3D = make_pbr_mat(t["stone_foundation"], t["stone_foundation_normal"], t["stone_foundation_rough"], Vector3(2.4, 1.5, 1.0), 0.86, 0.0, 1.45)
	var mats: Dictionary = {
		# Core terrain & village architecture PBRs
		"grass": make_pbr_mat(t["grass"], t["grass_normal"], t["grass_rough"], Vector3(1.0, 1.0, 1.0), 0.92, 0.0, 1.25),
		"dirt_road": make_pbr_mat(t["dirt_road"], t["dirt_road_normal"], t["dirt_road_rough"], Vector3(1.0, 1.0, 1.0), 0.90, 0.0, 1.35),
		"roof_genteng": make_pbr_mat(t["roof_genteng"], t["roof_genteng_normal"], t["roof_genteng_rough"], Vector3(2.0, 2.0, 1.0), 0.68, 0.0, 1.35),
		"roof_blue": make_pbr_mat(t["roof_blue"], t["roof_blue_normal"], t["roof_blue_rough"], Vector3(2.0, 2.0, 1.0), 0.48, 0.06, 1.30),
		"roof_green": make_pbr_mat(t["roof_green"], t["roof_green_normal"], t["roof_green_rough"], Vector3(2.0, 2.0, 1.0), 0.50, 0.06, 1.30),
		"woven_bamboo": make_pbr_mat(t["woven_bamboo"], t["woven_bamboo_normal"], t["woven_bamboo_rough"], Vector3(1.8, 1.6, 1.0), 0.72, 0.0, 1.25),
		"thatched_roof": make_pbr_mat(t["thatched_roof"], t["thatched_roof_normal"], t["thatched_roof_rough"], Vector3(2.0, 1.8, 1.0), 0.92, 0.0, 1.35),
		"plaster_wall": make_pbr_mat(t["plaster_wall"], t["plaster_wall_normal"], t["plaster_wall_rough"], Vector3(1.6, 1.0, 1.0), 0.88, 0.0, 0.80),
		"brick_well": make_pbr_mat(t["brick_well"], t["brick_well_normal"], t["brick_well_rough"], Vector3(2.2, 1.4, 1.0), 0.88, 0.0, 1.25),
		"stone_foundation": stone_mat,
		"rock": stone_mat,
		"wood_plank": make_pbr_mat(t["wood_plank"], t["wood_plank_normal"], t["wood_plank_rough"], Vector3(1.5, 1.5, 1.0), 0.74, 0.0, 1.0),
		"dark_wood": make_pbr_mat(t["dark_wood"], t["dark_wood_normal"], t["dark_wood_rough"], Vector3(1.5, 1.5, 1.0), 0.56, 0.0, 1.05),
		"palm_bark": make_pbr_mat(t["palm_bark"], t["palm_bark_normal"], t["palm_bark_rough"], Vector3(1.0, 2.8, 1.0), 0.92, 0.0, 1.40),
		"tree_bark": make_pbr_mat(t["tree_bark"], t["tree_bark_normal"], t["tree_bark_rough"], Vector3(1.4, 2.2, 1.0), 0.94, 0.0, 1.55),
		"concrete": make_pbr_mat(t["concrete"], t["concrete_normal"], t["concrete_rough"], Vector3(1.6, 1.6, 1.0), 0.88, 0.0, 0.95),
		"corrugated_metal": make_pbr_mat(t["corrugated_metal"], t["corrugated_metal_normal"], t["corrugated_metal_rough"], Vector3(1.4, 1.8, 1.0), 0.44, 0.62, 1.35),
		"mushola_dome": make_pbr_mat(t["mushola_dome"], t["mushola_dome_normal"], t["mushola_dome_rough"], Vector3(2.2, 1.6, 1.0), 0.30, 0.14, 0.95),
		"wrought_iron": make_pbr_mat(t["wrought_iron"], t["wrought_iron_normal"], t["wrought_iron_rough"], Vector3(1.5, 1.5, 1.0), 0.58, 0.72, 0.85),
		"bamboo": make_pbr_mat(t["bamboo"], t["bamboo_normal"], t["bamboo_rough"], Vector3(1.0, 1.6, 1.0), 0.56, 0.0, 1.1),
		"soil_tilled": make_pbr_mat(t["soil_tilled"], t["soil_tilled_normal"], t["soil_tilled_rough"], Vector3(1.5, 1.5, 1.0), 0.94, 0.0, 1.3),
		"pitch_soccer": make_pbr_mat(t["pitch_soccer"], t["pitch_soccer_normal"], t["pitch_soccer_rough"], Vector3(1.0, 1.0, 1.0), 0.88, 0.0, 0.7),

		# Alpha-scissor foliage card materials
		"palm_frond": make_foliage_mat(t["palm_frond"], t["palm_frond_normal"], null, 0.68, 0.65),
		"foliage_cluster": make_foliage_mat(t["foliage_cluster"], t["foliage_cluster_normal"], null, 0.76, 0.85),
		"banana_leaf": make_foliage_mat(t["banana_leaf"], t["banana_leaf_normal"], null, 0.58, 0.75),
		"bamboo_leaf": make_foliage_mat(t["bamboo_leaf"], t["bamboo_leaf_normal"], null, 0.68, 0.60),
		"grass_blade": make_foliage_mat(t["grass_blade"], t["grass_blade_normal"], null, 0.82, 0.65),
		"fern_frond": make_foliage_mat(t["fern_frond"], t["fern_frond_normal"], null, 0.72, 0.80),
		"tussock_grass": make_foliage_mat(t["tussock_grass"], t["tussock_grass_normal"], null, 0.84, 0.65),
		"rice_stalk": make_foliage_mat(t["rice_stalk"], t["rice_stalk_normal"], null, 0.76, 0.60),

		# Signboards
		"ps_sign": make_pbr_mat(t["ps_sign"], t["ps_sign_normal"], t["ps_sign_rough"], Vector3.ONE, 0.36, 0.08, 0.9),
		"school_sign": make_pbr_mat(t["school_sign"], t["school_sign_normal"], t["school_sign_rough"], Vector3.ONE, 0.45, 0.04, 0.8),
		"warung_sign": make_pbr_mat(t["warung_sign"], t["warung_sign_normal"], t["warung_sign_rough"], Vector3.ONE, 0.46, 0.04, 0.85),
		"mushola_sign": make_pbr_mat(t["mushola_sign"], t["mushola_sign_normal"], t["mushola_sign_rough"], Vector3.ONE, 0.42, 0.12, 0.9),
		"alas_sign": make_pbr_mat(t["alas_sign"], t["alas_sign_normal"], t["alas_sign_rough"], Vector3.ONE, 0.72, 0.0, 1.05),

		"water_normal": t["water_normal"],
		"textures": t
	}
	var ps_mat: StandardMaterial3D = mats["ps_sign"]
	ps_mat.emission_enabled = true
	ps_mat.emission = Color(0.25, 0.55, 1.0)
	ps_mat.emission_texture = t["ps_sign"]
	ps_mat.emission_energy_multiplier = 0.28
	return mats
