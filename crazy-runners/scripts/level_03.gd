extends Node2D

const VICTORY_SCENE := preload("res://scenes/victory_screen.tscn")
const NEXT_LEVEL_PATH := "res://scenes/level_00.tscn" # Ex. "res://scenes/level_10.tscn" pour level_00.gd

var _menu: Control = null
var _victory_screen: Control = null
var _game_started := false

func _ready() -> void:
	get_tree().paused = false
	_game_started = true

	if has_node("Chronometer") and $Chronometer.has_method("start_timer"):
		$Chronometer.start_timer()
	else:
		push_error("Le nœud Chronometer est introuvable !")

	if has_node("FinishFlag"):
		$FinishFlag.player_finished.connect(_on_player_finished)
	else:
		push_error("Le nœud FinishFlag est introuvable !")

	_menu = get_node_or_null("MenuLayer/MainMenu")
	if _menu == null:
		_menu = get_node_or_null("MainMenu")

	if _menu != null:
		_menu.hide()
		if _menu.has_signal("play_requested"):
			_menu.play_requested.connect(_on_play_requested)
		if _menu.has_signal("resume_requested"):
			_menu.resume_requested.connect(_on_resume_requested)
	else:
		push_error("MainMenu introuvable.")

	_setup_victory_screen()

func _setup_victory_screen() -> void:
	var host: Node = get_node_or_null("VictoryLayer")
	if host == null:
		host = get_node_or_null("MenuLayer")
	if host == null:
		host = self

	_victory_screen = VICTORY_SCENE.instantiate()
	host.add_child(_victory_screen)
	if _victory_screen.has_signal("next_level_requested"):
		_victory_screen.next_level_requested.connect(_on_next_level_requested)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _game_started and _menu != null:
		if _victory_screen != null and _victory_screen.visible:
			return
		if not _menu.visible:
			if has_node("Chronometer") and $Chronometer.has_method("pause_timer"):
				$Chronometer.pause_timer()
			if _menu.has_method("open_menu"):
				_menu.open_menu("resume")
			get_viewport().set_input_as_handled()

func _on_play_requested() -> void:
	_game_started = true
	if has_node("Chronometer") and $Chronometer.has_method("start_timer"):
		$Chronometer.start_timer()
	else:
		push_error("Le nœud Chronometer est introuvable !")

func _on_resume_requested() -> void:
	if has_node("Chronometer") and $Chronometer.has_method("resume_timer"):
		$Chronometer.resume_timer()

func _on_player_finished() -> void:
	_game_started = false
	var final_time := 0.0
	if has_node("Chronometer") and $Chronometer.has_method("stop_timer"):
		final_time = $Chronometer.stop_timer()
	SaveManager.save_time(final_time)

	if _victory_screen != null and _victory_screen.has_method("open_victory"):
		_victory_screen.open_victory(final_time)

func _on_next_level_requested() -> void:
	get_tree().paused = false
	if not NEXT_LEVEL_PATH.is_empty() and ResourceLoader.exists(NEXT_LEVEL_PATH):
		get_tree().change_scene_to_file(NEXT_LEVEL_PATH)
	else:
		get_tree().reload_current_scene()
