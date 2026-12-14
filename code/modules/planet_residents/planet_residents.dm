// Planet residents: a neutral ghost role that settles on one of the round's procgen planets.
// Every resident goes to the same planet, picked at random the first time someone settles,
// and spawns in a themed camp that is placed on that planet at the same time.

/// Residents allowed alive at once, on every map
#define PLANET_RESIDENT_MAX 5
/// Players needed before residents are allowed, unless the map says otherwise (see /datum/map/var/planet_residents_ignore_population)
#define PLANET_RESIDENT_MIN_PLAYERS 15
/// Random camp sites tried per planet
#define CAMP_SEARCH_ATTEMPTS 300
/// Sites tried with the strict rules (open surface only, extra spacing) before relaxing them
#define CAMP_STRICT_ATTEMPTS 200
/// Gap kept between the camp and existing ruins, in tiles
#define CAMP_RUIN_SEPARATION 8
/// Gap kept between the camp and shuttle landing zones, in tiles
#define CAMP_LANDING_SEPARATION 10

var/datum/planet_resident_controller/planet_residents = new

/datum/planet_resident_controller
	/// The planet every resident settles on this round
	var/datum/planet_type/home_planet
	/// Theme matching the home planet
	var/datum/planet_resident_theme/theme
	/// Turfs residents spawn on, taken from the camp's landmarks
	var/list/turf/spawn_points = list()
	/// Middle of the camp, used if the camp had no landmarks
	var/turf/camp_center
	/// Every resident body spawned this round, dead or alive. Deleted bodies drop out.
	var/list/mob/living/residents = list()
	/// ckey => world.time that player last died as a resident or left a living one.
	/// Kept here and not on the client, so reconnecting doesn't reset the respawn cooldown.
	var/list/left_resident_at = list()
	/// Set while a camp is being loaded, so two ghosts can't settle two planets at once
	var/placing_camp = FALSE
	/// planet_type path => theme instance
	var/list/themes_by_planet
	/// What planet generation scatters on open ground, and the overlays planet turfs draw. A camp may be placed over these, but over no other objects.
	/// Alien nests are left out: their eggs, resin and weeds can come from player aliens too.
	var/list/camp_scenery_types = list(
		/obj/structure/flora,
		/obj/structure/geyser,
		/obj/structure/sealedgeyser,
		/obj/structure/acid_puddle,
		/obj/structure/grille/broken,
		/obj/item/weapon/shard,
		/obj/effect/glowshroom,
		/obj/effect/decal/warning_stripes/pathmarkers,
		/obj/effect/edge_overlay,
		/obj/effect/overlay/water_turf,
	)
	/// What the map loader leaves in place when it loads over a tile (see /dmm_suite/proc/parse_grid()), so these never block a camp
	var/list/camp_loader_kept_types = list(
		/mob/dead/observer,
		/mob/dview,
		/atom/movable/lighting_overlay,
		/atom/movable/border_dummy,
	)

/datum/planet_resident_controller/proc/get_theme(var/datum/planet_type/P)
	if(!themes_by_planet)
		themes_by_planet = list()
		for(var/theme_type in subtypesof(/datum/planet_resident_theme))
			var/datum/planet_resident_theme/T = new theme_type
			if(T.planet_type)
				themes_by_planet[T.planet_type] = T
	return themes_by_planet[P.type]

/// Finished, scanner-visible planets that have a resident theme
/datum/planet_resident_controller/proc/get_eligible_planets()
	. = list()
	for(var/datum/planet_type/P in SSmapping.planets)
		if(P.hidden || !P.v)
			continue
		if(SSmapping.generating && SSmapping.current_planet == P)
			continue
		if(!get_theme(P))
			continue
		. += P

/datum/planet_resident_controller/proc/home_is_valid()
	if(!home_planet || !theme)
		return FALSE
	if(!(home_planet in SSmapping.planets) || !home_planet.v)
		return FALSE
	return (spawn_points.len || camp_center)

/// Returns why nobody can settle right now, or null if they can
/datum/planet_resident_controller/proc/unavailable_reason()
	if(!config.respawn_as_planet_resident)
		return "Respawning as a planet resident is disabled."
	if(!world.has_round_started())
		return "The game has not started yet."
	if(living_resident_count() >= PLANET_RESIDENT_MAX)
		return "[PLANET_RESIDENT_MAX] residents are already alive. Try again when one of them dies."
	if(!map.planet_residents_ignore_population && clients.len < PLANET_RESIDENT_MIN_PLAYERS)
		return "At least [PLANET_RESIDENT_MIN_PLAYERS] players need to be connected before anyone can settle on a planet."
	if(!home_is_valid())
		var/list/candidates = get_eligible_planets()
		if(!candidates.len)
			return "There are no explored planets to settle on yet."
	return null

/// Living residents that still belong to a player. Ghosting out of a living body clears its key, so that body frees its place.
/// Disconnected (SSD) residents keep their key and their place, since they can come back to it.
/datum/planet_resident_controller/proc/living_resident_count()
	. = 0
	for(var/mob/living/M in residents)
		if(M.stat != DEAD && M.key)
			.++

/datum/planet_resident_controller/proc/resident_destroyed(datum/thing)
	residents -= thing

/datum/planet_resident_controller/proc/resident_died(mob/user, body_destroyed)
	if(user.key)
		left_resident_at[ckey(user.key)] = world.time

/// Also called on disconnect, which is harmless: that player's next death or ghosting overwrites the time
/datum/planet_resident_controller/proc/resident_logged_out(mob/user)
	if(user.stat != DEAD && user.mind?.key)
		left_resident_at[ckey(user.mind.key)] = world.time

/// Deciseconds this player still has to wait before settling again. Mouse and MoMMI deaths count too.
/datum/planet_resident_controller/proc/respawn_wait(var/client/C)
	var/cooldown = mouse_respawn_time * 600
	. = 0
	if(C.time_died_as_mouse)
		. = cooldown - (world.time - C.time_died_as_mouse)
	var/left_at = left_resident_at[C.ckey]
	if(left_at)
		. = max(., cooldown - (world.time - left_at))

/datum/planet_resident_controller/proc/become_resident(var/mob/dead/observer/O)
	if(!O?.client)
		return
	var/wait = respawn_wait(O.client)
	if(wait > 0)
		to_chat(O, "<span class='warning'>You may only spawn again as this role more than [mouse_respawn_time] minutes after your death. You have [time2text(wait, "mm:ss")] left.</span>")
		return
	var/reason = unavailable_reason()
	if(reason)
		to_chat(O, "<span class='warning'>[reason]</span>")
		return

	var/question = "Are you sure you want to settle on a planet?"
	if(home_is_valid())
		question = "Are you sure you want to join the [theme.role_name]s of [home_planet.planet_name]?"
	if(alert(O, question, "Become Planet Resident", "Yes", "No") != "Yes")
		return
	if(!O?.client || !O.key)
		return

	// Things may have changed while the alert was open
	reason = unavailable_reason()
	if(reason)
		to_chat(O, "<span class='warning'>[reason]</span>")
		return
	if(placing_camp)
		to_chat(O, "<span class='warning'>Someone else is settling a planet right now. Try again in a moment.</span>")
		return
	if(!home_is_valid())
		placing_camp = TRUE
		var/settled = settle_new_home()
		placing_camp = FALSE
		if(!settled)
			to_chat(O, "<span class='warning'>There's nowhere safe to settle on the explored planets right now.</span>")
			return
	if(!O?.client || !O.key)
		return

	spawn_resident(O)

/// Picks a planet and places the camp on it. Tries every eligible planet in random order.
/datum/planet_resident_controller/proc/settle_new_home()
	home_planet = null
	theme = null
	spawn_points = list()
	camp_center = null
	for(var/datum/planet_type/P in shuffle(get_eligible_planets()))
		var/datum/planet_resident_theme/T = get_theme(P)
		if(place_camp(P, T))
			home_planet = P
			theme = T
			log_admin("Planet residents settled on [P.planet_name] ([P.name]), camp placed at [camp_center ? "[camp_center.x],[camp_center.y],[camp_center.z]" : "an unknown location"].")
			message_admins("Planet residents settled on [P.planet_name] ([P.name]). [formatJumpTo(camp_center)]")
			return TRUE
	return FALSE

/datum/planet_resident_controller/proc/place_camp(var/datum/planet_type/P, var/datum/planet_resident_theme/T)
	var/datum/virtual_z/vz = P.v
	if(!vz || !T?.camp_type)
		return FALSE
	var/datum/map_element/resident_camp/camp = new T.camp_type
	camp.assign_dimensions()
	var/turf/origin = find_camp_site(vz, camp.width, camp.height)
	if(!origin)
		return FALSE
	var/list/spawned = camp.load(origin.x - 1, origin.y - 1, vz.z(), 0, TRUE)
	if(!islist(spawned) || !spawned.len)
		return FALSE
	vz.placed_ruins += list(list(origin.x, origin.y, camp.width, camp.height))
	vz.post_process_ruin_turfs(camp, spawned)
	camp_center = locate(origin.x + round(camp.width / 2), origin.y + round(camp.height / 2), vz.z())
	finish_camp(P, T, vz, spawned)
	return TRUE

/// Tidies up a freshly loaded camp: spawn points, area names, weather and daylight
/datum/planet_resident_controller/proc/finish_camp(var/datum/planet_type/P, var/datum/planet_resident_theme/T, var/datum/virtual_z/vz, var/list/spawned)
	var/datum/climate/C = SSweather.get_climate(vz)
	var/list/turf/newly_lit = list()
	for(var/atom/A in spawned)
		if(isturf(A))
			var/turf/camp_turf = A
			camp_turf.planet = P
			// Adds the camp's outdoor turfs and drops the ones now under a roof
			C?.register_weather_turf(camp_turf)
			if(isopensurface(camp_turf.loc))
				// Relit even if it was already a daylight turf: replacing a turf destroys its light, and the cycle may not refresh it for half an hour
				if(IsEven(camp_turf.x) && IsEven(camp_turf.y))
					if(!(camp_turf in vz.daynight_turfs))
						vz.daynight_turfs += camp_turf
					newly_lit += camp_turf
			else if(camp_turf in vz.daynight_turfs)
				vz.daynight_turfs -= camp_turf
				camp_turf.set_light(0, 0)
		else if(istype(A, /obj/effect/landmark/planet_resident))
			spawn_points += get_turf(A)
			qdel(A)
		else if(istype(A, /area/ruin/resident_camp))
			var/area/camp_area = A
			camp_area.name = T.camp_name
		else if(istype(A, /area/exposed_ruin/resident_camp))
			var/area/camp_grounds = A
			camp_grounds.name = "[T.camp_name] grounds"
	if(newly_lit.len)
		SSDayNight.update_turf_lighting(newly_lit, vz)

/// Looks for a spot for the camp: clear of ruins, landing zones, players and docked shuttles.
/// The first attempts also insist on open surface (no caves, rock, water or lava).
/datum/planet_resident_controller/proc/find_camp_site(var/datum/virtual_z/vz, var/width, var/height)
	var/padding = RUIN_PLACEMENT_PADDING + TRANSITIONEDGE
	var/x_low = vz.x_min + padding
	var/x_high = vz.x_max - width - padding
	var/y_low = vz.y_min + padding
	var/y_high = vz.y_max - height - padding
	if(x_high < x_low || y_high < y_low)
		return null
	for(var/attempt = 1 to CAMP_SEARCH_ATTEMPTS)
		var/turf/origin = locate(rand(x_low, x_high), rand(y_low, y_high), vz.z())
		if(camp_site_valid(vz, origin, width, height, attempt <= CAMP_STRICT_ATTEMPTS))
			return origin
	return null

/datum/planet_resident_controller/proc/camp_site_valid(var/datum/virtual_z/vz, var/turf/origin, var/width, var/height, var/strict)
	if(!origin)
		return FALSE
	var/x_max = origin.x + width - 1
	var/y_max = origin.y + height - 1

	var/ruin_gap = strict ? CAMP_RUIN_SEPARATION : 2
	for(var/list/placed in vz.placed_ruins)
		if(rects_overlap(origin.x - ruin_gap, origin.y - ruin_gap, x_max + ruin_gap, y_max + ruin_gap, placed[1], placed[2], placed[1] + placed[3], placed[2] + placed[4]))
			return FALSE

	for(var/shuttle in vz.shuttle_landing_zones)
		var/datum/landing_zone/LZ = vz.shuttle_landing_zones[shuttle]
		if(!LZ)
			continue
		if(rects_overlap(origin.x - CAMP_LANDING_SEPARATION, origin.y - CAMP_LANDING_SEPARATION, x_max + CAMP_LANDING_SEPARATION, y_max + CAMP_LANDING_SEPARATION, LZ.min_x, LZ.min_y, LZ.max_x, LZ.max_y))
			return FALSE

	// Loading the camp deletes everything in its footprint, so nobody (and nothing important) may be standing in it
	for(var/turf/T in block(origin, locate(x_max, y_max, origin.z)))
		if(T.turf_flags & NO_RUINS)
			return FALSE
		var/area/A = T.loc
		if(!istype(A, /area/planet))
			return FALSE
		if(strict && (istype(A, /area/planet/cave) || T.density || istype(T, /turf/unsimulated/mineral)))
			return FALSE
		for(var/atom/movable/AM in T)
			if(!camp_may_delete(AM))
				return FALSE
	return TRUE

/// Whether placing a camp may delete this. Only the planet's own scenery and wildlife may go.
/// Anything else (dropped items, crates, built structures, mechs) belongs to someone, and so does anything with a player in it.
/datum/planet_resident_controller/proc/camp_may_delete(var/atom/movable/AM)
	if(is_type_in_list(AM, camp_loader_kept_types))
		return TRUE
	// isobj() is also true for plain /atom/movables
	if(isobj(AM) && !is_type_in_list(AM, camp_scenery_types))
		return FALSE
	if(ismob(AM) && is_player_mob(AM))
		return FALSE
	if(AM.contents.len)
		for(var/mob/M in get_contents_in_object(AM, /mob))
			if(is_player_mob(M))
				return FALSE
	return TRUE

/// Someone who is or was played. Ghosts don't count: the map loader leaves them alone.
/datum/planet_resident_controller/proc/is_player_mob(var/mob/M)
	return !isobserver(M) && (M.mind || M.client)

/proc/rects_overlap(ax1, ay1, ax2, ay2, bx1, by1, bx2, by2)
	return !(ax2 < bx1 || ax1 > bx2 || ay2 < by1 || ay1 > by2)

/datum/planet_resident_controller/proc/pick_spawn_turf()
	var/list/turf/free_points = list()
	for(var/turf/T in spawn_points)
		if(!(locate(/mob/living) in T))
			free_points += T
	if(free_points.len)
		return pick(free_points)
	if(spawn_points.len)
		return pick(spawn_points)
	return camp_center

/datum/planet_resident_controller/proc/spawn_resident(var/mob/dead/observer/O)
	var/turf/spawn_turf = pick_spawn_turf()
	if(!spawn_turf)
		to_chat(O, "<span class='warning'>There's nowhere safe to settle on the explored planets right now.</span>")
		return

	var/mob/living/carbon/human/H = new(spawn_turf)
	H.set_species(theme.species)
	H.setGender(pick(MALE, FEMALE))
	H.randomise_appearance_for(H.gender)
	H.fully_replace_character_name(null, theme.make_name(H))
	H.dna.ResetUIFrom(H)
	H.dna.ResetSE()
	theme.apply_languages(H)
	H.faction = home_planet.mob_faction

	var/datum/outfit/outfit = new theme.outfit_type
	outfit.equip(H)
	H.regenerate_icons()

	H.key = O.key
	residents += H
	H.register_event(/event/destroyed, src, nameof(src::resident_destroyed()))
	H.register_event(/event/death, src, nameof(src::resident_died()))
	H.register_event(/event/logout, src, nameof(src::resident_logged_out()))

	log_admin("([H.ckey]/[H]) became a [theme.role_name] on [home_planet.planet_name] as a ghost.")
	to_chat(H, "<B>You are a [theme.role_name] of [home_planet.planet_name].</B>")
	to_chat(H, "<b>[theme.intro]</b>")
	to_chat(H, "<b>The wildlife of [home_planet.planet_name] knows you and leaves you alone. The things that lurk in its ruins, and anything that comes down from the sky, do not.</b>")
	if(!theme.knows_common())
		to_chat(H, "<b>You don't speak Galactic Common, the language most visitors use. You'll have to get your point across some other way.</b>")
	to_chat(H, "<b>You are <u>not</u> an antagonist. You're free to trade with, guide, avoid or stand against the crew and any explorers who land here, and to defend yourself and your home, but don't attack people on sight. Ask admins via adminhelp if you're not sure.</b>")
	H.mind?.store_memory("You are a [theme.role_name] of [home_planet.planet_name]. Your home is the [theme.camp_name].", category = MIND_MEMORY_GENERAL, forced = TRUE)
	return H

#undef PLANET_RESIDENT_MAX
#undef PLANET_RESIDENT_MIN_PLAYERS
#undef CAMP_SEARCH_ATTEMPTS
#undef CAMP_STRICT_ATTEMPTS
#undef CAMP_RUIN_SEPARATION
#undef CAMP_LANDING_SEPARATION
