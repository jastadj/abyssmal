class_name AbyssmalCell
extends RefCounted

# One map cell of an AbyssmalLevel. Only the cell's own shape and look: objects and mobs are kept
# in the level's instance lists, never in the cell.
# Texture ids are global: wall_texture indexes W64.TR, floor_texture indexes F32.TR.

enum CellType {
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

enum Flag {
	NO_MAGIC      = 1 << 0, # no magic can be cast here
	DOORWAY       = 1 << 1, # the cell has a door frame (the door itself is an object instance)
	SPECIAL_LIGHT = 1 << 2, # unused in uw1 (light area flag in uw2)
}

const MAX_FLOOR_HEIGHT:int = 15

var type:CellType = CellType.SOLID
var floor_height:int = 0      # 0..15
var floor_texture:int = 0     # F32.TR texture id
var wall_texture:int = 0      # W64.TR texture id
var flags:int = 0

func has_flag(flag:Flag) -> bool:
	return flags & flag != 0

func set_flag(flag:Flag, enabled:bool = true) -> void:
	if enabled: flags |= flag
	else: flags &= ~flag

func is_solid() -> bool:
	return type == CellType.SOLID

func is_diagonal() -> bool:
	return type >= CellType.DIAG_SE and type <= CellType.DIAG_NW

func is_slope() -> bool:
	return type >= CellType.SLOPE_N and type <= CellType.SLOPE_W
