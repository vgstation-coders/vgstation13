/datum/unit_test/mirror_reflection/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/obj/structure/mirror/mirror = allocate(/obj/structure/mirror, centre)
	mirror.pixel_y = 28
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human, beside)
	check_mirror(mirror, human, centre, beside)

/datum/unit_test/mirror_reflection/proc/check_mirror(obj/structure/mirror/mirror, mob/living/carbon/human/human, turf/centre, turf/beside)
	human.dir = NORTH
	human.forceMove(centre)

	TEST_ASSERT(human in mirror.reflected, "a mirror didn't reflect the human standing on its turf")
	if(!(mirror.reflection in mirror.vis_contents))
		TEST_FAIL("A mirror with a reflection doesn't show it.")
	var/obj/abstract/mirror_reflection/proxy/proxy = mirror.reflected[human]
	// Anything off the holder's plane escapes the alpha mask and draws over the wall.
	if(proxy.plane != FLOAT_PLANE)
		TEST_FAIL("A reflection is on plane [proxy.plane] instead of its mirror's plane.")
	var/stray = find_stray_plane(proxy.overlays) || find_stray_plane(proxy.underlays)
	if(stray)
		TEST_FAIL("A reflection has an overlay on plane [stray], which escapes the mirror's mask.")
	if(proxy.dir != SOUTH) // You see your face in a mirror on the north wall.
		TEST_FAIL("A human facing a mirror on the north wall is reflected facing [dir2text(proxy.dir)] instead of south.")

	// A mob that turns up without the turf's entered event is picked up by the next poll.
	var/mob/living/carbon/human/sneaky = allocate(/mob/living/carbon/human, beside)
	sneaky.loc = centre
	mirror.process()
	if(!(sneaky in mirror.reflected))
		TEST_FAIL("A mirror didn't pick up a human who arrived without entering its turf.")
	qdel(sneaky)

	// Other mobs may be standing on this turf, and the mirror reflects them too.
	var/others = length(mirror.reflected) - 1
	human.forceMove(beside)
	if(human in mirror.reflected)
		TEST_FAIL("A mirror kept reflecting a human who walked away.")
	if(!others && (mirror.reflection in mirror.vis_contents))
		TEST_FAIL("An empty reflection stayed on the mirror.")

	human.forceMove(centre)
	mirror.shatter(human)
	if(human in mirror.reflected)
		TEST_FAIL("A shattered mirror still reflects.")

/// Returns the first plane (as text) under these appearances that isn't FLOAT_PLANE, or null.
/datum/unit_test/mirror_reflection/proc/find_stray_plane(list/children)
	for(var/child in children)
		var/mutable_appearance/MA = new(child)
		if(MA.plane != FLOAT_PLANE)
			return "[MA.plane]"
		. = find_stray_plane(MA.overlays) || find_stray_plane(MA.underlays)
		if(.)
			return
