class_name ModelUtils
extends RefCounted

## Find every MeshInstance3D under a node tree.
static func find_mesh_instances(node: Node, out: Array[MeshInstance3D] = []) -> Array[MeshInstance3D]:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		find_mesh_instances(child, out)
	return out


## Attach spherical collision for each mesh (used for pool balls).
static func add_sphere_collisions(body: CollisionObject3D, visual_root: Node, radius_override: float = -1.0) -> float:
	var meshes := find_mesh_instances(visual_root)
	var used_radius := radius_override
	for mi in meshes:
		var radius := radius_override
		if radius < 0.0:
			var aabb: AABB = mi.mesh.get_aabb()
			var size := aabb.size * mi.scale
			radius = maxf(size.x, maxf(size.y, size.z)) * 0.5
			used_radius = radius
		var col := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		# Parent under the mesh instance so scale/transform match the visual.
		sphere.radius = 1.0 if radius_override < 0.0 else radius / maxf(mi.scale.x, 0.0001)
		if radius_override >= 0.0:
			# Put shape on the body with absolute radius (simpler for uniform balls).
			sphere.radius = radius_override
			col.shape = sphere
			body.add_child(col)
			return radius_override
		col.shape = sphere
		mi.add_child(col)
	return used_radius if used_radius >= 0.0 else 0.285


## Trimesh (concave) collision from mesh geometry — for table and cue.
static func add_trimesh_collisions(visual_root: Node) -> void:
	var meshes := find_mesh_instances(visual_root)
	for mi in meshes:
		if mi.mesh == null:
			continue
		var shape := mi.mesh.create_trimesh_shape()
		if shape == null:
			push_warning("Could not create trimesh for %s" % mi.name)
			continue
		var col := CollisionShape3D.new()
		col.shape = shape
		# Child of mesh so local transform / scale match the imported model.
		mi.add_child(col)


static func make_physics_material(friction: float, bounce: float) -> PhysicsMaterial:
	var mat := PhysicsMaterial.new()
	mat.friction = friction
	mat.bounce = bounce
	return mat
