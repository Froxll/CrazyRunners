
extends Path2D

# Modes de déplacement
enum MovementMode {
    PING_PONG,
    LOOP
}

# Paramètres propres à chaque scie
@export var movement_mode: MovementMode = MovementMode.PING_PONG

@export_range(10.0, 1500.0, 10.0) var move_speed: float = 150.0

@export_range(-1080.0, 1080.0, 10.0) var rotation_speed: float = 360.0

@export_range(0.0, 1.0, 0.01) var start_ratio: float = 0.0


# Références
@onready var path_follow: PathFollow2D = $PathFollow2D
@onready var saw_area: Area2D = $PathFollow2D/Saw
@onready var sprite: Sprite2D = $PathFollow2D/Saw/Sprite2D


# Variables internes
var direction: float = 1.0
var path_length: float = 0.0
var player_killed: bool = false


func _ready() -> void:
    # Connexion automatique du signal de collision
    saw_area.body_entered.connect(_on_body_entered)

    # Ne pas orienter la scie selon la courbe
    path_follow.rotates = false

    # Vérifier le chemin
    if curve == null or curve.point_count < 2:
        push_warning("La scie doit avoir un chemin avec au moins 2 points.")
        set_physics_process(false)
        return

    # Calculer la longueur du chemin
    path_length = curve.get_baked_length()

    if path_length <= 0.0:
        push_warning("Le chemin de la scie est trop court.")
        set_physics_process(false)
        return

    # Configurer le déplacement
    path_follow.loop = movement_mode == MovementMode.LOOP

    # Position initiale sur le chemin
    path_follow.progress = start_ratio * path_length


func _physics_process(delta: float) -> void:
    # Rotation permanente de la scie
    sprite.rotation += deg_to_rad(rotation_speed) * delta

    # Mouvement le long du chemin
    match movement_mode:
        MovementMode.PING_PONG:
            move_ping_pong(delta)

        MovementMode.LOOP:
            move_loop(delta)


# Aller-retour entre les extrémités
func move_ping_pong(delta: float) -> void:
    var next_progress := path_follow.progress + move_speed * direction * delta

    if next_progress >= path_length:
        next_progress = path_length
        direction = -1.0

    elif next_progress <= 0.0:
        next_progress = 0.0
        direction = 1.0

    path_follow.progress = next_progress


# Parcours en boucle
func move_loop(delta: float) -> void:
    path_follow.progress = fposmod(
        path_follow.progress + move_speed * delta,
        path_length
    )


# Contact avec un objet
func _on_body_entered(body: Node2D) -> void:
    if not body.is_in_group("player"):
        return

    if player_killed:
        return

    player_killed = true

    # Redémarrer le niveau
    get_tree().call_deferred("reload_current_scene")
