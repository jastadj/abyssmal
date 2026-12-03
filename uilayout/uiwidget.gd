class_name UIWidget
extends Node2D

## Runtime node for one widget on a UIScreen. Widget scripts control it.

const PLACEHOLDER_SIZE := Vector2i(16, 16)
const PALETTE_SHADER:Shader = preload("res://shaders/palette_rotation_uw1.gdshader")
const COLOR_PLACEHOLDER := Color(1, 0, 1, 0.35)
const COLOR_PLACEHOLDER_BORDER := Color(1, 0, 1)
const COLOR_SELECTED := Color(0, 1, 1)

var def:UILayout.WidgetDef = null
var screen:UIScreen = null
var script_instance:UIWidgetScript = null

var selected:bool = false:
	get(): return selected
	set(val):
		selected = val
		queue_redraw()

var widget_name:String:
	get(): return def.name if def else ""

var _source:String = UILayout.SOURCE_GRAPHICS
var _archive:String = ""
var _image_index:int = 0
var _sprite:Sprite2D = null
var _has_image:bool = false

func _init(widget_def:UILayout.WidgetDef, owner_screen:UIScreen):
	def = widget_def
	screen = owner_screen
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.show_behind_parent = true # so selection outline draws on top
	var mat := ShaderMaterial.new()
	mat.shader = PALETTE_SHADER
	_sprite.material = mat
	add_child(_sprite)
	reset_from_def()

## Restore position and image from the layout definition.
func reset_from_def() -> void:
	position = Vector2(def.position)
	_source = def.source
	_archive = def.archive
	_image_index = def.image_index
	_update_image()

# ---- script API ----

func set_image(image_index:int, archive:String = "", source:String = "") -> void:
	if !source.is_empty(): _source = source
	if !archive.is_empty(): _archive = archive
	_image_index = image_index
	_update_image()

func get_image_index() -> int:
	return _image_index

func get_archive() -> String:
	return _archive

func move_to(pos:Vector2i) -> void:
	position = Vector2(pos)

func get_pos() -> Vector2i:
	return Vector2i(position)

func get_size() -> Vector2i:
	if _has_image and _sprite.texture:
		return Vector2i(_sprite.texture.get_size())
	return PLACEHOLDER_SIZE

func get_rect() -> Rect2i:
	return Rect2i(get_pos(), get_size())

# ---- scripting ----

## Compiles the widget's script. Returns an error message, or "" on success.
func load_script() -> String:
	script_instance = null
	if def.script_source.strip_edges().is_empty():
		return ""
	var scr := GDScript.new()
	scr.source_code = def.script_source
	var err:Error = scr.reload()
	if err != OK:
		return "%s: script failed to compile (see Output for details)" % def.name
	var inst = scr.new()
	if not (inst is UIWidgetScript):
		if inst is Object and not (inst is RefCounted): inst.free()
		return "%s: script must start with 'extends UIWidgetScript'" % def.name
	inst.widget = self
	script_instance = inst
	return ""

func call_script(method:StringName, args:Array = []) -> void:
	if script_instance and script_instance.has_method(method):
		script_instance.callv(method, args)

# ---- drawing ----

func _update_image() -> void:
	_has_image = false
	var img:IndexedImage = null
	if screen: img = screen.find_image(_source, _archive, _image_index)
	var gd:GameDef = screen.gamedef if screen else null
	if img == null or img.texture == null or gd == null or gd.palette == null:
		_sprite.texture = null
		queue_redraw()
		return
	_sprite.texture = img.texture
	var mat := _sprite.material as ShaderMaterial
	mat.set_shader_parameter("palette_texture", gd.palette.texture)
	mat.set_shader_parameter("palette_index", img.palette_index)
	mat.set_shader_parameter("has_mapper", false)
	if img.uses_auxpalette() and gd.aux_palette:
		mat.set_shader_parameter("aux_palette_texture", gd.aux_palette.texture)
		mat.set_shader_parameter("aux_palette", img.aux_palette)
		mat.set_shader_parameter("has_aux_palette", true)
	else:
		mat.set_shader_parameter("has_aux_palette", false)
	_has_image = true
	queue_redraw()

func _draw():
	var r := Rect2(Vector2.ZERO, Vector2(get_size()))
	if !_has_image:
		draw_rect(r, COLOR_PLACEHOLDER)
		draw_rect(r, COLOR_PLACEHOLDER_BORDER, false, -1)
	if selected:
		draw_rect(r, COLOR_SELECTED, false, -1)
