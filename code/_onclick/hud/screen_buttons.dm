/*
	HUD buttons

	Every clickable HUD element has its own type that carries its default name and icon_state and that
	implements its own Click(). The base /obj/abstract/screen/Click() only does the checks that every screen
	object shares (no user, map specific UI) and returns TRUE when the click was fully handled by them.
	Subtypes start with "if(..()) return 1" and then do their own work.
	The inventory buttons are the exception: they never call ..() first, because the click handling they replace did not
	do those checks either (it went straight to the delayer and incapacitated checks), and they keep that order.
*/

///////////////////////////////////////// Generic buttons /////////////////////////////////////////

/obj/abstract/screen/toggle_inventory
	name = "toggle"
	icon_state = "other"

/obj/abstract/screen/toggle_inventory/Click(location, control, params)
	if(..())
		return 1
	if(usr.hud_used.inventory_shown)
		usr.hud_used.inventory_shown = 0
		usr.client.screen -= usr.hud_used.other
	else
		usr.hud_used.inventory_shown = 1
		usr.client.screen += usr.hud_used.other

	usr.hud_used.update_inventory_slots(list(HUD_GROUP_TOGGLEABLE_INVENTORY))
	return 1

/obj/abstract/screen/equip
	name = "equip"
	icon_state = "act_equip"

/obj/abstract/screen/equip/Click(location, control, params)
	if(..())
		return 1
	if (istype(usr.loc,/obj/mecha)) // stops inventory actions in a mech
		return 1
	if(iscarbon(usr))
		var/mob/living/carbon/H = usr
		H.quick_equip()
	return 1

/obj/abstract/screen/resist
	name = "resist"
	icon_state = "act_resist"

/obj/abstract/screen/resist/Click(location, control, params)
	if(..())
		return 1
	if(isliving(usr))
		var/mob/living/L = usr
		L.resist()
	return 1

/obj/abstract/screen/rest
	name = "rest"
	icon_state = "act_rest_off"

/obj/abstract/screen/rest/Click(location, control, params)
	if(..())
		return 1
	if(isliving(usr))
		var/mob/living/L = usr
		L.lay_down()
	return 1

/obj/abstract/screen/move_intent
	name = "mov_intent"
	icon_state = "walking"
	dir = SOUTHWEST

/obj/abstract/screen/move_intent/Click(location, control, params)
	if(..())
		return 1
	if (iscarbon(usr))
		var/mob/living/carbon/C = usr
		C.toggle_move_intent()
	return 1

/obj/abstract/screen/internals
	name = "internal"
	icon_state = "internal-oxy-0"

/obj/abstract/screen/internals/Click(location, control, params)
	if(..())
		return 1
	if(iscarbon(usr))
		var/mob/living/carbon/C = usr
		C.toggle_internals(usr)
	return 1

/obj/abstract/screen/pull
	name = "pull"
	icon_state = "pull0"

/obj/abstract/screen/pull/Click(location, control, params)
	if(..())
		return 1
	usr.stop_pulling()
	return 1

/obj/abstract/screen/throw_toggle
	name = "throw"
	icon_state = "act_throw_off"

/obj/abstract/screen/throw_toggle/Click(location, control, params)
	if(..())
		return 1
	if(!usr.stat && isturf(usr.loc) && !usr.restrained())
		usr:toggle_throw_mode()
	return 1

/obj/abstract/screen/drop
	name = "drop"
	icon_state = "act_drop"

/obj/abstract/screen/drop/Click(location, control, params)
	if(..())
		return 1
	usr.drop_item_v()
	return 1

/obj/abstract/screen/kick
	name = "kick"
	icon_state = "act_kick"

/obj/abstract/screen/kick/Click(location, control, params)
	if(..())
		return 1
	if(ishuman(usr))
		var/mob/living/carbon/human/H = usr

		var/list/modifiers = params2list(params)
		if(modifiers["middle"] || modifiers["right"] || modifiers["ctrl"] || modifiers["shift"] || modifiers["alt"])
			H.set_attack_type() //Reset
		else
			H.set_attack_type(ATTACK_KICK)
	return 1

/obj/abstract/screen/bite
	name = "bite"
	icon_state = "act_bite"

/obj/abstract/screen/bite/Click(location, control, params)
	if(..())
		return 1
	if(ishuman(usr))
		var/mob/living/carbon/human/H = usr

		var/list/modifiers = params2list(params)
		if(modifiers["middle"] || modifiers["right"] || modifiers["ctrl"] || modifiers["shift"] || modifiers["alt"])
			H.set_attack_type() //Reset
		else
			H.set_attack_type(ATTACK_BITE)
	return 1

// Health indicator. It has no click action; the per-mob HUDs pick the icon and update the icon_state.
/obj/abstract/screen/health
	name = "health"
	icon_state = "health0"

// The dark panel behind the module list of cyborgs and behind the schematics of the RCD. It is nameless and does nothing when clicked.
/obj/abstract/screen/modules_background
	icon_state = "block"
	dir = SOUTHWEST

///////////////////////////////////////// Intent selector /////////////////////////////////////////

/obj/abstract/screen/act_intent
	name = "act_intent"
	dir = SOUTHWEST

/obj/abstract/screen/act_intent/Click(location, control, params)
	if(..())
		return 1
	usr.a_intent_change("right")
	return 1

// The four small clickable quarters drawn on top of the intent selector.
// The quarter that is drawn is picked by the box coordinates, expressed as fractions of the icon size
// (0 means the first pixel, 0.5 the middle and 1 the last pixel).
/obj/abstract/screen/act_intent_corner
	layer = HUD_ABOVE_ITEM_LAYER
	var/box_left = 0
	var/box_bottom = 0
	var/box_right = 0
	var/box_top = 0

// Builds the invisible click area of the corner out of the intent icon of the player's UI style.
/obj/abstract/screen/act_intent_corner/proc/make_click_icon(ui_icon)
	var/icon/ico = new(ui_icon, "black")
	ico.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, -1,-1,-1,-1)
	var/width = ico.Width()
	var/height = ico.Height()
	ico.DrawBox(rgb(255,255,255,1), box_left ? width * box_left : 1, box_bottom ? height * box_bottom : 1, width * box_right, height * box_top)
	icon = ico

/obj/abstract/screen/act_intent_corner/help
	name = "help"
	box_left = 0
	box_bottom = 0.5
	box_right = 0.5
	box_top = 1

/obj/abstract/screen/act_intent_corner/help/Click(location, control, params)
	if(..())
		return 1
	usr.a_intent = I_HELP
	usr.hud_used.action_intent.icon_state = "intent_help"
	return 1

/obj/abstract/screen/act_intent_corner/disarm
	name = "disarm"
	box_left = 0.5
	box_bottom = 0.5
	box_right = 1
	box_top = 1

/obj/abstract/screen/act_intent_corner/disarm/Click(location, control, params)
	if(..())
		return 1
	usr.a_intent = I_DISARM
	usr.hud_used.action_intent.icon_state = "intent_disarm"
	return 1

/obj/abstract/screen/act_intent_corner/grab
	name = "grab"
	box_left = 0.5
	box_bottom = 0
	box_right = 1
	box_top = 0.5

/obj/abstract/screen/act_intent_corner/grab/Click(location, control, params)
	if(..())
		return 1
	usr.a_intent = I_GRAB
	usr.hud_used.action_intent.icon_state = "intent_grab"
	return 1

/obj/abstract/screen/act_intent_corner/harm
	name = "harm"
	box_left = 0
	box_bottom = 0
	box_right = 0.5
	box_top = 0.5

/obj/abstract/screen/act_intent_corner/harm/Click(location, control, params)
	if(..())
		return 1
	usr.a_intent = I_HURT
	usr.hud_used.action_intent.icon_state = "intent_hurt"
	return 1

///////////////////////////////////////// Cyborg and MoMMI buttons /////////////////////////////////////////

/obj/abstract/screen/robot_module
	name = "module"
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "nomod"

/obj/abstract/screen/robot_module/Click(location, control, params)
	if(..())
		return 1
	if(isrobot(usr))
		var/mob/living/silicon/robot/R = usr
		if(R.module)
			R.hud_used.toggle_show_robot_modules()
			return 1
		R:pick_module()
	return 1

/obj/abstract/screen/robot_radio
	name = "radio"
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "radio"
	dir = SOUTHWEST

/obj/abstract/screen/robot_radio/Click(location, control, params)
	if(..())
		return 1
	if(issilicon(usr))
		usr:radio_menu()
	return 1

/obj/abstract/screen/robot_panel
	name = "panel"
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "panel"

/obj/abstract/screen/robot_panel/Click(location, control, params)
	if(..())
		return 1
	if(issilicon(usr))
		usr:installed_modules()
	return 1

/obj/abstract/screen/robot_store
	name = "store"
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "store"

/obj/abstract/screen/robot_store/Click(location, control, params)
	if(..())
		return 1
	if(isrobot(usr))
		var/mob/living/silicon/robot/R = usr
		R.uneq_active()
	return 1

/obj/abstract/screen/robot_sight
	name = INV_SLOT_SIGHT
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "sight"
	dir = SOUTHWEST

/obj/abstract/screen/robot_sight/Click(location, control, params)
	if(..())
		return 1
	if(isrobot(usr))
		var/mob/living/silicon/robot/person = usr
		person.sensor_mode()
		person.update_sight_hud()
	return 1

/obj/abstract/screen/mommi_tool
	name = INV_SLOT_TOOL
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "inv1"
	dir = SOUTHWEST

/obj/abstract/screen/mommi_tool/Click(location, control, params)
	if(..())
		return 1
	if(istype(usr, /mob/living/silicon/robot/mommi))
		usr:toggle_module(INV_SLOT_TOOL)
	return 1

// The three module slots of a cyborg. Each one toggles the module in its slot.
/obj/abstract/screen/robot_inv_slot
	icon = 'icons/mob/screen1_robot.dmi'
	dir = SOUTHWEST
	var/module_slot = 0

/obj/abstract/screen/robot_inv_slot/Click(location, control, params)
	if(..())
		return 1
	if(istype(usr, /mob/living/silicon/robot))
		usr:toggle_module(module_slot)
	return 1

/obj/abstract/screen/robot_inv_slot/slot1
	name = "module1"
	icon_state = "inv1"
	module_slot = 1

/obj/abstract/screen/robot_inv_slot/slot2
	name = "module2"
	icon_state = "inv2"
	module_slot = 2

/obj/abstract/screen/robot_inv_slot/slot3
	name = "module3"
	icon_state = "inv3"
	module_slot = 3

/obj/abstract/screen/robot_take_image
	name = "Take Image"
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "camera"

/obj/abstract/screen/robot_take_image/Click(location, control, params)
	if(..())
		return 1
	if(isrobot(usr))
		var/mob/living/silicon/robot/R = usr
		R.aicamera.toggle_camera_mode(R)
	return 1

/obj/abstract/screen/robot_view_images
	name = "View Images"
	icon = 'icons/mob/screen1_robot.dmi'
	icon_state = "album"

/obj/abstract/screen/robot_view_images/Click(location, control, params)
	if(..())
		return 1
	if(isrobot(usr))
		var/mob/living/silicon/robot/R = usr
		R.aicamera.viewpictures(R)
	return 1

///////////////////////////////////////// AI buttons /////////////////////////////////////////

// The default AI core button. Maps can replace it through /datum/map/proc/give_AI_jumps().
/obj/abstract/screen/ai_core
	name = "AI Core"
	icon = 'icons/mob/screen_ai.dmi'
	icon_state = "ai_core"

/obj/abstract/screen/ai_core/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.view_core()
	return 1

/obj/abstract/screen/nocontext/ai
	icon = 'icons/mob/screen_ai.dmi'

/obj/abstract/screen/nocontext/ai/camera_list
	name = "Show Camera List"
	icon_state = "camera"

/obj/abstract/screen/nocontext/ai/camera_list/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		var/camera = input(AI, "Choose which camera you want to view", "Cameras") as null|anything in AI.get_camera_list()
		AI.ai_camera_list(camera)
	return 1

/obj/abstract/screen/nocontext/ai/track_with_camera
	name = "Track With Camera"
	icon_state = "track"

/obj/abstract/screen/nocontext/ai/track_with_camera/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		var/target_name = input(AI, "Choose what you want to track", "Tracking") as null|anything in AI.trackable_atoms()
		AI.ai_camera_track(target_name)
	return 1

/obj/abstract/screen/nocontext/ai/camera_light
	name = "Toggle Camera Light"
	icon_state = "camera_light"

/obj/abstract/screen/nocontext/ai/camera_light/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.toggle_camera_light()
	return 1

/obj/abstract/screen/nocontext/ai/crew_manifest
	name = "Show Crew Manifest"
	icon_state = "manifest"

/obj/abstract/screen/nocontext/ai/crew_manifest/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.ai_roster()
	return 1

/obj/abstract/screen/nocontext/ai/alerts
	name = "Show Alerts"
	icon_state = "alerts"

/obj/abstract/screen/nocontext/ai/alerts/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.ai_alerts()
	return 1

/obj/abstract/screen/nocontext/ai/announcement
	name = "Announcement"
	icon_state = "announcement"

/obj/abstract/screen/nocontext/ai/announcement/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.make_announcement()
	return 1

/obj/abstract/screen/nocontext/ai/shuttle
	name = "(Re)Call Emergency Shuttle"
	icon_state = "call_shuttle"

/obj/abstract/screen/nocontext/ai/shuttle/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.ai_call_or_recall_shuttle()
	return 1

/obj/abstract/screen/nocontext/ai/state_laws
	name = "State Laws"
	icon_state = "state_laws"

/obj/abstract/screen/nocontext/ai/state_laws/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.state_laws()
	return 1

/obj/abstract/screen/nocontext/ai/pda_send
	name = "PDA - Send Message"
	icon_state = "pda_send"

/obj/abstract/screen/nocontext/ai/pda_send/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.cmd_send_pdamesg()
	return 1

/obj/abstract/screen/nocontext/ai/pda_log
	name = "PDA - Show Message Log"
	icon_state = "pda_receive"

/obj/abstract/screen/nocontext/ai/pda_log/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.cmd_show_message_log()
	return 1

/obj/abstract/screen/nocontext/ai/take_image
	name = "Take Image"
	icon_state = "take_picture"

/obj/abstract/screen/nocontext/ai/take_image/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.aicamera.toggle_camera_mode(AI)
	return 1

/obj/abstract/screen/nocontext/ai/view_images
	name = "View Images"
	icon_state = "view_images"

/obj/abstract/screen/nocontext/ai/view_images/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.aicamera.viewpictures(AI)
	return 1

/obj/abstract/screen/nocontext/ai/configure_radio
	name = "Configure Radio"
	icon_state = "change_radio"

/obj/abstract/screen/nocontext/ai/configure_radio/Click(location, control, params)
	if(..())
		return 1
	if(isAI(usr))
		var/mob/living/silicon/ai/AI = usr
		AI.radio_interact()
	return 1

///////////////////////////////////////// Gun mode buttons /////////////////////////////////////////

// The gun buttons change their name and icon_state while they are on screen (see /client/proc/AllowTargetMove
// and friends), so what they do depends on their type, never on their name.

// Returns TRUE when the player may change a gun mode right now.
/obj/abstract/screen/gun/proc/can_change_mode()
	if(gun_click_time > world.time - 30)	//give them 3 seconds between mode changes.
		return FALSE
	if(!istype(usr.get_active_hand(),/obj/item/weapon/gun))
		to_chat(usr, "You need your gun in your active hand to do that!")
		return FALSE
	return TRUE

/obj/abstract/screen/gun/move/Click(location, control, params)
	if(..())
		return 1
	if(!can_change_mode())
		return
	usr.client.AllowTargetMove()
	gun_click_time = world.time
	return 1

/obj/abstract/screen/gun/run/Click(location, control, params)
	if(..())
		return 1
	if(!can_change_mode())
		return
	usr.client.AllowTargetRun()
	gun_click_time = world.time
	return 1

/obj/abstract/screen/gun/item/Click(location, control, params)
	if(..())
		return 1
	if(!can_change_mode())
		return
	usr.client.AllowTargetClick()
	gun_click_time = world.time
	return 1

/obj/abstract/screen/gun/mode/Click(location, control, params)
	if(..())
		return 1
	usr.client.ToggleGunMode()
	return 1

///////////////////////////////////////// Inventory buttons /////////////////////////////////////////

// Shared checks for every inventory button. Returns TRUE when the click has to be swallowed.
// At this point in client Click() code we have passed the 1/10 sec check and little else.
// We don't even know if it's a middle click.
/obj/abstract/screen/inventory/proc/click_blocked()
	if(usr.attack_delayer.blocked())
		return TRUE
	if(usr.incapacitated())
		return TRUE
	if (istype(usr.loc,/obj/mecha)) // stops inventory actions in a mech
		return TRUE
	return FALSE

// A plain equipment slot (uniform, belt, pockets...): click it to put the active item in it or to take the item out.
/obj/abstract/screen/inventory/Click()
	if(click_blocked())
		return 1

	if(hand_index)
		usr.activate_hand(hand_index)

	if(usr.attack_ui(slot_id))
		usr.update_inv_hands()
		usr.delayNextAttack(6)
	return 1

// Makes our hand the active one (if we are tied to a hand) and then swaps hands.
/obj/abstract/screen/inventory/proc/activate_and_swap_hand()
	if(click_blocked())
		return 1

	if(hand_index)
		usr.activate_hand(hand_index)

	usr:swap_hand()
	return 1

// The two small buttons that swap the active hand.
/obj/abstract/screen/inventory/swap_hand
	name = "hand"

/obj/abstract/screen/inventory/swap_hand/Click()
	return activate_and_swap_hand()

// The box that shows what a hand is holding. Clicking it makes that hand the active one.
/obj/abstract/screen/inventory/held_item
	icon_state = "hand_inactive"

// Hands past the first two have the plain name "hand" (see /mob/proc/get_index_limb_name). The old name based
// click handling treated that name as the swap button, so clicking one of these activates the hand and then swaps.
/obj/abstract/screen/inventory/held_item/extra
	name = "hand"

/obj/abstract/screen/inventory/held_item/extra/Click()
	return activate_and_swap_hand()
