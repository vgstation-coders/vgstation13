// Atoms built or spawned mid-round. new X(loc, args...) runs initialize(FALSE, args...) straight away:
// the arguments after the location reach initialize() without the location, and the setup a map load
// relies on (other atoms initializing around it, LateInitialize() later) is not there.

/area/vault/unit_test_midround
	name = "mid-round construction unit test"

/datum/unit_test/midround_construction/start()

/datum/unit_test/midround_construction/New()
	..()
	// Open space on test_tiny, away from the station and from the map edge, where space transitions carry things off to another z-level once a round is on.
	// The base Destroy() deletes what is left in this block.
	run_loc_bottom_left = locate(150, 150, 1)
	run_loc_top_right = locate(154, 154, 1)

// A turf in the test block, dx and dy from its bottom left corner
/datum/unit_test/midround_construction/proc/spot(dx, dy)
	return locate(run_loc_bottom_left.x + dx, run_loc_bottom_left.y + dy, run_loc_bottom_left.z)

/datum/unit_test/midround_construction/proc/describe(datum/D)
	if(!D)
		return "null"
	return "[D.type] \ref[D]"

// The wall frame builds intercoms and light switches with new(loc, dir, 0): an empty frame facing dir, offset towards the wall
/datum/unit_test/midround_construction/wall_frames/start()
	var/turf/T = spot(1, 1)
	var/area/old_area = T.loc
	// A light switch claims its area, so give it one of its own
	var/area/vault/unit_test_midround/switch_area = new
	switch_area.contents += T

	var/obj/item/device/radio/intercom/intercom = new(T, NORTH, 0)
	if(intercom.buildstage != 0)
		fail("Intercom from new(loc, NORTH, 0): expected buildstage 0, found [intercom.buildstage]")
	if(intercom.dir != NORTH)
		fail("Intercom from new(loc, NORTH, 0): expected dir [NORTH], found [intercom.dir]")
	if(!intercom.pixel_y)
		fail("Intercom from new(loc, NORTH, 0): expected a pixel_y offset towards the wall, found 0")
	qdel(intercom)

	var/obj/machinery/light_switch/light_switch = new(T, NORTH, 0)
	if(light_switch.buildstage != 0)
		fail("Light switch from new(loc, NORTH, 0): expected buildstage 0, found [light_switch.buildstage]")
	if(light_switch.dir != NORTH)
		fail("Light switch from new(loc, NORTH, 0): expected dir [NORTH], found [light_switch.dir]")
	if(!light_switch.pixel_y)
		fail("Light switch from new(loc, NORTH, 0): expected a pixel_y offset towards the wall, found 0")
	qdel(light_switch)

	old_area.contents += T

/datum/unit_test/midround_construction/electropack_frequency/start()
	var/obj/item/device/radio/electropack/pack = new(spot(1, 1))
	if(pack.frequency != initial(pack.frequency))
		fail("New electropack: expected frequency [initial(pack.frequency)], found [pack.frequency]")
	qdel(pack)

/datum/unit_test/midround_construction/safe_tumblers/start()
	var/obj/structure/safe/safe = new(spot(1, 1))
	if(isnull(safe.tumbler_1_pos))
		fail("New safe: expected tumbler_1_pos set, found null")
	if(isnull(safe.tumbler_2_pos))
		fail("New safe: expected tumbler_2_pos set, found null")
	qdel(safe)

// Furniture built on a turf leaves what is already lying there alone. Mapped furniture takes it.
/datum/unit_test/midround_construction/furniture_leaves_items/start()
	var/turf/T = spot(1, 1)
	var/obj/item/weapon/book/book = new(T)
	var/obj/structure/bookcase/bookcase = new(T)
	if(book.loc != T)
		fail("Bookcase built on a book: expected the book left on the turf, found it in [describe(book.loc)]")
	qdel(bookcase)
	qdel(book)

	var/obj/item/weapon/paper/paper = new(T)
	var/obj/structure/noticeboard/board = new(T)
	if(paper.loc != T)
		fail("Notice board built on a paper: expected the paper left on the turf, found it in [describe(paper.loc)]")
	qdel(board)
	qdel(paper)

/datum/unit_test/midround_construction/carpet_footsteps/start()
	var/turf/T = spot(1, 1)
	var/old_type = T.type
	var/turf/simulated/floor/carpet/shag/carpet = T.ChangeTurf(/turf/simulated/floor/carpet/shag)
	if(carpet.footstep_sound != sounds_carpet)
		fail("Shag carpet from ChangeTurf(): expected footstep_sound to be sounds_carpet, found [json_encode(carpet.footstep_sound)]")
	carpet.ChangeTurf(old_type)

// Mid-round, whatever lays a cable sets its directions and merges the powernets itself. new alone must not
// rebuild a powernet from the new cable, which would take over the cable it touches.
/datum/unit_test/midround_construction/cable_keeps_neighbour_powernet/start()
	var/obj/structure/cable/stub = new(spot(2, 2))
	stub.d1 = 0
	stub.d2 = SOUTH
	stub.icon_state = "0-2"
	var/datum/powernet/PN = new
	PN.add_cable(stub)

	// A default cable is 0-1, pointing north at the stub
	var/obj/structure/cable/cable = new(spot(2, 1))
	if(stub.powernet != PN)
		fail("Cable created south of a stub pointing at it: expected the stub to keep its powernet [describe(PN)], found [describe(stub.powernet)]")
	if(cable.powernet)
		fail("Cable created with new: expected no powernet right after new, found [describe(cable.powernet)]")
	qdel(cable)
	qdel(stub)

// ChangeTurfPlanetGen() leaves area tracking to the new turf's initialize(): the turf must be listed once
/datum/unit_test/midround_construction/planetgen_area_turfs/start()
	var/turf/T = spot(3, 3)
	if(!istype(T, /turf/space))
		fail("Expected a space turf at [T.x], [T.y], [T.z] to change, found [T.type]")
		return
	var/area/A = T.loc
	var/turf/changed = T.ChangeTurfPlanetGen(/turf/unsimulated/floor/planetary/concrete)
	var/count = 0
	for(var/turf/listed in A.area_turfs)
		if(listed == changed)
			count++
	if(count != 1)
		fail("Turf made by ChangeTurfPlanetGen(): expected it once in [A.type]'s area_turfs, found it [count] times")
	changed.ChangeTurf(/turf/space)

/datum/unit_test/midround_construction/frankenstein_dna/start()
	var/mob/living/carbon/human/H = new(spot(1, 1))
	var/mob/living/carbon/human/frankenstein/frank = H.Frankensteinize()
	if(!istype(frank))
		fail("Frankensteinize(): expected a /mob/living/carbon/human/frankenstein, found [describe(frank)]")
		return
	if(!frank.dna)
		fail("Frankensteinize(): expected the new body to have DNA, found none")
	else if(!frank.dna.unique_enzymes)
		fail("Frankensteinize(): expected the new body's dna.unique_enzymes set, found \"[frank.dna.unique_enzymes]\"")
	qdel(frank)
