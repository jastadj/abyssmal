extends PanelContainer

# Level viewer / editor.
# Top down map of a level (left mouse selects a tile, right mouse drags, wheel zooms).
# The inspector on the right shows the selected tile, the objects in it (with their linked
# objects as children) and the selected object. Edits change the loaded Level in memory only,
# nothing is written back to LEV.ARK yet. Chain links (first object, next) are read only.

const FLOOR_TEXTURE_FILE:String = "DATA/F32.TR"
const LevelMapView = preload("res://editors/level_map_view.gd")

var palette:Palette = null
var textures:Array[ImageArchive] = [] # gamedef textures, F32.TR is used for the floors

var levels:Array[Level] = []:
	set(val):
		levels = val
		if is_inside_tree():
			_build_level_list()

var level_index:int = 0
var level:Level = null
var selected_tile:Vector2i = Vector2i(-1, -1)
var selected_object:int = -1

var _floor_texture_cache:Dictionary = {} # F32.TR index -> ImageTexture (RGBA)
var _updating_ui:bool = false # true while the inspector is being filled, so value signals are ignored

func _ready():
	%OptionButtonFloor.clear()
	%OptionButtonFloor.add_item("Textures")
	%OptionButtonFloor.add_item("Heights")
	%OptionButtonFloor.add_item("Plain")
	%MapView.tile_clicked.connect(_select_tile)
	%MapView.tile_hovered.connect(_on_tile_hovered)
	%TreeObjects.item_selected.connect(_on_tree_object_selected)
	%Camera2D.min_zoom = 0.1
	%Camera2D.position = Vector2(LevelMapView.MAP_PX / 2.0, LevelMapView.MAP_PX / 2.0)
	%Camera2D.zoom = Vector2(0.4, 0.4)
	levels = levels

#region level

func _build_level_list():
	%OptionButtonLevel.clear()
	for l in levels:
		%OptionButtonLevel.add_item(str("Level ", l.level_number + 1))
	_select_level(clampi(level_index, 0, maxi(levels.size() - 1, 0)))

func _select_level(index:int):
	level_index = index
	level = levels[index] if index >= 0 and index < levels.size() else null
	if %OptionButtonLevel.item_count > 0: %OptionButtonLevel.select(index)
	%MapView.floor_textures = _build_floor_textures()
	%MapView.level = level
	selected_object = -1
	_select_tile(Vector2i(-1, -1))
	_update_level_info()

func _update_level_info():
	if level == null:
		%LabelInfo.text = "No levels loaded"
		return
	var used:int = 0
	var npcs:int = 0
	for obj in level.objects:
		if !obj.in_use: continue
		used += 1
		if obj.group == Level.ObjectGroup.NPC: npcs += 1
	%LabelInfo.text = "Level %d: %d objects in use (%d NPCs), %d active NPCs, %d animation overlays, ceiling F32 %d" % [
		level.level_number + 1, used, npcs, level.active_mobiles.size(), level.anim_overlays.size(), level.ceiling_texture]

# RGBA textures for the level's floor texture slots, from F32.TR and palette 0
func _build_floor_textures() -> Array:
	var result:Array = []
	if level == null or palette == null or palette.palettes.is_empty(): return result
	var archive:ImageArchive = null
	for a in textures:
		if a.archive_name == FLOOR_TEXTURE_FILE:
			archive = a
			break
	if archive == null: return result
	for tex_index in level.floor_textures:
		if !_floor_texture_cache.has(tex_index):
			_floor_texture_cache[tex_index] = _make_rgba_texture(archive.images[tex_index] if tex_index < archive.images.size() else null)
		result.append(_floor_texture_cache[tex_index])
	return result

func _make_rgba_texture(img:IndexedImage) -> ImageTexture:
	if img == null or img.dims.x <= 0 or img.dims.y <= 0: return null
	var colors:Array = palette.palettes[img.palette_index if img.palette_index < palette.palettes.size() else 0]
	var bytes := PackedByteArray()
	bytes.resize(img.dims.x * img.dims.y * 4)
	for i in range(mini(img.data.size(), img.dims.x * img.dims.y)):
		var c:Color = colors[img.data[i]]
		bytes[i * 4] = c.r8
		bytes[i * 4 + 1] = c.g8
		bytes[i * 4 + 2] = c.b8
		bytes[i * 4 + 3] = 255
	return ImageTexture.create_from_image(Image.create_from_data(img.dims.x, img.dims.y, false, Image.FORMAT_RGBA8, bytes))

#endregion

#region selection

func _select_tile(t:Vector2i):
	selected_tile = t
	%MapView.selected_tile = t
	_build_tile_inspector()
	_build_object_tree()
	var first:int = -1
	if level and t.x >= 0:
		var objs:Array[Level.LevelObject] = level.get_tile_objects(t.x, t.y)
		if !objs.is_empty(): first = objs[0].index
	_select_object(first)

func _select_object(index:int):
	selected_object = index
	%MapView.selected_object = index
	_build_object_inspector()

func _on_tile_hovered(t:Vector2i):
	if level == null or t.x < 0:
		%LabelHover.text = ""
		return
	var tile:Level.Tile = level.get_tile(t.x, t.y)
	%LabelHover.text = "Tile %d,%d  %s  height %d  floor %d  wall %d%s%s  objects %d" % [
		t.x, t.y, Level.TileType.keys()[tile.type], tile.floor_height, tile.floor_texture, tile.wall_texture,
		"  door" if tile.has_door else "", "  no magic" if tile.no_magic else "",
		level.get_tile_objects(t.x, t.y).size()]

func _on_tree_object_selected():
	var item:TreeItem = %TreeObjects.get_selected()
	if item: _select_object(item.get_metadata(0))

#endregion

#region inspector helpers

func _clear(container:Node):
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func _add_label(grid:GridContainer, text:String):
	var label := Label.new()
	label.text = text
	grid.add_child(label)

func _add_value(grid:GridContainer, label_text:String, value:String):
	_add_label(grid, label_text)
	_add_label(grid, value)

func _add_spin(grid:GridContainer, label_text:String, value:int, min_value:int, max_value:int, on_change:Callable):
	_add_label(grid, label_text)
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.value = value
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(func(v:float):
		if _updating_ui: return
		on_change.call(int(v)))
	grid.add_child(spin)

func _add_check(grid:GridContainer, label_text:String, value:bool, on_change:Callable):
	_add_label(grid, label_text)
	var check := CheckBox.new()
	check.button_pressed = value
	check.toggled.connect(func(v:bool):
		if _updating_ui: return
		on_change.call(v))
	grid.add_child(check)

func _add_option(grid:GridContainer, label_text:String, items:Array, value:int, on_change:Callable):
	_add_label(grid, label_text)
	var option := OptionButton.new()
	for item in items: option.add_item(str(item))
	option.select(value)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.item_selected.connect(func(v:int):
		if _updating_ui: return
		on_change.call(v))
	grid.add_child(option)

func _redraw_map():
	%MapView.queue_redraw()

static func _object_label(obj:Level.LevelObject) -> String:
	var text:String = "#%d  0x%03x  %s" % [obj.index, obj.item_id, Level.ObjectGroup.keys()[obj.group].capitalize()]
	if obj.is_quantity and obj.quantity > 1: text += str("  x", obj.quantity)
	if obj.invisible: text += "  (invisible)"
	return text

#endregion

#region tile inspector

func _build_tile_inspector():
	_updating_ui = true
	var grid:GridContainer = %GridTile
	_clear(grid)
	if level == null or selected_tile.x < 0:
		%LabelTile.text = "Tile: none selected"
		_updating_ui = false
		return
	var tile:Level.Tile = level.get_tile(selected_tile.x, selected_tile.y)
	%LabelTile.text = "Tile %d,%d" % [selected_tile.x, selected_tile.y]
	var type_names:Array = []
	for n in Level.TileType.keys(): type_names.append(n.capitalize())
	_add_option(grid, "Type", type_names, tile.type, func(v:int):
		tile.type = v as Level.TileType
		_redraw_map())
	_add_spin(grid, "Floor height", tile.floor_height, 0, 15, func(v:int):
		tile.floor_height = v
		_redraw_map())
	_add_spin(grid, "Floor texture", tile.floor_texture, 0, Level.FLOOR_TEXTURE_COUNT - 1, func(v:int):
		tile.floor_texture = v
		_redraw_map()
		_build_tile_inspector.call_deferred())
	_add_value(grid, "  F32.TR index", str(level.floor_textures[tile.floor_texture]) if tile.floor_texture < level.floor_textures.size() else "?")
	_add_spin(grid, "Wall texture", tile.wall_texture, 0, Level.WALL_TEXTURE_COUNT - 1, func(v:int):
		tile.wall_texture = v
		_build_tile_inspector.call_deferred())
	_add_value(grid, "  W64.TR index", str(level.wall_textures[tile.wall_texture]) if tile.wall_texture < level.wall_textures.size() else "?")
	_add_check(grid, "Door", tile.has_door, func(v:bool):
		tile.has_door = v
		_redraw_map())
	_add_check(grid, "No magic", tile.no_magic, func(v:bool):
		tile.no_magic = v
		_redraw_map())
	_add_check(grid, "Special light (bit 8)", tile.special_light, func(v:bool): tile.special_light = v)
	_add_check(grid, "Unknown bit 9", tile.unknown_bit9, func(v:bool): tile.unknown_bit9 = v)
	_add_value(grid, "First object", str(tile.first_object))
	_updating_ui = false

#endregion

#region object tree

func _build_object_tree():
	var tree:Tree = %TreeObjects
	tree.clear()
	if level == null or selected_tile.x < 0: return
	var root:TreeItem = tree.create_item()
	var visited:Dictionary = {}
	for obj in level.get_tile_objects(selected_tile.x, selected_tile.y):
		_add_tree_object(tree, root, obj, visited)

func _add_tree_object(tree:Tree, parent:TreeItem, obj:Level.LevelObject, visited:Dictionary):
	if visited.has(obj.index): return
	visited[obj.index] = true
	var item:TreeItem = tree.create_item(parent)
	item.set_text(0, _object_label(obj))
	item.set_metadata(0, obj.index)
	item.set_custom_color(0, LevelMapView.object_color(obj))
	for child in level.get_linked_objects(obj):
		_add_tree_object(tree, item, child, visited)

#endregion

#region object inspector

func _build_object_inspector():
	_updating_ui = true
	var grid:GridContainer = %GridObject
	_clear(grid)
	if level == null or selected_object <= 0 or selected_object >= level.objects.size():
		%LabelObject.text = "Object: none selected"
		_updating_ui = false
		return
	var obj:Level.LevelObject = level.objects[selected_object]
	%LabelObject.text = "Object #%d (%s)" % [obj.index, "mobile" if obj.is_mobile else "static"]
	var refresh:Callable = func():
		_redraw_map()
		var item:TreeItem = %TreeObjects.get_selected()
		if item and item.get_metadata(0) == obj.index: item.set_text(0, _object_label(obj))
	_add_spin(grid, "Item id", obj.item_id, 0, 511, func(v:int):
		obj.item_id = v
		refresh.call()
		_build_object_inspector.call_deferred())
	_add_value(grid, "  Group", Level.ObjectGroup.keys()[obj.group].capitalize())
	_add_value(grid, "  Class / subclass", "%d / %d" % [obj.object_class, obj.object_subclass])
	_add_spin(grid, "Flags (bits 9-11)", obj.flags, 0, 7, func(v:int): obj.flags = v)
	_add_check(grid, "Enchanted", obj.enchanted, func(v:bool): obj.enchanted = v)
	_add_check(grid, "Door dir", obj.door_dir, func(v:bool): obj.door_dir = v)
	_add_check(grid, "Invisible", obj.invisible, func(v:bool):
		obj.invisible = v
		refresh.call())
	_add_spin(grid, "X in tile", obj.position.x, 0, 7, func(v:int):
		obj.position.x = v
		refresh.call())
	_add_spin(grid, "Y in tile", obj.position.y, 0, 7, func(v:int):
		obj.position.y = v
		refresh.call())
	_add_spin(grid, "Z", obj.position.z, 0, 127, func(v:int): obj.position.z = v)
	_add_spin(grid, "Heading", obj.heading, 0, 7, func(v:int):
		obj.heading = v
		refresh.call())
	_add_spin(grid, "Quality", obj.quality, 0, 63, func(v:int): obj.quality = v)
	_add_spin(grid, "Owner", obj.owner, 0, 63, func(v:int): obj.owner = v)
	_add_check(grid, "Is quantity", obj.is_quantity, func(v:bool):
		obj.is_quantity = v
		refresh.call()
		_build_object_inspector.call_deferred())
	_add_spin(grid, "Link (raw)", obj.link, 0, 1023, func(v:int):
		obj.link = v
		refresh.call()
		_build_object_inspector.call_deferred())
	if obj.is_quantity:
		if obj.special_property >= 0: _add_value(grid, "  Special property", str(obj.special_property))
		else: _add_value(grid, "  Quantity", str(obj.quantity))
	else:
		_add_value(grid, "  Special link", str(obj.special_link))
	_add_value(grid, "Next", str(obj.next))
	_add_value(grid, "Tile", "%d,%d" % [obj.tile.x, obj.tile.y] if obj.tile.x >= 0 else "not on map")
	_add_value(grid, "Parent", str(obj.parent) if obj.parent >= 0 else "none")
	_add_value(grid, "In use", str(obj.in_use))
	if obj.npc:
		var npc:Level.NpcInfo = obj.npc
		_add_label(grid, "NPC")
		_add_label(grid, "")
		_add_spin(grid, "HP", npc.hp, 0, 255, func(v:int): npc.hp = v)
		_add_spin(grid, "Goal", npc.goal, 0, 15, func(v:int): npc.goal = v)
		_add_spin(grid, "Goal target", npc.goal_target, 0, 255, func(v:int): npc.goal_target = v)
		_add_spin(grid, "Level", npc.level, 0, 15, func(v:int): npc.level = v)
		_add_option(grid, "Attitude", ["0 Hostile", "1 Upset", "2 Mellow", "3 Friendly"], npc.attitude, func(v:int): npc.attitude = v)
		_add_check(grid, "Talked to", npc.talked_to, func(v:bool): npc.talked_to = v)
		_add_spin(grid, "Home X", npc.home.x, 0, 63, func(v:int): npc.home.x = v)
		_add_spin(grid, "Home Y", npc.home.y, 0, 63, func(v:int): npc.home.y = v)
		_add_spin(grid, "Whoami", npc.whoami, 0, 255, func(v:int): npc.whoami = v)
		_add_value(grid, "Heading (?)", str(npc.heading))
		_add_value(grid, "Hunger (?)", str(npc.hunger))
		_add_value(grid, "Height (?)", str(npc.height))
		_add_value(grid, "Raw", npc.raw.hex_encode())
	_updating_ui = false

#endregion

#region signals

func _on_option_button_level_item_selected(index:int) -> void:
	_select_level(index)

func _on_option_button_floor_item_selected(index:int) -> void:
	%MapView.floor_mode = index

func _on_check_box_objects_toggled(toggled_on:bool) -> void:
	%MapView.show_objects = toggled_on

func _on_check_box_grid_toggled(toggled_on:bool) -> void:
	%MapView.show_grid = toggled_on

func _on_check_box_no_magic_toggled(toggled_on:bool) -> void:
	%MapView.show_no_magic = toggled_on

#endregion
