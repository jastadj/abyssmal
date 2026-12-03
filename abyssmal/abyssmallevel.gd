class_name AbyssmalLevel
extends RefCounted

# A dungeon level: a grid of AbyssmalCell plus level scoped lists of object and mob instances.
# Cells hold no object or mob data. Instance ids are their index in "objects" / "mobs", and the
# parent / contents / inventory links between instances use those ids.
# Cell (x, y) is at index y * size.x + x, y = 0 is the south row.

const DEFAULT_SIZE:Vector2i = Vector2i(64, 64)

var level_number:int = 0                # 0 based
var size:Vector2i = DEFAULT_SIZE
var cells:Array[AbyssmalCell] = []
var ceiling_texture:int = 0             # F32.TR texture id
var door_textures:PackedInt32Array = PackedInt32Array() # DOORS.GR image ids used by this level's doors
var objects:Array[AbyssmalObjectInstance] = []
var mobs:Array[AbyssmalMobInstance] = []

func init_cells(new_size:Vector2i = DEFAULT_SIZE) -> void:
	size = new_size
	cells.clear()
	cells.resize(size.x * size.y)
	for i in range(cells.size()):
		cells[i] = AbyssmalCell.new()

func cell_index(x:int, y:int) -> int:
	return y * size.x + x

func is_inside(x:int, y:int) -> bool:
	return x >= 0 and y >= 0 and x < size.x and y < size.y

func get_cell(x:int, y:int) -> AbyssmalCell:
	if !is_inside(x, y): return null
	return cells[cell_index(x, y)]

func get_object(object_id:int) -> AbyssmalObjectInstance:
	if object_id < 0 or object_id >= objects.size(): return null
	return objects[object_id]

func get_mob(mob_id:int) -> AbyssmalMobInstance:
	if mob_id < 0 or mob_id >= mobs.size(): return null
	return mobs[mob_id]

# add an instance, setting its id
func add_object(instance:AbyssmalObjectInstance) -> int:
	instance.id = objects.size()
	objects.append(instance)
	return instance.id

func add_mob(instance:AbyssmalMobInstance) -> int:
	instance.id = mobs.size()
	mobs.append(instance)
	return instance.id

# objects lying in the world on a cell
func get_objects_at(x:int, y:int) -> Array[AbyssmalObjectInstance]:
	var found:Array[AbyssmalObjectInstance] = []
	var cell_tile:Vector2i = Vector2i(x, y)
	for obj in objects:
		if obj.is_in_world() and obj.tile == cell_tile: found.append(obj)
	return found

# mobs standing in the world on a cell
func get_mobs_at(x:int, y:int) -> Array[AbyssmalMobInstance]:
	var found:Array[AbyssmalMobInstance] = []
	var cell_tile:Vector2i = Vector2i(x, y)
	for mob in mobs:
		if mob.is_in_world() and mob.tile == cell_tile: found.append(mob)
	return found

func get_contents(instance:AbyssmalObjectInstance) -> Array[AbyssmalObjectInstance]:
	var found:Array[AbyssmalObjectInstance] = []
	if instance == null: return found
	for object_id in instance.contents:
		var obj:AbyssmalObjectInstance = get_object(object_id)
		if obj: found.append(obj)
	return found

func get_inventory(mob:AbyssmalMobInstance) -> Array[AbyssmalObjectInstance]:
	var found:Array[AbyssmalObjectInstance] = []
	if mob == null: return found
	for object_id in mob.inventory:
		var obj:AbyssmalObjectInstance = get_object(object_id)
		if obj: found.append(obj)
	return found
