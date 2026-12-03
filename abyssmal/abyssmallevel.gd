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

# --- editing ---

# put an object inside another object (OBJECT) or a mob's inventory (MOB), or back in the world (WORLD)
func set_object_parent(obj:AbyssmalObjectInstance, parent_type:AbyssmalInstance.ParentType, parent_id:int = -1) -> void:
	_detach_object(obj)
	obj.parent_type = parent_type
	obj.parent = parent_id if parent_type != AbyssmalInstance.ParentType.WORLD else -1
	match parent_type:
		AbyssmalInstance.ParentType.OBJECT:
			var holder:AbyssmalObjectInstance = get_object(parent_id)
			if holder: holder.contents.append(obj.id)
			else: obj.parent_type = AbyssmalInstance.ParentType.WORLD
		AbyssmalInstance.ParentType.MOB:
			var holder_mob:AbyssmalMobInstance = get_mob(parent_id)
			if holder_mob: holder_mob.inventory.append(obj.id)
			else: obj.parent_type = AbyssmalInstance.ParentType.WORLD
	if obj.parent_type == AbyssmalInstance.ParentType.WORLD: obj.parent = -1

func _detach_object(obj:AbyssmalObjectInstance) -> void:
	match obj.parent_type:
		AbyssmalInstance.ParentType.OBJECT:
			var holder:AbyssmalObjectInstance = get_object(obj.parent)
			if holder: holder.contents.erase(obj.id)
		AbyssmalInstance.ParentType.MOB:
			var holder_mob:AbyssmalMobInstance = get_mob(obj.parent)
			if holder_mob: holder_mob.inventory.erase(obj.id)
	obj.parent_type = AbyssmalInstance.ParentType.WORLD
	obj.parent = -1

# remove an object and everything it holds. Ids of later instances shift down and all references are remapped.
func remove_object(object_id:int) -> void:
	var removed_objects:Dictionary = {}
	var removed_mobs:Dictionary = {}
	_collect_object(object_id, removed_objects, removed_mobs)
	_remove_instances(removed_objects, removed_mobs)

# remove a mob and its inventory
func remove_mob(mob_id:int) -> void:
	var removed_objects:Dictionary = {}
	var removed_mobs:Dictionary = {}
	_collect_mob(mob_id, removed_objects, removed_mobs)
	_remove_instances(removed_objects, removed_mobs)

func _collect_object(object_id:int, removed_objects:Dictionary, removed_mobs:Dictionary) -> void:
	var obj:AbyssmalObjectInstance = get_object(object_id)
	if obj == null or removed_objects.has(object_id): return
	removed_objects[object_id] = true
	for child in obj.contents: _collect_object(child, removed_objects, removed_mobs)
	for mob_id in obj.linked_mobs: _collect_mob(mob_id, removed_objects, removed_mobs)

func _collect_mob(mob_id:int, removed_objects:Dictionary, removed_mobs:Dictionary) -> void:
	var mob:AbyssmalMobInstance = get_mob(mob_id)
	if mob == null or removed_mobs.has(mob_id): return
	removed_mobs[mob_id] = true
	for child in mob.inventory: _collect_object(child, removed_objects, removed_mobs)

func _remove_instances(removed_objects:Dictionary, removed_mobs:Dictionary) -> void:
	if removed_objects.is_empty() and removed_mobs.is_empty(): return
	var object_map:Dictionary = {} # old id -> new id
	var kept_objects:Array[AbyssmalObjectInstance] = []
	for obj in objects:
		if removed_objects.has(obj.id): continue
		object_map[obj.id] = kept_objects.size()
		kept_objects.append(obj)
	var mob_map:Dictionary = {}
	var kept_mobs:Array[AbyssmalMobInstance] = []
	for mob in mobs:
		if removed_mobs.has(mob.id): continue
		mob_map[mob.id] = kept_mobs.size()
		kept_mobs.append(mob)
	objects = kept_objects
	mobs = kept_mobs
	for obj in objects:
		obj.id = object_map[obj.id]
		_remap_parent(obj, object_map, mob_map)
		obj.contents = _remap_ids(obj.contents, object_map)
		obj.linked_mobs = _remap_ids(obj.linked_mobs, mob_map)
	for mob in mobs:
		mob.id = mob_map[mob.id]
		_remap_parent(mob, object_map, mob_map)
		mob.inventory = _remap_ids(mob.inventory, object_map)
		if mob.goal_target >= 0: mob.goal_target = mob_map.get(mob.goal_target, -1)

static func _remap_parent(instance:AbyssmalInstance, object_map:Dictionary, mob_map:Dictionary) -> void:
	match instance.parent_type:
		AbyssmalInstance.ParentType.OBJECT: instance.parent = object_map.get(instance.parent, -1)
		AbyssmalInstance.ParentType.MOB: instance.parent = mob_map.get(instance.parent, -1)
	if instance.parent < 0:
		instance.parent_type = AbyssmalInstance.ParentType.WORLD
		instance.parent = -1

static func _remap_ids(ids:Array[int], id_map:Dictionary) -> Array[int]:
	var result:Array[int] = []
	for old_id in ids:
		if id_map.has(old_id): result.append(id_map[old_id])
	return result
