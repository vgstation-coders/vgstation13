// What's in a mob's overlays or vis_contents adds its plane to the mob's own. An effect that's meant for one plane needs one that's
// relative to the mob's, or it's drawn on another plane, and some of those are hidden.
/datum/unit_test/effects_on_mobs/start()
	var/mob/living/carbon/human/standing = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/lying = allocate(/mob/living/carbon/human)
	lying.resting = TRUE
	lying.update_canmove()
	TEST_ASSERT_EQUAL(lying.plane, LYING_HUMAN_PLANE, "The lying human isn't on the plane for those")
	var/mob/living/simple_animal/hostile/humanoid/chef/chef = allocate(/mob/living/simple_animal/hostile/humanoid/chef)

	for(var/mob/living/M in list(standing, lying, chef))
		var/obj/effect/overlay/heal/sparkles = allocate(/obj/effect/overlay/heal, M)
		check_plane(sparkles, M, ABOVE_HUMAN_PLANE)

	TEST_ASSERT_EQUAL(chef.overlays.len, chef.visible_items.len, "The chef doesn't show everything he holds")
	for(var/held in chef.overlays)
		check_plane(held, chef, chef.plane)

	var/turf/dry = get_test_turf(1, 1)
	var/turf/wet = get_test_turf(2, 1)
	wet.ChangeTurf(/turf/unsimulated/beach/shallows)
	for(var/mob/living/M in list(standing, lying, chef))
		var/dry_overlays = M.overlays.len
		M.forceMove(wet)
		sleep(3) // The water comes a tick later
		TEST_ASSERT_EQUAL(M.overlays.len, dry_overlays + 1, "[M.type] has no water over it in the shallows")
		check_plane(M.overlays[M.overlays.len], M, M.plane)
		M.forceMove(dry)
		TEST_ASSERT_EQUAL(M.overlays.len, dry_overlays, "[M.type] still has water over it out of the shallows")

	// Objects share the turf's water, which has to stay under people, as they have their own
	var/wet_overlays = wet.overlays.len
	var/obj/item/tool/wrench/wrench = allocate(/obj/item/tool/wrench, dry)
	wrench.forceMove(wet)
	TEST_ASSERT_EQUAL(wet.overlays.len, wet_overlays + 1, "The wrench has no water over it in the shallows")
	check_plane(wet.overlays[wet.overlays.len], wet, OBJ_PLANE)

/datum/unit_test/effects_on_mobs/proc/check_plane(var/effect, var/atom/A, var/wanted)
	var/drawn_on = A.plane + effect:plane - FLOAT_PLANE
	if(drawn_on != wanted)
		var/mob/M = A
		TEST_FAIL("[effect:icon_state] on [A.type][ismob(M) && M.lying ? ", lying down" : ""], is drawn on plane [drawn_on - FLOAT_PLANE], not [wanted - FLOAT_PLANE]")
