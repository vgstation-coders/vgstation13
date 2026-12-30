

/obj/item/stack/sheet
	name = "sheet"
	flags = FPRINT
	w_class = W_CLASS_MEDIUM
	force = 5
	throwforce = 5
	max_amount = MAX_SHEET_STACK_AMOUNT
	throw_speed = 3
	throw_range = 3
	attack_verb = list("bashes", "batters", "bludgeons", "thrashes", "smashes")
	perunit=3750
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/sheets_n_ores.dmi', "right_hand" = 'icons/mob/in-hand/right/sheets_n_ores.dmi')
	var/mat_type //What material this is. e.g. MAT_GLASS, MAT_DIAMOND, etc.
	mech_flags = MECH_SCAN_FAIL

/obj/item/stack/sheet/initialize(mapload, amount)
	. = ..()
	if(pixel_x == initial(pixel_x) && pixel_y == initial(pixel_y)) // Not placed by the map
		pick_pixel_offsets()

/obj/item/stack/sheet/proc/pick_pixel_offsets()
	pixel_x = (rand(0,4)-4) * PIXEL_MULTIPLIER
	pixel_y = (rand(0,4)-4) * PIXEL_MULTIPLIER