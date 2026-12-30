// The hologram must keep the form-toggle verb and return to the pAI without dying, and only the pAI hologram is dexterous.

/datum/unit_test/pai_hologram
	abstract_type = /datum/unit_test/pai_hologram

/datum/unit_test/pai_hologram/proc/make_pai(turf/where)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai, card)
	card.setPersonality(pai)
	return pai

/datum/unit_test/pai_hologram/proc/count_verb(mob/M, verb_path)
	var/count = 0
	for(var/verb in M.verbs)
		if(verb == verb_path)
			count++
	return count

/datum/unit_test/pai_hologram/toggle_returns_without_death/start()
	var/mob/living/silicon/pai/pai = make_pai(get_test_centre())
	var/obj/item/device/paicard/card = pai.card
	var/obj/item/device/hologram_projector/projector = allocate(/obj/item/device/hologram_projector, get_test_centre())
	var/toggle_path = /obj/item/device/hologram_projector/proc/spawn_hologram
	var/return_path = /obj/item/device/hologram_projector/proc/return_to_pai

	projector.install_pai(card)
	TEST_ASSERT_NOTNULL(projector.holoperson, "The projector did not spawn a hologram.")
	TEST_ASSERT_EQUAL(count_verb(projector.holoperson, return_path), 1, "The hologram does not have exactly one Return to pAI verb.")
	TEST_ASSERT_EQUAL(count_verb(projector.holoperson, toggle_path), 0, "The hologram holds the pAI's Spawn Hologram verb.")
	TEST_ASSERT_EQUAL(count_verb(pai, toggle_path), 1, "The pAI does not have exactly one Spawn Hologram verb.")
	TEST_ASSERT_EQUAL(count_verb(pai, return_path), 0, "The pAI form holds the hologram's Return to pAI verb.")

	for(var/i in 1 to 3)
		var/mob/living/simple_animal/hologram/advanced/projector/holo = projector.holoperson
		TEST_ASSERT_NOTNULL(holo, "No hologram to toggle on pass [i].")
		TEST_ASSERT_EQUAL(count_verb(holo, return_path), 1, "The hologram does not have exactly one return verb on pass [i].")
		TEST_ASSERT_EQUAL(count_verb(holo, toggle_path), 0, "The hologram holds the spawn verb on pass [i].")
		usr = holo
		call(holo, return_path)()
		usr = null
		TEST_ASSERT(QDELETED(holo), "The hologram survived the toggle on pass [i].")
		TEST_ASSERT_NULL(projector.holoperson, "The projector kept the hologram on pass [i].")
		TEST_ASSERT(!QDELETED(pai), "Toggling out of the hologram killed the pAI on pass [i].")
		TEST_ASSERT_EQUAL(projector.integratedpai, card, "Toggling out of the hologram unslotted the card on pass [i].")
		TEST_ASSERT_EQUAL(count_verb(pai, toggle_path), 1, "Toggling duplicated the pAI's Spawn Hologram verb on pass [i].")
		TEST_ASSERT_EQUAL(count_verb(pai, return_path), 0, "Toggling left the return verb on the pAI on pass [i].")
		if(i < 3)
			projector.spawn_pai_hologram()
			TEST_ASSERT_NOTNULL(projector.holoperson, "The projector did not respawn the hologram on pass [i].")

/datum/unit_test/pai_hologram/hologram_dexterity/start()
	var/mob/living/silicon/pai/pai = make_pai(get_test_centre())
	var/obj/item/device/paicard/card = pai.card
	var/obj/item/device/hologram_projector/projector = allocate(/obj/item/device/hologram_projector, get_test_centre())
	projector.install_pai(card)
	TEST_ASSERT_NOTNULL(projector.holoperson, "The projector did not spawn a hologram.")

	TEST_ASSERT_EQUAL(projector.holoperson.dexterity_check(), TRUE, "The pAI hologram is not dexterous.")
	TEST_ASSERT_EQUAL(pai.dexterity_check(), TRUE, "The pAI form lost its dexterity.")
	var/mob/living/simple_animal/hologram/advanced/holodeck_holo = allocate(/mob/living/simple_animal/hologram/advanced, get_test_turf(0, 2))
	TEST_ASSERT_EQUAL(holodeck_holo.dexterity_check(), FALSE, "Dexterity was loosened for a holodeck hologram.")

/datum/unit_test/pai_hologram/ghost_hologram_not_dexterous/start()
	var/obj/item/device/hologram_projector/projector = allocate(/obj/item/device/hologram_projector, get_test_centre())
	var/mob/dead/observer/player = allocate(/mob/dead/observer, get_test_centre())
	projector.recruiter_recruited(player)
	TEST_ASSERT_NOTNULL(projector.holoperson, "The recruited observer did not become a hologram.")
	TEST_ASSERT_NULL(projector.integratedpai, "The test projector has a pAI card slotted.")
	TEST_ASSERT_EQUAL(projector.holoperson.dexterity_check(), FALSE, "A ghost-recruited hologram is dexterous.")
	TEST_ASSERT_EQUAL(count_verb(projector.holoperson, /obj/item/device/hologram_projector/proc/return_to_pai), 0, "A ghost-recruited hologram got the Return to pAI verb.")
	TEST_ASSERT_EQUAL(count_verb(projector.holoperson, /obj/item/device/hologram_projector/proc/spawn_hologram), 0, "A ghost-recruited hologram got the pAI Spawn Hologram verb.")

/datum/unit_test/pai_hologram/only_range_ends_hologram/start()
	var/mob/living/silicon/pai/pai = make_pai(get_test_centre())
	var/obj/item/device/hologram_projector/projector = allocate(/obj/item/device/hologram_projector, get_test_centre())
	projector.install_pai(pai.card)
	var/mob/living/simple_animal/hologram/advanced/projector/holo = projector.holoperson
	TEST_ASSERT_NOTNULL(holo, "The projector did not spawn a hologram.")
	holo.stop_automated_movement = TRUE

	// An AI looked at the area, and no camera covers it
	var/turf/T = get_turf(holo)
	cameranet.getCameraChunk(T.x, T.y, T.z)
	TEST_ASSERT_NOTNULL(T.obscured, "The hologram's turf is in view of a camera.")
	holo.Life()
	TEST_ASSERT_EQUAL(projector.holoperson, holo, "The hologram vanished out of the view of cameras.")

	projector.holo_range = 0
	holo.forceMove(get_step(T, NORTH))
	holo.Life()
	sleep(world.tick_lag)
	TEST_ASSERT_NULL(projector.holoperson, "The hologram survived out of the projector's range.")

/datum/unit_test/pai_hologram/stored_or_dropped_projector_keeps_hologram/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/owner = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/storage/backpack/bag = allocate(/obj/item/weapon/storage/backpack, T)
	owner.equip_to_slot(bag, slot_back)
	var/mob/living/silicon/pai/pai = make_pai(T)
	var/obj/item/device/hologram_projector/projector = allocate(/obj/item/device/hologram_projector, T)
	projector.install_pai(pai.card)
	var/mob/living/simple_animal/hologram/advanced/projector/holo = projector.holoperson
	TEST_ASSERT_NOTNULL(holo, "The projector did not spawn a hologram.")
	holo.stop_automated_movement = TRUE
	var/turf/holo_turf = get_test_turf(6, 4)
	holo.forceMove(holo_turf)

	// An AI looked at the area, and no camera covers it
	cameranet.getCameraChunk(holo_turf.x, holo_turf.y, holo_turf.z)
	TEST_ASSERT_NOTNULL(holo_turf.obscured, "The hologram's turf is in view of a camera.")

	owner.put_in_hands(projector)
	TEST_ASSERT(owner.is_holding_item(projector), "The owner isn't holding the projector.")
	owner.Stun(10)
	owner.Knockdown(10)
	TEST_ASSERT_EQUAL(projector.loc, T, "The stunned owner didn't drop the projector.")
	holo.Life()
	TEST_ASSERT_EQUAL(projector.holoperson, holo, "The hologram vanished when the owner was stunned.")

	owner.rejuvenate()
	owner.put_in_hands(projector)
	usr = owner
	bag.attackby(projector, owner)
	usr = null
	TEST_ASSERT_EQUAL(projector.loc, bag, "The projector wasn't put in the backpack.")
	holo.Life()
	TEST_ASSERT_EQUAL(projector.holoperson, holo, "The hologram vanished when the projector was put in a backpack.")

	// The range is still measured from whoever carries the backpack
	projector.holo_range = 3
	owner.forceMove(get_test_turf(3, 4))
	sleep(world.tick_lag)
	TEST_ASSERT_EQUAL(projector.holoperson, holo, "The hologram vanished in range of the projector in the backpack.")
	TEST_ASSERT_EQUAL(projector.ray.loc, owner.loc, "The ray didn't follow the owner.")
	owner.forceMove(get_test_turf(2, 4))
	sleep(world.tick_lag)
	TEST_ASSERT_NULL(projector.holoperson, "The hologram survived its owner leaving with the projector in the backpack.")

/datum/unit_test/pai_hologram/shuttle_move_keeps_hologram/start()
	var/turf/T = get_test_centre()
	var/mob/living/silicon/pai/pai = make_pai(T)
	var/obj/item/device/hologram_projector/projector = allocate(/obj/item/device/hologram_projector, T)
	projector.install_pai(pai.card)
	var/mob/living/simple_animal/hologram/advanced/projector/holo = projector.holoperson
	TEST_ASSERT_NOTNULL(holo, "The projector did not spawn a hologram.")
	holo.stop_automated_movement = TRUE
	projector.holo_range = 1
	var/turf/holo_turf = get_step(T, NORTH)
	holo.forceMove(holo_turf)

	// A shuttle moves them two tiles over, the projector first
	var/turf/landing = locate(T.x + 2, T.y, T.z)
	var/datum/shuttle_move/move = new(null, T, landing, 0)
	move.turfs[T] = landing
	move.turfs[holo_turf] = get_step(landing, NORTH)
	move.add_atom(projector, T)
	move.add_atom(holo, holo_turf)
	move.move_contents()
	sleep(world.tick_lag)
	TEST_ASSERT_EQUAL(projector.holoperson, holo, "The hologram vanished when a shuttle moved it and its projector.")
	TEST_ASSERT_EQUAL(projector.ray.loc, landing, "The ray isn't at the projector after a shuttle moved both.")

	projector.forceMove(T) // Moved without the hologram
	sleep(world.tick_lag)
	TEST_ASSERT_NULL(projector.holoperson, "The hologram survived its projector leaving without it.")
