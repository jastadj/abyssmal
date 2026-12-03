extends AbyssmalDefinitionEditor

# Editor for the abyssmal master object list (GameDef.abyssmal.objects).
# Ticking a data flag (melee weapon, food...) adds its data section to the form, unticking removes it.

const DATA_FLAGS:Array = [
	AbyssmalObject.Flag.MELEE_WEAPON, AbyssmalObject.Flag.RANGED_WEAPON, AbyssmalObject.Flag.ARMOUR,
	AbyssmalObject.Flag.CONTAINER, AbyssmalObject.Flag.LIGHT_SOURCE, AbyssmalObject.Flag.FOOD,
	AbyssmalObject.Flag.TREASURE, AbyssmalObject.Flag.ANIMATION,
]

func _get_definitions() -> Array:
	if gamedef == null or gamedef.abyssmal == null: return []
	return gamedef.abyssmal.objects

# option 0 = all, then one option per flag, then one per category
func _get_filter_options() -> PackedStringArray:
	var options:PackedStringArray = PackedStringArray(["All objects"])
	for key in AbyssmalObject.Flag.keys(): options.append(str("Flag: ", key.capitalize()))
	for key in AbyssmalObject.Category.keys(): options.append(str("Category: ", key.capitalize()))
	return options

func _passes_filter(definition:AbyssmalDefinition, option:int) -> bool:
	var obj:AbyssmalObject = definition as AbyssmalObject
	if obj == null: return false
	if option <= 0: return true
	var flag_count:int = AbyssmalObject.Flag.size()
	if option <= flag_count: return obj.has_flag(AbyssmalObject.Flag.values()[option - 1])
	return obj.category == AbyssmalObject.Category.values()[option - 1 - flag_count]

func _build_form(definition:AbyssmalDefinition) -> void:
	var obj:AbyssmalObject = definition as AbyssmalObject
	if obj == null: return
	
	_section("Object")
	_add_identity(obj)
	_add_enum("Category", AbyssmalObject.Category, obj.category, func(v:int): obj.category = v as AbyssmalObject.Category)
	
	_add_common(obj)
	
	_section("Flags")
	for key in AbyssmalObject.Flag.keys():
		var flag:AbyssmalObject.Flag = AbyssmalObject.Flag[key]
		var is_data_flag:bool = DATA_FLAGS.has(flag)
		_add_bool(str(key).capitalize() + (" *" if is_data_flag else ""), obj.has_flag(flag), func(on:bool):
			obj.set_flag(flag, on)
			if is_data_flag: _rebuild_form())
	_add_readonly("", "* adds a data section")
	
	if obj.melee:
		var melee:AbyssmalObject.MeleeData = obj.melee
		_section("Melee weapon")
		_add_int("Slash damage", melee.slash, 0, 255, func(v:int): melee.slash = v)
		_add_int("Bash damage", melee.bash, 0, 255, func(v:int): melee.bash = v)
		_add_int("Stab damage", melee.stab, 0, 255, func(v:int): melee.stab = v)
		_add_int("Min charge", melee.min_charge, 0, 255, func(v:int): melee.min_charge = v)
		_add_int("Max charge", melee.max_charge, 0, 255, func(v:int): melee.max_charge = v)
		_add_int("Attack speed", melee.attack_speed, 0, 255, func(v:int): melee.attack_speed = v)
		_add_enum("Skill", AbyssmalObject.WeaponSkill, melee.skill, func(v:int): melee.skill = v as AbyssmalObject.WeaponSkill)
		_add_int("Durability (255 = never breaks)", melee.durability, 0, 255, func(v:int): melee.durability = v)
	
	if obj.ranged:
		var ranged:AbyssmalObject.RangedData = obj.ranged
		_section("Ranged weapon")
		_add_object_ref("Ammunition", ranged.ammo_item_id, func(v:int): ranged.ammo_item_id = v)
	
	if obj.armour:
		var armour:AbyssmalObject.ArmourData = obj.armour
		_section("Armour")
		_add_int("Protection", armour.protection, 0, 255, func(v:int): armour.protection = v)
		_add_int("Durability (255 = never breaks)", armour.durability, 0, 255, func(v:int): armour.durability = v)
		_add_enum("Slot", AbyssmalObject.ArmourSlot, armour.slot, func(v:int): armour.slot = v as AbyssmalObject.ArmourSlot)
	
	if obj.container:
		var container:AbyssmalObject.ContainerData = obj.container
		_section("Container")
		_add_int("Capacity (0.1 stones)", container.capacity, 0, 255, func(v:int): container.capacity = v)
		_add_enum("Accepts", AbyssmalObject.ContainerAccepts, container.accepts, func(v:int): container.accepts = v as AbyssmalObject.ContainerAccepts)
		_add_int("Slots (-1 = any)", container.slots, -1, 254, func(v:int): container.slots = v)
	
	if obj.light:
		var light:AbyssmalObject.LightData = obj.light
		_section("Light source")
		_add_int("Brightness (0 = unlit)", light.brightness, 0, 15, func(v:int): light.brightness = v)
		_add_int("Duration (0 = forever)", light.duration, 0, 255, func(v:int): light.duration = v)
	
	if obj.food:
		var food:AbyssmalObject.FoodData = obj.food
		_section("Food")
		_add_int("Satiety", food.satiety, 0, 255, func(v:int): food.satiety = v)
		_add_bool("Alcoholic", food.alcoholic, func(on:bool): food.alcoholic = on)
	
	if obj.treasure:
		var treasure:AbyssmalObject.TreasureData = obj.treasure
		_section("Treasure")
		_add_int("Jewelry value", treasure.jewelry_value, 0, 255, func(v:int): treasure.jewelry_value = v)
	
	if obj.animation:
		var animation:AbyssmalObject.AnimationData = obj.animation
		_section("Animation")
		_add_int("Start frame (ANIMO.GR)", animation.start_frame, 0, 255, func(v:int): animation.start_frame = v)
		_add_int("Frame count", animation.frame_count, 0, 255, func(v:int): animation.frame_count = v)
