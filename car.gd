extends VehicleBody3D

const MAX_ENGINE := 4200.0
const MAX_STEER := 0.55
const MAX_BRAKE := 45.0

func _ready() -> void:
	mass = 1250.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.5, 0)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.9, 0.6, 4.2)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.75, 0.08, 0.08)
	paint.metallic = 0.6
	paint.roughness = 0.25
	bm.material = paint
	body.mesh = bm
	body.position = Vector3(0, 0.75, 0)
	add_child(body)
	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.6, 0.5, 2.0)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.06, 0.08)
	glass.metallic = 0.9
	glass.roughness = 0.05
	cm.material = glass
	cab.mesh = cm
	cab.position = Vector3(0, 1.3, -0.2)
	add_child(cab)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.9, 4.2)
	cs.shape = box
	cs.position = Vector3(0, 0.8, 0)
	add_child(cs)
	for p in [Vector3(-0.85, 0.3, 1.35), Vector3(0.85, 0.3, 1.35), Vector3(-0.85, 0.3, -1.35), Vector3(0.85, 0.3, -1.35)]:
		var w := VehicleWheel3D.new()
		w.position = p
		w.use_as_traction = p.z < 0.0
		w.use_as_steering = p.z > 0.0
		w.wheel_radius = 0.34
		w.wheel_rest_length = 0.2
		w.wheel_friction_slip = 1.8
		w.suspension_stiffness = 50.0
		w.suspension_travel = 0.15
		w.damping_compression = 0.9
		w.damping_relaxation = 1.1
		var wm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.34
		cyl.height = 0.26
		wm.mesh = cyl
		wm.rotation_degrees.z = 90.0
		w.add_child(wm)
		add_child(w)

func _physics_process(delta: float) -> void:
	var gas := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var brk := Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	var left := Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var right := Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	var speed_kmh := linear_velocity.length() * 3.6
	var fwd_speed := linear_velocity.dot(-global_transform.basis.z)
	var steer_in := (1.0 if left else 0.0) - (1.0 if right else 0.0)
	steering = lerp(steering, steer_in * MAX_STEER / (1.0 + speed_kmh / 120.0), 1.0 - exp(-8.0 * delta))
	engine_force = 0.0
	brake = 2.0
	if gas and fwd_speed > -2.0:
		engine_force = MAX_ENGINE * clamp(1.0 - speed_kmh / 230.0, 0.0, 1.0)
		brake = 0.0
	elif brk:
		brake = 0.0
		if fwd_speed > 1.0:
			brake = MAX_BRAKE
		else:
			engine_force = -MAX_ENGINE * 0.4
