// Written scanner encounters. On maps that allow them (see /datum/map/var/scanner_encounter_scenarios),
// some of the scanner's encounter zones get a written scenario instead of random vaults: a site with
// ghost roles, a goal for them and an end.
//
// Ghosts are only recruited once a ship docks in the zone, so nobody waits in an empty zone.
// Neutral scenarios cost nothing. Hostile ones run a dynamic midround ruleset paid from the midround
// threat budget (see /datum/gamemode/dynamic/proc/run_encounter_ruleset()), so a round that gets one
// has less threat left for other midround antagonists.
//
// Nobody is stranded. Once no ship has been docked in the zone for a few minutes, a pickup comes and
// everyone still in the zone chooses to leave the round or stay. Anyone who stays can call the pickup
// back later from the site's beacon.

/// Chance that a scanner encounter zone gets a written scenario instead of random vaults
#define ENCOUNTER_SCENARIO_CHANCE 50
/// How often a scenario checks on its zone
#define ENCOUNTER_SCENARIO_TICK (5 SECONDS)
/// How long after the last ship leaves, or after the beacon is used, the pickup arrives
#define ENCOUNTER_PICKUP_DELAY (3 MINUTES)
/// How long people in the zone have to answer the pickup before it leaves without them
#define ENCOUNTER_PICKUP_ANSWER_TIME (1 MINUTES)
/// Vault turfs kept between a scenario's site and the edge of its zone
#define ENCOUNTER_SITE_EDGE_BUFFER (TRANSITIONEDGE + 3)

/// Placed, waiting for a ship to dock
#define SCENARIO_WAITING "waiting"
/// Asking ghosts to join
#define SCENARIO_RECRUITING "recruiting"
/// Ghost roles are in play
#define SCENARIO_ACTIVE "active"
/// Done: every ghost role has left, died, or nobody signed up
#define SCENARIO_OVER "over"

/**
 * Picks a written scenario for a new encounter zone, or returns null to keep the zone's random vaults.
 * Hostile scenarios are only offered while dynamic could pay for them. The sector modifier can make some likelier
 * (see /datum/sector_modifier/var/scenario_weights).
 */
/proc/pick_encounter_scenario()
	if(!map.scanner_encounter_scenarios || !prob(ENCOUNTER_SCENARIO_CHANCE))
		return null
	var/list/weighted = list()
	for(var/scenario_type in subtypesof(/datum/encounter_scenario))
		var/datum/encounter_scenario/S = scenario_type
		if(!initial(S.weight) || !initial(S.site_type))
			continue
		var/datum/encounter_scenario/candidate = new scenario_type
		if(candidate.can_happen())
			weighted[candidate] = candidate.weight * (sector_modifier ? sector_modifier.scenario_weight(candidate) : 1)
		else
			qdel(candidate)
	if(!weighted.len)
		return null
	var/datum/encounter_scenario/chosen = pickweight(weighted)
	for(var/datum/encounter_scenario/unused in weighted)
		if(unused != chosen)
			qdel(unused)
	return chosen

/datum/encounter_scenario
	/// Name for admins and logs
	var/name = "encounter"
	/// The zone shows on the scanner as "[scanner_name] [designation]"
	var/scanner_name = "Signal"
	/// Scanner description of the zone
	var/scanner_desc = "Anomalous readings detected in this sector of deep space."
	/// Relative chance among the scenarios that can happen. 0 means never picked.
	var/weight = 0
	/// Hostile scenarios recruit through [ruleset_type], paid from dynamic's midround threat
	var/hostile = FALSE
	var/ruleset_type
	/// The site loaded into the zone
	var/site_type
	/// Most ghosts that may join
	var/max_members = 3
	/// Shown to ghosts when asked to join, e.g. "a survivor of a wrecked freighter"
	var/role_desc = "a ghost role"
	/// Role preference ghosts need to be asked first (the recruiter's role)
	var/role_pref = ROLE_MINOR
	/// Jobbans that keep a ghost out
	var/list/jobban_roles = list()
	/// Whether this is an antagonist role, so antag-banned ghosts are kept out
	var/antag_role = FALSE
	/// What comes to collect people, e.g. "a salvage tug"
	var/pickup_name = "a pickup shuttle"

	var/datum/encounter/encounter
	var/datum/map_element/encounter_site/site
	var/state = SCENARIO_WAITING
	/// Where ghost roles spawn, taken from the site's landmarks
	var/list/turf/spawn_points = list()
	var/datum/recruiter/encounter/recruiter
	/// Every ghost role body spawned by this scenario
	var/list/mob/living/members = list()
	/// Members who have already been told they made it out of the zone
	var/list/mob/living/out_of_zone = list()
	/// world.time the pickup arrives, or 0 if none is coming
	var/pickup_at = 0
	/// Whether the coming pickup is the one that comes on its own, which waits while a ship is docked
	var/pickup_auto = FALSE
	/// Whether the pickup has come once on its own. After that it only comes when called from the beacon.
	var/pickup_came = FALSE
	var/loop_timer_id
	/// The dynamic ruleset that paid for a hostile scenario
	var/datum/dynamic_ruleset/midround/encounter/paid_by

/datum/encounter_scenario/Destroy()
	stop_loop()
	QDEL_NULL(recruiter)
	if(site)
		for(var/obj/machinery/encounter_beacon/beacon in site.spawned_atoms)
			if(beacon.scenario == src)
				beacon.scenario = null
	encounter = null
	site = null
	paid_by = null
	for(var/mob/living/M in members)
		M.unregister_event(/event/destroyed, src, nameof(src::member_destroyed()))
	members = null
	out_of_zone = null
	spawn_points = null
	..()

/// Whether this scenario may be picked right now
/datum/encounter_scenario/proc/can_happen()
	if(!hostile)
		return TRUE
	return encounter_ruleset_affordable(ruleset_type)

/**
 * Loads the site into the zone, away from the shuttle's landing reservation.
 * reservation is list(x_min, y_min, x_max, y_max), or null.
 * Returns the site's bounds as list(x_min, y_min, x_max, y_max), or null if it didn't fit.
 */
/datum/encounter_scenario/proc/place_site(var/datum/virtual_z/vz, var/list/reservation)
	site = new site_type
	site.assign_dimensions()
	if(!site.width || !site.height)
		return null
	var/x_low = vz.x_min + ENCOUNTER_SITE_EDGE_BUFFER
	var/x_high = vz.x_max - site.width - ENCOUNTER_SITE_EDGE_BUFFER + 1
	var/y_low = vz.y_min + ENCOUNTER_SITE_EDGE_BUFFER
	var/y_high = vz.y_max - site.height - ENCOUNTER_SITE_EDGE_BUFFER + 1
	if(x_high < x_low || y_high < y_low)
		return null
	for(var/attempt = 1 to 30)
		var/try_x = rand(x_low, x_high)
		var/try_y = rand(y_low, y_high)
		var/try_x_max = try_x + site.width - 1
		var/try_y_max = try_y + site.height - 1
		if(reservation && rects_overlap(try_x, try_y, try_x_max, try_y_max, reservation[1], reservation[2], reservation[3], reservation[4]))
			continue
		var/list/spawned = site.load(try_x - 1, try_y - 1, vz.z(), 0, TRUE)
		if(!islist(spawned) || !spawned.len)
			return null
		for(var/atom/A in spawned.Copy())
			if(istype(A, /obj/effect/landmark/encounter_member))
				spawn_points += get_turf(A)
				spawned -= A // The site keeps this list for the round, which would stop the landmark being garbage collected
				qdel(A)
			else if(istype(A, /obj/machinery/encounter_beacon))
				var/obj/machinery/encounter_beacon/beacon = A
				beacon.scenario = src
		site_loaded(spawned)
		return list(try_x, try_y, try_x_max, try_y_max)
	return null

/// Called with everything the site spawned, after its landmarks are collected
/datum/encounter_scenario/proc/site_loaded(var/list/spawned)
	return

/// Called once the zone exists. Starts watching for a ship.
/datum/encounter_scenario/proc/start(var/datum/encounter/E)
	encounter = E
	encounter.encounter_name = "[scanner_name] [encounter.designation]"
	encounter.desc = scanner_desc
	log_admin("Encounter scenario '[name]' placed at [encounter.encounter_name] (v-level [encounter.v.id]).")
	message_admins("Encounter scenario '[name]' placed at [encounter.encounter_name]. [spawn_points.len ? formatJumpTo(spawn_points[1]) : ""]")
	start_loop()

/datum/encounter_scenario/proc/start_loop()
	if(!loop_timer_id)
		loop_timer_id = addtimer(new /callback(src, nameof(src::tick())), ENCOUNTER_SCENARIO_TICK, TIMER_LOOP | TIMER_STOPPABLE)

/datum/encounter_scenario/proc/stop_loop()
	if(loop_timer_id)
		deltimer(loop_timer_id)
		loop_timer_id = null

/// Whether any shuttle is docked in this scenario's zone
/datum/encounter_scenario/proc/ship_docked()
	if(!encounter?.v)
		return FALSE
	for(var/datum/shuttle/S in shuttles)
		if(S.current_port && S.current_port.get_virtual_z() == encounter.v)
			return TRUE
	return FALSE

/datum/encounter_scenario/proc/in_zone(var/atom/A)
	var/turf/T = get_turf(A)
	return T && encounter?.v && T.get_virtual_z() == encounter.v

/datum/encounter_scenario/proc/tick()
	switch(state)
		if(SCENARIO_WAITING)
			if(ship_docked())
				activate()
		if(SCENARIO_ACTIVE)
			check_members()

/// A ship docked for the first time: bring in the ghost roles
/datum/encounter_scenario/proc/activate()
	if(!hostile)
		begin_recruiting()
		return
	var/datum/gamemode/dynamic/mode = ticker.mode
	if(!istype(mode))
		fizzle("the round isn't on dynamic mode")
		return
	var/datum/dynamic_ruleset/midround/encounter/rule = new ruleset_type
	rule.scenario = src
	paid_by = rule
	if(!mode.run_encounter_ruleset(rule))
		paid_by = null
		rule.scenario = null
		fizzle("dynamic couldn't pay for it")

/// The scenario ends before anyone joined. Its site stays as a plain derelict, and any threat paid for it goes back.
/datum/encounter_scenario/proc/fizzle(var/reason)
	if(paid_by)
		paid_by.refund()
		paid_by = null
	log_admin("Encounter scenario '[name]' at [encounter?.encounter_name] ended with no ghost roles: [reason].")
	message_admins("Encounter scenario '[name]' at [encounter?.encounter_name] ended with no ghost roles: [reason].")
	finish()

/datum/encounter_scenario/proc/finish()
	state = SCENARIO_OVER
	stop_loop()
	QDEL_NULL(recruiter)

/datum/encounter_scenario/proc/begin_recruiting()
	state = SCENARIO_RECRUITING
	if(!spawn_points.len)
		fizzle("its site has no spawn points")
		return
	recruiter = new(spawn_points[1])
	recruiter.display_name = role_desc
	recruiter.role = role_pref
	recruiter.jobban_roles = jobban_roles
	recruiter.reject_antag_banned = antag_role
	recruiter.player_volunteering = new /callback(src, nameof(src::recruiter_recruiting()))
	recruiter.player_not_volunteering = new /callback(src, nameof(src::recruiter_not_recruiting()))
	recruiter.recruited = new /callback(src, nameof(src::recruiter_recruited()))
	recruiter.request_player()

/datum/encounter_scenario/proc/recruiter_recruiting(mob/dead/observer/player, controls)
	to_chat(player, "<span class='recruit'>A ship has reached [encounter.encounter_name]. You have been added to the list of ghosts who may join as [role_desc]. ([controls])</span>")

/datum/encounter_scenario/proc/recruiter_not_recruiting(mob/dead/observer/player, controls)
	to_chat(player, "<span class='recruit'>A ship has reached [encounter.encounter_name], where you could join as [role_desc]. ([controls])</span>")

/// The recruiter picks one volunteer. Everyone else who signed up joins too, up to [max_members].
/datum/encounter_scenario/proc/recruiter_recruited(mob/dead/observer/player)
	var/list/volunteers = list()
	if(player)
		volunteers += player
		for(var/mob/dead/observer/O in shuffle(recruiter.currently_querying))
			if(volunteers.len >= max_members)
				break
			if(O != player && recruiter.check_observer(O))
				volunteers += O
	QDEL_NULL(recruiter)
	if(!volunteers.len)
		fizzle("no ghosts signed up")
		return
	state = SCENARIO_ACTIVE
	var/list/turf/free_points = spawn_points.Copy()
	var/index = 0
	for(var/mob/dead/observer/O in volunteers)
		if(!O.client || !O.key)
			continue
		index++
		var/turf/T = free_points.len ? pick_n_take(free_points) : pick(spawn_points)
		var/mob/living/M = spawn_member(O, T, index)
		if(!M)
			continue
		members += M
		M.register_event(/event/destroyed, src, nameof(src::member_destroyed()))
		log_admin("([M.ckey]/[M]) joined encounter '[name]' at [encounter.encounter_name] as a ghost.")
	if(!members.len)
		fizzle("no ghosts signed up")
		return
	message_admins("[members.len] ghost(s) joined encounter '[name]' at [encounter.encounter_name]. [formatJumpTo(members[1])]")
	members_joined()

/// Makes the body for one volunteer and puts them in it. index counts from 1.
/datum/encounter_scenario/proc/spawn_member(var/mob/dead/observer/O, var/turf/T, var/index)
	return

/// Called once every volunteer has a body
/datum/encounter_scenario/proc/members_joined()
	return

/// A member's body was deleted (they left the round, or were gibbed): forget it so it can be garbage collected
/datum/encounter_scenario/proc/member_destroyed(datum/thing)
	members?.Remove(thing)
	out_of_zone?.Remove(thing)

/// Living members still played by someone
/datum/encounter_scenario/proc/active_members()
	. = list()
	for(var/mob/living/M in members)
		if(!QDELETED(M) && M.stat != DEAD && M.key)
			. += M

/datum/encounter_scenario/proc/members_in_zone()
	. = list()
	for(var/mob/living/M in active_members())
		if(in_zone(M))
			. += M

/// Whether the scenario still has something running for members who left the zone (like a raid timer)
/datum/encounter_scenario/proc/busy_elsewhere()
	return FALSE

/datum/encounter_scenario/proc/check_members()
	var/list/living = active_members()
	for(var/mob/living/M in living)
		if(!in_zone(M) && !(M in out_of_zone))
			out_of_zone += M
			left_zone(M)
	var/list/still_here = members_in_zone()
	if(!living.len || (!still_here.len && !busy_elsewhere()))
		finish()
		return

	if(pickup_at)
		if(world.time >= pickup_at)
			pickup_arrives()
		else if(pickup_auto && ship_docked())
			// The pickup that comes on its own waits while a ship is docked
			pickup_at = 0
			pickup_auto = FALSE
			for(var/mob/living/M in still_here)
				to_chat(M, "<span class='notice'>A ship has docked here again. [capitalize(pickup_name)] holds off for now.</span>")
		return
	if(!pickup_came && still_here.len && !ship_docked())
		pickup_at = world.time + ENCOUNTER_PICKUP_DELAY
		pickup_auto = TRUE
		for(var/mob/living/M in still_here)
			to_chat(M, "<span class='warning'>No ship is docked here anymore. [capitalize(pickup_name)] will come for you in [round(ENCOUNTER_PICKUP_DELAY / (1 MINUTES))] minutes, unless a ship docks first. You can go with it or stay.</span>")

/// Someone used the site's beacon to call the pickup
/datum/encounter_scenario/proc/call_pickup(var/mob/user)
	if(state == SCENARIO_OVER && (user in members))
		// A member came back after everyone had gone, or was brought back to life here. They can still leave.
		state = SCENARIO_ACTIVE
		start_loop()
	if(state != SCENARIO_ACTIVE)
		to_chat(user, "<span class='notice'>Nobody answers.</span>")
		return
	if(pickup_at)
		to_chat(user, "<span class='notice'>[capitalize(pickup_name)] is already on its way.</span>")
		return
	pickup_at = world.time + ENCOUNTER_PICKUP_DELAY
	log_admin("[key_name(user)] called the pickup at encounter '[name]' ([encounter.encounter_name]).")
	for(var/mob/living/M in members_in_zone())
		to_chat(M, "<span class='notice'>[capitalize(pickup_name)] answers the beacon. It will be here in [round(ENCOUNTER_PICKUP_DELAY / (1 MINUTES))] minutes.</span>")

/// The pickup is here: everyone in the zone may leave the round with it, or stay
/datum/encounter_scenario/proc/pickup_arrives()
	pickup_at = 0
	pickup_auto = FALSE
	pickup_came = TRUE
	var/list/here = members_in_zone()
	for(var/mob/living/M in here)
		spawn(0)
			offer_pickup(M)
	if(here.len)
		log_admin("[capitalize(pickup_name)] reached encounter '[name]' ([encounter.encounter_name]) for [here.len] member(s).")

/datum/encounter_scenario/proc/offer_pickup(var/mob/living/M)
	var/deadline = world.time + ENCOUNTER_PICKUP_ANSWER_TIME
	var/answer = alert(M, "[capitalize(pickup_name)] has come for you. Leave with it? Your part in this round would end. If you stay, you can call it back later from the beacon.", "Pickup", "Leave", "Stay")
	if(answer != "Leave")
		to_chat(M, "<span class='notice'>You stay. Use the beacon if you change your mind.</span>")
		return
	if(world.time > deadline)
		to_chat(M, "<span class='warning'>You took too long. [capitalize(pickup_name)] has left. Use the beacon to call it back.</span>")
		return
	if(QDELETED(M) || M.stat == DEAD || !in_zone(M))
		return
	leave_round(M)

/// Takes a member out of the round. They become a ghost who can join as something else.
/datum/encounter_scenario/proc/leave_round(var/mob/living/M, var/message)
	to_chat(M, "<span class='notice'>[message || "You leave with [pickup_name]. Your part in this round is over."]</span>")
	log_admin("([M.ckey]/[M]) left the round from encounter '[name]' ([encounter.encounter_name]).")
	var/mob/dead/observer/ghost = M.ghostize(TRUE)
	if(ghost)
		to_chat(ghost, "<span class='notice'>You may join the round again as another role.</span>")
	qdel(M)

/// A member left the zone for the first time
/datum/encounter_scenario/proc/left_zone(var/mob/living/M)
	return

// -- Site pieces --

/// A site loaded into a scenario's zone. Not a vault, so the random vault pools never pick it.
/datum/map_element/encounter_site
	name = "encounter site"
	type_abbreviation = "ES"
	file_path = null

/// Spawn point for a scenario's ghost roles. Collected and deleted when the site loads.
/obj/effect/landmark/encounter_member
	name = "encounter_member"

/// The beacon that called for help. Anyone can use it to call the scenario's pickup.
/obj/machinery/encounter_beacon
	name = "distress beacon"
	desc = "A battered transmitter, still repeating its call for help. It can also hail whoever answers."
	icon = 'icons/obj/computer.dmi'
	icon_state = "comm"
	density = TRUE
	anchored = TRUE
	use_power = MACHINE_POWER_USE_NONE
	var/datum/encounter_scenario/scenario

/obj/machinery/encounter_beacon/Destroy()
	scenario = null
	return ..()

/obj/machinery/encounter_beacon/attack_hand(mob/user)
	if(!isliving(user) || user.incapacitated() || !Adjacent(user))
		return
	if(!scenario)
		to_chat(user, "<span class='notice'>The beacon hisses static. Nobody is listening.</span>")
		return
	if(alert(user, "Call [scenario.pickup_name] to collect anyone here?", "Distress beacon", "Call", "Cancel") != "Call")
		return
	if(!Adjacent(user) || user.incapacitated())
		return
	scenario.call_pickup(user)

// -- Recruiter --

/// Recruiter that can also keep antag-banned ghosts out
/datum/recruiter/encounter
	var/reject_antag_banned = FALSE

/datum/recruiter/encounter/check_observer(var/mob/dead/observer/O)
	// A ghost who signed up and then took another body is hard-deleted, leaving a null in currently_querying.
	// The base proc would runtime on it, and the recruiter would never report back.
	if(!O)
		return 0
	if(reject_antag_banned && isantagbanned(O))
		return 0
	return ..()

// -- Dynamic --

/// Rulesets run by encounter scenarios, never drafted on their own (weight 0 keeps them out of dynamic's pools)
/datum/dynamic_ruleset/midround/encounter
	weight = 0
	required_pop = list(0,0,0,0,0,0,0,0,0,0)
	required_enemies = list(0,0,0,0,0,0,0,0,0,0)
	var/datum/encounter_scenario/scenario

/datum/dynamic_ruleset/midround/encounter/execute()
	if(!scenario || !scenario.spawn_points.len)
		return FALSE
	scenario.begin_recruiting()
	return TRUE

/// Nobody signed up: give the threat back
/datum/dynamic_ruleset/midround/encounter/proc/refund()
	if(!mode)
		return
	mode.refund_midround_threat(cost)
	mode.threat_log += "[worldtime2text()]: Encounter [name] refunded [cost] (no volunteers)"
	mode.executed_rules -= src

#undef ENCOUNTER_SCENARIO_CHANCE
#undef ENCOUNTER_SCENARIO_TICK
#undef ENCOUNTER_PICKUP_DELAY
#undef ENCOUNTER_PICKUP_ANSWER_TIME
#undef ENCOUNTER_SITE_EDGE_BUFFER
#undef SCENARIO_WAITING
#undef SCENARIO_RECRUITING
#undef SCENARIO_ACTIVE
#undef SCENARIO_OVER
