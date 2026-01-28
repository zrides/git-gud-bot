extends Node2D
## Main Scene Controller - Wires together all components

@onready var environment: GridEnvironment = $Environment
@onready var agent: RLAgent = $Environment/Agent
@onready var visualizer: QValueVisualizer = $Environment/Visualizer
@onready var training_controller: TrainingController = $TrainingController
@onready var ui: UIController = $UI

# Editor mode
var editor_mode: bool = false


func _ready() -> void:
	# Initialize components
	agent.initialize(environment)
	visualizer.initialize(environment)
	training_controller.initialize(environment, agent, visualizer)
	ui.initialize(training_controller)

	# Connect UI visualization button
	if ui.viz_button:
		ui.viz_button.pressed.connect(_on_viz_button_pressed)

	# Set initial agent position
	var start_pos = environment.reset()
	agent.set_grid_position(start_pos)

	# Initial visualization update
	visualizer.update_visualization()


func _input(event: InputEvent) -> void:
	# Keyboard shortcuts
	if event.is_action_pressed("pause"):
		training_controller.toggle_pause()

	if event.is_action_pressed("speed_up"):
		_increase_speed()

	if event.is_action_pressed("speed_down"):
		_decrease_speed()

	# Toggle visualization mode with V key
	if event is InputEventKey and event.pressed and event.keycode == KEY_V:
		visualizer.cycle_display_mode()

	# Toggle editor mode with E key
	if event is InputEventKey and event.pressed and event.keycode == KEY_E:
		editor_mode = not editor_mode

	# Handle mouse clicks for editor mode
	if editor_mode and event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_handle_editor_click(event.position)


## Handle click in editor mode
func _handle_editor_click(click_pos: Vector2) -> void:
	# Convert to local coordinates relative to environment
	var local_pos = environment.to_local(click_pos)
	var grid_pos = environment.world_to_grid(local_pos)

	# Toggle cell
	environment.toggle_cell(grid_pos)


## Cycle visualization button pressed
func _on_viz_button_pressed() -> void:
	visualizer.cycle_display_mode()


## Speed control helpers
func _increase_speed() -> void:
	var current = training_controller.current_speed
	if current <= TrainingController.SPEED_SLOW:
		training_controller.set_speed(TrainingController.SPEED_NORMAL)
	elif current <= TrainingController.SPEED_NORMAL:
		training_controller.set_speed(TrainingController.SPEED_FAST)
	elif current <= TrainingController.SPEED_FAST:
		training_controller.set_speed(TrainingController.SPEED_TURBO)


func _decrease_speed() -> void:
	var current = training_controller.current_speed
	if current >= TrainingController.SPEED_TURBO:
		training_controller.set_speed(TrainingController.SPEED_FAST)
	elif current >= TrainingController.SPEED_FAST:
		training_controller.set_speed(TrainingController.SPEED_NORMAL)
	elif current >= TrainingController.SPEED_NORMAL:
		training_controller.set_speed(TrainingController.SPEED_SLOW)
