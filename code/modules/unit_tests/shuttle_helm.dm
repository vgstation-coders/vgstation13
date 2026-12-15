// The helm of ships on engines: steering, the throttle, stops, spool-ups, arrivals, jolts and the faster chart tick.
// See code/modules/overmap/engines/helm.dm, jolts.dm and code/modules/overmap/_docs.dm, "Helm".
// The ships here are stand-ins: shuttles with no turfs that never move. Each gets a chart of its own unless it's given one.

/datum/unit_test/shuttle_helm
	abstract_type = /datum/unit_test/shuttle_helm

/// A stand-in shuttle that lands without moving: complete_flight() records where it would have landed. Its contents are
/// test_contents, when set, instead of its areas'.
/datum/shuttle/unit_test_helm
	name = "helm test ship"
	var/list/landed_at = list()
	var/list/test_contents = null

/datum/shuttle/unit_test_helm/complete_flight()
	landed_at += destination_port
	current_port = destination_port
	destination_port = null
	moving = 0

/datum/shuttle/unit_test_helm/shuttle_contents()
	if(test_contents)
		return test_contents.Copy()
	return ..()

/**
 * A stand-in ship on one free engine, rated at 0.25 units a second on `tiles` floor tiles, at (x, y) on the chart OM,
 * or on a chart of its own. Its parking port is at the test turf (px, 8). Deleted when the test ends.
 */
/datum/unit_test/shuttle_helm/proc/make_ship(x = 10, y = 10, tiles = 100, datum/overmap/OM = null, px = 8)
	var/datum/shuttle/unit_test_helm/S = allocate(/datum/shuttle/unit_test_helm)
	S.floor_tile_count = tiles
	var/datum/overmap_object/ship/O = new(S) // Deleted with its shuttle
	O.speed = 0.25
	if(!OM)
		OM = allocate(/datum/overmap)
	OM.add_object(O)
	O.x = x
	O.y = y
	// A parking port and its spot in deep space already, so opting in doesn't make it a parking vLevel
	O.set_parking_port(allocate(/obj/docking_port/destination, get_test_turf(px, 8)))
	O.use_engines()
	O.free_engines = TRUE
	O.free_engine_list += new /datum/ship_engine/free
	return O

/// Sets O off from where it is to D (its parking port and the deep space point `point`, if not given), through waypoints,
/// as a departure does, with its shuttle in a stand-in hyperspace
/datum/unit_test/shuttle_helm/proc/launch(datum/overmap_object/ship/O, list/point = null, list/waypoints = null, obj/docking_port/destination/D = null)
	var/datum/shuttle/S = O.shuttle
	if(!S.transit_port)
		S.transit_port = allocate(/obj/docking_port/destination, get_test_turf(0, 8))
	if(!D)
		D = O.parking_port
		O.planned_point = point
	O.planned_waypoints = waypoints
	S.destination_port = D
	S.moving = 1
	O.begin_transit(D)
	S.current_port = S.transit_port

/datum/unit_test/shuttle_helm/proc/near(a, b, tolerance = 0.01)
	return !isnull(a) && abs(a - b) <= tolerance

// Bearings run clockwise from the top of the chart. Ships turn the short way round at a rate that falls with their mass,
// and turning keeps their speed.
/datum/unit_test/shuttle_helm/turning/start()
	if(!near(overmap_bearing(10, 10, 10, 11), 0) || !near(overmap_bearing(10, 10, 11, 10), 90) || !near(overmap_bearing(10, 10, 10, 9), 180) || !near(overmap_bearing(10, 10, 9, 10), 270))
		TEST_FAIL("Bearings should run clockwise from the top: got [overmap_bearing(10, 10, 10, 11)], [overmap_bearing(10, 10, 11, 10)], [overmap_bearing(10, 10, 10, 9)], [overmap_bearing(10, 10, 9, 10)] for up, right, down, left")

	var/datum/overmap_object/ship/O = make_ship(tiles = SHIP_HELM_TURN_MASS)
	TEST_ASSERT(near(O.turn_rate(), SHIP_HELM_TURN_RATE), "A ship of [SHIP_HELM_TURN_MASS] tiles should turn [SHIP_HELM_TURN_RATE] degrees a second, turns [O.turn_rate()]")
	O.helm_set_heading(90)
	O.steer(1)
	if(!near(O.heading, SHIP_HELM_TURN_RATE))
		TEST_FAIL("After a second turning toward 90 from 0 the heading should be [SHIP_HELM_TURN_RATE], is [O.heading]")
	O.steer(10)
	if(!near(O.heading, 90))
		TEST_FAIL("The ship should stop turning at the heading set, 90, is at [O.heading]")
	// The port button, seven times: 90 - 105 = 345, which is the short way round to port
	for(var/i in 1 to 7)
		O.helm_turn(-SHIP_HELM_TURN_STEP)
	if(!near(O.heading_goal, 345))
		TEST_FAIL("Seven turns of [SHIP_HELM_TURN_STEP] degrees to port from 90 should set 345, set [O.heading_goal]")
	O.steer(1)
	if(!near(O.heading, 90 - SHIP_HELM_TURN_RATE))
		TEST_FAIL("Turning from 90 toward 345 should go to port, through [90 - SHIP_HELM_TURN_RATE], went to [O.heading]")

	var/datum/overmap_object/ship/heavy = make_ship(tiles = SHIP_HELM_TURN_MASS * 4, px = 7)
	if(!near(heavy.turn_rate(), SHIP_HELM_TURN_RATE / 2))
		TEST_FAIL("A ship four times as heavy should turn half as fast, [SHIP_HELM_TURN_RATE / 2] degrees a second, turns [heavy.turn_rate()]")

	launch(O, list(40, 10))
	O.fly_by_hand(1)
	var/speed = O.speed
	O.helm_set_heading(0)
	O.steer(1)
	O.fly_by_hand(1)
	if(!near(O.speed, speed))
		TEST_FAIL("Turning should keep the ship's speed, [speed], it's [O.speed]")

// The master throttle sets the share of top speed. A throttle per kind of engine cuts what that kind burns and gives.
// Before departure the ship lines up on its course, and it won't leave at 0%.
/datum/unit_test/shuttle_helm/throttle/start()
	var/datum/overmap_object/ship/O = make_ship()
	var/datum/ship_engine/E = O.free_engine_list[1]
	O.helm_set_throttle(0.5)
	O.update_speed()
	if(!near(O.speed, 0.125))
		TEST_FAIL("At 50% throttle the course plot should use half the top speed, 0.125, uses [O.speed]")

	// Lines up during the countdown
	var/datum/overmap_object/ship/B = make_ship(20, 20, OM = O.overmap, px = 7)
	var/obj/docking_port/destination/dock = allocate(/obj/docking_port/destination, get_test_turf(6, 6))
	B.shuttle.docking_ports_aboard += dock
	O.helm_set_throttle(0)
	if(O.engines_allow_travel(null, null, dock))
		TEST_FAIL("A ship with its throttle at 0% was allowed to set out on a course")
	O.helm_set_throttle(1)
	if(!O.engines_allow_travel(null, null, dock))
		TEST_FAIL("A ship with its throttle set wasn't allowed to set out")
	O.shuttle.destination_port = dock
	O.shuttle.moving = 1
	O.helm_tick()
	if(!near(O.heading_goal, 45))
		TEST_FAIL("During the countdown the helm should line up on the course, 45, it's set to [O.heading_goal]")
	O.shuttle.destination_port = null
	O.shuttle.moving = 0

	launch(O, list(40, 10))
	if(!near(O.heading, 90))
		TEST_FAIL("A ship should leave pointing along its course, 90, points at [O.heading]")
	O.fly_by_hand(4)
	if(!near(O.speed, 0.25) || !near(O.x, 11))
		TEST_FAIL("At full throttle the ship should fly at 0.25 and reach x 11 in 4 seconds, flies at [O.speed] and reached [O.x]")
	O.helm_set_throttle(0.5)
	O.fly_by_hand(1)
	if(!near(O.speed, 0.125))
		TEST_FAIL("At 50% throttle the ship should fly at half its top speed, 0.125, flies at [O.speed]")
	if(!near(E.helm_share, 0.5))
		TEST_FAIL("At 50% throttle the engine should burn at half its output, burns at [E.helm_share * 100]%")
	O.helm_set_throttle(1)
	O.helm_set_kind_throttle(SHIP_ENGINE_FREE, 0.25)
	O.fly_by_hand(1)
	if(!near(O.speed, 0.125) || !near(E.helm_share, 0.25))
		TEST_FAIL("With its kind at 25%, the engine should burn at 25% and give a quarter of the thrust, half the speed, 0.125: burns at [E.helm_share * 100]%, flies at [O.speed]")

// Stopping drops the ship out of hyperspace where it is, from the brake or a failed engine. Throttling up from a stop
// spools it up first, and 0% calls that off.
/datum/unit_test/shuttle_helm/stops/start()
	var/datum/overmap_object/ship/O = make_ship()
	var/datum/shuttle/unit_test_helm/S = O.shuttle
	var/datum/ship_engine/E = O.free_engine_list[1]
	launch(O, list(40, 10))
	O.fly_by_hand(4)
	O.helm_brake()
	O.fly_by_hand(1)
	TEST_ASSERT_EQUAL(O.state, OVERMAP_SHIP_IDLE, "A ship should stop when braked")
	if(S.landed_at.len != 1 || S.landed_at[1] != O.parking_port || !near(O.x, 11))
		TEST_FAIL("A ship braking short of its target should drop out into its parking spot where it is, x 11: landed at [jointext(S.landed_at, ", ")], x [O.x]")
	if(O.last_jolt != SHIP_JOLT_THROW)
		TEST_FAIL("A full brake from rated speed should throw people, jolted [O.last_jolt]")
	if(O.throttle_goal != 0)
		TEST_FAIL("A stopped ship's throttle should be at 0%, is at [O.throttle_goal * 100]%")

	// Throttling up spools up
	make_shuttle_port(S)
	O.parking_port.docked_with = S.linked_port
	S.last_moved = world.time - S.cooldown - 1
	TEST_ASSERT(O.stopped_in_deep_space(), "The ship should count as stopped in deep space")
	O.helm_set_throttle(1)
	if(!O.spooling || !S.moving || S.destination_port != O.parking_port)
		TEST_FAIL("Throttling up a stopped ship should spool it up: spooling [O.spooling], moving [S.moving], heading for [S.destination_port]")
	if(S.get_pre_flight_delay() != SHIP_HELM_SPOOL_TIME)
		TEST_FAIL("A spool-up should take [SHIP_HELM_SPOOL_TIME / 10] s, takes [S.get_pre_flight_delay() / 10] s")
	if(!O.wants_transit(O.parking_port))
		TEST_FAIL("A spooled-up ship should leave for hyperspace")
	O.helm_set_throttle(0)
	if(O.spooling || S.moving || S.destination_port)
		TEST_FAIL("Throttling back to 0% should call the spool-up off: spooling [O.spooling], moving [S.moving]")
	O.parking_port.docked_with = null

	// Every engine failing stops it like a brake
	S.landed_at.Cut()
	O.throttle_goal = 1 // Not helm_set_throttle(): that would spool it up again
	launch(O, list(40, 10))
	O.fly_by_hand(1)
	E.thrust_limit = 0
	O.fly_by_hand(1)
	if(O.state != OVERMAP_SHIP_IDLE || S.landed_at.len != 1)
		TEST_FAIL("A ship whose engines all failed should drop out: state [O.state], landed at [jointext(S.landed_at, ", ")]")
	if(O.last_jolt != SHIP_JOLT_THROW)
		TEST_FAIL("Engines failing at rated speed should jolt like a brake, jolted [O.last_jolt]")

/datum/unit_test/shuttle_helm/proc/make_shuttle_port(datum/shuttle/S)
	var/obj/docking_port/shuttle/P = allocate(/obj/docking_port/shuttle, get_test_turf(1, 8))
	P.warn_admins_on_loss = FALSE
	P.link_to_shuttle(S)
	return P

// Jolts are classed by the sudden change of speed as a share of rated speed. The slow brake and smooth throttle changes
// never jolt.
/datum/unit_test/shuttle_helm/jolt_classes/start()
	var/datum/overmap_object/ship/O = make_ship()
	var/list/cases = list(
		list(-0.25, SHIP_JOLT_THROW), list(0.125, SHIP_JOLT_THROW), list(0.1, SHIP_JOLT_TRIP),
		list(-0.05, SHIP_JOLT_TRIP), list(0.04, SHIP_JOLT_NONE), list(0, SHIP_JOLT_NONE),
	)
	for(var/list/C in cases)
		if(O.jolt_class(C[1]) != C[2])
			TEST_FAIL("A change of [C[1]] at rated speed 0.25 should jolt [C[2]], jolts [O.jolt_class(C[1])]")

	launch(O, list(40, 10))
	O.fly_by_hand(1)
	if(O.last_jolt != SHIP_JOLT_THROW)
		TEST_FAIL("Leaving at full throttle should throw people, jolted [O.last_jolt]")
	O.helm_slow_brake()
	for(var/i in 1 to 20)
		O.ramp_throttle(1)
		O.fly_by_hand(1)
		if(O.last_jolt != SHIP_JOLT_NONE)
			TEST_FAIL("The slow brake jolted [O.last_jolt] at [O.throttle * 100]%")
			break
		if(O.state != OVERMAP_SHIP_TRAVELING)
			break
	if(O.state != OVERMAP_SHIP_IDLE)
		TEST_FAIL("The slow brake should stop the ship in [1 / SHIP_HELM_RAMP_RATE] seconds")

	O.throttle_goal = 1 // Not helm_set_throttle(): stopped in deep space, that would spool it up
	O.smooth_throttle = TRUE
	launch(O, list(40, 10))
	for(var/i in 1 to 5)
		O.ramp_throttle(1)
		O.fly_by_hand(1)
		if(O.last_jolt != SHIP_JOLT_NONE)
			TEST_FAIL("A smooth departure jolted [O.last_jolt] at [O.throttle * 100]%")
			break
	if(!near(O.throttle, 5 * SHIP_HELM_RAMP_RATE))
		TEST_FAIL("A smooth departure should ramp up at [SHIP_HELM_RAMP_RATE * 100]% a second, reached [O.throttle * 100]% in 5 s")

// Waypoints are flown through at any speed. Stopping within range of the target arrives there, unless it's a ship under
// way on its engines, which nothing can dock with.
/datum/unit_test/shuttle_helm/arrival/start()
	var/datum/overmap_object/ship/O = make_ship()
	var/datum/shuttle/unit_test_helm/S = O.shuttle
	launch(O, list(40, 10), list(list(11.5, 10.5), list(30, 30)))
	O.fly_by_hand(4)
	if(O.route.len != 1)
		TEST_FAIL("A ship passing within [SHIP_HELM_WAYPOINT_RANGE] of a waypoint should fly through it, [O.route.len] waypoints left")
	if(!near(O.chevron_bearing(), overmap_bearing(O.x, O.y, 30, 30)))
		TEST_FAIL("The chevron should point at the next waypoint, [overmap_bearing(O.x, O.y, 30, 30)], points at [O.chevron_bearing()]")
	if(!isnull(O.get_eta()))
		TEST_FAIL("A ship pointing away from the chevron should show no ETA, shows [O.get_eta()]")
	O.route.Cut()
	O.helm_brake()
	O.fly_by_hand(1)
	S.landed_at.Cut()

	// Arriving at a ship's dock
	var/datum/overmap_object/ship/B = make_ship(30, 10, OM = O.overmap, px = 7)
	var/obj/docking_port/destination/dock = allocate(/obj/docking_port/destination, get_test_turf(6, 6))
	B.shuttle.docking_ports_aboard += dock
	O.x = 20
	O.y = 10
	O.helm_set_throttle(1)
	launch(O, D = dock)
	O.fly_by_hand(1)
	if(!O.helm_eta())
		TEST_FAIL("A ship pointing at the chevron should show its ETA")
	O.x = 29
	O.fly_by_hand(1)
	if(!O.in_arrival_range())
		TEST_FAIL("A ship [overmap_distance(O.x, O.y, 30, 10)] from its target should be in range")
	O.helm_brake()
	O.fly_by_hand(1)
	if(S.landed_at.len != 1 || S.landed_at[1] != dock || !near(O.x, 30))
		TEST_FAIL("A ship stopping in range of its target should arrive there: landed at [jointext(S.landed_at, ", ")], x [O.x]")

	// Not while that ship is under way
	S.landed_at.Cut()
	B.state = OVERMAP_SHIP_TRAVELING
	O.x = 20
	O.helm_set_throttle(1)
	launch(O, D = dock)
	O.x = 29
	O.helm_brake()
	O.fly_by_hand(1)
	if(S.landed_at.len != 1 || S.landed_at[1] != O.parking_port)
		TEST_FAIL("A ship stopping by a ship under way should drop out instead of docking, landed at [jointext(S.landed_at, ", ")]")
	// A ship not on engines holds off instead
	var/datum/shuttle/unit_test_helm/plain_shuttle = allocate(/datum/shuttle/unit_test_helm)
	var/datum/overmap_object/ship/plain = new(plain_shuttle)
	O.overmap.add_object(plain)
	plain.state = OVERMAP_SHIP_TRAVELING
	plain_shuttle.destination_port = dock
	plain.arrive()
	if(!plain.holding || plain_shuttle.landed_at.len)
		TEST_FAIL("A ship not on engines arriving at a ship under way should hold off: holding [plain.holding], landed at [jointext(plain_shuttle.landed_at, ", ")]")
	plain.state = OVERMAP_SHIP_IDLE
	B.state = OVERMAP_SHIP_IDLE

// The chart's edges wrap. While a ship flown by hand is in hyperspace, the chart moves every OVERMAP_FAST_TICK.
/datum/unit_test/shuttle_helm/wrap_and_tick/start()
	var/datum/overmap_object/ship/O = make_ship(58, 10)
	var/datum/overmap/OM = O.overmap
	if(OM.wants_fast_tick())
		TEST_FAIL("The chart should tick slowly with no ship flown by hand in hyperspace")
	launch(O, list(5, 10))
	if(!OM.wants_fast_tick())
		TEST_FAIL("The chart should tick fast while a ship flown by hand is in hyperspace")
	O.heading = 90
	O.heading_goal = 90
	O.fly_by_hand(10)
	if(!near(O.x, 0.5))
		TEST_FAIL("Flying 2.5 units right from x 58 on a chart [OM.width] wide should wrap to 0.5, got [O.x]")

	var/datum/overmap/old_overmap = SSovermap.overmap
	var/old_wait = SSovermap.wait
	var/old_scan = SSovermap.next_shuttle_scan
	SSovermap.overmap = OM
	SSovermap.next_shuttle_scan = world.time + 1 MINUTES
	SSovermap.fire()
	var/fast = SSovermap.wait
	O.helm_brake()
	O.fly_by_hand(1)
	SSovermap.fire()
	var/slow = SSovermap.wait
	SSovermap.overmap = old_overmap
	SSovermap.wait = old_wait
	SSovermap.next_shuttle_scan = old_scan
	if(fast != OVERMAP_FAST_TICK || slow != OVERMAP_SLOW_TICK)
		TEST_FAIL("SSovermap should tick every [OVERMAP_FAST_TICK] with a ship flown by hand in hyperspace and every [OVERMAP_SLOW_TICK] without, ticked every [fast] and [slow]")

// Anyone with bridge access may fly, as may anyone with the ship's own access
/datum/unit_test/shuttle_helm/access/start()
	var/obj/machinery/computer/shuttle_control/unit_test/console = allocate(/obj/machinery/computer/shuttle_control/unit_test, get_test_turf(1, 1))
	console.req_access = list(access_captain)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(2, 1))
	if(console.helm_allowed(H))
		TEST_FAIL("Someone with no access was allowed to fly")
	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id, get_test_turf(2, 1))
	H.put_in_hands(card)
	card.access = list(access_heads)
	if(!console.helm_allowed(H))
		TEST_FAIL("Someone with bridge access wasn't allowed to fly")
	card.access = list(access_captain)
	if(!console.helm_allowed(H))
		TEST_FAIL("Someone with the ship's own access wasn't allowed to fly")

// Jolts throw or trip people who aren't buckled in or in magboots, and slide loose items, toward the bow on a brake and
// the stern on a throttle-up. A ship on engines gives no knockdown when it moves.
/datum/unit_test/shuttle_helm/jolt_effects/start()
	var/datum/overmap_object/ship/O = make_ship()
	var/datum/shuttle/unit_test_helm/S = O.shuttle
	S.dir = NORTH // Its nozzles point north: the bow is south
	var/mob/living/carbon/human/loose = allocate(/mob/living/carbon/human, get_test_turf(2, 4))
	var/mob/living/carbon/human/buckled = allocate(/mob/living/carbon/human, get_test_turf(4, 4))
	var/obj/structure/bed/chair/chair = allocate(/obj/structure/bed/chair, get_test_turf(4, 4))
	chair.lock_atom(buckled, chair.mob_lock_type)
	var/mob/living/carbon/human/booted = allocate(/mob/living/carbon/human, get_test_turf(6, 4))
	var/obj/item/clothing/shoes/magboots/boots = new
	booted.equip_to_slot_or_del(boots, slot_shoes)
	boots.clothing_flags |= NOSLIP | MAGPULSE
	var/obj/item/weapon/pickaxe/diamond/loose_item = allocate(/obj/item/weapon/pickaxe/diamond, get_test_turf(8, 4))
	S.test_contents = list(loose, buckled, booted, loose_item)
	TEST_ASSERT(buckled.locked_to == chair, "The test human should be buckled in")
	TEST_ASSERT(booted.CheckSlip() == SLIP_HAS_MAGBOOTS, "The test human's magboots should be on")

	// A brake from rated speed throws toward the bow
	O.jolt(-0.25)
	if(!loose.knockdown || loose.y >= get_test_turf(2, 4).y)
		TEST_FAIL("A full brake should throw someone loose toward the bow: knocked down [loose.knockdown], at y [loose.y]")
	if(buckled.knockdown || booted.knockdown || get_turf(buckled) != get_test_turf(4, 4) || get_turf(booted) != get_test_turf(6, 4))
		TEST_FAIL("Someone buckled in or in magboots should ride out a jolt: knocked down [buckled.knockdown] and [booted.knockdown]")
	if(get_turf(loose_item) != get_test_turf(8, 3))
		TEST_FAIL("A brake should slide a loose item toward the bow, it went from (8, 4) to ([loose_item.x], [loose_item.y])")

	// A smaller throttle-up trips people up and slides items toward the stern
	loose.SetKnockdown(0)
	loose.forceMove(get_test_turf(2, 4))
	loose_item.forceMove(get_test_turf(8, 4))
	O.jolt(0.1)
	if(!loose.knockdown || get_turf(loose) != get_test_turf(2, 4))
		TEST_FAIL("A smaller jolt should trip someone where they stand: knocked down [loose.knockdown], at ([loose.x], [loose.y])")
	if(get_turf(loose_item) != get_test_turf(8, 5))
		TEST_FAIL("A throttle-up should slide a loose item toward the stern, it went from (8, 4) to ([loose_item.x], [loose_item.y])")

	// No knockdown when a ship on engines moves, but the old one when a ship not on engines does
	loose.SetKnockdown(0)
	S.stable = FALSE
	S.current_port = allocate(/obj/docking_port/destination, get_test_turf(1, 1))
	TEST_ASSERT(S.current_port.get_virtual_z(), "The test area should be in a vLevel")
	S.after_flight()
	if(loose.knockdown)
		TEST_FAIL("A ship on engines knocked someone down when it moved")
	O.engine_driven = FALSE
	S.after_flight()
	if(!loose.knockdown)
		TEST_FAIL("A ship not on engines should still knock people down when it moves")
	O.engine_driven = TRUE
	// A craft docked aboard a ship on engines rides with it
	var/datum/shuttle/unit_test_helm/pod = allocate(/datum/shuttle/unit_test_helm)
	var/obj/docking_port/destination/bay = allocate(/obj/docking_port/destination, get_test_turf(1, 2))
	S.docking_ports_aboard += bay
	pod.current_port = bay
	if(!pod.rides_on_engines())
		TEST_FAIL("A craft docked aboard a ship on engines should take its jolts instead of a knockdown")
