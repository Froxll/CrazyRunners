extends CharacterBody2D

# =====================================
# REFERENCES
# =====================================

@onready var camera: Camera2D = $Camera2D
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var jump_sound: AudioStreamPlayer = $SFX/JumpSound
@onready var dash_sound: AudioStreamPlayer = $SFX/DashSound
@onready var transform_sound: AudioStreamPlayer = $SFX/TransformSound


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

@export var speed: float = 400.0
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

const YELLOW_TO_BEIGE: StringName = &"YellowToBeigeTransform"
const YELLOW_TO_GREEN: StringName = &"YellowToGreenTransform"
const BEIGE_TO_GREEN: StringName = &"BeigeToGreenTransform"
const GREEN_TO_YELLOW: StringName = &"GreenToYellowTransform"

var active_transform_animation: StringName = &""
var active_transition_result_form: int = Form.YELLOW

# Permet d'enchainer plusieurs transformations
var transition_queue: Array[Dictionary] = []


# =====================================
# PANNEAUX DE TRANSFORMATION
# =====================================

# Panneaux actuellement accessibles au joueur
var nearby_transform_signs: Array[Area2D] = []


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

	# Forme initiale
	current_form = Form.YELLOW
	target_form = Form.YELLOW

	is_transforming = false
	transition_queue.clear()

	gravity_inverted = false
	is_gravity_flipping = false

	is_gliding = false

	is_dashing = false
	can_dash = true

	nearby_transform_signs.clear()

	up_direction = Vector2.UP
	rotation = 0.0

	animated_sprite.rotation = 0.0
	animated_sprite.flip_h = false
	animated_sprite.play("Idle")

	# Signal de fin des animations
	if not animated_sprite.animation_finished.is_connected(_on_animation_finished):
		animated_sprite.animation_finished.connect(_on_animation_finished)

	# =================================
	# CAMERA
	# =================================

	camera_fixed_y = camera.global_position.y

	camera.top_level = true
	camera.ignore_rotation = true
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

	camera.global_position = Vector2(
		camera_x,
		camera_fixed_y
	)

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

	var direction := Input.get_axis(
		"move_left",
		"move_right"
	)

	var gravity_changed_this_frame := false

	# =================================
	# TRANSFORMATION VIA PANNEAU
	# =================================

	if Input.is_action_just_pressed("transform"):
		var sign := get_nearest_transform_sign()

		if sign != null and sign.has_method("get_target_form"):
			# Le panneau utilise :
			# 0 = Beige
			# 1 = Green
			# 2 = Yellow
			var sign_target := int(
				sign.call("get_target_form")
			)

			var requested_form := -1

			match sign_target:
				0:
					requested_form = Form.BEIGE
				1:
					requested_form = Form.GREEN
				2:
					requested_form = Form.YELLOW

			# La transformation doit etre autorisee
			if requested_form != -1 and start_form_transition(requested_form):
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
				velocity.y = minf(
					velocity.y,
					glide_max_fall_speed
				)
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
# ENREGISTREMENT DES PANNEAUX
# =====================================

func register_transform_sign(sign: Area2D) -> void:
	if not is_instance_valid(sign):
		return

	# Eviter les doublons
	if not nearby_transform_signs.has(sign):
		nearby_transform_signs.append(sign)


func unregister_transform_sign(sign: Area2D) -> void:
	nearby_transform_signs.erase(sign)


# =====================================
# RECHERCHE DU PANNEAU LE PLUS PROCHE
# =====================================

func get_nearest_transform_sign() -> Area2D:
	var nearest_sign: Area2D = null
	var nearest_distance: float = INF

	for sign in nearby_transform_signs:
		# Ignorer les panneaux supprimes
		if not is_instance_valid(sign):
			continue

		if not sign.is_inside_tree():
			continue

		# Calculer la distance au personnage
		var distance := global_position.distance_squared_to(
			sign.global_position
		)

		if distance < nearest_distance:
			nearest_distance = distance
			nearest_sign = sign

	return nearest_sign


# =====================================
# DEMANDE DE TRANSFORMATION
# =====================================

func start_form_transition(new_form: int) -> bool:
	# Ne pas interrompre une action speciale
	if is_transforming or is_dashing or is_gravity_flipping:
		return false

	# Pas de transformation vers la meme forme
	if new_form == current_form:
		return false

	# Transformation uniquement au sol
	if not is_on_floor():
		return false

	# Ne pas transformer au plafond
	if gravity_inverted:
		return false

	# Verifier la forme demandee
	if new_form < Form.YELLOW or new_form > Form.GREEN:
		return false

	target_form = new_form

	# Vider les anciennes transitions
	transition_queue.clear()

	# =================================
	# CHOISIR LA SEQUENCE
	# =================================

	match current_form:
		Form.YELLOW:
			if new_form == Form.BEIGE:
				add_transition_step(
					YELLOW_TO_BEIGE,
					Form.BEIGE
				)
			elif new_form == Form.GREEN:
				# Jaune -> Vert directement, sans passer par Beige
				add_transition_step(
					YELLOW_TO_GREEN,
					Form.GREEN
				)

		Form.BEIGE:
			if new_form == Form.GREEN:
				add_transition_step(
					BEIGE_TO_GREEN,
					Form.GREEN
				)
			elif new_form == Form.YELLOW:
				# Jouer jaune -> beige a l'envers
				add_transition_step(
					YELLOW_TO_BEIGE,
					Form.YELLOW,
					true
				)

		Form.GREEN:
			if new_form == Form.BEIGE:
				# Jouer beige -> vert a l'envers
				add_transition_step(
					BEIGE_TO_GREEN,
					Form.BEIGE,
					true
				)
			elif new_form == Form.YELLOW:
				add_transition_step(
					GREEN_TO_YELLOW,
					Form.YELLOW
				)

	if transition_queue.is_empty():
		return false

	# =================================
	# PREPARER LA TRANSFORMATION
	# =================================

	is_transforming = true

	is_dashing = false
	is_gliding = false

	velocity = Vector2.ZERO

	# Reinitialiser l'orientation physique
	gravity_inverted = false
	up_direction = Vector2.UP
	rotation = 0.0

	# Reinitialiser l'orientation visuelle
	animated_sprite.flip_h = false
	animated_sprite.rotation = 0.0

	# Verifier les animations avant de lancer une transition
	for step in transition_queue:
		var anim_name: StringName = step["animation"]
		if animated_sprite.sprite_frames == null or not animated_sprite.sprite_frames.has_animation(anim_name):
			push_warning("Animation de transformation manquante : " + String(anim_name))
			transition_queue.clear()
			is_transforming = false
			return false
	transform_sound.play()
	# Lancer la premiere animation
	play_next_transition_step()

	return true


# =====================================
# AJOUTER UNE ETAPE DE TRANSFORMATION
# =====================================

func add_transition_step(
	animation_name: StringName,
	result_form: int,
	play_reverse: bool = false
) -> void:
	transition_queue.append({
		"animation": animation_name,
		"result_form": result_form,
		"reverse": play_reverse
	})


# =====================================
# JOUER LA PROCHAINE ETAPE
# =====================================

func play_next_transition_step() -> void:
	# Toutes les animations sont terminees
	if transition_queue.is_empty():
		finish_form_transition()
		return

	# Recuperer la prochaine animation
	var step: Dictionary = transition_queue.pop_front()

	active_transform_animation = StringName(
		step["animation"]
	)

	active_transition_result_form = int(
		step["result_form"]
	)

	var play_reverse: bool = bool(
		step["reverse"]
	)

	animated_sprite.stop()

	# Jouer normalement ou a l'envers
	if play_reverse:
		animated_sprite.play_backwards(
			active_transform_animation
		)
	else:
		animated_sprite.play(
			active_transform_animation
		)


# =====================================
# TERMINER LA TRANSFORMATION
# =====================================

func finish_form_transition() -> void:
	current_form = target_form
	is_transforming = false

	active_transform_animation = &""

	transition_queue.clear()

	# Reinitialiser la gravite
	gravity_inverted = false
	up_direction = Vector2.UP
	rotation = 0.0

	# Reinitialiser les mouvements
	velocity = Vector2.ZERO

	is_gliding = false
	is_dashing = false

	# Dash disponible seulement en jaune
	can_dash = current_form == Form.YELLOW

	# Reinitialiser le sprite
	animated_sprite.rotation = 0.0
	animated_sprite.flip_h = false

	# Revenir a l'animation normale
	var direction := Input.get_axis(
		"move_left",
		"move_right"
	)

	update_animation(direction)


# =====================================
# FIN DES ANIMATIONS
# =====================================

func _on_animation_finished() -> void:
	# =================================
	# FIN D'UNE ETAPE DE TRANSFORMATION
	# =================================

	if is_transforming:
		if animated_sprite.animation == active_transform_animation:
			# Enregistrer la forme obtenue
			current_form = active_transition_result_form

			# Continuer ou terminer la transformation
			play_next_transition_step()

			return

	# =================================
	# FIN DE L'ANIMATION DE GRAVITE
	# =================================

	if is_gravity_flipping:
		if animated_sprite.animation == GRAVITY_ANIMATION:
			is_gravity_flipping = false

			# La rotation est deja appliquee au Player entier.
			# Ne pas faire pivoter le sprite une seconde fois.
			animated_sprite.rotation = 0.0

			var direction := Input.get_axis(
				"move_left",
				"move_right"
			)

			update_animation(direction)


# =====================================
# ORIENTATION COMMUNE SPRITE + HITBOX
# =====================================

func apply_gravity_orientation() -> void:
	# Conserver le centre de la collision au meme endroit
	# lorsque tout le Player pivote de 180 degres.
	var old_collision_center := collision_shape.global_position

	# La rotation du CharacterBody2D entraine ses enfants,
	# donc le sprite ET la CollisionShape2D.
	rotation = PI if gravity_inverted else 0.0

	# Compense le decalage eventuel de la hitbox dans Player.
	global_position += old_collision_center - collision_shape.global_position

	# Eviter une double rotation visuelle.
	animated_sprite.rotation = 0.0

	# Evite l'interpolation visuelle de la bascule instantanee.
	reset_physics_interpolation()


# =====================================
# GESTION DE LA GRAVITE - BEIGE
# =====================================

func gravity_sign() -> float:
	if gravity_inverted:
		return -1.0
	return 1.0


func toggle_gravity() -> void:
	# Pouvoir reserve au personnage beige
	if current_form != Form.BEIGE:
		return

	is_gravity_flipping = true
	gravity_inverted = not gravity_inverted

	if gravity_inverted:
		up_direction = Vector2.DOWN
	else:
		up_direction = Vector2.UP

	velocity.y = 0.0

	# Appliquer la rotation a la hitbox et au sprite ensemble.
	apply_gravity_orientation()
	animated_sprite.flip_h = false

	animated_sprite.stop()

	if gravity_inverted:
		animated_sprite.play(GRAVITY_ANIMATION)
	else:
		animated_sprite.play_backwards(
			GRAVITY_ANIMATION
		)


# =====================================
# CHOIX DU SKIN
# =====================================

func play_skin_animation(base_name: String) -> void:
	match current_form:
		Form.YELLOW:
			animated_sprite.play(
				StringName(base_name)
			)

		Form.BEIGE:
			animated_sprite.play(
				StringName("Beige" + base_name)
			)

		Form.GREEN:
			animated_sprite.play(
				StringName("Green" + base_name)
			)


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
	# DASH - JAUNE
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
	# PLANAGE - VERT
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

	# 30 % derriere, 70 % devant
	var offset_x := visible_width * (0.5 - player_screen_ratio)
	var target_x := global_position.x + offset_x
	var weight := 1.0 - exp(-camera_follow_speed * delta)

	camera_x = lerpf(
		camera_x,
		target_x,
		weight
	)

	camera.global_position = Vector2(
		camera_x,
		camera_fixed_y
	)

	# Garder la camera principale
	if not camera.is_current():
		camera.make_current()
