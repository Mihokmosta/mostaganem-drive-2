extends Node3D

const ROADS_PATH := "res://mostaganem_roads.json"
const BLDG_PATH := "res://mostaganem_buildings.json"
const ROAD_W := {"motorway": 16.0, "trunk": 14.0, "primary": 12.0, "secondary": 10.0, "tertiary": 8.0}
const LAMP_TYPES := ["primary", "secondary", "trunk", "tertiary"]
const MAX_SPOTS := 16
const LAMP_RADIUS := 600.0

var car: VehicleBody3D
var cam: Camera3D
var lamps: PackedVector3Array = PackedVector3Array()
var spots: Array[SpotLight3D] = []
var refresh_t := 0.0

func _ready() -> void:
	_setup_environment()
	_add_ground()
	var roads = _load_json(ROADS_PATH)
	var blds = _load_json(BLDG_PATH)
	if roads:
		_build_roads(roads)
		_collect_lamps(roads)
	if blds:
		_build_buildings(blds)
	_make_spots()
	car = preload("res://car.gd").new()
	add_child(car)
	car.position = Vector3(0, 1.0, 0)
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()

func _load_json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: " + path)
		return null
	return JSON.parse_string(f.get_as_text())

func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.05, 0.08, 0.14)
	sky_mat.sky_horizon_color = Color(0.25, 0.22, 0.25)
	sky_mat.ground_horizon_color = Color(0.2, 0.18, 0.18)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.ssr_enabled = true
	env.glow_enabled = true
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_density = 0.0012
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.01
	env.volumetric_fog_albedo = Color(0.6, 0.6, 0.7)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-25, 40, 0)
	sun.light_energy = 0.25
	sun.shadow_enabled = true
	add_child(sun)

func _add_ground() -> void:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40000, 0.2, 40000)
	cs.shape = bs
	cs.position = Vector3(0, -0.2, 0)
	g.add_child(cs)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40000, 40000)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.35, 0.38, 0.3)
	pm.material = gm
	mi.mesh = pm
	g.add_child(mi)
	add_child(g)

func _v3(v: Vector2, y := 0.05) -> Vector3:
	return Vector3(v.x, y, v.y)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)

func _build_roads(d: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in d.roads:
		var h: float = ROAD_W.get(r.t, 6.0) * 0.5
		var p: Array = r.p
		for i in range(0, p.size() - 3, 2):
			var a := Vector2(p[i], p[i + 1])
			var b := Vector2(p[i + 2], p[i + 3])
			var dv := b - a
			if dv.length() < 0.5:
				continue
			var n := Vector2(-dv.y, dv.x).normalized() * h
			_quad(st, _v3(a + n), _v3(a - n), _v3(b - n), _v3(b + n))
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.13, 0.15)
	mat.roughness = 0.12
	mat.metallic_specular = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	_add_static(mesh, Vector3.ZERO)

func _build_buildings(d: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in d.buildings:
		var p: Array = b.p
		var n: int = p.size() / 2
		if n > 3 and p[0] == p[p.size() - 2] and p[1] == p[p.size() - 1]:
			n -= 1
		if n < 3:
			continue
		var pts := PackedVector2Array()
		for i in n:
			pts.append(Vector2(p[2 * i], p[2 * i + 1]))
		var h: float = b.h
		var col: Color = Color(b.c) if b.c else Color(0.85, 0.8, 0.7)
		var idx := Geometry2D.triangulate_polygon(pts)
		for k in range(0, idx.size(), 3):
			for j in 3:
				var v := pts[idx[k + j]]
				st.set_color(col)
				st.add_vertex(Vector3(v.x, h, v.y))
		for i in n:
			var a := pts[i]
			var c := pts[(i + 1) % n]
			for q in [Vector3(a.x, 0, a.y), Vector3(c.x, 0, c.y), Vector3(c.x, h, c.y), Vector3(a.x, 0, a.y), Vector3(c.x, h, c.y), Vector3(a.x, h, a.y)]:
				st.set_color(col)
				st.add_vertex(q)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)

func _add_static(mesh: Mesh, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)

func _collect_lamps(d: Dictionary) -> void:
	for r in d.roads:
		if not LAMP_TYPES.has(r.t):
			continue
		var p: Array = r.p
		for i in range(0, p.size() - 3, 2):
			var a := Vector2(p[i], p[i + 1])
			var b := Vector2(p[i + 2], p[i + 3])
			var L := a.distance_to(b)
			if L < 0.5:
				continue
			var s := 0.0
			while s < L:
				var q := a.lerp(b, s / L)
				lamps.append(Vector3(q.x, 7.5, q.y))
				s += 45.0

func _make_spots() -> void:
	for i in MAX_SPOTS:
		var s := SpotLight3D.new()
		s.light_color = Color(1.0, 0.82, 0.55)
		s.light_energy = 5.0
		s.spot_range = 28.0
		s.spot_angle = 38.0
		s.shadow_enabled = false
		s.rotation_degrees = Vector3(-90, 0, 0)
		s.visible = false
		add_child(s)
		spots.append(s)

func _update_spots(dt: float) -> void:
	refresh_t -= dt
	if refresh_t > 0.0 or lamps.is_empty():
		return
	refresh_t = 0.4
	var cp := car.global_position
	var near: Array = []
	for l in lamps:
		var dist := l.distance_squared_to(cp)
		if dist < LAMP_RADIUS * LAMP_RADIUS:
			near.append([dist, l])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in MAX_SPOTS:
		if i < near.size():
			spots[i].global_position = near[i][1]
			spots[i].visible = true
		else:
			spots[i].visible = false

func _process(dt: float) -> void:
	_update_spots(dt)
	var k: float = clamp(car.linear_velocity.length() / 50.0, 0.0, 1.0)
	var target: Vector3 = car.to_global(Vector3(0, 2.6 - k * 0.8, 6.5 + k * 3.0))
	cam.global_position = cam.global_position.lerp(target, 1.0 - exp(-8.0 * dt))
	cam.look_at(car.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	cam.fov = lerp(cam.fov, 60.0 + k * 15.0, 1.0 - exp(-3.0 * dt))
