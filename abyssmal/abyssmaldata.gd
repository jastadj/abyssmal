class_name AbyssmalData
extends RefCounted

# All converted abyssmal data: the static object and mob master lists and the levels.
# Built from the raw game data by AbyssmalConverter.convert_gamedef() (GameDef.abyssmal after loading).

var objects:Array[AbyssmalObject] = [] # master object list, sorted by item id
var mobs:Array[AbyssmalMob] = []       # master mob list, sorted by item id
var levels:Array[AbyssmalLevel] = []
var _objects_by_item_id:Dictionary = {} # item id -> AbyssmalObject
var _mobs_by_item_id:Dictionary = {}    # item id -> AbyssmalMob

func add_object(definition:AbyssmalObject) -> void:
	if _objects_by_item_id.has(definition.item_id):
		objects.erase(_objects_by_item_id[definition.item_id])
	_objects_by_item_id[definition.item_id] = definition
	objects.append(definition)

func add_mob(definition:AbyssmalMob) -> void:
	if _mobs_by_item_id.has(definition.item_id):
		mobs.erase(_mobs_by_item_id[definition.item_id])
	_mobs_by_item_id[definition.item_id] = definition
	mobs.append(definition)

func get_object(item_id:int) -> AbyssmalObject:
	return _objects_by_item_id.get(item_id, null)

func get_mob(item_id:int) -> AbyssmalMob:
	return _mobs_by_item_id.get(item_id, null)

# object or mob definition for any item id
func get_definition(item_id:int) -> AbyssmalDefinition:
	if _mobs_by_item_id.has(item_id): return _mobs_by_item_id[item_id]
	return _objects_by_item_id.get(item_id, null)

# objects with a flag set, e.g. get_objects_with_flag(AbyssmalObject.Flag.FOOD)
func get_objects_with_flag(flag:AbyssmalObject.Flag) -> Array[AbyssmalObject]:
	var found:Array[AbyssmalObject] = []
	for definition in objects:
		if definition.has_flag(flag): found.append(definition)
	return found

func get_level(level_number:int) -> AbyssmalLevel:
	for level in levels:
		if level.level_number == level_number: return level
	return null
