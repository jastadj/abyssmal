extends Node2D

# Top down drawing of an AbyssmalLevel: cells, walls, doorways, slopes and object / mob instances.
# One cell is TILE_PX pixels. Cell (0, 0) is the south west corner, drawn at the bottom left,
# so cell (x, y) covers world rect (x * TILE_PX, (height - 1 - y) * TILE_PX, TILE_PX, TILE_PX).

signal map_pressed(world_pos:Vector2, button:MouseButton)
signal map_dragged(world_pos:Vector2)   # mouse moved while the left button is held
signal map_released(world_pos:Vector2)  # left button released
signal cell_hovered(cell:Vector2i)

const TILE_PX:float = 32.0
const INSTANCE_PX:float = 16.0 # drawn size of object / mob graphics

enum FloorMode {TEXTURES, HEIGHTS, PLAIN}

const COLOR_SOLID := Color(0.08, 0.08, 0.1)
const COLOR_OPEN := Color(0.45, 0.42, 0.38)
const COLOR_WALL := Color(0.85, 0.85, 0.9)
const COLOR_GRID := Color(1, 1, 1, 0.08)
const COLOR_DOOR := Color(0.75, 0.45, 0.15)
const COLOR_SLOPE := Color(1, 1, 1, 0.6)
const COLOR_NO_MAGIC := Color(0.6, 0.2, 0.9, 0.35)
const COLOR_SELECT := Color(1, 1, 0)
const COLOR_SELECT_INSTANCE := Color(0, 1, 1)
const COLOR_MOB := Color(1, 0.2, 0.2)
const LOW_HEIGHT_COLOR := Color(0.1, 0.2, 0.45)
const HIGH_HEIGHT_COLOR := Color(0.95, 0.85, 0.5)

var level:AbyssmalLevel = null:
	set(val):
		level = val
		queue_redraw()
var floor_textures:Dictionary = {} # F32.TR texture id -> indexed Texture2D (palette index in R, see IndexedImage), null if missing
var palette_texture:Texture2D = null: # palette used by the floor shader
	set(val):
		palette_texture = val
		if _floor_layer: (_floor_layer.material as ShaderMaterial).set_shader_parameter("palette_texture", val)
		queue_redraw()
var image_lookup:Callable = Callable() # OBJECTS.GR image index -> Texture2D (or null), used to draw instances
var floor_mode:FloorMode = FloorMode.TEXTURES:
	set(val):
		floor_mode = val
		queue_redraw()
var show_objects:bool = true:
	set(val):
		show_objects = val
		queue_redraw()
var show_mobs:bool = true:
	set(val):
		show_mobs = val
		queue_redraw()
var show_grid:bool = true:
	set(val):
		show_grid = val
		queue_redraw()
var show_no_magic:bool = false:
	set(val):
		show_no_magic = val
		queue_redraw()
var selected_cell:Vector2i = Vector2i(-1, -1):
	set(val):
		selected_cell = val
		queue_redraw()
var selected_instance:AbyssmalInstance = null:
	set(val):
		selected_instance = val
		queue_redraw()

var _hover_cell:Vector2i = Vector2i(-1, -1)
# floors are drawn by a child layer with the palette rotation shader (animated water / lava), behind
# the walls and instances drawn here. Both layers are drawn behind this node, background first.
var _background:Node2D = null
var _floor_layer:Node2D = null

const FLOOR_SHADER:Shader = preload("res://shaders/palette_rotation_uw1.gdshader")

func _ready():
	_background = Node2D.new()
	_background.show_behind_parent = true
	_background.draw.connect(_draw_background)
	add_child(_background)
	_floor_layer = Node2D.new()
	_floor_layer.show_behind_parent = true
	var floor_material:ShaderMaterial = ShaderMaterial.new()
	floor_material.shader = FLOOR_SHADER
	floor_material.set_shader_parameter("palette_index", 0)
	floor_material.set_shader_parameter("has_aux_palette", false)
	floor_material.set_shader_parameter("has_mapper", false)
	floor_material.set_shader_parameter("palette_texture", palette_texture)
	_floor_layer.material = floor_material
	_floor_layer.draw.connect(_draw_textured_floors)
	add_child(_floor_layer)

func _floor_texture_for(cell:AbyssmalCell) -> Texture2D:
	if floor_mode != FloorMode.TEXTURES or palette_texture == null: return null
	return floor_textures.get(cell.floor_texture)

func _draw_background():
	_background.draw_rect(Rect2(Vector2.ZERO, map_px()), COLOR_SOLID)

# indexed floor textures through the palette shader
func _draw_textured_floors():
	if level == null: return
	for y in range(map_size().y):
		for x in range(map_size().x):
			var cell:AbyssmalCell = level.get_cell(x, y)
			if cell.is_solid(): continue
			var tex:Texture2D = _floor_texture_for(cell)
			if tex == null: continue
			var r:Rect2 = cell_rect(x, y)
			var poly:PackedVector2Array = open_polygon(cell.type, r)
			var uvs := PackedVector2Array()
			for p in poly: uvs.append((p - r.position) / TILE_PX)
			_floor_layer.draw_colored_polygon(poly, Color.WHITE, uvs, tex)
var _dragging:bool = false

func map_size() -> Vector2i:
	return level.size if level else AbyssmalLevel.DEFAULT_SIZE

func map_px() -> Vector2:
	return Vector2(map_size()) * TILE_PX

func cell_rect(x:int, y:int) -> Rect2:
	return Rect2(x * TILE_PX, (map_size().y - 1 - y) * TILE_PX, TILE_PX, TILE_PX)

func world_to_cell(pos:Vector2) -> Vector2i:
	var x:int = floori(pos.x / TILE_PX)
	var y:int = map_size().y - 1 - floori(pos.y / TILE_PX)
	if x < 0 or y < 0 or x >= map_size().x or y >= map_size().y: return Vector2i(-1, -1)
	return Vector2i(x, y)

# instance position (tile units, y north) to world pixels
func instance_world_pos(instance:AbyssmalInstance) -> Vector2:
	return Vector2(instance.position.x * TILE_PX, (map_size().y - instance.position.y) * TILE_PX)

# world pixels to tile units (x east, y north)
func world_to_tile_units(pos:Vector2) -> Vector2:
	return Vector2(pos.x / TILE_PX, map_size().y - pos.y / TILE_PX)

static func object_color(obj:AbyssmalObjectInstance) -> Color:
	if obj.definition == null: return Color(1, 1, 1)
	match obj.definition.category:
		AbyssmalObject.Category.DOOR: return COLOR_DOOR
		AbyssmalObject.Category.TRAP, AbyssmalObject.Category.TRIGGER: return Color(1, 0.3, 1)
		AbyssmalObject.Category.SWITCH: return Color(0.3, 1, 0.3)
		AbyssmalObject.Category.DECAL, AbyssmalObject.Category.FURNITURE, AbyssmalObject.Category.SCENERY: return Color(0.6, 0.6, 0.6)
		AbyssmalObject.Category.ANIMATED: return Color(0.3, 0.8, 1)
		AbyssmalObject.Category.WEAPON, AbyssmalObject.Category.ARMOUR: return Color(0.4, 0.6, 1)
		_: return Color(1, 0.9, 0.3)

static func instance_color(instance:AbyssmalInstance) -> Color:
	if instance is AbyssmalMobInstance: return COLOR_MOB
	return object_color(instance as AbyssmalObjectInstance)

# corners of the open part of a cell, counter clockwise on screen
static func open_polygon(type:AbyssmalCell.CellType, r:Rect2) -> PackedVector2Array:
	var nw:Vector2 = r.position
	var ne:Vector2 = Vector2(r.end.x, r.position.y)
	var se:Vector2 = r.end
	var sw:Vector2 = Vector2(r.position.x, r.end.y)
	match type:
		AbyssmalCell.CellType.SOLID: return PackedVector2Array()
		AbyssmalCell.CellType.DIAG_SE: return PackedVector2Array([ne, se, sw])
		AbyssmalCell.CellType.DIAG_SW: return PackedVector2Array([nw, sw, se])
		AbyssmalCell.CellType.DIAG_NE: return PackedVector2Array([nw, ne, se])
		AbyssmalCell.CellType.DIAG_NW: return PackedVector2Array([ne, nw, sw])
		_: return PackedVector2Array([nw, ne, se, sw])

func _is_solid(x:int, y:int) -> bool:
	var c:AbyssmalCell = level.get_cell(x, y)
	return c == null or c.is_solid()

func _unhandled_input(event:InputEvent):
	if level == null: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos:Vector2 = get_global_mouse_position()
		if event.pressed:
			if world_to_cell(pos).x >= 0:
				_dragging = true
				map_pressed.emit(pos, event.button_index)
				get_viewport().set_input_as_handled()
		elif _dragging:
			_dragging = false
			map_released.emit(pos)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var pos:Vector2 = get_global_mouse_position()
		var c:Vector2i = world_to_cell(pos)
		if c != _hover_cell:
			_hover_cell = c
			cell_hovered.emit(c)
		if _dragging: map_dragged.emit(pos)

func _instance_texture(instance:AbyssmalInstance) -> Texture2D:
	if !image_lookup.is_valid(): return null
	var definition:AbyssmalDefinition = null
	if instance is AbyssmalMobInstance: definition = (instance as AbyssmalMobInstance).definition
	else: definition = (instance as AbyssmalObjectInstance).definition
	if definition == null: return null
	return image_lookup.call(definition.image_index)

# graphic centred on the instance position (half transparent when invisible), a dot when it has no graphic
func _draw_instance(instance:AbyssmalInstance, dot_radius:float, color:Color):
	var p:Vector2 = instance_world_pos(instance)
	var tex:Texture2D = _instance_texture(instance)
	if tex:
		var tex_size:Vector2 = tex.get_size()
		var scale_factor:float = INSTANCE_PX / maxf(tex_size.x, tex_size.y)
		var draw_size:Vector2 = tex_size * scale_factor
		draw_texture_rect(tex, Rect2(p - draw_size / 2.0, draw_size), false, Color(1, 1, 1, 0.5) if instance.invisible else Color.WHITE)
	else:
		draw_circle(p, dot_radius, color)

func _draw():
	if _background: _background.queue_redraw()
	if _floor_layer: _floor_layer.queue_redraw()
	if level == null: return
	var font:Font = ThemeDB.fallback_font
	var w:int = map_size().x
	var h:int = map_size().y

	# untextured floors (heights / plain mode, missing textures) and overlays; textured floors are in _floor_layer
	for y in range(h):
		for x in range(w):
			var cell:AbyssmalCell = level.get_cell(x, y)
			if cell.is_solid(): continue
			var r:Rect2 = cell_rect(x, y)
			var poly:PackedVector2Array = open_polygon(cell.type, r)
			var color:Color = COLOR_OPEN
			if floor_mode == FloorMode.HEIGHTS:
				color = LOW_HEIGHT_COLOR.lerp(HIGH_HEIGHT_COLOR, cell.floor_height / float(AbyssmalCell.MAX_FLOOR_HEIGHT))
			if _floor_texture_for(cell) == null: draw_colored_polygon(poly, color)
			if show_no_magic and cell.has_flag(AbyssmalCell.Flag.NO_MAGIC):
				draw_colored_polygon(poly, COLOR_NO_MAGIC)

	# grid
	if show_grid:
		for i in range(w + 1):
			draw_line(Vector2(i * TILE_PX, 0), Vector2(i * TILE_PX, h * TILE_PX), COLOR_GRID, 1.0)
		for i in range(h + 1):
			draw_line(Vector2(0, i * TILE_PX), Vector2(w * TILE_PX, i * TILE_PX), COLOR_GRID, 1.0)

	# walls, slopes, doorways
	for y in range(h):
		for x in range(w):
			var cell:AbyssmalCell = level.get_cell(x, y)
			if cell.is_solid(): continue
			var r:Rect2 = cell_rect(x, y)
			var nw:Vector2 = r.position
			var ne:Vector2 = Vector2(r.end.x, r.position.y)
			var se:Vector2 = r.end
			var sw:Vector2 = Vector2(r.position.x, r.end.y)
			match cell.type:
				AbyssmalCell.CellType.DIAG_SE, AbyssmalCell.CellType.DIAG_NW: draw_line(ne, sw, COLOR_WALL, 2.0)
				AbyssmalCell.CellType.DIAG_SW, AbyssmalCell.CellType.DIAG_NE: draw_line(nw, se, COLOR_WALL, 2.0)
			var poly:PackedVector2Array = open_polygon(cell.type, r)
			if _is_solid(x, y + 1) and poly.has(nw) and poly.has(ne): draw_line(nw, ne, COLOR_WALL, 2.0)
			if _is_solid(x, y - 1) and poly.has(sw) and poly.has(se): draw_line(sw, se, COLOR_WALL, 2.0)
			if _is_solid(x - 1, y) and poly.has(nw) and poly.has(sw): draw_line(nw, sw, COLOR_WALL, 2.0)
			if _is_solid(x + 1, y) and poly.has(ne) and poly.has(se): draw_line(ne, se, COLOR_WALL, 2.0)
			# slope arrow points uphill
			var dir:Vector2 = Vector2.ZERO
			match cell.type:
				AbyssmalCell.CellType.SLOPE_N: dir = Vector2.UP
				AbyssmalCell.CellType.SLOPE_S: dir = Vector2.DOWN
				AbyssmalCell.CellType.SLOPE_E: dir = Vector2.RIGHT
				AbyssmalCell.CellType.SLOPE_W: dir = Vector2.LEFT
			if dir != Vector2.ZERO:
				var c:Vector2 = r.get_center()
				var tip:Vector2 = c + dir * TILE_PX * 0.35
				draw_line(c - dir * TILE_PX * 0.35, tip, COLOR_SLOPE, 2.0)
				draw_line(tip, tip - dir.rotated(0.6) * TILE_PX * 0.18, COLOR_SLOPE, 2.0)
				draw_line(tip, tip - dir.rotated(-0.6) * TILE_PX * 0.18, COLOR_SLOPE, 2.0)
			if cell.has_flag(AbyssmalCell.Flag.DOORWAY):
				draw_rect(r.grow(-TILE_PX * 0.3), COLOR_DOOR, false, 2.0)
			if floor_mode == FloorMode.HEIGHTS:
				draw_string(font, r.position + Vector2(2, 10), str(cell.floor_height), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0, 0, 0, 0.7))

	# instances in the world
	if show_objects:
		for obj in level.objects:
			if obj.is_in_world(): _draw_instance(obj, 2.5, object_color(obj))
	if show_mobs:
		for mob in level.mobs:
			if !mob.is_in_world(): continue
			_draw_instance(mob, 3.5, COLOR_MOB)
			# heading 0 = north, steps of 45 degrees clockwise
			var p:Vector2 = instance_world_pos(mob)
			draw_line(p, p + Vector2.UP.rotated(mob.heading * PI / 4.0) * INSTANCE_PX * 0.75, COLOR_MOB, 1.5)

	# selection
	if selected_cell.x >= 0:
		draw_rect(cell_rect(selected_cell.x, selected_cell.y), COLOR_SELECT, false, 2.0)
	if selected_instance and selected_instance.is_in_world():
		draw_arc(instance_world_pos(selected_instance), INSTANCE_PX * 0.7, 0, TAU, 24, COLOR_SELECT_INSTANCE, 1.5)
