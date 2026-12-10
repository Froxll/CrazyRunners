extends Area2D

signal player_finished
var triggered: bool = false

func _ready() -> void:
	$AnimatedSprite2D.play("default")
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
		
	if triggered:
		return
		
	triggered = true
	print("Drapeau touché par le joueur !")
	player_finished.emit()
