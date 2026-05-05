extends Node3D

const WALL_HEIGHT := 2.7
const CELL_SIZE := 4.0
const MAX_HEALTH := 3

@export var maze_width: int = 18
@export var maze_height: int = 18
@export var wall_thickness: float = 0.28
@export var inspection_mode: bool = false
@export var enemy_spawn_near_distance: float = 7.0
@export var enemy_spawn_cell_min_distance: int = 3
@export var enemy_spawn_cell_max_distance: int = 7
@export var scare_trigger_distance: float = 3.2

@onready var _maze_root: Node3D = $MazeRoot
@onready var _monster_root: Node3D = $MonsterRoot
@onready var _player: CharacterBody3D = $Player
@onready var _enemy_template: Node3D = get_node_or_null("enemy_root")
@onready var _heart_label: Label = $PostFX/HeartLabel
@onready var _hit_flash: ColorRect = $PostFX/HitFlash
@onready var _game_over_panel: ColorRect = $PostFX/GameOverPanel

var _maze_wall_nodes: Array[Node3D] = []
var _maze_data: Array = []
var _active_monster: Node3D
var _health: int = MAX_HEALTH
var _bite_cooldown: float = 0.0
var _is_game_over: bool = false
var _contact_count: int = 0
var _is_monster_teleporting: bool = false


func _ready() -> void:
	if _enemy_template == null:
		_enemy_template = get_node_or_null("../enemy_root")
	randomize()
	_build_maze()
	_spawn_monster()
	if _enemy_template:
		_enemy_template.visible = false
	_hit_flash.visible = true
	_hit_flash.color = Color(0.9, 0.05, 0.05, 0.0)
	_game_over_panel.visible = false
	_update_hearts_ui()


func _process(delta: float) -> void:
	if _is_game_over:
		return
	if inspection_mode and _active_monster and is_instance_valid(_active_monster):
		var look_target: Vector3 = _player.global_position
		look_target.y = _active_monster.global_position.y
		_active_monster.look_at(look_target, Vector3.UP)
	if not inspection_mode:
		_bite_cooldown = max(0.0, _bite_cooldown - delta)
		_try_monster_bite()


func _unhandled_input(event: InputEvent) -> void:
	if _is_game_over and event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.physical_keycode == KEY_R:
			get_tree().reload_current_scene()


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
	if not inspection_mode:
		monster.set_script(load("res://scripts/monster.gd"))
	if inspection_mode:
		monster.position = _player.global_position + Vector3(1.35, 0.0, -0.95)
		var look_target: Vector3 = _player.global_position
		look_target.y = monster.global_position.y
		monster.look_at(look_target, Vector3.UP)
	else:
		var spawn_cell := _find_connected_spawn_cell_near_player()
		monster.position = _cell_to_world(spawn_cell.x, spawn_cell.y) + Vector3(0.0, 0.8, 0.0)
	_monster_root.add_child(monster)
	_active_monster = monster

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55
	capsule.height = 1.9
	collision.shape = capsule
	monster.add_child(collision)

	if _enemy_template:
		var model_instance := _enemy_template.duplicate()
		model_instance.name = "Model"
		model_instance.visible = true
		_darken_model_materials(model_instance, 0.21)
		monster.add_child(model_instance)
		_add_glowing_eyes(monster)
	else:
		# Fallback dummy monster if template node is missing.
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
		eye_mat.emission = Color(1.0, 0.06, 0.36)
		eye_mat.emission_energy_multiplier = 3.2
		eye_mat.albedo_color = Color(0.2, 0.0, 0.0)
		left_eye.material_override = eye_mat
		right_eye.material_override = eye_mat
		monster.add_child(left_eye)
		monster.add_child(right_eye)
	if not inspection_mode:
		if monster.has_method("set_target"):
			monster.call("set_target", _player)
		if monster.has_method("set_navigation_game"):
			monster.call("set_navigation_game", self)
		# Face the player at spawn for immediate pressure.
		var to_player := _player.global_position - monster.global_position
		to_player.y = 0.0
		if to_player.length() > 0.001:
			monster.look_at(monster.global_position + to_player, Vector3.UP)


func _try_monster_bite() -> void:
	if _active_monster == null or not is_instance_valid(_active_monster):
		return
	if _bite_cooldown > 0.0:
		return
	if _is_monster_teleporting:
		return
	var dist := _active_monster.global_position.distance_to(_player.global_position)
	if _contact_count == 0:
		if dist <= scare_trigger_distance:
			_handle_monster_contact()
		return
	if dist <= 1.6:
		_handle_monster_contact()


func _handle_monster_contact() -> void:
	_bite_cooldown = 1.25
	_contact_count += 1

	# First touch is a scare only: no damage, just fade + teleport.
	if _contact_count == 1:
		# Pure tease phase: no bite VFX, no HP loss, only scare + long retreat.
		_teleport_monster_after_hit(15, 30, true)
		return

	_health = max(0, _health - 1)
	_update_hearts_ui()
	_play_hit_vfx()
	if _health <= 0:
		_trigger_game_over()
		return

	# First real chase starts at 2x range, then increases each hit.
	var idx := _contact_count - 2
	var min_d := 10 + idx * 2
	var max_d := 20 + idx * 3
	_teleport_monster_after_hit(min_d, max_d, true)


func _teleport_monster_after_hit(min_distance: int, max_distance: int, with_fade: bool) -> void:
	if _active_monster == null or not is_instance_valid(_active_monster):
		return
	_is_monster_teleporting = true
	if with_fade:
		var tw := create_tween()
		tw.tween_method(Callable(self, "_set_monster_visibility_alpha"), 1.0, 0.0, 0.16)
		tw.tween_callback(Callable(self, "_finish_monster_teleport").bind(min_distance, max_distance))
		tw.tween_method(Callable(self, "_set_monster_visibility_alpha"), 0.0, 1.0, 0.2)
		tw.tween_callback(Callable(self, "_end_monster_teleport"))
	else:
		_finish_monster_teleport(min_distance, max_distance)
		_end_monster_teleport()


func _finish_monster_teleport(min_distance: int, max_distance: int) -> void:
	if _active_monster == null or not is_instance_valid(_active_monster):
		return
	var cell := _find_connected_spawn_cell_near_player(min_distance, max_distance)
	_active_monster.global_position = _cell_to_world(cell.x, cell.y) + Vector3(0.0, 0.8, 0.0)
	var to_player := _player.global_position - _active_monster.global_position
	to_player.y = 0.0
	if to_player.length() > 0.001:
		_active_monster.look_at(_active_monster.global_position + to_player, Vector3.UP)


func _end_monster_teleport() -> void:
	_is_monster_teleporting = false


func _set_monster_visibility_alpha(alpha: float) -> void:
	if _active_monster == null or not is_instance_valid(_active_monster):
		return
	_set_transparency_recursive(_active_monster, 1.0 - alpha)


func _set_transparency_recursive(node: Node, transparency: float) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).transparency = clamp(transparency, 0.0, 1.0)
	for child in node.get_children():
		_set_transparency_recursive(child, transparency)


func _play_hit_vfx() -> void:
	_hit_flash.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_hit_flash, "color:a", 0.45, 0.08)
	tw.tween_property(_hit_flash, "color:a", 0.0, 0.28)


func _update_hearts_ui() -> void:
	var txt := "HP: "
	for i in range(MAX_HEALTH):
		txt += "♥ " if i < _health else "♡ "
	_heart_label.text = txt.strip_edges()


func _trigger_game_over() -> void:
	_is_game_over = true
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	_player.velocity = Vector3.ZERO
	_game_over_panel.visible = true


func _find_connected_spawn_cell_near_player(min_distance: int = enemy_spawn_cell_min_distance, max_distance: int = enemy_spawn_cell_max_distance) -> Vector2i:
	var start := world_to_cell(_player.global_position)
	if _maze_data.is_empty():
		return start

	var q: Array[Vector2i] = [start]
	var dist: Dictionary = {start: 0}
	var candidates: Array[Vector2i] = []

	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		var d: int = int(dist[c])
		if d >= min_distance and d <= max_distance:
			candidates.append(c)
		if d >= max_distance:
			continue

		for n in _maze_neighbors(c):
			if not dist.has(n):
				dist[n] = d + 1
				q.append(n)

	if not candidates.is_empty():
		return candidates[randi() % candidates.size()]
	return start


func _maze_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var x := cell.x
	var y := cell.y
	var cell_dict := (_maze_data[y] as Array)[x] as Dictionary

	if not cell_dict.get("north", true) and y - 1 >= 0:
		out.append(Vector2i(x, y - 1))
	if not cell_dict.get("south", true) and y + 1 < maze_height:
		out.append(Vector2i(x, y + 1))
	if not cell_dict.get("west", true) and x - 1 >= 0:
		out.append(Vector2i(x - 1, y))
	if not cell_dict.get("east", true) and x + 1 < maze_width:
		out.append(Vector2i(x + 1, y))
	return out


func _add_glowing_eyes(monster: Node3D) -> void:
	var left_eye := MeshInstance3D.new()
	var right_eye := MeshInstance3D.new()
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.075
	eye_mesh.height = 0.15
	left_eye.mesh = eye_mesh
	right_eye.mesh = eye_mesh
	left_eye.position = Vector3(-0.025, 1.07, -0.90)
	right_eye.position = Vector3(0.15, 1.07, -0.90)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.82, 0.22)
	eye_mat.emission_energy_multiplier = 12.0
	eye_mat.albedo_color = Color(0.34, 0.24, 0.02)
	left_eye.material_override = eye_mat
	right_eye.material_override = eye_mat
	monster.add_child(left_eye)
	monster.add_child(right_eye)

	var left_light := OmniLight3D.new()
	var right_light := OmniLight3D.new()
	left_light.position = left_eye.position
	right_light.position = right_eye.position
	left_light.light_color = Color(1.0, 0.84, 0.28)
	right_light.light_color = Color(1.0, 0.84, 0.28)
	left_light.light_energy = 1.6
	right_light.light_energy = 1.6
	left_light.omni_range = 1.9
	right_light.omni_range = 1.9
	left_light.shadow_enabled = false
	right_light.shadow_enabled = false
	monster.add_child(left_light)
	monster.add_child(right_light)


func _darken_model_materials(root: Node, factor: float) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh:
				var surfaces := mi.mesh.get_surface_count()
				for i in range(surfaces):
					var mat := mi.get_active_material(i)
					if mat is BaseMaterial3D:
						var dup := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
						dup.albedo_color = dup.albedo_color * factor
						dup.emission = dup.emission * factor
						mi.set_surface_override_material(i, dup)
		_darken_model_materials(child, factor)
