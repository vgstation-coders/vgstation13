// Shared objects for planet ruins: rarity-tiered loot spawners, ambush triggers and loot holders.
// Ruin-specific subtypes live next to their ruin definitions (lava_ruin.dm, xeno_ruin.dm, ...).

// Loot spawners split by rarity. A ruin subtypes the tier it wants and fills in to_spawn,
// so it can always hand out something useful while hiding a jackpot most visitors never see.
/obj/abstract/map/spawner/ruin
	name = "ruin loot spawner"
	icon_state = "loot"
	// If set, each item spawns wrapped in a parcel with this name and description, so nobody knows what they got until they open it.
	var/wrap_name
	var/wrap_desc

/obj/abstract/map/spawner/ruin/CreateItem(new_item_type)
	var/obj/spawned = ..()
	if(!wrap_name || !istype(spawned, /obj/item))
		return spawned
	var/obj/item/I = spawned
	var/obj/item/delivery/parcel = new(loc, null, I.w_class)
	parcel.name = wrap_name
	if(wrap_desc)
		parcel.desc = wrap_desc
	parcel.pixel_x = I.pixel_x
	parcel.pixel_y = I.pixel_y
	I.pixel_x = 0
	I.pixel_y = 0
	I.forceMove(parcel)
	return parcel

/obj/abstract/map/spawner/ruin/common
	name = "common ruin loot spawner"
	chance = 100

/obj/abstract/map/spawner/ruin/uncommon
	name = "uncommon ruin loot spawner"
	icon_state = "maint"
	chance = 40

/obj/abstract/map/spawner/ruin/rare
	name = "rare ruin loot spawner"
	icon_state = "safe"
	chance = 12

/obj/abstract/map/spawner/ruin/very_rare
	name = "very rare ruin loot spawner"
	icon_state = "space_weapons"
	chance = 3

// range() leaves out invisible objects such as triggers and marker effects, so look through the turfs instead.
/proc/ruin_find_in_range(path, dist, atom/center)
	. = list()
	for(var/turf/T in range(dist, center))
		for(var/atom/movable/A in T)
			if(istype(A, path))
				. += A

// Invisible trigger. The first person to step on it wakes the ruin's guardians on the free tiles around them.
/obj/effect/trap/ruin_ambush
	name = "ruin ambush trigger"
	var/mob_type = /mob/living/simple_animal/hostile/necro/skeleton
	var/amount = 2
	var/msg

/obj/effect/trap/ruin_ambush/activate(atom/movable/AM)
	if(msg)
		to_chat(AM, msg)
	var/list/spots = list()
	for(var/direction in alldirs)
		var/turf/T = get_step(AM, direction)
		if(!T || T.density)
			continue
		var/blocked = FALSE
		for(var/atom/movable/A in T)
			if(A.density)
				blocked = TRUE
				break
		if(!blocked)
			spots += T
	for(var/i = 1; i <= amount && spots.len; i++)
		new mob_type(pick_n_take(spots))

// A cocoon that wraps up whatever was mapped onto its tile. Cutting it open spills it all out again.
/obj/effect/spider/cocoon/ruin

/obj/effect/spider/cocoon/ruin/spawned_by_map_element(datum/map_element/ME, list/objects)
	..()
	for(var/obj/item/I in loc)
		I.forceMove(src)
	for(var/mob/living/M in loc)
		// Landmark corpses are only lethally hurt at this point; they die on their first Life() tick.
		if(M.isDead() || M.iscorpse)
			M.forceMove(src)

// A false sandstone wall that starts closed. Click it to slide it open.
/obj/structure/falsewall/sandstone/closed
	icon_state = "sandstone0"
	density = 1
	opacity = 1

// One-time flavour text, shown to each player the first time they step on the tile.
// With shared set, every narration of that type remembers who has seen it, so a ring of them
// around something speaks once instead of once per tile.
var/list/ruin_narration_seen = list()

/obj/effect/narration/ruin
	name = "ruin narration"
	var/shared = FALSE

/obj/effect/narration/ruin/New()
	..()
	if(shared)
		if(!ruin_narration_seen[type])
			ruin_narration_seen[type] = list()
		saw_ckeys = ruin_narration_seen[type]

// Matching sets of gear, so a rare roll never hands out half a hardsuit.
/obj/abstract/spawn_all/ruin_atmos_rig
	to_spawn = list(
		/obj/item/clothing/suit/space/rig/atmos,
		/obj/item/clothing/head/helmet/space/rig/atmos,
	)

/obj/abstract/spawn_all/ruin_mining_rig
	to_spawn = list(
		/obj/item/clothing/suit/space/rig/mining,
		/obj/item/clothing/head/helmet/space/rig/mining,
	)

/obj/abstract/spawn_all/ruin_grey_rig
	to_spawn = list(
		/obj/item/clothing/suit/space/rig/grey/researcher,
		/obj/item/clothing/head/helmet/space/rig/grey/researcher,
	)

/obj/abstract/spawn_all/ruin_grey_spacesuit
	to_spawn = list(
		/obj/item/clothing/suit/space/grey,
		/obj/item/clothing/head/helmet/space/grey,
	)

/obj/abstract/spawn_all/ruin_pharaoh
	to_spawn = list(
		/obj/item/clothing/head/pharaoh,
		/obj/item/clothing/suit/wizrobe/pharaoh,
	)

/obj/abstract/spawn_all/ruin_rad_suit
	to_spawn = list(
		/obj/item/clothing/suit/radiation,
		/obj/item/clothing/head/radiation,
	)
