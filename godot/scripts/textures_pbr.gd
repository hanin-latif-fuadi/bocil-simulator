class_name TexturesPBR
extends RefCounted

## Fast procedural PBR texture & material generator for Bocil Simulator (Godot 4.8 gl_compatibility).
## Uses a precomputed periodic noise table and tight PackedByteArray loops to generate all 16
## albedo + Sobel normal + roughness maps (256x256 seamless surfaces + 512x192 crisp signboards)
## in just a few seconds on CPU / mobile devices.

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


## Builds a tileable multi-octave noise field directly at (s x s) resolution using fast bilinear LUT taps.
static func _build_noise_field(s: int, base_p: int, ox: int, oy: int) -> PackedFloat32Array:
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

			var fx2: float = u * p2
			var ix2: int = int(fx2)
			var tx2: float = fx2 - float(ix2)
			var x2a: int = (ix2 + ox + 29) & NOISE_MASK
			var x2b: int = (ix2 + ox + 30) & NOISE_MASK
			var n2: float = lerpf(lerpf(lut[y2a + x2a], lut[y2a + x2b], tx2), lerpf(lut[y2b + x2a], lut[y2b + x2b], tx2), ty2)

			out[row_off + x] = n0 * 0.56 + n1 * 0.29 + n2 * 0.15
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


# ── Material helper ──────────────────────────────────────────────────────────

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


# ── Procedural surface generators ────────────────────────────────────────────

static func _gen_grass() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 4, 3, 7)
	var nf2: PackedFloat32Array = _build_noise_field(s, 14, 21, 33)
	var lut: PackedFloat32Array = _lut
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)

	for y in range(s):
		var ro: int = y * s
		var ly: int = (y & NOISE_MASK) * NOISE_SIZE
		var ly2: int = ((y >> 1) & NOISE_MASK) * NOISE_SIZE
		for x in range(s):
			var i: int = ro + x
			var o: int = i * 4
			var macro: float = nf1[i]
			var mid: float = nf2[i]
			var blades: float = lut[ly + ((x * 2) & NOISE_MASK)] * 0.55 + lut[ly2 + ((x * 3) & NOISE_MASK)] * 0.45
			var dry: float = clampf((mid - 0.62) * 3.2, 0.0, 1.0)
			var soil: float = clampf((macro - 0.72) * 4.5, 0.0, 1.0)

			var r: float = 0.24 + macro * 0.15 + (blades - 0.5) * 0.10
			var g: float = 0.45 + macro * 0.18 + (mid - 0.5) * 0.10 + (blades - 0.5) * 0.11
			var b: float = 0.15 + macro * 0.10 + (blades - 0.5) * 0.04
			if dry > 0.0:
				r = lerpf(r, 0.56, dry * 0.42)
				g = lerpf(g, 0.52, dry * 0.32)
				b = lerpf(b, 0.22, dry * 0.26)
			if soil > 0.0:
				r = lerpf(r, 0.38, soil * 0.55)
				g = lerpf(g, 0.30, soil * 0.55)
				b = lerpf(b, 0.18, soil * 0.50)

			hmap[i] = 0.28 + mid * 0.30 + blades * 0.42 - soil * 0.18
			var rv: int = clampi(int((0.78 + dry * 0.12 + soil * 0.10 - blades * 0.06) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 2.2, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_dirt_road() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 6, 11, 29)
	var nf2: PackedFloat32Array = _build_noise_field(s, 18, 41, 13)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var wob: float = sin(v * TAU) * 0.018
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var base: float = nf1[i]
			var grit: float = nf2[i]
			var peb: float = clampf((grit - 0.72) * 5.0, 0.0, 1.0)
			var dl: float = (u + wob - 0.28) / 0.08
			var dr: float = (u + wob - 0.72) / 0.08
			var track: float = clampf(exp(-dl * dl) + exp(-dr * dr), 0.0, 1.0)
			var edge: float = minf(minf(u, 1.0 - u) * 7.0, 1.0)

			var r: float = (0.56 + base * 0.16 + (grit - 0.5) * 0.09) * lerpf(1.0, 0.82, track * 0.8)
			var g: float = (0.42 + base * 0.14 + (grit - 0.5) * 0.07) * lerpf(1.0, 0.80, track * 0.8)
			var b: float = (0.28 + base * 0.11 + (grit - 0.5) * 0.05) * lerpf(1.0, 0.78, track * 0.8)
			if edge < 1.0:
				r = lerpf(r * 0.78, r, edge)
				g = lerpf(g * 0.88, g, edge)
				b = lerpf(b * 0.75, b, edge)
			if peb > 0.0:
				r = lerpf(r, 0.62, peb * 0.6)
				g = lerpf(g, 0.58, peb * 0.6)
				b = lerpf(b, 0.52, peb * 0.6)

			hmap[i] = 0.45 + base * 0.25 + grit * 0.18 + peb * 0.35 - track * 0.22
			var rv: int = clampi(int((0.88 - track * 0.14 - peb * 0.12) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 2.8, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_roof_genteng() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 51, 19)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	for y in range(s):
		var v: float = float(y) * inv_s
		var ry: float = v * 6.0
		var row_i: int = int(ry)
		var lv: float = ry - float(row_i)
		var lip: float = clampf(lv * 5.6, 0.0, 1.0)
		var row_shift: float = 0.5 if (row_i & 1) == 1 else 0.0
		var ro: int = y * s
		for x in range(s):
			var u: float = float(x) * inv_s
			var i: int = ro + x
			var o: int = i * 4
			var rx: float = u * 8.0 + row_shift
			var col_i: int = int(rx)
			var lu: float = rx - float(col_i)
			var tv: float = _lut[((row_i * 7 + 5) & NOISE_MASK) * NOISE_SIZE + ((col_i * 11 + 3) & NOISE_MASK)]
			var n: float = nf[i]
			var arch: float = sin(lu * PI)
			var side_seam: float = minf(minf(lu, 1.0 - lu) * 12.0, 1.0)
			var shade: float = lerpf(0.42, 1.0, lip) * lerpf(0.72, 1.0, side_seam) * (0.82 + arch * 0.24)
			var moss: float = clampf((n - 0.58) * 3.0, 0.0, 1.0) * clampf((lv - 0.45) * 2.0, 0.0, 1.0)

			var r: float = (0.58 + tv * 0.20 + (n - 0.5) * 0.08) * shade
			var g: float = (0.24 + tv * 0.13 + (n - 0.5) * 0.05) * shade
			var b: float = (0.14 + tv * 0.08 + (n - 0.5) * 0.04) * shade
			if moss > 0.0:
				r = lerpf(r, 0.22, moss * 0.55)
				g = lerpf(g, 0.31, moss * 0.55)
				b = lerpf(b, 0.15, moss * 0.45)

			hmap[i] = arch * 0.65 * side_seam + lv * 0.30 + n * 0.08 - (1.0 - lip) * 0.40
			var rv: int = clampi(int((0.72 + n * 0.14 + moss * 0.14) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 4.0, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_plaster_wall() -> Dictionary:
	var s: int = TEX_SIZE
	var nf1: PackedFloat32Array = _build_noise_field(s, 5, 9, 43)
	var nf2: PackedFloat32Array = _build_noise_field(s, 16, 27, 17)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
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
			var r: float = 0.84 + broad * 0.09 + (fine - 0.5) * 0.04
			var g: float = 0.80 + broad * 0.10 + (fine - 0.5) * 0.04
			var b: float = 0.71 + broad * 0.11 + (fine - 0.5) * 0.04
			if damp > 0.0:
				r = lerpf(r, 0.54, damp * 0.45)
				g = lerpf(g, 0.55, damp * 0.40)
				b = lerpf(b, 0.45, damp * 0.48)

			hmap[i] = 0.5 + (broad - 0.5) * 0.22 + (fine - 0.5) * 0.24
			var rv: int = clampi(int((0.86 + (fine - 0.5) * 0.08 - damp * 0.12) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 1.4, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_brick_well() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 10, 17, 53)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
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

			var r: float = lerpf(0.58, 0.54 + bh * 0.18 + (gr - 0.5) * 0.10, bmask)
			var g: float = lerpf(0.56, 0.24 + bh * 0.11 + (gr - 0.5) * 0.06, bmask)
			var b: float = lerpf(0.51, 0.18 + bh * 0.08 + (gr - 0.5) * 0.05, bmask)
			if moss > 0.0:
				r = lerpf(r, 0.24, moss * 0.55)
				g = lerpf(g, 0.36, moss * 0.55)
				b = lerpf(b, 0.18, moss * 0.45)

			hmap[i] = bmask * 0.72 + gr * 0.28
			var rv: int = clampi(int(lerpf(0.95, 0.80, bmask) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 3.8, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_stone_foundation() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 12, 23, 39)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
	var inv_s: float = 1.0 / float(s)

	var gc: int = 6
	var pts_x := PackedFloat32Array()
	var pts_y := PackedFloat32Array()
	var pts_t := PackedFloat32Array()
	pts_x.resize(gc * gc)
	pts_y.resize(gc * gc)
	pts_t.resize(gc * gc)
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
						d2 = d1
						d1 = dd
						bt = pts_t[pidx]
					elif dd < d2:
						d2 = dd

			var r1: float = sqrt(d1)
			var r2: float = sqrt(d2)
			var sm: float = clampf(((r2 - r1) - 0.014) * 30.0, 0.0, 1.0)
			var i: int = ro + x
			var o: int = i * 4
			var gr: float = nf[i]
			var dome: float = clampf(1.0 - r1 * 8.2, 0.0, 1.0)
			var sh: float = 0.85 + dome * 0.22
			var sr: float = (0.36 + bt * 0.19 + (gr - 0.5) * 0.10) * sh
			var sg: float = (0.35 + bt * 0.16 + (gr - 0.5) * 0.09) * sh
			var sb: float = (0.32 + bt * 0.12 + (gr - 0.5) * 0.08) * sh
			var r: float = lerpf(0.27, sr, sm)
			var g: float = lerpf(0.26, sg, sm)
			var b: float = lerpf(0.23, sb, sm)
			var moss: float = clampf((gr - 0.66) * 3.8, 0.0, 1.0) * (1.0 - sm * 0.65)
			if moss > 0.0:
				r = lerpf(r, 0.23, moss * 0.45)
				g = lerpf(g, 0.34, moss * 0.45)
				b = lerpf(b, 0.18, moss * 0.38)

			hmap[i] = sm * (0.45 + dome * 0.42) + gr * 0.16
			var rv: int = clampi(int(lerpf(0.94, 0.72, sm) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 4.4, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_wood_plank() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 4, 31, 11)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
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
			var r: float = (0.42 + p_tint * 0.16 + (gw - 0.5) * 0.13) * sh
			var g: float = (0.26 + p_tint * 0.12 + (gw - 0.5) * 0.09) * sh
			var b: float = (0.14 + p_tint * 0.08 + (gw - 0.5) * 0.05) * sh

			hmap[i] = mask * (0.55 + gw * 0.30)
			var rv: int = clampi(int((0.66 + (1.0 - gw) * 0.16 + (1.0 - mask) * 0.14) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 3.0, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_bamboo() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 5, 61)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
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

			var r: float = (0.62 + st * 0.16) * (0.64 + rnd * 0.42) + (fib - 0.5) * 0.05
			var g: float = (0.56 + st * 0.15) * (0.64 + rnd * 0.42) + (fib - 0.5) * 0.05
			var b: float = (0.28 + st * 0.11) * (0.62 + rnd * 0.42) + (fib - 0.5) * 0.04
			if nring > 0.02:
				r = lerpf(r, 0.38, nring * 0.72)
				g = lerpf(g, 0.30, nring * 0.72)
				b = lerpf(b, 0.16, nring * 0.72)

			hmap[i] = rnd * 0.65 + nring * 0.28 + fib * 0.08
			var rv: int = clampi(int((0.46 + nring * 0.28) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 3.6, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_water_normal() -> ImageTexture:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 8, 43, 21)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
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
	var nf: PackedFloat32Array = _build_noise_field(s, 14, 15, 49)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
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
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 3.8, true),
		"rough": _make_tex(s, s, rgh)
	}


static func _gen_pitch_soccer() -> Dictionary:
	var s: int = TEX_SIZE
	var nf: PackedFloat32Array = _build_noise_field(s, 14, 7, 19)
	var col := PackedByteArray()
	col.resize(s * s * 4)
	var rgh := PackedByteArray()
	rgh.resize(s * s * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(s * s)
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
			var r: float = 0.20 + stripe * 0.08 + (gr - 0.5) * 0.06
			var g: float = 0.49 + stripe * 0.11 + (gr - 0.5) * 0.07
			var b: float = 0.16 + stripe * 0.06 + (gr - 0.5) * 0.04

			var dcx: float = (u - 0.5) * 1.45
			var dc: float = sqrt(dcx * dcx + dv * dv)
			var dlx: float = (u - 0.08) * 1.45
			var drx: float = (u - 0.92) * 1.45
			var dl: float = dlx * dlx + dv * dv
			var dr: float = drx * drx + dv * dv
			var wear: float = maxf(exp(-dc * dc * 220.0) * 0.32, maxf(exp(-dl * 140.0), exp(-dr * 140.0)) * 0.48)
			if wear > 0.02:
				r = lerpf(r, 0.52, wear)
				g = lerpf(g, 0.42, wear)
				b = lerpf(b, 0.26, wear)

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
				r = 0.93
				g = 0.94
				b = 0.90

			hmap[i] = 0.45 + gr * 0.35 - wear * 0.12 + (0.06 if line else 0.0)
			var rv: int = clampi(int((0.84 + (0.08 if line else 0.0)) * 255.0), 0, 255)
			col[o] = clampi(int(r * 255.0), 0, 255)
			col[o + 1] = clampi(int(g * 255.0), 0, 255)
			col[o + 2] = clampi(int(b * 255.0), 0, 255)
			col[o + 3] = 255
			rgh[o] = rv
			rgh[o + 1] = rv
			rgh[o + 2] = rv
			rgh[o + 3] = 255

	return {
		"albedo": _make_tex(s, s, col),
		"normal": _sobel_normal_tex(hmap, s, s, 1.8, false),
		"rough": _make_tex(s, s, rgh)
	}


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
			buf[o] = rb
			buf[o + 1] = gb
			buf[o + 2] = bb
			buf[o + 3] = 255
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
	var col := PackedByteArray()
	col.resize(w * h * 4)
	var rgh := PackedByteArray()
	rgh.resize(w * h * 4)
	var hmap := PackedFloat32Array()
	hmap.resize(w * h)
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

	return {
		"albedo": _make_tex(w, h, col),
		"normal": _sobel_normal_tex(hmap, w, h, 2.2, false),
		"rough": _make_tex(w, h, rgh)
	}


# ── Public API ───────────────────────────────────────────────────────────────

## Generates raw ImageTexture maps for all 16 village surfaces & signs.
static func generate_textures() -> Dictionary:
	_ensure_lut()
	var out: Dictionary = {}
	var names: Array[String] = [
		"grass", "dirt_road", "roof_genteng", "plaster_wall", "brick_well",
		"stone_foundation", "wood_plank", "bamboo", "soil_tilled", "pitch_soccer"
	]
	for nm in names:
		var pack: Dictionary
		match nm:
			"grass": pack = _gen_grass()
			"dirt_road": pack = _gen_dirt_road()
			"roof_genteng": pack = _gen_roof_genteng()
			"plaster_wall": pack = _gen_plaster_wall()
			"brick_well": pack = _gen_brick_well()
			"stone_foundation": pack = _gen_stone_foundation()
			"wood_plank": pack = _gen_wood_plank()
			"bamboo": pack = _gen_bamboo()
			"soil_tilled": pack = _gen_soil_tilled()
			"pitch_soccer": pack = _gen_pitch_soccer()
		out[nm] = pack["albedo"]
		out[nm + "_normal"] = pack["normal"]
		out[nm + "_rough"] = pack["rough"]

	out["water_normal"] = _gen_water_normal()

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
	var mats: Dictionary = {
		"grass": make_pbr_mat(t["grass"], t["grass_normal"], t["grass_rough"], Vector3(1.0, 1.0, 1.0), 0.92, 0.0, 0.95),
		"dirt_road": make_pbr_mat(t["dirt_road"], t["dirt_road_normal"], t["dirt_road_rough"], Vector3(1.0, 1.0, 1.0), 0.92, 0.0, 1.15),
		"roof_genteng": make_pbr_mat(t["roof_genteng"], t["roof_genteng_normal"], t["roof_genteng_rough"], Vector3(2.0, 2.0, 1.0), 0.78, 0.0, 1.25),
		"plaster_wall": make_pbr_mat(t["plaster_wall"], t["plaster_wall_normal"], t["plaster_wall_rough"], Vector3(1.6, 1.0, 1.0), 0.88, 0.0, 0.75),
		"brick_well": make_pbr_mat(t["brick_well"], t["brick_well_normal"], t["brick_well_rough"], Vector3(2.2, 1.4, 1.0), 0.88, 0.0, 1.25),
		"stone_foundation": make_pbr_mat(t["stone_foundation"], t["stone_foundation_normal"], t["stone_foundation_rough"], Vector3(2.4, 1.5, 1.0), 0.84, 0.0, 1.35),
		"wood_plank": make_pbr_mat(t["wood_plank"], t["wood_plank_normal"], t["wood_plank_rough"], Vector3(1.5, 1.5, 1.0), 0.74, 0.0, 1.0),
		"bamboo": make_pbr_mat(t["bamboo"], t["bamboo_normal"], t["bamboo_rough"], Vector3(1.0, 1.6, 1.0), 0.56, 0.0, 1.1),
		"soil_tilled": make_pbr_mat(t["soil_tilled"], t["soil_tilled_normal"], t["soil_tilled_rough"], Vector3(1.5, 1.5, 1.0), 0.94, 0.0, 1.3),
		"pitch_soccer": make_pbr_mat(t["pitch_soccer"], t["pitch_soccer_normal"], t["pitch_soccer_rough"], Vector3(1.0, 1.0, 1.0), 0.88, 0.0, 0.7),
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
