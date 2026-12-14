// Distress call: ghosts play the stranded crew of a wrecked freighter. The scanner shows every variant
// the same way, so the crew can't tell which one they found:
// - friendly humans or friendly Vox, who want to be rescued (neutral, no threat)
// - Vox raiders posing as survivors, who raid whoever rescues them (hostile, paid from midround threat)
// - Syndicate sleeper agents posing as survivors, with traitor objectives (hostile, paid from midround threat)
//
// The wreck has supplies, so survivors can settle in and build while they wait, or repair its lifeboat
// and leave on their own. A sealed cargo case holding one rare item only opens for a survivor.

/// How long the Vox raid lasts once a raider leaves the wreck's zone aboard a ship
#define DISTRESS_RAID_TIME (10 MINUTES)

/area/vault/encounter_wreck
	name = "drifting wreck"
	icon_state = "firingrange"

/area/vault/encounter_wreck/lifeboat
	name = "wreck lifeboat"

/datum/map_element/encounter_site/distress_wreck
	name = "drifting freighter wreck"
	file_path = "maps/randomvaults/encounters/distress_wreck.dmm"

/datum/encounter_scenario/distress_call
	name = "distress call"
	scanner_name = "Distress Beacon"
	scanner_desc = "An automated distress call on a civilian band, repeating from a freighter adrift in this sector. Life signs are weak but present."
	site_type = /datum/map_element/encounter_site/distress_wreck
	max_members = 3
	role_desc = "a survivor of a wrecked freighter"
	pickup_name = "a salvage tug"
	/// Survivors are Vox instead of humans
	var/vox = FALSE
	var/ship_name

/datum/encounter_scenario/distress_call/New()
	..()
	ship_name = "[pick("ISV", "MV", "FTV")] [pick("Halcyon", "Second Chance", "Meridian", "Patience", "Lantern", "Old Faithful", "Clementine", "Long Haul")]"

/datum/encounter_scenario/distress_call/Destroy()
	if(site)
		for(var/obj/machinery/encounter_lifeboat/boat in site.spawned_atoms)
			if(boat.scenario == src)
				boat.scenario = null
		for(var/obj/item/weapon/storage/lockbox/encounter_cargo/case in site.spawned_atoms)
			if(case.scenario == src)
				case.scenario = null
	return ..()

/datum/encounter_scenario/distress_call/site_loaded(var/list/spawned)
	for(var/atom/A in spawned)
		if(istype(A, /obj/machinery/encounter_lifeboat))
			var/obj/machinery/encounter_lifeboat/boat = A
			boat.scenario = src
		else if(istype(A, /obj/item/weapon/storage/lockbox/encounter_cargo))
			var/obj/item/weapon/storage/lockbox/encounter_cargo/case = A
			case.scenario = src
			case.desc = "A sealed cargo case from the [ship_name]. Its lock only answers to the [ship_name]'s crew."

/datum/encounter_scenario/distress_call/spawn_member(var/mob/dead/observer/O, var/turf/T, var/index)
	var/mob/living/carbon/human/H = new(T)
	if(!vox)
		H.setGender(pick(MALE, FEMALE))
		H.randomise_appearance_for(H.gender)
		H.generate_name()
		H.age = rand(20, 60)
		H.dna.ready_dna(H)
	H.key = O.key
	if(!H.mind)
		qdel(H)
		return null
	if(vox)
		equip_raider(H) // Makes them a Vox with a Vox name
		H.add_language(LANGUAGE_GALACTIC_COMMON) // Unlike raiders on their own ship, they need to talk to whoever answers
		H.equip_to_slot_or_del(new /obj/item/clothing/under/vox/vox_robes, slot_w_uniform)
		H.equip_to_slot_or_del(new /obj/item/clothing/shoes/magboots/vox, slot_shoes)
		H.equip_to_slot_or_del(new /obj/item/clothing/mask/breath/vox, slot_wear_mask)
		var/obj/item/weapon/tank/nitrogen/tank = new
		H.equip_to_slot_or_del(tank, slot_back)
		H.equip_internals(tank)
	else
		H.equip_to_slot_or_del(new /obj/item/clothing/under/color/grey, slot_w_uniform)
		H.equip_to_slot_or_del(new /obj/item/clothing/shoes/black, slot_shoes)
		H.equip_to_slot_or_del(new /obj/item/clothing/mask/breath, slot_wear_mask)
		H.equip_to_slot_or_del(new /obj/item/weapon/tank/emergency_oxygen, slot_l_store)
	H.equip_to_slot_or_del(new /obj/item/device/flashlight, slot_r_store)
	H.put_in_hands(new /obj/item/device/radio)
	// The crash left them hurt, but not in danger
	H.adjustBruteLoss(rand(10, 25))
	H.regenerate_icons()

	H.mind.store_memory("You survived the wreck of the [ship_name].", category = MIND_MEMORY_GENERAL, forced = TRUE)
	to_chat(H, "<B>You are a survivor of the [ship_name], a freighter that lost power and drifted for days.</B>")
	to_chat(H, "<b>Your distress beacon finally got an answer: a ship has docked nearby. The wreck still has air, emergency power, tools and building materials, and enough food for a while.</b>")
	to_chat(H, "<b>You can get aboard the ship that answered, settle in and build while you wait, or repair the lifeboat and leave on your own. The sealed cargo case opens for you, and only you.</b>")
	survivor_role(H)
	return H

/// Sets up what the survivor really is. Friendly by default.
/datum/encounter_scenario/distress_call/proc/survivor_role(var/mob/living/carbon/human/H)
	H.mind.store_memory("Get aboard the ship that answered your distress call, or make a life on the wreck.", category = MIND_MEMORY_GENERAL, forced = TRUE)
	to_chat(H, "<b>You are <u>not</u> an antagonist. Don't attack the crew who came for you. If you're still on the wreck when every ship has gone, a salvage tug will offer to take you.</b>")

/datum/encounter_scenario/distress_call/left_zone(var/mob/living/M)
	to_chat(M, "<span class='notice'><b>You made it off the [ship_name].</b></span>")

// -- Variants --

/datum/encounter_scenario/distress_call/human
	name = "distress call (humans)"
	weight = 10

/datum/encounter_scenario/distress_call/vox
	name = "distress call (Vox)"
	weight = 5
	vox = TRUE
	role_desc = "a Vox survivor of a wrecked freighter"

/datum/encounter_scenario/distress_call/sleeper_agents
	name = "distress call (Syndicate sleeper agents)"
	weight = 5
	hostile = TRUE
	ruleset_type = /datum/dynamic_ruleset/midround/encounter/sleeper_agents
	role_desc = "a Syndicate sleeper agent posing as a wreck survivor"
	role_pref = TRAITOR
	jobban_roles = list(TRAITOR)
	antag_role = TRUE

/datum/encounter_scenario/distress_call/sleeper_agents/survivor_role(var/mob/living/carbon/human/H)
	var/datum/role/traitor/T = new
	if(!T.AssignToRole(H.mind, 1))
		T.Drop()
		return
	to_chat(H, "<span class='danger'>The wreck is your cover. You are a Syndicate sleeper agent, and you've been waiting for a ship to take you aboard.</span>")
	T.OnPostSetup()
	T.Greet(GREET_DEFAULT)
	T.ForgeObjectives()
	T.AnnounceObjectives()

/datum/encounter_scenario/distress_call/vox_raiders
	name = "distress call (Vox raiders)"
	weight = 5
	vox = TRUE
	hostile = TRUE
	ruleset_type = /datum/dynamic_ruleset/midround/encounter/vox_raiders
	// max_members stays at the survivors' 3: more would give the raiders away
	role_desc = "a Vox raider posing as a wreck survivor"
	role_pref = VOXRAIDER
	jobban_roles = list(VOXRAIDER)
	antag_role = TRUE
	/// Loot points needed for the raid objective
	var/loot_target = 800
	/// Loot points the raiders took home
	var/loot_taken = 0
	/// world.time the raid ends, or 0 before a raider has left the wreck
	var/raid_ends_at = 0
	var/raid_over = FALSE
	/// \ref of every item the raiders started with or found on the wreck, which isn't loot
	var/list/kit_refs = list()

/datum/encounter_scenario/distress_call/vox_raiders/site_loaded(var/list/spawned)
	..()
	// Nothing that came with the wreck is loot, the cargo case included
	for(var/obj/O in spawned)
		if(isitem(O))
			kit_refs["\ref[O]"] = TRUE
		for(var/obj/item/I in get_contents_in_object(O, /obj/item))
			kit_refs["\ref[I]"] = TRUE

/datum/encounter_scenario/distress_call/vox_raiders/members_joined()
	..()
	// The raiders' real gear, hidden among the rations. Only now, so a wreck nobody joined has none.
	var/obj/structure/closet/crate/encounter_rations/crate = locate() in site.spawned_atoms
	var/atom/stash
	if(QDELETED(crate) || !in_zone(crate))
		stash = spawn_points[1]
	else
		stash = crate.opened ? get_turf(crate) : crate
	for(var/box_type in list(/obj/item/weapon/storage/box/large/vox_equipment/raider, /obj/item/weapon/storage/box/large/vox_equipment/saboteur, /obj/item/weapon/storage/box/large/vox_equipment/engineer, /obj/item/weapon/storage/box/large/vox_equipment/medic))
		var/obj/item/box = new box_type(stash)
		kit_refs["\ref[box]"] = TRUE
		for(var/obj/item/I in get_contents_in_object(box, /obj/item))
			kit_refs["\ref[I]"] = TRUE

/datum/encounter_scenario/distress_call/vox_raiders/survivor_role(var/mob/living/carbon/human/H)
	for(var/obj/item/I in get_contents_in_object(H, /obj/item))
		kit_refs["\ref[I]"] = TRUE
	var/datum/role/encounter_raider/R = new
	R.scenario = src
	if(!R.AssignToRole(H.mind, 1))
		R.Drop()
		return
	R.OnPostSetup()
	R.Greet(GREET_DEFAULT)
	R.ForgeObjectives()
	R.AnnounceObjectives()

/datum/encounter_scenario/distress_call/vox_raiders/left_zone(var/mob/living/M)
	..()
	if(raid_ends_at || raid_over)
		return
	raid_ends_at = world.time + DISTRESS_RAID_TIME
	for(var/mob/living/raider in active_members())
		to_chat(raider, "<span class='danger'>The raid has begun. In [round(DISTRESS_RAID_TIME / (1 MINUTES))] minutes the shoal will beam out every raider holding loot. Anyone empty-handed is left behind.</span>")

/datum/encounter_scenario/distress_call/vox_raiders/busy_elsewhere()
	return raid_ends_at && !raid_over

/datum/encounter_scenario/distress_call/vox_raiders/check_members()
	if(raid_ends_at && !raid_over && world.time >= raid_ends_at)
		end_raid()
	..()

/// The shoal beams out every raider carrying loot. The rest are left behind.
/datum/encounter_scenario/distress_call/vox_raiders/proc/end_raid()
	raid_over = TRUE
	for(var/mob/living/M in active_members())
		var/loot = count_loot(M)
		if(loot > 0)
			loot_taken += loot
			leave_round(M, "The shoal beams you out with your loot. Your part in this round is over.")
		else
			to_chat(M, "<span class='danger'>The shoal beams out the raiders who found loot. You had none, so you were left behind. You're on your own now.</span>")
	log_admin("Vox raiders from encounter '[name]' ([encounter.encounter_name]) took [loot_taken] loot points (target [loot_target]).")
	message_admins("Vox raiders from encounter '[name]' took [loot_taken] loot points (target [loot_target]).")

/// Loot points carried by a raider, using the Vox heist's item values
/datum/encounter_scenario/distress_call/vox_raiders/proc/count_loot(var/mob/living/M)
	. = 0
	for(var/obj/item/I in get_contents_in_object(M, /obj/item))
		if(kit_refs["\ref[I]"])
			continue
		if(is_type_in_list(I, high_score_items))
			. += 400
		else if(is_type_in_list(I, medium_score_items))
			. += 200
		else if(is_type_in_list(I, low_score_items))
			. += 50

/// Raid time left as "m:ss", or null before the raid starts or after it ends
/datum/encounter_scenario/distress_call/vox_raiders/proc/raid_time_left()
	if(!raid_ends_at || raid_over)
		return null
	var/left = max(0, raid_ends_at - world.time)
	return "[round(left / (1 MINUTES))]:[add_zero("[round((left % (1 MINUTES)) / 10)]", 2)]"

// -- Dynamic rulesets --

/datum/dynamic_ruleset/midround/encounter/sleeper_agents
	name = "Distress Call Sleeper Agents"
	role_category = /datum/role/traitor
	cost = 10
	requirements = list(50,40,30,20,10,10,10,10,10,10)
	high_population_requirement = 10
	flags = TRAITOR_RULESET

/// The Vox heist's costs and requirements, for raiders who arrive by distress call instead of skipjack
/datum/dynamic_ruleset/midround/encounter/vox_raiders
	name = "Distress Call Vox Raiders"
	role_category = /datum/role/encounter_raider
	weight_category = "Vox"
	cost = 25
	requirements = list(50,50,50,30,30,30,30,20,10,10)
	high_population_requirement = 35
	logo = "vox-logo"

// -- Vox raider role --

#define ENCOUNTER_RAIDER "Vox stowaway raider"

/datum/role/encounter_raider
	name = ENCOUNTER_RAIDER
	id = ENCOUNTER_RAIDER
	special_role = ENCOUNTER_RAIDER
	required_pref = VOXRAIDER
	disallow_job = TRUE
	logo_state = "vox-logo"
	default_admin_voice = "Vox Shoal"
	admin_voice_style = "vox"
	var/datum/encounter_scenario/distress_call/vox_raiders/scenario

/datum/role/encounter_raider/Destroy()
	scenario = null
	return ..()

/datum/role/encounter_raider/Greet(var/greeting, var/custom)
	if(!greeting)
		return
	var/icon/logo = icon(logo_icon, logo_state)
	to_chat(antag.current, "<img src='data:image/png;base64,[icon2base64(logo)]' style='position: relative; top: 10;'/> <span class='danger'>You are a Vox raider!</span>")
	to_chat(antag.current, "<span class='warning'>The wreck and its distress call are bait. Get taken aboard the ship that answered and steal what you can. Your real gear is hidden in the ration crate.</span>")
	to_chat(antag.current, "<span class='warning'>The raid lasts [round(DISTRESS_RAID_TIME / (1 MINUTES))] minutes from when one of you leaves the wreck aboard a ship. Then the shoal beams out every raider holding loot. Anyone empty-handed is left behind.</span>")

/datum/role/encounter_raider/ForgeObjectives()
	var/datum/objective/encounter_raid/O = new
	O.scenario = scenario
	O.update_explanation()
	AppendObjective(O)

/datum/role/encounter_raider/StatPanel()
	var/left = scenario?.raid_time_left()
	if(!left)
		return ""
	return "Raid time left: [left]."

#undef ENCOUNTER_RAIDER

/datum/objective/encounter_raid
	name = "Raid"
	explanation_text = "Steal loot from the ship that rescues you."
	var/datum/encounter_scenario/distress_call/vox_raiders/scenario

/datum/objective/encounter_raid/proc/update_explanation()
	if(scenario)
		explanation_text = "Together, get beamed out holding loot worth at least [scenario.loot_target] points. Weapons, tools, circuit boards and disks are worth the most."

/datum/objective/encounter_raid/IsFulfilled()
	if(..())
		return TRUE
	return scenario && scenario.loot_taken >= scenario.loot_target

// -- Wreck pieces --

/// Rations for the survivors to wait on
/obj/structure/closet/crate/encounter_rations
	name = "ration crate"

/obj/structure/closet/crate/encounter_rations/New()
	..()
	new /obj/item/weapon/storage/box/donkpockets(src)
	new /obj/item/weapon/storage/box/donkpockets(src)
	new /obj/item/weapon/storage/box/donkpockets(src)

/// One rare item that only the survivors can unseal. Something for them to bargain with.
/obj/item/weapon/storage/lockbox/encounter_cargo
	name = "sealed cargo case"
	desc = "A sealed cargo case. Its lock only answers to the crew of the ship it came from."
	var/datum/encounter_scenario/scenario
	var/list/possible_cargo = list(
		/obj/item/weapon/reagent_containers/glass/beaker/bluespace,
		/obj/item/weapon/hand_tele,
		/obj/item/clothing/shoes/magboots/elite,
		/obj/item/weapon/storage/belt/utility/chief/full,
		/obj/item/weapon/switchtool/holo,
	)

/obj/item/weapon/storage/lockbox/encounter_cargo/New()
	..()
	var/cargo_type = pick(possible_cargo)
	new cargo_type(src)

/obj/item/weapon/storage/lockbox/encounter_cargo/Destroy()
	scenario = null
	return ..()

/obj/item/weapon/storage/lockbox/encounter_cargo/attack_self(mob/user)
	if(locked)
		toggle(user)
		return
	return ..()

/obj/item/weapon/storage/lockbox/encounter_cargo/toggle(var/mob/user, var/id_name)
	if(!locked)
		to_chat(user, "<span class='notice'>The lock is spent. It won't close again.</span>")
		return FALSE
	if(!scenario || !(user in scenario.members))
		to_chat(user, "<span class='warning'>The lock doesn't answer to you.</span>")
		return FALSE
	locked = FALSE
	update_icon()
	user.visible_message("<span class='notice'>[user] unseals \the [src].</span>", "<span class='notice'>You unseal \the [src].</span>")
	return TRUE

#define LIFEBOAT_NEEDS_HULL 1
#define LIFEBOAT_NEEDS_WIRING 2
#define LIFEBOAT_NEEDS_CELL 3
#define LIFEBOAT_NEEDS_CALIBRATION 4
#define LIFEBOAT_READY 5
#define LIFEBOAT_LAUNCHED 6
/// Metal sheets needed to patch the lifeboat
#define LIFEBOAT_METAL 10
/// Cable needed to rewire it
#define LIFEBOAT_CABLE 10
/// Charge, out of 1, the lifeboat's cell needs
#define LIFEBOAT_CHARGE 0.8

/// The wreck's broken lifeboat. Repaired, it carries everyone in the lifeboat bay to the ship or away.
/obj/machinery/encounter_lifeboat
	name = "lifeboat console"
	desc = "The controls of the wreck's lifeboat."
	icon = 'icons/obj/computer.dmi'
	icon_state = "escapeb"
	density = TRUE
	anchored = TRUE
	use_power = MACHINE_POWER_USE_NONE
	var/repair_state = LIFEBOAT_NEEDS_HULL
	var/datum/encounter_scenario/scenario

/obj/machinery/encounter_lifeboat/Destroy()
	scenario = null
	return ..()

/obj/machinery/encounter_lifeboat/examine(mob/user)
	..()
	switch(repair_state)
		if(LIFEBOAT_NEEDS_HULL)
			to_chat(user, "<span class='info'>The lifeboat's hull is breached. It needs [LIFEBOAT_METAL] metal sheets to patch.</span>")
		if(LIFEBOAT_NEEDS_WIRING)
			to_chat(user, "<span class='info'>The hull is patched, but the wiring is burnt out. It needs [LIFEBOAT_CABLE] lengths of cable.</span>")
		if(LIFEBOAT_NEEDS_CELL)
			to_chat(user, "<span class='info'>It's wired, but has no power. It needs a power cell charged to at least [LIFEBOAT_CHARGE * 100]%.</span>")
		if(LIFEBOAT_NEEDS_CALIBRATION)
			to_chat(user, "<span class='info'>It has power, but its navigation needs calibrating with a multitool.</span>")
		if(LIFEBOAT_READY)
			to_chat(user, "<span class='info'>It's ready to launch.</span>")
		if(LIFEBOAT_LAUNCHED)
			to_chat(user, "<span class='info'>The lifeboat has already been used.</span>")

/obj/machinery/encounter_lifeboat/attackby(obj/item/W, mob/user)
	switch(repair_state)
		if(LIFEBOAT_NEEDS_HULL)
			if(istype(W, /obj/item/stack/sheet/metal))
				var/obj/item/stack/sheet/metal/M = W
				if(M.amount < LIFEBOAT_METAL)
					to_chat(user, "<span class='warning'>You need [LIFEBOAT_METAL] sheets to patch the hull.</span>")
					return
				to_chat(user, "<span class='notice'>You start patching the lifeboat's hull...</span>")
				if(do_after(user, src, 5 SECONDS) && repair_state == LIFEBOAT_NEEDS_HULL && M.use(LIFEBOAT_METAL))
					repair_state = LIFEBOAT_NEEDS_WIRING
					to_chat(user, "<span class='notice'>You patch the hull.</span>")
				return
		if(LIFEBOAT_NEEDS_WIRING)
			if(istype(W, /obj/item/stack/cable_coil))
				var/obj/item/stack/cable_coil/C = W
				if(C.amount < LIFEBOAT_CABLE)
					to_chat(user, "<span class='warning'>You need [LIFEBOAT_CABLE] lengths of cable to rewire it.</span>")
					return
				to_chat(user, "<span class='notice'>You start rewiring the lifeboat...</span>")
				if(do_after(user, src, 5 SECONDS) && repair_state == LIFEBOAT_NEEDS_WIRING && C.use(LIFEBOAT_CABLE))
					repair_state = LIFEBOAT_NEEDS_CELL
					to_chat(user, "<span class='notice'>You rewire the lifeboat.</span>")
				return
		if(LIFEBOAT_NEEDS_CELL)
			if(istype(W, /obj/item/weapon/cell))
				var/obj/item/weapon/cell/cell = W
				if(cell.charge < cell.maxcharge * LIFEBOAT_CHARGE)
					to_chat(user, "<span class='warning'>\The [cell] doesn't have enough charge. Charge it to at least [LIFEBOAT_CHARGE * 100]% first.</span>")
					return
				if(user.drop_item(cell, src))
					repair_state = LIFEBOAT_NEEDS_CALIBRATION
					to_chat(user, "<span class='notice'>You slot \the [cell] into the lifeboat.</span>")
				return
		if(LIFEBOAT_NEEDS_CALIBRATION)
			if(ismultitool(W))
				to_chat(user, "<span class='notice'>You start calibrating the lifeboat's navigation...</span>")
				if(do_after(user, src, 5 SECONDS) && repair_state == LIFEBOAT_NEEDS_CALIBRATION)
					repair_state = LIFEBOAT_READY
					icon_state = "escape"
					to_chat(user, "<span class='notice'>The lifeboat is ready to launch.</span>")
				return
	return ..()

/obj/machinery/encounter_lifeboat/attack_hand(mob/user)
	if(!isliving(user) || user.incapacitated() || !Adjacent(user))
		return
	if(repair_state != LIFEBOAT_READY)
		examine(user)
		return
	var/datum/shuttle/ship = map.ship_shuttle
	var/list/choices = list()
	if(ship?.linked_area)
		choices += "Fly to [ship.name]"
	choices += "Fly away for good"
	choices += "Cancel"
	var/choice = input(user, "Everyone in the lifeboat bay goes with it.", "Launch the lifeboat") as null|anything in choices
	if(!choice || choice == "Cancel" || repair_state != LIFEBOAT_READY || !Adjacent(user) || user.incapacitated())
		return
	var/list/mob/living/aboard = passengers()
	if(choice == "Fly away for good")
		for(var/mob/living/L in aboard)
			if(!scenario || !(L in scenario.members))
				to_chat(user, "<span class='warning'>Only the [scenario ? "wreck's survivors" : "wreck's crew"] can leave for good. Everyone else has to get out of the lifeboat bay first.</span>")
				return
		launch(user)
		for(var/mob/living/L in aboard)
			scenario.leave_round(L, "The lifeboat carries you away from the wreck. Your part in this round is over.")
		return
	var/turf/landing = find_landing(ship)
	if(!landing)
		to_chat(user, "<span class='warning'>The lifeboat can't find anywhere to dock on [ship.name].</span>")
		return
	launch(user)
	for(var/mob/living/L in aboard)
		L.forceMove(landing)
		to_chat(L, "<span class='notice'>The lifeboat docks with [ship.name] and you climb aboard.</span>")
	playsound(landing, 'sound/machines/hiss.ogg', 50, 1)

/// Everyone in this lifeboat's bay. Every wreck's bay is the same area, so only those on this wreck's level count.
/obj/machinery/encounter_lifeboat/proc/passengers()
	. = list()
	var/datum/virtual_z/here = get_virtual_z()
	for(var/mob/living/L in get_area(src))
		if(L.z == z && L.get_virtual_z() == here)
			. += L

/obj/machinery/encounter_lifeboat/proc/launch(mob/user)
	repair_state = LIFEBOAT_LAUNCHED
	icon_state = "escape0"
	playsound(src, 'sound/effects/bamf.ogg', 50, 1)
	log_admin("[key_name(user)] launched the lifeboat at [get_area(src)] ([x],[y],[z]).")

/// A clear floor aboard the ship for the lifeboat's passengers
/obj/machinery/encounter_lifeboat/proc/find_landing(var/datum/shuttle/ship)
	var/list/turf/candidates = list()
	for(var/turf/simulated/floor/F in ship.linked_area)
		if(F.density || is_blocked_turf(F))
			continue
		candidates += F
	return candidates.len ? pick(candidates) : null

#undef LIFEBOAT_NEEDS_HULL
#undef LIFEBOAT_NEEDS_WIRING
#undef LIFEBOAT_NEEDS_CELL
#undef LIFEBOAT_NEEDS_CALIBRATION
#undef LIFEBOAT_READY
#undef LIFEBOAT_LAUNCHED
#undef LIFEBOAT_METAL
#undef LIFEBOAT_CABLE
#undef LIFEBOAT_CHARGE
#undef DISTRESS_RAID_TIME
