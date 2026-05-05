extends Node3D

const WALL_HEIGHT := 2.7
const CELL_SIZE := 4.0

@export var maze_width: int = 18
@export var maze_height: int = 18
@export var wall_thickness: float = 0.28
@export var inspection_mode: bool = true

@onready var _maze_root: Node3D = $MazeRoot
@onready var _monster_root: Node3D = $MonsterRoot
@onready var _player: CharacterBody3D = $Player

var _maze_wall_nodes: Array[Node3D] = []
var _maze_data: Array = []


func _ready() -> void:
	randomize()
	_build_maze()
	_spawn_monster()


func _build_maze() -> void:
	for child in _maze_root.get_children():
		child.queue_free()
	_maze_wall_nodes.clear()

	var wall_material := load("res://materials/wall_material.tres") as Material
	var floor_material := load("res://materials/floor_material.tres") as Material

	var maze := _generate_maze(maze_width, maze_height)
	_maze_data = maze
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(CELL_SIZE, 0.08, CELL_SIZE)
	var wall_mesh := BoxMesh.new()
	# Keep wall length equal to cell size to avoid overlap/z-fighting at joints.
	wall_mesh.size = Vector3(CELL_SIZE, WALL_HEIGHT, wall_thickness)

	for y in maze_height:
		for x in maze_width:
			var origin := _cell_to_world(x, y)
			_add_floor_tile(origin, floor_mesh, floor_material)
			_add_ceiling_cage(origin)

			var cell := maze[y][x] as Dictionary
			# Spawn each shared wall once to avoid z-fighting artifacts.
			if cell["north"]:
				_add_wall(origin + Vector3(0.0, WALL_HEIGHT * 0.5, -CELL_SIZE * 0.5), false, wall_mesh, wall_material)
			if cell["west"]:
				_add_wall(origin + Vector3(-CELL_SIZE * 0.5, WALL_HEIGHT * 0.5, 0.0), true, wall_mesh, wall_material)

			# Only close the outer border on the far edges.
			if y == maze_height - 1 and cell["south"]:
				_add_wall(origin + Vector3(0.0, WALL_HEIGHT * 0.5, CELL_SIZE * 0.5), false, wall_mesh, wall_material)
			if x == maze_width - 1 and cell["east"]:
				_add_wall(origin + Vector3(CELL_SIZE * 0.5, WALL_HEIGHT * 0.5, 0.0), true, wall_mesh, wall_material)

	_player.global_position = _cell_to_world(0, 0) + Vector3(0.0, 0.95, 0.0)


func _add_floor_tile(position_3d: Vector3, mesh: Mesh, material: Material) -> void:
	var floor := MeshInstance3D.new()
	floor.mesh = mesh
	floor.material_override = material
	floor.position = position_3d + Vector3(0.0, -0.04, 0.0)
	_maze_root.add_child(floor)

	var body := StaticBody3D.new()
	body.position = floor.position
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CELL_SIZE, 0.08, CELL_SIZE)
	shape.shape = box
	body.add_child(shape)
	_maze_root.add_child(body)


func _add_wall(position_3d: Vector3, rotate_90: bool, mesh: Mesh, material: Material) -> void:
	var wall := MeshInstance3D.new()
	wall.mesh = mesh
	wall.material_override = material
	wall.position = position_3d
	if rotate_90:
		wall.rotate_y(deg_to_rad(90.0))
	_maze_root.add_child(wall)

	var body := StaticBody3D.new()
	body.position = position_3d
	if rotate_90:
		body.rotate_y(deg_to_rad(90.0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CELL_SIZE, WALL_HEIGHT, wall_thickness)
	shape.shape = box
	body.add_child(shape)
	_maze_root.add_child(body)


func _add_ceiling_cage(position_3d: Vector3) -> void:
	var cage_mat := StandardMaterial3D.new()
	cage_mat.albedo_color = Color(0.23, 0.20, 0.18, 1.0)
	cage_mat.roughness = 0.75
	cage_mat.metallic = 0.2

	var bar_y := WALL_HEIGHT + 0.03
	var bar_thickness := 0.08
	var segments := 4
	var step := CELL_SIZE / float(segments)

	for i in range(segments + 1):
		var x_pos := -CELL_SIZE * 0.5 + i * step
		var z_pos := -CELL_SIZE * 0.5 + i * step

		var z_bar := MeshInstance3D.new()
		var z_mesh := BoxMesh.new()
		z_mesh.size = Vector3(bar_thickness, bar_thickness, CELL_SIZE)
		z_bar.mesh = z_mesh
		z_bar.material_override = cage_mat
		z_bar.position = position_3d + Vector3(x_pos, bar_y, 0.0)
		_maze_root.add_child(z_bar)

		var x_bar := MeshInstance3D.new()
		var x_mesh := BoxMesh.new()
		x_mesh.size = Vector3(CELL_SIZE, bar_thickness, bar_thickness)
		x_bar.mesh = x_mesh
		x_bar.material_override = cage_mat
		x_bar.position = position_3d + Vector3(0.0, bar_y, z_pos)
		_maze_root.add_child(x_bar)


func _cell_to_world(x: int, y: int) -> Vector3:
	return Vector3((x - maze_width * 0.5) * CELL_SIZE, 0.0, (y - maze_height * 0.5) * CELL_SIZE)


func get_maze() -> Array:
	return _maze_data


func get_cell_size() -> float:
	return CELL_SIZE


func get_maze_dimensions() -> Vector2i:
	return Vector2i(maze_width, maze_height)


func world_to_cell(world_pos: Vector3) -> Vector2i:
	var x_f := world_pos.x / CELL_SIZE + maze_width * 0.5
	var y_f := world_pos.z / CELL_SIZE + maze_height * 0.5
	var x := int(clamp(round(x_f), 0.0, float(maze_width - 1)))
	var y := int(clamp(round(y_f), 0.0, float(maze_height - 1)))
	return Vector2i(x, y)


func _generate_maze(width: int, height: int) -> Array:
	var maze: Array = []
	for y in height:
		var row: Array = []
		for _x in width:
			row.append({
				"north": true,
				"south": true,
				"east": true,
				"west": true,
				"visited": false
			})
		maze.append(row)

	var stack: Array[Vector2i] = []
	var start := Vector2i(0, 0)
	(maze[start.y][start.x] as Dictionary)["visited"] = true
	stack.append(start)

	while not stack.is_empty():
		var current := stack[-1]
		var neighbors: Array = _unvisited_neighbors(current, maze, width, height)
		if neighbors.is_empty():
			stack.pop_back()
			continue

		var pick: Dictionary = neighbors[randi() % neighbors.size()] as Dictionary
		var next := pick["pos"] as Vector2i
		var dir := pick["dir"] as String
		_knock_wall(maze, current, next, dir)
		(maze[next.y][next.x] as Dictionary)["visited"] = true
		stack.append(next)

	for y in height:
		for x in width:
			(maze[y][x] as Dictionary).erase("visited")
	return maze


func _unvisited_neighbors(cell: Vector2i, maze: Array, width: int, height: int) -> Array:
	var out: Array = []
	var dirs: Array[Dictionary] = [
		{"dir": "north", "ofs": Vector2i(0, -1)},
		{"dir": "south", "ofs": Vector2i(0, 1)},
		{"dir": "west", "ofs": Vector2i(-1, 0)},
		{"dir": "east", "ofs": Vector2i(1, 0)}
	]
	for d: Dictionary in dirs:
		var p: Vector2i = cell + (d["ofs"] as Vector2i)
		if p.x < 0 or p.y < 0 or p.x >= width or p.y >= height:
			continue
		if not (maze[p.y][p.x] as Dictionary)["visited"]:
			out.append({"pos": p, "dir": d["dir"]})
	return out


func _knock_wall(maze: Array, current: Vector2i, next: Vector2i, dir: String) -> void:
	var c := maze[current.y][current.x] as Dictionary
	var n := maze[next.y][next.x] as Dictionary
	match dir:
		"north":
			c["north"] = false
			n["south"] = false
		"south":
			c["south"] = false
			n["north"] = false
		"west":
			c["west"] = false
			n["east"] = false
		"east":
			c["east"] = false
			n["west"] = false


func _spawn_monster() -> void:
	for child in _monster_root.get_children():
		child.queue_free()

	var monster := CharacterBody3D.new()
	monster.name = "Monster"
	if inspection_mode:
		monster.position = _player.global_position + Vector3(2.2, 0.0, -1.8)
	else:
		monster.position = _cell_to_world(maze_width - 1, maze_height - 1) + Vector3(0.0, 0.8, 0.0)
	_monster_root.add_child(monster)

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55
	capsule.height = 1.9
	collision.shape = capsule
	monster.add_child(collision)

	var body_mesh := MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.45
	body.height = 2.0
	body_mesh.mesh = body
	body_mesh.position = Vector3(0.0, 0.95, 0.0)
	body_mesh.material_override = load("res://materials/monster_body_material.tres")
	monster.add_child(body_mesh)

	var head_mesh := MeshInstance3D.new()
	var head := SphereMesh.new()
	head.radius = 0.8
	head.height = 1.6
	head_mesh.mesh = head
	head_mesh.position = Vector3(0.0, 2.05, 0.0)
	head_mesh.material_override = load("res://materials/monster_head_material.tres")
	monster.add_child(head_mesh)

	var left_eye := MeshInstance3D.new()
	var right_eye := MeshInstance3D.new()
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.1
	eye_mesh.height = 0.2
	left_eye.mesh = eye_mesh
	right_eye.mesh = eye_mesh
	left_eye.position = Vector3(-0.2, 2.1, -0.72)
	right_eye.position = Vector3(0.2, 2.1, -0.72)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.06, 0.06)
	eye_mat.emission_energy_multiplier = 3.2
	eye_mat.albedo_color = Color(0.2, 0.0, 0.0)
	left_eye.material_override = eye_mat
	right_eye.material_override = eye_mat
	monster.add_child(left_eye)
	monster.add_child(right_eye)

	if not inspection_mode:
		monster.set_script(load("res://scripts/monster.gd"))
		if monster.has_method("set_target"):
			monster.call("set_target", _player)
