extends CanvasLayer

var running: bool = false
var elapsed_time: float = 0.0
var start_ms: int = 0

@onready var time_label: Label = $MarginContainer/TimeLabel

func _ready() -> void:
	time_label.text = "Temps : 00:00.00"

func _process(_delta: float) -> void:
	if running:
		elapsed_time = (Time.get_ticks_msec() - start_ms) / 1000.0
		time_label.text = "Temps : " + SaveManager.format_time(elapsed_time)

func start_timer() -> void:
	elapsed_time = 0.0
	start_ms = Time.get_ticks_msec()
	running = true
	time_label.text = "Temps : " + SaveManager.format_time(elapsed_time)

func pause_timer() -> void:
	if running:
		elapsed_time = (Time.get_ticks_msec() - start_ms) / 1000.0
		running = false
		time_label.text = "Temps : " + SaveManager.format_time(elapsed_time)

func resume_timer() -> void:
	if not running:
		start_ms = Time.get_ticks_msec() - int(elapsed_time * 1000.0)
		running = true

func stop_timer() -> float:
	if running:
		elapsed_time = (Time.get_ticks_msec() - start_ms) / 1000.0
	running = false
	time_label.text = "Temps : " + SaveManager.format_time(elapsed_time)
	return elapsed_time
