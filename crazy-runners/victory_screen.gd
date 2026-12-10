extends Control

signal next_level_requested

@export var three_star_max_sec: float = 24.0
@export var two_star_max_sec: float = 33.0
@export var star_filled_texture: Texture2D
@export var star_empty_texture: Texture2D

@onready var _stars: Array[Node] = [
	get_node_or_null("%Star1"),
	get_node_or_null("%Star2"),
	get_node_or_null("%Star3")
]

func _ready() -> void:
	hide()
	if has_node("%NextLevelButton"):
		%NextLevelButton.pressed.connect(_on_next_level_pressed)
	if has_node("%QuitButton"):
		%QuitButton.pressed.connect(_on_quit_pressed)

func open_victory(final_time: float) -> void:
	var formatted : String = SaveManager.format_time(final_time) if Engine.has_singleton("SaveManager") or has_node("/root/SaveManager") else "%.2f s" % final_time
	if has_node("%TimeLabel"):
		%TimeLabel.text = "Time: " + formatted

	var earned_stars := _compute_stars(final_time)
	_update_stars_visual(earned_stars)

	show()
	get_tree().paused = true

func _compute_stars(final_time: float) -> int:
	if final_time <= three_star_max_sec:
		return 3
	elif final_time <= two_star_max_sec:
		return 2
	return 1

func _update_stars_visual(earned_stars: int) -> void:
	for i in range(_stars.size()):
		var star := _stars[i]
		if star == null:
			continue
		var is_filled := (i + 1) <= earned_stars
		if star is TextureRect:
			if is_filled and star_filled_texture != null:
				star.texture = star_filled_texture
			elif not is_filled and star_empty_texture != null:
				star.texture = star_empty_texture
			star.modulate = Color.WHITE if is_filled else Color(1.0, 1.0, 1.0, 0.35)
		elif "modulate" in star:
			star.modulate = Color.WHITE if is_filled else Color(0.4, 0.4, 0.4, 0.5)

func _on_next_level_pressed() -> void:
	get_tree().paused = false
	next_level_requested.emit()

func _on_quit_pressed() -> void:
	get_tree().quit()
