@tool
extends Area2D

# 0 = Beige, 1 = Green, 2 = Yellow.
@export_enum("Beige", "Green", "Yellow") var target_form: int = 0:
	set(value):
		target_form = value
		_update_icon()

# Assign these PNG files from Godot's Inspector.
@export var beige_icon: Texture2D:
	set(value):
		beige_icon = value
		_update_icon()

@export var green_icon: Texture2D:
	set(value):
		green_icon = value
		_update_icon()

@export var yellow_icon: Texture2D:
	set(value):
		yellow_icon = value
		_update_icon()


func _ready() -> void:
	_update_icon()

	if Engine.is_editor_hint():
		return

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _update_icon() -> void:
	var icon := get_node_or_null("HelmetIcon") as Sprite2D
	if icon == null:
		return

	match target_form:
		0:
			icon.texture = beige_icon
		1:
			icon.texture = green_icon
		2:
			icon.texture = yellow_icon


func get_target_form() -> int:
	return target_form


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("register_transform_sign"):
		body.register_transform_sign(self)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_transform_sign"):
		body.unregister_transform_sign(self)
