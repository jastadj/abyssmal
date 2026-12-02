extends Node2D

# Top down drawing of a Level: tiles, walls, doors, slopes and objects.
# World units: one tile is TILE_PX pixels. Tile (0, 0) is the south west corner, drawn at the bottom left,
# so tile (x, y) covers world rect (x * TILE_PX, (MAP_SIZE - 1 - y) * TILE_PX, TILE_PX, TILE_PX).

signal tile_clicked(tile:Vector2i)
signal tile_hovered(tile:Vector2i)

const TILE_PX:float = 32.0
const MAP_PX:float = Level.MAP_SIZE * TILE_PX

enum FloorMode {TEXTURES, HEIGHTS, PLAIN}

const COLOR_SOLID := Color(0.08, 0.08, 0.1)
const COLOR_OPEN := Color(0.45, 0.42, 0.38)
const COLOR_WALL := Color(0.85, 0.85, 0.9)
const COLOR_GRID := Color(1, 1, 1, 0.08)
const COLOR_DOOR := Color(0.75, 0.45, 0.15)
const COLOR_SLOPE := Color(1, 1, 1, 0.6)
const COLOR_NO_MAGIC := Color(0.6, 0.2, 0.9, 0.35)
const COLOR_SELECT := Color(1, 1, 0)
const COLOR_SELECT_OBJECT := Color(0, 1, 1)
const LOW_HEIGHT_COLOR := Color(0.1, 0.2, 0.45)
const HIGH_HEIGHT_COLOR := Color(0.95, 0.85, 0.5)

var level:Level = null:
	set(val):
		level = val
		queue_redraw()
var floor_textures:Array = [] # ImageTexture (RGBA) per level floor texture slot, null if missing
var floor_mode:FloorMode = FloorMode.TEXTURES:
	set(val):
		floor_mode = val
		queue_redraw()
var show_objects:bool = true:
	set(val):
		show_objects = val
		queue_redraw()
var show_grid:bool = true:
	set(val):
		show_grid = val
		queue_redraw()
var show_no_magic:bool = false:
	set(val):
		show_no_magic = val
		queue_redraw()
var selected_tile:Vector2i = Vector2i(-1, -1):
	set(val):
		selected_tile = val
		queue_redraw()
var selected_object:int = -1:
	set(val):
		selected_object = val
		queue_redraw()

var _hover_tile:Vector2i = Vector2i(-1, -1)

static func tile_rect(x:int, y:int) -> Rect2:
	return Rect2(x * TILE_PX, (Level.MAP_SIZE - 1 - y) * TILE_PX, TILE_PX, TILE_PX)

static func world_to_tile(pos:Vector2) -> Vector2i:
	var x:int = floori(pos.x / TILE_PX)
	var y:int = Level.MAP_SIZE - 1 - floori(pos.y / TILE_PX)
	if x < 0 or y < 0 or x >= Level.MAP_SIZE or y >= Level.MAP_SIZE: return Vector2i(-1, -1)
	return Vector2i(x, y)

# world position of an object (in tile position 0..7 on both axes, y up)
static func object_world_pos(obj:Level.LevelObject) -> Vector2:
	var r:Rect2 = tile_rect(obj.tile.x, obj.tile.y)
	return Vector2(r.position.x + (obj.position.x + 0.5) / 8.0 * TILE_PX, r.end.y - (obj.position.y + 0.5) / 8.0 * TILE_PX)

static func object_color(obj:Level.LevelObject) -> Color:
	match obj.group:
		Level.ObjectGroup.NPC: return Color(1, 0.2, 0.2)
		Level.ObjectGroup.DOOR: return COLOR_DOOR
		Level.ObjectGroup.TRAP, Level.ObjectGroup.TRIGGER: return Color(1, 0.3, 1)
		Level.ObjectGroup.SWITCH: return Color(0.3, 1, 0.3)
		Level.ObjectGroup.DECAL, Level.ObjectGroup.FURNITURE, Level.ObjectGroup.SCENERY: return Color(0.6, 0.6, 0.6)
		Level.ObjectGroup.ANIMATED: return Color(0.3, 0.8, 1)
		Level.ObjectGroup.WEAPON, Level.ObjectGroup.ARMOUR: return Color(0.4, 0.6, 1)
		_: return Color(1, 0.9, 0.3)

# corners of the open part of a tile, counter clockwise on screen
static func open_polygon(type:Level.TileType, r:Rect2) -> PackedVector2Array:
	var nw:Vector2 = r.position
	var ne:Vector2 = Vector2(r.end.x, r.position.y)
	var se:Vector2 = r.end
	var sw:Vector2 = Vector2(r.position.x, r.end.y)
	match type:
		Level.TileType.SOLID: return PackedVector2Array()
		Level.TileType.DIAG_SE: return PackedVector2Array([ne, se, sw])
		Level.TileType.DIAG_SW: return PackedVector2Array([nw, sw, se])
		Level.TileType.DIAG_NE: return PackedVector2Array([nw, ne, se])
		Level.TileType.DIAG_NW: return PackedVector2Array([ne, nw, sw])
		_: return PackedVector2Array([nw, ne, se, sw])

func _is_solid(x:int, y:int) -> bool:
	var t:Level.Tile = level.get_tile(x, y)
	return t == null or t.type == Level.TileType.SOLID

func _unhandled_input(event:InputEvent):
	if level == null: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var t:Vector2i = world_to_tile(get_global_mouse_position())
		if t.x >= 0:
			tile_clicked.emit(t)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var t:Vector2i = world_to_tile(get_global_mouse_position())
		if t != _hover_tile:
			_hover_tile = t
			tile_hovered.emit(t)

func _draw():
	draw_rect(Rect2(0, 0, MAP_PX, MAP_PX), COLOR_SOLID)
	if level == null: return
	var font:Font = ThemeDB.fallback_font

	# floors
	for y in range(Level.MAP_SIZE):
		for x in range(Level.MAP_SIZE):
			var tile:Level.Tile = level.get_tile(x, y)
			if tile.type == Level.TileType.SOLID: continue
			var r:Rect2 = tile_rect(x, y)
			var poly:PackedVector2Array = open_polygon(tile.type, r)
			var color:Color = COLOR_OPEN
			if floor_mode == FloorMode.HEIGHTS:
				color = LOW_HEIGHT_COLOR.lerp(HIGH_HEIGHT_COLOR, tile.floor_height / 15.0)
			var tex:Texture2D = null
			if floor_mode == FloorMode.TEXTURES and tile.floor_texture < floor_textures.size():
				tex = floor_textures[tile.floor_texture]
			if tex:
				var uvs := PackedVector2Array()
				for p in poly: uvs.append((p - r.position) / TILE_PX)
				draw_colored_polygon(poly, Color.WHITE, uvs, tex)
			else:
				draw_colored_polygon(poly, color)
			if show_no_magic and tile.no_magic:
				draw_colored_polygon(poly, COLOR_NO_MAGIC)

	# grid
	if show_grid:
		for i in range(Level.MAP_SIZE + 1):
			draw_line(Vector2(i * TILE_PX, 0), Vector2(i * TILE_PX, MAP_PX), COLOR_GRID, 1.0)
			draw_line(Vector2(0, i * TILE_PX), Vector2(MAP_PX, i * TILE_PX), COLOR_GRID, 1.0)

	# walls, slopes, doors
	for y in range(Level.MAP_SIZE):
		for x in range(Level.MAP_SIZE):
			var tile:Level.Tile = level.get_tile(x, y)
			if tile.type == Level.TileType.SOLID: continue
			var r:Rect2 = tile_rect(x, y)
			var nw:Vector2 = r.position
			var ne:Vector2 = Vector2(r.end.x, r.position.y)
			var se:Vector2 = r.end
			var sw:Vector2 = Vector2(r.position.x, r.end.y)
			match tile.type:
				Level.TileType.DIAG_SE, Level.TileType.DIAG_NW: draw_line(ne, sw, COLOR_WALL, 2.0)
				Level.TileType.DIAG_SW, Level.TileType.DIAG_NE: draw_line(nw, se, COLOR_WALL, 2.0)
			# straight edges that are wall faces: the edge is part of this tile's open area and the neighbour is solid
			var poly:PackedVector2Array = open_polygon(tile.type, r)
			if _is_solid(x, y + 1) and poly.has(nw) and poly.has(ne): draw_line(nw, ne, COLOR_WALL, 2.0)
			if _is_solid(x, y - 1) and poly.has(sw) and poly.has(se): draw_line(sw, se, COLOR_WALL, 2.0)
			if _is_solid(x - 1, y) and poly.has(nw) and poly.has(sw): draw_line(nw, sw, COLOR_WALL, 2.0)
			if _is_solid(x + 1, y) and poly.has(ne) and poly.has(se): draw_line(ne, se, COLOR_WALL, 2.0)
			# slope arrow points uphill
			var dir:Vector2 = Vector2.ZERO
			match tile.type:
				Level.TileType.SLOPE_N: dir = Vector2.UP
				Level.TileType.SLOPE_S: dir = Vector2.DOWN
				Level.TileType.SLOPE_E: dir = Vector2.RIGHT
				Level.TileType.SLOPE_W: dir = Vector2.LEFT
			if dir != Vector2.ZERO:
				var c:Vector2 = r.get_center()
				var tip:Vector2 = c + dir * TILE_PX * 0.35
				draw_line(c - dir * TILE_PX * 0.35, tip, COLOR_SLOPE, 2.0)
				draw_line(tip, tip - dir.rotated(0.6) * TILE_PX * 0.18, COLOR_SLOPE, 2.0)
				draw_line(tip, tip - dir.rotated(-0.6) * TILE_PX * 0.18, COLOR_SLOPE, 2.0)
			if tile.has_door:
				draw_rect(r.grow(-TILE_PX * 0.3), COLOR_DOOR, false, 2.0)
			if floor_mode == FloorMode.HEIGHTS:
				draw_string(font, r.position + Vector2(2, 10), str(tile.floor_height), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0, 0, 0, 0.7))

	# objects on the map
	if show_objects:
		for obj in level.objects:
			if !obj.in_use or obj.tile.x < 0: continue
			var p:Vector2 = object_world_pos(obj)
			var color:Color = object_color(obj)
			var radius:float = 3.5 if obj.group == Level.ObjectGroup.NPC else 2.5
			draw_circle(p, radius, color)
			if obj.group == Level.ObjectGroup.NPC:
				# heading 0 = north, steps of 45 degrees clockwise
				var dir:Vector2 = Vector2.UP.rotated(obj.heading * PI / 4.0)
				draw_line(p, p + dir * 7.0, color, 1.5)

	# selection
	if selected_tile.x >= 0:
		draw_rect(tile_rect(selected_tile.x, selected_tile.y), COLOR_SELECT, false, 2.0)
	if selected_object > 0 and selected_object < level.objects.size():
		var obj:Level.LevelObject = level.objects[selected_object]
		if obj.tile.x >= 0:
			draw_arc(object_world_pos(obj), 6.0, 0, TAU, 16, COLOR_SELECT_OBJECT, 1.5)
