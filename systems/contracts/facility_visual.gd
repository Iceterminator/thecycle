extends RefCounted
## Visuel de la station de recherche (Facility) : ordinateur central au milieu, nœuds autour.
## Chaque nœud porte un amas de biomasse (seule la pièce « masse » du modèle noeud_biomasse.glb,
## calée sur le beau modèle du nœud), caché quand le nœud est actif ; une lampe s'allume à la place.

const ORDINATEUR: PackedScene = preload("res://assets/models/props/ordinateur_station.glb")
const NOEUD: PackedScene = preload("res://assets/models/props/noeud_station.glb")
const NOEUD_BIOMASSE: PackedScene = preload("res://assets/models/props/noeud_biomasse.glb")
const ORDINATEUR_SCALE := 2.0   ## modèle d'1 m de haut -> 2 m
const NOEUD_SCALE := 1.9        ## modèle de 0,89 m de haut -> 1,7 m
## Masse posée sur le beau nœud (repère du modèle d'origine) : son nœud est 14 % plus bas et décalé.
const MASSE_ECHELLE := Vector3(1.04, 1.14, 1.04)
const MASSE_DECALAGE := Vector3(0.045, 0.0, -0.17)
const LAMPE_Y := 1.95           ## m : lampe au-dessus d'un nœud actif
const GYROPHARE_Y := 2.1        ## m : lampe au-dessus de l'ordinateur réactivé


## Ordinateur central (enfant du site) ; retourne sa lampe (allumée une fois la station réactivée).
static func build_computer(site: Facility) -> Node3D:
	site.add_cylinder_collision(0.9, 2.0)
	var model: Node3D = ORDINATEUR.instantiate()
	model.scale = Vector3.ONE * ORDINATEUR_SCALE
	site.add_child(model)
	var lamp := ContractSite.make_mesh(SphereMesh.new(), Color(0.3, 1.0, 0.45), true)
	lamp.scale = Vector3.ONE * 0.25
	lamp.position.y = GYROPHARE_Y
	site.add_child(lamp)
	return lamp


## Un nœud (ContractPart) : modèle, collision, masse et lampe. Retourne [masse, lampe].
static func build_node(part: ContractPart, color: Color) -> Array[Node3D]:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.7, 1.2)
	shape.shape = box
	shape.position.y = 0.85
	part.add_child(shape)
	var model: Node3D = NOEUD.instantiate()
	model.scale = Vector3.ONE * NOEUD_SCALE
	part.add_child(model)
	var masse := _masse()
	model.add_child(masse)
	var lamp := ContractSite.make_mesh(SphereMesh.new(), color, true)
	lamp.scale = Vector3.ONE * 0.3
	lamp.position.y = LAMPE_Y
	part.add_child(lamp)
	return [masse, lamp]


## Seule la pièce « masse » du modèle segmenté (la plus grande) ; le reste est libéré.
static func _masse() -> MeshInstance3D:
	var source: Node3D = NOEUD_BIOMASSE.instantiate()
	var best: MeshInstance3D = null
	for node in source.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if best == null or mi.get_aabb().get_volume() > best.get_aabb().get_volume():
			best = mi
	var masse := MeshInstance3D.new()
	masse.name = "Biomasse"
	masse.mesh = best.mesh
	masse.transform = Transform3D(Basis.from_scale(MASSE_ECHELLE), MASSE_DECALAGE) * best.transform
	source.free()
	return masse
