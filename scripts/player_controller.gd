extends CharacterBody3D

@export var walk_speed: float = 5.5
@export var run_speed: float = 9.2
@export var acceleration: float = 14.0
@export var jump_velocity: float = 6.5
@export var mouse_sensitivity: float = 0.0026
@export var gravity_scale: float = 1.0

var _yaw: float = 0.0
var _pitch: float = 0.0

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _flashlight: SpotLight3D = $Head/Camera3D/Flashlight


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if not InputMap.has_action("move_forward"):
		_setup_input_map()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * mouse_sensitivity
		_pitch -= motion.relative.y * mouse_sensitivity
		_pitch = clamp(_pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
		rotation.y = _yaw
		_head.rotation.x = _pitch

	if event.is_action_pressed("ui_cancel"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	elif event.is_action_pressed("mouse_capture"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	elif event.is_action_pressed("flashlight_toggle"):
		_flashlight.visible = not _flashlight.visible
	elif event.is_action_pressed("quit_game"):
		get_tree().quit()


func _physics_process(delta: float) -> void:
	var gravity := ProjectSettings.get_setting("physics/3d/default_gravity") as float
	if not is_on_floor():
		velocity.y -= gravity * gravity_scale * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_2d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var desired_dir := (transform.basis * Vector3(input_2d.x, 0.0, input_2d.y)).normalized()
	var target_speed := run_speed if Input.is_action_pressed("run") else walk_speed
	var target_velocity := desired_dir * target_speed

	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)

	move_and_slide()


func _setup_input_map() -> void:
	InputMap.add_action("move_forward")
	InputMap.add_action("move_back")
	InputMap.add_action("move_left")
	InputMap.add_action("move_right")
	InputMap.add_action("run")
	InputMap.add_action("jump")
	InputMap.add_action("mouse_capture")
	InputMap.add_action("flashlight_toggle")
	InputMap.add_action("quit_game")

	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("run", KEY_SHIFT)
	_add_key("jump", KEY_SPACE)
	_add_key("flashlight_toggle", KEY_F)
	_add_key("quit_game", KEY_F10)
	_add_mouse_button("mouse_capture", MOUSE_BUTTON_LEFT)


func _add_key(action: StringName, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _add_mouse_button(action: StringName, button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
