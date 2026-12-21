#define MECHA_INT_FIRE 1
#define MECHA_INT_TEMP_CONTROL 2
#define MECHA_INT_SHORT_CIRCUIT 4
#define MECHA_INT_TANK_BREACH 8
#define MECHA_INT_CONTROL_LOST 16

#define MELEE 1
#define RANGED 2

#define MECHA_FORCE_DEFAULT 10
#define MECHA_FORCE_WORKING 15
#define MECHA_FORCE_COMBAT 30

#define MECHA_MELEE_DELAY 10

/obj/mecha
	name = "Mecha"
	desc = "Exosuit"
	icon = 'icons/mecha/mecha.dmi'
	density = 1 //Dense. To raise the heat.
	opacity = 1 ///opaque. Menacing.
	anchored = 1 //no pulling around.
	layer = MOB_LAYER //icon draw layer
	plane = MOB_PLANE
	infra_luminosity = 15 //byond implementation is bugged. This is supposedly infrared brightness. Lower for combat mechs.
	var/list/hud_list = list()
	var/initial_icon
	var/can_move = 1
	var/move_cooldown = 0 //world.time at which the chassis can take its next step
	var/mob/living/carbon/occupant = null
	var/step_in = 10 //make a step in step_in/10 sec.
	var/dir_in = SOUTH//What direction will the mech face when entered/powered on? Defaults to South.
	var/step_energy_drain = 10 //How much energy we consume in a single step
	health = 300 //health is health
	var/deflect_chance = 10 //chance to deflect the incoming projectiles, hits, or lesser the effect of ex_act.
	//the values in this list show how much damage will pass through, not how much will be absorbed.
	var/list/damage_absorption = list("brute"=0.8,"fire"=1.2,"bullet"=0.9,"laser"=1,"energy"=1,"bomb"=1)
	var/obj/item/weapon/cell/cell = null
	var/cell_type = /obj/item/weapon/cell/high/mecha
	var/state = STATE_BOLTSHIDDEN
	var/list/log = new //Holds the log of what the mecha has done (Attacked, fired at, been attacked by, gone into maintenance mode, etc.)
	var/last_message = 0 // Used in occupant_message()
	var/add_req_access = TRUE //Whether somebody can add access to this mecha, from their own ID
	var/maint_access = TRUE //Whether an external user can activate the mecha's maintenance mode through using an ID on them
	var/dna	//Holds the DNA string of the user, should they choose to DNA lock the mech
	var/lights = FALSE //Whether lights are active or inactive
	var/light_range_on = 8 //the distance in tiles the light radiates.
	var/light_brightness_on = 2 //the brightness of the light. does not affect distance, but intensity.
	var/light_range_off = 2 //the amount of light passively produced by the mech when lights are off (cockpit glow)
	var/light_brightness_off = 1 //the brightness of the passively produced light
	var/rad_protection = 50 	//How much the mech shields its pilot from radiation.
	var/lock_dir = FALSE //Whether we've locked ourselves to a direction
	//inner atmos
	var/use_internal_tank = FALSE //Whether we are drawing from the internal tank, or from standing tile atmosphere
	var/internal_tank_valve = ONE_ATMOSPHERE //How much atmosphere to draw from the internal tank
	var/obj/machinery/portable_atmospherics/canister/internal_tank
	var/datum/gas_mixture/cabin_air
	var/obj/machinery/atmospherics/unary/portables_connector/connected_port = null

	var/cursor_enabled = 0 //whether to display the mecha cursor

	var/obj/item/device/radio/radio = null
	var/obj/item/device/radio/electropack/electropack = null
	var/obj/item/mecha_parts/mecha_tracking/tracking = null
	var/starts_with_tracking_beacon = TRUE

	var/max_temperature = 25000 //Maximum temperature of a fire this mecha can withstand before it begins taking damage
	var/internal_damage_threshold = 50 //health percentage below which internal damage is possible
	var/internal_damage = 0 //bitflags for what forms of damage we have (MECHA_INT_TEMP_CONTROL, MECHA_INT_SHORT_CIRCUIT, etc)

	var/list/operation_req_access = list()//required access level for mecha operation
	var/list/internals_req_access = list(access_engine_minor,access_robotics)//required access level to open cell compartment

	var/datum/global_iterator/pr_int_temp_processor //normalizes internal air mixture temperature
	var/datum/global_iterator/pr_inertial_movement //controls inertial movement in spesss
	var/datum/global_iterator/pr_give_air //moves air from tank to cabin
	var/datum/global_iterator/pr_internal_damage //processes internal damage

	var/dash_dir = null
	var/wreckage
	//Enclosement variables
	var/enclosed = TRUE
	var/atom/movable/visholder //Used to modify a visible person inside open topped variables, control offset with handle_vis_offset() proc after changing dir
	var/atom/movable/seat //due to vis_contents tomfoolery, we can't underlay a seat image using underlays. Gotta make ANOTHER vis_contents atom...
	var/occupant_vis_cache //Caches an occupant's vis_flags, as they must be changed to be seen inside the mech!

	var/silicon_pilot
	var/silicon_icon_state = null
	var/mech_maints_ready = FALSE
	var/enter_delay = 40

	var/list/equipment = new
	var/list/equipment_cooldowns = list() //assoc list of equipment type -> world.time its cooldown ends
	var/list/equipment_cooldown_lengths = list() //assoc list of equipment type -> length in deciseconds of the cooldown that is running
	var/list/equipment_cooldown_timers = list() //assoc list of equipment type -> id of the timer that ends its cooldown
	var/obj/item/mecha_parts/mecha_equipment/selected
	var/max_equip = 3 //The maximum amount of equipment this mecha an hold at one time.

	var/obj/item/weapon/mecha_fist/fist = null

	var/turf/crashing = null
	var/list/mech_parts = list()

	var/lock_controls = 0
	var/list/intrinsic_spells = null

	var/list/never_deflect = list(
		/obj/item/projectile/ion,
		/obj/item/projectile/bullet/APS,
	)

	var/list/mech_sprites = list() //sprites alternatives for a given mech. Only have to enter the name of the paint scheme
	var/paintable = 0
	var/drifts = TRUE

	var/mecha_punch_sound = 'sound/weapons/smash.ogg'
	//---------------------------------------------STUFF THAT WAS MOVED FROM COMBAT.DM BECAUSE LETS ALLOW EVERY MECHA TO PUNCH WHY NOT
	force = MECHA_FORCE_DEFAULT
	var/list/destroyable_obj = list(
		/obj/mecha,
		/obj/structure/window,
		/obj/structure/grille,
		/obj/structure/cult,
		/turf/simulated/wall,
		)//This is fucking disgraceful I hate mecha code so much
	//----------------------------------------------

/obj/mecha/get_cell()
	return cell

/obj/mecha/New()
	hud_list[DIAG_HEALTH_HUD] = new/image/hud('icons/mob/hud.dmi', src, "huddiagmax")
	hud_list[DIAG_CELL_HUD] = new/image/hud('icons/mob/hud.dmi', src, "hudbattmax")
	..()
	add_radio()
	add_cabin()
	if(!add_airtank() || !enclosed) //we check this here in case mecha does not have an internal tank available by default - WIP
		removeVerb(/obj/mecha/verb/connect_to_port)
		removeVerb(/obj/mecha/verb/toggle_internal_tank)
	add_cell()
	add_fist()
	if(starts_with_tracking_beacon)
		add_tracking_beacon()
	add_iterators()
	removeVerb(/obj/mecha/verb/disconnect_from_port)
	log_message("[src.name] created.")
	loc.Entered(src)
	mechas_list += src //global mech list
	icon_state = initial_icon
	icon_state += "-open"

/obj/mecha/Destroy()
	go_out(loc, TRUE)

	var/turf/T = get_turf(src)
	tag = "\ref[src]" //better safe then sorry
	if(istype(src, /obj/mecha/working/))
		var/obj/mecha/working/W = src
		if(W.cargo)
			for(var/obj/O in W.cargo) //Dump contents of stored cargo
				O.forceMove(T)
				W.cargo -= O
				T.Entered(O, src)

	if(wreckage)
		var/obj/effect/decal/mecha_wreckage/WR = new wreckage(T)
		WR.icon_state = initial_icon + "-broken"
		for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
			WR.add_salvagable_equipment(E)
		if(cell)
			WR.crowbar_salvage += cell
			cell.forceMove(WR)
			cell.charge = rand(0, cell.charge)
			cell = null
		if(internal_tank)
			WR.crowbar_salvage += internal_tank
			internal_tank.forceMove(WR)
			internal_tank = null
	else
		for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
			E.forceMove(T)
			qdel(E)
	equipment.Cut() //Equipment is handled above, either by being deleted, or by being moved to the wreckage.
	mech_parts.Cut() //We don't need this list anymore, too.
	mechas_list -= src //global mech list
	if(cell)
		QDEL_NULL(cell)
	if(internal_tank)
		QDEL_NULL(internal_tank)
	if(cabin_air)
		QDEL_NULL(cabin_air)
	connected_port = null
	if(radio)
		QDEL_NULL(radio)
	if(fist)
		QDEL_NULL(fist)
	if(electropack)
		QDEL_NULL(electropack)
	if(tracking)
		QDEL_NULL(tracking)
	if(pr_int_temp_processor)
		QDEL_NULL(pr_int_temp_processor)
	if(pr_inertial_movement)
		QDEL_NULL(pr_inertial_movement)
	if(pr_give_air)
		QDEL_NULL(pr_give_air)
	if(pr_internal_damage)
		QDEL_NULL(pr_internal_damage)
	if(visholder)
		vis_contents.Cut()
		QDEL_NULL(visholder)
	if(seat)
		QDEL_NULL(seat)
	QDEL_LIST_NULL(intrinsic_spells) // They keep linked_mech
	selected = null
	..()

/obj/mecha/special_thrown_behaviour()
	dash_dir = dir
	throwing = 2//dashing through windows and grilles

/obj/mecha/can_apply_inertia()
	if(!drifts && has_charge(step_energy_drain))
		return 0 //doesn't drift in space if it has power and drifting is disabled
	return 1 //No anchored check - so that mechas can fly off into space

/obj/mecha/is_airtight()
	return !use_internal_tank
////////////////////////
////// Helpers /////////
////////////////////////

/obj/mecha/proc/removeVerb(verb_path)
	verbs -= verb_path

/obj/mecha/proc/addVerb(verb_path)
	verbs += verb_path

/obj/mecha/proc/add_airtank()
	if(!enclosed)
		return
	internal_tank = new /obj/machinery/portable_atmospherics/canister/air(src)
	mech_parts.Add(internal_tank)
	return internal_tank

/obj/mecha/proc/add_cell()
	cell = new cell_type(src)
	mech_parts.Add(cell)

/obj/mecha/proc/add_cabin()
	cabin_air = new
	cabin_air.temperature = T20C
	cabin_air.volume = 200
	cabin_air.adjust_multi(
		GAS_OXYGEN, O2STANDARD*cabin_air.volume/(R_IDEAL_GAS_EQUATION*cabin_air.temperature),
		GAS_NITROGEN, N2STANDARD*cabin_air.volume/(R_IDEAL_GAS_EQUATION*cabin_air.temperature))
	mech_parts.Add(cabin_air)
	return cabin_air

/obj/mecha/proc/add_fist()
	fist = new
	fist.name = "[src.name]'s fist"
	fist.force = src.force

/obj/mecha/proc/add_radio()
	radio = new(src)
	radio.name = "[src] radio"
	radio.icon = icon
	radio.icon_state = icon_state
	radio.subspace_transmission = 1
	mech_parts.Add(radio)

/obj/mecha/proc/add_tracking_beacon()
	tracking = new(src)
	mech_parts.Add(tracking)
	return tracking

/obj/mecha/proc/add_iterators()
	pr_int_temp_processor = new /datum/global_iterator/mecha_preserve_temp(list(src))
	pr_inertial_movement = new /datum/global_iterator/mecha_intertial_movement(null,0)
	pr_give_air = new /datum/global_iterator/mecha_tank_give_air(list(src))
	pr_internal_damage = new /datum/global_iterator/mecha_internal_damage(list(src),0)

/obj/mecha/proc/check_for_support()
	if(locate(/obj/structure/grille, orange(1, src)) || locate(/obj/structure/lattice, orange(1, src)) || locate(/turf/simulated, orange(1, src)) || locate(/turf/unsimulated, orange(1, src)))
		return 1
	else
		return 0

/obj/mecha/proc/get_equipment_cooldown(equip_type)
	var/ready_at = equipment_cooldowns["[equip_type]"]
	if(isnull(ready_at))
		return 0
	return max(0, ready_at - world.time)

/// Length in deciseconds of the cooldown that is running for this equipment type (0 if none).
/obj/mecha/proc/get_equipment_cooldown_length(equip_type)
	return equipment_cooldown_lengths["[equip_type]"] || 0

/// Starts (or restarts) the cooldown of an equipment type. The chassis owns one timer per type
/// that ends it, so a restart replaces the timer instead of adding another.
/obj/mecha/proc/start_equipment_cooldown(equip_type, duration)
	var/key = "[equip_type]"
	equipment_cooldowns[key] = world.time + duration
	if(equipment_cooldown_timers[key])
		deltimer(equipment_cooldown_timers[key])
		equipment_cooldown_timers -= key
	if(duration <= 0)
		equipment_cooldown_lengths -= key
		return
	equipment_cooldown_lengths[key] = duration
	equipment_cooldown_timers[key] = addtimer(new /callback(src, nameof(src::finish_equipment_cooldown()), equip_type), duration + MECHA_COOLDOWN_REFRESH_GRACE, TIMER_STOPPABLE)

/// Runs when the timer of an equipment type's cooldown is up. If the cooldown was moved later in
/// the meantime, it waits for the new end. Otherwise it forgets the cooldown length and refreshes
/// every attached module of the type, whether or not the module that fired is still attached.
/obj/mecha/proc/finish_equipment_cooldown(equip_type)
	if(QDELETED(src))
		return
	var/key = "[equip_type]"
	equipment_cooldown_timers -= key
	var/remaining = get_equipment_cooldown(equip_type)
	if(remaining > 0)
		equipment_cooldown_timers[key] = addtimer(new /callback(src, nameof(src::finish_equipment_cooldown()), equip_type), remaining + MECHA_COOLDOWN_REFRESH_GRACE, TIMER_STOPPABLE)
		return
	equipment_cooldown_lengths -= key
	for(var/obj/item/mecha_parts/mecha_equipment/E in get_equipment_of_exact_type(equip_type))
		E.refresh_ready_state()

/// The modules attached to this chassis whose type is exactly equip_type, not subtypes. get_equipment()
/// returns only the first module and matches subtypes, but the chassis keeps one cooldown per exact type.
/obj/mecha/proc/get_equipment_of_exact_type(equip_type)
	. = list()
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		if(E.type == equip_type)
			. += E

/// Whether this mob is the one flying the chassis.
/obj/mecha/proc/is_pilot(mob/M)
	return M && M == occupant

/obj/mecha/proc/get_equipment_by_category()
	var/list/categories = list(
		MECHA_SLOT_WEAPON = list(),
		MECHA_SLOT_UTILITY = list(),
		MECHA_SLOT_MEDICAL = list(),
		MECHA_SLOT_SPECIAL = list(),
	)
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		categories[E.equipment_slot] += E
	return categories

/obj/mecha/examine(mob/user)
	..()
	var/integrity = health/initial(health)*100
	switch(integrity)
		if(85 to 100)
			to_chat(user, "<span class='info'>It's fully intact.</span>")
		if(65 to 85)
			to_chat(user, "<span class='notice'>It's slightly damaged.</span>")
		if(45 to 65)
			to_chat(user, "<span class='warning'>It's badly damaged.</span>")
		if(25 to 45)
			to_chat(user, "<span class='warning'>It's heavily damaged.</span>")
		else
			to_chat(user, "<span class='danger'>It's falling apart.</span>")
	if(equipment && equipment.len)
		to_chat(user, "It's equipped with:")
		for(var/obj/item/mecha_parts/mecha_equipment/ME in equipment)
			to_chat(user, "[bicon(ME)] [ME]")

	if(enclosed)
		return
	if(silicon_pilot)
		to_chat(user, "<span class='info'>[src] appears to be piloting itself..</span>")
	else
		to_chat(user, "<span class='info'>You can see [occupant] inside.</span>")

/obj/mecha/proc/drop_item()//Derpfix, but may be useful in future for engineering exosuits.
	return

/obj/mecha/Hear(var/datum/speech/speech, var/rendered_message="")
	if(speech.speaker == occupant && radio.broadcasting)
		radio.talk_into(speech)
 	return

/obj/mecha/proc/click_action(atom/target,mob/user)
	if(!src.occupant || src.occupant != user )
		return
	if(user.stat)
		return
	if(state)
		occupant_message("<span class='red'>Maintenance protocols in effect.</span>")
		return
	if(!get_charge())
		return
	if(src == target)
		var/obj/item/mecha_parts/mecha_equipment/passive/rack/R = get_equipment(/obj/item/mecha_parts/mecha_equipment/passive/rack)
		if(R)
			R.rack.AltClick(user)
		return
	var/dir_to_target = get_dir(src,target)
	if(dir_to_target && !(dir_to_target & src.dir))//wrong direction
		return
	if(hasInternalDamage(MECHA_INT_CONTROL_LOST))
		target = safepick(view(3,target))
		if(!target)
			return
	if(get_dist(src, target)>1)
		if(selected && selected.is_ranged())
			selected.action(target)
	else if(selected && selected.is_melee())
		selected.action(target)
	else
		src.melee_action(target)
	return

///obj/mecha/proc/melee_action(atom/target)
//	return now in combat.dm

/obj/mecha/proc/range_action(atom/target)
	return

//////////////////////////////////
////////  Misc procs  ////////
//////////////////////////////////

/obj/mecha/proc/get_health()
	return (health/initial(health)*100)

/obj/mecha/proc/get_mecha_occupancy_state()
	if((silicon_pilot) && silicon_icon_state)
		return silicon_icon_state
	if(occupant)
		return icon_state
	return "[icon_state]-open"
////////////////////////////////
/////// Messages and Log ///////
////////////////////////////////

#define OCCUPANT_MESSAGE_INTERVAL 0.5 SECONDS

/obj/mecha/proc/occupant_message(var/message, var/prevent_spam = FALSE)
	if(!message)
		return
	if(!occupant || !occupant.client)
		return
	if(prevent_spam)
		if(world.time - last_message <= OCCUPANT_MESSAGE_INTERVAL)
			return
	to_chat(occupant, "[bicon(src)] [message]")
	last_message = world.time

#undef OCCUPANT_MESSAGE_INTERVAL

/obj/mecha/proc/log_message(message as text,red=null)
	log.len++
	log[log.len] = list("time"=world.timeofday,"message"="[red?"<font color='red'>":null][message][red?"</font>":null]")
	return log.len

/obj/mecha/proc/log_append_to_last(message as text,red=null)
	var/list/last_entry = src.log[src.log.len]
	last_entry["message"] += "<br>[red?"<font color='red'>":null][message][red?"</font>":null]"
	return
