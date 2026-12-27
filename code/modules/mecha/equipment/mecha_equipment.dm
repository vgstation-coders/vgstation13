//TODO: Add critfail checks and reliability
//DO NOT ADD MECHA PARTS TO THE GAME WITH THE DEFAULT "SPRITE ME" SPRITE!
//I'm annoyed I even have to tell you this! SPRITE FIRST, then commit.

/obj/item/mecha_parts/mecha_equipment
	name = "mecha equipment"
	icon = 'icons/mecha/mecha_equipment.dmi'
	icon_state = "mecha_equip"
	force = 5
	origin_tech = Tc_MATERIALS + "=2"
	var/equip_cooldown = 0
	var/equip_ready = 1
	var/cooldown_active = FALSE
	var/active = TRUE //whether a module with an on/off switch is currently switched on
	var/energy_drain = 0
	var/obj/mecha/chassis = null
	var/range = MELEE //bitflags
	var/equipment_slot = MECHA_SLOT_UTILITY
	reliability = 1000
	var/salvageable = 1
	var/is_activateable = TRUE
	var/toggleable = FALSE //whether the cockpit should offer an on/off button
	var/spell/mech/linked_spell //Default action is to make the make it the active equipment
	var/list/extra_spells
	var/list/required_hardpoints = list() //MECH_HARDPOINT_* of which the chassis needs at least one, empty means any
	var/multi_equipment = TRUE //FALSE allows one per exosuit

/obj/item/mecha_parts/mecha_equipment/proc/get_cooldown_remaining()
	if(!chassis)
		return 0
	return chassis.get_equipment_cooldown(src.type)

/obj/item/mecha_parts/mecha_equipment/proc/start_cooldown(delay_mult = 1)
	if(!chassis)
		return
	var/delay = equip_cooldown * delay_mult
	cooldown_active = TRUE
	chassis.start_equipment_cooldown(src.type, delay)
	set_ready_state(0)
	if(delay > 0)
		for(var/obj/item/mecha_parts/mecha_equipment/E in chassis.get_equipment_of_exact_type(type))
			E.linked_spell?.start_equipment_cooldown()

/obj/item/mecha_parts/mecha_equipment/proc/refresh_ready_state()
	if(chassis)
		is_ready()
		linked_spell?.refresh_equipment_cooldown()

/obj/item/mecha_parts/mecha_equipment/proc/is_ready()
	if(get_cooldown_remaining() > 0)
		return FALSE
	if(cooldown_active)
		set_ready_state(1)
	return equip_ready

/obj/item/mecha_parts/mecha_equipment/proc/set_active(state)
	active = state
	if(chassis)
		send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",get_equip_info())

/obj/item/mecha_parts/mecha_equipment/New()
	..()
	desc += " (Can be attached to: [required_hardpoints.len ? "[english_list(required_hardpoints, and_text = " or ")] exosuits" : "any exosuit"])"
	if(istype(loc,/obj/mecha))
		attach(loc)
	return

/obj/item/mecha_parts/mecha_equipment/proc/update_chassis_page()
	if(chassis)
		if(chassis.occupant)
			send_byjax(chassis.occupant,"exosuit.browser","eq_list",chassis.get_equipment_list())
			send_byjax(chassis.occupant,"exosuit.browser","equipment_menu",chassis.get_equipment_menu(),"dropdowns")
		return 1
	return

/obj/item/mecha_parts/mecha_equipment/proc/update_equip_info()
	if(chassis)
		send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",get_equip_info())
		return 1
	return

/obj/item/mecha_parts/mecha_equipment/proc/purge_linked_spell()
	if(chassis && chassis.occupant)
		if(linked_spell)
			chassis.occupant.remove_spell(linked_spell)
		for(var/spell/S in extra_spells)
			chassis.occupant.remove_spell(S)
	if(linked_spell)
		QDEL_NULL(linked_spell)
	QDEL_LIST_NULL(extra_spells)

/obj/item/mecha_parts/mecha_equipment/Destroy()//missiles detonating, teleporter creating singularity?
	if(chassis)
		chassis.equipment -= src
		listclearnulls(chassis.equipment)
		if(chassis.selected == src)
			chassis.selected = null
		src.update_chassis_page()
		chassis.occupant_message("<span class='red'>\The [src] is destroyed!</span>")
		chassis.log_append_to_last("[src] is destroyed.",1)
		purge_linked_spell()
		chassis.refresh_spells()
		if(istype(src, /obj/item/mecha_parts/mecha_equipment/weapon))
			chassis.occupant << sound('sound/mecha/weapdestr.ogg',volume=50)
		else
			chassis.occupant << sound('sound/mecha/critdestr.ogg',volume=50)
		chassis = null
	..()

/obj/item/mecha_parts/mecha_equipment/proc/critfail()
	if(chassis)
		log_message("Critical failure",1)
	return

/obj/item/mecha_parts/mecha_equipment/proc/get_equip_info()
	if(!chassis)
		return
	return "<span style=\"color:[is_ready()?"#0f0":"#f00"];\">*</span>&nbsp;[chassis.selected==src?"<b>":"<a href='?src=\ref[chassis];select_equip=\ref[src]'>"][src.name][chassis.selected==src?"</b>":"</a>"]"

// Extra controls for the TGUI cockpit's Module tab. The topic payload stays
// server-side; the client only picks one of the action ids returned here.
/obj/item/mecha_parts/mecha_equipment/proc/get_tgui_controls()
	return list()

/obj/item/mecha_parts/mecha_equipment/proc/tgui_readout(label, value, warn = FALSE)
	return list("label" = label, "value" = value, "warn" = warn ? TRUE : FALSE)

/obj/item/mecha_parts/mecha_equipment/proc/tgui_button(action, label, icon, list/topic, active = FALSE, disabled = FALSE, tip = null)
	return list(
		"action" = action,
		"label" = label,
		"icon" = icon,
		"topic" = topic,
		"active" = active ? TRUE : FALSE,
		"disabled" = disabled ? TRUE : FALSE,
		"tip" = tip,
	)

/obj/item/mecha_parts/mecha_equipment/proc/get_tgui_control_data()
	var/list/controls = get_tgui_controls()
	if(!controls)
		return null
	var/list/readouts = list()
	for(var/list/R in controls["readouts"] || list())
		readouts += list(list(
			"label" = R["label"],
			"value" = R["value"],
			"warn" = R["warn"] ? TRUE : FALSE,
		))
	var/list/buttons = list()
	for(var/list/B in controls["buttons"] || list())
		buttons += list(list(
			"action" = B["action"],
			"label" = B["label"],
			"icon" = B["icon"],
			"active" = B["active"] ? TRUE : FALSE,
			"disabled" = B["disabled"] ? TRUE : FALSE,
			"tip" = B["tip"],
		))
	if(!readouts.len && !buttons.len)
		return null
	return list("readouts" = readouts, "buttons" = buttons)

/obj/item/mecha_parts/mecha_equipment/proc/is_ranged()//add a distance restricted equipment. Why not?
	return (range&RANGED)

/obj/item/mecha_parts/mecha_equipment/proc/is_melee()
	return (range&MELEE)

/obj/item/mecha_parts/mecha_equipment/proc/action_checks(atom/target)
	if(!target)
		return 0
	if(!chassis)
		return 0
	if(!is_ready())
		return 0
	if(crit_fail)
		return 0
	if(energy_drain && !chassis.has_charge(energy_drain))
		return 0
	return 1

/obj/item/mecha_parts/mecha_equipment/proc/action(atom/target)
	return

/obj/item/mecha_parts/mecha_equipment/proc/can_attach(obj/mecha/M, mob/user)
	if(!istype(M))
		return FALSE
	if(required_hardpoints.len && !length(required_hardpoints & M.hardpoints))
		if(user)
			user.show_message("<span class='warning'>\The [M] has nowhere to mount \the [src].</span>")
		return FALSE
	if(!multi_equipment && M.get_equipment(type))
		if(user)
			user.show_message("<span class='warning'>\The [M] already has \a [src] fitted.</span>")
		return FALSE
	return TRUE

/obj/item/mecha_parts/mecha_equipment/proc/attach(obj/mecha/M as obj)
	M.equipment += src
	chassis = M
	if(src.loc != M)
		src.forceMove(M)
	M.log_message("[src] initialized.")
	if(!M.selected)
		M.selected = src
	src.update_chassis_page()
	if(is_activateable)
		linked_spell = new /spell/mech(M, src)
	M.refresh_spells()
	return

/obj/item/mecha_parts/mecha_equipment/proc/detach(atom/moveto=null)
	if(!moveto)
		moveto = get_turf(chassis)
	src.forceMove(moveto)
	chassis.equipment -= src
	if(chassis.selected == src)
		chassis.selected = null
	update_chassis_page()
	chassis.log_message("[src] removed from equipment.")
	purge_linked_spell()
	chassis.refresh_spells()
	chassis = null
	set_ready_state(1)
	if(toggleable)
		set_active(FALSE)
	return

/obj/item/mecha_parts/mecha_equipment/Topic(href,href_list)
	if(usr.incapacitated() || usr != chassis.occupant)
		return TRUE
//	testing("[src] topic")
	if(href_list["detach"])
		detach()
	return

/obj/item/mecha_parts/mecha_equipment/proc/set_ready_state(state)
	equip_ready = state
	if(state)
		cooldown_active = FALSE
	linked_spell?.refresh_equipment_cooldown(state)
	if(chassis)
		send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
	return

/obj/item/mecha_parts/mecha_equipment/proc/occupant_message(var/message, var/prevent_spam = FALSE)
	if(chassis)
		chassis.occupant_message("[bicon(src)] [message]", prevent_spam)

/obj/item/mecha_parts/mecha_equipment/proc/log_message(message)
	if(chassis)
		chassis.log_message("<i>[src]:</i> [message]")
	return

/obj/item/mecha_parts/mecha_equipment/proc/on_mech_step()
	return

/obj/item/mecha_parts/mecha_equipment/proc/on_mech_turn()
	return

// Hooks the chassis calls on its equipment. Returning TRUE means this module
// handled the interaction and the chassis should stop looking.
/obj/item/mecha_parts/mecha_equipment/proc/on_mech_attackby(obj/item/W, mob/user)
	return FALSE

/// Before on_mech_attackby while the bolts are open, whatever the fitting order.
/obj/item/mecha_parts/mecha_equipment/proc/on_mech_maintenance_attackby(obj/item/W, mob/user)
	return FALSE

/obj/item/mecha_parts/mecha_equipment/proc/on_mech_hitby(atom/movable/A)
	return FALSE

/obj/item/mecha_parts/mecha_equipment/proc/on_mech_bullet_act(obj/item/projectile/Proj)
	return FALSE

/obj/item/mecha_parts/mecha_equipment/proc/on_mech_domove(direction)
	return FALSE

/// Before any on_mech_domove, whatever the fitting order.
/obj/item/mecha_parts/mecha_equipment/proc/intercept_domove(direction)
	return FALSE

/obj/item/mecha_parts/mecha_equipment/proc/on_pilot_vacate(mob/living/pilot)
	return

/obj/item/mecha_parts/mecha_equipment/proc/on_boost_impact(atom/target, thrust, assault)
	return

// Return a charge to override the chassis cell reading, or null to use the cell.
/obj/item/mecha_parts/mecha_equipment/proc/get_mecha_charge()
	return null

/obj/item/mecha_parts/mecha_equipment/proc/get_pryable_parts()
	return null

/obj/item/mecha_parts/mecha_equipment/proc/on_part_pried(obj/part)
	return

/obj/item/mecha_parts/mecha_equipment/proc/activate()
	chassis.equip_module(src)

/obj/item/mecha_parts/mecha_equipment/proc/alt_action()
	return

/obj/item/mecha_parts/mecha_equipment/emp_act(severity)
	return
