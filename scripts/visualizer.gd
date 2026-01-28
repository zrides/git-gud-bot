extends Node2D
class_name QValueVisualizer
## Visualizer - Draws Q-value overlays, arrows, and heatmaps

enum DisplayMode { NONE, ARROWS, HEATMAP, BOTH }

@export var display_mode: DisplayMode = DisplayMode.BOTH
@export var arrow_color: Color = Color(0.2, 0.6, 1.0, 0.8)
@export var arrow_size: float = 20.0
@export var show_values: bool = true

var environment: GridEnvironment = null
var cell_size: int = 64

# Cached Q-values for rendering
var cached_q_values: Dictionary = {}  # pos -> [q_values]
var min_q: float = 0.0
var max_q: float = 1.0


func _ready() -> void:
	# Connect to RL Manager signals
	RLManager.q_table_updated.connect(_on_q_table_updated)


func _draw() -> void:
	if not environment:
		return

	match display_mode:
		DisplayMode.ARROWS:
			_draw_arrows()
		DisplayMode.HEATMAP:
			_draw_heatmap()
		DisplayMode.BOTH:
			_draw_heatmap()
			_draw_arrows()


## Initialize with environment reference
func initialize(env: GridEnvironment) -> void:
	environment = env
	cell_size = env.cell_size


## Update cached Q-values and trigger redraw
func update_visualization() -> void:
	if not environment:
		return

	cached_q_values.clear()
	min_q = 0.0
	max_q = 0.001  # Avoid division by zero

	# Cache Q-values for all valid positions
	var positions = environment.get_all_valid_positions()
	for pos in positions:
		var q_values = RLManager.get_q_values_for_state(pos)
		cached_q_values[pos] = q_values

		for q in q_values:
			min_q = min(min_q, q)
			max_q = max(max_q, q)

	queue_redraw()


## Draw directional arrows showing best actions
func _draw_arrows() -> void:
	for pos in cached_q_values:
		var q_values: Array = cached_q_values[pos]
		var center = Vector2(pos.x * cell_size + cell_size / 2.0, pos.y * cell_size + cell_size / 2.0)

		# Find best action(s)
		var max_q_val = q_values.max()

		# Skip if no learning has happened yet
		if abs(max_q_val) < 0.001 and abs(q_values.min()) < 0.001:
			continue

		# Draw arrow for each action, sized by relative Q-value
		for action in range(4):
			var q_val = q_values[action]
			var direction = RLManager.get_action_vector(action)

			# Normalize Q-value to 0-1 range for sizing
			var normalized = 0.0
			if max_q - min_q > 0.001:
				normalized = (q_val - min_q) / (max_q - min_q)

			# Only draw arrows for positive relative values
			if normalized < 0.1:
				continue

			var arrow_length = arrow_size * normalized
			var start = center
			var end = center + Vector2(direction) * arrow_length

			# Color based on whether this is the best action
			var color = arrow_color
			if abs(q_val - max_q_val) < 0.001:
				color = Color(0.2, 1.0, 0.3, 0.9)  # Green for best action

			_draw_arrow(start, end, color, 2.0 + normalized * 2.0)


## Draw a single arrow
func _draw_arrow(start: Vector2, end: Vector2, color: Color, width: float) -> void:
	var direction = (end - start).normalized()
	var length = (end - start).length()

	if length < 3:
		return

	# Draw line
	draw_line(start, end, color, width)

	# Draw arrowhead
	var head_size = min(8.0, length * 0.4)
	var perpendicular = Vector2(-direction.y, direction.x)
	var head_base = end - direction * head_size

	var head_points = PackedVector2Array([
		end,
		head_base + perpendicular * head_size * 0.5,
		head_base - perpendicular * head_size * 0.5
	])
	draw_colored_polygon(head_points, color)


## Draw heatmap showing max Q-values per cell
func _draw_heatmap() -> void:
	for pos in cached_q_values:
		var q_values: Array = cached_q_values[pos]
		var max_q_val = q_values.max()

		# Normalize to 0-1
		var normalized = 0.0
		if max_q - min_q > 0.001:
			normalized = (max_q_val - min_q) / (max_q - min_q)

		# Color from blue (low) to red (high)
		var color = _value_to_color(normalized)
		color.a = 0.3  # Semi-transparent

		var rect = Rect2(
			pos.x * cell_size + 2,
			pos.y * cell_size + 2,
			cell_size - 4,
			cell_size - 4
		)
		draw_rect(rect, color)

		# Draw text value
		if show_values and abs(max_q_val) > 0.001:
			var text_pos = Vector2(pos.x * cell_size + 4, pos.y * cell_size + cell_size - 4)
			draw_string(
				ThemeDB.fallback_font,
				text_pos,
				"%.1f" % max_q_val,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				10,
				Color.WHITE
			)


## Convert normalized value to color (blue -> green -> yellow -> red)
func _value_to_color(value: float) -> Color:
	value = clamp(value, 0.0, 1.0)

	if value < 0.25:
		# Blue to Cyan
		var t = value / 0.25
		return Color(0.0, t, 1.0)
	elif value < 0.5:
		# Cyan to Green
		var t = (value - 0.25) / 0.25
		return Color(0.0, 1.0, 1.0 - t)
	elif value < 0.75:
		# Green to Yellow
		var t = (value - 0.5) / 0.25
		return Color(t, 1.0, 0.0)
	else:
		# Yellow to Red
		var t = (value - 0.75) / 0.25
		return Color(1.0, 1.0 - t, 0.0)


## Called when Q-table is updated
func _on_q_table_updated(_state: Vector2i, _action: int, _value: float) -> void:
	# Don't update every single change during fast training
	# Main scene will call update_visualization periodically
	pass


## Set display mode
func set_display_mode(mode: DisplayMode) -> void:
	display_mode = mode
	queue_redraw()


## Cycle through display modes
func cycle_display_mode() -> void:
	display_mode = (display_mode + 1) % 4 as DisplayMode
	queue_redraw()


## Toggle value display
func toggle_values() -> void:
	show_values = not show_values
	queue_redraw()
