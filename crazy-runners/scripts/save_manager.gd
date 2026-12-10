extends Node

const SAVE_PATH = "user://times.cfg"

var last_time: float = -1.0
var best_time: float = -1.0

func _ready() -> void:
	load_times()

func load_times() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		last_time = float(config.get_value("times", "last", -1.0))
		best_time = float(config.get_value("times", "best", -1.0))

func save_time(seconds: float) -> void:
	last_time = seconds
	
	if best_time < 0.0 or seconds < best_time:
		best_time = seconds
		
	var config := ConfigFile.new()
	config.set_value("times", "last", last_time)
	config.set_value("times", "best", best_time)
	
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_error("Erreur de sauvegarde : " + str(error))

func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--.--"
		
	var minutes := int(seconds / 60.0)
	var remaining := fmod(seconds, 60.0)
	return "%02d:%05.2f" % [minutes, remaining]
