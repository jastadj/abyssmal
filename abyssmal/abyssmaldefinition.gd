class_name AbyssmalDefinition
extends RefCounted

# Static data shared by every instance of one item id. Base class of AbyssmalObject (items, scenery,
# traps...) and AbyssmalMob (NPCs / critters). Instances in a level point at one of these.
#
# The item id is the key into the game data:
#   image  -> OBJECTS.GR image index (image_index, the item id by default, can be changed)
#   name   -> game strings block 4, string index (name_string_index, same value as the item id)

const NAME_STRING_BLOCK:int = 4
const IMAGE_ARCHIVE:String = "DATA/OBJECTS.GR"

var item_id:int = -1
var name:String = ""          # "hand axe"
var article:String = ""       # "a", "an", "some" or empty
var plural_name:String = ""   # "hand axes", same as name when the string has no plural

# common properties (COMOBJ.DAT)
var height:int = 0            # about half the sprite height in pixels, 0 = no collision
var radius:int = 0
var mass:int = 0              # 0.1 stones
var value:int = 0             # monetary value
var quality_class:int = 0
var quality_type:int = 0
var has_look_description:bool = false
var common_raw:PackedByteArray = PackedByteArray() # the 11 COMOBJ.DAT bytes, for the undecoded parts
var image_index:int = -1      # OBJECTS.GR image, -1 = none

var name_string_index:int:
	get: return item_id

# "a hand axe"
func get_display_name() -> String:
	if article.is_empty(): return name
	return str(article, " ", name)

# split a block 4 string ("a_hand axe&hand axes") into article, name and plural
func set_names_from_string(text:String) -> void:
	var singular:String = text
	plural_name = ""
	var amp:int = text.find("&")
	if amp >= 0:
		singular = text.substr(0, amp)
		plural_name = text.substr(amp + 1)
	article = ""
	var underscore:int = singular.find("_")
	if underscore >= 0:
		article = singular.substr(0, underscore)
		singular = singular.substr(underscore + 1)
	name = singular
	if plural_name.is_empty(): plural_name = name

# raw block 4 string for this item id
func get_name_string(gamedef:GameDef, language:String = GameDef.DEFAULT_LANGUAGE) -> String:
	if gamedef == null: return ""
	return gamedef.get_string(NAME_STRING_BLOCK, name_string_index, language)

# OBJECTS.GR image for this definition, null if it has none or the archive isn't loaded
func get_image(gamedef:GameDef) -> IndexedImage:
	return get_object_image(gamedef, image_index)

# the OBJECTS.GR archive, null if not loaded
static func get_image_archive(gamedef:GameDef) -> ImageArchive:
	if gamedef == null: return null
	for archive in gamedef.graphics:
		if archive.archive_name == IMAGE_ARCHIVE: return archive
	return null

static func get_object_image(gamedef:GameDef, index:int) -> IndexedImage:
	var archive:ImageArchive = get_image_archive(gamedef)
	if archive == null or index < 0 or index >= archive.images.size(): return null
	return archive.images[index]
