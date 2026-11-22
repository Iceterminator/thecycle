class_name Facility
extends ContractSite
## Contrat « Station à réactiver ». Autour de l'ordinateur central, data.count nœuds
## recouverts de biomasse. Maintenir E (hold_time) sur un nœud le nettoie et l'active (+data.node_points
## point d'objectif),
## mais fait apparaître une vague (waves[0]) qui attaque celui qui l'a activé :
## mieux vaut les activer un par un. Une fois tous actifs, maintenir E sur l'ordinateur
## central -> data.points point d'objectif (paliers de data.track). Le site redevient utilisable après Config.match_rules.contract_reset_delay.
## Champs utilisés : count, radius, hold_time, points, node_points, waves, monster_*_mult, color.

const PART_SCRIPT := preload("res://systems/contracts/contract_part.gd")
const FacilityVisual := preload("res://systems/contracts/facility_visual.gd")

var active_mask: int = 0   ## synchronisé : bit i = nœud i actif
var done: bool = false     ## synchronisé

var _parts: Array[ContractPart] = []
var _blobs: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _computer_lamp: Node3D


func _sync_props() -> Array[String]:
	return ["active_mask", "done"]


func _build_visual() -> void:
	_computer_lamp = FacilityVisual.build_computer(self)
	for i in data.count:
		var part: ContractPart = PART_SCRIPT.new()
		part.name = "Noeud%d" % i
		part.site = self
		part.index = i
		var a := TAU * i / data.count
		part.position = Vector3(cos(a), 0, sin(a)) * data.radius
		var built := FacilityVisual.build_node(part, data.color)
		add_child(part)
		_parts.append(part)
		_blobs.append(built[0])
		_lamps.append(built[1])


func _refresh() -> void:
	var n := 0
	for i in data.count:
		var on := active_mask & (1 << i) != 0
		n += int(on)
		_blobs[i].visible = not on
		_lamps[i].visible = on
	_computer_lamp.visible = done
	if done:
		_label.text = "%s\nRéactivée — de nouveau disponible bientôt" % data.display_name
	else:
		_label.text = "%s\n%d / %d nœuds actifs" % [data.display_name, n, data.count]


func _all_active() -> bool:
	return active_mask == (1 << data.count) - 1


# --- Ordinateur central ---------------------------------------------------

func get_prompt(_player: Player) -> String:
	if done:
		return ""
	if not _all_active():
		return "Ordinateur central : activez d'abord les %d nœuds" % data.count
	return "Maintenir E (%d s) : relancer la station (+%d point d'objectif)" % [int(data.hold_time), data.points]


func get_hold_time(_player: Player) -> float:
	return data.hold_time if not done and _all_active() else 0.0


func server_interact(player: Player) -> void:
	if done or not _all_active():
		return
	done = true
	player.score.add_objective_points(data.track, data.points)
	Events.facility_reactivated.emit()
	announce("%s a réactivé la %s" % [player_name(player.get_peer_id()), data.display_name.to_lower()])
	await get_tree().create_timer(Config.match_rules.contract_reset_delay).timeout
	if is_inside_tree():
		active_mask = 0
		done = false


# --- Nœuds (ContractPart) ------------------------------------------------

func part_prompt(i: int, _player: Player) -> String:
	if done or active_mask & (1 << i) != 0:
		return ""
	return "Maintenir E (%d s) : nettoyer et activer le nœud (attire des ennemis !)" % int(data.hold_time)


func part_hold_time(i: int, _player: Player) -> float:
	return 0.0 if done or active_mask & (1 << i) != 0 else data.hold_time


func part_interact(i: int, player: Player) -> void:
	if done or active_mask & (1 << i) != 0:
		return
	active_mask |= 1 << i
	player.score.add_objective_points(data.track, data.node_points)
	if not data.waves.is_empty():
		spawn_wave(data.waves[0], _parts[i].global_position, player)


func part_can_be_hit(_i: int) -> bool:
	return false


func part_receive_hit(_i: int, _amount: float, _attacker_id: int) -> bool:
	return false


func register_wave_monster(_monster: Monster) -> void:
	pass


func on_wave_monster_died(_monster: Monster) -> void:
	pass
