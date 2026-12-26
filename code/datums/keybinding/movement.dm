// Movement keys are read straight from the client's bindings by /client/proc/update_movement_keys(),
// so that you keep walking while you press modifiers. These datums only exist to be rebound.
/datum/keybinding/movement
	category = CATEGORY_MOVEMENT
	weight = WEIGHT_HIGHEST
	var/move_dir

/datum/keybinding/movement/north
	default_keys = list("W", "North")
	name = "North"
	full_name = "Move North"
	move_dir = NORTH

/datum/keybinding/movement/south
	default_keys = list("S", "South")
	name = "South"
	full_name = "Move South"
	move_dir = SOUTH

/datum/keybinding/movement/west
	default_keys = list("A", "West")
	name = "West"
	full_name = "Move West"
	move_dir = WEST

/datum/keybinding/movement/east
	default_keys = list("D", "East")
	name = "East"
	full_name = "Move East"
	move_dir = EAST
