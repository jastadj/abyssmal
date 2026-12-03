class_name AbyssmalConverter
extends RefCounted

# Converts the raw game data loaded by GameDef into AbyssmalData:
#   - one AbyssmalObject per non NPC item id (names from strings block 4, COMOBJ.DAT common properties,
#     OBJECTS.DAT class tables turned into flags + data sections)
#   - one AbyssmalMob per NPC item id (0x40..0x7f, OBJECTS.DAT critter table, ASSOC.ANM animation)
#   - one AbyssmalLevel per Level: cells from the tiles (textures resolved to global ids) and level
#     scoped object / mob instances from the tile object chains
# Objects that are marked in use but can't be reached from any tile chain are dropped (UW1 has one per
# level, object 1, a placeholder for the player).

const ITEM_ID_COUNT:int = 512

static func convert_gamedef(gamedef:GameDef) -> AbyssmalData:
	var data:AbyssmalData = AbyssmalData.new()
	var pack:StringPack = gamedef.get_strings()
	var common:CommonObjectData = gamedef.common_object_data
	if pack == null: printerr("AbyssmalConverter: no strings loaded, definitions will have no names")
	if common == null: printerr("AbyssmalConverter: no common object data loaded")
	if gamedef.object_data.is_empty(): printerr("AbyssmalConverter: no object data loaded")
	
	# OBJECTS.DAT entries by item id
	var class_entries:Dictionary = {} # item id -> [table name, entry Dictionary]
	for table_name in gamedef.object_data:
		for entry in gamedef.object_data[table_name]["entries"]:
			class_entries[entry["object_id"]] = [table_name, entry]
	
	for id in range(ITEM_ID_COUNT):
		var common_entry:CommonObjectData.Entry = common.get_entry(id) if common else null
		var class_entry:Array = class_entries.get(id, [])
		if AbyssmalMob.is_mob_item_id(id):
			data.add_mob(build_mob(id, pack, common_entry, class_entry, gamedef.critteranim))
		else:
			data.add_object(build_object(id, pack, common_entry, class_entry))
	
	for level in gamedef.levels:
		data.levels.append(convert_level(level, data))
	
	print("AbyssmalConverter: ", data.objects.size(), " object definitions, ", data.mobs.size(), " mob definitions, ", data.levels.size(), " levels")
	return data

static func _apply_common(definition:AbyssmalDefinition, entry:CommonObjectData.Entry) -> void:
	if entry == null: return
	definition.height = entry.height
	definition.radius = entry.radius
	definition.mass = entry.mass
	definition.value = entry.value
	definition.quality_class = entry.quality_class
	definition.quality_type = entry.quality_type
	definition.has_look_description = entry.look_description
	definition.common_raw = entry.raw

static func build_object(id:int, pack:StringPack, common:CommonObjectData.Entry, class_entry:Array) -> AbyssmalObject:
	var def:AbyssmalObject = AbyssmalObject.new()
	def.item_id = id
	def.image_index = id
	def.category = AbyssmalObject.get_category(id)
	if pack: def.set_names_from_string(pack.get_string(AbyssmalDefinition.NAME_STRING_BLOCK, id))
	
	if common:
		_apply_common(def, common)
		def.set_flag(AbyssmalObject.Flag.CAN_PICK_UP, common.can_pick_up)
		def.set_flag(AbyssmalObject.Flag.CAN_HAVE_OWNER, common.can_have_owner)
		def.set_flag(AbyssmalObject.Flag.AMMUNITION, common.is_ammunition)
		def.set_flag(AbyssmalObject.Flag.MODEL_3D, common.flags & CommonObjectData.FLAG_3D_MODEL != 0)
		def.set_flag(AbyssmalObject.Flag.SWITCH, common.flags & CommonObjectData.FLAG_SWITCH != 0)
		def.set_flag(AbyssmalObject.Flag.TEMPORARY, common.flags & CommonObjectData.FLAG_TEMPORARY != 0)
	
	if class_entry.size() < 2: return def
	var table:String = class_entry[0]
	var e:Dictionary = class_entry[1]
	def.class_raw = e.get("raw", PackedByteArray())
	if table == ObjectData.MELEE_WEAPONS:
		def.set_flag(AbyssmalObject.Flag.MELEE_WEAPON)
		def.melee.slash = e["slash"]
		def.melee.bash = e["bash"]
		def.melee.stab = e["stab"]
		def.melee.min_charge = e["min_charge"]
		def.melee.max_charge = e["max_charge"]
		def.melee.attack_speed = e["attack_speed"]
		def.melee.skill = e["skill"] as AbyssmalObject.WeaponSkill
		def.melee.durability = e["durability"]
	elif table == ObjectData.RANGED_WEAPONS:
		# launchers name their ammunition, the rest of the table is projectiles (and unused ids)
		if e["ammo_object"] >= 0:
			def.set_flag(AbyssmalObject.Flag.RANGED_WEAPON)
			def.ranged.ammo_item_id = e["ammo_object"]
		elif !def.name.is_empty():
			def.set_flag(AbyssmalObject.Flag.PROJECTILE)
	elif table == ObjectData.ARMOUR:
		# unused ids have no protection and no slot
		if e["protection"] > 0 or e["category"] != 0:
			def.set_flag(AbyssmalObject.Flag.ARMOUR)
			def.armour.protection = e["protection"]
			def.armour.durability = e["durability"]
			def.armour.slot = e["category"] as AbyssmalObject.ArmourSlot
	elif table == ObjectData.CONTAINERS:
		def.set_flag(AbyssmalObject.Flag.CONTAINER)
		def.container.capacity = e["capacity"]
		def.container.accepts = e["accepts"] as AbyssmalObject.ContainerAccepts
		def.container.slots = -1 if e["slots"] == 0xff else e["slots"]
	elif table == ObjectData.LIGHT_SOURCES:
		# the second half of the table is wands, which have no light data
		if AbyssmalObject.get_category(id) == AbyssmalObject.Category.LIGHT:
			def.set_flag(AbyssmalObject.Flag.LIGHT_SOURCE)
			def.light.brightness = e["brightness"]
			def.light.duration = e["duration"]
	elif table == ObjectData.FOOD:
		# alcoholic drinks store nutrition + 0xf0
		def.set_flag(AbyssmalObject.Flag.FOOD)
		var nutrition:int = e["nutrition"]
		def.food.alcoholic = nutrition >= 0xf0
		def.food.satiety = nutrition - 0xf0 if def.food.alcoholic else nutrition
	elif table == ObjectData.JEWELRY:
		def.set_flag(AbyssmalObject.Flag.TREASURE)
		def.treasure.jewelry_value = e["value"]
	elif table == ObjectData.ANIMATION_OBJECTS:
		if e["frame_count"] > 0:
			def.set_flag(AbyssmalObject.Flag.ANIMATION)
			def.animation.start_frame = e["start_frame"]
			def.animation.frame_count = e["frame_count"]
	return def

static func build_mob(id:int, pack:StringPack, common:CommonObjectData.Entry, class_entry:Array, critteranim:CritterAnim) -> AbyssmalMob:
	var def:AbyssmalMob = AbyssmalMob.new()
	def.item_id = id
	def.image_index = id
	if pack: def.set_names_from_string(pack.get_string(AbyssmalDefinition.NAME_STRING_BLOCK, id))
	_apply_common(def, common)
	
	if class_entry.size() >= 2 and class_entry[0] == ObjectData.CRITTERS:
		var e:Dictionary = class_entry[1]
		def.critter_raw = e.get("raw", PackedByteArray())
		def.level = e["level"]
		def.armour = PackedInt32Array([e["armour_body"], e["armour_2"], e["armour_3"]])
		def.vitality = e["vitality"]
		def.power = e["power"]
		def.dexterity = e["dexterity"]
		def.intelligence = e["intelligence"]
		def.remains = e["remains"] as AbyssmalMob.Remains
		def.blood = e["blood"] as AbyssmalMob.Blood
		def.generic_name_index = e["generic_name"] + AbyssmalMob.GENERIC_NAME_STRING_OFFSET
		if pack: def.generic_name = pack.get_string(AbyssmalMob.GENERIC_NAME_STRING_BLOCK, def.generic_name_index)
		def.passiveness = e["passiveness"]
		def.magic = e["magic"]
		def.speed = e["speed"]
		def.poison = e["poison"]
		def.category = e["category"] as AbyssmalMob.MobCategory
		def.attack_power = e["attack_power"]
		def.defense_power = e["defense_power"]
		def.weapon = e["weapon"]
		def.damage = e["damage"]
		def.eyes = e["eyes"]
		def.experience = e["experience"]
	
	var slot:int = id - AbyssmalMob.FIRST_ITEM_ID
	if critteranim and slot < critteranim.npcinfos.size():
		def.anim_index = critteranim.npcinfos[slot].anim
		def.anim_aux_palette = critteranim.npcinfos[slot].auxpal
	return def

# texture table lookup, -1 if the index is outside the table
static func _map_texture(table:PackedInt32Array, index:int) -> int:
	if index < 0 or index >= table.size(): return -1
	return table[index]

static func convert_level(level:Level, data:AbyssmalData) -> AbyssmalLevel:
	var out:AbyssmalLevel = AbyssmalLevel.new()
	out.level_number = level.level_number
	out.ceiling_texture = level.ceiling_texture
	out.door_textures = level.door_textures.duplicate()
	
	# cells
	out.init_cells(Vector2i(Level.MAP_SIZE, Level.MAP_SIZE))
	for y in range(Level.MAP_SIZE):
		for x in range(Level.MAP_SIZE):
			var tile:Level.Tile = level.get_tile(x, y)
			var cell:AbyssmalCell = out.get_cell(x, y)
			cell.type = int(tile.type) as AbyssmalCell.CellType
			cell.floor_height = tile.floor_height
			cell.floor_texture = _map_texture(level.floor_textures, tile.floor_texture)
			cell.wall_texture = _map_texture(level.wall_textures, tile.wall_texture)
			cell.set_flag(AbyssmalCell.Flag.NO_MAGIC, tile.no_magic)
			cell.set_flag(AbyssmalCell.Flag.DOORWAY, tile.has_door)
			cell.set_flag(AbyssmalCell.Flag.SPECIAL_LIGHT, tile.special_light)
	
	# walk the tile chains, then the special link chains (contents, inventories, locks, traps...)
	var parents:Dictionary = {}    # raw object index -> raw parent index, -1 = in the world
	var tiles:Dictionary = {}      # raw object index -> tile, for objects in the world
	var order:PackedInt32Array = PackedInt32Array()
	for y in range(Level.MAP_SIZE):
		for x in range(Level.MAP_SIZE):
			for raw in level.get_tile_objects(x, y):
				if parents.has(raw.index): continue
				parents[raw.index] = -1
				tiles[raw.index] = Vector2i(x, y)
				order.append(raw.index)
	var next:int = 0
	while next < order.size():
		var holder:Level.LevelObject = level.objects[order[next]]
		next += 1
		for child in level.get_linked_objects(holder):
			if parents.has(child.index): continue
			parents[child.index] = holder.index
			order.append(child.index)
	
	# make the instances
	var instances:Dictionary = {} # raw object index -> AbyssmalInstance
	for raw_index in order:
		var raw:Level.LevelObject = level.objects[raw_index]
		var instance:AbyssmalInstance
		if AbyssmalMob.is_mob_item_id(raw.item_id):
			var mob:AbyssmalMobInstance = _make_mob_instance(raw, data)
			out.add_mob(mob)
			instance = mob
		else:
			var obj:AbyssmalObjectInstance = _make_object_instance(raw, data)
			out.add_object(obj)
			instance = obj
		if parents[raw_index] < 0:
			instance.position = AbyssmalInstance.position_from_game(tiles[raw_index], raw.position)
		instances[raw_index] = instance
	
	# parent / child links, in chain order
	for raw_index in order:
		var parent_index:int = parents[raw_index]
		if parent_index < 0: continue
		var instance:AbyssmalInstance = instances[raw_index]
		var holder:AbyssmalInstance = instances[parent_index]
		instance.parent = holder.id
		if holder is AbyssmalObjectInstance:
			var holder_object:AbyssmalObjectInstance = holder as AbyssmalObjectInstance
			instance.parent_type = AbyssmalInstance.ParentType.OBJECT
			if instance is AbyssmalMobInstance: holder_object.linked_mobs.append(instance.id)
			else: holder_object.contents.append(instance.id)
		else:
			var holder_mob:AbyssmalMobInstance = holder as AbyssmalMobInstance
			instance.parent_type = AbyssmalInstance.ParentType.MOB
			if instance is AbyssmalObjectInstance: holder_mob.inventory.append(instance.id)
			else: printerr("AbyssmalConverter: level ", level.level_number + 1, " mob ", raw_index, " is linked to another mob")
	
	# mob goal targets (raw object indices) to mob ids
	for raw_index in order:
		var mob:AbyssmalMobInstance = instances[raw_index] as AbyssmalMobInstance
		if mob == null or level.objects[raw_index].npc == null: continue
		var target:AbyssmalMobInstance = instances.get(level.objects[raw_index].npc.goal_target) as AbyssmalMobInstance
		mob.goal_target = target.id if target else -1
	
	for raw_index in level.active_mobiles:
		var mob:AbyssmalMobInstance = instances.get(raw_index) as AbyssmalMobInstance
		if mob: mob.active = true
	
	for overlay in level.anim_overlays:
		var instance:AbyssmalInstance = instances.get(overlay.object_index)
		if instance: instance.has_anim_overlay = true
	
	var dropped:int = 0
	for raw in level.objects:
		if raw.in_use and !parents.has(raw.index): dropped += 1
	print("AbyssmalConverter: level ", level.level_number + 1, ": ", out.objects.size(), " objects, ", out.mobs.size(), " mobs, ", dropped, " unreachable objects dropped")
	return out

static func _apply_instance_common(instance:AbyssmalInstance, raw:Level.LevelObject) -> void:
	instance.item_id = raw.item_id
	instance.heading = raw.heading
	instance.quality = raw.quality
	instance.owner = raw.owner
	instance.invisible = raw.invisible
	instance.source_index = raw.index

static func _make_object_instance(raw:Level.LevelObject, data:AbyssmalData) -> AbyssmalObjectInstance:
	var obj:AbyssmalObjectInstance = AbyssmalObjectInstance.new()
	_apply_instance_common(obj, raw)
	obj.definition = data.get_object(raw.item_id)
	obj.quantity = raw.quantity
	obj.special_property = raw.special_property
	obj.enchanted = raw.enchanted
	obj.door_open = raw.door_dir
	obj.flags = raw.flags
	return obj

static func _make_mob_instance(raw:Level.LevelObject, data:AbyssmalData) -> AbyssmalMobInstance:
	var mob:AbyssmalMobInstance = AbyssmalMobInstance.new()
	_apply_instance_common(mob, raw)
	mob.definition = data.get_mob(raw.item_id)
	var npc:Level.NpcInfo = raw.npc
	if npc:
		mob.hp = npc.hp
		mob.goal = npc.goal
		mob.npc_level = npc.level
		mob.attitude = npc.attitude
		mob.talked_to = npc.talked_to
		mob.home = npc.home
		mob.npc_heading = npc.heading
		mob.hunger = npc.hunger
		mob.whoami = npc.whoami
		mob.npc_raw = npc.raw
	return mob
