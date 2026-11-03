extends Node2D

func _ready() -> void:
	# 1. Connecter le signal du drapeau
	if has_node("FinishFlag"):
		$FinishFlag.player_finished.connect(_on_player_finished)
	else:
		push_error("Le nœud FinishFlag est introuvable !")

	# 2. Démarrer le chronomètre au début
	if has_node("Chronometer"):
		$Chronometer.start_timer()
	else:
		push_error("Le nœud Chronometer est introuvable !")

# 3. Fonction déclenchée quand le joueur touche le drapeau
func _on_player_finished() -> void:
	print("Drapeau franchi, on arrête le temps !")
	
	# On arrête le chrono et on récupère le score
	var final_time = $Chronometer.stop_timer()
	
	# On sauvegarde ce score globalement
	SaveManager.save_time(final_time)
	
	print("Temps final sauvegardé : ", SaveManager.format_time(final_time))
