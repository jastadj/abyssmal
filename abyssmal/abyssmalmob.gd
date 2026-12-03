class_name AbyssmalMob
extends AbyssmalDefinition

# Static definition of an NPC / critter (item ids 0x40..0x7f). One per item id, kept in the
# AbyssmalData mob master list. Mob instances in a level (AbyssmalMobInstance) reference these.
# Stats come from the OBJECTS.DAT critter table ("uw-formats.txt" 6.3), animation from ASSOC.ANM.

const FIRST_ITEM_ID:int = 0x40
const LAST_ITEM_ID:int = 0x7f
const PLAYER_ITEM_ID:int = 0x7f
const GENERIC_NAME_STRING_BLOCK:int = 1
const GENERIC_NAME_STRING_OFFSET:int = 370
const NEVER_ATTACKS:int = 0xff # passiveness value

enum MobCategory { ETHEREAL = 0x00, HUMANOID = 0x01, FLYING = 0x02, SWIMMING = 0x03, CREEPING = 0x04, CRAWLING = 0x05, GOLEM = 0x11, HUMAN = 0x51 }
enum Remains { NOTHING = 0, ROTWORM_CORPSE = 2, RUBBLE = 4, WOOD_CHIPS = 6, BONES = 8, GREEN_BLOOD = 10, RED_BLOOD = 12, SPIDER_BLOOD = 14 }
enum Blood { DUST = 0, RED = 8 }

var generic_name:String = ""        # "a rotworm" (strings block 1)
var generic_name_index:int = 0       # strings block 1 index (critter table value + 370)
var category:MobCategory = MobCategory.ETHEREAL
var level:int = 0
var armour:PackedInt32Array = PackedInt32Array() # 3 values (0xff = unused)
var vitality:int = 0
var power:int = 0
var dexterity:int = 0
var intelligence:int = 0
var remains:Remains = Remains.NOTHING
var blood:Blood = Blood.DUST
var passiveness:int = 0              # NEVER_ATTACKS = never attacks
var magic:int = 0
var speed:int = 0                    # 0 immobile .. 12
var poison:int = 0
var attack_power:int = 0
var defense_power:int = 0
var weapon:int = 0
var damage:int = 0
var eyes:int = 0
var experience:int = 0
var anim_index:int = -1              # critter animation (CRxx files) from ASSOC.ANM, -1 if not loaded
var anim_aux_palette:int = 0
var critter_raw:PackedByteArray = PackedByteArray() # the 48 OBJECTS.DAT critter bytes, for the undecoded parts

static func is_mob_item_id(id:int) -> bool:
	return id >= FIRST_ITEM_ID and id <= LAST_ITEM_ID

func is_player() -> bool:
	return item_id == PLAYER_ITEM_ID

func never_attacks() -> bool:
	return passiveness == NEVER_ATTACKS
