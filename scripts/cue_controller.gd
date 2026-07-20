extends RigidBody3D
## Moves and aims the cue stick, then applies a charged forward impulse on Space.

## Hover height above the table surface (meters in model space).
@export var hover_height: float = 0.42
## Horizontal move speed (m/s).
@export var move_speed: float = 2.5
## Rotation speed (rad/s) for arrow keys.
@export var turn_speed: float = 1.8
## How quickly force builds while Space is held (N·s of impulse per second).
@export var charge_rate: float = 6.0
## Realistic upper limit for cue strike impulse (N·s). Cap so shots stay controllable.
@export var max_strike_impulse: float = 12.0
## Seconds the cue stays dynamic after a strike before re-freezing for aiming.
@export var strike_duration: float = 0.45

var _charge: float = 0.0
var _striking: bool = false
var _strike_timer: float = 0.0
var _aim_position: Vector3 = Vector3.ZERO
var _aim_yaw: float = 0.0


func _ready() -> void:
	# Cue is kinematic while aiming; physics takes over only during the strike.
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	gravity_scale = 0.0
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	_aim_position = global_position
	_aim_yaw = rotation.y


func _physics_process(delta: float) -> void:
	if _striking:
		_strike_timer -= delta
		if _strike_timer <= 0.0:
			_end_strike()
		return

	# --- WASD: move cue around the table, keep constant hover height ---
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		move.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		move.z += 1.0
	if Input.is_key_pressed(KEY_A):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		move.x += 1.0
	if move.length_squared() > 0.0:
		move = move.normalized() * move_speed * delta
		_aim_position += move

	_aim_position.y = hover_height

	# --- Arrow keys: change cue angle (yaw) ---
	if Input.is_key_pressed(KEY_LEFT):
		_aim_yaw += turn_speed * delta
	if Input.is_key_pressed(KEY_RIGHT):
		_aim_yaw -= turn_speed * delta
	# Optional pitch for a slightly downward tip angle (subtle).
	var pitch := -0.08
	if Input.is_key_pressed(KEY_UP):
		pitch = clampf(pitch - 0.15, -0.35, 0.1)
	if Input.is_key_pressed(KEY_DOWN):
		pitch = clampf(pitch + 0.1, -0.35, 0.15)

	global_position = _aim_position
	rotation = Vector3(pitch, _aim_yaw, 0.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

	# --- Space: charge force; release applies forward impulse ---
	if Input.is_key_pressed(KEY_SPACE):
		_charge = minf(_charge + charge_rate * delta, max_strike_impulse)
	elif _charge > 0.0:
		_begin_strike(_charge)
		_charge = 0.0


func _begin_strike(impulse_strength: float) -> void:
	_striking = true
	_strike_timer = strike_duration
	freeze = false
	# Tip of the cue points along local +Z in the imported model.
	var forward: Vector3 = global_transform.basis.z.normalized()
	# Cap is already applied via max_strike_impulse while charging.
	apply_central_impulse(forward * impulse_strength)


func _end_strike() -> void:
	_striking = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	# Keep the cue where it ended so the player can re-aim from there.
	_aim_position = global_position
	_aim_position.y = hover_height
	_aim_yaw = rotation.y
	global_position = _aim_position


func get_charge_ratio() -> float:
	return _charge / max_strike_impulse if max_strike_impulse > 0.0 else 0.0
