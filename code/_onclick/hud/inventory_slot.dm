/*
	Inventory slots of the human HUD

	One datum per equipment slot button. The HUD builds the slot buttons from them, and uses the same data to put the
	item that sits in a slot on the button's place (see /datum/hud/proc/update_inventory_slots).
*/

/datum/inventory_slot
	var/name	// The name of the button
	var/slot_id	// The slot_ define of the slot, the identifier mobs use for it (not the ID card slot!)
	var/icon_state
	var/dir = SOUTH	// Some icons only draw the background of the button in one direction
	var/screen_loc	// Set in New(), the ui_ defines cannot be used in a var declaration
	var/group = HUD_GROUP_STATIC	// HUD_GROUP_TOGGLEABLE_INVENTORY for the slots that are in the pop-up inventory

// The key the button gets in /datum/hud/screen_objects
/datum/inventory_slot/proc/get_hud_key()
	return "slot_[slot_id]"

/datum/inventory_slot/uniform
	name = "i_clothing"
	slot_id = slot_w_uniform
	icon_state = "center"
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/uniform/New()
	..()
	screen_loc = ui_iclothing

/datum/inventory_slot/suit
	name = "o_clothing"
	slot_id = slot_wear_suit
	icon_state = "equip"
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/suit/New()
	..()
	screen_loc = ui_oclothing

/datum/inventory_slot/id
	name = "id"
	slot_id = slot_wear_id
	icon_state = "id"
	dir = NORTH

/datum/inventory_slot/id/New()
	..()
	screen_loc = ui_id

/datum/inventory_slot/mask
	name = "mask"
	slot_id = slot_wear_mask
	icon_state = "equip"
	dir = NORTH
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/mask/New()
	..()
	screen_loc = ui_mask

/datum/inventory_slot/back
	name = "back"
	slot_id = slot_back
	icon_state = "back"
	dir = NORTH

/datum/inventory_slot/back/New()
	..()
	screen_loc = ui_back

/datum/inventory_slot/left_pocket
	name = "storage1"
	slot_id = slot_l_store
	icon_state = "pocket"

/datum/inventory_slot/left_pocket/New()
	..()
	screen_loc = ui_storage1

/datum/inventory_slot/right_pocket
	name = "storage2"
	slot_id = slot_r_store
	icon_state = "pocket"

/datum/inventory_slot/right_pocket/New()
	..()
	screen_loc = ui_storage2

/datum/inventory_slot/suit_storage
	name = "suit storage"
	slot_id = slot_s_store
	icon_state = "belt"
	dir = WEST //The sprite facing west has the background whereas the others don't.

/datum/inventory_slot/suit_storage/New()
	..()
	screen_loc = ui_sstore1

/datum/inventory_slot/gloves
	name = "gloves"
	slot_id = slot_gloves
	icon_state = "gloves"
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/gloves/New()
	..()
	screen_loc = ui_gloves

/datum/inventory_slot/glasses
	name = "eyes"
	slot_id = slot_glasses
	icon_state = "glasses"
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/glasses/New()
	..()
	screen_loc = ui_glasses

/datum/inventory_slot/ears
	name = "ears"
	slot_id = slot_ears
	icon_state = "ears"
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/ears/New()
	..()
	screen_loc = ui_ears

/datum/inventory_slot/head
	name = "head"
	slot_id = slot_head
	icon_state = "hair"
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/head/New()
	..()
	screen_loc = ui_head

/datum/inventory_slot/shoes
	name = "shoes"
	slot_id = slot_shoes
	icon_state = "shoes"
	group = HUD_GROUP_TOGGLEABLE_INVENTORY

/datum/inventory_slot/shoes/New()
	..()
	screen_loc = ui_shoes

/datum/inventory_slot/belt
	name = "belt"
	slot_id = slot_belt
	icon_state = "belt"

/datum/inventory_slot/belt/New()
	..()
	screen_loc = ui_belt
