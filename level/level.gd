class_name Level
extends RefCounted

# One dungeon level from LEV.ARK (see "data formats.txt" chapter 4).
#
# LEV.ARK header: u16 block count, then a u32 absolute file offset per block (0 = block not present).
# UW1 has 135 blocks in sets of 9 (one per level), the rest unused:
#   blocks  0.. 8  tilemap + master object list (0x7c08 bytes)
#   blocks  9..17  object animation overlay info (0x180 bytes)
#   blocks 18..26  texture mapping (0x7a bytes)
#   blocks 27..35  automap (0x1000 bytes, only present in savegames)
#   blocks 36..44  map notes (only present in savegames)
#
# Tilemap + master object list block:
#   0x0000  64 x 64 tiles, 2 x u16 each. Tile (x, y) is at index y * 64 + x, origin at the lower left (south west).
#   0x4000  256 mobile objects, 27 bytes each (8 byte general info + 19 byte NPC info)
#   0x5b00  768 static objects, 8 bytes each
#   0x7300  mobile free list, 254 x u16
#   0x74fc  static free list, 768 x u16
#   0x7afc  active mobile list, 260 x u8 (undocumented, see below)
#   0x7c00  u16 active mobile count (undocumented, see below)
#   0x7c02  u16 mobile free list entries - 1
#   0x7c04  u16 static free list entries - 1
#   0x7c06  u16 0x7577 (the spec says 0x7775, UW1 files store the bytes "wu")
#
# Verified against UW1 DATA/LEV.ARK: the 0x7afc list holds 0x7c00 object indices, each a live NPC
# object, so it is kept as active_mobiles. Free list counts are value + 1 (used + free = 254 / 768).

const MAP_SIZE:int = 64
const TILE_COUNT:int = MAP_SIZE * MAP_SIZE
const OBJECT_COUNT:int = 1024
const MOBILE_COUNT:int = 256 # objects 0..255 have NPC info
const STATIC_COUNT:int = OBJECT_COUNT - MOBILE_COUNT
const MOBILE_OBJECT_SIZE:int = 27
const STATIC_OBJECT_SIZE:int = 8
const NPC_INFO_SIZE:int = 19
const WALL_TEXTURE_COUNT:int = 48
const FLOOR_TEXTURE_COUNT:int = 10 # the last one is the ceiling
const DOOR_TEXTURE_COUNT:int = 6
const ANIM_OVERLAY_COUNT:int = 64
const AUTOMAP_SIZE:int = TILE_COUNT

const ZPOS_PER_FLOOR_HEIGHT:int = 8 # object zpos (0..127) per tile floor_height step (0..15)

# UW1 LEV.ARK layout
const UW1_LEVEL_COUNT:int = 9
const UW1_BLOCK_MAP:int = 0
const UW1_BLOCK_ANIM_OVERLAY:int = 9
const UW1_BLOCK_TEXTURE_MAPPING:int = 18
const UW1_BLOCK_AUTOMAP:int = 27
const UW1_BLOCK_MAP_NOTES:int = 36

# map block offsets
const MAP_OFFSET_TILES:int = 0x0000
const MAP_OFFSET_MOBILE_OBJECTS:int = 0x4000
const MAP_OFFSET_STATIC_OBJECTS:int = 0x5b00
const MAP_OFFSET_MOBILE_FREE_LIST:int = 0x7300
const MAP_OFFSET_STATIC_FREE_LIST:int = 0x74fc
const MAP_OFFSET_ACTIVE_MOBILES:int = 0x7afc
const MAP_OFFSET_ACTIVE_MOBILE_COUNT:int = 0x7c00
const MAP_OFFSET_MOBILE_FREE_COUNT:int = 0x7c02
const MAP_OFFSET_STATIC_FREE_COUNT:int = 0x7c04
const MAP_OFFSET_MARKER:int = 0x7c06
const MAP_BLOCK_SIZE:int = 0x7c08
const MAP_MARKER:int = 0x7577

enum TileType {
	SOLID,      # 0 wall
	OPEN,       # 1 empty square
	DIAG_SE,    # 2 diagonal, open to the south east
	DIAG_SW,    # 3 diagonal, open to the south west
	DIAG_NE,    # 4 diagonal, open to the north east
	DIAG_NW,    # 5 diagonal, open to the north west
	SLOPE_N,    # 6 sloping up to the north
	SLOPE_S,    # 7 sloping up to the south
	SLOPE_E,    # 8 sloping up to the east
	SLOPE_W,    # 9 sloping up to the west
}

# item_id ranges from "data formats.txt" chapter 6
enum ObjectGroup {
	WEAPON,       # 0x000-0x01f weapons and missiles
	ARMOUR,       # 0x020-0x03f armour and clothing
	NPC,          # 0x040-0x07f monsters (0x07f is the player)
	CONTAINER,    # 0x080-0x08f
	LIGHT,        # 0x090-0x097
	WAND,         # 0x098-0x09f
	TREASURE,     # 0x0a0-0x0af
	FOOD,         # 0x0b0-0x0bf comestibles
	SCENERY,      # 0x0c0-0x0df scenery and junk
	RUNE,         # 0x0e0-0x0ff runes and bits of the Key of Infinity
	KEY,          # 0x100-0x10f keys, lockpick, lock
	QUEST,        # 0x110-0x11f quest items
	INVENTORY,    # 0x120-0x12f inventory items, misc
	BOOK,         # 0x130-0x13f books and scrolls
	DOOR,         # 0x140-0x14f
	FURNITURE,    # 0x150-0x15f
	DECAL,        # 0x160-0x16f pillar, decals, force field, special tmap object
	SWITCH,       # 0x170-0x17f
	TRAP,         # 0x180-0x19f
	TRIGGER,      # 0x1a0-0x1bf
	ANIMATED,     # 0x1c0-0x1ff explosions/splats, fountain, silver tree, moving things
}
const OBJECT_GROUP_STARTS:PackedInt32Array = [
	0x000, 0x020, 0x040, 0x080, 0x090, 0x098, 0x0a0, 0x0b0, 0x0c0, 0x0e0, 0x100,
	0x110, 0x120, 0x130, 0x140, 0x150, 0x160, 0x170, 0x180, 0x1a0, 0x1c0,
]

class Tile:
	var type:Level.TileType = Level.TileType.SOLID
	var floor_height:int = 0      # 0..15, multiply by ZPOS_PER_FLOOR_HEIGHT for object zpos units
	var floor_texture:int = 0     # 0..9, index into Level.floor_textures
	var wall_texture:int = 0      # 0..47, index into Level.wall_textures
	var no_magic:bool = false     # no magic can be cast here
	var has_door:bool = false
	var special_light:bool = false # bit 8, always 0 in uw1 (light area flag in uw2)
	var unknown_bit9:bool = false  # bit 9, never used in uw1
	var first_object:int = 0      # index into Level.objects of the first object in the tile chain, 0 = none

class NpcInfo:
	# 19 bytes after the general info of mobile objects (see 4.2.3, partially decoded)
	var hp:int = 0
	var goal:int = 0              # 0..15
	var goal_target:int = 0       # 0..255
	var level:int = 0             # 0..15
	var talked_to:bool = false
	var attitude:int = 0          # 0..3 (0 hostile .. 3 friendly)
	var height:int = 0            # bits 6..12 of the word at 0x07, meaning uncertain
	var home:Vector2i = Vector2i() # home tile
	var heading:int = 0           # 0..31 (meaning uncertain)
	var hunger:int = 0            # 0..127 (meaning uncertain)
	var whoami:int = 0            # conversation slot, 0 = generic
	var raw:PackedByteArray = PackedByteArray() # the full 19 bytes, for the undecoded parts

class LevelObject:
	var index:int = 0             # position in the master object list (0..1023)
	var in_use:bool = false       # false for index 0 and slots in the free lists
	# general info word 0
	var item_id:int = 0           # 0..511
	var flags:int = 0             # bits 9..11 (bit 12 is enchanted)
	var enchanted:bool = false
	var door_dir:bool = false
	var invisible:bool = false
	var is_quantity:bool = false  # link is a quantity / property instead of an object index
	# word 1
	var position:Vector3i = Vector3i() # x, y in tile (0..7), z (0..127)
	var heading:int = 0           # 0..7, x 45 degrees
	# word 2
	var quality:int = 0           # 0..63
	var next:int = 0              # next object in the chain, 0 = end
	# word 3
	var owner:int = 0             # 0..63, owner / special
	var link:int = 0              # 0..1023, raw quantity / special link / property field
	# mobile objects only
	var npc:NpcInfo = null
	# resolved while loading (not stored in the file)
	var tile:Vector2i = Vector2i(-1, -1) # tile whose chain holds this object, -1 if not on the map
	var parent:int = -1           # object whose special link chain holds this object (container, NPC, door, trigger...)

	var object_class:int:         # 0..7, bits 6..8 of item_id (64 ids each)
		get: return (item_id >> 6) & 0x7
	var object_subclass:int:      # 0..3, bits 4..5 of item_id
		get: return (item_id >> 4) & 0x3
	var group:Level.ObjectGroup:
		get: return Level.get_object_group(item_id)
	var is_mobile:bool:
		get: return index < Level.MOBILE_COUNT
	var quantity:int:             # stack size, 1 if the link isn't a quantity
		get: return link if is_quantity and link < 512 else 1
	var special_property:int:     # link - 512 when it holds a special property, -1 otherwise
		get: return link - 512 if is_quantity and link >= 512 else -1
	var special_link:int:         # index of the linked object (contents, trap, lock, spell...), 0 = none
		get: return link if !is_quantity else 0

class AnimOverlay:
	# ANIMO.GR overlay on an object (4.5)
	var object_index:int = 0      # index into Level.objects
	var link_low_bits:int = 0     # low 6 bits of the link word (unknown)
	var unknown:int = 0           # second word, 0xffff in uw1 data
	var tile:Vector2i = Vector2i()

var level_number:int = 0          # 0 based
var tiles:Array[Tile] = []        # TILE_COUNT, index y * MAP_SIZE + x, y = 0 is the south row
var objects:Array[LevelObject] = [] # OBJECT_COUNT, every slot (check in_use)
var free_mobile_slots:PackedInt32Array = PackedInt32Array()
var free_static_slots:PackedInt32Array = PackedInt32Array()
var active_mobiles:PackedInt32Array = PackedInt32Array() # object indices of NPCs in the active list
var wall_textures:PackedInt32Array = PackedInt32Array()  # WALL_TEXTURE_COUNT indices into W64.TR
var floor_textures:PackedInt32Array = PackedInt32Array() # FLOOR_TEXTURE_COUNT indices into F32.TR
var door_textures:PackedInt32Array = PackedInt32Array()  # DOOR_TEXTURE_COUNT indices into DOORS.GR
var anim_overlays:Array[AnimOverlay] = []
var automap:PackedByteArray = PackedByteArray()   # AUTOMAP_SIZE visited bytes per tile, empty if not present
var map_notes:PackedByteArray = PackedByteArray() # raw block, empty if not present

var ceiling_texture:int:          # index into F32.TR
	get: return floor_textures[FLOOR_TEXTURE_COUNT - 1] if floor_textures.size() == FLOOR_TEXTURE_COUNT else 0

static func get_object_group(item_id:int) -> ObjectGroup:
	for i in range(OBJECT_GROUP_STARTS.size() - 1, -1, -1):
		if item_id >= OBJECT_GROUP_STARTS[i]: return i as ObjectGroup
	return ObjectGroup.WEAPON

static func tile_index(x:int, y:int) -> int:
	return y * MAP_SIZE + x

func get_tile(x:int, y:int) -> Tile:
	if x < 0 or y < 0 or x >= MAP_SIZE or y >= MAP_SIZE: return null
	return tiles[tile_index(x, y)]

# objects following a chain of next links, starting at first
func get_chain(first:int) -> Array[LevelObject]:
	var result:Array[LevelObject] = []
	var visited:Dictionary = {}
	var i:int = first
	while i > 0 and i < objects.size() and !visited.has(i):
		visited[i] = true
		result.append(objects[i])
		i = objects[i].next
	return result

func get_tile_objects(x:int, y:int) -> Array[LevelObject]:
	var tile:Tile = get_tile(x, y)
	if tile == null: return get_chain(0)
	return get_chain(tile.first_object)

# contents / linked objects of an object (inventory, container contents, lock, trap...)
func get_linked_objects(obj:LevelObject) -> Array[LevelObject]:
	if obj == null: return get_chain(0)
	return get_chain(obj.special_link)

# block offset in a LEV.ARK, 0 if not present
static func _ark_block_offset(data:PackedByteArray, block:int) -> int:
	if data.size() < 2: return 0
	var count:int = data.decode_u16(0)
	if block < 0 or block >= count or 2 + block * 4 + 4 > data.size(): return 0
	return data.decode_u32(2 + block * 4)

static func level_count_in_ark(data:PackedByteArray) -> int:
	if data.size() < 2: return 0
	return mini(data.decode_u16(0), UW1_LEVEL_COUNT)

static func load_from_ark(filepath:String, level_index:int) -> Level:
	print("Loading level ", level_index + 1, " from ", filepath)
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if data.is_empty():
		printerr("Unable to read level archive ", filepath)
		return null
	return load_from_ark_data(data, level_index)

# UW1 LEV.ARK (uncompressed blocks)
static func load_from_ark_data(data:PackedByteArray, level_index:int) -> Level:
	if level_index < 0 or level_index >= level_count_in_ark(data):
		printerr("Level ", level_index, " is not in the level archive")
		return null
	var level:Level = Level.new()
	level.level_number = level_index

	var map_offset:int = _ark_block_offset(data, UW1_BLOCK_MAP + level_index)
	if map_offset == 0 or map_offset + MAP_BLOCK_SIZE > data.size():
		printerr("Level ", level_index, " has no valid map block")
		return null
	if !level._parse_map_block(data.slice(map_offset, map_offset + MAP_BLOCK_SIZE)): return null

	var tex_offset:int = _ark_block_offset(data, UW1_BLOCK_TEXTURE_MAPPING + level_index)
	if tex_offset == 0 or tex_offset + 0x7a > data.size():
		printerr("Level ", level_index, " has no valid texture mapping block")
		return null
	level._parse_texture_mapping(data.slice(tex_offset, tex_offset + 0x7a))

	var anim_offset:int = _ark_block_offset(data, UW1_BLOCK_ANIM_OVERLAY + level_index)
	if anim_offset != 0 and anim_offset + ANIM_OVERLAY_COUNT * 6 <= data.size():
		level._parse_anim_overlays(data.slice(anim_offset, anim_offset + ANIM_OVERLAY_COUNT * 6))

	var automap_offset:int = _ark_block_offset(data, UW1_BLOCK_AUTOMAP + level_index)
	if automap_offset != 0 and automap_offset + AUTOMAP_SIZE <= data.size():
		level.automap = data.slice(automap_offset, automap_offset + AUTOMAP_SIZE)

	# map notes have no fixed size: take everything up to the next block in the file
	var notes_offset:int = _ark_block_offset(data, UW1_BLOCK_MAP_NOTES + level_index)
	if notes_offset != 0 and notes_offset < data.size():
		var notes_end:int = data.size()
		for b in range(data.decode_u16(0)):
			var o:int = _ark_block_offset(data, b)
			if o > notes_offset and o < notes_end: notes_end = o
		level.map_notes = data.slice(notes_offset, notes_end)

	return level

func _parse_map_block(block:PackedByteArray) -> bool:
	var marker:int = block.decode_u16(MAP_OFFSET_MARKER)
	if marker != MAP_MARKER:
		printerr("Level ", level_number, " map block marker is 0x", "%04x" % marker, ", expected 0x", "%04x" % MAP_MARKER)

	# tiles
	tiles.clear()
	tiles.resize(TILE_COUNT)
	for i in range(TILE_COUNT):
		var w0:int = block.decode_u16(MAP_OFFSET_TILES + i * 4)
		var w1:int = block.decode_u16(MAP_OFFSET_TILES + i * 4 + 2)
		var tile:Tile = Tile.new()
		var t:int = w0 & 0xf
		tile.type = (t if t <= TileType.SLOPE_W else TileType.SOLID) as TileType
		tile.floor_height = (w0 >> 4) & 0xf
		tile.special_light = (w0 >> 8) & 1 == 1
		tile.unknown_bit9 = (w0 >> 9) & 1 == 1
		tile.floor_texture = (w0 >> 10) & 0xf
		tile.no_magic = (w0 >> 14) & 1 == 1
		tile.has_door = (w0 >> 15) & 1 == 1
		tile.wall_texture = w1 & 0x3f
		tile.first_object = w1 >> 6
		tiles[i] = tile

	# objects
	objects.clear()
	objects.resize(OBJECT_COUNT)
	for i in range(OBJECT_COUNT):
		var o:int
		if i < MOBILE_COUNT: o = MAP_OFFSET_MOBILE_OBJECTS + i * MOBILE_OBJECT_SIZE
		else: o = MAP_OFFSET_STATIC_OBJECTS + (i - MOBILE_COUNT) * STATIC_OBJECT_SIZE
		var obj:LevelObject = _parse_object(block, o)
		obj.index = i
		if i < MOBILE_COUNT:
			obj.npc = _parse_npc_info(block.slice(o + 8, o + 8 + NPC_INFO_SIZE))
		objects[i] = obj

	# free lists (stored count is entries - 1)
	free_mobile_slots = PackedInt32Array()
	var mobile_free:int = mini(block.decode_u16(MAP_OFFSET_MOBILE_FREE_COUNT) + 1, MOBILE_COUNT - 2)
	for i in range(mobile_free):
		free_mobile_slots.append(block.decode_u16(MAP_OFFSET_MOBILE_FREE_LIST + i * 2))
	free_static_slots = PackedInt32Array()
	var static_free:int = mini(block.decode_u16(MAP_OFFSET_STATIC_FREE_COUNT) + 1, STATIC_COUNT)
	for i in range(static_free):
		free_static_slots.append(block.decode_u16(MAP_OFFSET_STATIC_FREE_LIST + i * 2))
	for i in range(1, OBJECT_COUNT):
		objects[i].in_use = true
	for i in free_mobile_slots:
		if i > 0 and i < OBJECT_COUNT: objects[i].in_use = false
	for i in free_static_slots:
		if i > 0 and i < OBJECT_COUNT: objects[i].in_use = false

	# active mobiles
	active_mobiles = PackedInt32Array()
	var active_count:int = mini(block.decode_u16(MAP_OFFSET_ACTIVE_MOBILE_COUNT), MAP_OFFSET_ACTIVE_MOBILE_COUNT - MAP_OFFSET_ACTIVE_MOBILES)
	for i in range(active_count):
		active_mobiles.append(block[MAP_OFFSET_ACTIVE_MOBILES + i])

	_resolve_object_locations()
	return true

static func _parse_object(block:PackedByteArray, o:int) -> LevelObject:
	var obj:LevelObject = LevelObject.new()
	var w0:int = block.decode_u16(o)
	var w1:int = block.decode_u16(o + 2)
	var w2:int = block.decode_u16(o + 4)
	var w3:int = block.decode_u16(o + 6)
	obj.item_id = w0 & 0x1ff
	obj.flags = (w0 >> 9) & 0x7
	obj.enchanted = (w0 >> 12) & 1 == 1
	obj.door_dir = (w0 >> 13) & 1 == 1
	obj.invisible = (w0 >> 14) & 1 == 1
	obj.is_quantity = (w0 >> 15) & 1 == 1
	obj.position = Vector3i((w1 >> 13) & 0x7, (w1 >> 10) & 0x7, w1 & 0x7f)
	obj.heading = (w1 >> 7) & 0x7
	obj.quality = w2 & 0x3f
	obj.next = w2 >> 6
	obj.owner = w3 & 0x3f
	obj.link = w3 >> 6
	return obj

static func _parse_npc_info(raw:PackedByteArray) -> NpcInfo:
	var npc:NpcInfo = NpcInfo.new()
	npc.raw = raw
	npc.hp = raw[0x00]
	var goal_word:int = raw.decode_u16(0x03)
	npc.goal = goal_word & 0xf
	npc.goal_target = (goal_word >> 4) & 0xff
	var level_word:int = raw.decode_u16(0x05)
	npc.level = level_word & 0xf
	npc.talked_to = (level_word >> 13) & 1 == 1
	npc.attitude = (level_word >> 14) & 0x3
	npc.height = (raw.decode_u16(0x07) >> 6) & 0x7f
	var home_word:int = raw.decode_u16(0x0e)
	npc.home = Vector2i((home_word >> 10) & 0x3f, (home_word >> 4) & 0x3f)
	npc.heading = raw[0x10] & 0x1f
	npc.hunger = raw[0x11] & 0x7f
	npc.whoami = raw[0x12]
	return npc

# set tile / parent for every object reachable from the tile chains
func _resolve_object_locations():
	var visited:Dictionary = {}
	var linked:Array[LevelObject] = [] # placed objects whose special links still need walking
	for y in range(MAP_SIZE):
		for x in range(MAP_SIZE):
			for obj in get_tile_objects(x, y):
				if visited.has(obj.index): continue
				visited[obj.index] = true
				obj.tile = Vector2i(x, y)
				linked.append(obj)
	while !linked.is_empty():
		var parent_obj:LevelObject = linked.pop_back()
		for child in get_linked_objects(parent_obj):
			if visited.has(child.index): continue
			visited[child.index] = true
			child.parent = parent_obj.index
			linked.append(child)

func _parse_texture_mapping(block:PackedByteArray):
	wall_textures = PackedInt32Array()
	for i in range(WALL_TEXTURE_COUNT):
		wall_textures.append(block.decode_u16(i * 2))
	floor_textures = PackedInt32Array()
	for i in range(FLOOR_TEXTURE_COUNT):
		floor_textures.append(block.decode_u16(0x60 + i * 2))
	door_textures = PackedInt32Array()
	for i in range(DOOR_TEXTURE_COUNT):
		door_textures.append(block[0x74 + i])

# entries without an object (link 0) are unused and skipped
func _parse_anim_overlays(block:PackedByteArray):
	anim_overlays.clear()
	for i in range(ANIM_OVERLAY_COUNT):
		var link_word:int = block.decode_u16(i * 6)
		if link_word >> 6 == 0: continue
		var overlay:AnimOverlay = AnimOverlay.new()
		overlay.object_index = link_word >> 6
		overlay.link_low_bits = link_word & 0x3f
		overlay.unknown = block.decode_u16(i * 6 + 2)
		overlay.tile = Vector2i(block[i * 6 + 4], block[i * 6 + 5])
		anim_overlays.append(overlay)
