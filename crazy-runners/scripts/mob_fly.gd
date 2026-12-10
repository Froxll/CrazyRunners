extends Area2D

@export var speed: float = 80.0
@export var patrol_distance: float = 200.0

var direction: int = -1
var start_x: float



func _ready() -> void:
	start_x = position.x
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	position.x += direction * speed * delta

	# Inverser le déplacement aux limites
	if position.x >= start_x + patrol_distance:
		position.x = start_x + patrol_distance
		direction = -1

	elif position.x <= start_x - patrol_distance:
		position.x = start_x - patrol_distance
		direction = 1

	$AnimatedSprite2D.flip_h = direction > 0
	$AnimatedSprite2D.play("fly")

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("player_hurtbox"):
		var player = area.owner
		if area.global_position.y < global_position.y - 40.0:
			var bounce_sound = player.get_node_or_null("SFX/BounceSound")
			if bounce_sound:
				bounce_sound.play()
			print("Mob ecrasé")
			player.velocity.y = -500
			queue_free()
		else:
			print("Joueur mort")
			var death_sound:  = player.get_node_or_null("SFX/DeathSound")
			if death_sound:
				death_sound.play()
			get_tree().call_deferred("reload_current_scene")
