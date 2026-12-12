extends RefCounted
## World coordinates survive terrain rebases. Keep only the cells the player
## walked through, so returning to a place never grows the checkpoint.

const WORLD := preload("res://src/world/authored_geography.gd").WORLD_BOUNDS
const CELL := 8.0
const GRID := Vector2i(WORLD.size / CELL)
const RADIUS := 60.0
const PIXEL := CELL * 0.5
const BRUSH_SIZE := int(2.0 * RADIUS / PIXEL)

var _visited: Dictionary[int, bool] = {}
var _bounds := Rect2()
var _fog: Image
var _brush: Image
var _clear: Image
var _texture: ImageTexture
var _dirty := false


func reveal(point: Vector2) -> void:
	if not point.is_finite() or not WORLD.has_point(point): return
	# Adding the map offset can round a point just inside the far edge up
	# to the texture width or height, especially after a terrain rebase.
	var cell := Vector2i((point - WORLD.position) / CELL).min(GRID - Vector2i.ONE)
	var id := cell.y * GRID.x + cell.x
	if not _visited.has(id): _visit(id, cell)


func _visit(id: int, cell: Vector2i) -> void:
	_visited[id] = true
	var centre := WORLD.position + (Vector2(cell) + Vector2.ONE * 0.5) * CELL
	var patch := Rect2(centre, Vector2.ZERO).grow(RADIUS).intersection(WORLD)
	_bounds = _bounds.merge(patch) if _bounds.has_area() else patch
	if _fog != null: _paint(cell)


func bounds() -> Rect2:
	return _bounds


# An old trail records an 8 m cell, not the exact footfall. Only count a
# visit if the entire cell was close enough, even at its farthest corner.
func visited_within(point: Vector2, radius: float) -> bool:
	if _visited.is_empty(): return false
	var offset := point - WORLD.position
	var span := Vector2.ONE * radius
	var first := Vector2i(((offset - span) / CELL).floor()).max(Vector2i.ZERO)
	var last := Vector2i(((offset + span) / CELL).floor()).min(GRID - Vector2i.ONE)
	var half := Vector2.ONE * CELL * 0.5
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if not _visited.has(y * GRID.x + x): continue
			var centre := Vector2(x, y) * CELL + half
			if ((centre - offset).abs() + half).length_squared() <= radius * radius: return true
	return false


func is_revealed(point: Vector2) -> bool:
	if not point.is_finite() or not _bounds.has_point(point): return false
	_prepare()
	var pixel := Vector2i((point - WORLD.position) / PIXEL).min(_fog.get_size() - Vector2i.ONE)
	return _fog.get_pixelv(pixel).a < 0.5


func _prepare() -> void:
	if _fog != null: return
	_fog = Image.create_empty(GRID.x * 2, GRID.y * 2, false, Image.FORMAT_LA8)
	_fog.fill(Color.BLACK)
	_clear = Image.create_empty(BRUSH_SIZE, BRUSH_SIZE, false, Image.FORMAT_LA8)
	_brush = Image.create_empty(BRUSH_SIZE, BRUSH_SIZE, false, Image.FORMAT_LA8)
	var centre := Vector2.ONE * (BRUSH_SIZE - 1) * 0.5
	for y in BRUSH_SIZE:
		for x in BRUSH_SIZE:
			if centre.distance_to(Vector2(x, y)) * PIXEL < RADIUS:
				_brush.set_pixel(x, y, Color.BLACK)
	for id in _visited: _paint(_cell(id))


func _paint(cell: Vector2i) -> void:
	var corner := cell * 2 + Vector2i.ONE * (1 - BRUSH_SIZE / 2)
	_fog.blit_rect_mask(_clear, _brush, Rect2i(Vector2i.ZERO, _brush.get_size()), corner)
	_dirty = true


func fog_texture() -> Texture2D:
	_prepare()
	if _dirty or _texture == null:
		# Average four samples at the frontier. Preserve the full-resolution
		# source so repeated visits never blur a previously explored edge.
		var image := _fog.duplicate() as Image
		image.shrink_x2()
		if _texture == null: _texture = ImageTexture.create_from_image(image)
		else: _texture.update(image)
		_dirty = false
	return _texture


func snapshot() -> Array[int]:
	var cells := _visited.keys()
	cells.sort()
	return cells


static func valid(cells: Variant) -> bool:
	if not cells is Array or cells.size() > GRID.x * GRID.y: return false
	var last := -1
	for id in cells:
		if not (id is int or id is float) or id <= last or id >= GRID.x * GRID.y or id != floor(id):
			return false
		last = int(id)
	return true


static func _cell(id: int) -> Vector2i:
	return Vector2i(id % GRID.x, id / GRID.x)


func restore(cells: Array) -> void:
	_visited.clear()
	_bounds = Rect2()
	_fog = null
	_texture = null
	for id in cells: _visit(int(id), _cell(int(id)))
