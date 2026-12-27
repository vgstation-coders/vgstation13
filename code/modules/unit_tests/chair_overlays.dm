// The overlays a chair puts on when someone is buckled in must be in front of them, below the lighting, and in the chair's icon,
// whichever way the chair faces and whichever way it faced when it was made.
/datum/unit_test/chair_overlays/start()
	var/list/chair_types = typesof(/obj/structure/bed/chair) - typesof(/obj/structure/bed/chair/vehicle)
	for(var/chair_type in chair_types)
		for(var/made_dir in list(SOUTH, NORTH))
			_preloader.setup(list("dir" = made_dir), chair_type) // As the map loader does it
			var/obj/structure/bed/chair/chair = allocate(chair_type)
			if(!chair.buckle_overlay)
				qdel(chair)
				break
			var/overlays_when_empty = chair.overlays.len
			var/mob/living/carbon/human/sitter = allocate(/mob/living/carbon/human)
			chair.lock_atom(sitter, chair.mob_lock_type)
			check_overlay(chair, made_dir)
			if(istype(chair, /obj/structure/bed/chair/wood/throne))
				chair.cultify() // Into a skull throne, under whoever sits in it
				TEST_ASSERT_EQUAL(chair.buckle_overlay.icon_state, "[chair.icon_state]_arm", "a throne's armrest doesn't match it after cultify()")
				check_overlay(chair, made_dir)
			qdel(sitter)
			if(chair.overlays.len != overlays_when_empty)
				TEST_FAIL("[chair_type] made facing [dir2text(made_dir)] has [chair.overlays.len] overlays once it's empty again, not [overlays_when_empty]")
			qdel(chair)

/datum/unit_test/chair_overlays/proc/check_overlay(obj/structure/bed/chair/chair, made_dir)
	if(!(chair.buckle_overlay.icon_state in icon_states(chair.icon)))
		TEST_FAIL("[chair.type] has a buckle overlay that isn't in its icon: [chair.buckle_overlay.icon_state]")
	for(var/facing in cardinal)
		chair.change_dir(facing)
		var/found = 0
		for(var/overlay in chair.overlays)
			if(overlay:icon_state != chair.buckle_overlay.icon_state)
				continue
			found++
			var/drawn_on = chair.plane + overlay:plane - FLOAT_PLANE
			if(drawn_on != ABOVE_HUMAN_PLANE)
				TEST_FAIL("[chair.type] made facing [dir2text(made_dir)] and turned [dir2text(facing)] has its buckle overlay on plane [drawn_on], not [ABOVE_HUMAN_PLANE]")
		if(found != 1)
			TEST_FAIL("[chair.type] made facing [dir2text(made_dir)] and turned [dir2text(facing)] has [found] buckle overlays")
