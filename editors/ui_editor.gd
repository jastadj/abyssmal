extends PanelContainer

## UI layout editor: place widgets on the 320x200 game screen, give them
## gamedef graphics and scripts, and import/export layouts for modding.

const SETTINGS_LAST_PATH:String = "ui_editor_last_path"
const SOURCES:Array[String] = [UILayout.SOURCE_GRAPHICS, UILayout.SOURCE_BITMAPS]

var gamedef:GameDef = null
var layout:UILayout = UILayout.new()

var _selected:int = -1
var _updating:bool = false
var _exporting:bool = false
var _file_dialog:FileDialog = null
var _confirm_new:ConfirmationDialog = null

func _ready():
	%UIScreen.gamedef = gamedef
	%UIScreen.layout = layout
	%UIScreen.widget_selected.connect(_on_screen_widget_selected)
	%UIScreen.widget_moved.connect(_on_screen_widget_moved)

	%OptionButtonSource.clear()
	%OptionButtonSource.add_item("Graphics")
	%OptionButtonSource.add_item("Bitmaps")

	%ButtonNew.pressed.connect(_on_button_new_pressed)
	%ButtonImport.pressed.connect(_on_button_import_pressed)
	%ButtonExport.pressed.connect(_on_button_export_pressed)
	%ButtonAddWidget.pressed.connect(_on_button_add_widget_pressed)
	%ButtonRemoveWidget.pressed.connect(_on_button_remove_widget_pressed)
	%ButtonMoveUp.pressed.connect(_move_selected.bind(-1))
	%ButtonMoveDown.pressed.connect(_move_selected.bind(1))
	%ItemListWidgets.item_selected.connect(_select)
	%LineEditName.text_submitted.connect(func(_t): _commit_name())
	%LineEditName.focus_exited.connect(_commit_name)
	%OptionButtonSource.item_selected.connect(_on_source_selected)
	%OptionButtonArchive.item_selected.connect(_on_archive_selected)
	%SpinBoxImage.value_changed.connect(_on_image_changed)
	%SpinBoxX.value_changed.connect(_on_pos_changed)
	%SpinBoxY.value_changed.connect(_on_pos_changed)
	%CodeEditScript.text_changed.connect(_on_script_changed)
	%CheckButtonPreview.toggled.connect(_on_preview_toggled)

	_setup_code_edit()
	_setup_dialogs()
	_reload_layout()

func _setup_code_edit():
	var ce:CodeEdit = %CodeEditScript
	ce.gutters_draw_line_numbers = true
	ce.indent_automatic = true
	ce.auto_brace_completion_enabled = true
	var h := CodeHighlighter.new()
	h.number_color = Color(0.63, 1.0, 0.88)
	h.symbol_color = Color(0.67, 0.79, 1.0)
	h.function_color = Color(0.34, 0.7, 1.0)
	h.member_variable_color = Color(0.74, 0.88, 1.0)
	for k in ["extends", "func", "var", "const", "if", "elif", "else", "for", "while", "in",
			"return", "pass", "and", "or", "not", "true", "false", "null", "self", "match",
			"break", "continue", "signal", "class_name", "static", "await", "is", "as"]:
		h.add_keyword_color(k, Color(1.0, 0.44, 0.52))
	for k in ["int", "float", "bool", "String", "Vector2", "Vector2i", "Rect2i", "Array", "Dictionary", "void", "UIWidget", "UIWidgetScript"]:
		h.add_keyword_color(k, Color(0.26, 1.0, 0.76))
	h.add_color_region("#", "", Color(0.5, 0.5, 0.5), true)
	h.add_color_region("\"", "\"", Color(1.0, 0.93, 0.63))
	ce.syntax_highlighter = h

func _setup_dialogs():
	_file_dialog = FileDialog.new()
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.json ; UI Layout"])
	_file_dialog.size = Vector2i(800, 500)
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)
	_confirm_new = ConfirmationDialog.new()
	_confirm_new.dialog_text = "Discard the current layout and start a new one?"
	_confirm_new.confirmed.connect(_new_layout)
	add_child(_confirm_new)

# ---- layout / list ----

func _reload_layout():
	_selected = -1
	%UIScreen.layout = layout
	%UIScreen.rebuild()
	_refresh_widget_list()
	_select(-1)

func _refresh_widget_list():
	%ItemListWidgets.clear()
	for w in layout.widgets:
		%ItemListWidgets.add_item(w.name)
	if _selected >= 0 and _selected < layout.widgets.size():
		%ItemListWidgets.select(_selected)

func _select(index:int):
	_commit_name() # apply a pending name edit to the widget being left
	_selected = index if index >= 0 and index < layout.widgets.size() else -1
	if _selected >= 0:
		%ItemListWidgets.select(_selected)
		%ItemListWidgets.ensure_current_is_visible()
	else:
		%ItemListWidgets.deselect_all()
	%UIScreen.set_selected(_selected)
	_load_props()

func _cur() -> UILayout.WidgetDef:
	return layout.widgets[_selected] if _selected >= 0 else null

func _load_props():
	var w:UILayout.WidgetDef = _cur()
	%VBoxProps.visible = w != null
	%ButtonRemoveWidget.disabled = w == null
	%ButtonMoveUp.disabled = w == null or _selected == 0
	%ButtonMoveDown.disabled = w == null or _selected == layout.widgets.size() - 1
	if w == null: return
	_updating = true
	%LineEditName.text = w.name
	%OptionButtonSource.select(maxi(SOURCES.find(w.source), 0))
	_fill_archives(w.source)
	var archives:Array = %UIScreen.get_archives(w.source)
	var archive_idx:int = -1
	for i in range(archives.size()):
		if archives[i].archive_name == w.archive: archive_idx = i
	%OptionButtonArchive.select(archive_idx)
	_update_image_range()
	%SpinBoxImage.value = w.image_index
	%SpinBoxX.value = w.position.x
	%SpinBoxY.value = w.position.y
	if %CodeEditScript.text != w.script_source:
		%CodeEditScript.text = w.script_source
		%CodeEditScript.clear_undo_history()
	_updating = false

func _fill_archives(source:String):
	%OptionButtonArchive.clear()
	for a:ImageArchive in %UIScreen.get_archives(source):
		%OptionButtonArchive.add_item(a.archive_name)

func _update_image_range():
	var w:UILayout.WidgetDef = _cur()
	var count:int = 0
	if w:
		for a:ImageArchive in %UIScreen.get_archives(w.source):
			if a.archive_name == w.archive: count = a.images.size()
	%SpinBoxImage.max_value = maxi(count - 1, 0)
	%LabelImageCount.text = "of %d" % count

func _refresh_selected():
	%UIScreen.refresh_widget(_selected)

# ---- property edits ----

func _commit_name():
	var w:UILayout.WidgetDef = _cur()
	if _updating or w == null: return
	var n:String = layout.make_unique_name(%LineEditName.text, w)
	w.name = n
	%LineEditName.text = n
	%ItemListWidgets.set_item_text(_selected, n)

func _on_source_selected(index:int):
	var w:UILayout.WidgetDef = _cur()
	if _updating or w == null: return
	w.source = SOURCES[index]
	var archives:Array = %UIScreen.get_archives(w.source)
	w.archive = archives[0].archive_name if !archives.is_empty() else ""
	w.image_index = 0
	_refresh_selected()
	_load_props()

func _on_archive_selected(index:int):
	var w:UILayout.WidgetDef = _cur()
	if _updating or w == null: return
	w.archive = %OptionButtonArchive.get_item_text(index)
	_update_image_range()
	w.image_index = clampi(w.image_index, 0, int(%SpinBoxImage.max_value))
	_updating = true
	%SpinBoxImage.value = w.image_index
	_updating = false
	_refresh_selected()

func _on_image_changed(value:float):
	var w:UILayout.WidgetDef = _cur()
	if _updating or w == null: return
	w.image_index = int(value)
	_refresh_selected()

func _on_pos_changed(_value:float):
	var w:UILayout.WidgetDef = _cur()
	if _updating or w == null: return
	w.position = Vector2i(int(%SpinBoxX.value), int(%SpinBoxY.value))
	_refresh_selected()

func _on_script_changed():
	var w:UILayout.WidgetDef = _cur()
	if _updating or w == null: return
	w.script_source = %CodeEditScript.text

# ---- widget list buttons ----

func _on_button_add_widget_pressed():
	var w:UILayout.WidgetDef = layout.add_widget("widget")
	var archives:Array = %UIScreen.get_archives(w.source)
	if !archives.is_empty(): w.archive = archives[0].archive_name
	w.position = UILayout.SCREEN_SIZE / 2
	%UIScreen.rebuild()
	_refresh_widget_list()
	_select(layout.widgets.size() - 1)

func _on_button_remove_widget_pressed():
	if _selected < 0: return
	layout.widgets.remove_at(_selected)
	var next:int = mini(_selected, layout.widgets.size() - 1)
	_selected = -1
	%UIScreen.rebuild()
	_refresh_widget_list()
	_select(next)

func _move_selected(dir:int):
	var to:int = _selected + dir
	if _selected < 0 or to < 0 or to >= layout.widgets.size(): return
	var w:UILayout.WidgetDef = layout.widgets[_selected]
	layout.widgets[_selected] = layout.widgets[to]
	layout.widgets[to] = w
	_selected = to
	%UIScreen.rebuild()
	_refresh_widget_list()
	_select(to)

# ---- screen signals ----

func _on_screen_widget_selected(index:int):
	_select(index)

func _on_screen_widget_moved(index:int):
	if index != _selected: return
	_updating = true
	%SpinBoxX.value = layout.widgets[index].position.x
	%SpinBoxY.value = layout.widgets[index].position.y
	_updating = false

# ---- preview ----

func _on_preview_toggled(on:bool):
	for c in [%ButtonNew, %ButtonImport, %ButtonExport, %ButtonAddWidget]:
		c.disabled = on
	%VBoxProps.visible = !on and _selected >= 0
	%ItemListWidgets.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP
	if on:
		%ButtonRemoveWidget.disabled = true
		%ButtonMoveUp.disabled = true
		%ButtonMoveDown.disabled = true
		var errors:PackedStringArray = %UIScreen.start_preview()
		if errors.is_empty():
			_set_status("Preview: scripts are running. Click widgets to test them.")
		else:
			_set_status("%d script error(s): %s" % [errors.size(), "; ".join(errors)], true)
	else:
		%UIScreen.stop_preview()
		_set_status("")
		_select(_selected)

func _set_status(text:String, is_error:bool = false):
	%LabelStatus.text = text
	%LabelStatus.tooltip_text = text
	%LabelStatus.modulate = Color(1, 0.5, 0.5) if is_error else Color(1, 1, 1)

# ---- new / import / export ----

func _on_button_new_pressed():
	if layout.widgets.is_empty(): _new_layout()
	else: _confirm_new.popup_centered()

func _new_layout():
	layout = UILayout.new()
	_reload_layout()
	_set_status("New layout")

func _start_path() -> String:
	var p = Settings.read(SETTINGS_LAST_PATH)
	return str(p) if p != null else ""

func _on_button_import_pressed():
	_exporting = false
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.title = "Import UI Layout"
	var p:String = _start_path()
	if !p.is_empty(): _file_dialog.current_dir = p
	_file_dialog.popup_centered()

func _on_button_export_pressed():
	_exporting = true
	_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.title = "Export UI Layout"
	var p:String = _start_path()
	if !p.is_empty(): _file_dialog.current_dir = p
	_file_dialog.current_file = layout.layout_name + ".json"
	_file_dialog.popup_centered()

func _on_file_selected(path:String):
	Settings.write(SETTINGS_LAST_PATH, path.get_base_dir())
	if _exporting:
		var n:String = path.get_file()
		if n.to_lower().ends_with(".json"): n = n.substr(0, n.length() - 5)
		layout.layout_name = n
		var err:Error = layout.save_to_file(path)
		if err == OK: _set_status("Exported to " + path)
		else: _set_status("Export failed (%s): %s" % [error_string(err), path], true)
	else:
		var l:UILayout = UILayout.load_from_file(path)
		if l == null:
			_set_status("Not a valid UI layout: " + path, true)
			return
		layout = l
		_reload_layout()
		_set_status("Imported " + path)
