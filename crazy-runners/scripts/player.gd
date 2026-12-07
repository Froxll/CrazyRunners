
extends CharacterBody2D

# =====================================
# REFERENCES
# =====================================

@onready var camera: Camera2D = $Camera2D
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

# =====================================
# CAMERA
# =====================================

@export_range(0.0, 1.0, 0.01) var player_screen_ratio := 0.30
@export_range(1.0, 20.0, 0.5) var camera_follow_speed := 8.0

var camera_fixed_y: float
var camera_x: float

# =====================================
# MOUVEMENT NORMAL
# =====================================

@export var speed: float = 300.0
@export var jump_velocity: float = -420.0
@export var gravity: float = 980.0

var facing_right: bool = true

# =====================================
# DASH
# =====================================

@export_group("Dash")
@export var dash_speed: float = 950.0
@export_range(0.05, 0.5, 0.01) var dash_duration: float = 0.16

var is_dashing: bool = false
var can_dash: bool = true
var dash_direction: Vector2 = Vector2.RIGHT
var dash_time_remaining: float = 0.0

# =====================================
# TRANSFORMATION
# =====================================

var is_transformed: bool = false
var is_transforming: bool = false

const TRANSFORM_ANIMATION: StringName = &"YellowToBeigeTransform"

# =====================================
# INVERSION DE GRAVITE
# =====================================

var gravity_inverted: bool = false
var is_gravity_flipping: bool = false

const GRAVITY_ANIMATION: StringName = &"GravityFlip"


func _ready() -> void:
    # Interpolation physique du joueur
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON

    # Etat initial
    is_transformed = false
    is_transforming = false
    gravity_inverted = false
    is_gravity_flipping = false

    up_direction = Vector2.UP
    animated_sprite.rotation = 0.0
    animated_sprite.play("Idle")

    # Signal de fin des animations speciales
    if not animated_sprite.animation_finished.is_connected(_on_animation_finished):
        animated_sprite.animation_finished.connect(_on_animation_finished)

    # =================================
    # CAMERA
    # =================================

    camera_fixed_y = camera.global_position.y

    camera.top_level = true
    camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS

    camera.position_smoothing_enabled = false
    camera.rotation_smoothing_enabled = false
    camera.drag_horizontal_enabled = false
    camera.drag_vertical_enabled = false

    camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
    camera.offset = Vector2.ZERO

    var visible_width := get_viewport_rect().size.x / camera.zoom.x
    var offset_x := visible_width * (0.5 - player_screen_ratio)

    camera_x = global_position.x + offset_x
    camera.global_position = Vector2(camera_x, camera_fixed_y)

    camera.reset_physics_interpolation()

    camera.enabled = true
    camera.make_current()


# =====================================
# PHYSIQUE DU JOUEUR
# =====================================

func _physics_process(delta: float) -> void:

    # Immobiliser pendant la transformation jaune vers beige
    if is_transforming:
        velocity = Vector2.ZERO
        update_camera(delta)
        return

    var direction := Input.get_axis("move_left", "move_right")
    var gravity_changed_this_frame := false

    # =================================
    # TRANSFORMATION
    # =================================

    if Input.is_action_just_pressed("transform"):
        if not is_transformed and not is_dashing and is_on_floor():
            start_transformation()
            update_camera(delta)
            return

    # =================================
    # INVERSION DE GRAVITE
    # =================================

    if Input.is_action_just_pressed("invert_gravity"):
        if is_transformed and not is_gravity_flipping and not is_dashing:
            toggle_gravity()
            gravity_changed_this_frame = true

    # =================================
    # RECHARGEMENT DU DASH
    # =================================

    # Fonctionne au sol normal ou au plafond inverse
    if is_on_floor() and not is_dashing and not gravity_changed_this_frame:
        can_dash = true

    # =================================
    # DIRECTION DU REGARD
    # =================================

    if not is_dashing:
        if direction > 0.0:
            facing_right = true
        elif direction < 0.0:
            facing_right = false

    # =================================
    # DECLENCHEMENT DU DASH
    # =================================

    if Input.is_action_just_pressed("dash"):
        if can_dash and not is_dashing and not is_gravity_flipping:
            start_dash(direction)

    # =================================
    # DEPLACEMENT PENDANT DASH
    # =================================

    if is_dashing:
        # Mouvement force sans gravite
        velocity = dash_direction * dash_speed
        dash_time_remaining -= delta

        move_and_slide()

        # Arret si le dash est termine ou percute un obstacle
        if dash_time_remaining <= 0.0 or dash_hit_obstacle():
            stop_dash()

    # =================================
    # DEPLACEMENT NORMAL
    # =================================

    else:
        # Gravite normale ou inversee
        if not is_on_floor() or gravity_changed_this_frame:
            velocity.y += gravity * gravity_sign() * delta

        # Deplacement horizontal
        velocity.x = direction * speed

        # Saut depuis le sol ou le plafond
        if not gravity_changed_this_frame:
            if Input.is_action_just_pressed("jump") and is_on_floor():
                velocity.y = jump_velocity * gravity_sign()

                if $JumpSound.stream != null:
                    $JumpSound.play()

        move_and_slide()

    # =================================
    # MISE A JOUR
    # =================================

    update_animation(direction)
    update_camera(delta)


# =====================================
# TRANSFORMATION JAUNE VERS BEIGE
# =====================================

func start_transformation() -> void:
    if is_transformed or is_transforming or is_dashing:
        return

    is_transforming = true
    velocity = Vector2.ZERO

    animated_sprite.flip_h = false
    animated_sprite.rotation = 0.0

    animated_sprite.stop()
    animated_sprite.play(TRANSFORM_ANIMATION)


# =====================================
# GESTION DE LA GRAVITE
# =====================================

func gravity_sign() -> float:
    if gravity_inverted:
        return -1.0
    return 1.0


func toggle_gravity() -> void:
    is_gravity_flipping = true

    # Inverser le sens
    gravity_inverted = not gravity_inverted

    # Permettre de marcher au plafond
    if gravity_inverted:
        up_direction = Vector2.DOWN
    else:
        up_direction = Vector2.UP

    # Annuler l'ancienne vitesse verticale
    velocity.y = 0.0

    # Animation de changement de gravite
    animated_sprite.rotation = 0.0
    animated_sprite.flip_h = false
    animated_sprite.stop()

    if gravity_inverted:
        animated_sprite.play(GRAVITY_ANIMATION)
    else:
        # Retour a la normale : animation inversee
        animated_sprite.play_backwards(GRAVITY_ANIMATION)


# =====================================
# FIN DES ANIMATIONS SPECIALES
# =====================================

func _on_animation_finished() -> void:

    # Fin de transformation jaune vers beige
    if is_transforming and animated_sprite.animation == TRANSFORM_ANIMATION:
        is_transforming = false
        is_transformed = true

        animated_sprite.play("BeigeIdle")
        return

    # Fin de l'animation d'inversion de gravite
    if is_gravity_flipping and animated_sprite.animation == GRAVITY_ANIMATION:
        is_gravity_flipping = false

        # Seul le sprite tourne, pas le corps physique
        if gravity_inverted:
            animated_sprite.rotation = PI
        else:
            animated_sprite.rotation = 0.0

        var direction := Input.get_axis("move_left", "move_right")
        update_animation(direction)


# =====================================
# CHOIX DU SKIN
# =====================================

func play_skin_animation(base_name: String) -> void:
    if is_transformed:
        animated_sprite.play(StringName("Beige" + base_name))
    else:
        animated_sprite.play(StringName(base_name))


# =====================================
# DASH
# =====================================

func start_dash(horizontal_input: float) -> void:
    is_dashing = true
    can_dash = false

    dash_time_remaining = dash_duration

    # Dash vers le haut de l'ecran
    if Input.is_action_pressed("move_up"):
        dash_direction = Vector2.UP

    # Dash a droite
    elif horizontal_input > 0.0:
        dash_direction = Vector2.RIGHT

    # Dash a gauche
    elif horizontal_input < 0.0:
        dash_direction = Vector2.LEFT

    # Dash selon le regard
    else:
        if facing_right:
            dash_direction = Vector2.RIGHT
        else:
            dash_direction = Vector2.LEFT

    velocity = dash_direction * dash_speed


func dash_hit_obstacle() -> bool:
    for i in range(get_slide_collision_count()):
        var collision := get_slide_collision(i)

        if collision.get_normal().dot(dash_direction) < -0.7:
            return true

    return false


func stop_dash() -> void:
    is_dashing = false
    velocity = Vector2.ZERO


# =====================================
# ANIMATIONS DU JOUEUR
# =====================================

func update_animation(direction: float) -> void:

    # Ne pas interrompre les animations speciales
    if is_transforming or is_gravity_flipping:
        return

    # =================================
    # DASH
    # =================================

    if is_dashing:
        animated_sprite.flip_h = false

        if dash_direction == Vector2.UP:
            play_skin_animation("DashUp")

        elif dash_direction == Vector2.RIGHT:
            if gravity_inverted:
                play_skin_animation("DashLeft")
            else:
                play_skin_animation("DashRight")

        elif dash_direction == Vector2.LEFT:
            if gravity_inverted:
                play_skin_animation("DashRight")
            else:
                play_skin_animation("DashLeft")

        return

    # =================================
    # ANIMATIONS NORMALES
    # =================================

    # Adapter l'orientation lorsque le personnage
    # marche la tete en bas
    animated_sprite.flip_h = (not facing_right) != gravity_inverted

    if not is_on_floor():
        play_skin_animation("Jump")

    elif direction != 0.0:
        play_skin_animation("Walk")

    else:
        play_skin_animation("Idle")


# =====================================
# CAMERA
# =====================================

func update_camera(delta: float) -> void:
    var visible_width := get_viewport_rect().size.x / camera.zoom.x

    # 30 % derriere, 70 % devant
    var offset_x := visible_width * (0.5 - player_screen_ratio)

    var target_x := global_position.x + offset_x

    var weight := 1.0 - exp(-camera_follow_speed * delta)

    camera_x = lerpf(camera_x, target_x, weight)

    camera.global_position = Vector2(
        camera_x,
        camera_fixed_y
    )

    if not camera.is_current():
        camera.make_current()
