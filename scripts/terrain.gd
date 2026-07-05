class_name Terrain
extends Node3D
## 程序化开放世界地形:围绕玩家流式加载/卸载区块。
## 高度由多层噪声(大陆 + 丘陵 + 山脉)叠加而成,纯函数式,
## 因此任意坐标的高度不依赖已生成的区块;树木与岩石按区块种子确定性散布。

const CHUNK_SIZE := 64.0
const CHUNK_RES := 33                  # 每边顶点数(32 个 2m 格子)
const VIEW_DISTANCE := 6               # 加载半径(单位:区块)
const CHUNKS_PER_FRAME := 2            # 每帧最多生成的区块数,防止卡顿
const WATER_LEVEL := 0.0               # 与 main.gd / player.gd 保持一致
const WORLD_SEED := 20260705

const COLOR_SAND := Color(0.78, 0.72, 0.52)
const COLOR_GRASS := Color(0.32, 0.52, 0.24)
const COLOR_ROCK := Color(0.46, 0.44, 0.42)
const COLOR_SNOW := Color(0.92, 0.94, 0.97)

var _continent := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _mountains := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _jitter := FastNoiseLite.new()

var _chunks := {}                      # Vector2i -> StaticBody3D
var _queue: Array[Vector2i] = []
var _last_center := Vector2i(1 << 30, 1 << 30)
var _player: Node3D

var _ground_material := StandardMaterial3D.new()
var _tree_mesh: ArrayMesh
var _rock_mesh: ArrayMesh


func _ready() -> void:
	_setup_noise()
	_ground_material.vertex_color_use_as_albedo = true
	_ground_material.vertex_color_is_srgb = true
	_ground_material.roughness = 1.0
	_tree_mesh = _build_tree_mesh()
	_rock_mesh = _build_rock_mesh()


func _process(_delta: float) -> void:
	if _player == null:
		return
	var center := _to_chunk(_player.global_position)
	if center != _last_center:
		_last_center = center
		_refresh(center)
	var budget := CHUNKS_PER_FRAME
	while budget > 0 and not _queue.is_empty():
		var coord: Vector2i = _queue.pop_front()
		if not _chunks.has(coord):
			_build_chunk(coord)
			budget -= 1


func set_player(player: Node3D) -> void:
	_player = player


## 同步生成出生点附近的区块,保证玩家落地前脚下已有碰撞体
func build_initial(center: Vector3) -> void:
	var cc := _to_chunk(center)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var coord := cc + Vector2i(dx, dz)
			if not _chunks.has(coord):
				_build_chunk(coord)


## 世界任意点的地形高度(纯噪声函数)
func get_height(x: float, z: float) -> float:
	var c := _continent.get_noise_2d(x, z)
	var h := c * 10.0 + 3.0
	h += _hills.get_noise_2d(x, z) * 6.0
	var mountain_mask := smoothstep(0.0, 0.55, c)
	if mountain_mask > 0.001:
		var ridge := _mountains.get_noise_2d(x, z) * 0.5 + 0.5
		h += ridge * ridge * 58.0 * mountain_mask
	return h


func _setup_noise() -> void:
	_continent.seed = WORLD_SEED
	_continent.frequency = 0.001
	_continent.fractal_octaves = 3

	_hills.seed = WORLD_SEED + 1
	_hills.frequency = 0.008
	_hills.fractal_octaves = 5

	_mountains.seed = WORLD_SEED + 2
	_mountains.frequency = 0.003
	_mountains.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_mountains.fractal_octaves = 4

	_forest.seed = WORLD_SEED + 3
	_forest.frequency = 0.004
	_forest.fractal_octaves = 2

	_jitter.seed = WORLD_SEED + 4
	_jitter.frequency = 0.09
	_jitter.fractal_octaves = 1


func _to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CHUNK_SIZE), floori(pos.z / CHUNK_SIZE))


func _refresh(center: Vector2i) -> void:
	# 卸载超出范围的区块
	for coord: Vector2i in _chunks.keys():
		var d: Vector2i = (coord - center).abs()
		if maxi(d.x, d.y) > VIEW_DISTANCE + 1:
			_chunks[coord].queue_free()
			_chunks.erase(coord)
	# 缺失的区块按由近到远排队生成
	var wanted: Array[Vector2i] = []
	for dz in range(-VIEW_DISTANCE, VIEW_DISTANCE + 1):
		for dx in range(-VIEW_DISTANCE, VIEW_DISTANCE + 1):
			var coord := center + Vector2i(dx, dz)
			if not _chunks.has(coord):
				wanted.append(coord)
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - center).length_squared() < (b - center).length_squared())
	_queue = wanted


func _build_chunk(coord: Vector2i) -> void:
	var step := CHUNK_SIZE / float(CHUNK_RES - 1)
	var origin := Vector3(coord.x * CHUNK_SIZE, 0.0, coord.y * CHUNK_SIZE)

	# 采样高度网格
	var heights := PackedFloat32Array()
	heights.resize(CHUNK_RES * CHUNK_RES)
	for z in CHUNK_RES:
		for x in CHUNK_RES:
			heights[z * CHUNK_RES + x] = get_height(origin.x + x * step, origin.z + z * step)

	# 低多边形平直着色:每个三角形使用独立顶点与面法线
	var cells := CHUNK_RES - 1
	var vcount := cells * cells * 6
	var verts := PackedVector3Array()
	verts.resize(vcount)
	var normals := PackedVector3Array()
	normals.resize(vcount)
	var colors := PackedColorArray()
	colors.resize(vcount)

	var i := 0
	for z in cells:
		for x in cells:
			var p00 := Vector3(x * step, heights[z * CHUNK_RES + x], z * step)
			var p10 := Vector3((x + 1) * step, heights[z * CHUNK_RES + x + 1], z * step)
			var p01 := Vector3(x * step, heights[(z + 1) * CHUNK_RES + x], (z + 1) * step)
			var p11 := Vector3((x + 1) * step, heights[(z + 1) * CHUNK_RES + x + 1], (z + 1) * step)
			# 两个三角形,从上方看为顺时针(Godot 的正面)
			for tri: Array in [[p00, p10, p01], [p10, p11, p01]]:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var c: Vector3 = tri[2]
				var n := (c - a).cross(b - a).normalized()
				var fc := (a + b + c) / 3.0
				var col := _face_color(fc.y, n.y, origin.x + fc.x, origin.z + fc.z)
				verts[i] = a
				verts[i + 1] = b
				verts[i + 2] = c
				normals[i] = n
				normals[i + 1] = n
				normals[i + 2] = n
				colors[i] = col
				colors[i + 1] = col
				colors[i + 2] = col
				i += 3

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _ground_material)

	var body := StaticBody3D.new()
	body.position = origin

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)

	# 碰撞体直接使用渲染网格的三角形,保证与所见完全一致
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(verts)
	shape.backface_collision = true
	var col_shape := CollisionShape3D.new()
	col_shape.shape = shape
	body.add_child(col_shape)

	_scatter(body, coord, origin)

	add_child(body)
	_chunks[coord] = body


func _face_color(h: float, ny: float, wx: float, wz: float) -> Color:
	var j := _jitter.get_noise_2d(wx, wz)  # -1..1,打散色带边界并做颜色变化
	var col: Color
	if h < WATER_LEVEL + 1.0 + j * 0.5:
		col = COLOR_SAND
	elif h > 40.0 + j * 5.0:
		col = COLOR_SNOW
	else:
		col = COLOR_GRASS.darkened(clampf(j, 0.0, 1.0) * 0.18).lightened(clampf(-j, 0.0, 1.0) * 0.08)
		col = col.lerp(COLOR_ROCK, clampf((h - 24.0) / 16.0, 0.0, 1.0))
	if ny < 0.72 and h > WATER_LEVEL + 1.0:
		col = col.lerp(COLOR_ROCK, clampf((0.72 - ny) * 5.0, 0.0, 1.0))
	return col


func _surface_normal(x: float, z: float) -> Vector3:
	const E := 1.2
	return Vector3(
		get_height(x - E, z) - get_height(x + E, z),
		2.0 * E,
		get_height(x, z - E) - get_height(x, z + E)
	).normalized()


## 在区块内确定性散布树木与岩石(MultiMesh,单次绘制)
func _scatter(parent: Node3D, coord: Vector2i, origin: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(coord) + WORLD_SEED

	var forest := _forest.get_noise_2d(origin.x + CHUNK_SIZE * 0.5, origin.z + CHUNK_SIZE * 0.5)
	var tree_target := int(smoothstep(-0.35, 0.6, forest) * 42.0)
	var tree_transforms: Array[Transform3D] = []
	for attempt in tree_target * 2:
		if tree_transforms.size() >= tree_target:
			break
		var lx := rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		var lz := rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		var h := get_height(origin.x + lx, origin.z + lz)
		if h < WATER_LEVEL + 1.3 or h > 34.0:
			continue
		if _surface_normal(origin.x + lx, origin.z + lz).y < 0.82:
			continue
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4))
		tree_transforms.append(Transform3D(basis, Vector3(lx, h - 0.15, lz)))
	_add_multimesh(parent, _tree_mesh, tree_transforms)

	var rock_target := rng.randi_range(0, 6)
	var rock_transforms: Array[Transform3D] = []
	for attempt in rock_target * 2:
		if rock_transforms.size() >= rock_target:
			break
		var lx := rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		var lz := rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		var h := get_height(origin.x + lx, origin.z + lz)
		if h < WATER_LEVEL - 2.0 or h > 55.0:
			continue
		var s := Vector3(rng.randf_range(0.5, 2.2), rng.randf_range(0.4, 1.6), rng.randf_range(0.5, 2.2))
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(s)
		rock_transforms.append(Transform3D(basis, Vector3(lx, h - 0.2, lz)))
	_add_multimesh(parent, _rock_mesh, rock_transforms)


func _add_multimesh(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)


func _build_tree_mesh() -> ArrayMesh:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.25, 0.16)
	trunk_mat.roughness = 1.0
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.16, 0.38, 0.17)
	leaf_mat.roughness = 1.0

	var mesh := ArrayMesh.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.3
	trunk.height = 2.4
	trunk.radial_segments = 6
	trunk.rings = 1
	_append_flat(mesh, trunk, Vector3(0.0, 1.2, 0.0), trunk_mat)

	# 三层锥形树冠,松树造型
	var layers := [Vector2(1.6, 2.4), Vector2(1.25, 2.0), Vector2(0.85, 1.6)]
	var y := 2.2
	for s: Vector2 in layers:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = s.x
		cone.height = s.y
		cone.radial_segments = 7
		cone.rings = 1
		_append_flat(mesh, cone, Vector3(0.0, y + s.y * 0.5, 0.0), leaf_mat)
		y += s.y * 0.55
	return mesh


func _build_rock_mesh() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.43, 0.41)
	mat.roughness = 1.0
	var mesh := ArrayMesh.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 1.5
	ball.radial_segments = 7
	ball.rings = 4
	_append_flat(mesh, ball, Vector3(0.0, 0.35, 0.0), mat)
	return mesh


## 将内置几何体转为平直着色的表面追加到 mesh 上
func _append_flat(mesh: ArrayMesh, source: PrimitiveMesh, offset: Vector3, material: Material) -> void:
	var st := SurfaceTool.new()
	st.create_from(source, 0)
	st.deindex()
	var arrays := st.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, verts.size(), 3):
		var n := (verts[t + 2] - verts[t]).cross(verts[t + 1] - verts[t]).normalized()
		normals[t] = n
		normals[t + 1] = n
		normals[t + 2] = n
		verts[t] += offset
		verts[t + 1] += offset
		verts[t + 2] += offset
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var surface := mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(surface, material)
