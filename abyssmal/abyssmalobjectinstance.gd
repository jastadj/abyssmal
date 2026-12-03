class_name AbyssmalObjectInstance
extends AbyssmalInstance

# One object placed in a level (or held by another instance). The static data is in "definition",
# this only holds what is unique to this copy.

var definition:AbyssmalObject = null
var quantity:int = 1               # stack size
var special_property:int = -1      # special property value (enchantment, book text, trap data...), -1 = none
var enchanted:bool = false
var door_open:bool = false         # door direction / open flag from the game data
var flags:int = 0                  # 3 undecoded flag bits from the game data
var contents:Array[int] = []                         # ids of objects held / linked (container contents, a door's lock, a trigger's trap...)
var linked_mobs:Array[int] = []                    # ids of mobs linked to this object (create object trap templates)

func get_name() -> String:
	return definition.name if definition else ""
