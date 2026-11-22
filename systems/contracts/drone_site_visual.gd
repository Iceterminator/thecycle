extends RefCounted
## Visuel du contrat « Sauvetage de drones » : porteur au centre et drones (ContractPart) autour.

const CARRIER_MODEL: PackedScene = preload("res://assets/models/props/porteur_drones.glb")
const DRONE_MODEL: PackedScene = preload("res://assets/models/props/drone.glb")
const DRONE_BROKEN_MODEL: PackedScene = preload("res://assets/models/props/drone_casse.glb")
const CARRIER_SCALE := 4.5  ## modèle d'environ 1 m de long -> 4,5 m
const DRONE_SCALE := 1.0    ## modèle d'environ 1 m de large
## Berceaux sur le dessus du porteur (repère du modèle d'1 m) ; au-delà, le drone disparaît.
const CRADLES: Array[Vector3] = [Vector3(0, 0.52, -0.3), Vector3(0, 0.52, -0.02), Vector3(0, 0.52, 0.26)]
const ANGLE_JITTER := 0.35   ## rad (± 20°) autour des angles réguliers du triangle
const FLIGHT_TIME := 1.2  ## durée du vol d'un drone relancé vers le porteur (s, purement visuel)


## Construit le porteur et les drones sous `site` ; remplit site.drone_hp (drones, puis porteur en
## dernier) et retourne les parts (le porteur est le dernier).
static func build(site: DroneSite) -> Array[ContractPart]:
	var data := site.data
	var parts: Array[ContractPart] = []
	site.drone_hp = fresh_hp(data)
	# Même tirage sur tous les peers (graine = nom du site, identique partout).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(site.name))
	var base := rng.randf() * TAU
	for i in data.count:
		parts.append(_drone(site, i, rng, base))
	parts.append(_carrier(site))
	return parts


static func _carrier(site: DroneSite) -> ContractPart:
	var part := _part(site, site.data.count, 2.4)
	part.name = "Porteur"
	part.shootable = true
	var s := CARRIER_SCALE
	part.add_child(_box_shape(Vector3(0.94, 0.74, 1.0) * s, 0.37 * s))
	var model: Node3D = CARRIER_MODEL.instantiate()
	model.scale = Vector3.ONE * s
	part.add_child(model)
	site.add_child(part)
	return part


## Drones répartis en triangle (angles réguliers ± ANGLE_JITTER) entre drone_distance_min et _max,
## posés sur le relief par update_flights (le relief du client peut ne pas être prêt à la création).
static func _drone(site: DroneSite, i: int, rng: RandomNumberGenerator, base: float) -> ContractPart:
	var part := _part(site, i, 0.9)
	part.name = "Drone%d" % i
	var a := base + TAU * i / site.data.count + rng.randf_range(-ANGLE_JITTER, ANGLE_JITTER)
	var pos := Vector3(cos(a), 0, sin(a)) * rng.randf_range(site.data.drone_distance_min, site.data.drone_distance_max)
	part.position = pos
	part.rotation.y = rng.randf() * TAU
	part.set_meta("home", part.position)
	part.set_meta("home_rot", part.rotation.y)
	part.add_child(_box_shape(Vector3(1.0, 0.5, 0.75) * DRONE_SCALE, 0.25 * DRONE_SCALE))
	for broken in [true, false]:
		var model: Node3D = (DRONE_BROKEN_MODEL if broken else DRONE_MODEL).instantiate()
		model.name = "Casse" if broken else "Repare"
		model.scale = Vector3.ONE * DRONE_SCALE
		model.visible = broken
		part.add_child(model)
	site.add_child(part)
	return part


## En panne au sol (modèle cassé) ou relancé (modèle réparé, sans collision : posé sur le
## porteur, il n'arrête pas les tirs visant celui-ci).
static func _set_repaired(part: ContractPart, repaired: bool) -> void:
	part.get_node("Casse").visible = not repaired
	part.get_node("Repare").visible = repaired
	for shape in part.find_children("*", "CollisionShape3D", false, false):
		(shape as CollisionShape3D).set_deferred("disabled", repaired)


static func _part(site: DroneSite, i: int, hit_radius: float) -> ContractPart:
	var part: ContractPart = DroneSite.PART_SCRIPT.new()
	part.site = site
	part.index = i
	part.hit_radius = hit_radius
	return part


static func _box_shape(size: Vector3, height: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = height
	return shape


## Tous les peers, chaque frame : un drone relancé (réparé) s'envole se poser dans un berceau du
## porteur ; un drone détruit disparaît ; tout revient (en panne) quand le site se réinitialise.
static func update_flights(site: DroneSite, parts: Array[ContractPart]) -> void:
	for i in site.data.count:
		var part := parts[i]
		var bit := 1 << i
		var sent: bool = site.sent_mask & bit != 0
		var flown: bool = site.flown_mask & bit != 0
		if sent and not flown:
			site.flown_mask |= bit
			_set_repaired(part, true)
			var tween := part.create_tween().set_parallel()
			if i < CRADLES.size():
				tween.tween_property(part, "position", CRADLES[i] * CARRIER_SCALE, FLIGHT_TIME)
				tween.tween_property(part, "rotation:y", 0.0, FLIGHT_TIME)
			else:
				tween.tween_property(part, "position", Vector3(0, 3.0 * CARRIER_SCALE, 0), FLIGHT_TIME)
				tween.chain().tween_callback(part.hide)
		elif not sent and flown:
			site.flown_mask &= ~bit
			_set_repaired(part, false)
			part.position = part.get_meta("home")
			part.rotation.y = part.get_meta("home_rot")
		if not sent:
			part.position.y = _ground_y(site, part.position)
			part.visible = site.drone_hp[i] > 0.0


## PV de départ : drones, puis porteur en dernier.
static func fresh_hp(data: ContractData) -> PackedFloat32Array:
	var hp := PackedFloat32Array()
	hp.resize(data.count + 1)
	hp.fill(data.target_health)
	hp[data.count] = data.carrier_health
	return hp


## Texte flottant (et de l'écran Tab) selon l'état du site.
static func label_text(site: DroneSite) -> String:
	var data := site.data
	match site.state:
		DroneSite.State.WAITING:
			return "%s\n%d drones en panne autour du porteur\nMaintenir E sur un drone : les réactiver" % [data.display_name, data.count]
		DroneSite.State.ACTIVE:
			var hp_text := ""
			for i in data.count:
				hp_text += ("%d%% " % roundi(100.0 * site.drone_hp[i] / data.target_health)) if site.sent_mask & (1 << i) == 0 else "relancé "
			return "%s\nDrones : %s\nRelancez-les (E)" % [data.display_name, hp_text]
		DroneSite.State.LAUNCH:
			return "%s — décollage dans %d s\nPorteur : %d%%" % [data.display_name, ceili(site.time_left), roundi(100.0 * site.drone_hp[data.count] / data.carrier_health)]
	return "%s\nTerminé — de nouveau disponible bientôt" % data.display_name


## Hauteur locale du relief sous un drone (0 dans la salle de test : plateforme plate hors carte).
## Même calcul sur tous les peers une fois leur relief prêt.
static func _ground_y(site: DroneSite, local: Vector3) -> float:
	var g := site.global_position + Vector3(local.x, 0.0, local.z)
	var world := site.get_parent().get_parent() as World
	if world and world.match_manager and world.match_manager.phase == MatchManager.Phase.SALLE_TEST:
		return 0.0
	return MapTerrain.height_at(g.x, g.z) - site.global_position.y
