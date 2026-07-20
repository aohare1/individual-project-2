extends Node3D
## Pool table simulation: RigidBody3D balls/cue/table, pocket removal, cue ball respawn.

const BALL_MASS_MIN := 0.160 # kg (160 g)
const BALL_MASS_MAX := 0.170 # kg (170 g)
const CUE_MASS_MIN := 0.510 # kg (510 g)
const CUE_MASS_MAX := 0.595 # kg (595 g)
const BALL_RADIUS := 0.285 # matches imported Sphere scale on ball models

const BALL_SCENE_PATHS: Array[String] = [
	"res://Models/1_ball.blend",
	"res://Models/2_ball.blend",
	"res://Models/3_ball.blend",
	"res://Models/4_ball.blend",
	"res://Models/5_ball.blend",
	"res://Models/6_ball.blend",
	"res://Models/7_ball.blend",
	"res://Models/8_ball.blend",
	"res://Models/9_ball.blend",
	"res://Models/10_ball.blend",
	"res://Models/11_ball.blend",
	"res://Models/12_ball.blend",
	"res://Models/13_ball.blend",
	"res://Models/14_ball.blend",
	"res://Models/15_ball.blend",
]

@onready var world: Node3D = $World
@onready var charge_label: Label = $UI/ChargeLabel

var _ball_mat: PhysicsMaterial
var _table_mat: PhysicsMaterial
var _cue_mat: PhysicsMaterial
var _cue: RigidBody3D
var _cue_ball_spawn: Vector3 = Vector3(0.0, 0.0, 0.85)
var _table_surface_y: float = 0.15


func _ready() -> void:
	_ball_mat = ModelUtils.make_physics_material(0.2, 0.95) # low friction, high bounce
	_table_mat = ModelUtils.make_physics_material(0.35, 0.05) # felt: grip, little bounce
	_cue_mat = ModelUtils.make_physics_material(0.45, 0.1)

	_setup_environment()
	_setup_table()
	_setup_pockets()
	_setup_object_balls()
	_spawn_cue_ball()
	_setup_cue()


func _process(_delta: float) -> void:
	if _cue and charge_label and _cue.has_method("get_charge_ratio"):
		var r: float = _cue.get_charge_ratio()
		if r > 0.0:
			charge_label.text = "Strike power: %d%% (release Space)" % int(r * 100.0)
		else:
			charge_label.text = "WASD move | Arrows aim | Hold Space to charge shot"


func _setup_environment() -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 35, 0)
	light.light_energy = 1.2
	light.shadow_enabled = true
	add_child(light)

	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 3, 0)
	fill.light_energy = 0.6
	fill.omni_range = 12.0
	add_child(fill)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 4.2, 3.8)
	cam.current = true
	add_child(cam)
	cam.look_at(Vector3(0, 0.2, 0))

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.12, 0.14, 0.18)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.48, 0.55)
	environment.ambient_light_energy = 0.55
	env.environment = environment
	add_child(env)


func _setup_table() -> void:
	var body := RigidBody3D.new()
	body.name = "Table"
	body.mass = 200.0 # heavy so it never moves
	body.freeze = true
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.physics_material_override = _table_mat
	body.collision_layer = 1
	body.collision_mask = 1

	var visual: Node = load("res://Models/Table.blend").instantiate()
	body.add_child(visual)
	# Assignment: trimesh collision for the table
	ModelUtils.add_trimesh_collisions(visual)

	world.add_child(body)
	_table_surface_y = 0.15
	# Ball centers sit one radius above the felt.
	_cue_ball_spawn = Vector3(0.0, _table_surface_y + BALL_RADIUS, 0.9)


func _setup_pockets() -> void:
	# Six pocket sensors near corners and side midpoints of the table AABB.
	# Table half-extents from model scale: x≈0.685, z≈1.37
	# Positions near pocket centers on the imported table (felt top ≈ y 0.15).
	var hx := 0.60
	var hz := 1.25
	var py := _table_surface_y + 0.02
	var positions: Array[Vector3] = [
		Vector3(-hx, py, -hz),
		Vector3(hx, py, -hz),
		Vector3(-hx, py, hz),
		Vector3(hx, py, hz),
		Vector3(-hx, py, 0.0),
		Vector3(hx, py, 0.0),
	]

	for i in positions.size():
		var area := Area3D.new()
		area.name = "Pocket_%d" % i
		area.position = positions[i]
		area.monitoring = true
		area.monitorable = false
		area.collision_layer = 0
		area.collision_mask = 1

		var col := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.30
		col.shape = sphere
		area.add_child(col)

		area.body_entered.connect(_on_pocket_body_entered)
		world.add_child(area)


func _setup_object_balls() -> void:
	var spacing := BALL_RADIUS * 2.05
	var apex := Vector3(0.0, _table_surface_y + BALL_RADIUS, -0.55)
	var index := 0
	for row in range(5):
		var count := row + 1
		for col in range(count):
			if index >= BALL_SCENE_PATHS.size():
				return
			var x := (col - (count - 1) * 0.5) * spacing
			var z := apex.z - row * spacing * 0.866 # cos(30°) packing
			var pos := Vector3(apex.x + x, apex.y, z)
			var mass := randf_range(BALL_MASS_MIN, BALL_MASS_MAX)
			var path := BALL_SCENE_PATHS[index]
			var ball := _create_ball_from_model(path, pos, mass, false)
			world.add_child(ball)
			index += 1


func _spawn_cue_ball() -> void:
	# No white-ball model was provided — procedural sphere matching other ball size.
	var body := RigidBody3D.new()
	body.name = "CueBall"
	body.mass = randf_range(BALL_MASS_MIN, BALL_MASS_MAX)
	body.physics_material_override = _ball_mat
	body.continuous_cd = true
	body.linear_damp = 0.35
	body.angular_damp = 0.6
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("balls")
	body.add_to_group("cue_ball")

	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = BALL_RADIUS
	mesh.height = BALL_RADIUS * 2.0
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.95, 0.92)
	mat.roughness = 0.25
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	col.shape = sphere
	body.add_child(col)

	body.position = _cue_ball_spawn
	world.add_child(body)


func _create_ball_from_model(path: String, pos: Vector3, mass: float, is_cue: bool) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = path.get_file().get_basename()
	body.mass = mass
	body.physics_material_override = _ball_mat
	body.continuous_cd = true
	body.linear_damp = 0.35
	body.angular_damp = 0.6
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("balls")
	if is_cue:
		body.add_to_group("cue_ball")

	var visual: Node = load(path).instantiate()
	# Imported scenes may include Camera/Light — keep only mesh content.
	_strip_non_mesh_nodes(visual)
	body.add_child(visual)

	# Assignment: spherical collision for balls
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	col.shape = sphere
	body.add_child(col)

	body.position = pos
	return body


func _strip_non_mesh_nodes(node: Node) -> void:
	var to_remove: Array[Node] = []
	for child in node.get_children():
		if child is Camera3D or child is Light3D or child is DirectionalLight3D \
				or child is OmniLight3D or child is SpotLight3D:
			to_remove.append(child)
		else:
			_strip_non_mesh_nodes(child)
	for n in to_remove:
		n.free()


func _setup_cue() -> void:
	var body := RigidBody3D.new()
	body.name = "Cue"
	body.set_script(load("res://scripts/cue_controller.gd"))
	body.mass = randf_range(CUE_MASS_MIN, CUE_MASS_MAX)
	body.physics_material_override = _cue_mat
	body.collision_layer = 1
	body.collision_mask = 1
	body.continuous_cd = true

	var visual: Node = load("res://Models/Cue.blend").instantiate()
	_strip_non_mesh_nodes(visual)
	body.add_child(visual)
	# Assignment: trimesh collision for the cue
	ModelUtils.add_trimesh_collisions(visual)
	# Small tip sphere so dynamic strikes register reliably (Jolt/Godot
	# treat pure concave/trimesh as static-friendly geometry).
	var tip_col := CollisionShape3D.new()
	tip_col.name = "TipSphere"
	var tip_shape := SphereShape3D.new()
	tip_shape.radius = 0.04
	tip_col.shape = tip_shape
	tip_col.position = Vector3(0.0, 0.0, 0.64) # tip offset from Cue.blend
	body.add_child(tip_col)

	# Start behind the cue ball, tip toward the rack.
	body.position = Vector3(0.0, _table_surface_y + BALL_RADIUS + 0.05, 1.55)
	body.rotation = Vector3(-0.08, 0.0, 0.0)
	# hover_height export on script
	body.set("hover_height", _table_surface_y + BALL_RADIUS + 0.05)

	world.add_child(body)
	_cue = body


func _on_pocket_body_entered(body: Node3D) -> void:
	if body == null or not body.is_in_group("balls"):
		return
	var was_cue := body.is_in_group("cue_ball")
	# Remove pocketed balls from memory (free the node).
	body.queue_free()
	if was_cue:
		# Recreate cue ball at the foot spot after it falls in.
		call_deferred("_spawn_cue_ball")
