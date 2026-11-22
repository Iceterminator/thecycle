extends RefCounted
## Visuel du cristal et de sa foreuse, construit en code (sur tous les peers), et
## texte flottant selon l'état. Les nœuds sont ajoutés comme enfants du Crystal.

const FOREUSE_MODEL: PackedScene = preload("res://assets/models/props/foreuse.glb")
const MECHE_MODEL: PackedScene = preload("res://assets/models/props/foreuse_meche.glb")
const DROP_HEIGHT := 18.0   ## hauteur de départ de la descente (m)
const DROP_TIME := 1.4      ## durée de la chute avec rebond (s)
const BIT_RAISE := 0.8      ## mèche relevée pendant la chute (m)
const BIT_TIME := 0.6       ## durée de l'abaissement de la mèche (s)
# Géométrie du GLB de la foreuse (1 m de haut ; bas du cylindre à 0,33, ouverture de rayon 0,05).
const BIT_SCALE := 0.3      ## longueur de la mèche, en hauteurs de foreuse (rayon 0,045 : passe dans l'ouverture)
const BIT_REST_Y := 0.12    ## bas de la mèche au repos : sort du cylindre et entre dans le cristal
const BIT_AXIS := Vector2(-0.011, -0.008)   ## axe du cylindre (x, z), légèrement décentré dans le GLB

var crystal_mat: StandardMaterial3D
var _dim_mat: StandardMaterial3D   ## voile sombre posé sur un modèle texturé épuisé
var _meshes: Array[MeshInstance3D] = []
var drill: Node3D
var bit: Node3D
var label: Label3D
var _c: Crystal
var _tween: Tween
var _bit_rest_y := 0.0
var _prev_state: int = -1


func _init(crystal: Crystal) -> void:
	_c = crystal


func build() -> void:
	var data := _c.data
	# Prismes lumineux, couleur selon le niveau (assombris une fois épuisé).
	crystal_mat = StandardMaterial3D.new()
	crystal_mat.albedo_color = data.color
	crystal_mat.emission_enabled = true
	crystal_mat.emission = data.color
	crystal_mat.emission_energy_multiplier = 1.5
	crystal_mat.roughness = 0.2
	# Modèle : texture peinte gardée ; ancien format = maillage « Cristal » teinté.
	if data.model:
		var model := data.model.instantiate() as Node3D
		model.scale = Vector3.ONE * data.model_scale
		_c.add_child(model)
		var prisms := model.find_child("Cristal", true, false) as MeshInstance3D
		if prisms:
			prisms.material_override = crystal_mat
		else:
			for m in model.find_children("*", "MeshInstance3D", true, false):
				_meshes.append(m as MeshInstance3D)
			_dim_mat = StandardMaterial3D.new()
			_dim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_dim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_dim_mat.albedo_color = Color(0, 0, 0, 0.65)

	var light := OmniLight3D.new()
	light.light_color = data.color
	light.omni_range = 5.0
	light.light_energy = 1.2
	light.position.y = 1.5
	_c.add_child(light)
	_build_drill()

	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.outline_size = 14
	label.pixel_size = 0.007
	label.position.y = maxf(4.4, data.drill_scale + 0.6)   # au-dessus de la foreuse
	_c.add_child(label)


## Foreuse : trépied posé par-dessus le cristal (cachée en IDLE), mèche à part qui tourne.
func _build_drill() -> void:
	drill = FOREUSE_MODEL.instantiate()
	drill.scale = Vector3.ONE * _c.data.drill_scale
	_c.add_child(drill)
	bit = MECHE_MODEL.instantiate()
	bit.scale = Vector3.ONE * BIT_SCALE
	bit.position = Vector3(BIT_AXIS.x, BIT_REST_Y, BIT_AXIS.y)
	drill.add_child(bit)
	_bit_rest_y = bit.position.y


## Descente : la foreuse tombe du ciel, rebondit au sol, puis la mèche s'abaisse.
func _play_drop() -> void:
	if _tween:
		_tween.kill()
	drill.position.y = DROP_HEIGHT
	bit.position.y = _bit_rest_y + BIT_RAISE / drill.scale.y   # mèche dans le repère de la foreuse
	_tween = _c.create_tween()
	_tween.tween_property(drill, "position:y", 0.0, DROP_TIME).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(bit, "position:y", _bit_rest_y, BIT_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func update_look() -> void:
	if drill == null:
		return
	var state := _c.state
	var shown := state == Crystal.State.DEFENSE or state == Crystal.State.EXTRACT
	drill.visible = shown
	# Animation seulement au lancement vu en direct (pas pour un joueur qui arrive en cours).
	if state == Crystal.State.DEFENSE and _prev_state == Crystal.State.IDLE:
		_play_drop()
	elif not shown and _tween:
		_tween.kill()
		drill.position.y = 0.0
		bit.position.y = _bit_rest_y
	_prev_state = state
	var dim := state == Crystal.State.DONE
	crystal_mat.emission_enabled = not dim
	crystal_mat.albedo_color = _c.data.color.darkened(0.7) if dim else _c.data.color
	for m in _meshes:
		m.material_overlay = _dim_mat if dim else null
	update_label()


func update_label() -> void:
	if label == null:
		return
	var data := _c.data
	var title := "%s %s" % [data.display_name, data.difficulty_name]
	match _c.state:
		Crystal.State.IDLE:
			label.text = "%s\n+%d pts de Forage" % [title, data.objective_points]
			label.modulate = data.color.lightened(0.35)   # lisible même pour le violet foncé
		Crystal.State.DEFENSE:
			var wave_text := ""
			if _c.next_wave_in > 0.0:
				wave_text = "Vague %d/%d dans %d s" % [_c.wave_index + 1, data.waves.size(), ceili(_c.next_wave_in)]
			else:
				wave_text = "Vague %d/%d — %d monstres" % [_c.wave_index, data.waves.size(), _c.monsters_left]
			label.text = "Foreuse %d / %d\n%s" % [ceili(_c.drill_health), int(data.drill_health), wave_text]
			label.modulate = Color(1, 0.9, 0.5).lerp(Color(1, 0.3, 0.25), 1.0 - _c.drill_health / data.drill_health)
		Crystal.State.EXTRACT:
			label.text = "%s\nExtraction prête !" % title
			label.modulate = Color(0.5, 1, 0.5)
		Crystal.State.DONE:
			label.text = "%s\nÉpuisé" % title
			label.modulate = Color(1, 1, 1, 0.5)
		Crystal.State.FAILED:
			label.text = "%s\nForeuse détruite !" % title
			label.modulate = Color(1, 0.3, 0.25)
