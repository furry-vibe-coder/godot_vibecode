extends Control

@export var padding: float = 10.0
@export var line_color: Color = Color(0.78, 0.88, 1.0, 0.95)
@export var player_color: Color = Color(0.25, 0.6, 1.0, 1.0)
@export var enemy_color: Color = Color(1.0, 0.2, 0.2, 1.0)
@export var bg_color: Color = Color(0.02, 0.03, 0.05, 0.55)

var _game: Node
var _player: Node3D
var _enemy: Node3D


func _ready() -> void:
	_game = get_tree().current_scene
	if _game:
		_player = _game.get_node_or_null("Player")
		_enemy = _game.get_node_or_null("MonsterRoot/Monster")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _game == null or _player == null:
		return
	if not _game.has_method("get_maze"):
		return

	var maze: Array = _game.call("get_maze")
	if maze.is_empty():
		return

	var maze_h: int = maze.size()
	var maze_w: int = (maze[0] as Array).size()
	if maze_w <= 0 or maze_h <= 0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), bg_color, true)

	var usable_w: float = size.x - padding * 2.0
	var usable_h: float = size.y - padding * 2.0
	var cell_px: float = min(usable_w / float(maze_w), usable_h / float(maze_h))
	var map_size: Vector2 = Vector2(cell_px * float(maze_w), cell_px * float(maze_h))
	var origin: Vector2 = (size - map_size) * 0.5

	var thick: float = max(1.0, cell_px * 0.08)

	for y in range(maze_h):
		var row := maze[y] as Array
		for x in range(maze_w):
			var cell := row[x] as Dictionary
			var p := origin + Vector2(x * cell_px, y * cell_px)
			if cell.get("north", false):
				draw_line(p, p + Vector2(cell_px, 0), line_color, thick)
			if cell.get("west", false):
				draw_line(p, p + Vector2(0, cell_px), line_color, thick)
			if x == maze_w - 1 and cell.get("east", false):
				draw_line(p + Vector2(cell_px, 0), p + Vector2(cell_px, cell_px), line_color, thick)
			if y == maze_h - 1 and cell.get("south", false):
				draw_line(p + Vector2(0, cell_px), p + Vector2(cell_px, cell_px), line_color, thick)

	var cell_size_world := float(_game.call("get_cell_size"))
	var world_pos: Vector3 = _player.global_position
	var px_world: float = world_pos.x / cell_size_world + float(maze_w) * 0.5
	var py_world: float = world_pos.z / cell_size_world + float(maze_h) * 0.5
	var ppos: Vector2 = origin + Vector2((px_world + 0.5) * cell_px, (py_world + 0.5) * cell_px)
	ppos.x = clamp(ppos.x, origin.x, origin.x + map_size.x)
	ppos.y = clamp(ppos.y, origin.y, origin.y + map_size.y)

	var dir3: Vector3 = -_player.global_transform.basis.z
	var dir2: Vector2 = Vector2(dir3.x, dir3.z).normalized()
	var dir_len: float = cell_px * 0.55

	var marker_radius: float = max(3.0, cell_px * 0.24)
	draw_circle(ppos, marker_radius, player_color)
	draw_line(ppos, ppos + dir2 * dir_len, player_color, max(1.0, thick))

	if _enemy == null:
		_enemy = _game.get_node_or_null("MonsterRoot/Monster")
	if _enemy:
		var model_node: Node3D = _enemy.get_node_or_null("LookPivot/Model")
		var look_node: Node3D = _enemy.get_node_or_null("LookPivot")
		var dir_node: Node3D = model_node if model_node else (look_node if look_node else _enemy)
		var epos: Vector3 = _enemy.global_position
		var ex_world: float = epos.x / cell_size_world + float(maze_w) * 0.5
		var ey_world: float = epos.z / cell_size_world + float(maze_h) * 0.5
		var e2: Vector2 = origin + Vector2((ex_world + 0.5) * cell_px, (ey_world + 0.5) * cell_px)
		e2.x = clamp(e2.x, origin.x, origin.x + map_size.x)
		e2.y = clamp(e2.y, origin.y, origin.y + map_size.y)
		draw_circle(e2, marker_radius, enemy_color)
		var edir3: Vector3 = -dir_node.global_transform.basis.z
		var edir2: Vector2 = Vector2(edir3.x, edir3.z).normalized()
		draw_line(e2, e2 + edir2 * dir_len, enemy_color, max(1.0, thick))
