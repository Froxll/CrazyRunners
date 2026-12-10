extends CharacterBody2D

@export var speed: float = 80.0
var gravity: float = 980.0
var direction: int = -1

func _ready() -> void:
	$Area2D.area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	# Gravité
	if not is_on_floor():
		velocity.y += gravity * delta
	if is_on_wall() or (is_on_floor() and not $RayCast2D.is_colliding()):
		flip_direction()
	velocity.x = direction * speed
	move_and_slide()
	$AnimatedSprite2D.play("snail")
	
func flip_direction() -> void:
	direction *= -1
	$AnimatedSprite2D.flip_h = direction > 0
	$RayCast2D.target_position.x *= -1
	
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
			var death_sound = player.get_node_or_null("SFX/DeathSound")
			if death_sound:
				death_sound.play()
			get_tree().call_deferred("reload_current_scene")
	
