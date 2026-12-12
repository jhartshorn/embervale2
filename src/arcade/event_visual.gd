extends Node3D
## World-space art only. The run owns site selection, approach and completion.

const Parts = preload("res://src/arcade/landmarks.gd")
const CHEST = preload("res://assets/scenery/fane/chest.gltf")
const GOBLIN = preload("res://assets/enemies/quaternius/goblin.glb")
const WAGON = preload("res://assets/scenery/props/Prop_Wagon.gltf")
const TABLE = preload("res://assets/scenery/props/Table_Large.gltf")
const MUG = preload("res://assets/scenery/props/Mug.gltf")
const BARREL = preload("res://assets/scenery/props/Barrel.gltf")
const AMBER := Color("ffbf36")
const CREAM := Color("fff1bb")
const INK := Color("322233")
const OAK := Color("773921")
const MINT := Color("64f9ca")
const COLORS := {"chest": Color("efa0ff"), "goblin": AMBER, "merchant": MINT,
	"feast": Color("f8dd74"), "migration": Color("9ce5ff"), "ambush": Color("ff876a")}

var _kind := ""
var _site: Node3D
var _ring: MeshInstance3D
var _totem: MeshInstance3D
var _actor: Node3D
var _animator: AnimationPlayer
var _height := 0.0


func sync(kind: String, point: Vector2, facing: Vector2, elapsed: float, motion: bool, active: bool) -> void:
	visible = kind in COLORS and (not active or kind in ["goblin", "feast"])
	if not visible:
		return
	if _kind != kind:
		_build(kind)
	position = Vector3(point.x, 0.0, point.y)
	var clock := elapsed if motion else 0.0
	_ring.visible = not active or kind == "feast"
	_ring.rotation.y = clock * 0.36
	if _totem != null:
		_totem.position.y = _height + 0.14 * sin(clock * 3.0)
		_totem.rotation.y = 0.35 * sin(clock * 2.0)
	if kind == "goblin":
		_actor.rotation.y = atan2(facing.x, facing.y) if active else -0.35
		var clip := "Running_A" if active else "Idle"
		if _animator.current_animation != clip:
			_animator.play(clip)
		_animator.seek(fmod(clock * (1.18 if active else 1.0), _animator.current_animation_length), true)


func _build(kind: String) -> void:
	if _site != null:
		_site.hide()
		_site.queue_free()
		_totem = null
		_actor = null
		_animator = null
	_kind = kind
	_site = Node3D.new()
	add_child(_site)
	var color: Color = COLORS[kind]
	var floor_art := _surface()
	for i in 32:
		var yaw := i * TAU / 32.0
		var radial := Vector3.BACK.rotated(Vector3.UP, yaw)
		Parts._part(floor_art, BoxMesh.new(), radial * 2.30, Vector3(0.36, 0.022, 0.083), color, yaw)
		if i % 8 == 0:
			Parts._part(floor_art, BoxMesh.new(), radial * 2.3, Vector3(0.28, 0.05, 0.28), CREAM, yaw + PI * 0.25)
	_ring = _mesh(_site, floor_art)
	_ring.position.y = 0.042
	var decor := _surface()
	var symbol := _surface()
	match kind:
		"chest":
			_prop(CHEST, Vector3.ZERO, 1.45, -0.23)
			Parts._part(decor, Parts._drum(), Vector3.UP * 0.05, Vector3(1.65, 0.14, 1.65), Color("56277c"))
			for i in 6:
				var pos := Vector3.BACK.rotated(Vector3.UP, i * TAU / 6) * 1.63
				Parts._part(decor, Parts._drum(0.0), pos + Vector3.UP * 0.48, Vector3(0.20, 1.12, 0.20), Color("c237f9"))
				Parts._part(decor, Parts._drum(0.03), pos + Vector3.UP * 0.30, Vector3(0.24, 0.70, 0.24), color)
			_skull(symbol, Vector3.ZERO, 1.0)
			_height = 3.07
		"goblin":
			_actor = _prop(GOBLIN, Vector3.ZERO, 1.18)
			_animator = _actor.get_node("AnimationPlayer")
			_animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			# A purse slung behind the running goblin, with coins spilling over the rim.
			Parts._part(decor, Parts._round(true), Vector3(0, 0.95, -0.52), Vector3(0.57, 0.56, 0.46), Color("ae5c26"))
			Parts._part(decor, Parts._drum(1.0, 0.60), Vector3(0, 1.47, -0.52), Vector3(0.42, 0.23, 0.37), OAK)
			for i in 7:
				var pos := Vector3(0.0, 1.62, 0.22).rotated(Vector3.UP, i * TAU / 7)
				Parts._part(decor, Parts._drum(), pos + Vector3(0, 0, -0.52), Vector3(0.15, 0.10, 0.15), AMBER)
			_coin(symbol)
			_height = 3.86
		"merchant":
			_market(decor)
			_coin(symbol)
			_height = 3.97
		"feast":
			_banquet(decor)
		"migration":
			_banner(decor, 0.0, Color("1b9fac"))
		"ambush":
			_banner(decor, -1.0, Color("bc2144"))
			_banner(decor, 1.0, Color("e74723"))
	_mesh(_actor if kind == "goblin" else _site, decor)
	if kind in ["chest", "goblin", "merchant"]:
		_totem = _mesh(_site, symbol)
		_totem.rotation.x = -0.62 if kind == "chest" else 0.53
		if kind == "goblin":
			_totem.position.x = 0.86
		elif kind == "merchant":
			_totem.position.x = -1.04
			_totem.position.z = -0.44


func _surface() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s


func _mesh(parent: Node3D, surface: SurfaceTool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh = Parts._finish(surface)
	parent.add_child(node)
	return node


func _prop(scene: PackedScene, offset: Vector3, size := 1.0, yaw := 0.0) -> Node3D:
	var obj := scene.instantiate() as Node3D
	_site.add_child(obj)
	obj.position += offset
	obj.rotation.y += yaw
	obj.scale *= size
	for part: MeshInstance3D in obj.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return obj


func _coin(s: SurfaceTool) -> void:
	Parts._part(s, Parts._drum(), Vector3.ZERO, Vector3(0.66, 0.11, 0.66), AMBER)
	Parts._part(s, Parts._drum(), Vector3.UP * 0.08, Vector3(0.52, 0.07, 0.52), Color("c0741a"))
	Parts._part(s, BoxMesh.new(), Vector3.UP * 0.15, Vector3(0.50, 0.07, 0.50), CREAM, PI * 0.25)


func _skull(s: SurfaceTool, point: Vector3, size: float) -> void:
	Parts._part(s, Parts._round(true), point, Vector3(0.63, 0.57, 0.49) * size, CREAM)
	Parts._part(s, BoxMesh.new(), point + Vector3(0, -0.42, 0.08) * size, Vector3(0.68, 0.40, 0.44) * size, CREAM)
	for side: float in [-1.0, 1.0]:
		var eye := point + Vector3(0.23 * side, 0.015, 0.43) * size
		Parts._part(s, Parts._round(true), eye, Vector3.ONE * size * 0.17, INK)


func _market(s: SurfaceTool) -> void:
	_prop(WAGON, Vector3(0.65, 0, -0.28), 0.96, PI * 0.5)
	_prop(BARREL, Vector3(-1.1, 0, 0.86), 1.10)
	for x: float in [-0.69, 1.36]:
		for z: float in [-0.98, 0.40]:
			Parts._part(s, BoxMesh.new(), Vector3(x, 1.56, z), Vector3(0.13, 1.75, 0.13), OAK)
	for i in 7:
		var x := (i - 3.0) * 0.40 + 0.31
		var stripe := Color("008d83") if i % 2 == 0 else CREAM
		for side: float in [-1.0, 1.0]:
			var lean := Vector3(0, 0, -side * 1.15)
			Parts._part(s, BoxMesh.new(), Vector3(x, 2.55, -0.28 + side * 1.15),
				Vector3(0.41, 0.55, 0.24), stripe, 0.0, lean)
		Parts._part(s, Parts._round(), Vector3(x, 2.21, 0.88), Vector3(0.21, 0.24, 0.14), stripe)


func _banquet(s: SurfaceTool) -> void:
	_prop(TABLE, Vector3.ZERO, 1.35)
	Parts._part(s, BoxMesh.new(), Vector3.UP * 1.12, Vector3(3.86, 0.06, 1.52), Color("bc3542"))
	for side: float in [-1.0, 1.0]:
		_prop(MUG, Vector3(side * 1.47, 1.16, 0.27), 2.0)
		Parts._part(s, BoxMesh.new(), Vector3(side * 1.84, 0.84, 0), Vector3(0.09, 0.60, 1.50), Color("bc3542"))
		Parts._part(s, BoxMesh.new(), Vector3(side * 1.60, 1.17, 0), Vector3(0.15, 0.04, 1.52), CREAM)
		for i in 3:
			var point := Vector3(side * (1.16 + 0.23 * i), 1.29, -0.40)
			Parts._part(s, Parts._round(), point, Vector3.ONE * 0.18, AMBER if i == 1 else Color("80c632"))
	Parts._part(s, Parts._drum(), Vector3.UP * 1.18, Vector3(1.12, 0.12, 0.64), CREAM)
	Parts._part(s, Parts._round(true), Vector3.UP * 1.49, Vector3(0.80, 0.42, 0.45), Color("ae4316"))
	for side: float in [-1.0, 1.0]:
		Parts._part(s, Parts._round(true), Vector3(side * 0.54, 1.53, 0.31), Vector3(0.24, 0.22, 0.33), Color("de7422"))
		Parts._part(s, Parts._round(), Vector3(side * 0.54, 1.59, 0.64), Vector3.ONE * 0.14, CREAM)


func _banner(s: SurfaceTool, side: float, fabric: Color) -> void:
	var tip := Vector3(1.49 * side, 3.70, 0.08 * side)
	var width := 0.72 if side != 0.0 else 1.14
	var lean := Vector3(2.7 * side, 0, 0)
	Parts._part(s, Parts._drum(), Vector3(-1.20 * side, 1.85, tip.z), Vector3(0.10, 3.70, 0.10), OAK, 0.0, lean)
	Parts._part(s, Parts._drum(0.56), Vector3(-1.20 * side, 0.17, tip.z), Vector3(0.38, 0.34, 0.38), AMBER)
	Parts._part(s, Parts._drum(0.0), tip + Vector3.UP * 0.22, Vector3(0.17, 0.52, 0.17), AMBER)
	Parts._part(s, BoxMesh.new(), tip, Vector3(width * 2.30, 0.12, 0.15), AMBER)
	# The forward pitch keeps the heraldry visible from the overhead camera.
	var cloth := Vector3(0, 0.0, -1.27)
	Parts._part(s, BoxMesh.new(), tip + Vector3(0, -0.72, 1.27), Vector3(2 * width, 1.44, 0.17), fabric, 0.0, cloth)
	for edge: float in [-1.0, 1.0]:
		var trim := tip + Vector3(edge * (width - 0.10), -0.72, 1.37)
		Parts._part(s, BoxMesh.new(), trim, Vector3(0.087, 1.44, 0.09), AMBER, 0.0, cloth)
		var tail := tip + Vector3(edge * width * 0.5, -1.42, 1.27)
		Parts._part(s, Parts._drum(1.0, 0.0), tail + Vector3(0, -0.19, 0.35),
			Vector3(width * 0.5, 0.40, 0.09), fabric, 0.0, Vector3(0, 0, -0.35))
	var mark := tip + Vector3(0, -0.71, 0.80)
	if side != 0.0:
		_skull(s, mark, 0.77)
	else:
		# Three stylised birds fly in a V.
		for i in range(-1, 2):
			var bird := mark + Vector3(0.58 * i, 0.33 - abs(i) * 0.57, -0.32 + abs(i) * 0.51)
			for wing: float in [-1.0, 1.0]:
				Parts._part(s, Parts._round(true), bird + Vector3(0.17 * wing, 0, 0), Vector3(0.23, 0.12, 0.084), CREAM, -0.52 * wing)
