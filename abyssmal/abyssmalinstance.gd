class_name AbyssmalInstance
extends RefCounted

# Base class for things placed in an AbyssmalLevel: AbyssmalObjectInstance and AbyssmalMobInstance.
# Instances are level scoped: each one lives in its level's objects or mobs list and "id" is its
# index in that list. An instance is either in the world (parent_type WORLD, has a position) or held
# by another instance (inside a container, carried by a mob, linked to a trap...).
#
# Positions are in tile units: x east, y north (tile (0, 0) is the south west corner),
# z in floor height units (cell floor_height 0..15 is the same scale).

enum ParentType { WORLD, OBJECT, MOB }

const POSITION_STEPS_PER_TILE:int = 8   # object x/y steps per tile in the game data
const POSITION_STEPS_PER_HEIGHT:int = 8 # object z steps per floor height step in the game data

var id:int = -1                  # index in the level's list
var item_id:int = -1
var position:Vector3 = Vector3() # only meaningful when in the world
var heading:int = 0              # 0..7, x 45 degrees
var parent_type:ParentType = ParentType.WORLD
var parent:int = -1              # id of the holder in the level's objects (OBJECT) or mobs (MOB) list
var quality:int = 0              # 0..63
var owner:int = 0                # 0..63, owner / special
var invisible:bool = false
var has_anim_overlay:bool = false # has an ANIMO.GR overlay
var source_index:int = -1        # object index in the original level data, for reference

var tile:Vector2i:               # (-1, -1) when not in the world
	get: return Vector2i(floori(position.x), floori(position.y)) if is_in_world() else Vector2i(-1, -1)
var heading_degrees:float:
	get: return heading * 45.0

func is_in_world() -> bool:
	return parent_type == ParentType.WORLD

# game data position (tile, x/y step 0..7 in the tile, z 0..127) to tile units
static func position_from_game(game_tile:Vector2i, steps:Vector3i) -> Vector3:
	return Vector3(
		game_tile.x + (steps.x + 0.5) / POSITION_STEPS_PER_TILE,
		game_tile.y + (steps.y + 0.5) / POSITION_STEPS_PER_TILE,
		float(steps.z) / POSITION_STEPS_PER_HEIGHT)
