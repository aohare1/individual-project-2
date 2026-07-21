extends Node3D

const CUE_BALL_SCENE := preload("res://scenes/cue_ball.tscn")
const CUE_BALL_SPAWN := Vector3(0.0, 0.22, 0.55)

@onready var charge_label: Label = $UI/ChargeLabel
@onready var cue: RigidBody3D = $World/Cue
@onready var world: Node3D = $World
@onready var pockets: Node3D = $World/Pockets


func _ready() -> void:
	for pocket in pockets.get_children():
		if pocket is Area3D:
			pocket.body_entered.connect(_on_pocket_body_entered)


func _process(_delta: float) -> void:
	if cue == null or charge_label == null or not cue.has_method("get_charge_ratio"):
		return
	var r: float = cue.get_charge_ratio()
	charge_label.text = "Strike power: %d%%" % int(r * 100.0) if r > 0.0 else ""


func _on_pocket_body_entered(body: Node3D) -> void:
	if body == null or not body.is_in_group("balls"):
		return
	var was_cue := body.is_in_group("cue_ball")
	body.queue_free()
	if was_cue:
		call_deferred("_respawn_cue_ball")


func _respawn_cue_ball() -> void:
	var ball := CUE_BALL_SCENE.instantiate() as RigidBody3D
	ball.position = CUE_BALL_SPAWN
	world.add_child(ball)
