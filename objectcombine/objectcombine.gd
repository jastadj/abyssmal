class_name ObjectCombine
extends RefCounted

# Object combining recipes from CMB.DAT ("uw-formats.txt" section 6.4).
# The file is a table of 3 u16 words per recipe: source1, source2, result, ended by 3 zero words.
# The low 9 bits of each word are the object id. The top bit of a source word is set when that
# source is destroyed by the combination. Applying either source to the other makes the result.
# Verified against UW1 data (2026-12-03): 60 bytes, 9 recipes plus the terminator, bits 9-14 are
# always 0 and the result word's top bit is never set. [uw2] empty slots are 3 0xffff words, skipped.

const OBJECT_ID_MASK:int = 0x01ff
const DESTROYED_BIT:int = 0x8000
const EMPTY_WORD:int = 0xffff

class Recipe:
	var source1:int = 0
	var source1_destroyed:bool = false
	var source2:int = 0
	var source2_destroyed:bool = false
	var result:int = 0
	var raw:PackedInt32Array = PackedInt32Array() # the 3 words as stored

var recipes:Array[Recipe] = []

static func load_from_binary(filepath:String) -> ObjectCombine:
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if data.size() < 6:
		printerr("ObjectCombine: unable to read ", filepath, " (", data.size(), " bytes)")
		return null
	var combine:ObjectCombine = ObjectCombine.new()
	var terminated:bool = false
	var pos:int = 0
	while pos + 6 <= data.size():
		var w1:int = data.decode_u16(pos)
		var w2:int = data.decode_u16(pos + 2)
		var w3:int = data.decode_u16(pos + 4)
		pos += 6
		if w1 == 0 and w2 == 0 and w3 == 0:
			terminated = true
			break
		if w1 == EMPTY_WORD and w2 == EMPTY_WORD and w3 == EMPTY_WORD: continue
		var recipe:Recipe = Recipe.new()
		recipe.source1 = w1 & OBJECT_ID_MASK
		recipe.source1_destroyed = (w1 & DESTROYED_BIT) != 0
		recipe.source2 = w2 & OBJECT_ID_MASK
		recipe.source2_destroyed = (w2 & DESTROYED_BIT) != 0
		recipe.result = w3 & OBJECT_ID_MASK
		recipe.raw = PackedInt32Array([w1, w2, w3])
		combine.recipes.append(recipe)
	if !terminated: print("ObjectCombine: ", filepath, " has no terminating entry, read ", combine.recipes.size(), " recipes")
	return combine

# recipes that use an object as either source
func recipes_using(object_id:int) -> Array[Recipe]:
	var found:Array[Recipe] = []
	for recipe in recipes:
		if recipe.source1 == object_id or recipe.source2 == object_id: found.append(recipe)
	return found

# recipes that make an object
func recipes_making(object_id:int) -> Array[Recipe]:
	var found:Array[Recipe] = []
	for recipe in recipes:
		if recipe.result == object_id: found.append(recipe)
	return found
