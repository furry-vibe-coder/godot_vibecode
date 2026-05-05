extends CharacterBody3D

@export var move_speed: float = 3.4
@export var acceleration: float = 5.0
@export var attack_range: float = 1.2
@export var repath_interval: float = 0.45
@export var howl_sound_paths: PackedStringArray = PackedStringArray([
	"res://sfx/Howling 004.wav",
	"res://sfx/Howling 005.wav",
	"res://sfx/Howling 006.wav"
])
@export var howl_trigger_distance: float = 16.0
@export var howl_interval_min: float = 1.5
@export var howl_interval_max: float = 4.5
@export var frenzy_trigger_distance: float = 7.0
@export var frenzy_speed_multiplier: float = 1.9
@export var frenzy_duration: float = 1.2
@export var frenzy_cooldown: float = 1.8

var _target: Node3D
var _game: Node
var _astar: AStar2D = AStar2D.new()
var _cell_to_id: Dictionary = {}
var _path_world: Array[Vector3] = []
var _repath_in: float = 0.0
var _cell_size: float = 4.0
var _maze_size: Vector2i = Vector2i(1, 1)
var _howl_in: float = 0.0
var _howl_player: AudioStreamPlayer3D
var _frenzy_in: float = 0.0
var _frenzy_cooldown_in: float = 0.0


func _ready() -> void:
	_repath_in = 0.1
	_howl_in = 0.6
	_howl_player = AudioStreamPlayer3D.new()
	_howl_player.name = "HowlAudio"
	_howl_player.max_distance = 40.0
	_howl_player.unit_size = 2.0
	_howl_player.volume_db = -5.0
	_howl_player.max_polyphony = 3
	add_child(_howl_player)


func set_target(target: Node3D) -> void:
	_target = target


func set_navigation_game(game: Node) -> void:
	_game = game
	_rebuild_astar()


func _physics_process(delta: float) -> void:
	var desired_velocity: Vector3 = Vector3.ZERO
	var gravity := ProjectSettings.get_setting("physics/3d/default_gravity") as float
	velocity.y -= gravity * delta

	if _target == null or _game == null:
		move_and_slide()
		return

	_update_howl(delta)

	_repath_in -= delta
	if _repath_in <= 0.0:
		_repath_in = repath_interval
		_update_path_to_target()

	var flat_to_target := _flat_dir_to(_target.global_position)
	var chase_speed := _compute_chase_speed(flat_to_target.length(), delta)
	if flat_to_target.length() <= attack_range:
		desired_velocity = Vector3.ZERO
	else:
		desired_velocity = _follow_path_velocity()
		if desired_velocity.length() < 0.01:
			desired_velocity = flat_to_target.normalized() * (chase_speed * 0.6)
		else:
			desired_velocity = desired_velocity.normalized() * chase_speed
		if desired_velocity.length() > 0.001:
			var face_dir := Vector3(desired_velocity.x, 0.0, desired_velocity.z)
			look_at(global_position + face_dir, Vector3.UP)

	velocity.x = move_toward(velocity.x, desired_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired_velocity.z, acceleration * delta)
	move_and_slide()


func _follow_path_velocity() -> Vector3:
	if _path_world.is_empty():
		return Vector3.ZERO

	var next_pos: Vector3 = _path_world[0]
	var to_next: Vector3 = next_pos - global_position
	var flat := Vector3(to_next.x, 0.0, to_next.z)
	if flat.length() < (_cell_size * 0.15):
		_path_world.pop_front()
		if _path_world.is_empty():
			return Vector3.ZERO
		next_pos = _path_world[0]
		to_next = next_pos - global_position
		flat = Vector3(to_next.x, 0.0, to_next.z)

	if flat.length() > 0.001:
		look_at(global_position + flat, Vector3.UP)
	return flat.normalized() * move_speed


func _update_path_to_target() -> void:
	if _game == null or _target == null or _astar.get_point_count() == 0:
		return
	var start_cell := _world_to_cell(global_position)
	var goal_cell := _world_to_cell(_target.global_position)
	var start_id := _cell_id(start_cell)
	var goal_id := _cell_id(goal_cell)
	if not _astar.has_point(start_id) or not _astar.has_point(goal_id):
		return

	var id_path: PackedInt64Array = _astar.get_id_path(start_id, goal_id)
	_path_world.clear()
	# Skip first node (current cell) to avoid oscillating to cell center.
	var start_index := 1 if id_path.size() > 1 else 0
	for i in range(start_index, id_path.size()):
		var id_val := id_path[i]
		var c := _id_to_cell(int(id_val))
		_path_world.append(_cell_center_world(c))


func _rebuild_astar() -> void:
	if _game == null:
		return
	if not _game.has_method("get_maze") or not _game.has_method("get_maze_dimensions"):
		return
	_cell_to_id.clear()
	_astar.clear()
	_path_world.clear()

	var maze: Array = _game.call("get_maze")
	if maze.is_empty():
		return
	_maze_size = _game.call("get_maze_dimensions")
	_cell_size = float(_game.call("get_cell_size"))

	for y in range(_maze_size.y):
		for x in range(_maze_size.x):
			var c := Vector2i(x, y)
			var id := _cell_id(c)
			_cell_to_id[c] = id
			_astar.add_point(id, Vector2(float(x), float(y)))

	for y in range(_maze_size.y):
		var row := maze[y] as Array
		for x in range(_maze_size.x):
			var cell := row[x] as Dictionary
			var c := Vector2i(x, y)
			var id := _cell_id(c)
			if not cell.get("east", true) and x + 1 < _maze_size.x:
				_connect_cells(id, _cell_id(Vector2i(x + 1, y)))
			if not cell.get("south", true) and y + 1 < _maze_size.y:
				_connect_cells(id, _cell_id(Vector2i(x, y + 1)))


func _connect_cells(a: int, b: int) -> void:
	if _astar.has_point(a) and _astar.has_point(b) and not _astar.are_points_connected(a, b):
		_astar.connect_points(a, b, true)


func _cell_id(c: Vector2i) -> int:
	return c.y * _maze_size.x + c.x


func _id_to_cell(id_val: int) -> Vector2i:
	if _maze_size.x <= 0:
		return Vector2i.ZERO
	return Vector2i(id_val % _maze_size.x, id_val / _maze_size.x)


func _world_to_cell(world_pos: Vector3) -> Vector2i:
	var x_f := world_pos.x / _cell_size + float(_maze_size.x) * 0.5
	var y_f := world_pos.z / _cell_size + float(_maze_size.y) * 0.5
	var x := int(clamp(round(x_f), 0.0, float(_maze_size.x - 1)))
	var y := int(clamp(round(y_f), 0.0, float(_maze_size.y - 1)))
	return Vector2i(x, y)


func _cell_center_world(c: Vector2i) -> Vector3:
	return Vector3(
		(float(c.x) - float(_maze_size.x) * 0.5) * _cell_size,
		global_position.y,
		(float(c.y) - float(_maze_size.y) * 0.5) * _cell_size
	)


func _flat_dir_to(world_pos: Vector3) -> Vector3:
	var d := world_pos - global_position
	return Vector3(d.x, 0.0, d.z)


func _update_howl(delta: float) -> void:
	if _howl_player == null or _target == null:
		return
	var dist := global_position.distance_to(_target.global_position)
	if dist > howl_trigger_distance:
		_howl_in = min(_howl_in, 1.0)
		return

	_howl_in -= delta
	if _howl_in > 0.0:
		return

	var stream := _pick_random_howl_stream()
	if stream == null:
		_howl_in = 1.0
		return
	_howl_player.stream = stream

	if dist <= 3.5:
		_howl_in = randf_range(0.55, 1.2)
		_howl_player.volume_db = 1.0
	elif dist <= 7.0:
		_howl_in = randf_range(0.9, 1.8)
		_howl_player.volume_db = -1.5
	else:
		_howl_in = randf_range(howl_interval_min, howl_interval_max)
		_howl_player.volume_db = -5.0

	_howl_player.pitch_scale = randf_range(0.88, 1.07)
	_howl_player.play()


func _pick_random_howl_stream() -> AudioStream:
	if howl_sound_paths.is_empty():
		return null
	var shuffled: Array = howl_sound_paths.duplicate()
	shuffled.shuffle()
	for p_any in shuffled:
		var path := String(p_any)
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream:
				return stream
	return null


func _compute_chase_speed(distance_to_target: float, delta: float) -> float:
	_frenzy_in = max(0.0, _frenzy_in - delta)
	_frenzy_cooldown_in = max(0.0, _frenzy_cooldown_in - delta)

	if distance_to_target <= frenzy_trigger_distance and _frenzy_in <= 0.0 and _frenzy_cooldown_in <= 0.0:
		_frenzy_in = frenzy_duration
		_frenzy_cooldown_in = frenzy_cooldown

	if _frenzy_in > 0.0:
		return move_speed * frenzy_speed_multiplier

	if distance_to_target <= frenzy_trigger_distance:
		return move_speed * 1.18
	return move_speed
