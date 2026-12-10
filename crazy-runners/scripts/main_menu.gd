extends Control

signal play_requested
signal resume_requested

const LEVEL_PATHS := {
	"tuto": "res://scenes/level_10.tscn",
	"level_1": "res://scenes/level_01.tscn",
	"level_2": "res://scenes/level_02.tscn",
	"level_3": "res://scenes/level_03.tscn",
}

var _mode := "play"

func _ready() -> void:
	if has_node("%PlayButton"):
		%PlayButton.pressed.connect(_on_play_or_resume_pressed)
	if has_node("%QuitButton"):
		%QuitButton.pressed.connect(_on_quit_pressed)
	if has_node("%ControlsButton"):
		%ControlsButton.pressed.connect(_on_controls_pressed)
	if has_node("%BackButton"):
		%BackButton.pressed.connect(_on_back_pressed)
	if has_node("%LevelsButton"):
		%LevelsButton.pressed.connect(_on_levels_pressed)
	if has_node("%LevelsBackButton"):
		%LevelsBackButton.pressed.connect(_on_levels_back_pressed)
	if has_node("%TutoButton"):
		%TutoButton.pressed.connect(_on_level_selected.bind("tuto"))
	if has_node("%Level1Button"):
		%Level1Button.pressed.connect(_on_level_selected.bind("level_1"))
	if has_node("%Level2Button"):
		%Level2Button.pressed.connect(_on_level_selected.bind("level_2"))
	if has_node("%Level3Button"):
		%Level3Button.pressed.connect(_on_level_selected.bind("level_3"))

	if has_node("%ControlsPanel"):
		%ControlsPanel.hide()
	if has_node("%LevelsPanel"):
		%LevelsPanel.hide()
	if has_node("%MenuCard"):
		%MenuCard.show()

	_apply_button_label()

func open_menu(mode: String = "play") -> void:
	_mode = mode
	if has_node("%ControlsPanel"):
		%ControlsPanel.hide()
	if has_node("%LevelsPanel"):
		%LevelsPanel.hide()
	if has_node("%MenuCard"):
		%MenuCard.show()
	_apply_button_label()
	show()
	get_tree().paused = true

func _on_controls_pressed() -> void:
	if has_node("%LevelsPanel"):
		%LevelsPanel.hide()
	if has_node("%MenuCard"):
		%MenuCard.hide()
	if has_node("%ControlsPanel"):
		%ControlsPanel.show()

func _on_levels_pressed() -> void:
	if has_node("%ControlsPanel"):
		%ControlsPanel.hide()
	if has_node("%MenuCard"):
		%MenuCard.hide()
	if has_node("%LevelsPanel"):
		%LevelsPanel.show()

func _on_back_pressed() -> void:
	if has_node("%ControlsPanel"):
		%ControlsPanel.hide()
	if has_node("%LevelsPanel"):
		%LevelsPanel.hide()
	if has_node("%MenuCard"):
		%MenuCard.show()

func _on_levels_back_pressed() -> void:
	_on_back_pressed()

func _on_level_selected(level_key: String) -> void:
	var path: String = LEVEL_PATHS.get(level_key, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("Scène de niveau introuvable pour : " + level_key + " (" + path + ")")
		return
	hide()
	get_tree().paused = false
	get_tree().change_scene_to_file(path)

func _apply_button_label() -> void:
	if has_node("%PlayButton") and "text" in %PlayButton:
		%PlayButton.text = "Resume" if _mode == "resume" else "Play"

func _on_play_or_resume_pressed() -> void:
	hide()
	get_tree().paused = false
	if _mode == "resume":
		resume_requested.emit()
	else:
		play_requested.emit()

func _on_quit_pressed() -> void:
	get_tree().quit()
