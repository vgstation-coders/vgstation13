/datum/keybinding/carbon
	category = CATEGORY_CARBON
	weight = WEIGHT_LIVING

/datum/keybinding/carbon/can_use(client/user)
	return iscarbon(user.mob)

/// Takes from, or puts into, a numbered slot of the storage you are wearing.
/datum/keybinding/carbon/storage_slot
	var/slot

/datum/keybinding/carbon/storage_slot/down(client/user)
	var/mob/living/carbon/C = user.mob
	C.hotkey_box_slot(slot)
	return TRUE

/datum/keybinding/carbon/storage_slot/one
	hotkey_keys = list("Ctrl1")
	classic_keys = list(UNBOUND_KEY)
	name = "storage_slot_1"
	full_name = "Storage Slot 1"
	slot = 1

/datum/keybinding/carbon/storage_slot/two
	hotkey_keys = list("Ctrl2")
	classic_keys = list(UNBOUND_KEY)
	name = "storage_slot_2"
	full_name = "Storage Slot 2"
	slot = 2

/datum/keybinding/carbon/storage_slot/three
	hotkey_keys = list("Ctrl3")
	classic_keys = list(UNBOUND_KEY)
	name = "storage_slot_3"
	full_name = "Storage Slot 3"
	slot = 3

/datum/keybinding/carbon/storage_slot/four
	hotkey_keys = list("Ctrl4")
	classic_keys = list(UNBOUND_KEY)
	name = "storage_slot_4"
	full_name = "Storage Slot 4"
	slot = 4

/datum/keybinding/carbon/storage_slot/five
	hotkey_keys = list("Ctrl5")
	classic_keys = list(UNBOUND_KEY)
	name = "storage_slot_5"
	full_name = "Storage Slot 5"
	slot = 5

/datum/keybinding/carbon/storage_slot/six
	hotkey_keys = list("Ctrl6")
	classic_keys = list(UNBOUND_KEY)
	name = "storage_slot_6"
	full_name = "Storage Slot 6"
	slot = 6

/datum/keybinding/carbon/storage_slot/seven
	hotkey_keys = list("Ctrl7")
	name = "storage_slot_7"
	full_name = "Storage Slot 7"
	slot = 7

/datum/keybinding/carbon/storage_slot/eight
	hotkey_keys = list("Ctrl8")
	name = "storage_slot_8"
	full_name = "Storage Slot 8"
	slot = 8

/datum/keybinding/carbon/storage_slot/nine
	hotkey_keys = list("Ctrl9")
	name = "storage_slot_9"
	full_name = "Storage Slot 9"
	slot = 9
