extends PanelContainer

# Lists the object combining recipes from CMB.DAT (GameDef.object_combine, see ObjectCombine).

const COLUMNS:Array = ["#", "source 1", "destroyed", "source 2", "destroyed", "result", "raw"]

var object_combine:ObjectCombine = null:
	get(): return object_combine
	set(val):
		object_combine = val
		if is_inside_tree(): _update_recipes()

# game strings used to label objects (GameDef.get_strings()), optional
var strings:StringPack = null:
	get(): return strings
	set(val):
		strings = val
		if is_inside_tree(): _update_recipes()

func _ready():
	_update_recipes()

func _object_text(object_id:int) -> String:
	var object_name:String = ObjectData.object_name(strings, object_id)
	if object_name.is_empty(): return "0x%03x" % object_id
	return str("0x%03x " % object_id, object_name)

func _update_recipes():
	var tree:Tree = %TreeRecipes
	tree.clear()
	tree.columns = COLUMNS.size()
	for c in range(COLUMNS.size()):
		tree.set_column_title(c, COLUMNS[c])
		tree.set_column_title_alignment(c, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_expand(c, false)
		tree.set_column_clip_content(c, false)
	if object_combine == null:
		%LabelInfo.text = "No combining recipes loaded."
		return
	%LabelInfo.text = str(object_combine.recipes.size(), " combining recipes. Applying either source to the other makes the result.")
	
	var root:TreeItem = tree.create_item()
	var widths:Array = []
	for title in COLUMNS: widths.append(title.length())
	for i in range(object_combine.recipes.size()):
		var recipe:ObjectCombine.Recipe = object_combine.recipes[i]
		var raw:PackedStringArray = PackedStringArray()
		for w in recipe.raw: raw.append("%04x" % w)
		var cells:Array = [
			str(i),
			_object_text(recipe.source1),
			"yes" if recipe.source1_destroyed else "no",
			_object_text(recipe.source2),
			"yes" if recipe.source2_destroyed else "no",
			_object_text(recipe.result),
			" ".join(raw),
		]
		var item:TreeItem = tree.create_item(root)
		for c in range(cells.size()):
			item.set_text(c, cells[c])
			widths[c] = maxi(widths[c], cells[c].length())
	
	var char_width:float = tree.get_theme_font("font").get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, tree.get_theme_font_size("font_size")).x
	for c in range(COLUMNS.size()):
		tree.set_column_custom_minimum_width(c, int(widths[c] * char_width) + 16)
