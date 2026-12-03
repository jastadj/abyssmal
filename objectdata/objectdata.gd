class_name ObjectData
extends RefCounted

# Object class properties from OBJECTS.DAT ("uw-formats.txt" / "data formats.txt" section 6.3).
# The file is a u16 header (bytes 01 0f) followed by fixed size tables, one entry per object id
# in the table's object range. load_from_binary() returns a Dictionary of tables keyed by table name:
#   table name -> {
#     "name": String, "offset": int, "entry_size": int, "first_object": int,
#     "entries": Array of Dictionary, one per entry:
#        {"object_id": int, <decoded fields in file order>..., "raw": PackedByteArray}
#   }
# Unknown bytes are kept in "raw". Verified against UW1 data (2026-12-03):
# - light source table is duration then brightness (uw-formats.txt order, data formats.txt has them swapped)
# - 0x0d82 is two 16 byte tables, food nutrition (objects 0xb0..) then jewelry (objects 0xa0..)
# - ranged weapons: byte 2 is the ammunition (+0x10) for the launchers (sling 0x10, bow 0x12, crossbow 0x11),
#   the "Int16, bits 9-15" description in the docs doesn't match the data

const HEADER:int = 0x0f01
const FILE_SIZE:int = 0x0de2

const MELEE_WEAPONS:String = "melee_weapons"
const RANGED_WEAPONS:String = "ranged_weapons"
const ARMOUR:String = "armour"
const CRITTERS:String = "critters"
const CONTAINERS:String = "containers"
const LIGHT_SOURCES:String = "light_sources"
const FOOD:String = "food"
const JEWELRY:String = "jewelry"
const ANIMATION_OBJECTS:String = "animation_objects"

# UW1 table layout, in file order
const TABLES:Array = [
	{"name": MELEE_WEAPONS, "offset": 0x0002, "count": 16, "entry_size": 8, "first_object": 0x00},
	{"name": RANGED_WEAPONS, "offset": 0x0082, "count": 16, "entry_size": 3, "first_object": 0x10},
	{"name": ARMOUR, "offset": 0x00b2, "count": 32, "entry_size": 4, "first_object": 0x20},
	{"name": CRITTERS, "offset": 0x0132, "count": 64, "entry_size": 48, "first_object": 0x40},
	{"name": CONTAINERS, "offset": 0x0d32, "count": 16, "entry_size": 3, "first_object": 0x80},
	{"name": LIGHT_SOURCES, "offset": 0x0d62, "count": 16, "entry_size": 2, "first_object": 0x90},
	{"name": FOOD, "offset": 0x0d82, "count": 16, "entry_size": 1, "first_object": 0xb0},
	{"name": JEWELRY, "offset": 0x0d92, "count": 16, "entry_size": 1, "first_object": 0xa0},
	{"name": ANIMATION_OBJECTS, "offset": 0x0da2, "count": 16, "entry_size": 4, "first_object": 0x1c0},
]

const SKILL_NAMES:Dictionary = {3: "sword", 4: "axe", 5: "mace", 6: "unarmed"}
const ARMOUR_CATEGORIES:Dictionary = {0: "none/shield", 1: "body armour", 3: "leggings", 4: "gloves", 5: "boots", 8: "hat", 9: "ring"}
const CRITTER_CATEGORIES:Dictionary = {0x00: "ethereal", 0x01: "humanoid", 0x02: "flying", 0x03: "swimming", 0x04: "creeping", 0x05: "crawling", 0x11: "golem", 0x51: "human"}
const CRITTER_REMAINS:Dictionary = {0: "nothing", 2: "rotworm corpse", 4: "rubble", 6: "wood chips", 8: "bones", 10: "green blood pool", 12: "red blood pool", 14: "spider blood pool"}
const CRITTER_BLOOD:Dictionary = {0: "dust", 8: "red blood"}
const CONTAINER_ACCEPTS:Dictionary = {0: "runes", 1: "arrows", 2: "scrolls", 3: "edibles", 4: "keys", 0xff: "any"}

# critter generic names are game strings block 1, index value + 370
const CRITTER_NAME_BLOCK:int = 1
const CRITTER_NAME_OFFSET:int = 370
# object names are game strings block 4, index object id
const OBJECT_NAME_BLOCK:int = 4

static func load_from_binary(filepath:String) -> Dictionary:
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if data.size() < FILE_SIZE:
		printerr("ObjectData: unable to read ", filepath, " (", data.size(), " bytes, expected ", FILE_SIZE, ")")
		return {}
	if data.decode_u16(0) != HEADER:
		print("ObjectData: unexpected header 0x%04x in " % data.decode_u16(0), filepath)
	
	var tables:Dictionary = {}
	for def in TABLES:
		var entries:Array = []
		for i in range(def["count"]):
			var pos:int = def["offset"] + i * def["entry_size"]
			var raw:PackedByteArray = data.slice(pos, pos + def["entry_size"])
			var entry:Dictionary = {"object_id": def["first_object"] + i}
			entry.merge(_decode_entry(def["name"], raw))
			entry["raw"] = raw
			entries.append(entry)
		tables[def["name"]] = {
			"name": def["name"],
			"offset": def["offset"],
			"entry_size": def["entry_size"],
			"first_object": def["first_object"],
			"entries": entries,
		}
	return tables

static func _decode_entry(table:String, b:PackedByteArray) -> Dictionary:
	match table:
		MELEE_WEAPONS:
			return {
				"slash": b[0], "bash": b[1], "stab": b[2],
				"min_charge": b[3], "attack_speed": b[4], "max_charge": b[5],
				"skill": b[6], "skill_name": SKILL_NAMES.get(b[6], "?"),
				"durability": b[7],
			}
		RANGED_WEAPONS:
			return {
				"unknown_0": b[0], "unknown_1": b[1],
				"ammo": b[2], "ammo_object": b[2] + 0x10 if b[2] < 0x10 else -1,
			}
		ARMOUR:
			return {
				"protection": b[0], "durability": b[1], "unknown_2": b[2],
				"category": b[3], "category_name": ARMOUR_CATEGORIES.get(b[3], "?"),
			}
		CRITTERS:
			return {
				"level": b[0x00],
				"armour_body": b[0x01], "armour_2": b[0x02], "armour_3": b[0x03],
				"vitality": b[0x04], "power": b[0x05], "dexterity": b[0x06], "intelligence": b[0x07],
				"remains": b[0x08] >> 4, "remains_name": CRITTER_REMAINS.get(b[0x08] >> 4, "?"),
				"blood": b[0x08] & 0x0f, "blood_name": CRITTER_BLOOD.get(b[0x08] & 0x0f, "?"),
				"generic_name": b[0x09],
				"passiveness": b[0x0a], "magic": b[0x0b], "speed": b[0x0c], "poison": b[0x0f],
				"category": b[0x10], "category_name": CRITTER_CATEGORIES.get(b[0x10], "?"),
				"attack_power": b[0x11], "defense_power": b[0x12], "weapon": b[0x13], "damage": b[0x14],
				"eyes": b[0x1c],
				"experience": b.decode_u16(0x28),
			}
		CONTAINERS:
			return {
				"capacity": b[0], "accepts": b[1], "accepts_name": CONTAINER_ACCEPTS.get(b[1], "?"), "slots": b[2],
			}
		LIGHT_SOURCES:
			return {"duration": b[0], "brightness": b[1]}
		FOOD:
			return {"nutrition": b[0]}
		JEWELRY:
			return {"value": b[0]}
		ANIMATION_OBJECTS:
			return {"unknown_0": b[0], "unknown_1": b[1], "start_frame": b[2], "frame_count": b[3]}
	return {}

# object name from game strings block 4 without the article and plural ("a_hand axe" -> "hand axe")
static func object_name(pack:StringPack, object_id:int) -> String:
	if pack == null: return ""
	var text:String = pack.get_string(OBJECT_NAME_BLOCK, object_id)
	var underscore:int = text.find("_")
	if underscore >= 0: text = text.substr(underscore + 1)
	var amp:int = text.find("&")
	if amp >= 0: text = text.substr(0, amp)
	return text

# critter generic name ("a rotworm") from game strings block 1
static func critter_generic_name(pack:StringPack, generic_name:int) -> String:
	if pack == null: return ""
	return pack.get_string(CRITTER_NAME_BLOCK, generic_name + CRITTER_NAME_OFFSET)
