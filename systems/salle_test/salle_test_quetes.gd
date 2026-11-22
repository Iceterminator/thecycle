extends Node
## Serveur : quêtes de la salle de test (zone QUÊTES de salle_test_plan.gd). Toutes les VERIF s,
## chaque quête absente de sa place (station centrale refermée, cristal retiré…) est recréée par
## les vrais systèmes (Events.crystal_spawn_requested / contract_spawn_requested, comme le menu
## admin). Un cristal terminé ou échoué est retiré après FIN_DELAI s pour repartir à neuf.
## Donne aussi ses points de Lumicèpes au LumicepTicks du QuestManager (retirés en quittant la salle).
## Tout est retiré au départ (Events.carte_liberee -> QuestManager).

const Plan := preload("res://systems/salle_test/salle_test_plan.gd")
const VERIF := 2.0
const RAYON := 1.0      ## m : une quête plus loin de sa place compte comme absente
const FIN_DELAI := 10.0  ## s : cristal terminé ou échoué laissé visible avant d'être recréé

var _quetes: Array = []  ## [kind, chemin des données, position monde]
var _fins: Dictionary = {}  ## instance_id d'un cristal fini -> temps restant
var _attente := 0.5


func _ready() -> void:
	var origine := (get_parent() as Node3D).position
	for q: Array in Plan.quetes():
		_quetes.append([q[0], q[1], origine + (q[2] as Vector3)])
	var spots: Array[Vector3] = []
	for p in Plan.lumicepes():
		spots.append(origine + p)
	var ticks := _ticks()
	if ticks:
		ticks.set_spots(spots)


func _exit_tree() -> void:
	var ticks := _ticks()
	if ticks:
		var aucun: Array[Vector3] = []
		ticks.set_spots(aucun)


func _process(delta: float) -> void:
	_attente -= delta
	if _attente > 0.0:
		return
	_attente = VERIF
	var racine := get_parent().get_parent().get_node_or_null("Crystals")
	if racine == null:
		return
	for q: Array in _quetes:
		var node := _present(racine, q[2])
		if node == null:
			if q[0] == &"crystal":
				Events.crystal_spawn_requested.emit(q[1], q[2])
			else:
				Events.contract_spawn_requested.emit(q[0], q[1], q[2])
		elif node is Crystal:
			_fin_cristal(node as Crystal)


func _fin_cristal(cristal: Crystal) -> void:
	if cristal.state != Crystal.State.DONE and cristal.state != Crystal.State.FAILED:
		return
	var id := cristal.get_instance_id()
	var reste: float = _fins.get(id, FIN_DELAI) - VERIF
	if reste > 0.0:
		_fins[id] = reste
		return
	_fins.erase(id)
	cristal.queue_free()


func _present(racine: Node, pos: Vector3) -> Node3D:
	for node in racine.get_children():
		var n := node as Node3D
		if n and not n.is_queued_for_deletion() and Vector2(n.global_position.x - pos.x, n.global_position.z - pos.z).length() < RAYON:
			return n
	return null


func _ticks() -> LumicepTicks:
	var manager := get_parent().get_parent().get_node_or_null("QuestManager")
	if manager:
		for node in manager.get_children():
			if node is LumicepTicks:
				return node
	return null
