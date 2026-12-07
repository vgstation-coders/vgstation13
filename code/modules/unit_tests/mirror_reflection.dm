/datum/unit_test/mirror_reflection/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/beside = locate(101, 100, 1)
	var/obj/structure/mirror/mirror = new(centre)
	mirror.pixel_y = 28
	var/mob/living/carbon/human/human = new(beside)
	check_mirror(mirror, human, centre, beside)
	// Most tests use this turf, so nothing may be left on it, however the checks above ended.
	qdel(mirror)
	qdel(human)

/datum/unit_test/mirror_reflection/proc/check_mirror(obj/structure/mirror/mirror, mob/living/carbon/human/human, turf/centre, turf/beside)
	human.dir = NORTH
	human.forceMove(centre)

	if(!(human in mirror.reflected))
		fail("A mirror didn't reflect the human standing on its turf.")
		return
	if(!(mirror.reflection in mirror.vis_contents))
		fail("A mirror with a reflection doesn't show it.")
	var/obj/abstract/mirror_reflection/proxy/proxy = mirror.reflected[human]
	// Anything off the holder's plane escapes the alpha mask and draws over the wall.
	if(proxy.plane != FLOAT_PLANE)
		fail("A reflection is on plane [proxy.plane] instead of its mirror's plane.")
	var/stray = find_stray_plane(proxy.overlays) || find_stray_plane(proxy.underlays)
	if(stray)
		fail("A reflection has an overlay on plane [stray], which escapes the mirror's mask.")
	assert_eq(proxy.dir, SOUTH) // You see your face in a mirror on the north wall.

	// A mob that turns up without the turf's entered event is picked up by the next poll.
	var/mob/living/carbon/human/sneaky = new(beside)
	sneaky.loc = centre
	mirror.process()
	if(!(sneaky in mirror.reflected))
		fail("A mirror didn't pick up a human who arrived without entering its turf.")
	qdel(sneaky)

	// Earlier tests leave their mobs on this turf, and the mirror reflects them too.
	var/others = length(mirror.reflected) - 1
	human.forceMove(beside)
	if(human in mirror.reflected)
		fail("A mirror kept reflecting a human who walked away.")
	if(!others && (mirror.reflection in mirror.vis_contents))
		fail("An empty reflection stayed on the mirror.")

	human.forceMove(centre)
	mirror.shatter(human)
	if(human in mirror.reflected)
		fail("A shattered mirror still reflects.")

/// Returns the first plane (as text) under these appearances that isn't FLOAT_PLANE, or null.
/datum/unit_test/mirror_reflection/proc/find_stray_plane(list/children)
	for(var/child in children)
		var/mutable_appearance/MA = new(child)
		if(MA.plane != FLOAT_PLANE)
			return "[MA.plane]"
		. = find_stray_plane(MA.overlays) || find_stray_plane(MA.underlays)
		if(.)
			return
