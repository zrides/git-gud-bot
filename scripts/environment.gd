extends Node2D
class_name GridEnvironment
## Grid World Environment - Handles the grid, rewards, and episode management

signal environment_reset(start_pos: Vector2i)
signal goal_reached()
signal hazard_hit()
signal step_completed(state: Vector2i, action: int, reward: float, next_state: Vector2i, done: bool)

# Cell types
enum CellType { EMPTY = 0, WALL = 1, GOAL = 2, HAZARD = 3, START = 4 }

# Cell colors
const CELL_COLORS = {
	CellType.EMPTY: Color(0.15, 0.15, 0.2),
	CellType.WALL: Color(0.3, 0.3, 0.35),
	CellType.GOAL: Color(0.2, 0.8, 0.3),
	CellType.HAZARD: Color(0.9, 0.2, 0.2),
	CellType.START: Color(0.3, 0.5, 0.8)
}

# Grid configuration
@export var grid_width: int = 10
@export var grid_height: int = 8
@export var cell_size: int = 64

# Reward values
@export var goal_reward: float = 100.0
@export var hazard_reward: float = -50.0
@export var step_reward: float = -1.0  # Small penalty to encourage efficiency
@export var wall_reward: float = -5.0  # Penalty for hitting walls

# Grid data
var grid: Array = []  # 2D array of CellType
var start_position: Vector2i = Vector2i(1, 1)
var goal_position: Vector2i = Vector2i(8, 6)

# Training state
var is_episode_active: bool = false


func _ready() -> void:
	_initialize_grid()
	_setup_default_map()


func _draw() -> void:
	_render_grid()


## Initialize empty grid
func _initialize_grid() -> void:
	grid.clear()
	for y in range(grid_height):
		var row = []
		for x in range(grid_width):
			row.append(CellType.EMPTY)
		grid.append(row)


## Setup a default training map
func _setup_default_map() -> void:
	# Border walls
	for x in range(grid_width):
		set_cell(x, 0, CellType.WALL)
		set_cell(x, grid_height - 1, CellType.WALL)
	for y in range(grid_height):
		set_cell(0, y, CellType.WALL)
		set_cell(grid_width - 1, y, CellType.WALL)

	# Some interior walls to make it interesting
	set_cell(3, 1, CellType.WALL)
	set_cell(3, 2, CellType.WALL)
	set_cell(3, 3, CellType.WALL)
	set_cell(3, 4, CellType.WALL)

	set_cell(6, 3, CellType.WALL)
	set_cell(6, 4, CellType.WALL)
	set_cell(6, 5, CellType.WALL)
	set_cell(6, 6, CellType.WALL)

	# Add a hazard
	set_cell(5, 2, CellType.HAZARD)
	set_cell(4, 5, CellType.HAZARD)

	# Set start and goal
	start_position = Vector2i(1, 1)
	goal_position = Vector2i(8, 6)
	set_cell(start_position.x, start_position.y, CellType.START)
	set_cell(goal_position.x, goal_position.y, CellType.GOAL)


## Set a cell type
func set_cell(x: int, y: int, cell_type: CellType) -> void:
	if x >= 0 and x < grid_width and y >= 0 and y < grid_height:
		grid[y][x] = cell_type
		if cell_type == CellType.START:
			start_position = Vector2i(x, y)
		elif cell_type == CellType.GOAL:
			goal_position = Vector2i(x, y)


## Get cell type at position
func get_cell(pos: Vector2i) -> CellType:
	if pos.x >= 0 and pos.x < grid_width and pos.y >= 0 and pos.y < grid_height:
		return grid[pos.y][pos.x]
	return CellType.WALL  # Out of bounds treated as wall


## Check if a position is walkable
func is_walkable(pos: Vector2i) -> bool:
	var cell = get_cell(pos)
	return cell != CellType.WALL


## Check if position is the goal
func is_goal(pos: Vector2i) -> bool:
	return get_cell(pos) == CellType.GOAL


## Check if position is a hazard
func is_hazard(pos: Vector2i) -> bool:
	return get_cell(pos) == CellType.HAZARD


## Get reward for reaching a position
func get_reward(pos: Vector2i, hit_wall: bool) -> float:
	if hit_wall:
		return wall_reward
	var cell = get_cell(pos)
	match cell:
		CellType.GOAL:
			return goal_reward
		CellType.HAZARD:
			return hazard_reward
		_:
			return step_reward


## Try to move in a direction, returns new position and whether movement was valid
func try_move(current_pos: Vector2i, direction: Vector2i) -> Dictionary:
	var new_pos = current_pos + direction
	var hit_wall = not is_walkable(new_pos)

	if hit_wall:
		new_pos = current_pos  # Stay in place

	var reward = get_reward(new_pos, hit_wall)
	var done = is_goal(new_pos) or is_hazard(new_pos)

	return {
		"new_pos": new_pos,
		"reward": reward,
		"done": done,
		"hit_wall": hit_wall,
		"reached_goal": is_goal(new_pos),
		"hit_hazard": is_hazard(new_pos)
	}


## Execute a step in the environment
func step(current_pos: Vector2i, action: int) -> Dictionary:
	var direction = RLManager.get_action_vector(action)
	var result = try_move(current_pos, direction)

	step_completed.emit(current_pos, action, result.reward, result.new_pos, result.done)

	if result.reached_goal:
		goal_reached.emit()
	elif result.hit_hazard:
		hazard_hit.emit()

	return result


## Reset the environment for a new episode
func reset() -> Vector2i:
	is_episode_active = true
	environment_reset.emit(start_position)
	return start_position


## Convert grid position to world position (center of cell)
func grid_to_world(grid_pos: Vector2i) -> Vector2:
	return Vector2(grid_pos.x * cell_size + cell_size / 2.0, grid_pos.y * cell_size + cell_size / 2.0)


## Convert world position to grid position
func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(world_pos.x / cell_size), int(world_pos.y / cell_size))


## Render the grid using custom drawing
func _render_grid() -> void:
	for y in range(grid_height):
		for x in range(grid_width):
			var cell = grid[y][x]
			var color = CELL_COLORS.get(cell, CELL_COLORS[CellType.EMPTY])
			var rect = Rect2(x * cell_size, y * cell_size, cell_size, cell_size)

			# Draw filled rectangle
			draw_rect(rect, color)

			# Draw border
			draw_rect(rect, Color(0.1, 0.1, 0.1), false, 2.0)

			# Draw special markers
			if cell == CellType.GOAL:
				_draw_goal_marker(Vector2(x * cell_size + cell_size / 2.0, y * cell_size + cell_size / 2.0))
			elif cell == CellType.HAZARD:
				_draw_hazard_marker(Vector2(x * cell_size + cell_size / 2.0, y * cell_size + cell_size / 2.0))
			elif cell == CellType.START:
				_draw_start_marker(Vector2(x * cell_size + cell_size / 2.0, y * cell_size + cell_size / 2.0))


## Draw goal marker (star/flag)
func _draw_goal_marker(center: Vector2) -> void:
	var size = cell_size * 0.3
	# Draw a simple flag shape
	draw_line(center + Vector2(-size, size), center + Vector2(-size, -size), Color.WHITE, 3.0)
	var flag_points = PackedVector2Array([
		center + Vector2(-size, -size),
		center + Vector2(size, -size * 0.5),
		center + Vector2(-size, 0)
	])
	draw_colored_polygon(flag_points, Color(1.0, 0.9, 0.2))


## Draw hazard marker (X)
func _draw_hazard_marker(center: Vector2) -> void:
	var size = cell_size * 0.25
	draw_line(center + Vector2(-size, -size), center + Vector2(size, size), Color.WHITE, 4.0)
	draw_line(center + Vector2(size, -size), center + Vector2(-size, size), Color.WHITE, 4.0)


## Draw start marker (circle)
func _draw_start_marker(center: Vector2) -> void:
	draw_circle(center, cell_size * 0.2, Color(0.9, 0.9, 1.0, 0.5))


## Toggle cell at position (for editor mode)
func toggle_cell(pos: Vector2i) -> void:
	var current = get_cell(pos)
	# Don't allow modifying start or goal easily
	if current == CellType.START or current == CellType.GOAL:
		return

	var new_type: CellType
	match current:
		CellType.EMPTY:
			new_type = CellType.WALL
		CellType.WALL:
			new_type = CellType.HAZARD
		CellType.HAZARD:
			new_type = CellType.EMPTY
		_:
			new_type = CellType.EMPTY

	set_cell(pos.x, pos.y, new_type)
	queue_redraw()


## Clear all except borders, start, and goal
func clear_obstacles() -> void:
	for y in range(1, grid_height - 1):
		for x in range(1, grid_width - 1):
			var pos = Vector2i(x, y)
			if pos != start_position and pos != goal_position:
				set_cell(x, y, CellType.EMPTY)
	queue_redraw()


## Get all valid (walkable) positions
func get_all_valid_positions() -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	for y in range(grid_height):
		for x in range(grid_width):
			if is_walkable(Vector2i(x, y)):
				positions.append(Vector2i(x, y))
	return positions
