class_name AbyssmalDefinitionEditor
extends PanelContainer

# Shared base of the abyssmal master list editors (abyssmal_object_editor, abyssmal_mob_editor).
# Left: searchable / filterable list of definitions with their OBJECTS.GR icon.
# Right: a property form built in code; edits write straight into the definition in GameDef.abyssmal.
# Subclasses implement _get_definitions(), _get_filter_options(), _passes_filter() and _build_form().

const PREVIEW_SCALE:float = 4.0
const PREVIEW_MIN_SIZE:float = 64.0
const PICKER_ICON_SIZE:int = 48
const LABEL_WIDTH:float = 150.0
const FIELD_WIDTH:float = 160.0
const HEADER_COLOR:Color = Color(1.0, 0.85, 0.4)

var gamedef:GameDef = null:
	get(): return gamedef
	set(val):
		gamedef = val
		_icons.clear()
		if is_inside_tree(): _refresh_list()

var _shown:Array = []                  # definitions in list order
var _selected:AbyssmalDefinition = null
var _icons:Dictionary = {}             # OBJECTS.GR image index -> ImageTexture (or null)
var _grid:GridContainer = null         # form section being filled
var _preview:Button = null             # image preview, click to open the image picker

func _ready():
	%ItemListDefinitions.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	%ItemListDefinitions.item_selected.connect(_on_item_selected)
	%LineEditFilter.text_changed.connect(func(_text:String): _refresh_list())
	%OptionButtonFilter.clear()
	for option in _get_filter_options(): %OptionButtonFilter.add_item(option)
	%OptionButtonFilter.select(0)
	%OptionButtonFilter.item_selected.connect(func(_index:int): _refresh_list())
	gamedef = gamedef

# --- subclass interface ---

func _get_definitions() -> Array:
	return []

func _get_filter_options() -> PackedStringArray:
	return PackedStringArray(["All"])

func _passes_filter(_definition:AbyssmalDefinition, _option:int) -> bool:
	return true

func _build_form(_definition:AbyssmalDefinition) -> void:
	pass

# --- list ---

func _list_label(definition:AbyssmalDefinition) -> String:
	return "0x%03x  %s" % [definition.item_id, definition.name if !definition.name.is_empty() else "(unnamed)"]

func _get_icon(definition:AbyssmalDefinition) -> Texture2D:
	return _get_image_texture(definition.image_index)

func _get_image_texture(image_index:int) -> Texture2D:
	if !_icons.has(image_index):
		_icons[image_index] = IndexedImagePreview.make_texture(AbyssmalDefinition.get_object_image(gamedef, image_index), gamedef.palette, gamedef.aux_palette) if gamedef else null
	return _icons[image_index]

func _refresh_list() -> void:
	var list:ItemList = %ItemListDefinitions
	list.clear()
	_shown.clear()
	var definitions:Array = _get_definitions()
	if definitions.is_empty():
		%LabelInfo.text = "No abyssmal data loaded."
		_show(null)
		return
	var search:String = %LineEditFilter.text.strip_edges().to_lower()
	var option:int = %OptionButtonFilter.selected
	for definition in definitions:
		if !_passes_filter(definition, option): continue
		var label:String = _list_label(definition)
		if !search.is_empty() and label.to_lower().find(search) < 0: continue
		list.add_item(label, _get_icon(definition))
		_shown.append(definition)
	%LabelInfo.text = "%d of %d shown" % [_shown.size(), definitions.size()]
	var index:int = _shown.find(_selected)
	if index < 0 and !_shown.is_empty(): index = 0
	if index >= 0:
		list.select(index)
		list.ensure_current_is_visible()
		if _shown[index] != _selected: _show(_shown[index])
	else:
		_show(null)

func _refresh_selected_label() -> void:
	var index:int = _shown.find(_selected)
	if index >= 0: %ItemListDefinitions.set_item_text(index, _list_label(_selected))

func _on_item_selected(index:int) -> void:
	if index >= 0 and index < _shown.size(): _show(_shown[index])

# --- form ---

func _show(definition:AbyssmalDefinition) -> void:
	_selected = definition
	for child in %VBoxForm.get_children():
		%VBoxForm.remove_child(child)
		child.queue_free()
	_grid = null
	_preview = null
	if definition == null: return
	_preview = Button.new()
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.expand_icon = true
	_preview.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_preview.tooltip_text = "Click to pick an image"
	_preview.pressed.connect(_open_image_picker)
	%VBoxForm.add_child(_preview)
	_update_preview()
	_build_form(definition)

# show the selected definition's image in the preview and its list icon
func _update_preview() -> void:
	if _selected == null: return
	var texture:Texture2D = _get_icon(_selected)
	if _preview:
		_preview.icon = texture
		_preview.text = "" if texture else "No image"
		var preview_size:Vector2 = Vector2(texture.get_size()) * PREVIEW_SCALE if texture else Vector2.ZERO
		_preview.custom_minimum_size = preview_size.max(Vector2(PREVIEW_MIN_SIZE, PREVIEW_MIN_SIZE)) + Vector2(8, 8)
	var index:int = _shown.find(_selected)
	if index >= 0: %ItemListDefinitions.set_item_icon(index, texture)

# rebuild the form after the frame, e.g. when a flag adds or removes a data section
func _rebuild_form() -> void:
	_show.call_deferred(_selected)

func _section(title:String) -> void:
	var header:Label = Label.new()
	header.text = title
	header.add_theme_color_override("font_color", HEADER_COLOR)
	%VBoxForm.add_child(header)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	%VBoxForm.add_child(_grid)

func _field_label(text:String) -> void:
	var label:Label = Label.new()
	label.text = text
	label.custom_minimum_size.x = LABEL_WIDTH
	_grid.add_child(label)

func _add_readonly(label:String, text:String) -> void:
	_field_label(label)
	var value:Label = Label.new()
	value.text = text
	_grid.add_child(value)

func _add_text(label:String, value:String, setter:Callable) -> void:
	_field_label(label)
	var edit:LineEdit = LineEdit.new()
	edit.text = value
	edit.custom_minimum_size.x = FIELD_WIDTH * 1.5
	edit.text_changed.connect(func(text:String): setter.call(text))
	_grid.add_child(edit)

func _add_int(label:String, value:int, min_value:int, max_value:int, setter:Callable) -> void:
	_field_label(label)
	var spin:SpinBox = SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 1
	spin.rounded = true
	spin.value = value
	spin.custom_minimum_size.x = FIELD_WIDTH
	spin.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	spin.value_changed.connect(func(v:float): setter.call(int(v)))
	_grid.add_child(spin)

func _add_bool(label:String, value:bool, setter:Callable) -> void:
	_field_label(label)
	var check:CheckBox = CheckBox.new()
	check.button_pressed = value
	check.toggled.connect(func(on:bool): setter.call(on))
	_grid.add_child(check)

# enum_values: an enum (name -> value), shown with capitalized names; unknown values get their own entry
func _add_enum(label:String, enum_values:Dictionary, value:int, setter:Callable) -> void:
	var options:Array = []
	for key in enum_values: options.append([str(key).capitalize(), enum_values[key]])
	_add_options(label, options, value, setter)

# options: Array of [text, id]
func _add_options(label:String, options:Array, value:int, setter:Callable) -> void:
	_field_label(label)
	var button:OptionButton = OptionButton.new()
	button.custom_minimum_size.x = FIELD_WIDTH
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var found:bool = false
	for option in options:
		button.add_item(option[0], option[1])
		if option[1] == value: found = true
	if !found: button.add_item("unknown (%d)" % value, value)
	button.select(button.get_item_index(value))
	button.item_selected.connect(func(index:int): setter.call(button.get_item_id(index)))
	_grid.add_child(button)

# dropdown of every object definition by item id, plus "none" (-1)
func _add_object_ref(label:String, value:int, setter:Callable) -> void:
	var options:Array = [["none", -1]]
	if gamedef and gamedef.abyssmal:
		for definition in gamedef.abyssmal.objects:
			options.append([_list_label(definition), definition.item_id])
	_add_options(label, options, value, setter)

# common header rows shared by objects and mobs
func _add_identity(definition:AbyssmalDefinition) -> void:
	_add_readonly("Item id", "0x%03x (%d)" % [definition.item_id, definition.item_id])
	_add_text("Name", definition.name, func(text:String):
		definition.name = text
		_refresh_selected_label())
	_add_text("Article", definition.article, func(text:String): definition.article = text)
	_add_text("Plural name", definition.plural_name, func(text:String): definition.plural_name = text)
	var archive:ImageArchive = AbyssmalDefinition.get_image_archive(gamedef)
	var image_count:int = archive.images.size() if archive else 0
	_add_int("Image (-1 = none)", definition.image_index, -1, maxi(image_count - 1, 0), func(v:int):
		definition.image_index = v
		_update_preview())

func _add_common(definition:AbyssmalDefinition) -> void:
	_section("Common properties")
	_add_int("Mass (0.1 stones)", definition.mass, 0, 4095, func(v:int): definition.mass = v)
	_add_int("Value", definition.value, 0, 65535, func(v:int): definition.value = v)
	_add_int("Height", definition.height, 0, 255, func(v:int): definition.height = v)
	_add_int("Radius", definition.radius, 0, 7, func(v:int): definition.radius = v)
	_add_int("Quality class", definition.quality_class, 0, 3, func(v:int): definition.quality_class = v)
	_add_int("Quality type", definition.quality_type, 0, 15, func(v:int): definition.quality_type = v)
	_add_bool("Look description", definition.has_look_description, func(on:bool): definition.has_look_description = on)

# --- image picker ---

# dialog showing every OBJECTS.GR image; double click or OK picks one for the selected definition
func _open_image_picker() -> void:
	var archive:ImageArchive = AbyssmalDefinition.get_image_archive(gamedef)
	var definition:AbyssmalDefinition = _selected
	if archive == null or definition == null: return
	var dialog:ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = "Pick image for 0x%03x %s" % [definition.item_id, definition.name]
	dialog.min_size = Vector2i(720, 520)
	dialog.add_button("No image", true, "none")
	var list:ItemList = ItemList.new()
	list.icon_mode = ItemList.ICON_MODE_TOP
	list.max_columns = 0
	list.same_column_width = true
	list.fixed_icon_size = Vector2i(PICKER_ICON_SIZE, PICKER_ICON_SIZE)
	list.fixed_column_width = PICKER_ICON_SIZE + 16
	list.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(archive.images.size()):
		list.add_item(str(i), _get_image_texture(i))
		list.set_item_tooltip(i, "Image #%d" % i)
	dialog.add_child(list)
	
	var pick:Callable = func(image_index:int) -> void:
		definition.image_index = image_index
		dialog.hide()
		_rebuild_form()
	list.item_activated.connect(func(index:int): pick.call(index))
	dialog.confirmed.connect(func():
		var selected:PackedInt32Array = list.get_selected_items()
		if !selected.is_empty(): pick.call(selected[0]))
	dialog.custom_action.connect(func(action:StringName):
		if action == &"none": pick.call(-1))
	dialog.visibility_changed.connect(func():
		if !dialog.visible: dialog.queue_free())
	
	add_child(dialog)
	dialog.popup_centered()
	if definition.image_index >= 0 and definition.image_index < list.item_count:
		list.select(definition.image_index)
		list.ensure_current_is_visible.call_deferred()
