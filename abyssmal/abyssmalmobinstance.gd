class_name AbyssmalMobInstance
extends AbyssmalInstance

# One NPC / critter placed in a level. The static data is in "definition", this holds the per mob
# state from the game data (the NPC info of the original mobile object).
# A mob whose parent is an OBJECT is a template held by a create object trap, not a live mob.

var definition:AbyssmalMob = null
var hp:int = 0
var goal:int = 0                   # 0..15
var goal_target:int = -1           # mob id in this level, -1 if the target isn't a mob here (0 in the game data = none / the player)
var npc_level:int = 0              # 0..15
var attitude:int = 0               # 0 hostile .. 3 friendly
var talked_to:bool = false
var home:Vector2i = Vector2i()     # home tile
var npc_heading:int = 0            # 0..31
var hunger:int = 0                 # 0..127
var whoami:int = 0                 # conversation slot, 0 = generic
var active:bool = false            # in the level's active mob list
var inventory:Array[int] = []                 # ids of objects carried
var npc_raw:PackedByteArray = PackedByteArray()     # the 19 NPC info bytes, for the undecoded parts

func is_template() -> bool:
	return parent_type == ParentType.OBJECT

func get_name() -> String:
	return definition.name if definition else ""
