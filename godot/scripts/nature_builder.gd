class_name NatureBuilder
extends RefCounted

## Builds lush tropical Indonesian village flora, rice paddies, rocks, concrete utility poles
## with parabolic sagging cables, and 22 cast-iron village street lamps.
## Uses MultiMeshInstance3D extensively for high FPS on mobile (gl_compatibility).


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

	# Gather exclusion zones from LOCATIONS & NEIGHBOR_HOUSES
	var pad_zones := _collect_pad_zones()

	# 1. Coconut palms (96+ curved trunks + 7 arched fronds + coconuts)
	var coconut_xforms := _scatter_coconuts(rng, pad_zones, 96)
	_build_coconut_multimesh(root, coconut_xforms, n_mats)

	# 2. Tropical shade trees / Mangga & Beringin (200+ layered multi-tone canopy)
	var tree_xforms := _scatter_tropical_trees(rng, pad_zones, 200)
	_build_tropical_trees_multimesh(root, tree_xforms, n_mats)

	# 3. Banana trees (72+ around rumah, kebun, neighbor houses, river edges)
	var banana_xforms := _scatter_bananas(rng, pad_zones, 72)
	_build_bananas_multimesh(root, banana_xforms, n_mats)

	# 4. Bamboo clumps (52+ hugging river banks & Alas forest border)
	var bamboo_xforms := _scatter_bamboo(rng, pad_zones, 52)
	_build_bamboo_multimesh(root, bamboo_xforms, n_mats)

	# 5. Terraced rice paddy clusters (hundreds of green/golden rumpun padi!)
	var rice_data := _scatter_rice_paddy(rng, pad_zones)
	_build_rice_multimesh(root, rice_data, n_mats)

	# 6. Bushes, wildflowers, grass tufts & river/hillside boulders
	var bush_xforms := _scatter_bushes(rng, pad_zones, 220)
	_build_bushes_multimesh(root, bush_xforms, n_mats)

	var flower_data := _scatter_flowers(rng, pad_zones, 190)
	_build_flowers_multimesh(root, flower_data, n_mats)

	var rock_xforms := _scatter_rocks(rng, pad_zones, 115)
	_build_rocks_multimesh(root, rock_xforms, n_mats)

	var grass_xforms := _scatter_grass_tufts(rng, pad_zones, 240)
	_build_grass_tufts_multimesh(root, grass_xforms, n_mats)

	# 7. Concrete utility poles + parabolic catenary cables along ROAD_POLYLINES[0] & [1]
	_build_utility_lines(root, n_mats)

	# 8. Cast-iron village street lamps (22 warm shadow-free OmniLight3D spots!)
	_build_street_lamps(root, n_mats, lamp_lights, lamp_bulbs)

	# 9. Lightweight locally-pivoted hero sway props (so rotating them stays anchored!)
	_build_hero_sway_props(root, n_mats, sway_nodes)

	return {
		"lamp_lights": lamp_lights,
		"lamp_bulbs": lamp_bulbs,
		"sway_nodes": sway_nodes,
	}


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

static func _make_nature_materials(mats: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	out["bamboo"] = _get_mat(mats, "bamboo", Color(0.54, 0.56, 0.24), 0.72)
	out["stone"] = _get_mat(mats, "stone_foundation", Color(0.45, 0.44, 0.40), 0.90)

	out["palm_trunk"] = _make_mat(Color(0.46, 0.35, 0.23), 0.90)
	out["palm_frond"] = _make_mat(Color(0.95, 0.98, 0.92), 0.74, 0.0, true, true)
	out["coconut_fruit"] = _make_mat(Color(0.38, 0.29, 0.14), 0.72)

	out["tree_bark"] = _make_mat(Color(0.35, 0.24, 0.16), 0.92)
	out["canopy_deep"] = _make_mat(Color(0.90, 0.95, 0.90), 0.84, 0.0, false, true)
	out["canopy_mid"] = _make_mat(Color(0.96, 1.0, 0.94), 0.80, 0.0, false, true)
	out["canopy_sun"] = _make_mat(Color(1.0, 1.0, 0.95), 0.78, 0.0, false, true)

	out["banana_stem"] = _make_mat(Color(0.42, 0.56, 0.22), 0.72)
	out["banana_leaf"] = _make_mat(Color(0.28, 0.58, 0.18), 0.64, 0.0, true, false)

	out["bamboo_culm"] = _make_mat(Color(0.98, 0.98, 0.92), 0.62, 0.0, false, true)
	out["bamboo_leaf"] = _make_mat(Color(0.94, 1.0, 0.92), 0.76, 0.0, true, true)

	out["rice_blade"] = _make_mat(Color(1.0, 1.0, 0.96), 0.76, 0.0, true, true)
	out["bush"] = _make_mat(Color(0.94, 0.98, 0.92), 0.86, 0.0, false, true)
	out["flower"] = _make_mat(Color(1.0, 1.0, 0.98), 0.65, 0.0, false, true)
	out["rock"] = _make_mat(Color(0.90, 0.88, 0.84), 0.92, 0.0, false, true)
	out["grass_tuft"] = _make_mat(Color(0.95, 1.0, 0.92), 0.84, 0.0, true, true)

	out["concrete_pole"] = _make_mat(Color(0.68, 0.68, 0.66), 0.88)
	out["metal_dark"] = _make_mat(Color(0.18, 0.20, 0.23), 0.42, 0.75)
	out["insulator"] = _make_mat(Color(0.84, 0.90, 0.92), 0.24, 0.1)
	out["cable"] = _make_mat(Color(0.10, 0.10, 0.12), 0.55, 0.2, true)
	return out


static func _get_mat(mats: Dictionary, key: String, fallback_col: Color, rough: float) -> StandardMaterial3D:
	if mats.has(key) and mats[key] is StandardMaterial3D:
		return mats[key] as StandardMaterial3D
	return _make_mat(fallback_col, rough)


static func _make_mat(col: Color, rough: float = 0.8, metal: float = 0.0, double_sided: bool = false, use_instance_color: bool = false) -> StandardMaterial3D:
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
		# Always keep interactive spots clear
		zones.append({"x": float(loc.ix), "z": float(loc.iz), "r": 3.4, "id": str(loc.id) + "_ix"})
	for nh in TerrainData.NEIGHBOR_HOUSES:
		zones.append({"x": float(nh.x), "z": float(nh.z), "r": float(nh.pad_r) + 1.2, "id": "nh"})
	return zones


static func _is_inside_pad(x: float, z: float, zones: Array[Dictionary], extra: float = 0.0) -> bool:
	for z_info in zones:
		var dx: float = x - float(z_info.x)
		var dz: float = z - float(z_info.z)
		var r: float = float(z_info.r) + extra
		if dx * dx + dz * dz < r * r:
			return true
	return false


static func _is_valid_tree_spot(x: float, z: float, zones: Array[Dictionary], min_road: float = 4.2, min_river: float = 6.2) -> bool:
	if absf(x) > 146.0 or absf(z) > 146.0:
		return false
	if TerrainData.road_distance(x, z) < min_road:
		return false
	if TerrainData.river_distance(x, z) < min_river:
		return false
	if TerrainData.is_in_sawah(x, z):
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
# 1. Coconut Palms (96+ curved trunk + 7 arched fronds + coconuts)
# ---------------------------------------------------------------------------

static func _scatter_coconuts(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 28:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < int(target * 0.55):
			# Village outskirts & rice paddy border
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(22.0, 92.0)
			x = cos(ang) * dist
			z = sin(ang) * dist
		else:
			# Scenic clusters around sawah perimeter & western valley
			x = rng.randf_range(-98.0, 88.0)
			z = rng.randf_range(-78.0, 96.0)
		if not _is_valid_tree_spot(x, z, zones, 4.4, 6.2):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.18
		var s: float = rng.randf_range(0.84, 1.24)
		var rot_y: float = rng.randf_range(0.0, TAU)
		var b := Basis().rotated(Vector3.UP, rot_y).scaled(Vector3(s, s * rng.randf_range(0.92, 1.15), s))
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
		frond_cols.append(Color.from_hsv(rng.randf_range(0.24, 0.30), rng.randf_range(0.62, 0.78), rng.randf_range(0.75, 1.0)))

	_make_multimesh(parent, "CoconutTrunks", trunk_mesh, n_mats["palm_trunk"], xforms)
	_make_multimesh(parent, "CoconutFronds", crown_mesh, n_mats["palm_frond"], xforms, frond_cols)
	_make_multimesh(parent, "CoconutFruits", nut_mesh, n_mats["coconut_fruit"], xforms)


static func _palm_top_pos(t: float) -> Vector3:
	return Vector3(sin(t * 1.4) * 1.15, t * 8.4, t * t * 0.45)


static func _create_curved_palm_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 9
	var segs: int = 7
	for i in range(rings):
		var t0: float = float(i) / float(rings)
		var t1: float = float(i + 1) / float(rings)
		var c0 := _palm_top_pos(t0)
		var c1 := _palm_top_pos(t1)
		var r0: float = lerpf(0.30, 0.12, t0) * (1.0 + 0.08 * sin(float(i) * 3.1))
		var r1: float = lerpf(0.30, 0.12, t1)
		for j in range(segs):
			var a0: float = float(j) / float(segs) * TAU
			var a1: float = float(j + 1) / float(segs) * TAU
			var p00 := c0 + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
			var p10 := c0 + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
			var p01 := c1 + Vector3(cos(a0) * r1, 0.0, sin(a0) * r1)
			var p11 := c1 + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
			_tri(st, p10, p01, p00)
			_tri(st, p11, p01, p10)
	st.generate_normals()
	return st.commit()


static func _create_palm_fronds_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _palm_top_pos(1.0)
	var frond_count: int = 7
	for f in range(frond_count):
		var yaw: float = float(f) / float(frond_count) * TAU + (0.2 if f % 2 == 0 else -0.15)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-sin(yaw), 0.0, cos(yaw))
		var segs: int = 5
		var length: float = 3.55 if f % 2 == 0 else 3.10
		var arch_lift: float = 1.05 if f % 2 == 0 else 1.45
		for s in range(segs):
			var t0: float = float(s) / float(segs)
			var t1: float = float(s + 1) / float(segs)
			var c0 := top + dir * (t0 * length) + Vector3.UP * (sin(t0 * PI * 0.72) * arch_lift - t0 * t0 * 1.95)
			var c1 := top + dir * (t1 * length) + Vector3.UP * (sin(t1 * PI * 0.72) * arch_lift - t1 * t1 * 1.95)
			var w0: float = sin(t0 * PI) * 0.62 + 0.06
			var w1: float = sin(t1 * PI) * 0.62 + 0.02
			var droop0: float = -0.22 * w0
			var droop1: float = -0.22 * w1
			# V-folded palm frond blades (left & right wings)
			var l0 := c0 - side * w0 + Vector3.UP * droop0
			var r0 := c0 + side * w0 + Vector3.UP * droop0
			var l1 := c1 - side * w1 + Vector3.UP * droop1
			var r1 := c1 + side * w1 + Vector3.UP * droop1
			_tri(st, l0, c1, c0)
			_tri(st, l0, l1, c1)
			_tri(st, c0, c1, r0)
			_tri(st, r0, c1, r1)
	st.generate_normals()
	return st.commit()


static func _create_coconut_cluster_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _palm_top_pos(0.95) + Vector3(0.0, -0.25, 0.0)
	for i in range(4):
		var a: float = float(i) * TAU / 4.0 + 0.4
		var center := top + Vector3(cos(a) * 0.24, -0.05 * (i % 2), sin(a) * 0.24)
		_add_lowpoly_octa(st, center, 0.16)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 2. Tropical Shade Trees — Mangga / Beringin (200+ multi-layered canopy)
# ---------------------------------------------------------------------------

static func _scatter_tropical_trees(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 30:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < 75:
			# Dense Alas forest on the eastern ridge!
			x = rng.randf_range(40.0, 126.0)
			z = rng.randf_range(-62.0, 48.0)
		elif out.size() < 145:
			# Rolling hills north, west, and south surrounding village
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(46.0, 108.0)
			x = cos(ang) * dist
			z = sin(ang) * dist
		else:
			# Distant mountain rim foothills for endless horizon!
			var ang2: float = rng.randf_range(0.0, TAU)
			var dist2: float = rng.randf_range(98.0, 144.0)
			x = cos(ang2) * dist2
			z = sin(ang2) * dist2
		if not _is_valid_tree_spot(x, z, zones, 4.4, 6.2):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.28
		var s: float = rng.randf_range(0.85, 1.65)
		if Vector2(x, z).length() > 96.0:
			s *= 1.25
		var rot_y: float = rng.randf_range(0.0, TAU)
		var b := Basis().rotated(Vector3.UP, rot_y).scaled(Vector3(s, s * rng.randf_range(0.90, 1.18), s))
		out.append(Transform3D(b, Vector3(x, y, z)))
	return out


static func _build_tropical_trees_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var trunk_mesh := _create_branching_trunk_mesh()
	var canopy_low_mesh := _create_canopy_layer_mesh(0)
	var canopy_mid_mesh := _create_canopy_layer_mesh(1)
	var canopy_top_mesh := _create_canopy_layer_mesh(2)

	var c_low: Array[Color] = []
	var c_mid: Array[Color] = []
	var c_top: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2202
	for _i in range(xforms.size()):
		var h: float = rng.randf_range(0.26, 0.34)
		c_low.append(Color.from_hsv(h, rng.randf_range(0.55, 0.72), rng.randf_range(0.52, 0.68)))
		c_mid.append(Color.from_hsv(h - 0.015, rng.randf_range(0.58, 0.74), rng.randf_range(0.72, 0.90)))
		c_top.append(Color.from_hsv(h - 0.03, rng.randf_range(0.52, 0.70), rng.randf_range(0.86, 1.0)))

	_make_multimesh(parent, "TropicalTrunks", trunk_mesh, n_mats["tree_bark"], xforms)
	_make_multimesh(parent, "TropicalCanopyLow", canopy_low_mesh, n_mats["canopy_deep"], xforms, c_low)
	_make_multimesh(parent, "TropicalCanopyMid", canopy_mid_mesh, n_mats["canopy_mid"], xforms, c_mid)
	_make_multimesh(parent, "TropicalCanopyTop", canopy_top_mesh, n_mats["canopy_sun"], xforms, c_top)


static func _create_branching_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_taper_cyl(st, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 3.2, 0.0), 0.42, 0.24, 7)
	# 3 spreading branches supporting the layered canopy
	for i in range(3):
		var a: float = float(i) * TAU / 3.0 + 0.3
		var tip := Vector3(cos(a) * 1.15, 4.35, sin(a) * 1.15)
		_add_taper_cyl(st, Vector3(0.0, 2.35, 0.0), tip, 0.17, 0.10, 5)
	st.generate_normals()
	return st.commit()


static func _create_canopy_layer_mesh(layer: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if layer == 0:
		# Broad shaded lower crown lobes
		_add_icoball(st, Vector3(-1.35, 3.85, 0.55), Vector3(1.85, 1.35, 1.75))
		_add_icoball(st, Vector3(1.25, 3.75, -0.75), Vector3(1.75, 1.25, 1.85))
		_add_icoball(st, Vector3(0.15, 3.65, 1.35), Vector3(1.65, 1.20, 1.65))
	elif layer == 1:
		# Main lush middle canopy
		_add_icoball(st, Vector3(0.0, 4.75, 0.0), Vector3(2.45, 1.75, 2.35))
		_add_icoball(st, Vector3(-0.85, 4.55, -0.95), Vector3(1.55, 1.35, 1.55))
	else:
		# Sunlit crown highlight tufts
		_add_icoball(st, Vector3(0.45, 5.85, 0.25), Vector3(1.65, 1.15, 1.55))
		_add_icoball(st, Vector3(-0.65, 5.65, -0.35), Vector3(1.25, 0.95, 1.25))
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 3. Banana Trees (72+ light green stem + 6 broad arched leaves)
# ---------------------------------------------------------------------------

static func _scatter_bananas(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var anchors: Array[Vector2] = [
		Vector2(-26.0, -21.0), Vector2(-13.0, -22.0), Vector2(-33.0, -14.0),
		Vector2(4.0, 15.0), Vector2(36.0, 16.0), Vector2(-48.0, 4.0),
		Vector2(-46.0, -44.0), Vector2(54.0, 28.0), Vector2(-22.0, 52.0),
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
		var s: float = rng.randf_range(0.82, 1.28)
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
		cols.append(Color.from_hsv(rng.randf_range(0.24, 0.30), rng.randf_range(0.65, 0.80), rng.randf_range(0.78, 1.0)))
	_make_multimesh(parent, "BananaStems", stem_mesh, n_mats["banana_stem"], xforms)
	_make_multimesh(parent, "BananaLeaves", leaf_mesh, n_mats["banana_leaf"], xforms, cols)


static func _create_banana_stem_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_taper_cyl(st, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 2.75, 0.0), 0.18, 0.11, 7)
	st.generate_normals()
	return st.commit()


static func _create_banana_leaves_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 2.65, 0.0)
	for i in range(6):
		var yaw: float = float(i) / 6.0 * TAU + (0.25 if i % 2 == 0 else -0.1)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-sin(yaw), 0.0, cos(yaw))
		var length: float = 2.25 if i % 2 == 0 else 1.85
		var lift: float = 0.85 if i % 2 == 0 else 1.15
		var segs: int = 4
		for s in range(segs):
			var t0: float = float(s) / float(segs)
			var t1: float = float(s + 1) / float(segs)
			var c0 := top + dir * (t0 * length) + Vector3.UP * (sin(t0 * PI * 0.78) * lift - t0 * t0 * 1.15)
			var c1 := top + dir * (t1 * length) + Vector3.UP * (sin(t1 * PI * 0.78) * lift - t1 * t1 * 1.15)
			var w0: float = sin(t0 * PI * 0.92) * 0.44 + 0.08
			var w1: float = sin(t1 * PI * 0.92) * 0.44 + 0.04
			_tri(st, c0 - side * w0, c1, c0)
			_tri(st, c0 - side * w0, c1 - side * w1, c1)
			_tri(st, c0, c1, c0 + side * w0)
			_tri(st, c0 + side * w0, c1, c1 + side * w1)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 4. Bamboo Clumps (52+ hugging river banks & Alas border)
# ---------------------------------------------------------------------------

static func _scatter_bamboo(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 40:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < 34:
			# Along meandering river banks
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
			# Flanking Alas forest entrance & western hillside
			x = rng.randf_range(44.0, 74.0)
			z = rng.randf_range(-36.0, 22.0)
		if absf(x) > 138.0 or absf(z) > 138.0:
			continue
		if TerrainData.road_distance(x, z) < 4.2 or TerrainData.river_distance(x, z) < 5.6:
			continue
		if TerrainData.on_bridge(x, z) or _is_inside_pad(x, z, zones, 0.5):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.15
		var s: float = rng.randf_range(0.85, 1.32)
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
		culm_cols.append(Color.from_hsv(rng.randf_range(0.18, 0.25), rng.randf_range(0.48, 0.62), rng.randf_range(0.72, 0.94)))
		leaf_cols.append(Color.from_hsv(rng.randf_range(0.25, 0.31), rng.randf_range(0.55, 0.72), rng.randf_range(0.68, 0.92)))
	_make_multimesh(parent, "BambooCulms", culm_mesh, n_mats["bamboo_culm"], xforms, culm_cols)
	_make_multimesh(parent, "BambooLeaves", leaf_mesh, n_mats["bamboo_leaf"], xforms, leaf_cols)


static func _create_bamboo_culms_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		var base := Vector3(cos(a) * 0.36, 0.0, sin(a) * 0.36)
		var h: float = 7.4 if i % 2 == 0 else 6.1
		var lean: float = 1.45 if i % 2 == 0 else 1.05
		var mid := base + Vector3(cos(a) * lean * 0.35, h * 0.55, sin(a) * lean * 0.35)
		var tip := base + Vector3(cos(a) * lean, h, sin(a) * lean)
		_add_taper_cyl(st, base, mid, 0.085, 0.072, 5)
		_add_taper_cyl(st, mid, tip, 0.072, 0.042, 5)
	st.generate_normals()
	return st.commit()


static func _create_bamboo_leaves_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.2
		var h: float = 7.2 if i % 2 == 0 else 5.9
		var lean: float = 1.40 if i % 2 == 0 else 1.00
		var tip := Vector3(cos(a) * (0.36 + lean), h, sin(a) * (0.36 + lean))
		_add_icoball(st, tip, Vector3(0.95, 0.62, 0.95))
		_add_icoball(st, tip + Vector3(0.0, -0.85, 0.0) * 0.9, Vector3(0.72, 0.45, 0.72))
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# 5. Terraced Rice Paddy (Sawah Berundak)
# ---------------------------------------------------------------------------

static func _scatter_rice_paddy(rng: RandomNumberGenerator, zones: Array[Dictionary]) -> Dictionary:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	# Dense neat-yet-organic rows across TerrainData.is_in_sawah region
	var z: float = 35.0
	while z <= 77.0:
		var x: float = 19.0
		while x <= 67.0:
			var px: float = x + rng.randf_range(-0.45, 0.45)
			var pz: float = z + rng.randf_range(-0.45, 0.45)
			if TerrainData.is_in_sawah(px, pz) and not _is_inside_pad(px, pz, zones, -0.5):
				var py: float = TerrainData.get_height(px, pz) - 0.04
				var s: float = rng.randf_range(0.78, 1.18)
				var xf := Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s)), Vector3(px, py, pz))
				xforms.append(xf)
				# Blend vibrant emerald green -> ripening golden rice per terrace band!
				var gold_t: float = clampf((py - 0.5) * 0.25 + sin(pz * 0.22) * 0.35 + 0.35, 0.0, 1.0)
				colors.append(Color(0.28, 0.64, 0.16).lerp(Color(0.72, 0.70, 0.18), gold_t * 0.78))
			x += 2.35
		z += 2.35
	return {"xforms": xforms, "colors": colors}


static func _build_rice_multimesh(parent: Node3D, data: Dictionary, n_mats: Dictionary) -> void:
	var xforms: Array[Transform3D] = data.xforms
	var colors: Array[Color] = data.colors
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var base := dir * 0.08
		var mid := dir * 0.28 + Vector3.UP * 0.58
		var tip := dir * 0.56 + Vector3.UP * 0.48
		_tri(st, base - side * 0.06, mid - side * 0.04, base + side * 0.06)
		_tri(st, base + side * 0.06, mid - side * 0.04, mid + side * 0.04)
		_tri(st, mid - side * 0.04, tip, mid + side * 0.04)
	st.generate_normals()
	_make_multimesh(parent, "SawahRiceTufts", st.commit(), n_mats["rice_blade"], xforms, colors)


# ---------------------------------------------------------------------------
# 6. Bushes, Wildflowers, Rocks & Grass Tufts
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
		if TerrainData.is_in_sawah(x, z) or _is_inside_pad(x, z, zones, -0.4):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.08
		var s: float = rng.randf_range(0.65, 1.45)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.85, s)), Vector3(x, y, z)))
	return out


static func _build_bushes_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_icoball(st, Vector3(0.0, 0.42, 0.0), Vector3(0.75, 0.52, 0.72))
	_add_icoball(st, Vector3(0.42, 0.34, 0.25), Vector3(0.52, 0.40, 0.48))
	_add_icoball(st, Vector3(-0.38, 0.32, -0.22), Vector3(0.48, 0.36, 0.45))
	st.generate_normals()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5505
	for _i in range(xforms.size()):
		cols.append(Color.from_hsv(rng.randf_range(0.24, 0.32), rng.randf_range(0.55, 0.74), rng.randf_range(0.62, 0.90)))
	_make_multimesh(parent, "VillageBushes", st.commit(), n_mats["bush"], xforms, cols)


static func _scatter_flowers(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Dictionary:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var palette: Array[Color] = [
		Color(0.95, 0.82, 0.16), # yellow marigold
		Color(0.94, 0.30, 0.46), # tropical pink hibiscus
		Color(0.98, 0.96, 0.90), # jasmine white
		Color(0.95, 0.46, 0.14), # orange kenikir
		Color(0.72, 0.34, 0.92), # violet wildflower
	]
	var tries: int = 0
	while xforms.size() < target and tries < target * 25:
		tries += 1
		var x: float = rng.randf_range(-88.0, 88.0)
		var z: float = rng.randf_range(-78.0, 82.0)
		var rd: float = TerrainData.road_distance(x, z)
		if rd < 2.8 or TerrainData.river_distance(x, z) < 4.6 or TerrainData.is_in_sawah(x, z):
			continue
		if _is_inside_pad(x, z, zones, -1.0):
			continue
		var y: float = TerrainData.get_height(x, z) + 0.04
		var s: float = rng.randf_range(0.75, 1.35)
		xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y, z)))
		colors.append(palette[rng.randi() % palette.size()])
	return {"xforms": xforms, "colors": colors}


static func _build_flowers_multimesh(parent: Node3D, data: Dictionary, n_mats: Dictionary) -> void:
	var xforms: Array[Transform3D] = data.xforms
	var colors: Array[Color] = data.colors
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lowpoly_octa(st, Vector3(0.0, 0.24, 0.0), 0.16)
	_add_lowpoly_octa(st, Vector3(0.22, 0.19, 0.14), 0.12)
	_add_lowpoly_octa(st, Vector3(-0.18, 0.20, -0.16), 0.13)
	st.generate_normals()
	_make_multimesh(parent, "WildFlowers", st.commit(), n_mats["flower"], xforms, colors)


static func _scatter_rocks(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 35:
		tries += 1
		var x: float = 0.0
		var z: float = 0.0
		if out.size() < 68:
			# Batu kali along river banks!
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
		var sx: float = rng.randf_range(0.45, 1.35)
		var sy: float = rng.randf_range(0.32, 0.85)
		var sz: float = rng.randf_range(0.45, 1.25)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, sy, sz)), Vector3(x, y, z)))
	return out


static func _build_rocks_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_icoball(st, Vector3(0.0, 0.35, 0.0), Vector3(0.9, 0.65, 0.82))
	st.generate_normals()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 6606
	for _i in range(xforms.size()):
		var v: float = rng.randf_range(0.56, 0.86)
		cols.append(Color(v, v * 0.97, v * 0.92))
	_make_multimesh(parent, "RiverRocks", st.commit(), n_mats["rock"], xforms, cols)


static func _scatter_grass_tufts(rng: RandomNumberGenerator, zones: Array[Dictionary], target: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var tries: int = 0
	while out.size() < target and tries < target * 20:
		tries += 1
		var x: float = rng.randf_range(-88.0, 88.0)
		var z: float = rng.randf_range(-78.0, 84.0)
		if TerrainData.road_distance(x, z) < 2.8 or TerrainData.river_distance(x, z) < 4.4 or TerrainData.is_in_sawah(x, z):
			continue
		if _is_inside_pad(x, z, zones, -1.2):
			continue
		var y: float = TerrainData.get_height(x, z) - 0.02
		var s: float = rng.randf_range(0.65, 1.30)
		out.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y, z)))
	return out


static func _build_grass_tufts_multimesh(parent: Node3D, xforms: Array[Transform3D], n_mats: Dictionary) -> void:
	if xforms.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):
		var a: float = float(i) * TAU / 4.0 + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		var s := Vector3(-sin(a), 0.0, cos(a))
		_tri(st, d * 0.04 - s * 0.14, d * 0.22 + Vector3.UP * 0.48, d * 0.04 + s * 0.14)
	st.generate_normals()
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7707
	for _i in range(xforms.size()):
		cols.append(Color.from_hsv(rng.randf_range(0.24, 0.31), rng.randf_range(0.55, 0.72), rng.randf_range(0.72, 1.0)))
	_make_multimesh(parent, "GrassTufts", st.commit(), n_mats["grass_tuft"], xforms, cols)


# ---------------------------------------------------------------------------
# 7. Concrete Utility Poles + Parabolic Catenary Cables
# ---------------------------------------------------------------------------

static func _build_utility_lines(parent: Node3D, n_mats: Dictionary) -> void:
	var ug := Node3D.new()
	ug.name = "UtilityLines"
	parent.add_child(ug)

	var cable_st := SurfaceTool.new()
	cable_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_cables: bool = false

	# Follow ROAD_POLYLINES[0] (main east-west) and [1] (uphill SD & Bukit)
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

		# Build parabolic catenary sagging cables between consecutive poles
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

	# Concrete tapered pole planted -1.5m deep into terrain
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

	# Steel cross-arm
	var arm := MeshInstance3D.new()
	var abm := BoxMesh.new()
	abm.size = Vector3(1.58, 0.10, 0.10)
	arm.mesh = abm
	arm.material_override = n_mats["metal_dark"]
	arm.position = Vector3(0.0, 6.68, 0.0)
	pg.add_child(arm)

	# 3 ceramic insulators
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
		# Crossed ribbon (vertical + horizontal strip) so wires read clearly from every camera angle!
		_tri(st, p0 - Vector3.UP * half_w, p1 + Vector3.UP * half_w, p0 + Vector3.UP * half_w)
		_tri(st, p0 - Vector3.UP * half_w, p1 - Vector3.UP * half_w, p1 + Vector3.UP * half_w)
		_tri(st, p0 - Vector3.RIGHT * half_w, p1 + Vector3.RIGHT * half_w, p0 + Vector3.RIGHT * half_w)
		_tri(st, p0 - Vector3.RIGHT * half_w, p1 - Vector3.RIGHT * half_w, p1 + Vector3.RIGHT * half_w)


# ---------------------------------------------------------------------------
# 8. Cast-Iron Street Lamps (22 warm shadow-free OmniLight3D!)
# ---------------------------------------------------------------------------

static func _build_street_lamps(parent: Node3D, n_mats: Dictionary, lamp_lights: Array[OmniLight3D], lamp_bulbs: Array[MeshInstance3D]) -> void:
	var lg := Node3D.new()
	lg.name = "VillageStreetLamps"
	parent.add_child(lg)

	# Carefully placed 22 street lamps along main road, bridges, SD, Mushola, Pos Ronda, & Bukit road
	var lamp_specs: Array = [
		# Main east-west road
		[-56.0, -7.2, 0.0],
		[-40.0, -8.2, 0.0],
		[-28.0, -7.0, 0.0],
		[-14.0, -6.5, 0.0],
		[0.0, -6.0, 0.0],
		[11.0, -5.2, 0.0],
		[22.0, -3.5, 0.0],
		[34.0, -4.5, 0.0],
		[46.0, -8.2, 0.0],
		# Near Warung & Rental PS
		[6.0, 4.2, PI],
		[26.0, 4.4, PI],
		# Near bridges & river road
		[-20.8, 3.0, -PI * 0.5],
		[-20.8, 16.5, -PI * 0.5],
		[-16.0, 21.0, PI],
		[-5.5, 20.5, PI],
		[14.0, 17.5, PI],
		# Branch to Mushola Al-Ikhlas
		[-34.5, -13.5, -0.5],
		[-41.5, -24.0, -0.6],
		# Uphill road to SD Negeri 01 & Gardu Pandang Bukit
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

	# Concrete collar base planted deep (-1.5m)
	var base := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.14
	bcm.bottom_radius = 0.20
	bcm.height = 1.9
	bcm.radial_segments = 8
	base.mesh = bcm
	base.material_override = n_mats["concrete_pole"]
	base.position = Vector3(0.0, -0.55, 0.0)
	sg.add_child(base)

	# Cast-iron pole
	var post := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.05
	pcm.bottom_radius = 0.075
	pcm.height = 4.4
	pcm.radial_segments = 8
	post.mesh = pcm
	post.material_override = n_mats["metal_dark"]
	post.position = Vector3(0.0, 2.4, 0.0)
	sg.add_child(post)

	# Curved gooseneck arm reaching toward the road (+Z local)
	var arm := MeshInstance3D.new()
	var acm := CylinderMesh.new()
	acm.top_radius = 0.036
	acm.bottom_radius = 0.042
	acm.height = 0.95
	acm.radial_segments = 6
	arm.mesh = acm
	arm.material_override = n_mats["metal_dark"]
	arm.position = Vector3(0.0, 4.65, 0.36)
	arm.rotation.x = 1.25
	sg.add_child(arm)

	# Conical lampshade reflector
	var shade := MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 0.09
	scm.bottom_radius = 0.26
	scm.height = 0.16
	scm.radial_segments = 10
	shade.mesh = scm
	shade.material_override = n_mats["metal_dark"]
	shade.position = Vector3(0.0, 4.70, 0.78)
	sg.add_child(shade)

	# Warm glowing bulb (individual emissive material for smooth dusk fade!)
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

	# Warm shadow-free OmniLight3D (fast on mobile gl_compatibility!)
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
# 9. Lightweight Locally-Pivoted Hero Sway Nodes
# ---------------------------------------------------------------------------

static func _build_hero_sway_props(parent: Node3D, n_mats: Dictionary, sway_nodes: Array[Node3D]) -> void:
	var spots: Array[Vector2] = [
		Vector2(-15.5, 4.5), Vector2(-14.5, 13.5), Vector2(-28.5, 5.5),
		Vector2(2.5, 13.5), Vector2(34.5, 14.5), Vector2(-3.0, -10.5),
		Vector2(47.0, -1.5), Vector2(-39.5, -18.0),
	]
	var reed_mesh := _create_banana_leaves_mesh()
	var stem_mesh := _create_banana_stem_mesh()
	for sp in spots:
		var gy: float = TerrainData.get_height(sp.x, sp.y) - 0.1
		var hn := Node3D.new()
		hn.position = Vector3(sp.x, gy, sp.y)
		hn.scale = Vector3(0.75, 0.75, 0.75)
		var s_mi := MeshInstance3D.new()
		s_mi.mesh = stem_mesh
		s_mi.material_override = n_mats["banana_stem"]
		hn.add_child(s_mi)
		var l_mi := MeshInstance3D.new()
		l_mi.mesh = reed_mesh
		l_mi.material_override = n_mats["banana_leaf"]
		hn.add_child(l_mi)
		parent.add_child(hn)
		sway_nodes.append(hn)


# ---------------------------------------------------------------------------
# Low-Poly Organic Geometry Builders
# ---------------------------------------------------------------------------

static func _add_taper_cyl(st: SurfaceTool, a: Vector3, b: Vector3, r_a: float, r_b: float, segs: int) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var p00 := a + (u * cos(a0) + v * sin(a0)) * r_a
		var p10 := a + (u * cos(a1) + v * sin(a1)) * r_a
		var p01 := b + (u * cos(a0) + v * sin(a0)) * r_b
		var p11 := b + (u * cos(a1) + v * sin(a1)) * r_b
		_tri(st, p10, p01, p00)
		_tri(st, p11, p01, p10)


static func _add_lowpoly_octa(st: SurfaceTool, center: Vector3, r: float) -> void:
	var t := center + Vector3(0.0, r, 0.0)
	var b := center + Vector3(0.0, -r, 0.0)
	var p0 := center + Vector3(r, 0.0, 0.0)
	var p1 := center + Vector3(0.0, 0.0, r)
	var p2 := center + Vector3(-r, 0.0, 0.0)
	var p3 := center + Vector3(0.0, 0.0, -r)
	# Upper & lower faces (CW from outside)
	_tri(st, p1, t, p0)
	_tri(st, p2, t, p1)
	_tri(st, p3, t, p2)
	_tri(st, p0, t, p3)
	_tri(st, p0, b, p1)
	_tri(st, p1, b, p2)
	_tri(st, p2, b, p3)
	_tri(st, p3, b, p0)


static func _add_icoball(st: SurfaceTool, center: Vector3, radii: Vector3) -> void:
	var rings: int = 4
	var segs: int = 7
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
				_tri(st, p00, p01, p10)
			if r_i < rings - 1:
				_tri(st, p10, p01, p11)
