class_name CommonObjectData
extends RefCounted

# Object properties common to every item id, from COMOBJ.DAT ("uw-formats.txt" section 6.2).
# u16 header (bytes 01 0e), then one 11 byte entry per object id: (file size - 2) / 11 entries.
# UW1 has 512 entries (5634 bytes). Undecoded bits are kept in "flags" / "raw".
#   0x00 u8   height (about half the pixel height, 0 for non colliding objects)
#   0x01 u16  bits 0-2 radius, bit 3 animated / 3d (set on NPCs, 3d models, some animations), bits 4-15 mass in 0.1 stones
#   0x03 u8   flags: bit 1 3d model, bit 2 switch/lever, bit 3 temporary effect, bit 5 can be picked up, bit 7 container
#   0x04 u16  monetary value
#   0x06 u8   bits 2-3 quality class
#   0x07 u8   bits 1-4 object type (3..5 ammunition, 9 magic projectile, 0xa talisman), bit 7 can have an owner
#   0x08 u8   scale (?)
#   0x09 u8   unknown
#   0x0a u8   bits 0-3 quality type, bit 4 has a "look at" description

const HEADER:int = 0x0e01
const ENTRY_SIZE:int = 11

const FLAG_3D_MODEL:int = 0x02
const FLAG_SWITCH:int = 0x04
const FLAG_TEMPORARY:int = 0x08
const FLAG_CAN_PICK_UP:int = 0x20
const FLAG_CONTAINER:int = 0x80

const TYPE_AMMUNITION_MIN:int = 3
const TYPE_AMMUNITION_MAX:int = 5

class Entry:
	var object_id:int = 0
	var height:int = 0
	var radius:int = 0
	var animated:bool = false     # word at 0x01 bit 3
	var mass:int = 0              # 0.1 stones
	var flags:int = 0             # byte 0x03, see FLAG_*
	var value:int = 0
	var quality_class:int = 0
	var type:int = 0              # byte 0x07 bits 1-4
	var can_have_owner:bool = false
	var scale:int = 0
	var quality_type:int = 0
	var look_description:bool = false
	var raw:PackedByteArray = PackedByteArray()
	
	var can_pick_up:bool:
		get: return flags & CommonObjectData.FLAG_CAN_PICK_UP != 0
	var is_container:bool:
		get: return flags & CommonObjectData.FLAG_CONTAINER != 0
	var is_ammunition:bool:
		get: return type >= CommonObjectData.TYPE_AMMUNITION_MIN and type <= CommonObjectData.TYPE_AMMUNITION_MAX

var entries:Array[Entry] = [] # indexed by object id

static func load_from_binary(filepath:String) -> CommonObjectData:
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if data.size() < 2 + ENTRY_SIZE:
		printerr("CommonObjectData: unable to read ", filepath, " (", data.size(), " bytes)")
		return null
	if data.decode_u16(0) != HEADER:
		print("CommonObjectData: unexpected header 0x%04x in " % data.decode_u16(0), filepath)
	var common:CommonObjectData = CommonObjectData.new()
	var count:int = (data.size() - 2) / ENTRY_SIZE
	for i in range(count):
		var b:PackedByteArray = data.slice(2 + i * ENTRY_SIZE, 2 + (i + 1) * ENTRY_SIZE)
		var entry:Entry = Entry.new()
		entry.object_id = i
		entry.height = b[0x00]
		var mass_word:int = b.decode_u16(0x01)
		entry.radius = mass_word & 0x7
		entry.animated = (mass_word >> 3) & 1 == 1
		entry.mass = mass_word >> 4
		entry.flags = b[0x03]
		entry.value = b.decode_u16(0x04)
		entry.quality_class = (b[0x06] >> 2) & 0x3
		entry.type = (b[0x07] >> 1) & 0xf
		entry.can_have_owner = (b[0x07] >> 7) & 1 == 1
		entry.scale = b[0x08]
		entry.quality_type = b[0x0a] & 0xf
		entry.look_description = (b[0x0a] >> 4) & 1 == 1
		entry.raw = b
		common.entries.append(entry)
	return common

func get_entry(object_id:int) -> Entry:
	if object_id < 0 or object_id >= entries.size(): return null
	return entries[object_id]
