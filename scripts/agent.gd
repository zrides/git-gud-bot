extends Node2D
class_name RLAgent
## Agent - Handles movement, action selection, and visual representation

signal moved(from_pos: Vector2i, to_pos: Vector2i)
signal action_taken(action: int)

# Current state
var grid_position: Vector2i = Vector2i(1, 1)
var target_world_position: Vector2
var is_moving: bool = false

# References
var environment: GridEnvironment = null

# Movement settings
@export var move_speed: float = 400.0  # Pixels per second
var instant_move: bool = false  # For fast training

# Visual
@onready var sprite: Node2D = $Sprite2D
@onready var direction_indicator: Node2D = $DirectionIndicator


func _ready() -> void:
	target_world_position = position


func _process(delta: float) -> void:
	if is_moving and not instant_move:
		# Smooth movement towards target
		var direction = (target_world_position - position)
		if direction.length() < 2.0:
			position = target_world_position
			is_moving = false
		else:
			position += direction.normalized() * move_speed * delta


## Initialize the agent with an environment reference
func initialize(env: GridEnvironment) -> void:
	environment = env


## Set position instantly (used for resets)
func set_grid_position(pos: Vector2i) -> void:
	grid_position = pos
	if environment:
		position = environment.grid_to_world(pos)
		target_world_position = position
	is_moving = false


## Move to a new grid position with animation
func move_to(new_pos: Vector2i) -> void:
	var old_pos = grid_position
	grid_position = new_pos

	if environment:
		target_world_position = environment.grid_to_world(new_pos)

	if instant_move:
		position = target_world_position
		is_moving = false
	else:
		is_moving = true

	moved.emit(old_pos, new_pos)


## Take an action and update position based on environment response
func take_action(action: int) -> Dictionary:
	if not environment:
		return {}

	action_taken.emit(action)

	# Update direction indicator
	_update_direction_indicator(action)

	# Save current state before moving
	var current_state = grid_position

	# Execute step in environment
	var result = environment.step(grid_position, action)

	# Move agent
	move_to(result.new_pos)

	# Notify RL manager with the ORIGINAL state (before move)
	RLManager.on_step_completed(current_state, action, result.reward, result.new_pos, result.done)

	return result


## Select and execute an action using current policy
func act() -> Dictionary:
	var action = RLManager.select_action(grid_position)
	return take_action(action)


## Check if agent has finished moving animation
func is_ready_for_next_action() -> bool:
	return not is_moving


## Set whether movements should be instant (for fast training)
func set_instant_movement(instant: bool) -> void:
	instant_move = instant
	if instant:
		position = target_world_position
		is_moving = false


## Update the direction indicator arrow
func _update_direction_indicator(action: int) -> void:
	if not direction_indicator:
		return

	# Rotate indicator to show last action direction
	var angles = [
		-PI / 2,  # UP
		0,        # RIGHT
		PI / 2,   # DOWN
		PI        # LEFT
	]
	direction_indicator.rotation = angles[action]


## Flash color when hitting wall or hazard
func flash_color(flash: Color) -> void:
	if sprite:
		var original_color = Color(0.2, 0.7, 1, 1)
		var tween = create_tween()
		tween.tween_property(sprite, "color", flash, 0.1)
		tween.tween_property(sprite, "color", original_color, 0.1)


## Show success animation
func show_success() -> void:
	flash_color(Color.GREEN)
	if sprite:
		var tween = create_tween()
		tween.tween_property(sprite, "scale", Vector2(1.3, 1.3), 0.15)
		tween.tween_property(sprite, "scale", Vector2(1.0, 1.0), 0.15)


## Show failure animation
func show_failure() -> void:
	flash_color(Color.RED)
