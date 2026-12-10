extends CharacterBody2D

# =====================================
# REFERENCES
# =====================================

@onready var camera: Camera2D = $Camera2D
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var jump_sound: AudioStreamPlayer = $SFX/JumpSound
@onready var dash_sound: AudioStreamPlayer = $SFX/DashSound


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
# DASH - JAUNE UNIQUEMENT
# =====================================

@export_group("Dash")

@export var dash_speed: float = 950.0
@export_range(0.05, 0.5, 0.01) var dash_duration: float = 0.16

var is_dashing: bool = false
var can_dash: bool = true
var dash_direction: Vector2 = Vector2.RIGHT
var dash_time_remaining: float = 0.0


# =====================================
# TRANSFORMATIONS
# =====================================

enum Form {
	YELLOW,
	BEIGE,
	GREEN
}

var current_form: int = Form.YELLOW
var target_form: int = Form.YELLOW

var is_transforming: bool = false

var active_transform_animation: StringName = &""

const YELLOW_TO_BEIGE: StringName = &"YellowToBeigeTransform"
const BEIGE_TO_GREEN: StringName = &"BeigeToGreenTransform"
const GREEN_TO_YELLOW: StringName = &"GreenToYellowTransform"


# =====================================
# INVERSION DE GRAVITE - BEIGE
# =====================================

var gravity_inverted: bool = false
var is_gravity_flipping: bool = false

const GRAVITY_ANIMATION: StringName = &"GravityFlip"


# =====================================
# PLANAGE - VERT
# =====================================

@export_group("Planage")

@export var glide_gravity: float = 180.0
@export var glide_max_fall_speed: float = 120.0

var is_gliding: bool = false


# =====================================
# INITIALISATION
# =====================================

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON

	current_form = Form.YELLOW
	target_form = Form.YELLOW

	is_transforming = false

	gravity_inverted = false
	is_gravity_flipping = false

	is_gliding = false

	is_dashing = false
	can_dash = true

	up_direction = Vector2.UP

	animated_sprite.rotation = 0.0
	animated_sprite.play("Idle")

	# Signal de fin des animations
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
	# Immobiliser pendant une transformation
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
		if not is_dashing and not is_gravity_flipping:
			if is_on_floor():
				var next_form := (current_form + 1) % 3
				start_form_transition(next_form)
				update_camera(delta)
				return

	# =================================
	# INVERSION DE GRAVITE - BEIGE
	# =================================

	if current_form == Form.BEIGE:
		if Input.is_action_just_pressed("invert_gravity"):
			if not is_gravity_flipping and not is_dashing:
				toggle_gravity()
				gravity_changed_this_frame = true

	# =================================
	# PLANAGE - VERT
	# =================================

	is_gliding = false

	if current_form == Form.GREEN:
		if Input.is_action_pressed("invert_gravity"):
			if not is_on_floor() and not is_dashing:
				# Planage uniquement pendant la chute
				if velocity.y >= 0.0:
					is_gliding = true

	# =================================
	# RECHARGEMENT DU DASH - JAUNE
	# =================================

	if current_form == Form.YELLOW:
		if is_on_floor() and not is_dashing:
			can_dash = true
	else:
		can_dash = false

	# =================================
	# DIRECTION DU REGARD
	# =================================

	if not is_dashing:
		if direction > 0.0:
			facing_right = true
		elif direction < 0.0:
			facing_right = false

	# =================================
	# DECLENCHEMENT DU DASH - JAUNE
	# =================================

	if current_form == Form.YELLOW:
		if Input.is_action_just_pressed("dash"):
			if can_dash and not is_dashing and not is_gravity_flipping:
				start_dash(direction)

	# =================================
	# DEPLACEMENT PENDANT DASH
	# =================================

	if is_dashing:
		velocity = dash_direction * dash_speed
		dash_time_remaining -= delta
		move_and_slide()

		if dash_time_remaining <= 0.0 or dash_hit_obstacle():
			stop_dash()

	# =================================
	# DEPLACEMENT NORMAL
	# =================================

	else:
		# ---------------------------------
		# GRAVITE ET PLANAGE
		# ---------------------------------

		if not is_on_floor() or gravity_changed_this_frame:
			if is_gliding:
				# Gravite reduite pendant le planage
				velocity.y += glide_gravity * delta
				# Limiter la vitesse de chute
				velocity.y = minf(velocity.y, glide_max_fall_speed)
			else:
				# Gravite normale ou inversee
				velocity.y += gravity * gravity_sign() * delta

		# ---------------------------------
		# DEPLACEMENT HORIZONTAL
		# ---------------------------------

		velocity.x = direction * speed

		# ---------------------------------
		# SAUT
		# ---------------------------------

		if not gravity_changed_this_frame:
			if Input.is_action_just_pressed("jump") and is_on_floor():
				velocity.y = jump_velocity * gravity_sign()
				if jump_sound != null and jump_sound.stream != null:
					jump_sound.play()

		move_and_slide()

	# =================================
	# MISE A JOUR
	# =================================

	update_animation(direction)
	update_camera(delta)


# =====================================
# GESTION DES TRANSFORMATIONS
# =====================================

func start_form_transition(new_form: int) -> void:
	if is_transforming or is_dashing or is_gravity_flipping:
		return

	if new_form == current_form:
		return

	target_form = new_form

	# Choisir l'animation de transformation
	match current_form:
		Form.YELLOW:
			active_transform_animation = YELLOW_TO_BEIGE
		Form.BEIGE:
			active_transform_animation = BEIGE_TO_GREEN
		Form.GREEN:
			active_transform_animation = GREEN_TO_YELLOW

	is_transforming = true

	# Annuler les pouvoirs en cours
	is_dashing = false
	can_dash = target_form == Form.YELLOW
	is_gliding = false

	velocity = Vector2.ZERO

	# Reinitialiser l'orientation visuelle
	animated_sprite.flip_h = false
	animated_sprite.rotation = 0.0

	animated_sprite.stop()
	animated_sprite.play(active_transform_animation)


# =====================================
# FIN DES ANIMATIONS
# =====================================

func _on_animation_finished() -> void:
	# =================================
	# FIN DE TRANSFORMATION
	# =================================

	if is_transforming:
		if animated_sprite.animation == active_transform_animation:
			current_form = target_form
			is_transforming = false

			# Reinitialiser la gravite
			gravity_inverted = false
			up_direction = Vector2.UP

			velocity = Vector2.ZERO

			animated_sprite.rotation = 0.0
			animated_sprite.flip_h = false

			is_gliding = false

			var direction := Input.get_axis("move_left", "move_right")
			update_animation(direction)
			return

	# =================================
	# FIN DE L'ANIMATION DE GRAVITE
	# =================================

	if is_gravity_flipping:
		if animated_sprite.animation == GRAVITY_ANIMATION:
			is_gravity_flipping = false

			if gravity_inverted:
				animated_sprite.rotation = PI
			else:
				animated_sprite.rotation = 0.0

			var direction := Input.get_axis("move_left", "move_right")
			update_animation(direction)


# =====================================
# GESTION DE LA GRAVITE
# =====================================

func gravity_sign() -> float:
	if gravity_inverted:
		return -1.0
	return 1.0


func toggle_gravity() -> void:
	is_gravity_flipping = true
	gravity_inverted = not gravity_inverted

	if gravity_inverted:
		up_direction = Vector2.DOWN
	else:
		up_direction = Vector2.UP

	velocity.y = 0.0

	animated_sprite.rotation = 0.0
	animated_sprite.flip_h = false

	animated_sprite.stop()

	if gravity_inverted:
		animated_sprite.play(GRAVITY_ANIMATION)
	else:
		animated_sprite.play_backwards(GRAVITY_ANIMATION)


# =====================================
# CHOIX DU SKIN
# =====================================

func play_skin_animation(base_name: String) -> void:
	match current_form:
		Form.YELLOW:
			animated_sprite.play(StringName(base_name))
		Form.BEIGE:
			animated_sprite.play(StringName("Beige" + base_name))
		Form.GREEN:
			animated_sprite.play(StringName("Green" + base_name))


# =====================================
# DASH - JAUNE UNIQUEMENT
# =====================================

func start_dash(horizontal_input: float) -> void:
	if current_form != Form.YELLOW:
		return

	is_dashing = true
	can_dash = false
	is_gliding = false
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
	if dash_sound != null and dash_sound.stream != null:
		dash_sound.play()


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
			play_skin_animation("DashRight")
		elif dash_direction == Vector2.LEFT:
			play_skin_animation("DashLeft")

		return

	# =================================
	# ORIENTATION DU SPRITE
	# =================================

	animated_sprite.flip_h = (not facing_right) != gravity_inverted

	# =================================
	# PLANAGE
	# =================================

	if is_gliding and current_form == Form.GREEN:
		play_skin_animation("Glide")
		return

	# =================================
	# ANIMATIONS NORMALES
	# =================================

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