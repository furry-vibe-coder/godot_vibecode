extends CharacterBody3D

@export var move_speed: float = 3.4
@export var acceleration: float = 5.0
@export var attack_range: float = 1.2
@export var repath_interval: float = 0.45

var _target: Node3D
var _game: Node
var _astar: AStar2D = AStar2D.new()
var _cell_to_id: Dictionary = {}
var _path_world: Array[Vector3] = []
var _repath_in: float = 0.0
var _cell_size: float = 4.0
var _maze_size: Vector2i = Vector2i(1, 1)


func _ready() -> void:
	_repath_in = 0.1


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

	_repath_in -= delta
	if _repath_in <= 0.0:
		_repath_in = repath_interval
		_update_path_to_target()

	var flat_to_target := _flat_dir_to(_target.global_position)
	if flat_to_target.length() <= attack_range:
		desired_velocity = Vector3.ZERO
	else:
		desired_velocity = _follow_path_velocity()
		if desired_velocity.length() < 0.01:
			desired_velocity = flat_to_target.normalized() * (move_speed * 0.6)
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
