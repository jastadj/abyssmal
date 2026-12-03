extends PanelContainer

# Browses the OBJECTS.DAT tables (GameDef.object_data, see ObjectData).

const TABLE_LABELS:Dictionary = {
	ObjectData.MELEE_WEAPONS: "Melee weapons",
	ObjectData.RANGED_WEAPONS: "Ranged weapons",
	ObjectData.ARMOUR: "Armour and wearables",
	ObjectData.CRITTERS: "Critters",
	ObjectData.CONTAINERS: "Containers",
	ObjectData.LIGHT_SOURCES: "Light sources",
	ObjectData.FOOD: "Food nutrition",
	ObjectData.JEWELRY: "Jewelry",
	ObjectData.ANIMATION_OBJECTS: "Animation objects",
}

# fields holding an object id, shown with that object's name
const OBJECT_ID_FIELDS:Array = ["ammo_object"]

# table name -> table Dictionary (GameDef.object_data)
var object_data:Dictionary = {}:
	get(): return object_data
	set(val):
		object_data = val
		if is_inside_tree(): _update_tables()

# game strings used to label objects (GameDef.get_strings()), optional
var strings:StringPack = null:
	get(): return strings
	set(val):
		strings = val
		if is_inside_tree(): _update_entries()

var _table_names:Array = []
var _table:String = ""

func _ready():
	object_data = object_data

func _update_tables():
	%ItemListTables.clear()
	_table_names = object_data.keys()
	for table_name in _table_names:
		var table:Dictionary = object_data[table_name]
		%ItemListTables.add_item(str(TABLE_LABELS.get(table_name, table_name), " (", table["entries"].size(), ")"))
	_table = ""
	if !_table_names.is_empty():
		%ItemListTables.select(0)
		_table = _table_names[0]
	_update_entries()

func _value_text(value) -> String:
	if value is int:
		if %CheckBoxHex.button_pressed and value >= 0: return "0x%02x" % value
		return str(value)
	return str(value)

func _raw_text(raw:PackedByteArray) -> String:
	var parts:PackedStringArray = PackedStringArray()
	for b in raw: parts.append("%02x" % b)
	return " ".join(parts)

func _update_entries():
	var tree:Tree = %TreeEntries
	tree.clear()
	if !object_data.has(_table):
		tree.columns = 1
		tree.set_column_title(0, "")
		%LabelInfo.text = "No object data loaded." if object_data.is_empty() else ""
		return
	var table:Dictionary = object_data[_table]
	var entries:Array = table["entries"]
	%LabelInfo.text = str(TABLE_LABELS.get(_table, _table), ": ", entries.size(), " entries of ", table["entry_size"],
		" bytes at offset 0x%04x" % table["offset"], ", objects 0x%03x" % table["first_object"],
		"-0x%03x" % (table["first_object"] + entries.size() - 1))
	
	# columns: index, object id, name, decoded fields, raw bytes
	var fields:Array = []
	if !entries.is_empty():
		for key in entries[0].keys():
			if key != "object_id" and key != "raw": fields.append(key)
	var is_critters:bool = _table == ObjectData.CRITTERS
	var titles:Array = ["#", "object", "name"]
	if is_critters: titles.append("generic name")
	titles.append_array(fields)
	titles.append("raw")
	tree.columns = titles.size()
	for c in range(titles.size()):
		tree.set_column_title(c, titles[c])
		tree.set_column_title_alignment(c, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_expand(c, false)
		tree.set_column_clip_content(c, false)
	
	var root:TreeItem = tree.create_item()
	var widths:Array = []
	for title in titles: widths.append(title.length())
	for i in range(entries.size()):
		var entry:Dictionary = entries[i]
		var cells:Array = [str(i), "0x%03x" % entry["object_id"], ObjectData.object_name(strings, entry["object_id"])]
		if is_critters: cells.append(ObjectData.critter_generic_name(strings, entry.get("generic_name", 0)))
		for key in fields:
			var value = entry[key]
			if OBJECT_ID_FIELDS.has(key) and value is int:
				cells.append("-" if value < 0 else str("0x%03x " % value, ObjectData.object_name(strings, value)))
			else:
				cells.append(_value_text(value))
		cells.append(_raw_text(entry["raw"]))
		var item:TreeItem = tree.create_item(root)
		for c in range(cells.size()):
			item.set_text(c, cells[c])
			widths[c] = maxi(widths[c], cells[c].length())
	
	# size columns to their content, the tree scrolls horizontally for wide tables
	var char_width:float = tree.get_theme_font("font").get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, tree.get_theme_font_size("font_size")).x
	for c in range(titles.size()):
		tree.set_column_custom_minimum_width(c, int(widths[c] * char_width) + 16)

func _on_item_list_tables_item_selected(index: int) -> void:
	_table = _table_names[index]
	_update_entries()

func _on_check_box_hex_toggled(_toggled_on: bool) -> void:
	_update_entries()
