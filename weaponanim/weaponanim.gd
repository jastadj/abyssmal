class_name WeaponAnim
extends RefCounted

# Weapon attack animations (see "data formats.txt" 3.9 Weapon animations).
#
# WEAPONS.GR  : 224 frames, 112 right handed followed by 112 left handed.
#               Per hand, 4 weapon types (sword, axe, mace, fist) of 28 frames each:
#               3 attacks (slash, stab, hack) of 9 frames (4 power-up + 5 attack),
#               then one "ready" frame. Blank frames are tiny (1x1 in UW1) images.
# WEAPONS.DAT : 8 coordinate sets (right sword/axe/mace/fist, left sword/axe/mace/fist),
#               each 28 x bytes then 28 y bytes. The coordinate is the frame's upper
#               left corner, relative to the lower left corner of the 3D view.
# WEAPONS.CM  : 2 aux palettes (16 colors) for the frames, one per skin color.
#               Palette 0 matches ALLPALS.DAT aux palette 30, which the frames reference.

const HAND_COUNT:int = 2
const WEAPON_COUNT:int = 4
const ATTACK_COUNT:int = 3
const FRAMES_PER_ATTACK:int = 9
const POWERUP_FRAMES:int = 4
const FRAMES_PER_WEAPON:int = ATTACK_COUNT * FRAMES_PER_ATTACK + 1 # 28
const FRAMES_PER_HAND:int = WEAPON_COUNT * FRAMES_PER_WEAPON # 112
const READY_FRAME:int = FRAMES_PER_WEAPON - 1 # 27
const VIEW_SIZE := Vector2i(176, 112) # UW1 3D view size, coordinates are relative to its lower left

const HAND_NAMES:PackedStringArray = ["Right", "Left"]
const WEAPON_NAMES:PackedStringArray = ["Sword", "Axe", "Mace", "Fist"]
const ATTACK_NAMES:PackedStringArray = ["Slash", "Stab", "Hack"]

var frames:Array = [] # IndexedImage per WEAPONS.GR entry (224)
var positions:Array = [] # per coordinate set (hand * WEAPON_COUNT + weapon): Array of 28 Vector2i
var aux_palette:AuxPalette = null # WEAPONS.CM skin color aux palettes

# WEAPONS.CM
func load_aux_palettes_from_binary(filepath:String) -> bool:
	print("Loading weapon animation aux palettes from ", filepath)
	aux_palette = AuxPalette.load_from_binary(filepath)
	if aux_palette == null or aux_palette.aux_palettes.is_empty():
		aux_palette = null
		return false
	return aux_palette.generate_texture()

# WEAPONS.DAT
func load_positions_from_binary(filepath:String) -> bool:
	print("Loading weapon animation coordinates from ", filepath)
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	var set_size:int = FRAMES_PER_WEAPON * 2
	var set_count:int = HAND_COUNT * WEAPON_COUNT
	if data.size() < set_size * set_count:
		printerr("Weapon animation coordinate file ", filepath, " is too small: ", data.size(), " bytes, expected ", set_size * set_count)
		return false
	positions.clear()
	for s in range(set_count):
		var set_positions:Array = []
		for f in range(FRAMES_PER_WEAPON):
			var x:int = data[s * set_size + f]
			var y:int = data[s * set_size + FRAMES_PER_WEAPON + f]
			set_positions.append(Vector2i(x, y))
		positions.append(set_positions)
	return true

# WEAPONS.GR (already decoded as a graphics archive)
func set_frames_from_archive(imgarchive:ImageArchive) -> bool:
	if imgarchive == null: return false
	if imgarchive.images.size() < HAND_COUNT * FRAMES_PER_HAND:
		printerr("Weapon animation archive ", imgarchive.archive_name, " has ", imgarchive.images.size(), " frames, expected ", HAND_COUNT * FRAMES_PER_HAND)
		return false
	frames = imgarchive.images.duplicate()
	return true

# index into frames for a frame (0..27) of a hand/weapon
static func frame_index(hand:int, weapon:int, frame:int) -> int:
	return hand * FRAMES_PER_HAND + weapon * FRAMES_PER_WEAPON + frame

# frame numbers (0..27) of an attack, attack == ATTACK_COUNT gives the ready frame
static func attack_frames(attack:int) -> Array[int]:
	var result:Array[int] = []
	if attack >= 0 and attack < ATTACK_COUNT:
		for i in range(FRAMES_PER_ATTACK):
			result.append(attack * FRAMES_PER_ATTACK + i)
	else:
		result.append(READY_FRAME)
	return result

func get_frame(hand:int, weapon:int, frame:int) -> IndexedImage:
	var i:int = frame_index(hand, weapon, frame)
	if i < 0 or i >= frames.size(): return null
	return frames[i]

# upper left corner of the frame, relative to the lower left corner of the 3D view (y up)
func get_position(hand:int, weapon:int, frame:int) -> Vector2i:
	var s:int = hand * WEAPON_COUNT + weapon
	if s < 0 or s >= positions.size(): return Vector2i()
	if frame < 0 or frame >= positions[s].size(): return Vector2i()
	return positions[s][frame]

# blank frames are stored as tiny images (the spec says 2x2, UW1 uses 1x1)
static func is_blank(img:IndexedImage) -> bool:
	return img == null or (img.dims.x <= 2 and img.dims.y <= 2)
