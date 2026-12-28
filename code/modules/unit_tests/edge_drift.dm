// Something that reaches the edge of a vLevel in space appears at the opposite edge of another one.

/datum/unit_test/edge_drift
	abstract_type = /datum/unit_test/edge_drift
	var/list/transitions = list() // Every v_transition heard: list(atom, from_v, to_v, the vLevel it was on by then)

// The tests' own vLevels, made once and shared, in a channel of their own so that nothing drifts anywhere else. They
// are outside the test area, so everything put there must be allocate()d.
/datum/unit_test/edge_drift/proc/test_vlevels()
	var/global/list/made
	if(!made)
		made = list(map.addVLevel(40), map.addVLevel(50))
	accessable_v_levels["unit test"] = list()
	for(var/datum/virtual_z/vz in made)
		vz.movementJammed = FALSE
		vz.teleJammed = VZ_TELEPORTATION_ALLOWED
		vz.transitionLoops = FALSE
		vz.transition_crosswrap_v = null
		vz.transition_channel = "unit test"
		accessable_v_levels["unit test"]["[vz.id]"] = 10
	return made

/datum/unit_test/edge_drift/Destroy()
	accessable_v_levels -= "unit test"
	return ..()

// The last turf before the west edge, halfway up it
/datum/unit_test/edge_drift/proc/west_edge(datum/virtual_z/vz)
	return locate(vz.x_min + TRANSITIONEDGE + 1, vz.y_min + 20, vz.z())

/datum/unit_test/edge_drift/proc/listen(atom/movable/AM)
	AM.register_event(/event/v_transition, src, nameof(src::heard()))

/datum/unit_test/edge_drift/proc/heard(atom/movable/user, datum/virtual_z/to_v, datum/virtual_z/from_v)
	transitions += list(list(user, from_v, to_v, user.get_virtual_z()))

// Fails unless each of these heard exactly one v_transition, for this move, once it was over
/datum/unit_test/edge_drift/proc/check_transitions(list/listeners, datum/virtual_z/from_v, datum/virtual_z/to_v, situation)
	for(var/atom/movable/AM in listeners)
		var/times = 0
		for(var/list/transition in transitions)
			if(transition[1] != AM)
				continue
			times++
			TEST_ASSERT_EQUAL(transition[2], from_v, "[AM.type] was told it left the wrong vLevel [situation].")
			TEST_ASSERT_EQUAL(transition[3], to_v, "[AM.type] was told it reached the wrong vLevel [situation].")
			TEST_ASSERT_EQUAL(transition[4], to_v, "[AM.type] was told of the move before it was over [situation].")
		TEST_ASSERT_EQUAL(times, 1, "[AM.type] was told that it changed vLevel the wrong number of times [situation].")
	transitions = list()

// Drifting, teleporting and moving inside something each tell everything that moved, once
/datum/unit_test/edge_drift/transition_event/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/turf/start = west_edge(here)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, start)
	var/obj/item/weapon/storage/box/box = allocate(/obj/item/weapon/storage/box, H)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, box)
	var/list/listeners = list(H, box, pen)
	for(var/atom/movable/AM in listeners)
		listen(AM)

	H.Move(get_step(start, WEST), WEST)
	TEST_ASSERT_EQUAL(H.get_virtual_z(), elsewhere, "Someone who reached the edge of a vLevel didn't drift to the other one in its channel.")
	TEST_ASSERT_EQUAL(H.x, elsewhere.x_max - TRANSITIONEDGE - 2, "Someone who left by the west edge didn't appear at the east edge.")
	check_transitions(listeners, here, elsewhere, "after drifting")

	H.forceMove(start)
	check_transitions(listeners, elsewhere, here, "after forceMove()")
	H.Move(locate(elsewhere.x_min + 25, elsewhere.y_min + 25, elsewhere.z()))
	check_transitions(listeners, here, elsewhere, "after Move()")
	do_teleport(H, start)
	check_transitions(listeners, elsewhere, here, "after teleporting")
	H.Move(get_step(start, EAST), EAST)
	TEST_ASSERT_EQUAL(transitions.len, 0, "Someone was told that they changed vLevel after a step within one.")

// Where an edge leads: a crosswrap level with where it was left, or else back to the same vLevel if it loops
/datum/unit_test/edge_drift/destinations/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/turf/start = west_edge(here)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, start)

	here.transition_crosswrap_v = list(null, null, null, elsewhere.id)
	pen.Move(get_step(start, WEST), WEST)
	var/turf/expected = locate(elsewhere.x_max - TRANSITIONEDGE - 2, elsewhere.y_min + 20, elsewhere.z())
	TEST_ASSERT_EQUAL(pen.loc, expected, "Something that crossed to a set vLevel isn't level with where it left.")

	here.transitionLoops = TRUE
	here.transition_crosswrap_v = list(elsewhere.id, null, null, null)
	pen.forceMove(start)
	pen.Move(get_step(start, WEST), WEST)
	TEST_ASSERT_EQUAL(pen.get_virtual_z(), here, "Something left a vLevel that loops by an edge that isn't set to lead anywhere.")
	TEST_ASSERT_EQUAL(pen.x, here.x_max - TRANSITIONEDGE - 2, "Something that looped around a vLevel isn't at its opposite edge.")

	here.transitionLoops = FALSE
	here.transition_crosswrap_v = null
	accessable_v_levels["unit test"]["99999"] = 1000000 // No vLevel has this id
	pen.forceMove(start)
	pen.Move(get_step(start, WEST), WEST)
	TEST_ASSERT_EQUAL(pen.get_virtual_z(), elsewhere, "A vLevel that doesn't exist kept something from drifting to one that does.")

// What someone pulls comes along under the same rules as they do
/datum/unit_test/edge_drift/pulled/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/turf/start = west_edge(here)
	var/turf/behind = get_step(start, EAST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, start)
	var/obj/structure/closet/crate/crate = allocate(/obj/structure/closet/crate, behind)
	var/obj/item/weapon/disk/nuclear/disk = allocate(/obj/item/weapon/disk/nuclear, crate)

	H.start_pulling(crate)
	TEST_ASSERT_EQUAL(H.pulling, crate, "The crate isn't being pulled.")
	H.Move(get_step(start, WEST), WEST)
	TEST_ASSERT_EQUAL(H.get_virtual_z(), elsewhere, "Someone pulling a crate didn't drift.")
	TEST_ASSERT_EQUAL(crate.loc, H.loc, "A pulled crate didn't come along.")
	TEST_ASSERT_EQUAL(H.pulling, crate, "Someone let go of a crate by drifting.")
	TEST_ASSERT(QDELETED(disk), "The nuclear authentication disk left its vLevel in a pulled crate.")

	H.stop_pulling()
	H.forceMove(start)
	var/mob/living/carbon/monkey/locked = allocate(/mob/living/carbon/monkey, behind)
	locked.locked_to_v = here
	H.start_pulling(locked)
	TEST_ASSERT_EQUAL(H.pulling, locked, "The monkey isn't being pulled.")
	H.Move(get_step(start, WEST), WEST)
	TEST_ASSERT_EQUAL(H.get_virtual_z(), elsewhere, "Someone pulling a mob that can't leave the vLevel didn't drift.")
	TEST_ASSERT_EQUAL(locked.get_virtual_z(), here, "A mob that can't leave its vLevel was pulled off it.")

	locked.forceMove(start)
	here.transition_crosswrap_v = list(null, null, null, elsewhere.id)
	locked.Move(get_step(start, WEST), WEST)
	TEST_ASSERT_EQUAL(locked.get_virtual_z(), here, "A mob that can't leave its vLevel crossed to another.")

// Two people cuffed together drift together, and being teleported apart still breaks the cuffs
/datum/unit_test/edge_drift/mutual_cuffs/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	var/turf/start = west_edge(here)
	var/mob/living/carbon/human/first = allocate(/mob/living/carbon/human, start)
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human, get_step(start, EAST))
	var/obj/item/weapon/handcuffs/cuffs = allocate(/obj/item/weapon/handcuffs, start)
	cuffs.handle_mutual_cuff_event_logic(first, second, cuffs)
	TEST_ASSERT_EQUAL(first.mutual_handcuffed_to, second, "The two weren't cuffed together.")
	listen(first)
	listen(second)

	first.Move(get_step(start, WEST), WEST)
	TEST_ASSERT_EQUAL(first.get_virtual_z(), elsewhere, "Someone cuffed to someone else didn't drift.")
	TEST_ASSERT(!QDELETED(cuffs), "Drifting broke mutual cuffs.")
	TEST_ASSERT_EQUAL(second.loc, first.loc, "The one they're cuffed to didn't come along.")
	check_transitions(list(first, second), here, elsewhere, "after drifting cuffed together")

	do_teleport(first, start)
	TEST_ASSERT(QDELETED(cuffs), "Mutual cuffs stretched across vLevels.")
	TEST_ASSERT_NULL(second.mutual_handcuffed_to, "Someone is still cuffed to someone on another vLevel.")

// Taking mutual cuffs off leaves neither of the two listening to the other
/datum/unit_test/edge_drift/mutual_cuffs_removed/start()
	var/list/vlevels = test_vlevels()
	var/turf/start = west_edge(vlevels[1])
	var/mob/living/carbon/human/first = allocate(/mob/living/carbon/human, start)
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human, start)
	var/obj/item/weapon/handcuffs/cuffs = allocate(/obj/item/weapon/handcuffs, start)
	var/before = count_handlers(first) + count_handlers(second)
	cuffs.handle_mutual_cuff_event_logic(first, second, cuffs)
	TEST_ASSERT_EQUAL(count_handlers(first) + count_handlers(second), before + 2, "Cuffed mobs don't listen to each other's moves.")
	cuffs.remove_mutual_cuff_events(first)
	TEST_ASSERT_EQUAL(count_handlers(first) + count_handlers(second), before, "Mobs still listen to each other's moves after being uncuffed.")

/datum/unit_test/edge_drift/proc/count_handlers(mob/M)
	return length(M.registered_events?[/event/moved])
