extends CharacterBody3D

@export var move_speed: float = 3.4
@export var acceleration: float = 5.0
@export var chase_range: float = 38.0
@export var attack_range: float = 1.2
@export var roam_radius: float = 8.0

var _target: Node3D
var _spawn_position: Vector3
var _roam_goal: Vector3


func _ready() -> void:
	_spawn_position = global_position
	_roam_goal = _spawn_position


func set_target(target: Node3D) -> void:
	_target = target


func _physics_process(delta: float) -> void:
	var desired_velocity := Vector3.ZERO
	var gravity := ProjectSettings.get_setting("physics/3d/default_gravity") as float
	velocity.y -= gravity * delta

	if _target:
		var to_target := _target.global_position - global_position
		var flat := Vector3(to_target.x, 0.0, to_target.z)
		var dist := flat.length()
		if dist < chase_range and dist > attack_range:
			desired_velocity = flat.normalized() * move_speed
			look_at(global_position + flat, Vector3.UP)
		elif dist <= attack_range:
			desired_velocity = Vector3.ZERO
		else:
			desired_velocity = _roam(delta)
	else:
		desired_velocity = _roam(delta)

	velocity.x = move_toward(velocity.x, desired_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired_velocity.z, acceleration * delta)
	move_and_slide()


func _roam(_delta: float) -> Vector3:
	var to_goal := _roam_goal - global_position
	var flat := Vector3(to_goal.x, 0.0, to_goal.z)
	if flat.length() < 1.0:
		var random_offset := Vector3(
			randf_range(-roam_radius, roam_radius),
			0.0,
			randf_range(-roam_radius, roam_radius)
		)
		_roam_goal = _spawn_position + random_offset
		return Vector3.ZERO
	return flat.normalized() * (move_speed * 0.55)
