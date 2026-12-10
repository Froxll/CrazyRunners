extends Area2D

@export_multiline var texte_panneau: String = "Appuie sur Shift pour dash"

@onready var bulle: PanelContainer = $PanelContainer
@onready var label: Label = $PanelContainer/Label

func _ready() -> void:
	label.text = texte_panneau
	bulle.visible = false

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		bulle.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body is CharacterBody2D:
		bulle.visible = false
