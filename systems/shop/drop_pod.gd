class_name DropPod
extends Node3D
## Capsule de largage (purement visuelle). Créée par le serveur via le LootSpawner
## à sa position d'atterrissage ; chaque peer anime la chute localement pendant
## Config.DROP_POD_FALL_TIME, puis la capsule s'ouvre en pétales.
## L'objet acheté est un Pickup séparé, posé par le LootManager à l'atterrissage.

const CORE_MODEL: PackedScene = preload("res://assets/models/props/capsule_coeur.glb")
const PETAL_MODEL: PackedScene = preload("res://assets/models/props/capsule_petale.glb")
const NOSE_MODEL: PackedScene = preload("res://assets/models/props/capsule_nez.glb")
const PETALS := 4
# Échelles des GLB Tripo (1 m de côté) et placement des charnières sur le socle.
const CORE_SCALE := 1.5     ## socle de 1,5 m ; plateau à 1,15 m (Config.DROP_POD_ITEM_HEIGHT)
const PETAL_SCALE := 1.3    ## pétale de 1,3 m de long, charnière au bout large (z = -0,5 du GLB)
const NOSE_SCALE := 2.0     ## dôme : la capsule fermée pendant la chute
const HINGE_RADIUS := 0.6   ## distance des charnières à l'axe (m)
const HINGE_Y := 0.12       ## hauteur des charnières (dessus du socle)
const OPEN_ANGLE := -90.0   ## pétales rabattus à plat, nervures vers le haut
## Pétale debout : longueur (z du GLB) vers le haut, nervures (y du GLB) vers l'axe.
const PETAL_BASIS := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))

var _elapsed: float = 0.0
var _landed: bool = false
var _body: Node3D
var _trail: MeshInstance3D
var _nose: Node3D
var _petals: Array[Node3D] = []
var _flash: OmniLight3D


func _ready() -> void:
	_build()
	_body.position.y = Config.DROP_POD_HEIGHT


func _process(delta: float) -> void:
	if _landed:
		return
	_elapsed += delta
	var t := clampf(_elapsed / Config.DROP_POD_FALL_TIME, 0.0, 1.0)
	# Accélère en tombant (t²) : arrive vite au sol, on la voit venir de loin.
	_body.position.y = Config.DROP_POD_HEIGHT * (1.0 - t * t)
	if t >= 1.0:
		_land()


func _land() -> void:
	_landed = true
	_body.position.y = 0.0
	_trail.visible = false
	_nose.visible = false   # le dôme s'efface : les pétales, debout, se rabattent
	var tween := create_tween().set_parallel()
	for petal in _petals:
		petal.visible = true
		tween.tween_property(petal, "rotation:x", deg_to_rad(OPEN_ANGLE), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_flash.light_energy = 6.0
	tween.tween_property(_flash, "light_energy", 0.0, 0.6)


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)

	# Cœur : socle à 4 charnières et pilier à plateau (l'objet acheté y est posé).
	var core := CORE_MODEL.instantiate() as Node3D
	core.scale = Vector3.ONE * CORE_SCALE
	_body.add_child(core)

	# 4 pétales, cachés sous le dôme pendant la chute, rabattus à l'atterrissage.
	for i in PETALS:
		var pivot := Node3D.new()
		pivot.rotation.y = TAU * i / PETALS
		var hinge := Node3D.new()
		hinge.position = Vector3(0, HINGE_Y, -HINGE_RADIUS)
		hinge.visible = false
		pivot.add_child(hinge)
		var petal := PETAL_MODEL.instantiate() as Node3D
		petal.transform = Transform3D(PETAL_BASIS.scaled(Vector3.ONE * PETAL_SCALE), Vector3(0, 0.5 * PETAL_SCALE, 0))
		hinge.add_child(petal)
		_body.add_child(pivot)
		_petals.append(hinge)

	# Dôme : la capsule fermée (disparaît à l'ouverture).
	_nose = NOSE_MODEL.instantiate() as Node3D
	_nose.scale = Vector3.ONE * NOSE_SCALE
	_body.add_child(_nose)

	# Traînée lumineuse au-dessus pendant la chute.
	_trail = MeshInstance3D.new()
	var trail_mesh := CylinderMesh.new()
	trail_mesh.top_radius = 0.05
	trail_mesh.bottom_radius = 0.35
	trail_mesh.height = 8.0
	trail_mesh.radial_segments = 6
	_trail.mesh = trail_mesh
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.albedo_color = Color(1.0, 0.75, 0.3, 0.45)
	_trail.material_override = trail_mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.position.y = 2.1 + trail_mesh.height / 2.0
	_body.add_child(_trail)

	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.7, 0.3)
	_flash.omni_range = 6.0
	_flash.light_energy = 0.0
	_flash.position.y = 1.0
	add_child(_flash)
