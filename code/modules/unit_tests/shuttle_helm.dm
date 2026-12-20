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
	/// Where depart() was called for: the test ship never really leaves
	var/list/departed_for = list()
	var/list/test_contents = null
	/// Counts as parked in open space, where ships can dock, though the test area isn't
	var/open_space = FALSE
	/// Why its flights are refused, when set (see flight_refusal())
	var/refusal = null

/datum/shuttle/unit_test_helm/complete_flight()
	landed_at += destination_port
	current_port = destination_port
	destination_port = null
	moving = 0

/datum/shuttle/unit_test_helm/depart(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast, mob/user, eject)
	departed_for += D

/// A free engine that draws no panel, for tests that give it a machine to show lit
/datum/ship_engine/free/unit_test_lit/update_panel()
	return

/datum/shuttle/unit_test_helm/is_in_dockable_vlevel()
	return open_space || ..()

/datum/shuttle/unit_test_helm/flight_refusal(obj/docking_port/D)
	return refusal || ..()

/// A stand-in encounter zone with no encounter loaded: any ship may come, to test_port
/datum/overmap_object/poi/encounter/unit_test_helm
	var/obj/docking_port/destination/test_port

/datum/overmap_object/poi/encounter/unit_test_helm/can_host(datum/shuttle/S)
	return TRUE

/datum/overmap_object/poi/encounter/unit_test_helm/resolve_port(datum/shuttle/S)
	return test_port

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
// Before departure the ship lines up on its course. A course can be plotted at 0%: the ship holds once warm.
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
	if(!O.engines_allow_travel(null, null, dock))
		TEST_FAIL("A ship with its throttle at 0% should still warm up for a course, to hold once warm")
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
// spools it up first; back at 0% it holds once warm, and the brakes call it off.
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
	if(!O.spooling || !S.moving)
		TEST_FAIL("Throttling back to 0% shouldn't call the spool-up off, just hold it once warm: spooling [O.spooling], moving [S.moving]")
	O.helm_brake()
	if(O.spooling || S.moving || S.destination_port)
		TEST_FAIL("The emergency brake should call the spool-up off: spooling [O.spooling], moving [S.moving]")
	// Full ahead spools it up too, to ramp up once it's under way
	O.helm_full_ahead()
	if(!O.spooling || !O.ramp_on_departure || O.throttle_goal != 1)
		TEST_FAIL("Full ahead from a stop should spool up to ramp to 100%: spooling [O.spooling], ramping on departure [O.ramp_on_departure], set to [O.throttle_goal * 100]%")
	O.helm_slow_brake()
	if(O.spooling || O.ramp_on_departure || S.moving)
		TEST_FAIL("Easing to a stop should call the spool-up off: spooling [O.spooling], moving [S.moving]")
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

// Jolts are classed by the sudden change of speed as a share of rated speed. Full ahead and Ease to stop never jolt.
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

	// Full ahead set before a departure ramps the ship up once it's under way
	O.throttle_goal = 1 // Not helm_full_ahead(): stopped in deep space, that would spool it up
	O.ramp_on_departure = TRUE
	launch(O, list(40, 10))
	for(var/i in 1 to 5)
		O.ramp_throttle(1)
		O.fly_by_hand(1)
		if(O.last_jolt != SHIP_JOLT_NONE)
			TEST_FAIL("A departure at Full ahead jolted [O.last_jolt] at [O.throttle * 100]%")
			break
	if(!near(O.throttle, 5 * SHIP_HELM_RAMP_RATE))
		TEST_FAIL("A departure at Full ahead should ramp up at [SHIP_HELM_RAMP_RATE * 100]% a second, reached [O.throttle * 100]% in 5 s")
	// In flight it ramps from where it is, and the lever jumps
	O.helm_set_throttle(0.2)
	O.fly_by_hand(1)
	O.helm_full_ahead()
	O.ramp_throttle(1)
	if(!near(O.throttle, 0.2 + SHIP_HELM_RAMP_RATE) || !O.ramping)
		TEST_FAIL("Full ahead in flight should ramp up from 20% at [SHIP_HELM_RAMP_RATE * 100]% a second, reached [O.throttle * 100]%")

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

	// Stopping within reach of an encounter zone it has no course to, it heads into the zone
	S.landed_at.Cut()
	var/datum/overmap_object/poi/encounter/unit_test_helm/zone = allocate(/datum/overmap_object/poi/encounter/unit_test_helm)
	zone.test_port = allocate(/obj/docking_port/destination, get_test_turf(5, 6))
	O.overmap.add_object(zone)
	zone.x = 20
	zone.y = 20
	O.x = 19
	O.y = 20
	O.helm_set_throttle(1)
	launch(O, list(40, 20))
	O.helm_brake()
	O.fly_by_hand(1)
	if(S.landed_at.len != 1 || S.landed_at[1] != zone.test_port)
		TEST_FAIL("A ship stopping a unit from an encounter zone should head into it, landed at [jointext(S.landed_at, ", ")]")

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

	// Distances and bearings take the short way round a chart that's flown, and go straight across one that isn't
	var/datum/overmap/old_overmap = SSovermap.overmap
	SSovermap.overmap = OM
	var/across = overmap_distance(58, 10, 2, 10)
	var/across_bearing = overmap_bearing(58, 10, 2, 10)
	var/halfway = overmap_dx(10, 40)
	OM.navigable = FALSE
	var/straight = overmap_distance(58, 10, 2, 10)
	OM.navigable = TRUE
	SSovermap.overmap = old_overmap
	if(!near(across, 4) || !near(across_bearing, 90))
		TEST_FAIL("From x 58 to x 2 on a chart [OM.width] wide should be 4 units east, got [across] units at [across_bearing]")
	if(!near(halfway, 30))
		TEST_FAIL("Exactly halfway round a chart [OM.width] wide should go east, got [halfway]")
	if(!near(straight, 56))
		TEST_FAIL("On a chart nobody flies, x 58 to x 2 should be 56 units straight across, got [straight]")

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

/// A stand-in shuttle that can be asked to dock: a docking port and a dynamic port of its own. Its consoles' announcements
/// go nowhere.
/datum/unit_test/shuttle_helm/proc/make_dockable(datum/overmap_object/ship/O, x)
	var/datum/shuttle/S = O.shuttle
	S.dockability = SHUTTLE_DOCKING_VISIBLE
	make_shuttle_port(S)
	S.dynamic_ports += allocate(/obj/docking_port/shuttle/dynamic, get_test_turf(x, 2))

// Ships stopped within SHIP_DOCK_RANGE of each other can ask to dock. Farther apart they agree on a rendezvous point,
// fly there, and then the requester docks without asking again. Either crew can call it off.
/datum/unit_test/shuttle_helm/rendezvous/start()
	var/datum/overmap_object/ship/A = make_ship(10, 10)
	var/datum/overmap_object/ship/B = make_ship(30, 10, OM = A.overmap, px = 7)
	make_dockable(A, 2)
	make_dockable(B, 4)
	var/datum/shuttle/unit_test_helm/SA = A.shuttle
	var/datum/shuttle/unit_test_helm/SB = B.shuttle
	SA.open_space = TRUE
	SB.open_space = TRUE

	if(SA.in_docking_range(SB))
		TEST_FAIL("Ships 20 units apart shouldn't be in docking range")
	var/code = SA.request_docking(SB)
	if(code != SDR_ERR_OUT_OF_RANGE)
		TEST_FAIL("Asking a ship 20 units away to dock now should be refused as out of range, got [SA.dock_request_error_message(code)]")
	SA.pending_request?.end()

	code = SA.request_rendezvous(SB, 20, 12)
	TEST_ASSERT_EQUAL(code, SDR_OK_PENDING, "Asking a ship 20 units away to meet should wait for its answer: [SA.dock_request_error_message(code)]")
	var/datum/shuttle_dock_request/R = SA.pending_request
	TEST_ASSERT(R && SB.pending_request == R && R.rendezvous && R.rendezvous[1] == 20 && R.rendezvous[2] == 12, "The rendezvous request should be waiting on both ships, for (20, 12)")
	code = R.accept()
	TEST_ASSERT_EQUAL(code, SDR_OK_ACCEPTED, "Accepting the rendezvous failed: [SA.dock_request_error_message(code)]")
	if(R.state != SDR_STATE_MEETING || SA.rendezvous_request != R || SB.rendezvous_request != R || SA.pending_request || SB.pending_request)
		TEST_FAIL("An accepted rendezvous should be agreed on both ships, with nothing pending: state [R.state]")

	// Not there yet: Dock with X does nothing
	code = R.dock_at_rendezvous()
	if(code != SDR_ERR_OUT_OF_RANGE || R.state != SDR_STATE_MEETING)
		TEST_FAIL("Docking at the rendezvous before the ships meet should be refused and keep it: [SA.dock_request_error_message(code)], state [R.state]")

	// Both there: the requester docks without asking again. Here the approach can't start, as the test area isn't open
	// space, so the rendezvous stands.
	A.x = 20
	A.y = 12
	B.x = 21
	B.y = 12
	TEST_ASSERT(SA.in_docking_range(SB), "Ships stopped a unit apart should be in docking range")
	SA.open_space = FALSE
	code = R.dock_at_rendezvous()
	if(code != SDR_ERR_BAD_LOCATION || SB.pending_request)
		TEST_FAIL("Docking at the rendezvous once both ships are there should go straight to the approach, without asking: [SA.dock_request_error_message(code)]")
	if(R.state != SDR_STATE_MEETING || SA.rendezvous_request != R || SB.rendezvous_request != R)
		TEST_FAIL("A rendezvous whose approach couldn't start should stand, to try again: state [R.state]")
	SA.open_space = TRUE
	R.call_off(SA)

	// Called off by the other crew
	code = SA.request_rendezvous(SB, 25, 25)
	R = SA.pending_request
	TEST_ASSERT(R, "A second rendezvous request should be sent: [SA.dock_request_error_message(code)]")
	R.accept()
	R.call_off(SB)
	if(R.state != SDR_STATE_ENDED || SA.rendezvous_request || SB.rendezvous_request)
		TEST_FAIL("Calling off a rendezvous should end it on both ships")

	// Under way, a ship isn't in range of anything
	A.state = OVERMAP_SHIP_TRAVELING
	if(SA.in_docking_range(SB))
		TEST_FAIL("A ship under way shouldn't be in docking range")
	A.state = OVERMAP_SHIP_IDLE
	// On a chart nobody flies (a station map's), range doesn't limit docking and there are no rendezvous
	B.x = 30
	B.y = 10
	A.overmap.navigable = FALSE
	if(!SA.in_docking_range(SB))
		TEST_FAIL("Ships 20 units apart on a chart nobody flies should be in docking range")
	code = SA.request_rendezvous(SB, 25, 25)
	if(code != SDR_ERR_CANT_MEET)
		TEST_FAIL("Ships on a chart nobody flies shouldn't be asked to meet, got [SA.dock_request_error_message(code)]")
	SA.pending_request?.end()
	A.overmap.navigable = TRUE
	// A ship that can't stop in deep space can't meet
	B.parking_port = null
	code = SA.request_rendezvous(SB, 25, 25)
	if(code != SDR_ERR_CANT_MEET)
		TEST_FAIL("A ship that can't stop in deep space shouldn't be asked to meet, got [SA.dock_request_error_message(code)]")
	SA.pending_request?.end()

// The left of the bridge panel: engines numbered by kind with their health, ion bank charge, and the fuel tanks of the
// gas sensors the console is linked to, with the minutes their gas lasts
/datum/unit_test/shuttle_helm/gauges/start()
	var/area/A = get_area(get_test_centre())
	var/datum/shuttle/S = allocate(/datum/shuttle, A)
	var/datum/overmap_object/ship/O = new(S) // Deleted with its shuttle
	O.parking_port = allocate(/obj/docking_port/destination, get_test_turf(8, 8))
	O.use_engines()
	var/obj/machinery/atmospherics/unary/engine_injector/unit_test/injector = allocate(/obj/machinery/atmospherics/unary/engine_injector/unit_test, get_test_turf(4, 5)) // Faces south
	var/obj/structure/shuttle/engine/propulsion/nozzle = allocate(/obj/structure/shuttle/engine/propulsion, get_test_turf(4, 4))
	nozzle.dir = SOUTH
	var/datum/gas_mixture/air = injector.air_contents
	var/moles = GAS_INJECTOR_RATED_PRESSURE * air.volume / (R_IDEAL_GAS_EQUATION * air.temperature)
	air.adjust_multi(GAS_PLASMA, moles / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED), GAS_OXYGEN, moles * PLASMA_MINIMUM_OXYGEN_NEEDED / (1 + PLASMA_MINIMUM_OXYGEN_NEEDED))
	injector.integrity = 64
	var/obj/machinery/power/ion_bank/bank = allocate(/obj/machinery/power/ion_bank, get_test_turf(2, 5))
	bank.charge = bank.capacity / 4
	var/obj/structure/shuttle/engine/propulsion/ion_nozzle = allocate(/obj/structure/shuttle/engine/propulsion/ion, get_test_turf(2, 4))
	ion_nozzle.dir = SOUTH

	var/list/payload = O.engines_payload()
	var/list/rows = list()
	for(var/list/row in payload["engines"])
		rows[row["name"]] = row
	var/list/gas_row = rows["Injector 1"]
	var/list/ion_row = rows["Ion bank 1"]
	if(!gas_row || gas_row["health"] != 64 || gas_row["status"] != "Ready")
		TEST_FAIL("The gas injector should be listed as Injector 1, Ready at 64% health: [json_encode(gas_row)]")
	if(!ion_row || ion_row["health"] != 100)
		TEST_FAIL("The ion bank should be listed as Ion bank 1 at 100% health: [json_encode(ion_row)]")
	var/list/charge = payload["ion_banks"]
	if(charge.len != 1 || charge[1]["charge"] != 25)
		TEST_FAIL("A quarter-charged ion bank should show 25%: [json_encode(charge)]")
	bank.stat |= BROKEN
	payload = O.engines_payload()
	for(var/list/row in payload["engines"])
		if(row["name"] == "Ion bank 1" && (row["health"] != 0 || row["status"] != "Broken"))
			TEST_FAIL("A broken ion bank should be at 0% health and Broken: [json_encode(row)]")
	bank.stat &= ~BROKEN

	var/obj/machinery/computer/shuttle_control/unit_test/console = allocate(/obj/machinery/computer/shuttle_control/unit_test, get_test_turf(1, 1))
	console.shuttle = S
	var/obj/machinery/air_sensor/sensor = allocate(/obj/machinery/air_sensor, get_test_turf(6, 6))
	if(console.fuel_tanks_payload(O).len)
		TEST_FAIL("A console linked to no sensors shouldn't list any tanks")
	TEST_ASSERT(console.canLink(sensor) && console.linkWith(null, sensor), "The console should link a gas sensor")
	// Named for its main gas: nitrogen in the test area's air, which the engines don't burn
	var/list/tanks = console.fuel_tanks_payload(O)
	var/list/tank = tanks.len ? tanks[1] : null
	if(tanks.len != 1 || tank["name"] != "Nitrogen tank" || tank["gas"] != GAS_NITROGEN || tank["fill"] != 1 || !isnull(tank["minutes"]))
		TEST_FAIL("A sensor in air should read a full nitrogen tank, with no minutes left as it isn't fuel: [json_encode(tanks)]")
	// Mostly oxygen, it lasts some minutes at full throttle. The runner puts the air back after the test.
	var/datum/gas_mixture/room = sensor.return_air()
	room.adjust_gas(GAS_OXYGEN, room.total_moles() * 2)
	tanks = console.fuel_tanks_payload(O)
	tank = tanks.len ? tanks[1] : null
	if(!tank || tank["name"] != "Oxygen tank" || tank["gas"] != GAS_OXYGEN || tank["fill"] != 1 || isnull(tank["minutes"]))
		TEST_FAIL("A sensor in oxygen should read a full oxygen tank, lasting some minutes at full throttle: [json_encode(tanks)]")
	console.unlinkFrom(null, sensor)
	if(console.fuel_tanks_payload(O).len)
		TEST_FAIL("Unlinking the sensor should take its tank off the list")

// The departure countdown warms the engines up, to glow at the throttle set. Bound for hyperspace with no thrust set as
// it ends, the ship holds, engines warm, without leaving or a sound, until the helm throttles up; a local hop leaves
// anyway. The brakes call a held departure off. Landing cools the engines with the heaters.
/datum/unit_test/shuttle_helm/warm_up/start()
	var/datum/overmap_object/ship/O = make_ship()
	var/datum/shuttle/unit_test_helm/S = O.shuttle
	// On a stand-in machine, so it can show lit
	var/datum/ship_engine/free/unit_test_lit/E = new
	E.holder = allocate(/obj/machinery, get_test_turf(4, 4))
	O.free_engine_list += E
	make_shuttle_port(S)
	var/obj/structure/shuttle/engine/heater/H = allocate(/obj/structure/shuttle/engine/heater, get_test_turf(3, 3))
	S.test_contents = list(H)
	var/obj/docking_port/destination/hop = allocate(/obj/docking_port/destination, get_test_turf(5, 5))
	// Spooled up from a stop, then throttled back to 0%: bound for hyperspace
	var/obj/docking_port/destination/D = O.parking_port
	O.spooling = TRUE

	// Warmed up for hyperspace with the throttle at 0%: the heaters come on, the engines stay dark, and it holds
	O.helm_set_throttle(0)
	S.destination_port = D
	S.moving = 1
	O.warm_up_engines()
	if(H.icon_state != "heater_on")
		TEST_FAIL("Warming up should turn the heaters on, the heater shows [H.icon_state]")
	if(E.burn_level())
		TEST_FAIL("Engines warm at 0% throttle shouldn't glow, glow at level [E.burn_level()]")
	TEST_ASSERT(O.hold_departure(D, null, null, FALSE), "A ship warmed up at 0% throttle should hold")
	if(S.departed_for.len || O.helm_payload()["mode"] != "warm")
		TEST_FAIL("A held ship shouldn't leave, and its helm should show its engines warm: left for [S.departed_for.len], shows [O.helm_payload()["mode"]]")
	TEST_ASSERT(!O.wants_transit(hop), "The test hop should be a local one")
	if(O.hold_departure(hop, null, null, FALSE))
		TEST_FAIL("A local hop at 0% throttle shouldn't hold")
	// Thrust from the master throttle only counts with a kind of engine throttled up too
	O.helm_set_kind_throttle(SHIP_ENGINE_FREE, 0)
	O.helm_set_throttle(1)
	if(S.departed_for.len || !O.held_departure || E.burn_level())
		TEST_FAIL("A held ship whose every kind of engine is at 0% shouldn't leave or glow: glows at level [E.burn_level()]")
	O.helm_set_kind_throttle(SHIP_ENGINE_FREE, 0.5)
	if(S.departed_for.len != 1 || S.departed_for[1] != D || O.held_departure)
		TEST_FAIL("Throttling up should let a held ship leave for its destination: left for [jointext(S.departed_for, ", ")]")
	if(E.burn_level() != 2)
		TEST_FAIL("Warm engines should glow at the throttle set, level 2 at 50%, glow at level [E.burn_level()]")
	if(O.hold_departure(D, null, null, FALSE))
		TEST_FAIL("A ship warmed up with thrust set shouldn't hold")
	// A flight refused as the countdown ends doesn't hold: depart() calls it off
	O.helm_set_throttle(0)
	S.refusal = "Test refusal."
	if(O.hold_departure(D, null, null, FALSE))
		TEST_FAIL("A refused flight shouldn't hold, to be called off when it leaves")
	S.refusal = null
	// Nor does one whose engines all stopped working during the countdown
	for(var/datum/ship_engine/lost in O.engines())
		lost.thrust_limit = 0
	if(O.hold_departure(D, null, null, FALSE))
		TEST_FAIL("A ship that lost its engines shouldn't hold, to be called off when it leaves")
	for(var/datum/ship_engine/lost in O.engines())
		lost.thrust_limit = 1
	O.helm_set_throttle(1)
	// Full ahead leaves at 0% to ramp up, so they glow at that
	O.helm_full_ahead()
	if(E.burn_level())
		TEST_FAIL("Engines warm for Full ahead should glow at the 0% it leaves at, glow at level [E.burn_level()]")
	O.ramp_on_departure = FALSE

	// The brake calls a held departure off: the heaters and engines cool down
	O.helm_set_throttle(0)
	O.spooling = TRUE
	O.hold_departure(D, null, null, FALSE)
	O.helm_brake()
	if(O.held_departure || S.moving || S.destination_port)
		TEST_FAIL("The emergency brake should call a held departure off: moving [S.moving], heading for [S.destination_port]")
	if(H.icon_state != "heater" || O.engines_warm || E.firing())
		TEST_FAIL("A departure called off should cool the heaters and engines down: the heater shows [H.icon_state], engines warm [O.engines_warm], firing [E.firing()]")
	// Called off before it warmed up, a heater stays cold
	H.deactivate()
	if(H.icon_state != "heater")
		TEST_FAIL("A cold heater shouldn't change when told to cool down, it shows [H.icon_state]")

	// Flown, the helm's burns keep the engines lit instead
	O.helm_set_throttle(0.5)
	O.warm_up_engines()
	O.begin_hand_flight(FALSE)
	if(O.engines_warm || E.lit_until > world.time + SHIP_ENGINE_LIT_TIME)
		TEST_FAIL("Flown, warm engines should be lit by the helm's burns, lit for [(E.lit_until - world.time) / 10] s")
	// Landing cools them straight away, with the heaters
	O.cool_engines()
	if(E.firing())
		TEST_FAIL("A ship landing should stop its engines firing")

// The streaks around a ship flown through hyperspace flicker slower at a lower throttle, in three speed bands that each
// have their states
/datum/unit_test/shuttle_helm/hyperspace_bands/start()
	if(hyperspace_band_for(0.2) != HYPERSPACE_SLOW || hyperspace_band_for(0.5) != HYPERSPACE_MEDIUM || hyperspace_band_for(1) != HYPERSPACE_FAST)
		TEST_FAIL("A fifth, half and full throttle should be the slow, medium and fast bands: [hyperspace_band_for(0.2)], [hyperspace_band_for(0.5)], [hyperspace_band_for(1)]")
	var/list/states = icon_states('icons/turf/space.dmi')
	for(var/band in list(HYPERSPACE_FAST, HYPERSPACE_MEDIUM, HYPERSPACE_SLOW))
		for(var/dira in list("ns", "ew"))
			for(var/i in 1 to 15)
				if(!(speedspace_state(dira, i, band) in states))
					TEST_FAIL("[speedspace_state(dira, i, band)] is missing from icons/turf/space.dmi")
					return

	// A hyperspace turf changes band
	var/turf/T = get_test_turf(6, 6)
	var/old_type = T.type
	var/turf/space/transit/H = T.ChangeTurf(/turf/space/transit)
	H.pushdirection = SOUTH
	H.update_icon()
	var/fast_state = H.icon_state
	H.set_speed_band(HYPERSPACE_SLOW)
	if(H.icon_state != "[fast_state]_slow")
		TEST_FAIL("A hyperspace turf at the slow band should show [fast_state]_slow, shows [H.icon_state]")
	H.set_speed_band(HYPERSPACE_FAST)
	if(H.icon_state != fast_state)
		TEST_FAIL("A hyperspace turf back at the fast band should show [fast_state], shows [H.icon_state]")
	H.ChangeTurf(old_type, allow = TRUE) // Hyperspace refuses to change otherwise, so the test area's reset can't

	// A ship takes the band of its throttle in its own hyperspace, and none out of it
	var/datum/overmap_object/ship/O = make_ship()
	var/datum/shuttle/S = O.shuttle
	O.throttle = 0.5
	O.update_hyperspace_band()
	if(!isnull(O.hyperspace_band))
		TEST_FAIL("A ship out of hyperspace shouldn't have a speed band, has [O.hyperspace_band]")
	var/obj/docking_port/old_port = S.current_port
	S.transit_port = allocate(/obj/docking_port/destination/transit, get_test_turf(7, 7))
	S.current_port = S.transit_port
	O.update_hyperspace_band()
	if(O.hyperspace_band != HYPERSPACE_MEDIUM)
		TEST_FAIL("A ship in hyperspace at half throttle should take the medium band, has [O.hyperspace_band]")
	S.current_port = old_port
	S.transit_port = null

#ifdef MAP_OVERRIDE
#if MAP_OVERRIDE == 19
// While the Recall Jump charges, the Odyssey can only head for the outpost or stay put: under way it can still drop out,
// but stopped or docked it can't set out into deep space, and flown by hand it arrives nowhere but the outpost
/datum/unit_test/shuttle_helm/odyssey_recall_jump
	uses_test_area = FALSE // The Odyssey has no test area

/datum/unit_test/shuttle_helm/odyssey_recall_jump/start()
	var/datum/shuttle/odyssey/S = odyssey_shuttle
	var/datum/overmap_object/ship/O = S?.overmap_ship
	TEST_ASSERT(O?.parking_port, "The Odyssey should be on the chart, with a parking spot")
	var/obj/docking_port/destination/outpost = locate(/obj/docking_port/destination/odyssey/outpost)
	TEST_ASSERT(outpost, "Found no NT Outpost dock for the Odyssey")
	// Only the stand-in dock's type matters, so it goes in a corner of the ship's z-level, off the ship
	var/turf/far = locate(world.maxx - 1, world.maxy - 1, S.linked_port.z)
	TEST_ASSERT(far && !S.has_area(far.loc), "Found no turf off the ship for a stand-in dock")
	var/obj/docking_port/destination/elsewhere = allocate(/obj/docking_port/destination, far)
	var/old_state = O.state
	var/old_jump = S.bluespace_jump_state

	S.bluespace_jump_state = 1 // JUMP_COUNTDOWN
	O.state = OVERMAP_SHIP_IDLE
	if(!S.jump_refusal(O.parking_port))
		TEST_FAIL("While the Recall Jump charges, a stopped Odyssey shouldn't set out into deep space")
	if(S.jump_refusal(outpost))
		TEST_FAIL("While the Recall Jump charges, the Odyssey should still head for the outpost")
	O.state = OVERMAP_SHIP_TRAVELING
	if(S.jump_refusal(O.parking_port))
		TEST_FAIL("While the Recall Jump charges, an Odyssey under way should still drop out to deep space")
	if(!S.overmap_arrival_refusal(elsewhere))
		TEST_FAIL("While the Recall Jump charges, the Odyssey shouldn't arrive anywhere but the outpost")
	if(S.overmap_arrival_refusal(outpost) || S.overmap_arrival_refusal(O.parking_port))
		TEST_FAIL("While the Recall Jump charges, the Odyssey should still arrive at the outpost, or drop out")
	S.bluespace_jump_state = 0 // JUMP_NONE
	if(S.overmap_arrival_refusal(elsewhere))
		TEST_FAIL("With no Recall Jump, the Odyssey should arrive anywhere")

	S.bluespace_jump_state = old_jump
	O.state = old_state
#endif
#endif
