class_name UIScreen
extends Node2D

## Shows a UILayout on a 320x200 screen.
## Edit mode: left click selects a widget, left drag moves it.
## Preview mode: widget scripts run and receive mouse events.

signal widget_selected(index:int) # -1 when nothing is selected
signal widget_moved(index:int)

const COLOR_BACKGROUND := Color(0, 0, 0)
const COLOR_BORDER := Color(1, 0.85, 0.2)

var gamedef:GameDef = null
var layout:UILayout = null
var edit_mode:bool = true
var selected_index:int = -1

var _widgets:Array[UIWidget] = []
var _dragging:bool = false
var _drag_offset := Vector2()
var _hover:UIWidget = null
var _pressed:UIWidget = null

func rebuild() -> void:
	for w in _widgets:
		remove_child(w)
		w.queue_free()
	_widgets.clear()
	_hover = null
	_pressed = null
	_dragging = false
	if layout:
		for wdef in layout.widgets:
			var w := UIWidget.new(wdef, self)
			add_child(w)
			_widgets.append(w)
	_apply_selection()
	queue_redraw()

func refresh_widget(index:int) -> void:
	if index >= 0 and index < _widgets.size():
		_widgets[index].reset_from_def()

func get_widget(widget_name:String) -> UIWidget:
	for w in _widgets:
		if w.widget_name == widget_name: return w
	return null

func get_archives(source:String) -> Array:
	if gamedef == null: return []
	if source == UILayout.SOURCE_BITMAPS: return gamedef.bitmaps
	return gamedef.graphics

func find_image(source:String, archive:String, index:int) -> IndexedImage:
	for a:ImageArchive in get_archives(source):
		if a.archive_name == archive:
			if index >= 0 and index < a.images.size(): return a.images[index]
			return null
	return null

func set_selected(index:int) -> void:
	selected_index = index
	_apply_selection()

func _apply_selection() -> void:
	for i in range(_widgets.size()):
		_widgets[i].selected = edit_mode and i == selected_index

## Starts running widget scripts. Returns any script errors.
func start_preview() -> PackedStringArray:
	edit_mode = false
	rebuild()
	var errors := PackedStringArray()
	for w in _widgets:
		var e:String = w.load_script()
		if !e.is_empty():
			errors.append(e)
			push_error(e)
	for w in _widgets:
		w.call_script("_on_ready")
	return errors

func stop_preview() -> void:
	edit_mode = true
	rebuild()

func widget_at(pos:Vector2) -> UIWidget:
	for i in range(_widgets.size() - 1, -1, -1):
		var w:UIWidget = _widgets[i]
		if w.visible and Rect2(w.position, Vector2(w.get_size())).has_point(pos):
			return w
	return null

func _process(delta:float) -> void:
	if edit_mode: return
	for w in _widgets:
		w.call_script("_on_update", [delta])

func _draw():
	var r := Rect2(Vector2.ZERO, Vector2(UILayout.SCREEN_SIZE))
	draw_rect(r, COLOR_BACKGROUND)
	draw_rect(r, COLOR_BORDER, false, -1)

func _unhandled_input(event:InputEvent) -> void:
	if layout == null: return
	var mouse:Vector2 = get_local_mouse_position()
	if edit_mode: _edit_input(event, mouse)
	else: _preview_input(event, mouse)

func _edit_input(event:InputEvent, mouse:Vector2) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var w:UIWidget = widget_at(mouse)
			var idx:int = _widgets.find(w) if w else -1
			if idx != selected_index:
				set_selected(idx)
				widget_selected.emit(idx)
			if w:
				_dragging = true
				_drag_offset = mouse - w.position
			get_viewport().set_input_as_handled()
		elif _dragging:
			_dragging = false
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		# release may have happened outside the view
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0 or selected_index < 0:
			_dragging = false
			return
		var w:UIWidget = _widgets[selected_index]
		var p := Vector2i((mouse - _drag_offset).round())
		if p != w.get_pos():
			w.position = Vector2(p)
			layout.widgets[selected_index].position = p
			widget_moved.emit(selected_index)
		get_viewport().set_input_as_handled()

func _preview_input(event:InputEvent, mouse:Vector2) -> void:
	if event is InputEventMouseMotion:
		var w:UIWidget = widget_at(mouse)
		if w != _hover:
			if _hover: _hover.call_script("_on_mouse_exit")
			_hover = w
			if w: w.call_script("_on_mouse_enter")
	elif event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT):
		if event.pressed:
			var w:UIWidget = widget_at(mouse)
			if w:
				_pressed = w
				w.call_script("_on_click", [event.button_index, Vector2i(mouse - w.position)])
				# right button still pans the camera
				if event.button_index == MOUSE_BUTTON_LEFT:
					get_viewport().set_input_as_handled()
		elif _pressed:
			var w:UIWidget = _pressed
			_pressed = null
			w.call_script("_on_release", [event.button_index, Vector2i(mouse - w.position)])
