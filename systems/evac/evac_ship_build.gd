extends RefCounted
## Construction du vaisseau d'évacuation (EvacShip) : modèle Tripo (navette_evac.glb, nez vers -z,
## soute ouverte et rampe vers +z) + boîtes de collision invisibles calées dessus (couche « monde »).
## Remplit `ship._bay_floor_mat` et `ship._beacon` du vaisseau `ship`.

const MODEL: PackedScene = preload("res://assets/models/props/navette_evac.glb")
## Le modèle est décalé pour centrer sa soute sur l'origine (zone d'embarquement de EvacShip).
const MODEL_OFFSET_Z := 1.25
# Mesures du modèle, soute centrée (m) : plancher 2,43, plafond 5,73, parois intérieures ±1,75,
# extérieures ±2,95, dessous 1,33, toit 7,18, soute de z -3,85 à +3,85, nez jusqu'à -8,1.
const FLOOR_Y := 2.43
const CEIL_Y := 5.73
const INNER_X := 1.75
const OUTER_X := 2.95
const BELLY_Y := 1.33
const ROOF_Y := 7.18
const BAY_HALF_Z := 3.85

static func build(ship: EvacShip) -> void:
	var model := MODEL.instantiate() as Node3D
	model.position.z = MODEL_OFFSET_Z
	ship.add_child(model)
	var body := StaticBody3D.new()
	body.name = "Hull"
	body.collision_layer = 1
	body.collision_mask = 0
	ship.add_child(body)
	ship._bay_floor_mat = StandardMaterial3D.new()
	ship._bay_floor_mat.albedo_color = EvacShip.BAY_COLOR.darkened(0.5)
	ship._bay_floor_mat.emission = EvacShip.BAY_COLOR
	ship._bay_floor_mat.emission_energy_multiplier = 0.6

	var bay_len := BAY_HALF_Z * 2.0
	var wall_w := OUTER_X - INNER_X
	# Plancher de la soute (on passe dessous accroupi) + bande lumineuse visible à l'atterrissage.
	_box(ship, body, Vector3(OUTER_X * 2.0, FLOOR_Y - BELLY_Y, bay_len), Vector3(0, (FLOOR_Y + BELLY_Y) / 2.0, 0), 0.0, null)
	var glow := MeshInstance3D.new()
	var glow_mesh := BoxMesh.new()
	glow_mesh.size = Vector3(INNER_X * 1.6, 0.04, bay_len - 2.5)
	glow_mesh.material = ship._bay_floor_mat
	glow.mesh = glow_mesh
	glow.position = Vector3(0, FLOOR_Y + 0.03, 0.3)
	ship.add_child(glow)
	# Parois, toit, puis le nez (plein) derrière la soute.
	for side in [-1.0, 1.0]:
		_box(ship, body, Vector3(wall_w, CEIL_Y - FLOOR_Y, bay_len), Vector3(side * (INNER_X + wall_w / 2.0), (FLOOR_Y + CEIL_Y) / 2.0, 0), 0.0, null)
	_box(ship, body, Vector3(OUTER_X * 2.0, ROOF_Y - CEIL_Y, bay_len), Vector3(0, (CEIL_Y + ROOF_Y) / 2.0, 0), 0.0, null)
	_box(ship, body, Vector3(4.7, 4.2, 4.3), Vector3(0, 4.3, -BAY_HALF_Z - 2.15), 0.0, null)
	# Rampe : du seuil (z = 3,85, y = 2,12) jusqu'au sol (z = 6,45). Rotation positive autour
	# de X = le bout côté +z descend ; un peu plus longue : le bas s'enfonce dans le sol.
	var ramp_angle := atan2(2.12, 2.6)
	_box(ship, body, Vector3(3.4, 0.25, 3.7), Vector3(0, 0.95, BAY_HALF_Z + 1.3), ramp_angle, null)
	# Pieds (deux paires, à l'extérieur de la coque).
	for foot: Vector2 in [Vector2(-3.53, 1.21), Vector2(3.53, 1.21), Vector2(-3.53, -2.43), Vector2(3.53, -2.43)]:
		_box(ship, body, Vector3(1.05, BELLY_Y, 1.35), Vector3(foot.x, BELLY_Y / 2.0, foot.y), 0.0, null)

	ship._beacon = Label3D.new()
	ship._beacon.text = "ÉVAC"
	ship._beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ship._beacon.no_depth_test = true
	ship._beacon.fixed_size = true
	ship._beacon.pixel_size = 0.0012
	ship._beacon.font_size = 36
	ship._beacon.outline_size = 10
	ship._beacon.modulate = Color(0.6, 0.85, 1.0)
	ship._beacon.position = Vector3(0, ROOF_Y + 2.5, 0)
	ship.add_child(ship._beacon)


## Collision en boîte ; visible seulement si `mat` est donné (le modèle fait le visuel).
static func _box(ship: EvacShip, body: StaticBody3D, size: Vector3, pos: Vector3, rot_x: float, mat: Material) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	shape.rotation.x = rot_x
	body.add_child(shape)
	if mat == null:
		return
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	box_mesh.material = mat
	mesh.mesh = box_mesh
	mesh.position = pos
	mesh.rotation.x = rot_x
	ship.add_child(mesh)
