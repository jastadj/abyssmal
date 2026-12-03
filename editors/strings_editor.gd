extends PanelContainer

# known UW1 string blocks ("data formats.txt" 5.1)
const BLOCK_NAMES:Dictionary = {
	0x0001: "general UI",
	0x0002: "character creation, mantras",
	0x0003: "books, scrolls",
	0x0004: "object descriptions",
	0x0005: "object look descriptions, qualities",
	0x0006: "spell names",
	0x0007: "conversation partner names",
	0x0008: "text on walls, signs",
	0x0009: "text trap messages",
	0x000a: "wall/floor descriptions",
	0x0018: "debugging",
	0x0c00: "intro cutscene",
	0x0c01: "ending cutscene",
	0x0c02: "tyball cutscene",
	0x0c03: "arial cutscene",
	0x0c18: "dream cutscene 1",
	0x0c19: "dream cutscene 2",
}

# language -> StringPack
var strings:Dictionary = {}:
	get(): return strings
	set(val):
		strings = val
		if is_inside_tree(): _update_languages()

var _language:String = ""
var _block_numbers:Array = []
var _block:int = -1
var _shown_indices:PackedInt32Array = PackedInt32Array() # string list row -> string index
var _string_index:int = -1
var _updating_text:bool = false

func _ready():
	strings = strings

func _get_pack() -> StringPack:
	return strings.get(_language, null)

static func block_name(block:int) -> String:
	if BLOCK_NAMES.has(block): return BLOCK_NAMES[block]
	if block >= 0x0c1a and block <= 0x0c21: return "garamon cutscene"
	if block >= 0x0e00: return str("conversation ", block - 0x0e00)
	return ""

func _update_languages():
	%OptionButtonLanguage.clear()
	var languages:Array = strings.keys()
	languages.sort()
	for language in languages:
		%OptionButtonLanguage.add_item(language)
	if languages.is_empty():
		_language = ""
	else:
		var idx:int = maxi(languages.find(GameDef.DEFAULT_LANGUAGE), 0)
		%OptionButtonLanguage.select(idx)
		_language = languages[idx]
	_update_blocks()

func _update_blocks():
	%ItemListBlocks.clear()
	_block_numbers = []
	_block = -1
	var pack:StringPack = _get_pack()
	if pack:
		_block_numbers = pack.get_block_numbers()
		for block in _block_numbers:
			var desc:String = block_name(block)
			var label:String = str("%04x" % block, " (", pack.blocks[block].size(), ")")
			if !desc.is_empty(): label += str(" ", desc)
			%ItemListBlocks.add_item(label)
		%LabelInfo.text = str(pack.pack_name, ": ", _block_numbers.size(), " blocks, ", pack.get_string_count(), " strings")
	else:
		%LabelInfo.text = "No strings loaded."
	if !_block_numbers.is_empty():
		%ItemListBlocks.select(0)
		_block = _block_numbers[0]
	_update_strings()

# list text for a string, newlines shown as \n so each string stays on one row
static func _display_text(text:String) -> String:
	return text.replace("\n", "\\n")

func _update_strings():
	%ItemListStrings.clear()
	_shown_indices = PackedInt32Array()
	var pack:StringPack = _get_pack()
	if pack and pack.blocks.has(_block):
		var filter:String = %LineEditFilter.text
		var block_strings:PackedStringArray = pack.blocks[_block]
		for i in range(block_strings.size()):
			if !filter.is_empty() and block_strings[i].findn(filter) < 0: continue
			_shown_indices.append(i)
			%ItemListStrings.add_item(str(i, ": ", _display_text(block_strings[i])))
	_select_string(-1)

func _select_string(index:int):
	_string_index = index
	_updating_text = true
	var pack:StringPack = _get_pack()
	if pack and pack.has_string(_block, index):
		%TextEditString.text = pack.get_string(_block, index)
		%TextEditString.editable = true
		%LabelString.text = str("Block %04x" % _block, ", string ", index, ":")
	else:
		%TextEditString.text = ""
		%TextEditString.editable = false
		%LabelString.text = "No string selected."
	_updating_text = false

func _on_option_button_language_item_selected(index: int) -> void:
	_language = %OptionButtonLanguage.get_item_text(index)
	_update_blocks()

func _on_item_list_blocks_item_selected(index: int) -> void:
	_block = _block_numbers[index]
	_update_strings()

func _on_line_edit_filter_text_changed(_new_text: String) -> void:
	_update_strings()

func _on_item_list_strings_item_selected(index: int) -> void:
	_select_string(_shown_indices[index])

# edits are kept in memory (StringPack), they are not written back to STRINGS.PAK
func _on_text_edit_string_text_changed() -> void:
	if _updating_text: return
	var pack:StringPack = _get_pack()
	if pack == null or !pack.has_string(_block, _string_index): return
	pack.set_string(_block, _string_index, %TextEditString.text)
	var row:int = _shown_indices.find(_string_index)
	if row >= 0:
		%ItemListStrings.set_item_text(row, str(_string_index, ": ", _display_text(%TextEditString.text)))
