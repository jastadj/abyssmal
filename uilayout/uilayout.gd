class_name UILayout
extends RefCounted

## A UI screen layout: widgets placed on the 320x200 game screen.
## Saved as a JSON file. Each widget's script is written to its own .gd file
## (path stored relative to the JSON file), so layouts and scripts can be
## edited, replaced or added by mods.

const FORMAT_ID:String = "abyssmal-ui-layout"
const FORMAT_VERSION:int = 1
const SCREEN_SIZE := Vector2i(320, 200)

const SOURCE_GRAPHICS:String = "graphics"
const SOURCE_BITMAPS:String = "bitmaps"

const DEFAULT_SCRIPT:String = "extends UIWidgetScript\n\nfunc _on_ready() -> void:\n\tpass\n\nfunc _on_click(button:int, pos:Vector2i) -> void:\n\tprint(widget.widget_name, \" clicked at \", pos)\n"

class WidgetDef:
	var name:String = "widget"
	var source:String = "graphics" # "graphics" or "bitmaps"
	var archive:String = "" # archive name, e.g. "DATA/BUTTONS.GR"
	var image_index:int = 0
	var position := Vector2i()
	var script_file:String = "" # relative to the layout file
	var script_source:String = ""

var layout_name:String = "new_layout"
var widgets:Array[WidgetDef] = []

func add_widget(base_name:String = "widget") -> WidgetDef:
	var w := WidgetDef.new()
	w.name = make_unique_name(base_name)
	w.script_source = DEFAULT_SCRIPT
	widgets.append(w)
	return w

func get_widget(widget_name:String) -> WidgetDef:
	for w in widgets:
		if w.name == widget_name: return w
	return null

func make_unique_name(base_name:String, ignore:WidgetDef = null) -> String:
	base_name = base_name.strip_edges()
	if base_name.is_empty(): base_name = "widget"
	var n:String = base_name
	var i:int = 1
	while _name_taken(n, ignore):
		n = "%s_%d" % [base_name, i]
		i += 1
	return n

func _name_taken(n:String, ignore:WidgetDef) -> bool:
	for w in widgets:
		if w != ignore and w.name == n: return true
	return false

func to_dict() -> Dictionary:
	var arr:Array = []
	for w in widgets:
		arr.append({
			"name": w.name,
			"source": w.source,
			"archive": w.archive,
			"image": w.image_index,
			"x": w.position.x,
			"y": w.position.y,
			"script": w.script_file,
		})
	return {
		"format": FORMAT_ID,
		"version": FORMAT_VERSION,
		"name": layout_name,
		"resolution": [SCREEN_SIZE.x, SCREEN_SIZE.y],
		"widgets": arr,
	}

## Writes the layout JSON to path, and each widget script next to it.
func save_to_file(path:String) -> Error:
	var dir:String = path.get_base_dir()
	for w in widgets:
		if w.script_source.strip_edges().is_empty():
			w.script_file = ""
			continue
		if w.script_file.is_empty() or !_is_safe_relative_path(w.script_file):
			w.script_file = "scripts/%s.gd" % _safe_file_name(w.name)
		var script_path:String = dir.path_join(w.script_file)
		DirAccess.make_dir_recursive_absolute(script_path.get_base_dir())
		var sf:FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
		if sf == null:
			printerr("UILayout: unable to write script ", script_path)
			return FileAccess.get_open_error()
		sf.store_string(w.script_source)
		sf.close()
	var f:FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		printerr("UILayout: unable to write ", path)
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t", false))
	f.close()
	print("UILayout: saved ", path)
	return OK

static func load_from_file(path:String) -> UILayout:
	if !FileAccess.file_exists(path):
		printerr("UILayout: file not found ", path)
		return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if !(d is Dictionary) or str(d.get("format", "")) != FORMAT_ID:
		printerr("UILayout: not a UI layout file ", path)
		return null
	var layout := UILayout.new()
	layout.layout_name = str(d.get("name", path.get_file().get_basename()))
	var dir:String = path.get_base_dir()
	var list = d.get("widgets", [])
	if list is Array:
		for wd in list:
			if !(wd is Dictionary): continue
			var w := WidgetDef.new()
			w.name = layout.make_unique_name(str(wd.get("name", "widget")))
			w.source = SOURCE_BITMAPS if str(wd.get("source", "")) == SOURCE_BITMAPS else SOURCE_GRAPHICS
			w.archive = str(wd.get("archive", ""))
			w.image_index = int(wd.get("image", 0))
			w.position = Vector2i(int(wd.get("x", 0)), int(wd.get("y", 0)))
			var sfile:String = str(wd.get("script", ""))
			if !sfile.is_empty():
				if _is_safe_relative_path(sfile):
					w.script_file = sfile
					var script_path:String = dir.path_join(sfile)
					if FileAccess.file_exists(script_path):
						w.script_source = FileAccess.get_file_as_string(script_path)
					else:
						printerr("UILayout: missing script ", script_path)
				else:
					printerr("UILayout: ignoring unsafe script path ", sfile)
			layout.widgets.append(w)
	print("UILayout: loaded ", path, ", widgets: ", layout.widgets.size())
	return layout

# Script paths must stay inside the layout's folder.
static func _is_safe_relative_path(p:String) -> bool:
	if p.is_empty() or p.is_absolute_path() or p.contains(":"): return false
	for part in p.replace("\\", "/").split("/"):
		if part == "..": return false
	return true

static func _safe_file_name(n:String) -> String:
	var out:String = ""
	for c in n:
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_" or c == "-":
			out += c
		else:
			out += "_"
	return out if !out.is_empty() else "widget"
