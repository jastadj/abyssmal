class_name AbyssmalDefinitionEditor
extends PanelContainer

# Shared base of the abyssmal master list editors (abyssmal_object_editor, abyssmal_mob_editor).
# Left: searchable / filterable list of definitions with their OBJECTS.GR icon.
# Right: a property form built in code; edits write straight into the definition in GameDef.abyssmal.
# Subclasses implement _get_definitions(), _get_filter_options(), _passes_filter() and _build_form().

const PREVIEW_SCALE:float = 4.0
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
var _icons:Dictionary = {}             # item id -> ImageTexture (or null)
var _grid:GridContainer = null         # form section being filled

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
	if !_icons.has(definition.item_id):
		_icons[definition.item_id] = IndexedImagePreview.make_texture(definition.get_image(gamedef), gamedef.palette, gamedef.aux_palette) if gamedef else null
	return _icons[definition.item_id]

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
	if definition == null: return
	var texture:Texture2D = _get_icon(definition)
	if texture:
		var preview:TextureRect = TextureRect.new()
		preview.texture = texture
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.custom_minimum_size = Vector2(texture.get_size()) * PREVIEW_SCALE
		preview.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		%VBoxForm.add_child(preview)
	_build_form(definition)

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
	_add_readonly("Image", "%s #%d" % [AbyssmalDefinition.IMAGE_ARCHIVE.get_file(), definition.image_index])
	_add_readonly("Name string", "block %d #%d: \"%s\"" % [AbyssmalDefinition.NAME_STRING_BLOCK, definition.name_string_index, definition.get_name_string(gamedef)])
	_add_text("Name", definition.name, func(text:String):
		definition.name = text
		_refresh_selected_label())
	_add_text("Article", definition.article, func(text:String): definition.article = text)
	_add_text("Plural name", definition.plural_name, func(text:String): definition.plural_name = text)

func _add_common(definition:AbyssmalDefinition) -> void:
	_section("Common properties")
	_add_int("Mass (0.1 stones)", definition.mass, 0, 4095, func(v:int): definition.mass = v)
	_add_int("Value", definition.value, 0, 65535, func(v:int): definition.value = v)
	_add_int("Height", definition.height, 0, 255, func(v:int): definition.height = v)
	_add_int("Radius", definition.radius, 0, 7, func(v:int): definition.radius = v)
	_add_int("Quality class", definition.quality_class, 0, 3, func(v:int): definition.quality_class = v)
	_add_int("Quality type", definition.quality_type, 0, 15, func(v:int): definition.quality_type = v)
	_add_bool("Look description", definition.has_look_description, func(on:bool): definition.has_look_description = on)
