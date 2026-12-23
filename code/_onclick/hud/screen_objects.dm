/*
	Screen objects
	Todo: improve/re-implement

	Screen objects are only used for the hud and should not appear anywhere "in-game".
	They are used with the client/screen list and the screen_loc var.
	For more information, see the byond documentation on the screen_loc and screen vars.
*/

/obj/abstract
	vis_flags = 0

/obj/abstract/screen
	name = ""
	icon = 'icons/mob/screen1.dmi'
	layer = HUD_BASE_LAYER
	var/obj/master = null	//A reference to the object in the slot. Grabs or items, generally.
	var/gun_click_time = -100 //I'm lazy.
	var/globalscreen = 0 //This screen object is not unique to one screen, can be seen by many, prevents deletion by reset_screen()
	appearance_flags = NO_CLIENT_COLOR
	plane = HUD_PLANE

	// The HUD this object was registered in with /datum/hud/proc/add_screen_object(), the key it is stored under and its group.
	var/datum/hud/registered_hud
	var/hud_key
	var/hud_group

	// Set for the status displays that are hidden together with the rest of the HUD by F12 even though they are not in a hidden group.
	var/hides_with_hud = FALSE

	// A pointer (&mob.var) to the var that holds this object, which is set to null when the object is deleted.
	// Objects made by add_screen_object() get this from its var_pointer argument.
	var/pointer_to_var

/obj/abstract/screen/Destroy()
	// Unregistering makes the object forget its var pointer, so keep it for the clean up below.
	// An object that was replaced by a newer one in the registry has no pointer left and leaves the var alone.
	var/pointer = pointer_to_var

	// Objects made by add_screen_object() unregister themselves, the HUD keeps no stale references to them.
	if(registered_hud)
		registered_hud.remove_screen_object(src)

	// Screens live in many places, in many lists, and many vars.
	// Ideally, you should want to null the screen vars when the parent object is qdeleted.
	// However, this cannot always be possible due to either technical debt, or in some cases the screen object being deleted without its parent being deleted.
	// This pointer is here to tell the screen object where it lives and to `null` it appropriately.
	// As a note, DM pointers are not *really* pointers. They can rather be viewed as tunnels.
	// var/pointer = &object is basically creating a {object_holder_var, read_var["object"]} instruction.
	// And *pointer = null is basically telling DM {object_holder_var, set_var["object"] = null} instruction [roughly speaking]..
	// So this clever trick allows us to null the var holding us hostage WITHOUT knowing it by name.
	// This is, by the way, an intended usage of pointers according to the ref.

	// One weakness of this implementation is that the instruction {object_holder_var, read_var["object"]} holds an internal reference to object_holder_var.
	// This should only be a problem if the screen obj's object_holder_var is destroyed but the HUD/screen obj isn't.
	// This shouldn't happen.

	// This block is wrapped in try/catch because if you use pointers wrong it throws a runtime and could crash the entire Destroy() proc. Better be safe than sorry.
	try
		if (pointer)
			*pointer = null
	catch (var/exception/E)
		log_debug("Error in handling screen objects pointers. [E.name] at file [E.file] and [E.line]")

	pointer_to_var = null

	animate(src)
	master = null
	..()

/obj/abstract/screen/text
	icon = null
	icon_state = null
	mouse_opacity = 0
	screen_loc = "CENTER-7,CENTER-7"
	maptext_height = 480
	maptext_width = 480

/obj/abstract/screen/schematics
	var/datum/rcd_schematic/ourschematic

/obj/abstract/screen/schematics/New(var/atom/loc, var/datum/rcd_schematic/ourschematic)
	if(!ourschematic)
		qdel(src)
		return
	..()
	src.ourschematic = ourschematic
	icon = ourschematic.icon
	icon_state = ourschematic.icon_state
	name = ourschematic.name
	overlays += ourschematic.overlays
	transform = transform*0.8

/obj/abstract/screen/schematics/Click()
	if(ourschematic)
		ourschematic.clicked(usr)

/obj/abstract/screen/schematics/Destroy()
	ourschematic = null
	overlays = list()
	..()

/obj/abstract/screen/inventory
	var/slot_id	//The indentifier for the slot. It has nothing to do with ID cards.
	var/hand_index

/obj/abstract/screen/holomap
	icon = 'icons/480x480.dmi'
	icon_state = "blank"

/obj/abstract/screen/holomap/Click(location,control,params)
	var/obj/structure/deathsquad_gravpult/G = locate() in get_turf(usr)
	if (!G) return
	var/list/params_list = params2list(params)
	if (params_list.len)
		var/new_aim = clamp(text2num(params_list["icon-y"]), 0, 480)
		if (new_aim>6)
			G.aim = new_aim
			G.update_aim()



///////////////////////////////////////INTERFACE SCREEN OBJECT/////////////////////////////
//Alright, here's some documentation,
//Unlike most (all?) other screen objects, this one ISN'T added to client screens along with their HUD.
//Instead, it is stored by objects (such as computers, or other machines), and sent to users on demand
//This allows things such as useable buttons on holomaps, or other contextual prompts.
//Basically alternatives to pop-up windows. Good for immersions, etc.
//
//So here's how it works:
//1- a user opened your machine's interface, make and store a new /obj/abstract/screen/interface (check New() bellow to understand the different parameters)
//2- you can give your object a name so it wears it upon mouse_over
//3- add the object to your user's screen like so: user.client.screen += your_button
//4- once the user click on the button, interface_act() gets called. If your machine has multiple buttons, set different "action" vars to differentiate them.
//5- once the user has finished using your interface, DON'T forget to remove the object from their screen, and qdel() it.

/obj/abstract/screen/interface
	name = "Button"
	mouse_opacity = 1
	layer = ABOVE_HUD_LAYER+1
	var/mob/user = null
	var/obj/machine = null
	var/action = ""

/obj/abstract/screen/interface/New(turf/loc,u,m,a,i,i_s="",l="CENTER,CENTER",px=0,py=0)
	user = u			//the user whose screen the button is gonna appear on, so we can relay the info to the machine
	machine = m			//the machine we're the interface of (ex: gravpult)
	action = a			//your action, use any string (ex:"Launch").
	icon = i			//your icon
	icon_state = i_s	//your icon_state
	screen_loc = l		//where your button will appear on the user's screen, check DM documentation for nomenclature.
	pixel_x = px		//pixel_x should you need it
	pixel_y = py		//pixel_y should you need it

/obj/abstract/screen/interface/Click(location,control,params)
	machine.interface_act(user,action)

/obj/proc/interface_act(var/user)//if your machine has multiple buttons, you may want to use a switch(). Think of this proc as some sort of Topic().
	return

///////////////////////////////////////

/obj/abstract/screen/close
	name = "close"
	globalscreen = 1

/obj/abstract/screen/close/Click()
	if(master)
		if(istype(master, /obj/item/weapon/storage))
			var/obj/item/weapon/storage/S = master
			S.close(usr)
		else if(istype(master, /obj/item/device/rcd))
			var/obj/item/device/rcd/rcd = master
			rcd.show_default(usr)
	return 1

/obj/abstract/screen/grab
	name = "grab"

/obj/abstract/screen/grab/Click()
	var/obj/item/weapon/grab/G = master
	G.s_click(src)
	return 1

/obj/abstract/screen/grab/attack_hand()
	return

/obj/abstract/screen/grab/attackby()
	return

/obj/abstract/screen/storage
	name = "storage"
	globalscreen = 1

/obj/abstract/screen/storage/Click(location, control, params)
	if(usr.attack_delayer.blocked())
		return
	if(usr.incapacitated())
		return 1
	if (istype(usr.loc,/obj/mecha)) // stops inventory actions in a mech
		if(istype(master,/obj/item/weapon/storage)) //should always be true, but sanity
			var/obj/item/weapon/storage/S = master
			if(!S.distance_interact(usr))
				return 1
			//else... continue onward to master.attackby
		else
			//master isn't storage, exit
			return 1
	if(master)
		var/obj/item/I = usr.get_active_hand()
		var/obj/item/master_item = master
		if(I && master_item.can_quick_store(I))
			master_item.quick_store(I, usr)
			//usr.next_move = world.time+2
	return 1

/obj/abstract/screen/nocontext/MouseEntered(location, control, params)
	usr?.client?.show_popup_menus = FALSE

/obj/abstract/screen/nocontext/MouseExited(location, control, params)
	if(ismalf(usr))
		return
	usr?.client?.show_popup_menus = TRUE

/obj/abstract/screen/gun
	name = "gun"
	icon = 'icons/mob/screen1.dmi'
	master = null
	dir = 2

/obj/abstract/screen/gun/move
	name = "Allow Walking"
	icon_state = "no_walk0"
	screen_loc = ui_gun2

/obj/abstract/screen/gun/run
	name = "Allow Running"
	icon_state = "no_run0"
	screen_loc = ui_gun3

/obj/abstract/screen/gun/item
	name = "Allow Item Use"
	icon_state = "no_item0"
	screen_loc = ui_gun1

/obj/abstract/screen/gun/mode
	name = "Toggle Gun Mode"
	icon_state = "gun0"
	screen_loc = ui_gun_select

/obj/abstract/screen/gun/MouseEntered(location,control,params)
	//openToolTip(usr,src,params,title = name,content = desc)
	usr.client?.tooltips?.show(src, mouse=params, title=name, content=desc)

/obj/abstract/screen/gun/MouseExited()
	usr.client?.tooltips?.hide()

/proc/get_random_zone_sel()
	return pick("l_foot", "r_foot", "l_leg", "r_leg", "l_hand", "r_hand", "l_arm", "r_arm", "chest", "groin", "eyes", "mouth", "head")

/obj/abstract/screen/zone_sel
	name = "damage zone"
	icon_state = "zone_sel"
	screen_loc = ui_zonesel
	hides_with_hud = TRUE
	var/selecting = LIMB_CHEST

/obj/abstract/screen/zone_sel/Click(location, control,params)
	var/list/PL = params2list(params)
	var/icon_x = text2num(PL["icon-x"])
	var/icon_y = text2num(PL["icon-y"])
	var/old_selecting = selecting //We're only going to update_icon() if there's been a change

	switch(icon_y)
		if(1 to 3) //Feet
			switch(icon_x)
				if(10 to 15)
					selecting = LIMB_RIGHT_FOOT
				if(17 to 22)
					selecting = LIMB_LEFT_FOOT
				else
					return 1
		if(4 to 9) //Legs
			switch(icon_x)
				if(10 to 15)
					selecting = LIMB_RIGHT_LEG
				if(17 to 22)
					selecting = LIMB_LEFT_LEG
				else
					return 1
		if(10 to 13) //Hands and groin
			switch(icon_x)
				if(8 to 11)
					selecting = LIMB_RIGHT_HAND
				if(12 to 20)
					selecting = LIMB_GROIN
				if(21 to 24)
					selecting = LIMB_LEFT_HAND
				else
					return 1
		if(14 to 22) //Chest and arms to shoulders
			switch(icon_x)
				if(8 to 11)
					selecting = LIMB_RIGHT_ARM
				if(12 to 20)
					selecting = LIMB_CHEST
				if(21 to 24)
					selecting = LIMB_LEFT_ARM
				else
					return 1
		if(23 to 30) //Head, but we need to check for eye or mouth
			if(icon_x in 12 to 20)
				selecting = LIMB_HEAD
				switch(icon_y)
					if(23 to 24)
						if(icon_x in 15 to 17)
							selecting = "mouth"
					if(26) //Eyeline, eyes are on 15 and 17
						if(icon_x in 14 to 18)
							selecting = "eyes"
					if(25 to 27)
						if(icon_x in 15 to 17)
							selecting = "eyes"

	if(old_selecting != selecting)
		update_icon()
	return 1

/obj/abstract/screen/zone_sel/update_icon()
	overlays.len = 0
	overlays += image('icons/mob/zone_sel.dmi', "[selecting]")

/obj/abstract/screen/clicker
	icon = 'icons/mob/screen1.dmi'
	icon_state = "blank"
	plane = CLICKCATCHER_PLANE
	mouse_opacity = 2
	globalscreen = 1
	screen_loc = ui_entire_screen

/obj/abstract/screen/clicker/Click(location, control, params)
	var/list/modifiers = params2list(params)
	var/turf/T = screen_loc2turf(modifiers["screen-loc"], get_turf(usr), usr)
	T.Click(location, control, params)
	return 1

/proc/screen_loc2turf(scr_loc, turf/origin, mob/user)
	var/list/screenxy = splittext(scr_loc, ",")
	var/list/screenx = splittext(screenxy[1], ":")
	var/list/screeny = splittext(screenxy[2], ":")
	var/X = screenx[1]
	var/Y = screeny[1]
	var/view = world.view
	if(user && user.client)
		view = user.client.view
	X = clamp((origin.x + text2num(X) - (view + 1)), 1, world.maxx)
	Y = clamp((origin.y + text2num(Y) - (view + 1)), 1, world.maxy)
	return locate(X, Y, origin.z)

/obj/abstract/screen/Click(location, control, params)
	if(!usr)
		return 1

	if(map.special_ui(src,usr))
		return 1 //exit early, we found our UI on map

	// Plain screen objects do nothing when clicked. The clickable HUD buttons are subtypes with their own Click(),
	// see screen_buttons.dm. They call this proc first and stop when it returns TRUE.
	return 0

/client/proc/reset_screen()
	for(var/obj/abstract/screen/objects in src.screen)
		if(!objects.globalscreen)
			qdel(objects)
	src.screen = null

/obj/abstract/screen/dissolvable()
	return 0
