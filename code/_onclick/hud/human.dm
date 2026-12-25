/datum/hud/proc/human_hud(var/ui_style='icons/mob/screen1_White.dmi', var/ui_color = "#ffffff", var/ui_alpha = 255)


	src.adding = list()
	src.other = list()
	src.hotkeybuttons = list() //These can be disabled for hotkey usersx

	var/obj/abstract/screen/using
	var/obj/abstract/screen/inventory/inv_box

	using = new /obj/abstract/screen
	using.name = "act_intent"
	using.dir = SOUTHWEST
	using.icon = ui_style
	using.icon_state = "intent_"+mymob.a_intent
	using.screen_loc = ui_acti
	src.adding += using
	action_intent = using

	using.pointer_to_list = &src.adding
	using.pointer_to_var = &action_intent

//intent small hud objects
	var/icon/ico

	ico = new(ui_style, "black")
	ico.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, -1,-1,-1,-1)
	ico.DrawBox(rgb(255,255,255,1),1,ico.Height()/2,ico.Width()/2,ico.Height())
	using = new /obj/abstract/screen(src)
	using.name = "help"
	using.icon = ico
	using.screen_loc = ui_acti
	using.layer = HUD_ABOVE_ITEM_LAYER
	src.adding += using
	help_intent = using

	using.pointer_to_list = &src.adding
	using.pointer_to_var = &help_intent

	ico = new(ui_style, "black")
	ico.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, -1,-1,-1,-1)
	ico.DrawBox(rgb(255,255,255,1),ico.Width()/2,ico.Height()/2,ico.Width(),ico.Height())
	using = new /obj/abstract/screen(src)
	using.name = "disarm"
	using.icon = ico
	using.screen_loc = ui_acti
	using.layer = HUD_ABOVE_ITEM_LAYER
	src.adding += using
	disarm_intent = using

	using.pointer_to_list = &src.adding
	using.pointer_to_var = &disarm_intent

	ico = new(ui_style, "black")
	ico.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, -1,-1,-1,-1)
	ico.DrawBox(rgb(255,255,255,1),ico.Width()/2,1,ico.Width(),ico.Height()/2)
	using = new /obj/abstract/screen(src)
	using.name = "grab"
	using.icon = ico
	using.screen_loc = ui_acti
	using.layer = HUD_ABOVE_ITEM_LAYER
	src.adding += using
	grab_intent = using

	using.pointer_to_list = &src.adding
	using.pointer_to_var = &grab_intent

	ico = new(ui_style, "black")
	ico.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, -1,-1,-1,-1)
	ico.DrawBox(rgb(255,255,255,1),1,1,ico.Width()/2,ico.Height()/2)
	using = new /obj/abstract/screen(src)
	using.name = "harm"
	using.icon = ico
	using.screen_loc = ui_acti
	using.layer = HUD_ABOVE_ITEM_LAYER
	src.adding += using
	hurt_intent = using

	using.pointer_to_list = &src.adding
	using.pointer_to_var = &hurt_intent

//end intent small hud objects

	using = new /obj/abstract/screen
	using.name = "mov_intent"
	using.dir = SOUTHWEST
	using.icon = ui_style
	using.icon_state = (mymob.m_intent == "run" ? "running" : "walking")
	using.screen_loc = ui_movi
	using.color = ui_color
	using.alpha = ui_alpha
	src.adding += using
	move_intent = using

	using.pointer_to_list = &src.adding
	using.pointer_to_var = &move_intent

	using = new /obj/abstract/screen
	using.name = "drop"
	using.icon = ui_style
	using.icon_state = "act_drop"
	using.screen_loc = ui_drop_throw
	using.layer = HUD_BASE_LAYER
	using.color = ui_color
	using.alpha = ui_alpha
	src.hotkeybuttons += using

	using.pointer_to_list = &src.hotkeybuttons

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "i_clothing"
	inv_box.dir = SOUTH
	inv_box.icon = ui_style
	inv_box.slot_id = slot_w_uniform
	inv_box.icon_state = "center"
	inv_box.screen_loc = ui_iclothing
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "o_clothing"
	inv_box.dir = SOUTH
	inv_box.icon = ui_style
	inv_box.slot_id = slot_wear_suit
	inv_box.icon_state = "equip"
	inv_box.screen_loc = ui_oclothing
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	init_hand_icons(ui_style, ui_color, ui_alpha)

	using = new /obj/abstract/screen/inventory
	using.name = "hand"
	using.dir = SOUTH
	using.icon = ui_style
	using.icon_state = "hand1"
	using.screen_loc = ui_swaphand1
	using.layer = HUD_BASE_LAYER
	using.color = ui_color
	using.alpha = ui_alpha
	src.adding += using

	using.pointer_to_list = &src.adding

	using = new /obj/abstract/screen/inventory
	using.name = "hand"
	using.dir = SOUTH
	using.icon = ui_style
	using.icon_state = "hand2"
	using.screen_loc = ui_swaphand2
	using.layer = HUD_BASE_LAYER
	using.color = ui_color
	using.alpha = ui_alpha
	src.adding += using

	using.pointer_to_list = &src.adding

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "id"
	inv_box.dir = NORTH
	inv_box.icon = ui_style
	inv_box.icon_state = "id"
	inv_box.screen_loc = ui_id
	inv_box.slot_id = slot_wear_id
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.adding += inv_box

	inv_box.pointer_to_list = &src.adding

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "mask"
	inv_box.dir = NORTH
	inv_box.icon = ui_style
	inv_box.icon_state = "equip"
	inv_box.screen_loc = ui_mask
	inv_box.slot_id = slot_wear_mask
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "back"
	inv_box.dir = NORTH
	inv_box.icon = ui_style
	inv_box.icon_state = "back"
	inv_box.screen_loc = ui_back
	inv_box.slot_id = slot_back
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.adding += inv_box

	inv_box.pointer_to_list = &src.adding

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "storage1"
	inv_box.icon = ui_style
	inv_box.icon_state = "pocket"
	inv_box.screen_loc = ui_storage1
	inv_box.slot_id = slot_l_store
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.adding += inv_box

	inv_box.pointer_to_list = &src.adding

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "storage2"
	inv_box.icon = ui_style
	inv_box.icon_state = "pocket"
	inv_box.screen_loc = ui_storage2
	inv_box.slot_id = slot_r_store
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.adding += inv_box

	inv_box.pointer_to_list = &src.adding

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "suit storage"
	inv_box.icon = ui_style
	inv_box.dir = 8 //The sprite at dir=8 has the background whereas the others don't.
	inv_box.icon_state = "belt"
	inv_box.screen_loc = ui_sstore1
	inv_box.slot_id = slot_s_store
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.adding += inv_box

	inv_box.pointer_to_list = &src.adding

	using = new /obj/abstract/screen
	using.name = "resist"
	using.icon = ui_style
	using.icon_state = "act_resist"
	using.screen_loc = ui_pull_resist
	using.layer = HUD_BASE_LAYER
	using.color = ui_color
	using.alpha = ui_alpha
	src.hotkeybuttons += using

	using.pointer_to_list = &src.hotkeybuttons

	using = new /obj/abstract/screen
	using.name = "rest"
	using.icon = ui_style
	using.icon_state = (mymob.resting ? "act_rest_on" : "act_rest_off")
	using.screen_loc = ui_rest
	using.layer = HUD_BASE_LAYER
	using.color = ui_color
	using.alpha = ui_alpha
	src.hotkeybuttons += using
	rest_intent = using

	using.pointer_to_list = &src.hotkeybuttons

	using = new /obj/abstract/screen
	using.name = "toggle"
	using.icon = ui_style
	using.icon_state = "other"
	using.screen_loc = ui_inventory
	using.color = ui_color
	using.alpha = ui_alpha
	src.adding += using

	using.pointer_to_list = &src.adding

	using = new /obj/abstract/screen
	using.name = "equip"
	using.icon = ui_style
	using.icon_state = "act_equip"
	using.screen_loc = ui_equip
	using.color = ui_color
	using.alpha = ui_alpha
	src.adding += using

	using.pointer_to_list = &src.adding

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "gloves"
	inv_box.icon = ui_style
	inv_box.icon_state = "gloves"
	inv_box.screen_loc = ui_gloves
	inv_box.slot_id = slot_gloves
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "eyes"
	inv_box.icon = ui_style
	inv_box.icon_state = "glasses"
	inv_box.screen_loc = ui_glasses
	inv_box.slot_id = slot_glasses
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "ears"
	inv_box.icon = ui_style
	inv_box.icon_state = "ears"
	inv_box.screen_loc = ui_ears
	inv_box.slot_id = slot_ears
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "head"
	inv_box.icon = ui_style
	inv_box.icon_state = "hair"
	inv_box.screen_loc = ui_head
	inv_box.slot_id = slot_head
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "shoes"
	inv_box.icon = ui_style
	inv_box.icon_state = "shoes"
	inv_box.screen_loc = ui_shoes
	inv_box.slot_id = slot_shoes
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.other += inv_box

	inv_box.pointer_to_list = &src.other

	inv_box = new /obj/abstract/screen/inventory
	inv_box.name = "belt"
	inv_box.icon = ui_style
	inv_box.icon_state = "belt"
	inv_box.screen_loc = ui_belt
	inv_box.slot_id = slot_belt
	inv_box.layer = HUD_BASE_LAYER
	inv_box.color = ui_color
	inv_box.alpha = ui_alpha
	src.adding += inv_box

	inv_box.pointer_to_list = &src.adding

	mymob.throw_icon = new /obj/abstract/screen
	mymob.throw_icon.icon = ui_style
	mymob.throw_icon.icon_state = "act_throw_off"
	mymob.throw_icon.name = "throw"
	mymob.throw_icon.screen_loc = ui_drop_throw
	mymob.throw_icon.color = ui_color
	mymob.throw_icon.alpha = ui_alpha
	src.hotkeybuttons += mymob.throw_icon

	mymob.throw_icon.pointer_to_list = &src.hotkeybuttons
	mymob.throw_icon.pointer_to_var = &mymob.throw_icon

	mymob.kick_icon = new /obj/abstract/screen
	mymob.kick_icon.name = "kick"
	mymob.kick_icon.icon = ui_style
	mymob.kick_icon.icon_state = "act_kick"
	mymob.kick_icon.screen_loc = ui_kick_bite
	mymob.kick_icon.color = ui_color
	mymob.kick_icon.alpha = ui_alpha
	src.hotkeybuttons += mymob.kick_icon

	mymob.kick_icon.pointer_to_list = &src.hotkeybuttons
	mymob.kick_icon.pointer_to_var = &mymob.kick_icon

	mymob.bite_icon = new /obj/abstract/screen
	mymob.bite_icon.name = "bite"
	mymob.bite_icon.icon = ui_style
	mymob.bite_icon.icon_state = "act_bite"
	mymob.bite_icon.screen_loc = ui_kick_bite
	mymob.bite_icon.color = ui_color
	mymob.bite_icon.alpha = ui_alpha
	src.hotkeybuttons += mymob.bite_icon

	mymob.bite_icon.pointer_to_list = &src.hotkeybuttons
	mymob.bite_icon.pointer_to_var = &mymob.bite_icon

	mymob.internals = new /obj/abstract/screen
	mymob.internals.icon = 'icons/mob/screen1.dmi'
	if(iscarbon(mymob))
		var/mob/living/carbon/C = mymob
		C.update_internals()
	else
		mymob.internals.icon_state = "internal-oxy-0"
	mymob.internals.name = "internal"
	mymob.internals.screen_loc = ui_internal

	mymob.internals.pointer_to_var = &mymob.internals

	mymob.healths = new /obj/abstract/screen
	mymob.healths.icon = ui_style
	mymob.healths.icon_state = "health0"
	mymob.healths.name = "health"
	mymob.healths.screen_loc = ui_health

	mymob.healths.pointer_to_var = &mymob.healths

	mymob.pullin = new /obj/abstract/screen
	mymob.pullin.icon = ui_style
	mymob.pullin.icon_state = "pull0"
	mymob.pullin.name = "pull"
	mymob.pullin.screen_loc = ui_pull_resist
	src.hotkeybuttons += mymob.pullin

	mymob.pullin.pointer_to_list = &src.hotkeybuttons
	mymob.pullin.pointer_to_var = &mymob.pullin

	mymob.zone_sel = new /obj/abstract/screen/zone_sel
	mymob.zone_sel.icon = ui_style
	mymob.zone_sel.color = ui_color
	mymob.zone_sel.alpha = ui_alpha
	mymob.zone_sel.overlays.len = 0
	mymob.zone_sel.overlays += image('icons/mob/zone_sel.dmi', "[mymob.zone_sel.selecting]")

	//Handle the gun settings buttons
	mymob.gun_setting_icon = new /obj/abstract/screen/gun/mode
	mymob.gun_setting_icon.pointer_to_var = &mymob.gun_setting_icon

	if (mymob.client)
		if (mymob.client.gun_mode) // If in aim mode, correct the sprite
			mymob.gun_setting_icon.dir = 2
	for(var/obj/item/weapon/gun/G in mymob) // If targeting someone, display other buttons
		if (G.target)
			mymob.item_use_icon = new /obj/abstract/screen/gun/item
			if (mymob.client.target_can_click)
				mymob.item_use_icon.dir = 1
			src.adding += mymob.item_use_icon

			mymob.item_use_icon.pointer_to_list = &src.adding

			mymob.gun_move_icon = new /obj/abstract/screen/gun/move
			if (mymob.client.target_can_move)
				mymob.gun_move_icon.dir = 1
				mymob.gun_run_icon = new /obj/abstract/screen/gun/run
				if (mymob.client.target_can_run)
					mymob.gun_run_icon.dir = 1
				src.adding += mymob.gun_run_icon
				mymob.gun_run_icon.pointer_to_list = &src.adding

			src.adding += mymob.gun_move_icon
			mymob.gun_move_icon.pointer_to_list = &src.adding

	mymob.client.reset_screen()

	mymob.client.screen += list(mymob.throw_icon, mymob.kick_icon, mymob.bite_icon, mymob.zone_sel, mymob.internals, mymob.healths, mymob.pullin, mymob.gun_setting_icon)
	mymob.client.screen += src.adding + src.hotkeybuttons
	inventory_shown = 0

	return


/mob/living/carbon/human/verb/toggle_hotkey_verbs()
	set category = "OOC"
	set name = "Toggle hotkey buttons"
	set desc = "This disables or enables the user interface buttons which can be used with hotkeys."

	if(hud_used.hotkey_ui_hidden)
		if(hud_used.hud_shown) //F12 brings them back otherwise
			client.screen += hud_used.hotkeybuttons
		hud_used.hotkey_ui_hidden = 0
	else
		client.screen -= hud_used.hotkeybuttons
		hud_used.hotkey_ui_hidden = 1
