extends SceneTree
## Bake editor-ready scenes. Run:
## godot --path . --headless -s res://tools/bake_scenes.gd

# Models are oversized vs the table; scale balls so a rack fits on the felt.
const MODEL_BALL_RADIUS := 0.285
const BALL_RADIUS := 0.07
const BALL_VISUAL_SCALE := BALL_RADIUS / MODEL_BALL_RADIUS
const TABLE_SURFACE_Y := 0.15
const BALL_Y := TABLE_SURFACE_Y + BALL_RADIUS

const BALL_PATHS: Array[String] = [
	"res://Models/1_ball.blend", "res://Models/2_ball.blend", "res://Models/3_ball.blend",
	"res://Models/4_ball.blend", "res://Models/5_ball.blend", "res://Models/6_ball.blend",
	"res://Models/7_ball.blend", "res://Models/8_ball.blend", "res://Models/9_ball.blend",
	"res://Models/10_ball.blend", "res://Models/11_ball.blend", "res://Models/12_ball.blend",
	"res://Models/13_ball.blend", "res://Models/14_ball.blend", "res://Models/15_ball.blend",
]


func _initialize() -> void:
	print("Baking editor scenes (scaled balls + solid table bed)...")
	DirAccess.make_dir_recursive_absolute("res://scenes/balls")
	_bake_table()
	_bake_cue()
	_bake_cue_ball()
	for i in BALL_PATHS.size():
		_bake_object_ball(i + 1, BALL_PATHS[i])
	_write_main_tscn()
	print("Done.")
	quit()


func _strip_cameras_lights(node: Node) -> void:
	var remove: Array[Node] = []
	for child in node.get_children():
		if child is Camera3D or child is Light3D:
			remove.append(child)
		else:
			_strip_cameras_lights(child)
	for n in remove:
		n.free()


func _add_trimesh_under_meshes(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var shape: Shape3D = mi.mesh.create_trimesh_shape()
				if shape != null:
					var col := CollisionShape3D.new()
					col.name = "TrimeshCollision"
					col.shape = shape
					mi.add_child(col)
		for c in n.get_children():
			stack.append(c)


func _set_owners(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_set_owners(child, root)


func _save_scene(root: Node, path: String) -> void:
	_set_owners(root, root)
	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("pack failed: " + path)
		return
	print(path, " -> ", ResourceSaver.save(packed, path))


func _bake_table() -> void:
	var body := RigidBody3D.new()
	body.name = "Table"
	body.mass = 200.0
	body.freeze = true
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.physics_material_override = load("res://physics/table_physics.tres")
	body.collision_layer = 1
	body.collision_mask = 1

	var visual: Node = load("res://Models/Table.blend").instantiate()
	visual.name = "TableModel"
	body.add_child(visual)
	_add_trimesh_under_meshes(visual)

	# Solid bed matching the felt (table half-size ≈ 0.685 x 0.15 x 1.37).
	# Top of this box is the surface balls rest on.
	var bed := CollisionShape3D.new()
	bed.name = "BedCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(1.20, 0.30, 2.50)
	bed.shape = box
	bed.position = Vector3(0.0, TABLE_SURFACE_Y - box.size.y * 0.5, 0.0)
	body.add_child(bed)

	# Rails / cushions around the playable area.
	_add_box(body, "CushionN", Vector3(0, TABLE_SURFACE_Y + 0.08, -1.30), Vector3(1.25, 0.16, 0.10))
	_add_box(body, "CushionS", Vector3(0, TABLE_SURFACE_Y + 0.08, 1.30), Vector3(1.25, 0.16, 0.10))
	_add_box(body, "CushionW", Vector3(-0.62, TABLE_SURFACE_Y + 0.08, 0), Vector3(0.10, 0.16, 2.45))
	_add_box(body, "CushionE", Vector3(0.62, TABLE_SURFACE_Y + 0.08, 0), Vector3(0.10, 0.16, 2.45))

	_save_scene(body, "res://scenes/table.tscn")
	body.free()


func _add_box(body: RigidBody3D, p_name: String, pos: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = p_name
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	body.add_child(col)


func _bake_cue() -> void:
	var body := RigidBody3D.new()
	body.name = "Cue"
	body.mass = 0.55
	body.freeze = true
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.gravity_scale = 0.0
	body.continuous_cd = true
	body.physics_material_override = load("res://physics/cue_physics.tres")
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_script(load("res://scripts/cue_controller.gd"))
	body.set("hover_height", BALL_Y + 0.02)
	body.set("move_speed", 1.8)
	body.set("turn_speed", 1.8)
	body.set("charge_rate", 5.0)
	body.set("max_strike_impulse", 3.5)

	var visual: Node = load("res://Models/Cue.blend").instantiate()
	visual.name = "CueModel"
	_strip_cameras_lights(visual)
	body.add_child(visual)
	_add_trimesh_under_meshes(visual)

	var tip := CollisionShape3D.new()
	tip.name = "TipSphere"
	var tip_shape := SphereShape3D.new()
	tip_shape.radius = 0.03
	tip.shape = tip_shape
	tip.position = Vector3(0, 0, 0.64)
	body.add_child(tip)

	body.position = Vector3(0.0, BALL_Y + 0.02, 0.95)
	body.rotation = Vector3(-0.05, PI, 0.0) # tip toward the rack (-Z)

	_save_scene(body, "res://scenes/cue.tscn")
	body.free()


func _bake_cue_ball() -> void:
	var body := _make_ball_body("CueBall", 0.165, true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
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
	col.name = "SphereCollision"
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	col.shape = sphere
	body.add_child(col)

	body.position = Vector3(0.0, BALL_Y, 0.55)
	_save_scene(body, "res://scenes/cue_ball.tscn")
	body.free()


func _bake_object_ball(number: int, path: String) -> void:
	var body := _make_ball_body("%d_ball" % number, 0.160 + (number - 1) * 0.0007, false)
	var visual: Node3D = load(path).instantiate() as Node3D
	visual.name = "BallModel"
	_strip_cameras_lights(visual)
	# Shrink oversized imported sphere so balls fit on the table.
	visual.scale = Vector3.ONE * BALL_VISUAL_SCALE
	body.add_child(visual)

	var col := CollisionShape3D.new()
	col.name = "SphereCollision"
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	col.shape = sphere
	body.add_child(col)

	_save_scene(body, "res://scenes/balls/%d_ball.tscn" % number)
	body.free()


func _make_ball_body(p_name: String, mass: float, is_cue: bool) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = p_name
	body.mass = mass
	body.continuous_cd = true
	body.can_sleep = true
	body.linear_damp = 0.5
	body.angular_damp = 0.8
	body.physics_material_override = load("res://physics/ball_physics.tres")
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("balls", true)
	if is_cue:
		body.add_to_group("cue_ball", true)
	return body


func _rack_positions() -> Array[Vector3]:
	var spacing := BALL_RADIUS * 2.05
	var apex := Vector3(0.0, BALL_Y, -0.35)
	var positions: Array[Vector3] = []
	for row in range(5):
		var count := row + 1
		for col in range(count):
			var x := (col - (count - 1) * 0.5) * spacing
			var z := apex.z - row * spacing * 0.866
			positions.append(Vector3(apex.x + x, apex.y, z))
	return positions


func _write_main_tscn() -> void:
	# Hand-written main scene: instances only (no embedded mesh bloat).
	var positions := _rack_positions()
	var lines: PackedStringArray = []
	lines.append("[gd_scene load_steps=20 format=3 uid=\"uid://billiards_main\"]")
	lines.append("")
	lines.append("[ext_resource type=\"Script\" path=\"res://scripts/main.gd\" id=\"1_main\"]")
	lines.append("[ext_resource type=\"PackedScene\" path=\"res://scenes/table.tscn\" id=\"2_table\"]")
	lines.append("[ext_resource type=\"PackedScene\" path=\"res://scenes/cue.tscn\" id=\"3_cue\"]")
	lines.append("[ext_resource type=\"PackedScene\" path=\"res://scenes/cue_ball.tscn\" id=\"4_cueball\"]")
	for i in range(1, 16):
		lines.append("[ext_resource type=\"PackedScene\" path=\"res://scenes/balls/%d_ball.tscn\" id=\"b%d\"]" % [i, i])
	lines.append("")
	lines.append("[sub_resource type=\"Environment\" id=\"Environment_main\"]")
	lines.append("background_mode = 1")
	lines.append("background_color = Color(0.12, 0.14, 0.18, 1)")
	lines.append("ambient_light_source = 2")
	lines.append("ambient_light_color = Color(0.5, 0.52, 0.58, 1)")
	lines.append("ambient_light_energy = 0.65")
	lines.append("")
	lines.append("[sub_resource type=\"SphereShape3D\" id=\"SphereShape3D_pocket\"]")
	lines.append("radius = 0.14")
	lines.append("")
	lines.append("[node name=\"Main\" type=\"Node3D\"]")
	lines.append("script = ExtResource(\"1_main\")")
	lines.append("")
	lines.append("[node name=\"WorldEnvironment\" type=\"WorldEnvironment\" parent=\".\"]")
	lines.append("environment = SubResource(\"Environment_main\")")
	lines.append("")
	lines.append("[node name=\"Sun\" type=\"DirectionalLight3D\" parent=\".\"]")
	lines.append("transform = Transform3D(0.766, -0.492, 0.413, 0, 0.643, 0.766, -0.643, -0.587, 0.492, 0, 3, 0)")
	lines.append("light_energy = 1.25")
	lines.append("shadow_enabled = true")
	lines.append("")
	lines.append("[node name=\"FillLight\" type=\"OmniLight3D\" parent=\".\"]")
	lines.append("transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.8, 0)")
	lines.append("light_energy = 0.55")
	lines.append("omni_range = 8.0")
	lines.append("")
	# Close overhead view of the full table
	lines.append("[node name=\"Camera3D\" type=\"Camera3D\" parent=\".\"]")
	lines.append("transform = Transform3D(1, 0, 0, 0, 0.2588, 0.9659, 0, -0.9659, 0.2588, 0, 1.55, 0.95)")
	lines.append("current = true")
	lines.append("fov = 50.0")
	lines.append("")
	lines.append("[node name=\"World\" type=\"Node3D\" parent=\".\"]")
	lines.append("")
	lines.append("[node name=\"Table\" parent=\"World\" instance=ExtResource(\"2_table\")]")
	lines.append("")
	lines.append("[node name=\"Cue\" parent=\"World\" instance=ExtResource(\"3_cue\")]")
	lines.append("")
	lines.append("[node name=\"CueBall\" parent=\"World\" instance=ExtResource(\"4_cueball\")]")
	lines.append("")
	for i in positions.size():
		var p: Vector3 = positions[i]
		lines.append("[node name=\"%d_ball\" parent=\"World\" instance=ExtResource(\"b%d\")]" % [i + 1, i + 1])
		lines.append("transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)" % [p.x, p.y, p.z])
		lines.append("")
	lines.append("[node name=\"Pockets\" type=\"Node3D\" parent=\"World\"]")
	lines.append("")
	var pockets: Array[Vector3] = [
		Vector3(-0.55, 0.18, -1.20), Vector3(0.55, 0.18, -1.20),
		Vector3(-0.55, 0.18, 1.20), Vector3(0.55, 0.18, 1.20),
		Vector3(-0.55, 0.18, 0.0), Vector3(0.55, 0.18, 0.0),
	]
	for i in pockets.size():
		var pp: Vector3 = pockets[i]
		lines.append("[node name=\"Pocket_%d\" type=\"Area3D\" parent=\"World/Pockets\"]" % i)
		lines.append("transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)" % [pp.x, pp.y, pp.z])
		lines.append("collision_layer = 0")
		lines.append("monitorable = false")
		lines.append("")
		lines.append("[node name=\"CollisionShape3D\" type=\"CollisionShape3D\" parent=\"World/Pockets/Pocket_%d\"]" % i)
		lines.append("shape = SubResource(\"SphereShape3D_pocket\")")
		lines.append("")
	lines.append("[node name=\"UI\" type=\"CanvasLayer\" parent=\".\"]")
	lines.append("")
	lines.append("[node name=\"ChargeLabel\" type=\"Label\" parent=\"UI\"]")
	lines.append("offset_left = 16.0")
	lines.append("offset_top = 16.0")
	lines.append("offset_right = 800.0")
	lines.append("offset_bottom = 56.0")
	lines.append("theme_override_font_sizes/font_size = 20")
	lines.append("text = \"WASD move | Arrows aim | Hold Space to charge shot\"")
	lines.append("")

	var f := FileAccess.open("res://scenes/main.tscn", FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print("res://scenes/main.tscn written")
