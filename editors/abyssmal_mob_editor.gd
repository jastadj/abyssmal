extends AbyssmalDefinitionEditor

# Editor for the abyssmal master mob (NPC) list (GameDef.abyssmal.mobs).

func _get_definitions() -> Array:
	if gamedef == null or gamedef.abyssmal == null: return []
	return gamedef.abyssmal.mobs

# option 0 = all, then one option per mob category
func _get_filter_options() -> PackedStringArray:
	var options:PackedStringArray = PackedStringArray(["All mobs"])
	for key in AbyssmalMob.MobCategory.keys(): options.append(str("Category: ", key.capitalize()))
	return options

func _passes_filter(definition:AbyssmalDefinition, option:int) -> bool:
	var mob:AbyssmalMob = definition as AbyssmalMob
	if mob == null: return false
	if option <= 0: return true
	return mob.category == AbyssmalMob.MobCategory.values()[option - 1]

func _build_form(definition:AbyssmalDefinition) -> void:
	var mob:AbyssmalMob = definition as AbyssmalMob
	if mob == null: return
	if mob.armour.size() < 3:
		var padded:PackedInt32Array = mob.armour
		padded.resize(3)
		mob.armour = padded
	
	_section("Mob")
	_add_identity(mob)
	_add_readonly("", "The image is only used in the editor, in game mobs use their critter animation")
	_add_text("Generic name", mob.generic_name, func(text:String): mob.generic_name = text)
	_add_readonly("Generic name string", "block %d #%d" % [AbyssmalMob.GENERIC_NAME_STRING_BLOCK, mob.generic_name_index])
	_add_enum("Category", AbyssmalMob.MobCategory, mob.category, func(v:int): mob.category = v as AbyssmalMob.MobCategory)
	if mob.is_player(): _add_readonly("", "This id is the player")
	
	_add_common(mob)
	
	_section("Stats")
	_add_int("Level", mob.level, 0, 255, func(v:int): mob.level = v)
	_add_int("Vitality", mob.vitality, 0, 255, func(v:int): mob.vitality = v)
	_add_int("Power", mob.power, 0, 255, func(v:int): mob.power = v)
	_add_int("Dexterity", mob.dexterity, 0, 255, func(v:int): mob.dexterity = v)
	_add_int("Intelligence", mob.intelligence, 0, 255, func(v:int): mob.intelligence = v)
	for i in range(3):
		var slot:int = i
		_add_int("Armour %d (255 = unused)" % (slot + 1), mob.armour[slot], 0, 255, func(v:int):
			var values:PackedInt32Array = mob.armour
			values[slot] = v
			mob.armour = values)
	_add_int("Experience", mob.experience, 0, 65535, func(v:int): mob.experience = v)
	
	_section("Combat")
	_add_int("Attack power", mob.attack_power, 0, 255, func(v:int): mob.attack_power = v)
	_add_int("Defense power", mob.defense_power, 0, 255, func(v:int): mob.defense_power = v)
	_add_int("Weapon", mob.weapon, 0, 255, func(v:int): mob.weapon = v)
	_add_int("Damage", mob.damage, 0, 255, func(v:int): mob.damage = v)
	_add_int("Poison", mob.poison, 0, 255, func(v:int): mob.poison = v)
	_add_int("Magic", mob.magic, 0, 255, func(v:int): mob.magic = v)
	_add_int("Passiveness (255 = never attacks)", mob.passiveness, 0, 255, func(v:int): mob.passiveness = v)
	
	_section("Body")
	_add_int("Speed (0 = immobile)", mob.speed, 0, 255, func(v:int): mob.speed = v)
	_add_int("Eyes", mob.eyes, 0, 255, func(v:int): mob.eyes = v)
	_add_enum("Remains", AbyssmalMob.Remains, mob.remains, func(v:int): mob.remains = v as AbyssmalMob.Remains)
	_add_enum("Blood", AbyssmalMob.Blood, mob.blood, func(v:int): mob.blood = v as AbyssmalMob.Blood)
	
	_section("Animation")
	_add_int("Critter animation (-1 = none)", mob.anim_index, -1, 255, func(v:int): mob.anim_index = v)
	_add_int("Animation aux palette", mob.anim_aux_palette, 0, 255, func(v:int): mob.anim_aux_palette = v)
	if gamedef and gamedef.critteranim and mob.anim_index >= 0 and mob.anim_index < gamedef.critteranim.animinfos.size():
		_add_readonly("Animation name", gamedef.critteranim.animinfos[mob.anim_index].name)
