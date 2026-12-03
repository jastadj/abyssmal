class_name AbyssmalObject
extends AbyssmalDefinition

# Static definition of a non NPC object (weapon, food, door, trap...). One per item id, kept in the
# AbyssmalData master list. Object instances in a level (AbyssmalObjectInstance) reference these.
#
# Type specific data is gated by flags: turning a data flag on creates its data section, turning it
# off removes it. For example set_flag(Flag.FOOD) makes "food" a FoodData with the satiety value,
# set_flag(Flag.MELEE_WEAPON) makes "melee" a MeleeData with the slash/bash/stab damage.
#   Flag.MELEE_WEAPON  -> melee      (MeleeData)
#   Flag.RANGED_WEAPON -> ranged     (RangedData)
#   Flag.ARMOUR        -> armour     (ArmourData)
#   Flag.CONTAINER     -> container  (ContainerData)
#   Flag.LIGHT_SOURCE  -> light      (LightData)
#   Flag.FOOD          -> food       (FoodData)
#   Flag.TREASURE      -> treasure   (TreasureData)
#   Flag.ANIMATION     -> animation  (AnimationData)
# The other flags are plain properties with no data section.

enum Flag {
	CAN_PICK_UP    = 1 << 0,
	CAN_HAVE_OWNER = 1 << 1,  # can be owned ("belongs to ...")
	MELEE_WEAPON   = 1 << 2,
	RANGED_WEAPON  = 1 << 3,  # launcher (sling, bow, crossbow)
	PROJECTILE     = 1 << 4,  # thrown / fired object (stones, arrows, spell missiles)
	AMMUNITION     = 1 << 5,  # can be fired by a ranged weapon
	ARMOUR         = 1 << 6,  # armour, shields and other wearables (rings, crowns)
	CONTAINER      = 1 << 7,
	LIGHT_SOURCE   = 1 << 8,
	FOOD           = 1 << 9,  # food and drink
	TREASURE       = 1 << 10, # coins, gems, jewelry
	ANIMATION      = 1 << 11, # animated effect (ANIMO.GR)
	MODEL_3D       = 1 << 12, # drawn as a 3d model
	SWITCH         = 1 << 13, # switches, levers, buttons
	TEMPORARY      = 1 << 14, # spawned effect that removes itself when done
}

# item id ranges ("uw-formats.txt" 6.1)
enum Category {
	WEAPON,       # 0x000-0x01f weapons and missiles
	ARMOUR,       # 0x020-0x03f armour and clothing
	NPC,          # 0x040-0x07f (mobs, not used by AbyssmalObject)
	CONTAINER,    # 0x080-0x08f
	LIGHT,        # 0x090-0x097
	WAND,         # 0x098-0x09f
	TREASURE,     # 0x0a0-0x0af
	FOOD,         # 0x0b0-0x0bf
	SCENERY,      # 0x0c0-0x0df scenery and junk
	RUNE,         # 0x0e0-0x0ff runes and bits of the Key of Infinity
	KEY,          # 0x100-0x10f keys, lockpick, lock
	QUEST,        # 0x110-0x11f
	INVENTORY,    # 0x120-0x12f misc inventory items
	BOOK,         # 0x130-0x13f books and scrolls
	DOOR,         # 0x140-0x14f
	FURNITURE,    # 0x150-0x15f
	DECAL,        # 0x160-0x16f pillar, decals, force field, special tmap object
	SWITCH,       # 0x170-0x17f
	TRAP,         # 0x180-0x19f
	TRIGGER,      # 0x1a0-0x1bf
	ANIMATED,     # 0x1c0-0x1ff
}
const CATEGORY_STARTS:PackedInt32Array = [
	0x000, 0x020, 0x040, 0x080, 0x090, 0x098, 0x0a0, 0x0b0, 0x0c0, 0x0e0, 0x100,
	0x110, 0x120, 0x130, 0x140, 0x150, 0x160, 0x170, 0x180, 0x1a0, 0x1c0,
]

enum WeaponSkill { SWORD = 3, AXE = 4, MACE = 5, UNARMED = 6 }
enum ArmourSlot { NONE = 0, BODY = 1, LEGS = 3, HANDS = 4, FEET = 5, HEAD = 8, RING = 9 } # NONE is used by shields
enum ContainerAccepts { RUNES = 0, ARROWS = 1, SCROLLS = 2, EDIBLES = 3, KEYS = 4, ANY = 0xff }

const INDESTRUCTIBLE:int = 0xff # durability value for objects that never break

class MeleeData:
	var slash:int = 0
	var bash:int = 0
	var stab:int = 0
	var min_charge:int = 0
	var max_charge:int = 0
	var attack_speed:int = 0
	var skill:AbyssmalObject.WeaponSkill = AbyssmalObject.WeaponSkill.UNARMED
	var durability:int = 0    # INDESTRUCTIBLE = never breaks

class RangedData:
	var ammo_item_id:int = -1 # item id of the ammunition it fires

class ArmourData:
	var protection:int = 0
	var durability:int = 0    # INDESTRUCTIBLE = never breaks
	var slot:AbyssmalObject.ArmourSlot = AbyssmalObject.ArmourSlot.NONE

class ContainerData:
	var capacity:int = 0      # 0.1 stones
	var accepts:AbyssmalObject.ContainerAccepts = AbyssmalObject.ContainerAccepts.ANY
	var slots:int = -1        # -1 = any number of items

class LightData:
	var brightness:int = 0    # 0 (unlit) .. 4
	var duration:int = 0      # 0 = never goes out

class FoodData:
	var satiety:int = 0
	var alcoholic:bool = false

class TreasureData:
	var jewelry_value:int = 0 # OBJECTS.DAT jewelry table value (the monetary value is AbyssmalDefinition.value)

class AnimationData:
	var start_frame:int = 0   # ANIMO.GR frame
	var frame_count:int = 0

var category:Category = Category.WEAPON
var flags:int = 0
var class_raw:PackedByteArray = PackedByteArray() # OBJECTS.DAT table entry bytes for this item id, if it has one

# data sections, null unless the matching flag is set
var melee:MeleeData = null
var ranged:RangedData = null
var armour:ArmourData = null
var container:ContainerData = null
var light:LightData = null
var food:FoodData = null
var treasure:TreasureData = null
var animation:AnimationData = null

static func get_category(id:int) -> Category:
	for i in range(CATEGORY_STARTS.size() - 1, -1, -1):
		if id >= CATEGORY_STARTS[i]: return i as Category
	return Category.WEAPON

func has_flag(flag:Flag) -> bool:
	return flags & flag != 0

# turn a flag on or off, creating or removing its data section
func set_flag(flag:Flag, enabled:bool = true) -> void:
	if enabled: flags |= flag
	else: flags &= ~flag
	match flag:
		Flag.MELEE_WEAPON: melee = (melee if melee else MeleeData.new()) if enabled else null
		Flag.RANGED_WEAPON: ranged = (ranged if ranged else RangedData.new()) if enabled else null
		Flag.ARMOUR: armour = (armour if armour else ArmourData.new()) if enabled else null
		Flag.CONTAINER: container = (container if container else ContainerData.new()) if enabled else null
		Flag.LIGHT_SOURCE: light = (light if light else LightData.new()) if enabled else null
		Flag.FOOD: food = (food if food else FoodData.new()) if enabled else null
		Flag.TREASURE: treasure = (treasure if treasure else TreasureData.new()) if enabled else null
		Flag.ANIMATION: animation = (animation if animation else AnimationData.new()) if enabled else null

func is_weapon() -> bool:
	return has_flag(Flag.MELEE_WEAPON) or has_flag(Flag.RANGED_WEAPON)

# names of the set flags, for display / debugging
func get_flag_names() -> PackedStringArray:
	var names:PackedStringArray = PackedStringArray()
	for flag_name in Flag.keys():
		if flags & Flag[flag_name] != 0: names.append(flag_name)
	return names
