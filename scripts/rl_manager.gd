extends Node
## RL Manager - Handles Q-learning algorithm and training loop
## Autoloaded singleton accessible via RLManager

signal episode_started(episode_num: int)
signal episode_ended(episode_num: int, total_reward: float, steps: int)
signal step_taken(state: Vector2i, action: int, reward: float, next_state: Vector2i)
signal q_table_updated(state: Vector2i, action: int, new_value: float)
signal training_stats_updated(stats: Dictionary)

# Q-learning parameters
var alpha: float = 0.1  # Learning rate
var gamma: float = 0.95  # Discount factor
var epsilon: float = 1.0  # Exploration rate
var epsilon_decay: float = 0.995  # Decay per episode
var epsilon_min: float = 0.01  # Minimum exploration

# Q-table: Dictionary mapping (state, action) -> q_value
# Key format: "x,y,action" where action is 0-3
var q_table: Dictionary = {}

# Actions: 0=UP, 1=RIGHT, 2=DOWN, 3=LEFT
const ACTIONS = [
	Vector2i(0, -1),  # UP
	Vector2i(1, 0),   # RIGHT
	Vector2i(0, 1),   # DOWN
	Vector2i(-1, 0)   # LEFT
]
const ACTION_NAMES = ["UP", "RIGHT", "DOWN", "LEFT"]

# Training state
var current_episode: int = 0
var total_episodes: int = 0
var episode_reward: float = 0.0
var episode_steps: int = 0
var max_steps_per_episode: int = 200
var is_training: bool = false
var training_speed: float = 1.0  # Multiplier for step delay

# Statistics tracking
var total_rewards: Array[float] = []
var success_count: int = 0
var recent_successes: Array[bool] = []  # Last 100 episodes
var steps_history: Array[int] = []


func _ready() -> void:
	pass


## Get Q-value for a state-action pair
func get_q_value(state: Vector2i, action: int) -> float:
	var key = _make_key(state, action)
	return q_table.get(key, 0.0)


## Set Q-value for a state-action pair
func set_q_value(state: Vector2i, action: int, value: float) -> void:
	var key = _make_key(state, action)
	q_table[key] = value
	q_table_updated.emit(state, action, value)


## Get all Q-values for a state (returns array of 4 values)
func get_q_values_for_state(state: Vector2i) -> Array[float]:
	var values: Array[float] = []
	for action in range(4):
		values.append(get_q_value(state, action))
	return values


## Get the maximum Q-value for a state
func get_max_q_value(state: Vector2i) -> float:
	var values = get_q_values_for_state(state)
	return values.max()


## Get the best action for a state (greedy)
func get_best_action(state: Vector2i) -> int:
	var values = get_q_values_for_state(state)
	var max_val = values.max()
	# If all values are equal, return random action
	if values.count(max_val) == values.size():
		return randi() % 4
	return values.find(max_val)


## Select action using epsilon-greedy policy
func select_action(state: Vector2i) -> int:
	if randf() < epsilon:
		# Explore: random action
		return randi() % 4
	else:
		# Exploit: best known action
		return get_best_action(state)


## Q-learning update rule
## Q(s,a) <- Q(s,a) + alpha * [reward + gamma * max Q(s',a') - Q(s,a)]
func update_q_value(state: Vector2i, action: int, reward: float, next_state: Vector2i, done: bool) -> void:
	var current_q = get_q_value(state, action)
	var max_next_q = 0.0 if done else get_max_q_value(next_state)

	var td_target = reward + gamma * max_next_q
	var td_error = td_target - current_q
	var new_q = current_q + alpha * td_error

	set_q_value(state, action, new_q)


## Called when an episode step is completed
func on_step_completed(state: Vector2i, action: int, reward: float, next_state: Vector2i, done: bool) -> void:
	# Update Q-table
	update_q_value(state, action, reward, next_state, done)

	# Track episode stats
	episode_reward += reward
	episode_steps += 1

	step_taken.emit(state, action, reward, next_state)


## Start a new episode
func start_episode() -> void:
	current_episode += 1
	episode_reward = 0.0
	episode_steps = 0
	episode_started.emit(current_episode)


## End the current episode
func end_episode(reached_goal: bool) -> void:
	# Decay epsilon
	epsilon = max(epsilon_min, epsilon * epsilon_decay)

	# Track statistics
	total_rewards.append(episode_reward)
	steps_history.append(episode_steps)

	if reached_goal:
		success_count += 1

	recent_successes.append(reached_goal)
	if recent_successes.size() > 100:
		recent_successes.pop_front()

	episode_ended.emit(current_episode, episode_reward, episode_steps)
	_emit_stats()


## Emit current training statistics
func _emit_stats() -> void:
	var success_rate = 0.0
	if recent_successes.size() > 0:
		var successes = recent_successes.count(true)
		success_rate = float(successes) / recent_successes.size()

	var avg_reward = 0.0
	if total_rewards.size() > 0:
		var recent_rewards = total_rewards.slice(-100)
		for r in recent_rewards:
			avg_reward += r
		avg_reward /= recent_rewards.size()

	var stats = {
		"episode": current_episode,
		"epsilon": epsilon,
		"success_rate": success_rate,
		"avg_reward": avg_reward,
		"total_successes": success_count,
		"q_table_size": q_table.size()
	}

	training_stats_updated.emit(stats)


## Reset training completely
func reset_training() -> void:
	q_table.clear()
	current_episode = 0
	epsilon = 1.0
	total_rewards.clear()
	success_count = 0
	recent_successes.clear()
	steps_history.clear()
	_emit_stats()


## Create key string for Q-table
func _make_key(state: Vector2i, action: int) -> String:
	return "%d,%d,%d" % [state.x, state.y, action]


## Set learning parameters
func set_parameters(new_alpha: float, new_gamma: float, new_epsilon: float) -> void:
	alpha = clamp(new_alpha, 0.01, 1.0)
	gamma = clamp(new_gamma, 0.0, 1.0)
	epsilon = clamp(new_epsilon, epsilon_min, 1.0)
	_emit_stats()


## Get action direction vector
func get_action_vector(action: int) -> Vector2i:
	return ACTIONS[action]


## Get action name
func get_action_name(action: int) -> String:
	return ACTION_NAMES[action]


## Save Q-table to file
func save_q_table(filepath: String) -> bool:
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	if file:
		file.store_var(q_table)
		file.store_var(current_episode)
		file.store_var(epsilon)
		file.close()
		return true
	return false


## Load Q-table from file
func load_q_table(filepath: String) -> bool:
	var file = FileAccess.open(filepath, FileAccess.READ)
	if file:
		q_table = file.get_var()
		current_episode = file.get_var()
		epsilon = file.get_var()
		file.close()
		_emit_stats()
		return true
	return false
