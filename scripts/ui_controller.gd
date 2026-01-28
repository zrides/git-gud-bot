extends Control
class_name UIController
## UI Controller - Manages the dashboard and control panel

# References to UI elements (set via @onready or inspector)
@onready var episode_label: Label = $StatsPanel/VBox/EpisodeLabel
@onready var epsilon_label: Label = $StatsPanel/VBox/EpsilonLabel
@onready var success_label: Label = $StatsPanel/VBox/SuccessLabel
@onready var reward_label: Label = $StatsPanel/VBox/RewardLabel
@onready var state_label: Label = $StatsPanel/VBox/StateLabel

@onready var alpha_slider: HSlider = $ControlPanel/VBox/AlphaContainer/AlphaSlider
@onready var alpha_value: Label = $ControlPanel/VBox/AlphaContainer/AlphaValue
@onready var gamma_slider: HSlider = $ControlPanel/VBox/GammaContainer/GammaSlider
@onready var gamma_value: Label = $ControlPanel/VBox/GammaContainer/GammaValue
@onready var epsilon_slider: HSlider = $ControlPanel/VBox/EpsilonContainer/EpsilonSlider
@onready var epsilon_value: Label = $ControlPanel/VBox/EpsilonContainer/EpsilonValue

@onready var start_button: Button = $ControlPanel/VBox/ButtonContainer/StartButton
@onready var pause_button: Button = $ControlPanel/VBox/ButtonContainer/PauseButton
@onready var reset_button: Button = $ControlPanel/VBox/ButtonContainer/ResetButton

@onready var speed_slider: HSlider = $ControlPanel/VBox/SpeedContainer/SpeedSlider
@onready var speed_label: Label = $ControlPanel/VBox/SpeedContainer/SpeedLabel

@onready var viz_button: Button = $ControlPanel/VBox/VizButton

# Training controller reference
var training_controller: TrainingController = null


func _ready() -> void:
	# Connect to RL Manager signals
	RLManager.training_stats_updated.connect(_on_stats_updated)

	# Setup slider connections
	if alpha_slider:
		alpha_slider.value_changed.connect(_on_alpha_changed)
		alpha_slider.value = RLManager.alpha
	if gamma_slider:
		gamma_slider.value_changed.connect(_on_gamma_changed)
		gamma_slider.value = RLManager.gamma
	if epsilon_slider:
		epsilon_slider.value_changed.connect(_on_epsilon_changed)
		epsilon_slider.value = RLManager.epsilon
	if speed_slider:
		speed_slider.value_changed.connect(_on_speed_changed)

	# Setup button connections
	if start_button:
		start_button.pressed.connect(_on_start_pressed)
	if pause_button:
		pause_button.pressed.connect(_on_pause_pressed)
	if reset_button:
		reset_button.pressed.connect(_on_reset_pressed)
	if viz_button:
		viz_button.pressed.connect(_on_viz_pressed)

	_update_parameter_labels()


## Initialize with training controller reference
func initialize(controller: TrainingController) -> void:
	training_controller = controller

	if training_controller:
		training_controller.training_started.connect(_on_training_started)
		training_controller.training_paused.connect(_on_training_paused)
		training_controller.training_reset.connect(_on_training_reset)


## Update stats display
func _on_stats_updated(stats: Dictionary) -> void:
	if episode_label:
		episode_label.text = "Episode: %d" % stats.get("episode", 0)
	if epsilon_label:
		epsilon_label.text = "Epsilon: %.3f" % stats.get("epsilon", 1.0)
	if success_label:
		var rate = stats.get("success_rate", 0.0) * 100
		success_label.text = "Success Rate: %.1f%%" % rate
	if reward_label:
		reward_label.text = "Avg Reward: %.1f" % stats.get("avg_reward", 0.0)

	# Update epsilon slider to reflect decay
	if epsilon_slider and not epsilon_slider.has_focus():
		epsilon_slider.set_value_no_signal(stats.get("epsilon", 1.0))
		_update_parameter_labels()


## Update training state display
func _update_state_display() -> void:
	if state_label and training_controller:
		state_label.text = "State: " + training_controller.get_state_string()


## Parameter slider callbacks
func _on_alpha_changed(value: float) -> void:
	RLManager.alpha = value
	_update_parameter_labels()


func _on_gamma_changed(value: float) -> void:
	RLManager.gamma = value
	_update_parameter_labels()


func _on_epsilon_changed(value: float) -> void:
	RLManager.epsilon = value
	_update_parameter_labels()


func _on_speed_changed(value: float) -> void:
	if training_controller:
		# Convert slider value (0-4) to speed preset
		var speeds = [
			TrainingController.SPEED_SLOW,
			TrainingController.SPEED_NORMAL,
			TrainingController.SPEED_FAST,
			TrainingController.SPEED_TURBO
		]
		var speed_names = ["Slow", "Normal", "Fast", "Turbo"]

		var index = int(value)
		index = clamp(index, 0, speeds.size() - 1)
		training_controller.set_speed(speeds[index])

		if speed_label:
			speed_label.text = speed_names[index]


func _update_parameter_labels() -> void:
	if alpha_value:
		alpha_value.text = "%.2f" % RLManager.alpha
	if gamma_value:
		gamma_value.text = "%.2f" % RLManager.gamma
	if epsilon_value:
		epsilon_value.text = "%.2f" % RLManager.epsilon


## Button callbacks
func _on_start_pressed() -> void:
	if training_controller:
		training_controller.start_training()


func _on_pause_pressed() -> void:
	if training_controller:
		training_controller.toggle_pause()


func _on_reset_pressed() -> void:
	if training_controller:
		training_controller.reset_training()


func _on_viz_pressed() -> void:
	# This will be connected to visualizer by Main scene
	pass


## Training state callbacks
func _on_training_started() -> void:
	_update_state_display()
	if start_button:
		start_button.text = "Running"
		start_button.disabled = true
	if pause_button:
		pause_button.disabled = false


func _on_training_paused() -> void:
	_update_state_display()
	if start_button:
		start_button.text = "Start"
		start_button.disabled = false
	if pause_button:
		pause_button.text = "Resume"


func _on_training_reset() -> void:
	_update_state_display()
	if start_button:
		start_button.text = "Start"
		start_button.disabled = false
	if pause_button:
		pause_button.text = "Pause"
		pause_button.disabled = true
