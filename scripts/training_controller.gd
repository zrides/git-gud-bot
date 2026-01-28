extends Node
class_name TrainingController
## Training Controller - Manages the training loop and coordinates components

signal training_started()
signal training_paused()
signal training_resumed()
signal training_reset()

enum TrainingState { STOPPED, RUNNING, PAUSED }

# Training configuration
@export var steps_per_second: float = 10.0  # At normal speed
@export var max_steps_per_episode: int = 200

# Speed presets
const SPEED_PAUSED = 0.0
const SPEED_SLOW = 2.0
const SPEED_NORMAL = 10.0
const SPEED_FAST = 50.0
const SPEED_TURBO = 500.0

# Current state
var state: TrainingState = TrainingState.STOPPED
var current_speed: float = SPEED_NORMAL
var step_timer: float = 0.0
var episode_steps: int = 0

# References (set by Main scene)
var environment: GridEnvironment = null
var agent: RLAgent = null
var visualizer: QValueVisualizer = null

# Visualization update frequency
var viz_update_counter: int = 0
var viz_update_frequency: int = 10  # Update every N steps


func _process(delta: float) -> void:
	if state != TrainingState.RUNNING:
		return

	if current_speed <= 0:
		return

	step_timer += delta

	var step_interval = 1.0 / current_speed

	# Execute multiple steps if needed (for fast training)
	while step_timer >= step_interval and state == TrainingState.RUNNING:
		step_timer -= step_interval
		_execute_step()

		# Update visualization periodically
		viz_update_counter += 1
		if viz_update_counter >= viz_update_frequency:
			viz_update_counter = 0
			if visualizer:
				visualizer.update_visualization()


## Initialize with component references
func initialize(env: GridEnvironment, ag: RLAgent, viz: QValueVisualizer) -> void:
	environment = env
	agent = ag
	visualizer = viz

	# Set agent to instant movement for faster speeds
	_update_agent_movement_mode()


## Start or resume training
func start_training() -> void:
	if state == TrainingState.STOPPED:
		_start_new_episode()
		training_started.emit()
	elif state == TrainingState.PAUSED:
		training_resumed.emit()

	state = TrainingState.RUNNING


## Pause training
func pause_training() -> void:
	if state == TrainingState.RUNNING:
		state = TrainingState.PAUSED
		training_paused.emit()


## Toggle pause/resume
func toggle_pause() -> void:
	if state == TrainingState.RUNNING:
		pause_training()
	elif state == TrainingState.PAUSED:
		start_training()


## Stop and reset training
func reset_training() -> void:
	state = TrainingState.STOPPED
	RLManager.reset_training()

	if environment and agent:
		var start_pos = environment.reset()
		agent.set_grid_position(start_pos)

	if visualizer:
		visualizer.update_visualization()

	training_reset.emit()


## Set training speed
func set_speed(speed: float) -> void:
	current_speed = speed
	_update_agent_movement_mode()

	# Adjust visualization frequency based on speed
	if speed <= SPEED_NORMAL:
		viz_update_frequency = 1
	elif speed <= SPEED_FAST:
		viz_update_frequency = 10
	else:
		viz_update_frequency = 50


## Set speed by preset name
func set_speed_preset(preset: String) -> void:
	match preset:
		"paused":
			pause_training()
		"slow":
			set_speed(SPEED_SLOW)
			if state == TrainingState.PAUSED:
				start_training()
		"normal":
			set_speed(SPEED_NORMAL)
			if state == TrainingState.PAUSED:
				start_training()
		"fast":
			set_speed(SPEED_FAST)
			if state == TrainingState.PAUSED:
				start_training()
		"turbo":
			set_speed(SPEED_TURBO)
			if state == TrainingState.PAUSED:
				start_training()


## Execute one training step
func _execute_step() -> void:
	if not agent or not environment:
		return

	# Wait for agent movement animation at slower speeds
	if current_speed <= SPEED_NORMAL and not agent.is_ready_for_next_action():
		return

	# Take action
	var result = agent.act()
	episode_steps += 1

	# Check for episode end
	var episode_done = result.done or episode_steps >= max_steps_per_episode

	if episode_done:
		_end_episode(result.reached_goal if result.has("reached_goal") else false)
		_start_new_episode()


## Start a new episode
func _start_new_episode() -> void:
	RLManager.start_episode()
	episode_steps = 0

	if environment and agent:
		var start_pos = environment.reset()
		agent.set_grid_position(start_pos)


## End the current episode
func _end_episode(reached_goal: bool) -> void:
	RLManager.end_episode(reached_goal)

	# Visual feedback
	if agent:
		if reached_goal:
			agent.show_success()
		else:
			agent.show_failure()


## Update agent movement mode based on speed
func _update_agent_movement_mode() -> void:
	if agent:
		agent.set_instant_movement(current_speed > SPEED_NORMAL)


## Get current training state as string
func get_state_string() -> String:
	match state:
		TrainingState.STOPPED:
			return "Stopped"
		TrainingState.RUNNING:
			return "Running"
		TrainingState.PAUSED:
			return "Paused"
	return "Unknown"


## Check if training is active
func is_training() -> bool:
	return state == TrainingState.RUNNING
