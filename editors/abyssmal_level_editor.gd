extends PanelContainer

# Abyssmal level editor (GameDef.abyssmal.levels).
# Top down map: left click selects a cell, or the object / mob under the mouse (instances are level
# wide, not part of cells). Drag an instance to move it. Right mouse drags the view, wheel zooms.
# The inspector edits the selected cell (texture previews open texture pickers) and the selected
# instance's persistent data. "Paint" copies the selected cell onto every cell clicked or dragged over.
# Edits change GameDef.abyssmal in memory only.

const MapView = preload("res://editors/abyssmal_level_map_view.gd")
const FLOOR_ARCHIVE:String = "DATA/F32.TR"
const WALL_ARCHIVE:String = "DATA/W64.TR"
const PICK_RADIUS_PX:float = 10.0
const POSITION_STEP:float = 1.0 / AbyssmalInstance.POSITION_STEPS_PER_TILE
const LABEL_WIDTH:float = 130.0
const TEXTURE_PREVIEW_PX:float = 64.0
const PICKER_ICON_PX:int = 64
const HEADER_COLOR:Color = Color(1.0, 0.85, 0.4)
const ATTITUDES:Array = ["0 Hostile", "1 Upset", "2 Mellow", "3 Friendly"]

var gamedef:GameDef = null:
	get(): return gamedef
	set(val):
		gamedef = val
		_texture_cache.clear()
		_image_cache.clear()
		if is_inside_tree(): _build_level_list()

var level_index:int = 0
var level:AbyssmalLevel = null
var selected_cell:Vector2i = Vector2i(-1, -1)
var selected_instance:AbyssmalInstance = null

var _texture_cache:Dictionary = {} # archive name -> {texture id -> Texture2D}
var _image_cache:Dictionary = {}   # OBJECTS.GR image index -> Texture2D
var _paint_template:AbyssmalCell = null
var _drag_instance:AbyssmalInstance = null
var _drag_offset:Vector2 = Vector2()   # instance world pos - mouse world pos when the drag started
var _grid:GridContainer = null
var _new_object_item_id:int = 0x00  # item id used by "Add object", follows the last definition picked
var _new_mob_item_id:int = AbyssmalMob.FIRST_ITEM_ID

func _ready():
	%OptionButtonFloor.clear()
	for mode in ["Textures", "Heights", "Plain"]: %OptionButtonFloor.add_item(mode)
	%OptionButtonFloor.item_selected.connect(func(index:int): %MapView.floor_mode = index)
	%OptionButtonLevel.item_selected.connect(_select_level)
	%CheckBoxObjects.toggled.connect(func(on:bool): %MapView.show_objects = on)
	%CheckBoxMobs.toggled.connect(func(on:bool): %MapView.show_mobs = on)
	%CheckBoxGrid.toggled.connect(func(on:bool): %MapView.show_grid = on)
	%CheckBoxNoMagic.toggled.connect(func(on:bool): %MapView.show_no_magic = on)
	%CheckBoxPaint.toggled.connect(_on_paint_toggled)
	%MapView.image_lookup = _object_image
	%MapView.map_pressed.connect(_on_map_pressed)
	%MapView.map_dragged.connect(_on_map_dragged)
	%MapView.map_released.connect(_on_map_released)
	%MapView.cell_hovered.connect(_on_cell_hovered)
	%ButtonAddObject.pressed.connect(_add_object)
	%ButtonAddMob.pressed.connect(_add_mob)
	%ButtonAddInside.pressed.connect(_add_inside)
	%ButtonDelete.pressed.connect(_delete_selected)
	var map_px:float = AbyssmalLevel.DEFAULT_SIZE.x * MapView.TILE_PX
	%Camera2D.min_zoom = 0.1
	%Camera2D.position = Vector2(map_px / 2.0, map_px / 2.0)
	%Camera2D.zoom = Vector2(0.4, 0.4)
	gamedef = gamedef

func _data() -> AbyssmalData:
	return gamedef.abyssmal if gamedef else null

#region level

func _build_level_list():
	%OptionButtonLevel.clear()
	var data:AbyssmalData = _data()
	if data:
		for l in data.levels: %OptionButtonLevel.add_item(str("Level ", l.level_number + 1))
	_select_level(clampi(level_index, 0, maxi(%OptionButtonLevel.item_count - 1, 0)))

func _select_level(index:int):
	var data:AbyssmalData = _data()
	level_index = index
	level = data.levels[index] if data and index >= 0 and index < data.levels.size() else null
	if %OptionButtonLevel.item_count > 0: %OptionButtonLevel.select(index)
	%CheckBoxPaint.button_pressed = false
	%MapView.palette_texture = gamedef.palette.texture if gamedef and gamedef.palette else null
	%MapView.floor_textures = _build_floor_textures()
	%MapView.level = level
	_select_instance(null)
	_select_cell(Vector2i(-1, -1))
	_update_level_info()

func _update_level_info():
	if level == null:
		%LabelInfo.text = "No abyssmal levels loaded"
		return
	var world_objects:int = 0
	for obj in level.objects:
		if obj.is_in_world(): world_objects += 1
	var active:int = 0
	for mob in level.mobs:
		if mob.active: active += 1
	%LabelInfo.text = "Level %d: %d objects (%d in the world), %d mobs (%d active)" % [
		level.level_number + 1, level.objects.size(), world_objects, level.mobs.size(), active]

#endregion

#region textures and images

func _find_archive(archives:Array[ImageArchive], archive_name:String) -> ImageArchive:
	for archive in archives:
		if archive.archive_name == archive_name: return archive
	return null

func _texture_count(archive_name:String) -> int:
	var archive:ImageArchive = _find_archive(gamedef.textures, archive_name) if gamedef else null
	return archive.images.size() if archive else 0

# RGBA texture for a texture id in F32.TR / W64.TR, cached
func _level_texture(archive_name:String, texture_id:int) -> Texture2D:
	if !_texture_cache.has(archive_name): _texture_cache[archive_name] = {}
	var cache:Dictionary = _texture_cache[archive_name]
	if !cache.has(texture_id):
		var texture:Texture2D = null
		var archive:ImageArchive = _find_archive(gamedef.textures, archive_name) if gamedef else null
		if archive and texture_id >= 0 and texture_id < archive.images.size():
			var img:IndexedImage = archive.images[texture_id]
			if img: texture = IndexedImagePreview.make_texture(img, gamedef.palette, gamedef.aux_palette, img.palette_index)
		cache[texture_id] = texture
	return cache[texture_id]

# RGBA texture for an OBJECTS.GR image, cached
func _object_image(image_index:int) -> Texture2D:
	if !_image_cache.has(image_index):
		_image_cache[image_index] = IndexedImagePreview.make_texture(AbyssmalDefinition.get_object_image(gamedef, image_index), gamedef.palette, gamedef.aux_palette) if gamedef else null
	return _image_cache[image_index]

# indexed F32.TR texture (palette index in R) for the map's palette rotation shader
func _indexed_floor_texture(texture_id:int) -> Texture2D:
	var archive:ImageArchive = _find_archive(gamedef.textures, FLOOR_ARCHIVE) if gamedef else null
	if archive == null or texture_id < 0 or texture_id >= archive.images.size(): return null
	var img:IndexedImage = archive.images[texture_id]
	if img == null or img.dims.x <= 0 or img.dims.y <= 0: return null
	if img.texture == null: img.generate_texture()
	return img.texture

func _build_floor_textures() -> Dictionary:
	var result:Dictionary = {}
	if level == null: return result
	for cell in level.cells:
		if !result.has(cell.floor_texture): result[cell.floor_texture] = _indexed_floor_texture(cell.floor_texture)
	return result

func _ensure_floor_texture(texture_id:int):
	if !%MapView.floor_textures.has(texture_id):
		%MapView.floor_textures[texture_id] = _indexed_floor_texture(texture_id)

# dialog with every texture of an archive; double click or OK picks one
func _open_texture_picker(title:String, archive_name:String, current:int, on_pick:Callable):
	var count:int = _texture_count(archive_name)
	if count == 0: return
	var dialog:ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = title
	dialog.min_size = Vector2i(760, 540)
	var list:ItemList = ItemList.new()
	list.icon_mode = ItemList.ICON_MODE_TOP
	list.max_columns = 0
	list.same_column_width = true
	list.fixed_icon_size = Vector2i(PICKER_ICON_PX, PICKER_ICON_PX)
	list.fixed_column_width = PICKER_ICON_PX + 12
	list.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(count):
		list.add_item(str(i), _level_texture(archive_name, i))
		list.set_item_tooltip(i, "%s #%d" % [archive_name.get_file(), i])
	dialog.add_child(list)
	var pick:Callable = func(texture_id:int) -> void:
		dialog.hide()
		on_pick.call(texture_id)
	list.item_activated.connect(func(index:int): pick.call(index))
	dialog.confirmed.connect(func():
		var selected:PackedInt32Array = list.get_selected_items()
		if !selected.is_empty(): pick.call(selected[0]))
	dialog.visibility_changed.connect(func():
		if !dialog.visible: dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()
	if current >= 0 and current < count:
		list.select(current)
		list.ensure_current_is_visible.call_deferred()

#endregion

#region map input

func _instance_under(world_pos:Vector2) -> AbyssmalInstance:
	var best:AbyssmalInstance = null
	var best_distance:float = PICK_RADIUS_PX
	var candidates:Array = []
	if %MapView.show_objects: candidates.append_array(level.objects)
	if %MapView.show_mobs: candidates.append_array(level.mobs) # mobs last so they win ties
	for instance in candidates:
		if !instance.is_in_world(): continue
		var distance:float = %MapView.instance_world_pos(instance).distance_to(world_pos)
		if distance <= best_distance:
			best_distance = distance
			best = instance
	return best

func _on_map_pressed(world_pos:Vector2, button:MouseButton):
	if level == null or button != MOUSE_BUTTON_LEFT: return
	var cell:Vector2i = %MapView.world_to_cell(world_pos)
	if %CheckBoxPaint.button_pressed:
		_paint(cell)
		return
	var instance:AbyssmalInstance = _instance_under(world_pos)
	if instance:
		_select_instance(instance)
		_drag_instance = instance
		_drag_offset = %MapView.instance_world_pos(instance) - world_pos
	else:
		_select_instance(null)
		_select_cell(cell)

func _on_map_dragged(world_pos:Vector2):
	if level == null: return
	if %CheckBoxPaint.button_pressed:
		_paint(%MapView.world_to_cell(world_pos))
	elif _drag_instance:
		# snap to the 1/8 tile grid of the game data
		var tile_units:Vector2 = %MapView.world_to_tile_units(world_pos + _drag_offset)
		tile_units.x = clampf((floorf(tile_units.x / POSITION_STEP) + 0.5) * POSITION_STEP, 0.0, level.size.x - POSITION_STEP / 2.0)
		tile_units.y = clampf((floorf(tile_units.y / POSITION_STEP) + 0.5) * POSITION_STEP, 0.0, level.size.y - POSITION_STEP / 2.0)
		_move_instance(_drag_instance, tile_units)

func _on_map_released(_world_pos:Vector2):
	if _drag_instance:
		_drag_instance = null
		_build_instance_inspector()

func _on_cell_hovered(c:Vector2i):
	if level == null or c.x < 0:
		%LabelHover.text = ""
		return
	var cell:AbyssmalCell = level.get_cell(c.x, c.y)
	%LabelHover.text = "Cell %d,%d  %s  height %d  floor F32 %d  wall W64 %d%s%s" % [
		c.x, c.y, AbyssmalCell.CellType.keys()[cell.type], cell.floor_height, cell.floor_texture, cell.wall_texture,
		"  doorway" if cell.has_flag(AbyssmalCell.Flag.DOORWAY) else "", "  no magic" if cell.has_flag(AbyssmalCell.Flag.NO_MAGIC) else ""]

# move an instance in the world (x, y in tiles). When it changes cell and was standing on the old
# floor, it follows the new floor height.
func _move_instance(instance:AbyssmalInstance, tile_units:Vector2):
	var old_cell:AbyssmalCell = level.get_cell(instance.tile.x, instance.tile.y)
	var on_floor:bool = old_cell != null and is_equal_approx(instance.position.z, old_cell.floor_height)
	instance.position = Vector3(tile_units.x, tile_units.y, instance.position.z)
	var new_cell:AbyssmalCell = level.get_cell(instance.tile.x, instance.tile.y)
	if on_floor and new_cell: instance.position.z = new_cell.floor_height
	%MapView.queue_redraw()

func _on_paint_toggled(on:bool):
	_paint_template = null
	if on:
		var cell:AbyssmalCell = level.get_cell(selected_cell.x, selected_cell.y) if level else null
		if cell == null:
			%CheckBoxPaint.set_pressed_no_signal(false)
			%LabelHover.text = "Select a cell to paint with first"
			return
		_paint_template = _copy_cell(cell)
		%LabelHover.text = "Painting with cell %d,%d (click or drag on the map)" % [selected_cell.x, selected_cell.y]

static func _copy_cell(cell:AbyssmalCell) -> AbyssmalCell:
	var copy:AbyssmalCell = AbyssmalCell.new()
	copy.type = cell.type
	copy.floor_height = cell.floor_height
	copy.floor_texture = cell.floor_texture
	copy.wall_texture = cell.wall_texture
	copy.flags = cell.flags
	return copy

func _paint(c:Vector2i):
	if _paint_template == null or level == null: return
	var cell:AbyssmalCell = level.get_cell(c.x, c.y)
	if cell == null: return
	cell.type = _paint_template.type
	cell.floor_height = _paint_template.floor_height
	cell.floor_texture = _paint_template.floor_texture
	cell.wall_texture = _paint_template.wall_texture
	cell.flags = _paint_template.flags
	_ensure_floor_texture(cell.floor_texture)
	%MapView.queue_redraw()

#endregion

#region selection

func _select_cell(c:Vector2i):
	selected_cell = c
	%MapView.selected_cell = c
	_build_cell_inspector()
	_update_buttons()

func _select_instance(instance:AbyssmalInstance):
	selected_instance = instance
	%MapView.selected_instance = instance
	_build_instance_inspector()
	_update_buttons()

func _update_buttons():
	%ButtonAddObject.disabled = level == null or selected_cell.x < 0
	%ButtonAddMob.disabled = level == null or selected_cell.x < 0
	%ButtonAddInside.disabled = selected_instance == null
	%ButtonDelete.disabled = selected_instance == null

#endregion

#region add / delete

func _cell_center(c:Vector2i) -> Vector3:
	var cell:AbyssmalCell = level.get_cell(c.x, c.y)
	return Vector3(c.x + 0.5, c.y + 0.5, cell.floor_height if cell else 0)

func _new_object() -> AbyssmalObjectInstance:
	var obj:AbyssmalObjectInstance = AbyssmalObjectInstance.new()
	obj.item_id = _new_object_item_id
	obj.definition = _data().get_object(_new_object_item_id)
	level.add_object(obj)
	return obj

func _add_object():
	if level == null or selected_cell.x < 0: return
	var obj:AbyssmalObjectInstance = _new_object()
	obj.position = _cell_center(selected_cell)
	_after_change(obj)

func _add_mob():
	if level == null or selected_cell.x < 0: return
	var mob:AbyssmalMobInstance = AbyssmalMobInstance.new()
	mob.item_id = _new_mob_item_id
	mob.definition = _data().get_mob(_new_mob_item_id)
	mob.position = _cell_center(selected_cell)
	mob.home = selected_cell
	if mob.definition: mob.hp = mob.definition.vitality
	level.add_mob(mob)
	_after_change(mob)

# new object inside the selected object (contents) or mob (inventory)
func _add_inside():
	if level == null or selected_instance == null: return
	var obj:AbyssmalObjectInstance = _new_object()
	if selected_instance is AbyssmalMobInstance:
		level.set_object_parent(obj, AbyssmalInstance.ParentType.MOB, selected_instance.id)
	else:
		level.set_object_parent(obj, AbyssmalInstance.ParentType.OBJECT, selected_instance.id)
	_after_change(obj)

func _after_change(instance:AbyssmalInstance):
	_update_level_info()
	%MapView.queue_redraw()
	_select_instance(instance)

func _delete_selected():
	if level == null or selected_instance == null: return
	if selected_instance is AbyssmalMobInstance:
		level.remove_mob(selected_instance.id)
	else:
		var obj:AbyssmalObjectInstance = selected_instance as AbyssmalObjectInstance
		level._detach_object(obj)
		level.remove_object(obj.id)
	_after_change(null)

#endregion

#region inspector helpers

func _clear(container:Node):
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func _section(container:Node, title:String):
	var header:Label = Label.new()
	header.text = title
	header.add_theme_color_override("font_color", HEADER_COLOR)
	container.add_child(header)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 10)
	container.add_child(_grid)

func _field_label(text:String):
	var label:Label = Label.new()
	label.text = text
	label.custom_minimum_size.x = LABEL_WIDTH
	_grid.add_child(label)

func _add_spin(label:String, value:float, min_value:float, max_value:float, step:float, setter:Callable):
	_field_label(label)
	var spin:SpinBox = SpinBox.new()
	spin.custom_minimum_size.x = 100
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = step
	spin.value = value
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(func(v:float): setter.call(v))
	_grid.add_child(spin)

func _add_int(label:String, value:int, min_value:int, max_value:int, setter:Callable):
	_add_spin(label, value, min_value, max_value, 1, func(v:float): setter.call(int(v)))

func _add_check(label:String, value:bool, setter:Callable):
	_field_label(label)
	var check:CheckBox = CheckBox.new()
	check.button_pressed = value
	check.toggled.connect(func(on:bool): setter.call(on))
	_grid.add_child(check)

# options: Array of [text, id]
func _add_options(label:String, options:Array, value:int, setter:Callable):
	_field_label(label)
	var button:OptionButton = OptionButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.fit_to_longest_item = false
	button.clip_text = true
	button.custom_minimum_size.x = 100
	var found:bool = false
	for option in options:
		button.add_item(option[0], option[1])
		if option[1] == value: found = true
	if !found: button.add_item("unknown (%d)" % value, value)
	button.select(button.get_item_index(value))
	button.item_selected.connect(func(index:int): setter.call(button.get_item_id(index)))
	_grid.add_child(button)

func _add_enum(label:String, enum_values:Dictionary, value:int, setter:Callable):
	var options:Array = []
	for key in enum_values: options.append([str(key).capitalize(), enum_values[key]])
	_add_options(label, options, value, setter)

# a row of buttons selecting other instances (contents / holder)
func _add_instance_links(label:String, instances:Array):
	_field_label(label)
	var flow:HFlowContainer = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for instance in instances:
		if instance == null: continue
		var button:Button = Button.new()
		button.text = _instance_label(instance)
		button.icon = _instance_icon(instance)
		button.expand_icon = false
		button.clip_text = true
		button.tooltip_text = button.text
		button.pressed.connect(func(): _select_instance(instance))
		flow.add_child(button)
	if flow.get_child_count() == 0:
		var none:Label = Label.new()
		none.text = "none"
		flow.add_child(none)
	_grid.add_child(flow)

func _instance_label(instance:AbyssmalInstance) -> String:
	var kind:String = "mob" if instance is AbyssmalMobInstance else "object"
	var instance_name:String = (instance as AbyssmalMobInstance).get_name() if instance is AbyssmalMobInstance else (instance as AbyssmalObjectInstance).get_name()
	return "%s #%d %s" % [kind, instance.id, instance_name]

func _instance_icon(instance:AbyssmalInstance) -> Texture2D:
	var definition:AbyssmalDefinition = null
	if instance is AbyssmalMobInstance: definition = (instance as AbyssmalMobInstance).definition
	else: definition = (instance as AbyssmalObjectInstance).definition
	return _object_image(definition.image_index) if definition else null

# clickable texture preview with a caption
func _texture_button(container:Node, caption:String, texture:Texture2D, tooltip:String, on_pressed:Callable):
	var box:VBoxContainer = VBoxContainer.new()
	var label:Label = Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var button:Button = Button.new()
	button.icon = texture
	button.text = "" if texture else "none"
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.custom_minimum_size = Vector2(TEXTURE_PREVIEW_PX, TEXTURE_PREVIEW_PX) + Vector2(8, 8)
	button.tooltip_text = tooltip
	button.pressed.connect(on_pressed)
	box.add_child(button)
	container.add_child(box)

static func _definition_label(definition:AbyssmalDefinition) -> String:
	return "0x%03x  %s" % [definition.item_id, definition.name if !definition.name.is_empty() else "(unnamed)"]

#endregion

#region cell inspector

func _build_cell_inspector():
	var box:VBoxContainer = %VBoxCell
	_clear(box)
	if level == null: return
	var cell:AbyssmalCell = level.get_cell(selected_cell.x, selected_cell.y) if selected_cell.x >= 0 else null
	var header:Label = Label.new()
	header.text = "Cell %d,%d" % [selected_cell.x, selected_cell.y] if cell else "Cell: none selected"
	header.add_theme_color_override("font_color", HEADER_COLOR)
	box.add_child(header)
	
	# texture previews, click to pick
	var textures:HBoxContainer = HBoxContainer.new()
	textures.add_theme_constant_override("separation", 8)
	box.add_child(textures)
	if cell:
		_texture_button(textures, "Floor", _level_texture(FLOOR_ARCHIVE, cell.floor_texture), "F32.TR #%d, click to change" % cell.floor_texture, func():
			_open_texture_picker("Pick floor texture", FLOOR_ARCHIVE, cell.floor_texture, func(texture_id:int):
				cell.floor_texture = texture_id
				_ensure_floor_texture(texture_id)
				%MapView.queue_redraw()
				_build_cell_inspector()))
		_texture_button(textures, "Wall", _level_texture(WALL_ARCHIVE, cell.wall_texture), "W64.TR #%d, click to change" % cell.wall_texture, func():
			_open_texture_picker("Pick wall texture", WALL_ARCHIVE, cell.wall_texture, func(texture_id:int):
				cell.wall_texture = texture_id
				_build_cell_inspector()))
	_texture_button(textures, "Ceiling (level)", _level_texture(FLOOR_ARCHIVE, level.ceiling_texture), "F32.TR #%d, used by the whole level, click to change" % level.ceiling_texture, func():
		_open_texture_picker("Pick ceiling texture", FLOOR_ARCHIVE, level.ceiling_texture, func(texture_id:int):
			level.ceiling_texture = texture_id
			_build_cell_inspector()))
	if cell == null: return
	
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 10)
	box.add_child(_grid)
	_add_enum("Type", AbyssmalCell.CellType, cell.type, func(v:int):
		cell.type = v as AbyssmalCell.CellType
		%MapView.queue_redraw())
	_add_int("Floor height", cell.floor_height, 0, AbyssmalCell.MAX_FLOOR_HEIGHT, func(v:int):
		cell.floor_height = v
		%MapView.queue_redraw())
	for key in AbyssmalCell.Flag.keys():
		var flag:AbyssmalCell.Flag = AbyssmalCell.Flag[key]
		_add_check(str(key).capitalize(), cell.has_flag(flag), func(on:bool):
			cell.set_flag(flag, on)
			%MapView.queue_redraw())

#endregion

#region instance inspector

func _build_instance_inspector():
	var box:VBoxContainer = %VBoxInstance
	_clear(box)
	var data:AbyssmalData = _data()
	if level == null or selected_instance == null or data == null:
		_section(box, "Instance: none selected (click one on the map)")
		return
	var instance:AbyssmalInstance = selected_instance
	var is_mob:bool = instance is AbyssmalMobInstance
	_section(box, "%s #%d" % ["Mob" if is_mob else "Object", instance.id])
	
	# definition from the master list
	var options:Array = []
	var definitions:Array = []
	if is_mob: definitions.assign(data.mobs)
	else: definitions.assign(data.objects)
	for definition in definitions: options.append([_definition_label(definition), definition.item_id])
	_add_options("Definition", options, instance.item_id, func(v:int):
		instance.item_id = v
		if is_mob:
			(instance as AbyssmalMobInstance).definition = data.get_mob(v)
			_new_mob_item_id = v
		else:
			(instance as AbyssmalObjectInstance).definition = data.get_object(v)
			_new_object_item_id = v
		%MapView.queue_redraw()
		_build_instance_inspector.call_deferred())
	
	# location: a position in the world, or the instance holding it
	if instance.is_in_world():
		_add_spin("X (tiles)", instance.position.x, 0, level.size.x - POSITION_STEP / 2.0, POSITION_STEP, func(v:float): _move_instance(instance, Vector2(v, instance.position.y)))
		_add_spin("Y (tiles)", instance.position.y, 0, level.size.y - POSITION_STEP / 2.0, POSITION_STEP, func(v:float): _move_instance(instance, Vector2(instance.position.x, v)))
		_add_spin("Z (floor heights)", instance.position.z, 0, AbyssmalCell.MAX_FLOOR_HEIGHT + 1, POSITION_STEP, func(v:float): instance.position.z = v)
	else:
		var holder:AbyssmalInstance = null
		if instance.parent_type == AbyssmalInstance.ParentType.OBJECT: holder = level.get_object(instance.parent)
		else: holder = level.get_mob(instance.parent)
		_add_instance_links("Held by", [holder])
	_add_int("Heading (x45°)", instance.heading, 0, 7, func(v:int):
		instance.heading = v
		%MapView.queue_redraw())
	_add_int("Quality", instance.quality, 0, 63, func(v:int): instance.quality = v)
	_add_int("Owner", instance.owner, 0, 63, func(v:int): instance.owner = v)
	_add_check("Invisible", instance.invisible, func(on:bool):
		instance.invisible = on
		%MapView.queue_redraw())
	_add_check("Anim overlay", instance.has_anim_overlay, func(on:bool): instance.has_anim_overlay = on)
	
	if is_mob: _build_mob_fields(instance as AbyssmalMobInstance)
	else: _build_object_fields(instance as AbyssmalObjectInstance)

func _build_object_fields(obj:AbyssmalObjectInstance):
	_add_int("Quantity", obj.quantity, 1, 1023, func(v:int): obj.quantity = v)
	_add_int("Special property (-1 none)", obj.special_property, -1, 511, func(v:int): obj.special_property = v)
	_add_check("Enchanted", obj.enchanted, func(on:bool): obj.enchanted = on)
	_add_check("Door open", obj.door_open, func(on:bool): obj.door_open = on)
	_add_int("Flags (raw bits)", obj.flags, 0, 7, func(v:int): obj.flags = v)
	var held:Array = []
	for object_id in obj.contents: held.append(level.get_object(object_id))
	for mob_id in obj.linked_mobs: held.append(level.get_mob(mob_id))
	_add_instance_links("Contents", held)

func _build_mob_fields(mob:AbyssmalMobInstance):
	_add_int("HP", mob.hp, 0, 255, func(v:int): mob.hp = v)
	_add_int("NPC level", mob.npc_level, 0, 15, func(v:int): mob.npc_level = v)
	_add_options("Attitude", ATTITUDES.map(func(text:String): return [text, ATTITUDES.find(text)]), mob.attitude, func(v:int): mob.attitude = v)
	_add_int("Goal", mob.goal, 0, 15, func(v:int): mob.goal = v)
	var targets:Array = [["none", -1]]
	for other in level.mobs:
		if other != mob: targets.append(["#%d %s" % [other.id, other.get_name()], other.id])
	_add_options("Goal target", targets, mob.goal_target, func(v:int): mob.goal_target = v)
	_add_int("Home X", mob.home.x, 0, level.size.x - 1, func(v:int): mob.home.x = v)
	_add_int("Home Y", mob.home.y, 0, level.size.y - 1, func(v:int): mob.home.y = v)
	_add_int("NPC heading", mob.npc_heading, 0, 31, func(v:int): mob.npc_heading = v)
	_add_int("Hunger", mob.hunger, 0, 127, func(v:int): mob.hunger = v)
	_add_int("Whoami (conversation)", mob.whoami, 0, 255, func(v:int): mob.whoami = v)
	_add_check("Talked to", mob.talked_to, func(on:bool): mob.talked_to = on)
	_add_check("Active", mob.active, func(on:bool):
		mob.active = on
		_update_level_info())
	var held:Array = []
	for object_id in mob.inventory: held.append(level.get_object(object_id))
	_add_instance_links("Inventory", held)

#endregion
