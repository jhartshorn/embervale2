extends Node3D

const CampaignRoute = preload("res://src/world/campaign_route.gd")
# Each chest sits on the level fort apron outside the gate and clear of the
# protected lane. Both anchors face south toward the King's Road.
const SITES = {
	"nessa_supplies": {"anchor": "nessa_fort", "offset": Vector3(5.1, 0, -2.6),
		"title": "Nessa’s supply chest", "loot_profile": "fort"},
	"court_supplies": {"anchor": "pale_court", "offset": Vector3(-5.1, 0, -2.6),
		"title": "the Court supply chest", "loot_profile": "fort"},
}
const CLOSED_ANGLE = 0.0
const OPEN_ANGLE = -1.22
const BODY_SIZE = Vector3(1.6, 0.72, 1.08)

var cache_id: String
var cache_title: String
var interaction_kind := "supply_cache"
var supply_box := false
var opened := false
var lid: Node3D
var target: Area3D


static func world_position(route: Dictionary, id: String) -> Vector3:
	if not SITES.has(id): return Vector3.INF
	var site: Dictionary = SITES[id]
	var anchor := CampaignRoute.position(route, site.anchor)
	return anchor + site.offset if anchor.is_finite() else Vector3.INF


func configure(id: String, already_opened: bool, title: String = "", kind: String = "supply_cache",
		wooden_box: bool = false) -> void:
	cache_id = id
	cache_title = SITES[id].title if title.is_empty() else title
	interaction_kind = kind
	supply_box = wooden_box
	name = id.to_pascal_case()
	set_opened(already_opened)


func _ready() -> void:
	_build_chest()
	_build_target()
	set_opened(opened)


func set_opened(value: bool) -> void:
	opened = value
	if lid == null: return
	lid.rotation.x = OPEN_ANGLE if opened else CLOSED_ANGLE
	var container := "box" if supply_box else "chest"
	target.set_meta("interaction", {
		"kind": interaction_kind, "id": cache_id,
		"prompt": "Inspect the empty " + container if opened else "Open " + cache_title,
	})


func _build_chest() -> void:
	var wood := _material(Color("786449") if supply_box else Color("8b5636"))
	var lid_wood := _material(Color("97805b") if supply_box else Color("ad7948"))
	var inside := _material(Color("493629"))
	var bands := _material(Color("584a36") if supply_box else Color("303630"))
	# A recessed cavity remains visibly empty after the lid is raised.
	_box(self, Vector3(0, 0.12, 0), Vector3(1.6, 0.24, 1.08), inside)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(side * 0.73, 0.46, 0), Vector3(0.14, 0.52, 1.08), wood)
		_box(self, Vector3(0, 0.46, side * 0.47), Vector3(1.32, 0.52, 0.14), wood)
		_box(self, Vector3(side * 0.50, 0.35, 0.544), Vector3(0.13, 0.68, 0.026), bands)
	lid = Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.73, -0.54)
	add_child(lid)
	_box(lid, Vector3(0, 0.09, 0.54), Vector3(1.66, 0.18, 1.15), lid_wood)
	for side in [-1.0, 1.0]:
		_box(lid, Vector3(side * 0.50, 0.19, 0.54), Vector3(0.13, 0.028, 1.16), bands)
	if supply_box:
		_box(lid, Vector3(0, 0.09, 1.13), Vector3(0.34, 0.07, 0.06), bands)
	else:
		_box(lid, Vector3(0, 0.005, 1.133), Vector3(0.23, 0.21, 0.05), _material(Color("e3b972")))
	# The body sits beyond the lane edge. The target stays above the low
	# collider so both closed and opened chests are reachable by facing them.
	var body := StaticBody3D.new()
	body.position.y = BODY_SIZE.y * 0.5
	body.collision_layer = 1
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BODY_SIZE
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _build_target() -> void:
	target = Area3D.new()
	target.name = "SupplyTarget"
	target.position.y = 1.0
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	var volume := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.55
	volume.shape = sphere
	target.add_child(volume)
	add_child(target)


func _material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.95
	return material


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = at
	part.material_override = material
	parent.add_child(part)
