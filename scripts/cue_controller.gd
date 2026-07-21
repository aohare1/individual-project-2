extends RigidBody3D

@export var hover_height: float = 0.24
@export var tip_local_offset: Vector3 = Vector3(0.0, 0.0, 0.64)
@export var move_speed: float = 1.8
@export var turn_speed: float = 1.8
@export var charge_rate: float = 2.0
@export var max_strike_impulse: float = 1.0
@export var max_stroke_distance: float = 0.16
@export var min_stroke_distance: float = 0.04
@export var stroke_forward_time: float = 0.11
@export var stroke_return_time: float = 0.12

var _charge := 0.0
var _striking := false
var _returning := false
var _stroke_elapsed := 0.0
var _stroke_distance := 0.0
var _stroke_strength := 0.0
var _hit_bodies := {}
var _tip_position := Vector3.ZERO
var _aim_yaw := 0.0
var _aim_pitch := -0.05
var _saved_tip := Vector3.ZERO
var _saved_yaw := 0.0
var _saved_pitch := 0.0


func _ready() -> void:
	freeze = true
	freeze_mode = FREEZE_MODE_KINEMATIC
	gravity_scale = 0.0
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 16
	body_entered.connect(_on_body_entered)
	_set_stroke_collisions(false)
	_tip_position = global_transform * tip_local_offset
	_tip_position.y = hover_height
	_aim_yaw = rotation.y
	_aim_pitch = rotation.x
	_place_tip(_tip_position, _aim_yaw, _aim_pitch)


func _physics_process(delta: float) -> void:
	if _striking:
		_process_stroke(delta)
		return

	var move := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		0.0,
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	)
	if move.length_squared() > 0.0:
		_tip_position += move.normalized() * move_speed * delta
	_tip_position.y = hover_height

	if Input.is_key_pressed(KEY_LEFT):
		_aim_yaw += turn_speed * delta
	if Input.is_key_pressed(KEY_RIGHT):
		_aim_yaw -= turn_speed * delta
	if Input.is_key_pressed(KEY_UP):
		_aim_pitch = clampf(_aim_pitch - turn_speed * delta, -0.45, 0.15)
	if Input.is_key_pressed(KEY_DOWN):
		_aim_pitch = clampf(_aim_pitch + turn_speed * delta, -0.45, 0.15)

	_place_tip(_tip_position, _aim_yaw, _aim_pitch)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

	if Input.is_key_pressed(KEY_SPACE):
		_charge = minf(_charge + charge_rate * delta, max_strike_impulse)
	elif _charge > 0.0:
		_begin_stroke(_charge)
		_charge = 0.0


func _set_stroke_collisions(enabled: bool) -> void:
	collision_layer = 1 if enabled else 0
	collision_mask = 1 if enabled else 0


func _basis(yaw: float, pitch: float) -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))


func _place_tip(tip: Vector3, yaw: float, pitch: float) -> void:
	var b := _basis(yaw, pitch)
	global_transform = Transform3D(b, tip - b * tip_local_offset)


func _begin_stroke(strength: float) -> void:
	_saved_tip = _tip_position
	_saved_yaw = _aim_yaw
	_saved_pitch = _aim_pitch
	_stroke_strength = strength
	_hit_bodies.clear()
	var t := clampf(strength / max_strike_impulse, 0.0, 1.0)
	_stroke_distance = lerpf(min_stroke_distance, max_stroke_distance, t)
	_stroke_elapsed = 0.0
	_returning = false
	_striking = true
	freeze = true
	freeze_mode = FREEZE_MODE_KINEMATIC
	_set_stroke_collisions(true)
	_ignore_object_balls(true)
	_place_tip(_saved_tip, _saved_yaw, _saved_pitch)


func _process_stroke(delta: float) -> void:
	_stroke_elapsed += delta
	var forward := _basis(_saved_yaw, _saved_pitch).z.normalized()
	if not _returning:
		var u := clampf(_stroke_elapsed / stroke_forward_time, 0.0, 1.0)
		var e := 1.0 - (1.0 - u) * (1.0 - u)
		_place_tip(_saved_tip + forward * (_stroke_distance * e), _saved_yaw, _saved_pitch)
		if u >= 1.0:
			_returning = true
			_stroke_elapsed = 0.0
	else:
		var u := clampf(_stroke_elapsed / stroke_return_time, 0.0, 1.0)
		_place_tip(_saved_tip + forward * (_stroke_distance * (1.0 - u)), _saved_yaw, _saved_pitch)
		if u >= 1.0:
			_end_stroke()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _on_body_entered(body: Node) -> void:
	if not _striking or body == null or not body is RigidBody3D:
		return
	if not body.is_in_group("cue_ball"):
		return
	var id := body.get_instance_id()
	if _hit_bodies.has(id):
		return
	_hit_bodies[id] = true
	body.apply_central_impulse(_basis(_saved_yaw, _saved_pitch).z.normalized() * _stroke_strength)


func _ignore_object_balls(ignore: bool) -> void:
	for node in get_tree().get_nodes_in_group("balls"):
		if node == null or node.is_in_group("cue_ball") or not node is CollisionObject3D:
			continue
		if ignore:
			add_collision_exception_with(node)
		else:
			remove_collision_exception_with(node)


func _end_stroke() -> void:
	_striking = false
	_returning = false
	_ignore_object_balls(false)
	_set_stroke_collisions(false)
	_tip_position = _saved_tip
	_tip_position.y = hover_height
	_aim_yaw = _saved_yaw
	_aim_pitch = _saved_pitch
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	freeze_mode = FREEZE_MODE_KINEMATIC
	_place_tip(_tip_position, _aim_yaw, _aim_pitch)


func get_charge_ratio() -> float:
	return _charge / max_strike_impulse if max_strike_impulse > 0.0 else 0.0
