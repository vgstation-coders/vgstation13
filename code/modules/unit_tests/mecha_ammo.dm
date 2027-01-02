/datum/unit_test/mecha_feed
	abstract_type = /datum/unit_test/mecha_feed

/datum/unit_test/mecha_feed/proc/armed_gygax(weapon_type)
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	M.occupant = allocate(/mob/living/carbon/human, M)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G = allocate(weapon_type, M)
	G.equip_cooldown = 0
	return G

/datum/unit_test/mecha_feed/proc/feed(obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G, casing_type, count)
	for(var/i in 1 to count)
		G.feed_insert(allocate(casing_type, get_test_centre()))

/// Also tracks them for cleanup, so they never fly anywhere.
/datum/unit_test/mecha_feed/proc/projectiles_on(turf/T, projectile_type)
	. = list()
	for(var/obj/item/projectile/P in T)
		allocated |= P
		if(P.type == projectile_type)
			. += P

/// A test pilot has no client, so this records what it is told.
/obj/mecha/combat/gygax/feed_test_listener
	var/list/heard = list()

/obj/mecha/combat/gygax/feed_test_listener/occupant_message(message, prevent_spam = FALSE)
	heard += message
	return ..()

/datum/unit_test/mecha_feed/proc/target_turf()
	return get_step(get_step(get_test_centre(), EAST), EAST)

/datum/unit_test/mecha_feed/only_on_feed_weapons/start()
	var/list/feed_weapons = list(
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot,
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg,
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack,
	)
	for(var/weapon_type in typesof(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic))
		var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G = weapon_type
		var/capacity = initial(G.feed_capacity)
		if((weapon_type in feed_weapons) && !capacity)
			TEST_FAIL("[weapon_type] has no special feed hopper.")
		if(!(weapon_type in feed_weapons) && capacity)
			TEST_FAIL("[weapon_type] has a special feed hopper of [capacity] rounds, but cannot fire from one.")

/datum/unit_test/mecha_feed/weapons_spawn_full/start()
	var/turf/T = get_test_centre()
	for(var/weapon_type in existing_typesof(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic))
		var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G = allocate(weapon_type, T)
		if(G.projectiles != G.max_projectiles)
			TEST_FAIL("[weapon_type] spawned with [G.projectiles] of its [G.max_projectiles] rounds.")
		if(G.feed_count || G.feed_type)
			TEST_FAIL("[weapon_type] spawned with rounds in its special feed.")

	for(var/mech_type in list(/obj/mecha/combat/gygax/dark, /obj/mecha/combat/marauder, /obj/mecha/combat/marauder/seraph))
		var/obj/mecha/M = allocate(mech_type, T)
		var/fitted = 0
		for(var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G in M.equipment)
			fitted++
			if(G.projectiles != G.max_projectiles)
				TEST_FAIL("[mech_type]'s [G.type] started with [G.projectiles] of its [G.max_projectiles] rounds.")
			if(isnull(G.get_equip_info()))
				TEST_FAIL("[mech_type]'s [G.type] has no cockpit readout.")
		if(!fitted)
			TEST_FAIL("[mech_type] has no ballistic weapons, so nothing was checked on it.")

/datum/unit_test/mecha_feed/random_weapon_is_loaded/start()
	var/turf/T = get_test_centre()
	for(var/i in 1 to MECHA_RANDOM_TEST_SAMPLES)
		allocate(/obj/item/mecha_parts/mecha_equipment/weapon/random_weapon, T)
		var/obj/item/mecha_parts/mecha_equipment/weapon/W = locate() in T
		if(!W)
			TEST_FAIL("The random weapon spawner left no weapon.")
			return
		var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G = W
		if(istype(G) && (G.projectiles != G.max_projectiles || G.feed_count))
			TEST_FAIL("The random weapon spawner made \a [G.type] with [G.projectiles] of [G.max_projectiles] rounds and [G.feed_count] in its special feed.")
		qdel(W)

/datum/unit_test/mecha_feed/power_rearm_unchanged/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot)
	var/obj/mecha/M = G.chassis
	feed(G, /obj/item/ammo_casing/shotgun/stunshell, 2)
	G.projectiles -= 3
	var/charge = M.get_charge()
	G.rearm()
	TEST_ASSERT_EQUAL(G.projectiles, G.max_projectiles, "The Scattershot's stock rounds after rearming")
	TEST_ASSERT_EQUAL(charge - M.get_charge(), 3 * G.projectile_energy_cost, "The charge three rearmed rounds cost")
	TEST_ASSERT_EQUAL(G.feed_count, 2, "The rounds in the special feed after rearming")

/datum/unit_test/mecha_feed/load_single_round/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, T)
	var/obj/item/ammo_casing/shotgun/stunshell/shell = allocate(/obj/item/ammo_casing/shotgun/stunshell, T)
	H.put_in_hands(shell)
	G.attackby(shell, H)
	TEST_ASSERT_EQUAL(G.feed_count, 1, "Rounds in the hopper after loading one shell by hand")
	TEST_ASSERT_EQUAL(G.feed_type, /obj/item/ammo_casing/shotgun/stunshell, "The kind of round in the hopper")
	if(!QDELETED(shell))
		TEST_FAIL("The loaded shell still exists. The hopper is meant to keep a count, not the casings.")
	if(H.is_holding_item(shell))
		TEST_FAIL("The loaded shell is still in the loader's hand.")
	if(G.contents.len)
		TEST_FAIL("The weapon holds [G.contents.len] objects after loading.")

/datum/unit_test/mecha_feed/load_from_boxes/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/shotgun = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, T)
	var/obj/item/weapon/storage/box/stunshells/shells = allocate(/obj/item/weapon/storage/box/stunshells, T)
	var/in_box = shells.contents.len
	TEST_ASSERT_EQUAL(shotgun.feed_insert(shells), in_box, "Shells loaded from a full box of stun shells")
	TEST_ASSERT_EQUAL(shotgun.feed_count, shotgun.feed_capacity, "Rounds in the Scattershot's hopper after one box")
	if(shells.contents.len)
		TEST_FAIL("[shells.contents.len] shells stayed in the box although the hopper took them.")
	var/obj/item/weapon/storage/box/stunshells/second = allocate(/obj/item/weapon/storage/box/stunshells, T)
	TEST_ASSERT_EQUAL(shotgun.feed_insert(second), 0, "Shells a full hopper took")
	TEST_ASSERT_EQUAL(second.contents.len, in_box, "Shells left in a box offered to a full hopper")

	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/autocannon = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg, T)
	var/obj/item/ammo_storage/box/b380auto/rubber/bullets = allocate(/obj/item/ammo_storage/box/b380auto/rubber, T)
	var/per_box = bullets.stored_ammo.len
	autocannon.feed_count = autocannon.feed_capacity - per_box + 1
	autocannon.feed_type = /obj/item/ammo_casing/c380auto/rubber
	TEST_ASSERT_EQUAL(autocannon.feed_insert(bullets), per_box - 1, "Bullets loaded into a hopper with room for all but one")
	TEST_ASSERT_EQUAL(autocannon.feed_count, autocannon.feed_capacity, "Rounds in the Ultra AC 2's hopper once full")
	TEST_ASSERT_EQUAL(bullets.stored_ammo.len, 1, "Bullets left in the box")

/datum/unit_test/mecha_feed/one_kind_at_a_time/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, T)

	var/obj/item/ammo_casing/c380auto/bullet = allocate(/obj/item/ammo_casing/c380auto, T)
	TEST_ASSERT_EQUAL(G.feed_insert(bullet), 0, "A .380 bullet loaded into the Scattershot")
	var/obj/item/ammo_casing/shotgun/flare/flare = allocate(/obj/item/ammo_casing/shotgun/flare, T)
	TEST_ASSERT_EQUAL(G.feed_insert(flare), 0, "A flare shell loaded into the Scattershot")
	var/obj/item/ammo_casing/shotgun/stunshell/spent = allocate(/obj/item/ammo_casing/shotgun/stunshell, T)
	QDEL_NULL(spent.BB)
	TEST_ASSERT_EQUAL(G.feed_insert(spent), 0, "A spent shell loaded into the Scattershot")
	if(QDELETED(bullet) || QDELETED(flare) || QDELETED(spent))
		TEST_FAIL("A refused round was used up.")

	feed(G, /obj/item/ammo_casing/shotgun/stunshell, 2)
	var/obj/item/ammo_casing/shotgun/buckshot/other = allocate(/obj/item/ammo_casing/shotgun/buckshot, T)
	TEST_ASSERT_EQUAL(G.feed_insert(other), 0, "A buckshot shell loaded on top of stun shells")
	TEST_ASSERT_EQUAL(G.feed_type, /obj/item/ammo_casing/shotgun/stunshell, "The kind of round in the hopper after a refused one")
	TEST_ASSERT_EQUAL(G.feed_count, 2, "Rounds in the hopper after a refused one")
	if(QDELETED(other))
		TEST_FAIL("The refused buckshot shell was used up.")

	G.unload_feed()
	TEST_ASSERT_EQUAL(G.feed_insert(other), 1, "A buckshot shell loaded after unloading the stun shells")
	TEST_ASSERT_EQUAL(G.feed_type, /obj/item/ammo_casing/shotgun/buckshot, "The kind of round in the hopper after the swap")

/datum/unit_test/mecha_feed/fires_hopper_first/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg)
	var/turf/T = get_turf(G.chassis)
	var/turf/target = target_turf()
	G.projectiles_per_shot = 1
	feed(G, /obj/item/ammo_casing/c380auto/rubber, 2)

	G.action(target)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/auto380/rubber)), 1, "Rubber bullets in flight after the first shot")
	TEST_ASSERT_EQUAL(G.feed_count, 1, "Rounds in the hopper after the first shot")
	TEST_ASSERT_EQUAL(G.projectiles, G.max_projectiles, "Stock rounds after a shot from the hopper")
	if(!findtext(G.get_equip_info(), "Feed: 1/[G.feed_capacity]"))
		TEST_FAIL("The cockpit readout does not show the hopper's count right after the shot: [G.get_equip_info()]")

	G.toggle_feed_held()
	G.action(target)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/weakbullet/mech)), 1, "Stock rounds in flight after a shot with the feed held")
	TEST_ASSERT_EQUAL(G.feed_count, 1, "Rounds in the hopper after a shot with the feed held")
	TEST_ASSERT_EQUAL(G.projectiles, G.max_projectiles - 1, "Stock rounds after a shot with the feed held")

	G.toggle_feed_held()
	G.projectiles = 0
	G.action(target)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/auto380/rubber)), 2, "Rubber bullets in flight after firing with no stock rounds left")
	TEST_ASSERT_EQUAL(G.feed_count, 0, "Rounds in the hopper after the last one was fired")
	TEST_ASSERT_NULL(G.feed_type, "The kind of round in an emptied hopper")

	G.projectiles = 1
	G.action(target)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/weakbullet/mech)), 2, "Stock rounds in flight once the hopper is empty")
	TEST_ASSERT_EQUAL(G.projectiles, 0, "Stock rounds after falling back to them")

	G.action(target)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/weakbullet/mech)), 2, "Stock rounds in flight after firing a weapon that is out of everything")

/datum/unit_test/mecha_feed/burst_crosses_over/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg)
	var/turf/T = get_turf(G.chassis)
	var/turf/target = target_turf()
	feed(G, /obj/item/ammo_casing/c380auto, 1)
	G.action(target)
	//The rest of the burst is on timers. Fire it by hand.
	G.fire_burst_round(target, target, G.projectiles_per_shot - 1)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/auto380)), 1, ".380 bullets fired by the burst")
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/weakbullet/mech)), 1, "Stock rounds fired by the burst")

/datum/unit_test/mecha_feed/scattershot_fires_shells/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot)
	var/turf/T = get_turf(G.chassis)
	for(var/shell_type in list(
		/obj/item/ammo_casing/shotgun,
		/obj/item/ammo_casing/shotgun/beanbag,
		/obj/item/ammo_casing/shotgun/stunshell,
		/obj/item/ammo_casing/shotgun/dart,
		/obj/item/ammo_casing/shotgun/fanshot,
		/obj/item/ammo_casing/shotgun/frag,
	))
		var/obj/item/ammo_casing/shell = shell_type
		var/round_type = initial(shell.projectile_type)
		feed(G, shell_type, 1)
		G.action(target_turf())
		if(!length(projectiles_on(T, round_type)))
			TEST_FAIL("The Scattershot loaded with \a [shell_type] did not fire \a [round_type].")
		for(var/obj/item/projectile/P in T)
			allocated -= P
			qdel(P)
	TEST_ASSERT_EQUAL(G.projectiles, G.max_projectiles, "Stock rounds after firing only from the hopper")

/datum/unit_test/mecha_feed/missile_rack_fires_rockets/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack)
	var/turf/T = get_turf(G.chassis)
	var/list/rockets = list(
		/obj/item/ammo_casing/rocket_rpg/lowyield = /obj/item/projectile/rocket/lowyield,
		/obj/item/ammo_casing/rocket_rpg/emp = /obj/item/projectile/rocket/blank/emp,
		/obj/item/ammo_casing/rocket_rpg/stun = /obj/item/projectile/rocket/blank/stun,
	)
	for(var/rocket_type in rockets)
		feed(G, rocket_type, 1)
		TEST_ASSERT_EQUAL(G.feed_count, 1, "[rocket_type] loaded into the missile rack")
		G.action(target_turf())
		if(!length(projectiles_on(T, rockets[rocket_type])))
			TEST_FAIL("The missile rack loaded with \a [rocket_type] did not fire \a [rockets[rocket_type]].")
		for(var/obj/item/projectile/P in T)
			allocated -= P
			qdel(P)
	TEST_ASSERT_EQUAL(G.projectiles, G.max_projectiles, "Stock missiles after firing only rockets")
	TEST_ASSERT_EQUAL(G.next_round_name(), G.stock_round_name, "What the missile rack fires next once the rockets are gone")

	var/obj/item/ammo_casing/rocket_rpg/nikita/guided = allocate(/obj/item/ammo_casing/rocket_rpg/nikita, T)
	TEST_ASSERT_EQUAL(G.feed_insert(guided), 0, "A guided missile, which needs its own launcher, loaded into the missile rack")

/datum/unit_test/mecha_feed/unload/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot)
	var/turf/T = get_turf(G.chassis)
	feed(G, /obj/item/ammo_casing/shotgun/stunshell, 5)
	G.toggle_feed_held()
	TEST_ASSERT_EQUAL(G.unload_feed(), 5, "Rounds the unload reported")
	var/live = 0
	for(var/obj/item/ammo_casing/shotgun/stunshell/shell in T)
		allocated |= shell
		if(shell.BB)
			live++
	TEST_ASSERT_EQUAL(live, 5, "Live stun shells on the floor under the exosuit")
	TEST_ASSERT_EQUAL(G.feed_count, 0, "Rounds in the hopper after unloading")
	TEST_ASSERT_NULL(G.feed_type, "The kind of round in an unloaded hopper")
	if(G.feed_held)
		TEST_FAIL("The feed is still held after its hopper was unloaded.")
	TEST_ASSERT_EQUAL(G.unload_feed(), 0, "Rounds unloaded from an empty hopper")

	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/loose = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg, T)
	feed(loose, /obj/item/ammo_casing/c380auto/rubber, 3)
	loose.attack_self(H)
	var/bullets = 0
	for(var/obj/item/ammo_casing/c380auto/rubber/bullet in T)
		allocated |= bullet
		bullets++
	TEST_ASSERT_EQUAL(bullets, 3, "Rubber bullets on the floor after unloading the loose Ultra AC 2")
	TEST_ASSERT_EQUAL(loose.feed_count, 0, "Rounds in the loose Ultra AC 2 after unloading")

/datum/unit_test/mecha_feed/destroyed_while_loaded/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg)
	var/obj/mecha/M = G.chassis
	var/turf/T = get_turf(M)
	var/turf/target = target_turf()
	feed(G, /obj/item/ammo_casing/c380auto/rubber, 6)
	G.action(target)
	var/fired = length(projectiles_on(T, /obj/item/projectile/bullet/auto380/rubber))
	if(!length(G.active_timers))
		TEST_FAIL("The burst scheduled no further round, so there was nothing pending when the weapon was destroyed.")
	qdel(G)
	G.fire_burst_round(target, target, G.projectiles_per_shot - 1)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/auto380/rubber)), fired, "Rubber bullets in flight after the weapon was destroyed mid-burst")
	if(G in M.equipment)
		TEST_FAIL("The destroyed weapon is still fitted.")
	for(var/obj/item/ammo_casing/casing in T)
		allocated |= casing
		TEST_FAIL("Destroying the loaded weapon left \a [casing] behind.")

	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/second = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, M)
	feed(second, /obj/item/ammo_casing/shotgun/stunshell, 4)
	second.action(target)
	var/mob/pilot = M.occupant
	M.occupant = null
	pilot.forceMove(T)
	qdel(M)
	if(second.chassis)
		TEST_FAIL("A loaded weapon still points at its destroyed exosuit.")
	qdel(second)

/datum/unit_test/mecha_feed/logs_name_the_round/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot)
	var/obj/mecha/M = G.chassis
	var/turf/T = get_turf(M)
	var/turf/target = target_turf()
	feed(G, /obj/item/ammo_casing/shotgun/stunshell, 1)
	G.action(target)
	var/list/entry = M.log[M.log.len]
	if(!findtext(entry["message"], "stun shell"))
		TEST_FAIL("The exosuit's log does not name the stun shell it fired: [entry["message"]]")
	G.action(target)
	entry = M.log[M.log.len]
	if(!findtext(entry["message"], G.stock_round_name))
		TEST_FAIL("The exosuit's log does not name the stock round it fired: [entry["message"]]")
	projectiles_on(T, null)

	if(!findtext(G.describe_shot("stun shell", /obj/item/ammo_casing/shotgun/stunshell), "stun shell"))
		TEST_FAIL("The admin and attack log text does not name the round: [G.describe_shot("stun shell", /obj/item/ammo_casing/shotgun/stunshell)]")

	var/list/descriptions = list(G.describe_shot(G.next_round_name(), G.next_round_type()))
	if(!findtext(descriptions[1], "[G.projectile]"))
		TEST_FAIL("The admin and attack log text does not give the stock round's type: [descriptions[1]]")
	for(var/shell_type in list(/obj/item/ammo_casing/shotgun/beanbag, /obj/item/ammo_casing/shotgun/fakebeanbag))
		feed(G, shell_type, 1)
		var/description = G.describe_shot(G.next_round_name(), G.next_round_type())
		if(!findtext(description, "beanbag shell"))
			TEST_FAIL("The admin and attack log text for [shell_type] does not name the round: [description]")
		if(description in descriptions)
			TEST_FAIL("[shell_type] is logged as \"[description]\", the same as another round.")
		descriptions += description
		G.feed_type = null
		G.feed_count = 0

	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/autocannon = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg, T)
	var/list/names = list()
	for(var/bullet_type in list(
		/obj/item/ammo_casing/c380auto,
		/obj/item/ammo_casing/c380auto/practice,
		/obj/item/ammo_casing/c380auto/rubber,
		/obj/item/ammo_casing/c380auto/pepperball,
	))
		feed(autocannon, bullet_type, 1)
		var/round_name = autocannon.feed_round_name()
		if(!round_name || (round_name in names))
			TEST_FAIL("[bullet_type] is logged as \"[round_name]\", which does not tell it apart.")
		names += round_name
		autocannon.feed_type = null
		autocannon.feed_count = 0
	TEST_ASSERT_EQUAL(names[3], ".380AUTO rubber bullet", "What a rubber .380 round is called")

/datum/unit_test/mecha_feed/loaded_through_the_exosuit/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/first = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, M)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/second = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, M)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/autocannon = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg, M)

	var/obj/item/ammo_casing/c380auto/rubber/bullet = allocate(/obj/item/ammo_casing/c380auto/rubber, T)
	H.put_in_hands(bullet)
	M.attackby(bullet, H)
	TEST_ASSERT_EQUAL(autocannon.feed_count, 1, "Rounds in the Ultra AC 2 after a .380 bullet was used on the exosuit")
	TEST_ASSERT_EQUAL(first.feed_count + second.feed_count, 0, "Rounds in the Scattershots after a .380 bullet was used on the exosuit")

	feed(first, /obj/item/ammo_casing/shotgun/stunshell, first.feed_capacity)
	var/obj/item/ammo_casing/shotgun/stunshell/shell = allocate(/obj/item/ammo_casing/shotgun/stunshell, T)
	H.put_in_hands(shell)
	M.attackby(shell, H)
	TEST_ASSERT_EQUAL(second.feed_count, 1, "Rounds in the second Scattershot after a shell was used on an exosuit whose first one is full")

	feed(second, /obj/item/ammo_casing/shotgun/stunshell, second.feed_capacity)
	var/health = M.health
	var/obj/item/ammo_casing/shotgun/stunshell/spare = allocate(/obj/item/ammo_casing/shotgun/stunshell, T)
	H.put_in_hands(spare)
	M.attackby(spare, H)
	if(QDELETED(spare) || !H.is_holding_item(spare))
		TEST_FAIL("A shell offered to an exosuit whose hoppers are full left the loader's hand.")
	TEST_ASSERT_EQUAL(M.health, health, "The exosuit's integrity after a shell it had no room for was used on it")

/datum/unit_test/mecha_feed/does_not_hit_the_firing_exosuit
	abstract_type = /datum/unit_test/mecha_feed/does_not_hit_the_firing_exosuit
	var/weapon_type
	var/casing_type

/datum/unit_test/mecha_feed/does_not_hit_the_firing_exosuit/scattershot
	weapon_type = /obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot
	casing_type = /obj/item/ammo_casing/shotgun/stunshell

/datum/unit_test/mecha_feed/does_not_hit_the_firing_exosuit/lmg
	weapon_type = /obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg
	casing_type = /obj/item/ammo_casing/c380auto

/datum/unit_test/mecha_feed/does_not_hit_the_firing_exosuit/missile_rack
	weapon_type = /obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack
	casing_type = /obj/item/ammo_casing/rocket_rpg/lowyield

/datum/unit_test/mecha_feed/does_not_hit_the_firing_exosuit/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G = armed_gygax(weapon_type)
	var/obj/mecha/M = G.chassis
	var/turf/T = get_turf(M)
	var/health = M.health
	feed(G, casing_type, 1)
	var/round_type = G.feed_projectile_type()
	G.action(target_turf())
	var/list/in_flight = projectiles_on(T, round_type)
	if(!in_flight.len)
		TEST_FAIL("[weapon_type] fired no [round_type] to follow.")
		return
	var/obj/item/projectile/P = in_flight[1]
	if(P.dist_x > P.dist_y)
		P.bresenham_step(P.dist_x, P.dist_y, P.dx, P.dy)
	else
		P.bresenham_step(P.dist_y, P.dist_x, P.dy, P.dx)
	if(QDELETED(P) || P.bumped)
		TEST_FAIL("\A [round_type] fired from [weapon_type] hit something on its first step out of the exosuit.")
	else if(P.loc == T)
		TEST_FAIL("\A [round_type] fired from [weapon_type] did not leave the exosuit's tile.")
	TEST_ASSERT_EQUAL(M.health, health, "The exosuit's integrity after firing \a [round_type]")

/datum/unit_test/mecha_feed/pilot_told_of_loading/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/gygax/feed_test_listener/M = allocate(/obj/mecha/combat/gygax/feed_test_listener, T)
	M.occupant = allocate(/mob/living/carbon/human, M)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, M)
	var/mob/living/carbon/human/loader = allocate(/mob/living/carbon/human, T)
	var/obj/item/ammo_casing/shotgun/stunshell/shell = allocate(/obj/item/ammo_casing/shotgun/stunshell, T)
	loader.put_in_hands(shell)
	M.attackby(shell, loader)
	TEST_ASSERT_EQUAL(G.feed_count, 1, "Rounds in the hopper after a bystander loaded one")
	TEST_ASSERT_EQUAL(M.heard.len, 1, "Messages the pilot got when a bystander loaded the hopper")
	if(!findtext(M.heard[1], G.feed_loaded_notice(loader, 1)))
		TEST_FAIL("The pilot was told \"[M.heard[1]]\" instead of who loaded what.")
	var/record = G.feed_loaded_record(loader, 1)
	if(!findtext(record, key_name(loader)) || !findtext(record, "[/obj/item/ammo_casing/shotgun/stunshell]"))
		TEST_FAIL("The attack log's record of the loading lacks the loader's key or the casing type: [record]")
	var/list/entry = M.log[M.log.len]
	if(!findtext(entry["message"], "stun shell"))
		TEST_FAIL("The exosuit's log does not record the loading: [entry["message"]]")
	if(findtext(entry["message"], "[loader]"))
		TEST_FAIL("The exosuit's log, which the pilot can read, names the loader: [entry["message"]]")
	var/notice = G.feed_loaded_notice(loader, 1)
	if(!findtext(notice, "[loader]") || !findtext(notice, "stun shell"))
		TEST_FAIL("The pilot's notice does not name the loader and the round: [notice]")
	loader.invisibility = INVISIBILITY_MAXIMUM
	notice = G.feed_loaded_notice(loader, 1)
	if(findtext(notice, "[loader]") || !findtext(notice, "Someone") || !findtext(notice, "stun shell"))
		TEST_FAIL("The pilot's notice for a loader they cannot see is wrong: [notice]")

/datum/unit_test/mecha_feed/locked_storage_stays_shut/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, T)
	var/obj/item/weapon/storage/box/stunshells/shells = allocate(/obj/item/weapon/storage/box/stunshells, T)
	var/in_box = shells.contents.len
	shells.storage_locked = TRUE
	TEST_ASSERT_EQUAL(G.feed_insert(shells), 0, "Shells loaded from a locked container")
	TEST_ASSERT_EQUAL(shells.contents.len, in_box, "Shells left in the locked container")

	var/obj/item/weapon/storage/lockbox/lockbox = allocate(/obj/item/weapon/storage/lockbox, T)
	new /obj/item/ammo_casing/shotgun/stunshell(lockbox)
	TEST_ASSERT_EQUAL(G.feed_insert(lockbox), 0, "Shells loaded from a locked lockbox")
	lockbox.locked = FALSE
	TEST_ASSERT_EQUAL(G.feed_insert(lockbox), 1, "Shells loaded from an unlocked lockbox")

	var/obj/item/weapon/storage/secure/briefcase/briefcase = allocate(/obj/item/weapon/storage/secure/briefcase, T)
	new /obj/item/ammo_casing/shotgun/stunshell(briefcase)
	TEST_ASSERT_EQUAL(G.feed_insert(briefcase), 0, "Shells loaded from a locked secure briefcase")
	briefcase.code_locked = FALSE
	TEST_ASSERT_EQUAL(G.feed_insert(briefcase), 1, "Shells loaded from an unlocked secure briefcase")

/datum/unit_test/mecha_feed/loads_past_an_armor_booster/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	var/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster/booster = allocate(/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster, M)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot, M)
	var/charge = M.get_charge()

	var/obj/item/ammo_casing/shotgun/stunshell/shell = allocate(/obj/item/ammo_casing/shotgun/stunshell, T)
	H.put_in_hands(shell)
	M.attackby(shell, H)
	TEST_ASSERT_EQUAL(G.feed_count, 1, "Rounds in the hopper after a shell was used on an exosuit with an armor booster fitted first")
	TEST_ASSERT_EQUAL(M.get_charge(), charge, "The exosuit's charge after a shell was loaded past its armor booster")

	M.attackby(allocate(/obj/item/weapon/storage/toolbox, T), H)
	TEST_ASSERT_EQUAL(M.get_charge(), charge - booster.energy_drain, "The exosuit's charge after its armor booster took a toolbox hit")

/datum/unit_test/mecha_feed/detached_mid_burst/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg)
	var/turf/T = get_turf(G.chassis)
	var/turf/target = target_turf()
	feed(G, /obj/item/ammo_casing/c380auto/rubber, 6)
	G.action(target)
	var/fired = length(projectiles_on(T, /obj/item/projectile/bullet/auto380/rubber))
	TEST_ASSERT_EQUAL(fired, 1, "Rubber bullets fired on the click")
	G.detach(T)
	G.fire_burst_round(target, target, G.projectiles_per_shot - 1)
	TEST_ASSERT_EQUAL(length(projectiles_on(T, /obj/item/projectile/bullet/auto380/rubber)), fired, "Rubber bullets in flight after the weapon was detached mid-burst")
	TEST_ASSERT_EQUAL(G.feed_count, 5, "Rounds left in the detached weapon's hopper")

/datum/unit_test/mecha_feed/every_accepted_round_fires/start()
	var/checked = 0
	for(var/weapon_type in list(
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot,
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg,
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack,
	))
		var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/G = allocate(weapon_type, get_test_centre())
		for(var/casing_type in typesof(/obj/item/ammo_casing))
			var/obj/item/ammo_casing/casing = casing_type
			if(!G.feed_calibers[initial(casing.caliber)] || !initial(casing.projectile_type))
				continue
			G.feed_type = casing_type
			G.feed_count = 1
			checked++
			if(!ispath(G.feed_projectile_type(), /obj/item/projectile))
				TEST_FAIL("[casing_type] fits [weapon_type] but makes no projectile: [G.feed_projectile_type()]")
			if(!G.feed_round_name())
				TEST_FAIL("[casing_type] fits [weapon_type] but has no name for the readout.")
		G.feed_type = null
		G.feed_count = 0
	if(!checked)
		TEST_FAIL("No casing fits any hopper, so nothing was checked.")

	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/S = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot)
	var/turf/T = get_turf(S.chassis)
	feed(S, /obj/item/ammo_casing/shotgun/stunshell, 2)
	S.toggle_feed_held()
	S.action(target_turf())
	TEST_ASSERT_EQUAL(S.feed_count, 2, "Rounds in a held hopper after a shot")
	TEST_ASSERT_EQUAL(S.projectiles, S.max_projectiles - 1, "Stock rounds left after a shot with the hopper held")
	S.toggle_feed_held()
	S.action(target_turf())
	TEST_ASSERT_EQUAL(S.feed_count, 1, "Rounds in the hopper after a shot once it was released")
	projectiles_on(T, null)

/datum/unit_test/mecha_feed/cockpit_links/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot/G = armed_gygax(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot)
	var/obj/mecha/M = G.chassis
	var/turf/T = get_turf(M)
	var/mob/living/carbon/human/bystander = allocate(/mob/living/carbon/human, T)
	var/list/hold = list("hold_feed" = "1")
	var/list/unload = list("unload_feed" = "1")

	usr = M.occupant
	G.Topic("", hold)
	G.Topic("", unload)
	usr = null
	TEST_ASSERT_EQUAL(G.feed_held, FALSE, "Whether an empty hopper can be held")
	if(findtext(G.get_equip_info(), "hold_feed") || findtext(G.get_equip_info(), "unload_feed"))
		TEST_FAIL("The readout of an empty hopper offers Hold or Unload: [G.get_equip_info()]")

	feed(G, /obj/item/ammo_casing/shotgun/stunshell, 3)
	if(!findtext(G.get_equip_info(), "hold_feed=1") || !findtext(G.get_equip_info(), "unload_feed=1"))
		TEST_FAIL("The readout of a loaded hopper lacks the Hold or Unload link: [G.get_equip_info()]")

	usr = bystander
	G.Topic("", hold)
	G.Topic("", unload)
	usr = null
	TEST_ASSERT_EQUAL(G.feed_held, FALSE, "Whether someone outside the exosuit can hold the hopper")
	TEST_ASSERT_EQUAL(G.feed_count, 3, "Rounds in the hopper after someone outside tried to unload it")

	usr = M.occupant
	G.Topic("", hold)
	usr = null
	TEST_ASSERT_EQUAL(G.feed_held, TRUE, "Whether the pilot's Hold link holds the hopper")
	if(!findtext(G.get_equip_info(), ">Use<"))
		TEST_FAIL("The readout of a held hopper does not offer Use: [G.get_equip_info()]")
	usr = M.occupant
	G.Topic("", hold)
	usr = null
	TEST_ASSERT_EQUAL(G.feed_held, FALSE, "Whether the pilot's Use link releases the hopper")

	usr = M.occupant
	G.Topic("", unload)
	usr = null
	TEST_ASSERT_EQUAL(G.feed_count, 0, "Rounds in the hopper after the pilot's Unload link")
	var/dropped = 0
	for(var/obj/item/ammo_casing/shotgun/stunshell/shell in T)
		allocated |= shell
		dropped++
	TEST_ASSERT_EQUAL(dropped, 3, "Stun shells dropped by the pilot's Unload link")
