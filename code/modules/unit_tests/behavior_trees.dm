// Use allocate() for test mobs and objects so the test framework removes them
// after each test.

#define BT_TEST_CORRIDOR_STEPS 6
#define BT_TEST_CHASE_START_DISTANCE 3
#define BT_TEST_SHORT_PATH_BUDGET 3
#define BT_TEST_BEYOND_DIRECT_RANGE 8
#define BT_TEST_REPEAT_DELAY (5 SECONDS)

/// Returns two adjacent floors in the middle of the test area: its centre and the
/// turf east of it.
/datum/unit_test/proc/unit_test_bt_floor_pair()
	var/turf/centre = get_test_centre()
	return list(centre, get_step(centre, EAST))

/// Spawns a pawn and a long-lived prey and returns the pawn's controller.
/datum/unit_test/proc/unit_test_bt_engage(pawn_type, prey_type, turf/pawn_turf, turf/prey_turf)
	var/mob/living/simple_animal/pawn = allocate(pawn_type, pawn_turf)
	var/mob/living/prey = allocate(prey_type, prey_turf)
	prey.maxHealth = 1000000
	prey.health = 1000000
	var/datum/ai_controller/controller = pawn.ai_controller || pawn:use_hostile_tree()
	pawn:GiveTarget(prey)
	return controller

/datum/unit_test/behavior_tree_node_semantics/start()
	var/datum/ai_controller/controller = allocate(/datum/ai_controller)
	var/succeeds = /datum/bt_node/ai_behavior/test/succeed
	var/fails = /datum/bt_node/ai_behavior/test/fail
	var/selector = /datum/bt_node/composite/selector
	var/sequence = /datum/bt_node/composite/sequence
	var/list/cases = list(
		list(selector, list(fails, succeeds, succeeds), BT_SUCCESS, list(1, 1, 0)),
		list(selector, list(fails, fails), BT_FAILURE, list(1, 1)),
		list(sequence, list(succeeds, fails, succeeds), BT_FAILURE, list(1, 1, 0)),
		list(sequence, list(succeeds, succeeds), BT_SUCCESS, list(1, 1)),
	)
	for(var/list/case in cases)
		var/datum/bt_node/composite/node = allocate(case[1])
		node.children = list()
		for(var/leaf_type in case[2])
			node.children += allocate(leaf_type)
		node.finalize_node(controller, list())
		TEST_ASSERT_EQUAL(node.tick(controller, 1), case[3], "[case[1]] of [length(case[2])] children returned the wrong result")
		for(var/i in 1 to length(node.children))
			var/datum/bt_node/ai_behavior/test/leaf = node.children[i]
			TEST_ASSERT_EQUAL(leaf.perform_calls, case[4][i], "child [i] of [case[1]] ran the wrong number of times")

	var/datum/bt_node/composite/selector/resume = allocate(/datum/bt_node/composite/selector)
	var/datum/bt_node/ai_behavior/test/running_once/slow = allocate(/datum/bt_node/ai_behavior/test/running_once)
	var/datum/bt_node/ai_behavior/test/succeed/after = allocate(/datum/bt_node/ai_behavior/test/succeed)
	resume.children = list(slow, after)
	resume.finalize_node(controller, list())
	TEST_ASSERT_EQUAL(resume.tick(controller, 1), BT_RUNNING, "a running child did not hold the selector")
	TEST_ASSERT_EQUAL(resume.tick(controller, 1), BT_SUCCESS, "the selector did not resume the running child")
	TEST_ASSERT(slow.perform_calls == 2 && !after.perform_calls, "the selector restarted from its first child")

	var/datum/bt_node/decorator/test_condition/gate = allocate(/datum/bt_node/decorator/test_condition)
	var/datum/bt_node/ai_behavior/test/succeed/guarded = allocate(/datum/bt_node/ai_behavior/test/succeed)
	gate.child = guarded
	gate.condition_result = FALSE
	TEST_ASSERT(gate.tick(controller, 1) == BT_FAILURE && !guarded.perform_calls, "a false condition ran the child")
	gate.invert = TRUE
	TEST_ASSERT_EQUAL(gate.tick(controller, 1), BT_SUCCESS, "an inverted false condition did not run the child")

	var/datum/bt_node/decorator/test_condition/watcher = allocate(/datum/bt_node/decorator/test_condition)
	watcher.child = allocate(/datum/bt_node/ai_behavior/test/running_once)
	watcher.observer_abort = BT_ABORT_SELF
	controller.behavior_nodes = list(watcher)
	watcher.finalize_node(controller, list())
	TEST_ASSERT_EQUAL(watcher.tick(controller, 1), BT_RUNNING, "the watched child did not start")
	watcher.condition_result = FALSE
	watcher.poll_condition(controller)
	TEST_ASSERT(controller.cancelled_during_tick && !watcher.child_active, "losing the watched condition did not abort the running child")
	controller.behavior_nodes = null

/datum/unit_test/behavior_tree_object_search_suspension/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, pair[1])
	var/obj/item/device/radio/intercom/IC = allocate(/obj/item/device/radio/intercom, pair[2])
	var/datum/ai_controller/controller = Q.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the queen spider has no AI controller")

	controller.blackboard[BB_TARGET] = IC
	Q.adjustBruteLoss(10)
	TEST_ASSERT(!Q.search_objects && Q.ai_search_objects_suspended, "damage did not suspend object searching")
	TEST_ASSERT(!controller.blackboard[BB_TARGET], "damage left the object target on the blackboard")

	controller.blackboard[BB_TARGET] = IC
	Q.vision_range = Q.idle_vision_range + 3
	IC.forceMove(allocate(/obj/effect/spider/cocoon, pair[2]))
	for(var/i in 1 to 3)
		controller.SelectBehaviors(1)
		if(controller.blackboard[BB_TARGET] != IC)
			break
	TEST_ASSERT(controller.blackboard[BB_TARGET] != IC, "a cocooned target stayed on the blackboard")
	TEST_ASSERT(Q.vision_range == Q.idle_vision_range && !Q.ai_search_objects_suspended, "dropping a target did not restore the idle vision range and object searching")

	Q.search_objects = 0
	Q.ai_search_objects_suspended = TRUE
	controller.blackboard[BB_TARGET] = null
	controller.default_acquire_node.perform(1, controller)
	TEST_ASSERT(Q.search_objects == initial(Q.search_objects) && !Q.ai_search_objects_suspended, "object searching was not restored once no target was left")

	var/mob/living/simple_animal/mouse/holder = allocate(/mob/living/simple_animal/mouse, pair[2])
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/snack = allocate(/obj/item/weapon/reagent_containers/food/snacks/cracker, holder)
	var/datum/target_source/food/source = allocate(/datum/target_source/food)
	TEST_ASSERT(source.is_reachable_target(null, Q, snack, 7), "a snack held by a visible mob was considered unreachable")
	snack.forceMove(allocate(/obj/effect/spider/cocoon, pair[2]))
	TEST_ASSERT(!source.is_reachable_target(null, Q, snack, 7), "a contained snack stayed reachable")

/datum/unit_test/behavior_tree_cocoon_guard/start()
	var/turf/target_turf = get_step(get_test_centre(), EAST)
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, get_test_centre())
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/S = allocate(/obj/item/weapon/reagent_containers/food/snacks/cracker, target_turf)
	allocate(/obj/effect/spider/cocoon, target_turf)

	Q.spin_cocoon(S)
	TEST_ASSERT(S.loc == target_turf, "a target on an already cocooned turf was moved again")
	var/cocoons = 0
	for(var/obj/effect/spider/cocoon/found in target_turf)
		cocoons++
	TEST_ASSERT_EQUAL(cocoons, 1, "spin_cocoon nested cocoons")

/datum/unit_test/behavior_tree_movement_cadence/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	B.move_to_delay = 2
	var/datum/ai_controller/controller = allocate(/datum/ai_controller, B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	TEST_ASSERT(istype(movement), "the controller has no basic movement adapter")

	// Step delays are measured in deciseconds, not world ticks.
	var/expected = 2
	var/actual = movement.get_step_interval(controller)
	if(abs(actual - expected) > 0.001)
		TEST_FAIL("step interval [actual] does not match the legacy [expected] ds for move_to_delay 2")

/datum/unit_test/behavior_tree_pacify_aura_gate/start()
	var/turf/from_turf = get_test_turf(3, 4)
	var/turf/to_turf = get_test_turf(4, 4)
	var/turf/prey_turf = get_test_turf(5, 4)
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, from_turf)
	var/mob/living/simple_animal/capybara/K = null
	var/mob/living/carbon/monkey/prey = null
	var/failure = null
	if(B.is_pacified())
		failure = "a mob with no pacify aura nearby was already pacified"
	else
		K = allocate(/mob/living/simple_animal/capybara, to_turf)
		if(!(K in pacify_aura_mobs))
			failure = "the capybara's aura was not registered"
		else if(!B.is_pacified())
			failure = "an adjacent pacify aura did not pacify the mob"
		else
			prey = allocate(/mob/living/carbon/monkey, prey_turf)
			prey.maxHealth = 100000
			prey.health = 100000
			B.GiveTarget(prey)
			B.ai_controller.SelectBehaviors(1)
			if(B.ai_controller.ai_movement.has_path(B.ai_controller))
				failure = "a pacified hostile still seeded a chase path"
			else if(prey.health != prey.maxHealth)
				failure = "a pacified hostile attacked its target"
			else
				K.set_pacify_aura(FALSE)
				if(K in pacify_aura_mobs)
					failure = "clearing the aura left the mob in the registry"
				else if(B.is_pacified())
					failure = "the mob stayed pacified after the aura was cleared"
				else
					// The controller keeps the aura answer for AI_SCAN_INTERVAL;
					// unit tests get no real time, so expire it by hand.
					B.ai_controller.next_pacified_check = 0
					B.ai_controller.SelectBehaviors(1)
					if(!B.ai_controller.ai_movement.has_path(B.ai_controller))
						failure = "the unpacified hostile did not resume planning"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_target_bridge/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, pair[2])
	var/datum/ai_controller/controller = B.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the bear has no AI controller")

	B.adjustBruteLoss(5)
	TEST_ASSERT(controller.blackboard[BB_TARGET] == prey && B.target == prey, "damage did not acquire the nearby target on both the tree and the legacy var")
	B.LoseTarget()
	TEST_ASSERT(!controller.blackboard[BB_TARGET] && !B.target, "LoseTarget() left a target behind")
	B.GiveTarget(prey)
	TEST_ASSERT(controller.blackboard[BB_TARGET] == prey && B.target == prey && B.ai_has_target(), "GiveTarget() did not seed the tree and the legacy var")

/datum/unit_test/behavior_tree_wolf_pack_target/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/wolf/alpha = allocate(/mob/living/simple_animal/hostile/wolf, pair[1])
	var/mob/living/simple_animal/hostile/wolf/pack = allocate(/mob/living/simple_animal/hostile/wolf, pair[2])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, pair[2])
	prey.maxHealth = 1000000
	prey.health = 1000000
	if(!alpha.ai_controller)
		alpha.use_hostile_tree()
	var/datum/ai_controller/pack_controller = pack.ai_controller || pack.use_hostile_tree()
	alpha.pack_alpha = alpha
	pack.pack_alpha = alpha

	alpha.target = prey
	alpha.AttackingTarget()
	TEST_ASSERT(pack_controller.blackboard[BB_TARGET] == prey, "the pack member's tree did not receive the alpha's target")

/datum/unit_test/behavior_tree_capsule_and_logout_gates/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, pair[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, pair[2])
	for(var/pawn_type in list(/mob/living/simple_animal/hostile/bear, /mob/living/simple_animal/cat))
		var/mob/living/simple_animal/pawn = allocate(pawn_type, pair[1])
		var/obj/item/device/mobcapsule/capsule = allocate(/obj/item/device/mobcapsule, pair[2])
		var/datum/ai_controller/controller = pawn.ai_controller
		TEST_ASSERT_NOTNULL(controller, "[pawn_type] has no AI controller")
		controller.blackboard[BB_TARGET] = prey
		TEST_ASSERT_EQUAL(capsule.insert(pawn, user), 1, "the capsule refused [pawn_type]")
		TEST_ASSERT(controller.ai_status == AI_STATUS_OFF && !controller.blackboard[BB_TARGET], "a captured [pawn_type] kept its AI or its target")
		controller.on_pawn_logout(pawn)
		TEST_ASSERT_EQUAL(controller.ai_status, AI_STATUS_OFF, "a logout event re-enabled the AI of a captured [pawn_type]")
		capsule.dump_contents(user)
		TEST_ASSERT_EQUAL(controller.ai_status, AI_STATUS_ON, "a released [pawn_type] did not resume its AI")

	var/mob/living/simple_animal/snail/S = allocate(/mob/living/simple_animal/snail, pair[1])
	S.recoil()
	TEST_ASSERT_EQUAL(S.ai_controller.ai_status, AI_STATUS_OFF, "the recoiling snail kept its AI on")
	S.ai_controller.on_pawn_logout(S)
	TEST_ASSERT_EQUAL(S.ai_controller.ai_status, AI_STATUS_OFF, "a logout event woke a snail that is hiding in its shell")

/datum/unit_test/behavior_tree_death_and_revive/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + BT_TEST_CHASE_START_DISTANCE])
	var/datum/ai_controller/controller = B.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the bear has no AI controller")
	var/datum/bt_node/ai_behavior/move_to_target/chase = unit_test_bt_find_chase_node(controller)
	TEST_ASSERT_NOTNULL(chase, "the bear tree has no chase leaf")

	B.GiveTarget(prey)
	controller.SelectBehaviors(1)
	TEST_ASSERT(chase.chase_target == prey, "the chase did not start on the prey")
	controller.on_pawn_death(B)
	TEST_ASSERT(!controller.blackboard[BB_TARGET] && !chase.chase_target, "an OFF controller kept its target state")
	TEST_ASSERT(B.target == prey, "death cleared the legacy target var; the base kept it")
	controller.set_ai_status(AI_STATUS_ON)
	controller.SelectBehaviors(1)
	TEST_ASSERT(controller.blackboard[BB_TARGET] == prey, "the re-enabled controller did not acquire the prey again")

	B.death()
	TEST_ASSERT_EQUAL(controller.ai_status, AI_STATUS_OFF, "death left the controller running")
	B.revive()
	B.Life()
	TEST_ASSERT_EQUAL(controller.ai_status, AI_STATUS_ON, "revive left the controller parked")

/datum/unit_test/behavior_tree_grey_health_stances/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/humanoid/grey/soldier/heavy/heavy = allocate(/mob/living/simple_animal/hostile/humanoid/grey/soldier/heavy, pair[1])
	var/mob/living/simple_animal/hostile/humanoid/grey/soldier/space/ranged/trooper = allocate(/mob/living/simple_animal/hostile/humanoid/grey/soldier/space/ranged, pair[2])
	var/datum/bt_node/ai_behavior/grey_heavy_shield/shield = allocate(/datum/bt_node/ai_behavior/grey_heavy_shield)
	var/datum/bt_node/ai_behavior/grey_space_ranged_stance/stance = allocate(/datum/bt_node/ai_behavior/grey_space_ranged_stance)
	TEST_ASSERT(heavy.ai_controller && trooper.ai_controller, "the greys have no AI controller")

	heavy.health = GREY_HEAVY_SHIELD_HEALTH - 10
	shield.perform(1, heavy.ai_controller)
	TEST_ASSERT(heavy.shield_up, "the shield did not raise below the health line")
	heavy.health = GREY_HEAVY_SHIELD_HEALTH + 10
	shield.perform(1, heavy.ai_controller)
	TEST_ASSERT(!heavy.shield_up, "the shield did not lower above the health line")

	trooper.health = GREY_SPACE_RANGED_DEFENSIVE_HEALTH - 10
	stance.perform(1, trooper.ai_controller)
	TEST_ASSERT(trooper.defensive_stance && trooper.retreat_distance == GREY_SPACE_RANGED_DEFENSIVE_DISTANCE, "the wounded trooper did not back off")
	trooper.health = GREY_SPACE_RANGED_DEFENSIVE_HEALTH + 10
	stance.perform(1, trooper.ai_controller)
	TEST_ASSERT(!trooper.defensive_stance && trooper.retreat_distance == GREY_SPACE_RANGED_FIRE_DISTANCE, "the healed trooper did not return to the firing line")

/// External MoveToTarget() callers must get a path queued now, not after the
/// next plan pass.
/datum/unit_test/behavior_tree_move_to_target_seeds_path/start()
	// A clear four-tile corridor along the middle row of the test area.
	var/turf/base = get_test_turf(1, 4)
	var/turf/prey_turf = get_test_turf(5, 4)

	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, base)
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, prey_turf)
	var/datum/ai_controller/controller = B.ai_controller
	TEST_ASSERT(controller && controller.ai_movement, "the bear has no AI movement adapter")

	var/failure = null
	B.GiveTarget(prey)
	B.MoveToTarget()
	if(!controller.ai_movement.has_path(controller))
		failure = "MoveToTarget() did not seed a path immediately"
	controller.ai_movement.stop_moving_towards(controller)
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_path_reused_while_goal_unchanged/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, pair[2])
	var/datum/ai_controller/controller = allocate(/datum/ai_controller, B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	TEST_ASSERT(istype(movement), "the controller has no basic movement adapter")

	var/failure = null
	if(!movement.start_moving_towards(controller, prey))
		failure = "the adapter could not start moving"
	else if(movement.needs_repath(controller, prey))
		failure = "the cached path was invalidated while the target stood still"
	else
		prey.forceMove(pair[1])
		// A route is rebuilt at most once per AI_SCAN_INTERVAL, however short the pass.
		if(movement.needs_repath(controller, prey))
			failure = "a moving target rebuilt the path inside the search interval"
		else
			movement.path_built_at[controller] -= AI_SCAN_INTERVAL
			if(!movement.needs_repath(controller, prey))
				failure = "moving the target out of the path goal did not invalidate the path"

	movement.stop_moving_towards(controller)
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_ranged_chases_to_min_distance/start()
	var/mob/living/simple_animal/hostile/asteroid/goliath/goliath
	var/datum/ai_controller/controller = unit_test_bt_engage(/mob/living/simple_animal/hostile/asteroid/goliath, /mob/living/carbon/monkey, get_test_turf(1, 4), get_test_turf(5, 4))
	goliath = controller.pawn
	// The first tick may take the ranged attack branch; the second must chase.
	controller.SelectBehaviors(1)
	controller.SelectBehaviors(1)
	TEST_ASSERT(get_dist(goliath, controller.blackboard[BB_TARGET]) > goliath.minimum_distance, "the test setup put the prey inside minimum_distance")
	TEST_ASSERT(controller.ai_movement.has_path(controller) || (controller in ai_movement_active), "the ranged goliath held position instead of chasing")

/datum/unit_test/behavior_tree_melee_retreat/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/datum/ai_controller/controller = unit_test_bt_engage(/mob/living/simple_animal/hostile/spacehog, /mob/living/carbon/monkey, pair[1], pair[2])
	var/mob/living/simple_animal/hostile/hog = controller.pawn
	var/mob/living/prey = controller.blackboard[BB_TARGET]
	hog.retreat_distance = 8
	controller.SelectBehaviors(1)
	TEST_ASSERT(controller.ai_movement.has_path(controller), "a melee mob inside retreat_distance did not back off")
	TEST_ASSERT(prey.health < prey.maxHealth, "the melee mob did not attack the adjacent target before retreating")

/datum/unit_test/behavior_tree_spiderling_flees/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/datum/ai_controller/controller = unit_test_bt_engage(/mob/living/simple_animal/hostile/giant_spider/spiderling, /mob/living/carbon/human, pair[1], pair[2])
	var/mob/living/simple_animal/hostile/spider = controller.pawn
	controller.SelectBehaviors(1)
	TEST_ASSERT(spider.retreat_distance == 10, "the spiderling did not enter its flee stance")
	TEST_ASSERT(controller.ai_movement.has_path(controller), "the spiderling did not move away from the threat")

/datum/unit_test/behavior_tree_path_sources
	var/list/received_path = null

/datum/unit_test/behavior_tree_path_sources/proc/on_path(list/path)
	received_path = path

/datum/unit_test/behavior_tree_path_sources/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + BT_TEST_CHASE_START_DISTANCE])
	var/datum/ai_controller/controller = allocate(/datum/ai_controller, B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	TEST_ASSERT(istype(movement) && SSpathfinder && SSpathfinder.mobs, "the movement adapter or the pathfinder subsystem is missing")

	// With every pathfinder slot taken, get_path_to() would stoplag() until one frees up; the adapter must take one greedy step instead.
	var/old_run = SSpathfinder.mobs.run
	SSpathfinder.mobs.run = SSpathfinder.mobs.lcount
	var/started = movement.start_moving_towards(controller, line[2])
	SSpathfinder.mobs.run = old_run
	TEST_ASSERT(started, "the adapter did not start moving on a busy pathfinder")
	TEST_ASSERT(length(movement.paths[controller]) == 1, "the adapter did not fall back to a single greedy step on a busy pathfinder")
	movement.stop_moving_towards(controller)

	var/datum/path_request/request = allocate(/datum/path_request)
	request.caller = B
	request.target = line[2]
	request.skip_first = FALSE
	request.on_finish = new /callback(src, nameof(src::on_path()))
	SSpathfinder.queue_path(request)
	TEST_ASSERT((request in SSpathfinder.requests), "the async request was not queued")
	SSpathfinder.requests -= request
	SSpathfinder.process_request(request)
	TEST_ASSERT(length(received_path), "the async path request returned no path")

	TEST_ASSERT(islist(movement.try_direct_path(controller, prey)), "the open corridor did not produce a direct path")
	allocate(/obj/structure/table, line[2])
	TEST_ASSERT(!movement.try_direct_path(controller, prey), "a blocked corridor still produced a direct path")

/// Deletes a bear that is walking to its prey and returns what is left of its controller and movement.
/datum/unit_test/proc/unit_test_bt_delete_walking_bear(busy_pathfinder)
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = new(line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + BT_TEST_CHASE_START_DISTANCE])
	var/datum/ai_controller/controller = B.ai_controller || B.use_hostile_tree()
	var/list/refs = list("\ref[controller]", "\ref[controller.ai_movement]", "\ref[controller.default_acquire_node]")
	var/obj/structure/table/barrier = busy_pathfinder ? allocate(/obj/structure/table, line[2]) : null
	var/old_run = SSpathfinder.mobs.run
	if(busy_pathfinder)
		SSpathfinder.mobs.run = SSpathfinder.mobs.lcount
	var/started = controller.ai_movement.start_moving_towards(controller, prey)
	SSpathfinder.mobs.run = old_run
	controller = null
	qdel(B)
	B = null
	qdel(barrier)
	qdel(prey)
	var/list/left = list()
	for(var/ref in refs)
		var/datum/survivor = locate(ref)
		if(survivor?.gcDestroyed)
			left += "[survivor.type]"
	return started ? left : list("the bear never started walking")

/datum/unit_test/behavior_tree_deleted_walker_is_freed/start()
	var/list/left = unit_test_bt_delete_walking_bear(FALSE)
	TEST_ASSERT(!length(left), "a bear deleted mid-walk left behind: [jointext(left, ", ")]")
	left = unit_test_bt_delete_walking_bear(TRUE)
	TEST_ASSERT(!length(left), "a bear deleted while its route was queued left behind: [jointext(left, ", ")]")

/datum/unit_test/behavior_tree_complex_destructive_smash/start()
	var/turf/blocked = get_test_turf(4, 4)
	var/mob/living/simple_animal/complex/bear/B = allocate(/mob/living/simple_animal/complex/bear, get_test_turf(3, 4))
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, get_test_turf(5, 4))
	var/obj/structure/table/barrier = allocate(/obj/structure/table, blocked)
	var/datum/ai_controller/controller = B.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the bear has no AI controller")

	B.nutrition = 0
	B.food_target = prey
	var/datum/bt_node/ai_behavior/complex_action/complex_hunt/node = allocate(/datum/bt_node/ai_behavior/complex_action/complex_hunt)
	node.perform(1, controller)
	TEST_ASSERT(QDELETED(barrier) || barrier.loc != blocked, "a destructive complex animal did not smash the table blocking its prey")

/proc/unit_test_bt_pass_lengths()
	return list(0.25, 1, 2)

/// Unit tests get no real time, so world.time never moves between simulated
/// passes; forget the interval's same-pass memo so the next due() banks again.
/proc/unit_test_bt_next_pass(datum/ai_interval/interval)
	if(interval)
		interval.banked_at = null

/// SPT_PROB_PER() keeps the chance of a "percent per N seconds" roll over any N
/// seconds, never passes at 0 or less, always passes at 100 or more, and never
/// raises a negative base to a fractional power.
/datum/unit_test/behavior_tree_spt_prob_per/start()
	for(var/i in 1 to 50)
		if(SPT_PROB_PER(0, 2, 1) || SPT_PROB_PER(-30, 2, 1))
			return TEST_FAIL("a chance of 0 or less passed")
		if(!SPT_PROB_PER(100, 2, 0.25) || !SPT_PROB_PER(250, 2, 1))
			return TEST_FAIL("a chance of 100 or more failed")
	if(abs(SPT_PROB_RATE(0.3, 2 / 2) - 0.3) > 0.0001)
		return TEST_FAIL("a whole period does not keep the chance")
	if(abs((1 - (1 - SPT_PROB_RATE(0.3, 1 / 2)) ** 2) - 0.3) > 0.0001)
		return TEST_FAIL("two 1 s rolls of a 2 s chance do not add up to it")
	if(abs((1 - (1 - SPT_PROB_RATE(0.3, 0.25 / 2)) ** 8) - 0.3) > 0.0001)
		return TEST_FAIL("eight 0.25 s rolls of a 2 s chance do not add up to it")

/// An interval pays out once per interval of elapsed time whatever the pass
/// length, also when passes land a world tick early or late, never on two
/// passes in a row, and only once after a long gap.
/datum/unit_test/behavior_tree_ai_interval/start()
	for(var/pass_length in unit_test_bt_pass_lengths())
		var/datum/ai_interval/interval = allocate(/datum/ai_interval)
		var/dues = 0
		for(var/i in 1 to round(20 / pass_length))
			unit_test_bt_next_pass(interval)
			if(interval.due(pass_length, 2 SECONDS))
				dues++
		if(dues != 10)
			return TEST_FAIL("[dues] payouts in 20 s of [pass_length] s passes, expected 10")

	// 0.25 s controller passes land 0.231 or 0.264 s apart at tick_lag 0.33.
	var/datum/ai_interval/jitter = allocate(/datum/ai_interval)
	var/dues = 0
	var/last_due = -100
	for(var/i in 1 to 160)
		unit_test_bt_next_pass(jitter)
		if(jitter.due(pick(0.231, 0.264), 2 SECONDS))
			if(i - last_due < 2)
				return TEST_FAIL("the interval paid out on two passes in a row")
			last_due = i
			dues++
	if(dues < 19 || dues > 21)
		return TEST_FAIL("[dues] payouts in about 40 s of jittery 0.25 s passes")

	var/datum/ai_interval/gap = allocate(/datum/ai_interval)
	unit_test_bt_next_pass(gap)
	TEST_ASSERT(gap.due(60, 2 SECONDS), "the interval did not pay out after a long gap")
	unit_test_bt_next_pass(gap)
	if(gap.due(0.25, 2 SECONDS))
		return TEST_FAIL("a long gap made the interval pay out twice in a row")
	// Leaves asking again in the same world tick share the first answer.
	var/answer = gap.due(1, 2 SECONDS)
	if(gap.due(1, 2 SECONDS) != answer || gap.due(1, 2 SECONDS) != answer)
		return TEST_FAIL("asking twice in one pass banked the time twice")

/// Returns a floor turf whose four cardinal neighbours are clear: the centre of the
/// test area.
/datum/unit_test/proc/unit_test_bt_clear_block()
	return get_test_centre()

/datum/unit_test/behavior_tree_wander_interval/start()
	var/turf/T = unit_test_bt_clear_block()
	var/failure = null
	var/datum/bt_node/ai_behavior/wander/node = allocate(/datum/bt_node/ai_behavior/wander)
	for(var/mob_type in list(/mob/living/simple_animal/cow, /mob/living/simple_animal/chicken, /mob/living/simple_animal/corgi, /mob/living/simple_animal/hostile/carp, /mob/living/simple_animal/hostile/bear))
		for(var/pass_length in unit_test_bt_pass_lengths())
			var/mob/living/simple_animal/animal = allocate(mob_type, T)
			var/datum/ai_controller/controller = animal.ai_controller
			if(!controller && istype(animal, /mob/living/simple_animal/hostile))
				var/mob/living/simple_animal/hostile/hostile_animal = animal
				controller = hostile_animal.use_hostile_tree()
			if(!controller || !(locate(/datum/bt_node/ai_behavior/wander) in controller.behavior_nodes))
				failure = "[mob_type] has no wander leaf in its tree"
			else if(!animal.wander)
				failure = "[mob_type] lost its pre-port `wander`"
			else
				var/interval = animal.turns_per_move * 2 SECONDS
				var/steps = 0
				var/elapsed = 0
				while(elapsed < 3 * interval)
					unit_test_bt_next_pass(animal.ai_wander_interval)
					animal.forceMove(T)
					if(node.perform(pass_length, controller) == AI_BEHAVIOR_SUCCEEDED)
						steps++
					elapsed += pass_length SECONDS
				if(steps != 3)
					failure = "[mob_type] stepped [steps] times in [elapsed / 10] s of [pass_length] s passes, expected 3 (one per [interval / 10] s)"
			qdel(animal) // Each animal goes before the next one wanders from the same turf
			if(failure)
				break
		if(failure)
			break
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_wander_skips_suspended_time/start()
	var/mob/living/simple_animal/cow/cow = allocate(/mob/living/simple_animal/cow, get_test_centre())
	var/datum/bt_node/ai_behavior/wander/node = allocate(/datum/bt_node/ai_behavior/wander)
	node.last_pass = world.time - 60 SECONDS
	node.perform(0.25, cow.ai_controller)
	TEST_ASSERT(cow.ai_wander_interval.banked <= 0.25 SECONDS, "a wander leaf counted the time its controller was suspended")

/datum/unit_test/behavior_tree_wander_respects_legacy_flags/start()
	var/turf/T = unit_test_bt_clear_block()
	var/mob/living/simple_animal/cow/cow = allocate(/mob/living/simple_animal/cow, T)
	var/datum/ai_controller/controller = cow.ai_controller
	var/datum/bt_node/ai_behavior/wander/node = allocate(/datum/bt_node/ai_behavior/wander)
	node.interval = 1 // every pass
	var/failure = null
	if(!controller)
		failure = "the cow has no controller"
	else
		cow.wander = FALSE
		unit_test_bt_next_pass(cow.ai_wander_interval)
		if(node.perform(1, controller) != AI_BEHAVIOR_FAILED)
			failure = "a mob with `wander` off still wandered"
		cow.wander = TRUE
		cow.stop_automated_movement = TRUE
		unit_test_bt_next_pass(cow.ai_wander_interval)
		if(!failure && node.perform(1, controller) != AI_BEHAVIOR_FAILED)
			failure = "a mob with `stop_automated_movement` set still wandered"
		cow.stop_automated_movement = FALSE
		controller.blackboard[BB_TARGET] = cow
		unit_test_bt_next_pass(cow.ai_wander_interval)
		if(!failure && node.perform(1, controller) != AI_BEHAVIOR_FAILED)
			failure = "a mob with a target still wandered"
		controller.blackboard.Remove(BB_TARGET)
		unit_test_bt_next_pass(cow.ai_wander_interval)
		if(!failure && node.perform(1, controller) != AI_BEHAVIOR_SUCCEEDED)
			failure = "a free mob did not wander"
		if(!failure)
			cow.forceMove(T)
			cow.turns_per_move = 1
			cow.turns_since_move = 5
			cow.Life()
			if(get_turf(cow) != T || cow.turns_since_move != 5)
				failure = "Life() wandered a mob that has a controller"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_idle_walkers_ported/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/chick/C = allocate(/mob/living/simple_animal/chick, pair[1])
	var/mob/living/simple_animal/capybara/K = allocate(/mob/living/simple_animal/capybara, pair[2])
	var/failure = null
	if(!C.ai_controller || !(locate(/datum/bt_node/ai_behavior/wander) in C.ai_controller.behavior_nodes))
		failure = "the chick does not wander through its tree"
	else if(!C.wander)
		failure = "the chick lost its pre-port `wander`"
	else if(!K.ai_controller || !(locate(/datum/bt_node/ai_behavior/wander) in K.ai_controller.behavior_nodes))
		failure = "the capybara does not wander through its tree"
	else if(!K.wander)
		failure = "the capybara lost its pre-port `wander`"
	else
		K.lying = TRUE
		K.wander = FALSE
		K.update_icons()
		K.Move(get_step(K, EAST))
		if(!K.wander)
			failure = "the capybara did not resume wandering when it got up"
		C.Life()
		if(C.amount_grown <= 0)
			failure = "the chick stopped growing after the tree install"
	if(failure)
		TEST_FAIL(failure)

/// Counts full scans. A subtype of the retaliate source, so the retaliate rules
/// (hostile switch, empty enemies list) decide whether the scan runs at all.
/datum/target_source/enemies/retaliate/unit_test_counter
	var/scans = 0
	/// unit_test_bt_pass_index at each scan.
	var/list/scan_passes = list()

/datum/target_source/enemies/retaliate/unit_test_counter/scan_candidates(datum/ai_controller/controller, mob/living/pawn, search_range)
	scans++
	scan_passes += unit_test_bt_pass_index
	return ..()

/mob/living/simple_animal/hostile/retaliate/clown/unit_test_list_counter
	var/lists = 0

/mob/living/simple_animal/hostile/retaliate/clown/unit_test_list_counter/ListTargets()
	lists++
	return ..()

/// Counts full scans of the plain enemies source and never finds anything.
/datum/target_source/enemies/unit_test_counter
	var/scans = 0
	/// unit_test_bt_pass_index at each scan.
	var/list/scan_passes = list()

/datum/target_source/enemies/unit_test_counter/scan_candidates(datum/ai_controller/controller, mob/living/pawn, search_range)
	scans++
	scan_passes += unit_test_bt_pass_index
	return list()

/// Counts full scans of the plain enemies source and finds normally.
/datum/target_source/enemies/unit_test_finding_counter
	var/scans = 0

/datum/target_source/enemies/unit_test_finding_counter/scan_candidates(datum/ai_controller/controller, mob/living/pawn, search_range)
	scans++
	return ..()

/// Number of the simulated pass unit_test_bt_pass() is running.
var/unit_test_bt_pass_index = 0

/// Runs one controller pass of `ds` deciseconds. Unit tests get no real time, so
/// instead of the clock moving forward, every world.time deadline the trees use
/// moves back by `ds`: the finder parallel's repeat slots, the shared attack
/// cooldown, leaf cooldowns, the smash, idle-work and ability deadlines,
/// decorator poll times and the pacify cache; the pawn's action and wander
/// intervals bank the pass as a new tick.
/proc/unit_test_bt_pass(datum/ai_controller/controller, ds = SS_WAIT_AI_CONTROLLERS)
	unit_test_bt_pass_index++
	// /datum/ai_interval banks once per world tick; each simulated pass is a new one.
	if(istype(controller.pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = controller.pawn
		unit_test_bt_next_pass(animal.ai_action_interval)
		unit_test_bt_next_pass(animal.ai_wander_interval)
	controller.SelectBehaviors(ds / 10)
	unit_test_bt_shift_deadlines(controller, ds)

/// Moves every world.time deadline of the controller and its tree back by `ds`
/// (a simulated pass of `ds` deciseconds).
/proc/unit_test_bt_shift_deadlines(datum/ai_controller/controller, ds = SS_WAIT_AI_CONTROLLERS)
	if(QDELETED(controller) || !controller.blackboard)
		return
	if(!isnull(controller.blackboard[BB_NEXT_ATTACK_TIME]))
		controller.blackboard[BB_NEXT_ATTACK_TIME] -= ds
	if(!isnull(controller.blackboard[BB_RETREAT_RECHECK]))
		controller.blackboard[BB_RETREAT_RECHECK] -= ds
	if(!isnull(controller.blackboard[BB_PATH_RETRY_AT]))
		controller.blackboard[BB_PATH_RETRY_AT] -= ds
	controller.next_pacified_check -= ds
	controller.validated_at -= ds
	if(istype(controller.pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/chaser = controller.pawn
		chaser.interest_since -= ds
		chaser.interest_checked -= ds
		chaser.interest_from -= ds
		chaser.last_moved -= ds
	if(controller.next_pass_time)
		controller.next_pass_time -= ds
	var/list/to_visit = controller.behavior_nodes ? controller.behavior_nodes.Copy() : list()
	var/index = 1
	while(index <= length(to_visit))
		var/datum/bt_node/node = to_visit[index++]
		if(istype(node, /datum/bt_node/composite/parallel))
			var/datum/bt_node/composite/parallel/P = node
			if(P.secondary_ready_at)
				for(var/i in 1 to length(P.secondary_ready_at))
					if(!isnull(P.secondary_ready_at[i]))
						P.secondary_ready_at[i] -= ds
		if(istype(node, /datum/bt_node/ai_behavior))
			var/datum/bt_node/ai_behavior/leaf = node
			leaf.next_perform_time -= ds
		if(istype(node, /datum/bt_node/ai_behavior/smash_surroundings))
			var/datum/bt_node/ai_behavior/smash_surroundings/smash = node
			smash.next_smash_time -= ds
		if(istype(node, /datum/bt_node/ai_behavior/idle_work))
			var/datum/bt_node/ai_behavior/idle_work/work = node
			work.next_work_time -= ds
		if(istype(node, /datum/bt_node/decorator))
			var/datum/bt_node/decorator/watch = node
			watch.last_poll_time -= ds
		if(istype(node, /datum/bt_node/ai_behavior/use_ability))
			var/datum/bt_node/ai_behavior/use_ability/ability_leaf = node
			if(ability_leaf.ability)
				ability_leaf.ability.next_use_time -= ds
				ability_leaf.ability.used_at -= ds
		var/list/children = node.get_children()
		if(children)
			to_visit += children

/// Every acquire_target leaf of a resolved tree, each with TRUE when it sits in
/// the repeated secondary slot of a staggered finder parallel (assoc).
/proc/unit_test_bt_finders(list/roots)
	var/list/found = list()
	var/list/to_visit = list()
	var/list/on_side = list()
	for(var/datum/bt_node/root in roots)
		to_visit += root
		on_side[root] = FALSE
	var/index = 1
	while(index <= length(to_visit))
		var/datum/bt_node/node = to_visit[index++]
		var/side = on_side[node]
		if(istype(node, /datum/bt_node/ai_behavior/acquire_target))
			found[node] = side
		var/list/children = node.get_children()
		if(!children)
			continue
		var/datum/bt_node/composite/parallel/P = istype(node, /datum/bt_node/composite/parallel) ? node : null
		for(var/i in 1 to length(children))
			var/datum/bt_node/child = children[i]
			to_visit += child
			if(P && i > 1)
				on_side[child] = P.repeat_secondary && P.stagger_secondary && P.repeat_secondary_delay >= BT_FIND_TARGET_RATE
			else
				on_side[child] = side
	return found

/// Checks one resolved tree: exactly one finder per (target key, target source),
/// every finder on the side. Returns a failure string or null.
/proc/unit_test_bt_check_finders(name, list/roots)
	var/list/finders = unit_test_bt_finders(roots)
	if(!length(finders))
		return "[name] has no target finder"
	var/list/seen = list()
	for(var/datum/bt_node/ai_behavior/acquire_target/finder in finders)
		if(!finders[finder])
			return "[name] has a finder ([finder.target_source_type]) outside the side slot of a finder parallel"
		var/kind = "[finder.target_key]|[finder.target_source_type]"
		if(seen[kind])
			return "[name] has more than one finder for [kind]"
		seen[kind] = TRUE
	return null

/// In every hostile tree exactly one node searches for each kind of target, and
/// it runs on the side (the repeated secondary slot of the finder parallel); the
/// combat leaves only read the stored target.
/datum/unit_test/behavior_tree_single_finder_per_tree/start()
	var/list/trees = list(
		"bt_hostile_combat_tree" = bt_hostile_combat_tree(),
		"bt_hostile_combat_tree(retaliate)" = bt_hostile_combat_tree(/datum/target_source/enemies/retaliate),
		"bt_basic_hostile_tree" = bt_basic_hostile_tree(),
		"bt_ranged_hostile_tree" = bt_ranged_hostile_tree(retreat_distance = 3),
		"bt_idle_hostile_tree" = bt_idle_hostile_tree(),
		"bt_idle_hostile_work_tree" = bt_idle_hostile_work_tree(),
		"bt_idle_hostile_work_tree(ranged)" = bt_idle_hostile_work_tree(ranged = TRUE, retreat_distance = 2),
		"bt_fleeing_hostile_tree" = bt_fleeing_hostile_tree(),
		"bt_companion_hostile_tree" = bt_companion_hostile_tree(),
		"bt_hunting_idle_tree" = bt_hunting_idle_tree(/mob/living/simple_animal/mouse),
		"bt_hazard_hostile_tree" = bt_hazard_hostile_tree(/obj/machinery/space_heater/campfire),
		"bt_hex_tree" = bt_hex_tree(),
		"bt_corgi_tree" = bt_corgi_tree(),
		"bt_mouse_tree" = bt_mouse_tree(),
		"bt_spiderling_tree" = bt_spiderling_tree(),
		"bt_hog_tree" = bt_hog_tree(),
		"bt_gourmonger_tree" = bt_gourmonger_tree(),
		"bt_grue_tree" = bt_grue_tree(),
		"bt_mining_drone_tree" = bt_mining_drone_tree(),
		"bt_grey_heavy_tree" = bt_grey_heavy_tree(2),
		"bt_grey_space_ranged_tree" = bt_grey_space_ranged_tree(5),
		"bt_grey_leader_tree" = bt_grey_leader_tree(8),
		"bt_lich_tree" = bt_lich_tree(3),
	)
	var/failure = null
	for(var/name in trees)
		var/datum/ai_controller/controller = allocate(/datum/ai_controller)
		controller.behavior_nodes = list(trees[name])
		controller.initialize_behavior_tree()
		failure = unit_test_bt_check_finders(name, controller.behavior_nodes)
		if(!failure && !controller.default_acquire_node)
			failure = "[name] has no default acquire node for find_target_now()"
		if(failure)
			return TEST_FAIL(failure)

	// Trees built inline in New(): check the installed controllers.
	var/list/pair = unit_test_bt_floor_pair()
	for(var/mob_type in list(/mob/living/simple_animal/hostile/giant_spider/nurse, /mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, /mob/living/simple_animal/hostile/deer))
		var/mob/living/simple_animal/M = allocate(mob_type, pair[1])
		if(!M.ai_controller)
			failure = "[mob_type] has no AI controller"
		else
			failure = unit_test_bt_check_finders("[mob_type]", M.ai_controller.behavior_nodes)
		if(failure)
			return TEST_FAIL(failure)

/// An idle hostile mob runs at most one target search per second over many
/// 0.25 s passes: its one finder runs on the side once a second.
/datum/unit_test/behavior_tree_target_scan_paced/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	B.wander = 0
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/bt_node/ai_behavior/acquire_target/node = controller?.default_acquire_node
	TEST_ASSERT_NOTNULL(node, "the bear has no target finder")
	node.target_source_type = /datum/target_source/enemies/unit_test_counter
	var/datum/target_source/enemies/unit_test_counter/source = node.get_target_source()
	// 10 s of 0.25 s passes.
	for(var/i in 1 to 40)
		unit_test_bt_pass(controller)
	var/list/passes = source.scan_passes.Copy()
	if(length(passes) != 10)
		return TEST_FAIL("[length(passes)] target searches in 10 s of 0.25 s passes, expected 10")
	for(var/i in 2 to length(passes))
		if(passes[i] - passes[i - 1] != 4)
			return TEST_FAIL("two searches were [passes[i] - passes[i - 1]] passes apart, expected 4 (1 s)")

/datum/unit_test/behavior_tree_retaliate_scan_gate/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/retaliate/clown/unit_test_list_counter/C = allocate(/mob/living/simple_animal/hostile/retaliate/clown/unit_test_list_counter, pair[1])
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	C.wander = 0
	var/datum/ai_controller/controller = C.ai_controller
	var/datum/bt_node/ai_behavior/acquire_target/node = controller?.default_acquire_node
	var/failure = null
	if(!node)
		failure = "the clown has no target finder"
	else
		node.target_source_type = /datum/target_source/enemies/retaliate/unit_test_counter
		var/datum/target_source/enemies/retaliate/unit_test_counter/source = node.get_target_source()
		C.enemies = list()
		C.lists = 0
		for(var/i in 1 to 12)
			unit_test_bt_pass(controller)
		if(source.scans || C.lists)
			failure = "an unprovoked retaliator ran [source.scans] scans and listed its targets [C.lists] times in 3 s"
		else if(controller.blackboard[BB_TARGET])
			failure = "an unprovoked retaliator took a target"
		else
			C.hostile = 1
			for(var/i in 1 to 4)
				unit_test_bt_pass(controller)
			if(!source.scans)
				failure = "a hostile retaliator did not scan within 1 s"
			else if(controller.blackboard[BB_TARGET] != M)
				failure = "a hostile retaliator did not take the monkey as its target"
			else
				C.hostile = 0
				unit_test_bt_pass(controller)
				if(controller.blackboard[BB_TARGET])
					failure = "a retaliator kept a non-enemy target after its hostile switch went off"
	if(failure)
		TEST_FAIL(failure)

/// A hostile mob notices a target that appears within 1 s and then attacks it.
/datum/unit_test/behavior_tree_target_acquired_within_second/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	B.wander = 0
	var/datum/ai_controller/controller = B.ai_controller
	var/failure = null
	TEST_ASSERT_NOTNULL(controller, "the bear has no AI controller")
	// Settle into the finder's rhythm with nobody around.
	for(var/i in 1 to 6)
		unit_test_bt_pass(controller)
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	M.maxHealth = 100000
	M.health = 100000
	var/acquired_at = 0
	for(var/i in 1 to 4)
		unit_test_bt_pass(controller)
		if(controller.blackboard[BB_TARGET] == M)
			acquired_at = i
			break
	if(!acquired_at)
		failure = "the bear did not notice an adjacent monkey within 1 s (4 passes)"
	else
		unit_test_bt_pass(controller)
		if(isnull(controller.blackboard[BB_NEXT_ATTACK_TIME]))
			failure = "the bear did not attack the target it acquired"
	if(failure)
		TEST_FAIL(failure)

/// Bear that counts its target hooks.
/mob/living/simple_animal/hostile/bear/unit_test_hooks
	var/acquired_count = 0
	var/lost_count = 0

/mob/living/simple_animal/hostile/bear/unit_test_hooks/ai_target_acquired(atom/target)
	..()
	acquired_count++

/mob/living/simple_animal/hostile/bear/unit_test_hooks/ai_target_lost(atom/target)
	..()
	lost_count++

/datum/unit_test/behavior_tree_dead_target_dropped_once/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/unit_test_hooks/B = allocate(/mob/living/simple_animal/hostile/bear/unit_test_hooks, pair[1])
	B.wander = 0
	var/datum/ai_controller/controller = B.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the bear has no AI controller")
	var/failure = null
	for(var/stage in list("dies", "is deleted"))
		var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
		M.maxHealth = 100000
		M.health = 100000
		B.acquired_count = 0
		B.lost_count = 0
		controller.find_target_now()
		if(controller.blackboard[BB_TARGET] != M || B.acquired_count != 1)
			failure = "the bear did not acquire the monkey (stage: [stage])"
		else
			if(stage == "dies")
				M.death()
			else
				qdel(M)
			for(var/i in 1 to 8)
				unit_test_bt_pass(controller)
			if(controller.blackboard[BB_TARGET] == M)
				failure = "a target that [stage] stayed on the blackboard for 2 s"
			else if(B.lost_count != 1)
				failure = "the loss hook fired [B.lost_count] times when the target [stage]"
			else if(B.target)
				failure = "the legacy target var still points at a target that [stage]"
			else if(B.vision_range != B.idle_vision_range)
				failure = "losing a target that [stage] did not reset the vision range"
		// Each stage starts without the previous stage's monkey.
		if(!QDELETED(M))
			qdel(M)
		if(failure)
			break
	if(failure)
		TEST_FAIL(failure)

/// Mobs woken together do not search on the same pass: each finder starts at
/// its own phase inside the second, and keeps one search per second.
/datum/unit_test/behavior_tree_finder_stagger/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/list/bears = list()
	var/list/sources = list()
	for(var/i in 1 to 2)
		var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[i])
		B.wander = 0
		bears += B
		var/datum/bt_node/ai_behavior/acquire_target/node = B.ai_controller?.default_acquire_node
		TEST_ASSERT_NOTNULL(node, "a bear has no target finder")
		node.target_source_type = /datum/target_source/enemies/unit_test_counter
		sources += node.get_target_source()
	// Both are woken on the same pass, then run 3 s of passes side by side.
	for(var/i in 1 to 12)
		for(var/mob/living/simple_animal/hostile/bear/B in bears)
			unit_test_bt_pass_index = i - 1
			unit_test_bt_pass(B.ai_controller)
	var/datum/target_source/enemies/unit_test_counter/first = sources[1]
	var/datum/target_source/enemies/unit_test_counter/second = sources[2]
	var/list/first_passes = first.scan_passes.Copy()
	var/list/second_passes = second.scan_passes.Copy()
	if(length(first_passes) != 3 || length(second_passes) != 3)
		return TEST_FAIL("[length(first_passes)] and [length(second_passes)] searches in 3 s, expected 3 each")
	for(var/pass in first_passes)
		if(pass in second_passes)
			return TEST_FAIL("two mobs woken together searched on the same pass ([pass])")

/// One melee attack per 2 s at 0.25 s passes, shared by every attack leaf of
/// the tree (a branch switch cannot attack inside the cooldown).
/datum/unit_test/behavior_tree_attack_cadence/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, pair[1])
	var/mob/living/simple_animal/mouse/target = allocate(/mob/living/simple_animal/mouse, pair[2])
	// Keep the victim alive: a dead target makes the nurse cocoon it (5 s do_after)
	// and turns the cadence check into a slow test.
	target.maxHealth = 100000
	target.health = 100000
	var/datum/ai_controller/controller = allocate(/datum/ai_controller, Q)
	var/datum/bt_node/ai_behavior/attack_target/first = allocate(/datum/bt_node/ai_behavior/attack_target)
	var/datum/bt_node/ai_behavior/attack_target/second = allocate(/datum/bt_node/ai_behavior/attack_target)
	controller.blackboard[BB_TARGET] = target
	var/attacks = 0
	for(var/i in 1 to 80)
		var/before = controller.blackboard[BB_NEXT_ATTACK_TIME]
		// Alternate the leaves, as a selector switching branches would.
		var/datum/bt_node/ai_behavior/attack_target/node = (i % 2) ? first : second
		node.do_attack(controller, target)
		if(controller.blackboard[BB_NEXT_ATTACK_TIME] != before)
			attacks++
		// Unit tests get no real time: move the shared deadline instead.
		controller.blackboard[BB_NEXT_ATTACK_TIME] -= 0.25 SECONDS
	if(attacks != 10)
		TEST_FAIL("[attacks] attacks in 20 s of 0.25 s passes, expected 10")

/// Builds a one-bee swarm on `T` with the given intent for the bee tests.
/datum/unit_test/proc/unit_test_bt_swarm(turf/T, intent)
	var/mob/living/simple_animal/bee/swarm = allocate(/mob/living/simple_animal/bee, T)
	var/datum/bee/B = allocate(/datum/bee)
	swarm.addBee(B)
	B.intent = intent
	swarm.intent = intent
	swarm.wander = FALSE
	return swarm

/// The swarm's timers end after the same simulated time whatever the pass
/// length: calm 14 s counting the pass it starts in, fruitless flower searching
/// sends a bee home at 42 s and fruitless fighting at 62 s.
/datum/unit_test/behavior_tree_bee_timers_elapsed_time/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/failure = null
	var/datum/bt_node/ai_behavior/bee_action/bee_upkeep/upkeep = allocate(/datum/bt_node/ai_behavior/bee_action/bee_upkeep)
	var/datum/bt_node/ai_behavior/bee_action/bee_pollinate/pollinate = allocate(/datum/bt_node/ai_behavior/bee_action/bee_pollinate)
	var/datum/bt_node/ai_behavior/bee_action/bee_combat/combat = allocate(/datum/bt_node/ai_behavior/bee_action/bee_combat)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, pair[1])
	var/mob/living/carbon/monkey/victim = allocate(/mob/living/carbon/monkey, pair[2])
	victim.maxHealth = 100000
	victim.health = 100000

	for(var/pass_length in unit_test_bt_pass_lengths())
		if(failure)
			break
		var/mob/living/simple_animal/bee/swarm = unit_test_bt_swarm(pair[1], BEE_ROAMING)
		var/datum/bee/B = swarm.bees[1]
		swarm.calmed = 14 SECONDS
		var/elapsed = 0
		while(swarm.calmed > 0 && elapsed < 100)
			unit_test_bt_next_pass(swarm.ai_action_interval)
			upkeep.perform(pass_length, swarm.ai_controller)
			elapsed += pass_length
		if(elapsed != 14)
			failure = "calming ended after [elapsed] s of [pass_length] s passes, expected 14"
			break

		B.intent = BEE_OUT_FOR_PLANTS
		swarm.intent = BEE_OUT_FOR_PLANTS
		elapsed = 0
		while(B.intent == BEE_OUT_FOR_PLANTS && elapsed < 100)
			unit_test_bt_next_pass(swarm.ai_action_interval)
			pollinate.perform(pass_length, swarm.ai_controller)
			elapsed += pass_length
			if(swarm.target_plant)
				failure = "a hydroponics tray is in reach of the test floor"
				break
		if(!failure && elapsed != 42)
			failure = "fatigue sent the bee home after [elapsed] s of [pass_length] s passes, expected 42"

		if(!failure)
			B.home = hive
			B.intent = BEE_OUT_FOR_ENEMIES
			swarm.intent = BEE_OUT_FOR_ENEMIES
			swarm.target = victim
			elapsed = 0
			while(B.intent == BEE_OUT_FOR_ENEMIES && elapsed < 100)
				unit_test_bt_next_pass(swarm.ai_action_interval)
				combat.perform(pass_length, swarm.ai_controller)
				elapsed += pass_length
			walk(swarm, 0)
			if(elapsed != 62)
				failure = "boredom sent the bee home after [elapsed] s of [pass_length] s passes, expected 62"
		qdel(swarm) // Each pass length starts with a fresh swarm on the same turf

	if(failure)
		TEST_FAIL(failure)

/// Complex animals run their leaves on every pass. Schnapps forgives after 10 s
/// of fighting not counting the first pass, and a fight lands one attack per
/// 2 s, whatever the pass length.
/datum/unit_test/behavior_tree_complex_timers_elapsed_time/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/failure = null
	var/mob/living/carbon/monkey/victim = allocate(/mob/living/carbon/monkey, pair[2])
	victim.maxHealth = 100000
	victim.health = 100000
	var/datum/bt_node/ai_behavior/complex_action/complex_revenge/revenge = allocate(/datum/bt_node/ai_behavior/complex_action/complex_revenge)

	for(var/pass_length in unit_test_bt_pass_lengths())
		var/mob/living/simple_animal/complex/crocodile/schnapps/croc = allocate(/mob/living/simple_animal/complex/crocodile/schnapps, pair[1])
		croc.wander = FALSE
		croc.revenge_target = victim
		croc.revenge_time = 0
		var/elapsed = -pass_length // the first pass does not count
		var/result = null
		revenge.setup(croc.ai_controller)
		while(elapsed < 100)
			unit_test_bt_next_pass(croc.ai_action_interval)
			result = revenge.perform(pass_length, croc.ai_controller)
			elapsed += pass_length
			if(result == AI_BEHAVIOR_FAILED)
				break
		qdel(croc) // Each animal goes before the next one fights on the same turf
		if(elapsed != 10)
			failure = "Schnapps forgave after [elapsed] s of [pass_length] s passes, expected 10"
			break

		var/mob/living/simple_animal/complex/bear/bear = allocate(/mob/living/simple_animal/complex/bear, pair[1])
		bear.wander = FALSE
		var/hits = 0
		for(var/i in 1 to round(20 / pass_length))
			unit_test_bt_next_pass(bear.ai_action_interval)
			var/health_before = victim.health
			bear.paced_attack(victim, pass_length)
			if(victim.health < health_before)
				hits++
		qdel(bear) // Each animal goes before the next one fights on the same turf
		if(hits != 10)
			failure = "a complex animal hit [hits] times in 20 s of [pass_length] s passes, expected 10"
			break

	if(failure)
		TEST_FAIL(failure)

/// Records the order of the complex animal's wander step and attack.
/mob/living/simple_animal/complex/bear/unit_test_order
	var/list/events = list()

/mob/living/simple_animal/complex/bear/unit_test_order/take_wander_step()
	events += "step"

/mob/living/simple_animal/complex/bear/unit_test_order/attack(var/victim)
	events += "attack"
	return TRUE

/datum/unit_test/behavior_tree_complex_step_then_attack/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/carbon/monkey/victim = allocate(/mob/living/carbon/monkey, pair[2])
	victim.maxHealth = 100000
	victim.health = 100000
	var/mob/living/simple_animal/complex/bear/unit_test_order/bear = allocate(/mob/living/simple_animal/complex/bear/unit_test_order, pair[1])
	bear.turns_per_move = 1
	bear.revenge_target = victim
	var/datum/bt_node/ai_behavior/complex_action/complex_revenge/revenge = allocate(/datum/bt_node/ai_behavior/complex_action/complex_revenge)
	var/list/order = list()
	for(var/i in 1 to 8)
		unit_test_bt_next_pass(bear.ai_action_interval)
		bear.events.Cut()
		revenge.tick(bear.ai_controller, 0.25)
		order += "[jointext(bear.events, "+")]"
	// Eight 0.25 s passes: the interval comes due on the last one only.
	var/expected = list("", "", "", "", "", "", "", "step+attack")
	if(jointext(order, ",") != jointext(expected, ","))
		TEST_FAIL("passes did [jointext(order, ",")], expected [jointext(expected, ",")]")

/// The rampaging hog spends dashspeed path steps per 2 s of elapsed time and
/// takes its random wander step first, whatever the pass length.
/mob/living/simple_animal/rampagingspacehog/unit_test_step_counter
	var/steps = 0
	var/wanders = 0

/mob/living/simple_animal/rampagingspacehog/unit_test_step_counter/process_path_step()
	// Count instead of moving: a real dash leaves lube on the shared test floor.
	steps++
	path.Cut(1, 2)
	return path.len > 0

/mob/living/simple_animal/rampagingspacehog/unit_test_step_counter/take_wander_step()
	wanders++

/datum/unit_test/behavior_tree_rampage_hog_dash_bank/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/failure = null
	for(var/pass_length in list(0.25, 0.5, 1))
		var/mob/living/simple_animal/rampagingspacehog/unit_test_step_counter/hog = allocate(/mob/living/simple_animal/rampagingspacehog/unit_test_step_counter, pair[1])
		var/datum/ai_controller/controller = hog.ai_controller
		var/datum/bt_node/ai_behavior/rampage_dash/dash = controller && length(controller.behavior_nodes) ? controller.behavior_nodes[1] : null
		if(!istype(dash))
			failure = "the rampaging hog does not run the dash leaf"
		else if(!hog.wander)
			failure = "the rampaging hog lost its pre-port `wander`"
		else
			hog.path = list()
			for(var/i in 1 to 100)
				hog.path += pair[2]
			for(var/i in 1 to round(10 / pass_length))
				unit_test_bt_next_pass(hog.ai_action_interval)
				controller.SelectBehaviors(pass_length)
			if(hog.steps != hog.dashspeed * 5)
				failure = "the hog took [hog.steps] path steps in 10 s of [pass_length] s passes, expected [hog.dashspeed * 5]"
			else if(hog.wanders != 5)
				failure = "the hog wandered [hog.wanders] times in 10 s of [pass_length] s passes, expected 5"
		hog.path = list()
		qdel(hog) // Each hog goes before the next one dashes from the same turf
		if(failure)
			break
	if(failure)
		TEST_FAIL(failure)

/// A cornered hog gains two panic every two seconds, not on every update.
/datum/unit_test/behavior_tree_hog_panic_bank/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/turf/behind = get_step(pair[1], WEST)
	TEST_ASSERT_NOTNULL(behind, "the test floor has no turf west of it")
	if(!behind.density)
		allocate(/obj/structure/grille, behind)
	var/mob/living/carbon/monkey/threat = allocate(/mob/living/carbon/monkey, pair[2])
	var/failure = null
	for(var/pass_length in unit_test_bt_pass_lengths())
		var/mob/living/simple_animal/hostile/spacehog/piglet/hog = allocate(/mob/living/simple_animal/hostile/spacehog/piglet, pair[1])
		var/datum/ai_controller/controller = hog.ai_controller
		if(!controller)
			controller = hog.use_hostile_tree()
		hog.target = threat
		hog.panic = 0
		controller.seconds_per_tick = pass_length
		for(var/i in 1 to round(10 / pass_length))
			unit_test_bt_next_pass(hog.panic_interval)
			hog.before_retreat()
		var/panic = hog.panic
		qdel(hog) // Each hog goes before the next one is cornered on the same turf
		if(panic != 10)
			failure = "a cornered hog gained [panic] panic in 10 s of [pass_length] s passes, expected 10"
			break
	if(failure)
		TEST_FAIL(failure)

/// The hog's curiosity roll is "odds percent per 2 s", rolled for the time
/// since the last search: none when no time passed, always at odds of 100 or more.
/datum/unit_test/behavior_tree_hog_curiosity_roll_scaled/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/spacehog/adult/hog = allocate(/mob/living/simple_animal/hostile/spacehog/adult, pair[1])
	var/datum/ai_controller/controller = hog.ai_controller
	if(!controller)
		controller = hog.use_hostile_tree()
	var/datum/target_source/hog_food/source = allocate(/datum/target_source/hog_food)

	var/failure = null
	hog.mood = HOG_CURIOUS
	hog.nutrition = 300 // odds 0: starts the clock without flipping
	source.find_targets(controller, hog, HOG_FOOD_SEARCH_RANGE)
	hog.nutrition = 250
	for(var/i in 1 to 20)
		source.find_targets(controller, hog, HOG_FOOD_SEARCH_RANGE)
	if(hog.mood != HOG_CURIOUS)
		failure = "the curiosity roll fired without any time passing"
	else
		// Odds above 100 (a starving hog) are a certainty, not a math error.
		hog.nutrition = 0
		source.find_targets(controller, hog, HOG_FOOD_SEARCH_RANGE)
		if(hog.mood != HOG_SKITTISH)
			failure = "a certain curiosity roll did not fire"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_melee_requires_adjacency/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, pair[2])
	prey.maxHealth = 100000
	prey.health = 100000
	var/datum/ai_controller/controller = allocate(/datum/ai_controller, B)
	var/datum/bt_node/ai_behavior/attack_target/node = allocate(/datum/bt_node/ai_behavior/attack_target)
	controller.blackboard[BB_TARGET] = prey

	var/failure = null
	if(get_dist(B, prey) != 1)
		failure = "the test setup is not adjacent ([get_dist(B, prey)] tiles)"
	else if(!prey.Adjacent(B))
		failure = "a plain adjacent pair reported no adjacency"
	else if(node.perform(1, controller) == AI_BEHAVIOR_FAILED)
		failure = "a plain adjacent target was not attacked"
	else
		var/health_after_bite = prey.health
		var/obj/machinery/door/window/border = allocate(/obj/machinery/door/window, pair[1])
		border.dir = EAST
		border.density = 1
		controller.blackboard[BB_NEXT_ATTACK_TIME] = 0
		if(prey.Adjacent(B))
			failure = "a closed border windoor did not remove adjacency"
		else if(node.perform(1, controller) != AI_BEHAVIOR_FAILED)
			failure = "an unadjacent target was attacked through a closed windoor"
		else if(prey.health != health_after_bite)
			failure = "the bite landed through a closed windoor"

	if(failure)
		TEST_FAIL(failure)

/// An empty mech must not attract the carp.
/datum/unit_test/behavior_tree_occupied_mech_targeted/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/carp/C = allocate(/mob/living/simple_animal/hostile/carp, pair[1])
	var/obj/mecha/working/ripley/R = allocate(/obj/mecha/working/ripley, pair[2])
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, pair[2])
	var/datum/target_source/enemies/source = allocate(/datum/target_source/enemies)
	var/search_range = 3

	var/failure = null
	if(C.search_objects)
		failure = "the carp searches for objects; the legacy mech rule is for !search_objects"
	else if(R in source.find_targets(null, C, search_range))
		failure = "an empty mech was acquired as a target"
	else
		pilot.forceMove(R)
		R.occupant = pilot
		if(!C.CanAttack(R))
			failure = "CanAttack() rejected an occupied mech"
		else if(!(R in source.find_targets(null, C, search_range)))
			failure = "an occupied mech was not acquired as a target"

	// Clearing the occupant before the mech is deleted keeps Exited() from running
	// the open-topped visholder cleanup, which a bare spawn has no visholder for.
	R.occupant = null
	pilot.forceMove(get_turf(R))
	if(failure)
		TEST_FAIL(failure)

/mob/living/simple_animal/hostile/wolf/unit_test_aggro_counter
	var/aggro_calls = 0
	var/lose_aggro_calls = 0

/mob/living/simple_animal/hostile/wolf/unit_test_aggro_counter/Aggro()
	aggro_calls++
	return ..()

/mob/living/simple_animal/hostile/wolf/unit_test_aggro_counter/LoseAggro()
	lose_aggro_calls++
	return ..()

/datum/unit_test/behavior_tree_corpse_target_retained/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/wolf/unit_test_aggro_counter/W = allocate(/mob/living/simple_animal/hostile/wolf/unit_test_aggro_counter, pair[1])
	var/mob/living/carbon/human/corpse = allocate(/mob/living/carbon/human, pair[2])
	corpse.maxHealth = 1000
	corpse.health = 0
	corpse.stat = DEAD
	W.nutrition = 250 // The wolf has to be hungry to eat a corpse.
	var/datum/ai_controller/controller = W.ai_controller || W.use_hostile_tree()
	TEST_ASSERT_NOTNULL(controller.default_acquire_node, "the wolf tree has no acquire node")
	TEST_ASSERT(W.CanAttack(corpse), "the wolf cannot attack a corpse at all")

	W.GiveTarget(corpse)
	var/aggro_before = W.aggro_calls
	var/lose_aggro_before = W.lose_aggro_calls
	for(var/i in 1 to 5)
		controller.default_acquire_node.perform(1, controller)
		TEST_ASSERT(controller.blackboard[BB_TARGET] == corpse, "the corpse target was dropped on plan tick [i]")
	TEST_ASSERT(W.aggro_calls == aggro_before && W.lose_aggro_calls == lose_aggro_before, "re-picking the same corpse restarted the attack")

/datum/unit_test/behavior_tree_caged_prey_ignored/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/cat/C = allocate(/mob/living/simple_animal/cat, pair[1])
	var/mob/living/simple_animal/mouse/M = allocate(/mob/living/simple_animal/mouse, pair[2])
	var/obj/item/critter_cage/cage = allocate(/obj/item/critter_cage, pair[2])
	var/datum/target_source/prey/source = allocate(/datum/target_source/prey)
	source.prey_type = /mob/living/simple_animal/mouse

	TEST_ASSERT(cage.lock_atom(M, cage.lock_type) && isturf(M.loc), "the mouse is not caged on a turf; the test does not exercise the cage rule")
	TEST_ASSERT(!(M in source.find_targets(null, C, BT_DEFAULT_SEARCH_RANGE)), "a caged mouse was still offered as prey")
	cage.unlock_atom(M)
	TEST_ASSERT((M in source.find_targets(null, C, BT_DEFAULT_SEARCH_RANGE)), "an uncaged mouse was not offered as prey")

/// Uses the floor under the locker to find the player's level.
/datum/unit_test/behavior_tree_container_z_level/start()
	var/turf/T = get_test_centre()
	var/obj/structure/closet/locker = allocate(/obj/structure/closet, T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.forceMove(locker)
#ifndef OPENDREAM
	TEST_ASSERT(H.z == 0, "the contained mob did not report z = 0; the test does not exercise the container case")
#endif
	TEST_ASSERT_EQUAL(SSai_controllers.get_mob_z_level(H), T.z, "a contained mob reported the wrong z level")

/// Discard the route if its next step is more than one tile away.
/datum/unit_test/behavior_tree_stale_path_step_rejected/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/turf/from_turf = pair[1]
	var/turf/far_turf = locate(min(world.maxx, from_turf.x + 3), from_turf.y, from_turf.z)
	TEST_ASSERT(far_turf && get_dist(from_turf, far_turf) > 1, "no distant turf to build a stale step from")

	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, from_turf)
	var/datum/ai_controller/controller = allocate(/datum/ai_controller, B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	TEST_ASSERT(istype(movement), "the controller has no basic movement adapter")

	// A path step left over from before the pawn was displaced: still a valid
	// turf, but three tiles away.
	movement.paths[controller] = list(far_turf)
	movement.path_targets[controller] = pair[2]
	movement.next_step_time[controller] = 0
	TEST_ASSERT(!movement.process(controller), "a non-adjacent cached step was reported as a move")
	TEST_ASSERT(get_turf(B) == from_turf, "a non-adjacent cached step teleported the pawn")
	TEST_ASSERT(!movement.has_path(controller), "the stale path was not dropped")

/datum/unit_test/behavior_tree_dead_hostile_drops_target/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	B.GiveTarget(M)
	B.death()
	TEST_ASSERT(!B.target, "a dead bear kept its target")

/// Counts Aggro() calls.
/mob/living/simple_animal/hostile/bear/unit_test_aggro_counter
	var/aggros = 0

/mob/living/simple_animal/hostile/bear/unit_test_aggro_counter/Aggro()
	aggros++
	..()

/datum/unit_test/behavior_tree_off_controller_drops_target/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/unit_test_aggro_counter/B = allocate(/mob/living/simple_animal/hostile/bear/unit_test_aggro_counter, pair[1])
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	var/datum/ai_controller/controller = B.ai_controller || B.use_hostile_tree()
	controller.set_ai_status(AI_STATUS_OFF)
	B.GiveTarget(M)
	TEST_ASSERT(!controller.blackboard[BB_TARGET], "GiveTarget() filled the blackboard of an OFF controller")
	TEST_ASSERT(!B.target, "GiveTarget() gave a target to a mob that is neither running nor player-controlled")
	B.adjustBruteLoss(1)
	TEST_ASSERT(!controller.blackboard[BB_TARGET] && !controller.validated_target && !B.target, "damage made an OFF controller acquire a target")
	TEST_ASSERT_EQUAL(B.aggros, 0, "damage aggroed a mob whose controller is OFF")
	controller.set_ai_status(AI_STATUS_OFF)
	TEST_ASSERT(!controller.blackboard[BB_TARGET], "a repeated OFF left the target on the blackboard")

/datum/unit_test/behavior_tree_validated_target_cleared/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	var/datum/ai_controller/controller = B.ai_controller || B.use_hostile_tree()
	for(var/clear_with in list("the key being cleared", "the controller going OFF"))
		B.GiveTarget(M)
		controller.is_target_still_valid_paced(M)
		TEST_ASSERT_EQUAL(controller.validated_target, M, "the check was not cached")
		if(clear_with == "the controller going OFF")
			controller.set_ai_status(AI_STATUS_OFF)
		else
			controller.clear_blackboard_key(BB_TARGET)
		TEST_ASSERT(!controller.validated_target, "the cache still held the target after [clear_with]")
		controller.set_ai_status(AI_STATUS_ON)

/datum/unit_test/behavior_tree_frozen_time_not_elapsed/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/parrot/P = allocate(/mob/living/simple_animal/parrot, T)
	P.parrot_perch = allocate(/obj/structure/closet, T)
	P.parrot_state = PARROT_PERCH
	P.parrot_sleep_dur = P.parrot_sleep_max
	unit_test_bt_ss_pass(P.ai_controller)
	P.timestopped = TRUE
	for(var/i in 1 to 240)
		unit_test_bt_ss_pass(P.ai_controller)
	P.timestopped = FALSE
	unit_test_bt_ss_pass(P.ai_controller)
	TEST_ASSERT(P.parrot_sleep_dur > P.parrot_sleep_max - 10 SECONDS && P.parrot_sleep_dur < P.parrot_sleep_max, "the parrot's perch timer ran on while it was frozen ([P.parrot_sleep_dur])")

/datum/unit_test/behavior_tree_retaliator_forgets_downed_enemy/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/retaliate/clown/C = allocate(/mob/living/simple_animal/hostile/retaliate/clown, pair[1])
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	C.enemies += M
	var/datum/ai_controller/controller = C.ai_controller || C.use_hostile_tree()
	controller.find_target_now()
	TEST_ASSERT(M in C.enemies, "a conscious enemy was forgotten")
	M.stat = UNCONSCIOUS
	controller.find_target_now()
	TEST_ASSERT(!(M in C.enemies), "an unconscious enemy stayed on the list")

/datum/unit_test/behavior_tree_grey_leader_shares_target/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/humanoid/grey/leader/L = allocate(/mob/living/simple_animal/hostile/humanoid/grey/leader, pair[1])
	var/mob/living/simple_animal/hostile/humanoid/grey/soldier/regular/S = allocate(/mob/living/simple_animal/hostile/humanoid/grey/soldier/regular, get_step(pair[2], NORTH))
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, get_step(pair[2], EAST))
	L.GiveTarget(M)
	L.last_psychicrejuvenate = -L.psychicrejuvenate_cooldown
	L.last_psychicdrain = -L.psychicdrain_cooldown
	L.psychic_support()
	TEST_ASSERT_EQUAL(S.target, M, "the leader did not hand its target to a soldier")

/datum/unit_test/behavior_tree_scarybat_attacks_occupied_mech/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/scarybat/B = allocate(/mob/living/simple_animal/hostile/scarybat, pair[1])
	var/obj/mecha/working/ripley/R = allocate(/obj/mecha/working/ripley, pair[2])
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, pair[2])
	R.occupant = H
	var/can = B.CanAttack(R)
	R.occupant = null
	TEST_ASSERT(can, "a scarybat ignored an occupied mech")

/datum/unit_test/behavior_tree_chicken_ignores_master/start()
	var/mob/living/simple_animal/chicken/C = allocate(/mob/living/simple_animal/chicken, get_test_centre())
	C.master = allocate(/mob/living/carbon/human, get_step(get_test_centre(), EAST))
	TEST_ASSERT(!C.ai_get_follow_target(), "a chicken follows its master")

/mob/living/simple_animal/complex/bear/unit_test_msg
	var/said = ""

/mob/living/simple_animal/complex/bear/unit_test_msg/visible_message(message)
	said += message

/datum/unit_test/behavior_tree_complex_animal_says_it_is_hungry/start()
	var/mob/living/simple_animal/complex/bear/unit_test_msg/B = unit_test_bt_complex_bear(get_test_centre(), /mob/living/simple_animal/complex/bear/unit_test_msg)
	B.nutrition = B.max_food * 0.3
	for(var/i in 1 to 24)
		unit_test_bt_ss_pass(B.ai_controller)
	TEST_ASSERT(findtext(B.said, "looks hungry"), "a hungry complex animal gave no tell")

/mob/living/simple_animal/corgi/unit_test_emote
	var/said = ""

/mob/living/simple_animal/corgi/unit_test_emote/emote(act, m_type = 1, message = null, ignore_status = FALSE, arguments = "")
	said += message

/datum/unit_test/behavior_tree_corgi_stares_at_ignored_point/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/corgi/unit_test_emote/C = allocate(/mob/living/simple_animal/corgi/unit_test_emote, pair[1])
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, pair[2])
	var/datum/target_source/pointer/source = allocate(/datum/target_source/pointer)
	source.follow_chance = 0
	var/obj/effect/decal/point/P = allocate(/obj/effect/decal/point, get_turf(H))
	P.target = H
	P.pointer = H
	source.find_targets(C.ai_controller, C, 5)
	TEST_ASSERT(findtext(C.said, "blank expression"), "an ignored point drew no reaction")

/datum/unit_test/behavior_tree_scp_173_skips_base_life/start()
	var/mob/living/simple_animal/scp_173/S = allocate(/mob/living/simple_animal/scp_173, get_test_centre())
	S.health = 0
	S.Life()
	TEST_ASSERT(!QDELETED(S) && !S.life_tick, "SCP-173 ran the base Life()")

/datum/unit_test/behavior_tree_snails_resume_after_mating/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/snail/first = allocate(/mob/living/simple_animal/snail, T)
	var/mob/living/simple_animal/snail/second = allocate(/mob/living/simple_animal/snail, T)
	first.life_tick = 30
	for(var/i in 1 to 300)
		if(first.being_romantic)
			break
		first.wander_move(T)
	TEST_ASSERT(first.being_romantic && second.being_romantic, "the snails did not mate")
	for(var/i in 1 to 60)
		first.Life()
		second.Life()
	TEST_ASSERT(first.ai_controller.ai_status == AI_STATUS_ON && second.ai_controller.ai_status == AI_STATUS_ON, "a snail stayed off after mating")

/datum/unit_test/behavior_tree_capsule_revival_stays_parked/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/datum/ai_controller/controller = B.ai_controller || B.use_hostile_tree()
	B.death()
	B.forceMove(allocate(/obj/item/device/mobcapsule, pair[2]))
	B.health = B.maxHealth
	B.Life()
	TEST_ASSERT(B.stat != DEAD, "the bear did not revive")
	TEST_ASSERT_EQUAL(controller.ai_status, AI_STATUS_OFF, "a bear revived inside a capsule got its AI back")

/datum/unit_test/behavior_tree_spiderling_flees_only_from_humans/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/giant_spider/spiderling/S = allocate(/mob/living/simple_animal/hostile/giant_spider/spiderling, pair[1])
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	var/datum/ai_controller/controller = S.ai_controller || S.use_hostile_tree()
	controller.find_target_now()
	TEST_ASSERT(!S.target && !S.retreat_distance, "a spiderling retreated from a monkey")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, pair[2])
	M.forceMove(null)
	controller.find_target_now()
	TEST_ASSERT_EQUAL(S.target, H, "a spiderling did not take a human as its target")
	TEST_ASSERT_EQUAL(S.retreat_distance, 10, "a spiderling did not retreat from a human")

/// Borrows a second z-level, which the one-level test map lacks.
/datum/unit_test/behavior_tree_cross_z
	abstract_type = /datum/unit_test/behavior_tree_cross_z
	var/original_maxz
	var/turf/same_z
	var/turf/other_z

/datum/unit_test/behavior_tree_cross_z/Destroy()
	delete_allocated()
	if(original_maxz)
		world.maxz = original_maxz
		map.zLevels.len = original_maxz
	return ..()

/datum/unit_test/behavior_tree_cross_z/start()
	original_maxz = world.maxz
	world.maxz = max(world.maxz, 2)
	while(length(map.zLevels) < 2)
		map.zLevels += new /datum/zLevel/station
	same_z = get_test_centre()
	other_z = locate(same_z.x, same_z.y, 2)
	TEST_ASSERT(other_z?.z == 2, "no turf on the borrowed z-level")
	run_case()

/datum/unit_test/behavior_tree_cross_z/proc/run_case()
	return

/// get_dist() ignores z, so a step onto the same x,y one level over looked adjacent.
/datum/unit_test/behavior_tree_cross_z/cached_step_rejected/run_case()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, other_z)
	var/datum/ai_controller/controller = allocate(/datum/ai_controller, B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	movement.paths[controller] = list(same_z)
	movement.next_step_time[controller] = 0
	movement.process(controller)
	TEST_ASSERT_EQUAL(B.z, 2, "a cached step on another z-level moved the pawn")

/datum/unit_test/behavior_tree_cross_z/target_unreachable/run_case()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, same_z)
	var/mob/living/carbon/monkey/beside = allocate(/mob/living/carbon/monkey, get_step(same_z, EAST))
	var/mob/living/carbon/monkey/above = allocate(/mob/living/carbon/monkey, other_z)
	var/datum/target_source/enemies/source = allocate(/datum/target_source/enemies)
	TEST_ASSERT(source.is_reachable_target(null, B, beside, 9), "a monkey on the pawn's z-level was unreachable")
	TEST_ASSERT(!source.is_reachable_target(null, B, above, 9), "a monkey on another z-level stayed reachable")



/// Returns a west-to-east list of BT_TEST_CORRIDOR_STEPS + 1 clear floor turfs: the
/// middle row of the test area, from its second column.
/datum/unit_test/proc/unit_test_bt_corridor()
	var/list/line = list()
	for(var/i in 1 to BT_TEST_CORRIDOR_STEPS + 1)
		line += get_test_turf(i, 4)
	return line

/proc/unit_test_bt_find_chase_node(datum/ai_controller/controller)
	var/list/to_visit = controller.behavior_nodes ? controller.behavior_nodes.Copy() : list()
	var/index = 1
	while(index <= length(to_visit))
		var/datum/bt_node/node = to_visit[index++]
		if(istype(node, /datum/bt_node/ai_behavior/move_to_target))
			return node
		var/list/children = node.get_children()
		if(children)
			to_visit += children
	return null

/datum/unit_test/behavior_tree_chase_drops_dead_target/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + BT_TEST_CHASE_START_DISTANCE])
	B.stat_attack = 0
	var/datum/ai_controller/controller = B.ai_controller

	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else
		B.GiveTarget(prey)
		controller.SelectBehaviors(1)
		if(!controller.ai_movement.has_path(controller))
			failure = "the chase did not start; the test does not exercise a mid-chase target"
		else
			prey.stat = DEAD
			// The stored target is re-checked once a second: let that second pass.
			controller.validated_at -= AI_SCAN_INTERVAL
			controller.SelectBehaviors(1)
			if(controller.blackboard[BB_TARGET] == prey)
				failure = "the chase kept a dead target that CanAttack() rejects (stat_attack 0)"
			else if(controller.ai_movement.has_path(controller))
				failure = "the walker kept stepping towards the dead target"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_chase_drops_out_of_vision_target/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + BT_TEST_CHASE_START_DISTANCE])
	B.vision_range = BT_TEST_CHASE_START_DISTANCE
	B.idle_vision_range = BT_TEST_CHASE_START_DISTANCE
	B.aggro_vision_range = BT_TEST_CHASE_START_DISTANCE
	var/datum/ai_controller/controller = B.ai_controller

	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else
		B.GiveTarget(prey)
		controller.SelectBehaviors(1)
		if(!controller.ai_movement.has_path(controller))
			failure = "the chase did not start; the test does not exercise a mid-chase target"
		else
			prey.forceMove(line[length(line)])
			controller.validated_at -= AI_SCAN_INTERVAL
			controller.SelectBehaviors(1)
			if(controller.blackboard[BB_TARGET] == prey)
				failure = "the chase kept a target that left the vision range"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_chase_keeps_hidden_target/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	var/obj/structure/closet/locker = allocate(/obj/structure/closet, line[1 + BT_TEST_CHASE_START_DISTANCE])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + BT_TEST_CHASE_START_DISTANCE])
	prey.forceMove(locker)
	var/datum/ai_controller/controller = B.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the bear has no AI controller")

	B.GiveTarget(prey)
	controller.SelectBehaviors(1)
	controller.SelectBehaviors(1)
	TEST_ASSERT(controller.blackboard[BB_TARGET] == prey, "a target hiding in a closet within range was dropped")
	TEST_ASSERT(controller.ai_movement.has_path(controller), "the chase did not walk towards the closet")

/datum/unit_test/behavior_tree_planted_pawns_are_not_walked/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[5])
	var/mob/living/simple_animal/hostile/hive_alien/defender/D = allocate(/mob/living/simple_animal/hostile/hive_alien/defender, line[1])
	var/datum/ai_controller/controller = D.ai_controller || D.use_hostile_tree()
	D.attack_mode = TRUE
	TEST_ASSERT(!controller.ai_movement.start_moving_towards(controller, prey), "a planted defender was walked")
	D.attack_mode = FALSE
	TEST_ASSERT(controller.ai_movement.start_moving_towards(controller, prey), "an unplanted defender was not walked")
	controller.ai_movement.stop_moving_towards(controller)
	var/mob/living/simple_animal/hostile/asteroid/rockernaut/boss/B = allocate(/mob/living/simple_animal/hostile/asteroid/rockernaut/boss, line[2])
	var/datum/ai_controller/boss_controller = B.ai_controller || B.use_hostile_tree()
	B.charging = TRUE
	TEST_ASSERT(!boss_controller.ai_movement.start_moving_towards(boss_controller, prey), "a charging boss was walked")

/datum/unit_test/behavior_tree_corgi_eats_pointed_food/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/corgi/C = allocate(/mob/living/simple_animal/corgi, pair[1])
	C.nutrition = 900
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/F = allocate(/obj/item/weapon/reagent_containers/food/snacks/cracker, pair[2])
	allocate(/obj/item/weapon/reagent_containers/food/snacks/cracker, pair[1])
	var/datum/target_source/food/source = allocate(/datum/target_source/food)
	var/datum/ai_controller/controller = C.ai_controller
	TEST_ASSERT(!length(source.find_targets(controller, C, 5)), "a full corgi wanted food unprompted")
	controller.set_blackboard_key(BB_TARGET, F)
	allocate(/datum/bt_node/ai_behavior/react_to_pointer).perform(1, controller)
	var/list/found = source.find_targets(controller, C, 5)
	TEST_ASSERT(length(found) == 1 && found[1] == F, "a full corgi did not want only the snack it barked at")
	controller.set_blackboard_key(BB_TARGET, F)
	allocate(/datum/bt_node/ai_behavior/fetch_food).perform(1, controller)
	TEST_ASSERT(QDELETED(F) || F.bitecount, "the corgi did not eat the snack it barked at")

/datum/unit_test/behavior_tree_corgi_lets_go_of_pointed_food/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/corgi/C = allocate(/mob/living/simple_animal/corgi, pair[1])
	C.nutrition = 900
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/F = new(pair[2])
	var/ref = "\ref[F]"
	C.ai_controller.set_blackboard_key(BB_TARGET, F)
	allocate(/datum/bt_node/ai_behavior/react_to_pointer).perform(1, C.ai_controller)
	qdel(F)
	F = null
	var/datum/left = locate(ref)
	TEST_ASSERT(!left?.gcDestroyed, "a deleted snack was kept by the corgi that barked at it")
	var/datum/target_source/food/source = allocate(/datum/target_source/food)
	allocate(/obj/item/weapon/reagent_containers/food/snacks/cracker, pair[2])
	TEST_ASSERT(!length(source.find_targets(C.ai_controller, C, 5)), "a full corgi wanted another snack after the one it barked at was gone")

/datum/unit_test/behavior_tree_cat_hunts_like_legacy/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/cat/C = allocate(/mob/living/simple_animal/cat, line[1])
	var/mob/living/simple_animal/mouse/M = allocate(/mob/living/simple_animal/mouse, line[5])
	var/datum/ai_controller/controller = C.ai_controller
	controller.find_target_now()
	TEST_ASSERT(!controller.blackboard[BB_TARGET], "the cat hunted a mouse four tiles away")
	M.forceMove(line[4])
	C.resting = TRUE
	controller.find_target_now()
	TEST_ASSERT(!controller.blackboard[BB_TARGET], "a resting cat hunted")
	C.resting = FALSE
	controller.find_target_now()
	TEST_ASSERT(controller.blackboard[BB_TARGET] == M, "the cat ignored a mouse three tiles away")
	M.forceMove(line[2])
	C.resting = TRUE
	for(var/i in 1 to 8)
		unit_test_bt_pass(controller)
	TEST_ASSERT(M.stat != DEAD && get_turf(C) == line[1], "a cat that lay down still hunted the mouse it had spotted")
	controller.set_blackboard_key(BB_TARGET, M)
	allocate(/datum/bt_node/ai_behavior/hunt_target).perform(0.25, controller)
	TEST_ASSERT(M.stat != DEAD, "a cat that lay down mid-hunt still killed the mouse")

/// Corridor with a blocker at the second tile and the prey behind it; the carp cannot walk around.
/datum/unit_test/proc/unit_test_bt_stuck_chase(blocker_type, carp_type = /mob/living/simple_animal/hostile/carp)
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/carp/C = allocate(carp_type, line[1])
	allocate(blocker_type, line[2])
	allocate(/obj/structure/closet, get_step(line[2], NORTH))
	allocate(/obj/structure/closet, get_step(line[2], SOUTH))
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[3])
	prey.anchored = TRUE
	C.GiveTarget(prey)
	return C

/datum/unit_test/behavior_tree_carp_loses_target_behind_airlock/start()
	var/mob/living/simple_animal/hostile/carp/C = unit_test_bt_stuck_chase(/obj/machinery/door/airlock)
	var/obj/machinery/door/airlock/A = locate() in get_step(C, EAST)
	A.density = TRUE
	A.locked = TRUE
	C.environment_smash_flags = 0
	for(var/i in 1 to 3)
		unit_test_bt_pass(C.ai_controller, 10)
	TEST_ASSERT(C.target, "the carp gave up before the legacy window")
	for(var/i in 1 to 4)
		unit_test_bt_pass(C.ai_controller, 10)
	TEST_ASSERT(!C.target, "the carp kept chasing a target behind a closed airlock")

/datum/unit_test/behavior_tree_carp_keeps_target_with_clear_path/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/carp/C = allocate(/mob/living/simple_animal/hostile/carp, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[length(line)])
	var/obj/structure/grille/blocker = allocate(/obj/structure/grille, line[3])
	blocker.opacity = TRUE
	C.GiveTarget(prey)
	C.ai_lose_interest(prey)
	C.forceMove(line[2])
	C.interest_since -= C.hostile_interest * AI_ACTION_INTERVAL
	TEST_ASSERT(!C.ai_lose_interest(prey) && C.target == prey, "a carp that had just moved dropped its target")
	C.interest_since -= C.hostile_interest * AI_ACTION_INTERVAL
	TEST_ASSERT(C.ai_lose_interest(prey), "a carp standing still out of sight of its target kept it")
	TEST_ASSERT(!C.target, "a carp that gave up kept its legacy target")
	C.GiveTarget(prey)
	TEST_ASSERT(!C.ai_lose_interest(prey), "a carp dropped a target it had just taken again")

/datum/unit_test/behavior_tree_retreat_includes_retreat_distance/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/asteroid/hivelord/H = allocate(/mob/living/simple_animal/hostile/asteroid/hivelord, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + H.retreat_distance])
	var/datum/ai_controller/controller = H.ai_controller || H.use_hostile_tree()
	controller.set_blackboard_key(BB_TARGET, prey)
	var/datum/bt_node/ai_behavior/flee_target/retreat/node = allocate(/datum/bt_node/ai_behavior/flee_target/retreat)
	node.use_pawn_retreat_distance = TRUE
	TEST_ASSERT(node.setup(controller), "a hivelord stopped backing off at exactly its retreat distance")
	prey.forceMove(line[2 + H.retreat_distance])
	TEST_ASSERT(node.setup(controller), "a hivelord closed in again before its next action interval")
	unit_test_bt_shift_deadlines(controller, AI_ACTION_INTERVAL)
	TEST_ASSERT(!node.setup(controller), "a hivelord kept backing off beyond its retreat distance")
	prey.forceMove(line[1 + H.retreat_distance])
	TEST_ASSERT(!node.setup(controller), "a hivelord backed off again before its next action interval")
	unit_test_bt_shift_deadlines(controller, AI_ACTION_INTERVAL)
	TEST_ASSERT(node.setup(controller), "a hivelord did not back off on its next action interval")

/datum/unit_test/behavior_tree_retreat_stops_one_tile_beyond/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/asteroid/hivelord/H = allocate(/mob/living/simple_animal/hostile/asteroid/hivelord, line[1])
	H.forceMove(line[1 + H.retreat_distance])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1])
	var/datum/ai_controller/controller = H.ai_controller || H.use_hostile_tree()
	controller.set_blackboard_key(BB_TARGET, prey)
	var/datum/bt_node/ai_behavior/flee_target/retreat/node = allocate(/datum/bt_node/ai_behavior/flee_target/retreat)
	node.use_pawn_retreat_distance = TRUE
	node.tick(controller, 1)
	var/list/path = controller.ai_movement.paths[controller]
	TEST_ASSERT(length(path), "a hivelord at its retreat distance planned no retreat")
	TEST_ASSERT_EQUAL(get_dist(path[length(path)], prey), H.retreat_distance + 1, "a hivelord planned to back off to the wrong distance")

/datum/unit_test/behavior_tree_retreat_does_not_swap_diagonals/start()
	var/turf/start = get_test_turf(4, 3)
	var/mob/living/carbon/monkey/pawn = allocate(/mob/living/carbon/monkey, start)
	var/turf/threat = get_test_turf(3, 5)
	allocate(/obj/structure/grille, get_test_turf(7, 0))
	var/turf/picked = pick_retreat_turf(pawn, threat, get_dir(threat, pawn), 3, 5)
	TEST_ASSERT(picked, "a retreat with open floor behind it found no turf")
	TEST_ASSERT(picked.x >= start.x, "a retreat heading south-east turned back west")
	TEST_ASSERT_EQUAL(get_dist(picked, threat), 5, "a retreat did not pick a turf at its safe distance")

/datum/unit_test/behavior_tree_melee_retreat_keeps_its_choice/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/humanoid/grey/prisoner/melee/P = allocate(/mob/living/simple_animal/hostile/humanoid/grey/prisoner/melee, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + P.retreat_distance])
	var/datum/ai_controller/controller = P.ai_controller
	controller.set_blackboard_key(BB_TARGET, prey)
	var/datum/bt_node/ai_behavior/require_retreat_distance/node = allocate(/datum/bt_node/ai_behavior/require_retreat_distance)
	TEST_ASSERT(node.perform(1, controller) & AI_BEHAVIOR_SUCCEEDED, "a melee prisoner did not back off at its retreat distance")
	prey.forceMove(line[2 + P.retreat_distance])
	TEST_ASSERT(node.perform(1, controller) & AI_BEHAVIOR_SUCCEEDED, "a melee prisoner closed in again before its next action interval")
	unit_test_bt_shift_deadlines(controller, AI_ACTION_INTERVAL)
	TEST_ASSERT(node.perform(1, controller) & AI_BEHAVIOR_FAILED, "a melee prisoner kept backing off beyond its retreat distance")

/datum/unit_test/behavior_tree_spooked_deer_kicks_adjacent_threat/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/deer/D = allocate(/mob/living/simple_animal/hostile/deer, pair[1])
	var/mob/living/carbon/monkey/threat = allocate(/mob/living/carbon/monkey, pair[2])
	D.get_spooked(threat)
	unit_test_bt_pass(D.ai_controller)
	TEST_ASSERT(threat.health < threat.maxHealth, "a spooked deer did not kick the threat next to it")
	TEST_ASSERT(D.ai_controller.ai_movement.has_path(D.ai_controller), "a spooked deer did not flee after its kick")

/datum/unit_test/behavior_tree_standing_ranged_mob_keeps_visible_target/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/strong/H = allocate(/mob/living/simple_animal/hostile/hivebot/strong, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[5])
	H.GiveTarget(prey)
	H.ai_lose_interest(prey)
	H.interest_since -= 10 * AI_ACTION_INTERVAL
	H.interest_checked = world.time
	TEST_ASSERT(!H.ai_lose_interest(prey) && H.target == prey, "a standing ranged mob lost a target it could see")

/datum/unit_test/behavior_tree_standoff_mob_loses_interest/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/range/H = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[1])
	H.wander = FALSE
	H.retreat_distance = 0
	H.ranged_cooldown = 100
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[5])
	H.GiveTarget(prey)
	for(var/i in 1 to 40)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(!H.target, "a mob holding its distance kept a target it only watched")
	H.forceMove(line[2])
	for(var/i in 1 to 8)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(H.target == prey, "it did not take the target again once it had moved")

/datum/unit_test/behavior_tree_holder_keeps_target_that_steps_back/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/range/H = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[1])
	H.wander = FALSE
	H.retreat_distance = 0
	H.melee_damage_lower = H.melee_damage_upper = 0
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[2])
	H.GiveTarget(prey)
	for(var/i in 1 to 30)
		unit_test_bt_pass(H.ai_controller)
	prey.forceMove(line[4])
	for(var/i in 1 to 10)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(H.target == prey && H.ranged_cooldown > 0, "a holder dropped a target that stepped back before it could shoot")

/datum/unit_test/behavior_tree_lowered_ranged_cooldown_brings_shot_forward/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/range/H = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[1])
	H.wander = FALSE
	H.retreat_distance = 0
	H.ranged_cooldown_cap = 8
	H.GiveTarget(allocate(/mob/living/carbon/monkey, line[5]))
	for(var/i in 1 to 3)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(H.ranged_cooldown == 8, "the hivebot did not shoot")
	H.ranged_cooldown = 0
	for(var/i in 1 to 8)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(H.ranged_cooldown == 8, "a cooldown brought to zero did not bring the next shot forward")

/datum/unit_test/behavior_tree_retreating_ranged_mob_keeps_shot_rate/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/range/R = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[1])
	R.environment_smash_flags = 0
	var/turf/side = get_step(line[1], NORTH)
	// The tile towards the target stays open, or a grille there would stop some shots.
	for(var/turf/T in orange(1, line[1]) - side - line[2] - get_step(line[1], NORTHEAST))
		allocate(/obj/structure/grille, T)
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[4])
	prey.maxHealth = prey.health = 100000
	R.GiveTarget(prey)
	var/shots = 0
	// The walker is not run: this pins the shots of a mob with a retreat planned, not where it goes. In play it walks off through the side tile.
	// Life() counts the cooldown down right after a shot, then every 2 s.
	var/life_phase = -1
	for(var/i in 1 to 60)
		var/before = R.ranged_cooldown
		unit_test_bt_pass(R.ai_controller)
		if(R.ranged_cooldown > before)
			shots++
			life_phase = i % 8
		if(i % 8 == life_phase)
			R.ranged_cooldown = max(R.ranged_cooldown - 1, 0)
	TEST_ASSERT(R.target == prey && shots == 3, "a ranged mob with a retreat planned fired [shots] times in 15 s, not 3, and [R.target ? "kept" : "lost"] its target")
	allocate(/obj/structure/grille, side)
	allocate(/obj/structure/grille, line[2])
	for(var/i in 1 to 24)
		unit_test_bt_pass(R.ai_controller)
	TEST_ASSERT(!R.target, "a ranged mob with only a diagonal gap left kept a target that legacy dropped")

/// Unit tests get no time, so a fired bullet stays on its tile, dense, and blocks the steps of a later test.
/datum/unit_test/proc/unit_test_bt_clear_bullets(list/line)
	for(var/turf/T in line)
		for(var/obj/item/projectile/bullet in range(1, T))
			qdel(bullet)

/datum/unit_test/behavior_tree_shuffling_ranged_mob_loses_interest/start()
	var/list/line = unit_test_bt_corridor()
	unit_test_bt_clear_bullets(line)
	var/mob/living/simple_animal/hostile/hivebot/range/R = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[2])
	R.wander = FALSE
	R.environment_smash_flags = 0
	R.ranged_cooldown = 100
	// A closed cell of two tiles: all it can do is step out and back.
	for(var/turf/T in (orange(1, line[1]) | orange(1, line[2])) - line[1] - line[2])
		allocate(/obj/structure/grille, T)
	R.GiveTarget(allocate(/mob/living/carbon/monkey, line[5]))
	var/datum/ai_movement/basic/movement = R.ai_controller.ai_movement
	var/moves = 0
	for(var/i in 1 to 40)
		var/turf/was = R.loc
		unit_test_bt_pass(R.ai_controller)
		movement.next_step_time -= R.ai_controller
		movement.process(R.ai_controller)
		moves += R.loc != was
		if(!R.target)
			break
	TEST_ASSERT(moves > 2 && !R.target, "a ranged mob stepping between two tiles made [moves] steps and [R.target ? "kept" : "lost"] its target in 10 s")

/datum/unit_test/behavior_tree_ranged_mob_in_room_corner_keeps_target/start()
	var/list/line = unit_test_bt_corridor()
	unit_test_bt_clear_bullets(line)
	var/mob/living/simple_animal/hostile/hivebot/range/R = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[1])
	R.wander = FALSE
	R.environment_smash_flags = 0
	R.ranged_cooldown = 100
	// Walls to the south and west of it, and a target up the room.
	for(var/i in 0 to 5)
		allocate(/obj/structure/grille, get_test_turf(i, 3))
	for(var/i in 4 to 7)
		allocate(/obj/structure/grille, get_test_turf(0, i))
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, get_test_turf(3, 7))
	R.GiveTarget(prey)
	var/datum/ai_movement/basic/movement = R.ai_controller.ai_movement
	var/moves = 0
	var/held = 0
	for(var/i in 1 to 40)
		var/turf/was = R.loc
		unit_test_bt_pass(R.ai_controller)
		movement.next_step_time -= R.ai_controller
		movement.process(R.ai_controller)
		moves += R.loc != was
		held += R.target == prey
	TEST_ASSERT(moves > 2 && held == 40, "a ranged mob shuffling in a room corner made [moves] steps and had its target on [held] of 40 passes")

/datum/unit_test/behavior_tree_smashing_holder_keeps_interest/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/range/H = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[1])
	H.wander = FALSE
	H.retreat_distance = 0
	H.ranged_cooldown = 100
	var/obj/structure/grille/between = allocate(/obj/structure/grille, line[2])
	between.health = 100000
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[4])
	H.GiveTarget(prey)
	for(var/i in 1 to 40)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(H.target == prey && between.health < 100000, "a holder with a grille to smash towards its target lost interest in 10 s")
	between.forceMove(get_step(line[1], NORTH))
	var/held = 0
	for(var/i in 1 to 48)
		unit_test_bt_pass(H.ai_controller)
		held += H.target == prey
	TEST_ASSERT(held > 12 && held < 40, "a holder that smashes a grille beside it when it gives up had its target on [held] of 48 passes; legacy lost it and took it again")
	qdel(between)
	for(var/i in 1 to 40)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(!H.target, "a holder with nothing left to smash kept its target")

/datum/unit_test/behavior_tree_holder_that_smashed_shoots_returning_target/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/range/H = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[1])
	H.wander = FALSE
	H.retreat_distance = 0
	H.ranged_cooldown = 100
	var/obj/structure/grille/beside = allocate(/obj/structure/grille, get_step(line[1], NORTH))
	beside.health = 100000
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[4])
	H.GiveTarget(prey)
	for(var/i in 1 to 24)
		unit_test_bt_pass(H.ai_controller)
		if(!H.target)
			break
	TEST_ASSERT(!H.target && beside.health < 100000, "the holder did not give its target up and smash the grille beside it")
	// The target goes away for a minute, and the mob stays where it smashed.
	prey.forceMove(null)
	for(var/i in 1 to 240)
		unit_test_bt_pass(H.ai_controller)
	prey.forceMove(line[4])
	H.ranged_cooldown = 0
	for(var/i in 1 to 6)
		unit_test_bt_pass(H.ai_controller)
	TEST_ASSERT(H.target == prey && H.ranged_cooldown > 0, "a holder that had smashed and stood idle [H.target ? "took" : "did not keep"] a returning target and [H.ranged_cooldown > 0 ? "shot" : "held its fire"]")

/datum/unit_test/behavior_tree_json_subtree_builds/start()
	var/datum/ai_controller/controller = allocate(/datum/ai_controller)
	var/datum/bt_node/subtree/sub = allocate(/datum/bt_node/subtree)
	sub.behavior_tree_json = "guard.bt.json"
	controller.resolve_node_children(sub)
	TEST_ASSERT(istype(sub.root, /datum/bt_node/composite/selector), "a subtree did not build the compiled tree its behavior_tree_json names")

/datum/unit_test/behavior_tree_cornered_ranged_mob_slides_out/start()
	var/list/line = unit_test_bt_corridor()
	unit_test_bt_clear_bullets(line)
	var/mob/living/simple_animal/hostile/hivebot/range/R = allocate(/mob/living/simple_animal/hostile/hivebot/range, line[2])
	// Walls to the west and south, and a target that stands next to it.
	for(var/dir in alldirs - list(NORTH, EAST, NORTHEAST))
		allocate(/obj/structure/grille, get_step(line[2], dir))
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[3])
	prey.maxHealth = prey.health = 100000
	R.GiveTarget(prey)
	var/datum/ai_movement/basic/movement = R.ai_controller.ai_movement
	var/bites = 0
	for(var/i in 1 to 40)
		var/before = prey.health
		unit_test_bt_pass(R.ai_controller)
		bites += prey.health < before
		movement.next_step_time -= R.ai_controller
		movement.process(R.ai_controller)
	TEST_ASSERT(get_dist(R, prey) > 1 && R.ranged_cooldown > 0 && bites <= 1, "a cornered ranged mob bit [bites] times and ended [get_dist(R, prey)] tiles from a target that stood next to it")

/datum/unit_test/mob_pausing/behavior_tree_skips_paused_pawn/start()
	var/datum/virtual_z/V = test_vlevel()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, test_turf(V))
	TEST_ASSERT(!unit_test_bt_ss_pass(B.ai_controller), "the tree ran for a bear on a paused vLevel")
	V.last_occupied = world.time
	SSmob.update_vlevels()
	TEST_ASSERT(unit_test_bt_ss_pass(B.ai_controller), "the tree did not run once the vLevel had a player")

/datum/unit_test/behavior_tree_smasher_keeps_target_behind_table/start()
	var/mob/living/simple_animal/hostile/carp/C = unit_test_bt_stuck_chase(/obj/structure/table)
	C.environment_smash_flags = SMASH_LIGHT_STRUCTURES
	for(var/i in 1 to 7)
		unit_test_bt_pass(C.ai_controller, 10)
	TEST_ASSERT(C.target, "a smashing mob lost interest while it was breaking the way through")

/datum/unit_test/behavior_tree_greedy_fallback_respects_max_distance/start()
	var/list/line = unit_test_bt_corridor()
	var/turf/start_turf = line[1]
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, start_turf)
	// The goal has to be further away than the direct route reaches, more than the
	// test area holds: the prey stands outside it, on whatever turf is there.
	var/far_x = start_turf.x + AI_DIRECT_PATH_RANGE + BT_TEST_BEYOND_DIRECT_RANGE
	if(far_x > world.maxx)
		far_x = start_turf.x - AI_DIRECT_PATH_RANGE - BT_TEST_BEYOND_DIRECT_RANGE
	var/turf/far_turf = locate(far_x, start_turf.y, start_turf.z)
	TEST_ASSERT_NOTNULL(far_turf, "no far goal for the test")
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, far_turf)
	var/datum/ai_controller/controller = B.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the bear has no AI controller")

	TEST_ASSERT(get_dist(B, prey) > AI_DIRECT_PATH_RANGE, "the far goal is inside the direct route range")
	TEST_ASSERT(!controller.ai_movement.start_moving_towards(controller, prey, BT_TEST_SHORT_PATH_BUDGET), "the greedy fallback started a chase towards a target beyond max_distance")
	TEST_ASSERT(!controller.ai_movement.has_path(controller), "a failed start left a path behind")

/datum/unit_test/behavior_tree_greedy_refill_stops_when_invalid/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[length(line)])
	B.stat_attack = 0
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/ai_movement/basic/movement = controller ? controller.ai_movement : null

	var/failure = null
	if(!movement)
		failure = "the bear has no movement adapter"
	else
		B.GiveTarget(prey)
		movement.path_targets[controller] = prey
		movement.path_stop[controller] = 1
		movement.greedy_paths[controller] = TRUE
		if(!movement.refill_greedy_path(controller))
			failure = "a live target with the controller ON was not refilled; the test setup is wrong"
		else
			controller.ai_status = AI_STATUS_OFF
			if(movement.refill_greedy_path(controller))
				failure = "the greedy refill kept stepping while the controller was OFF"
			controller.ai_status = AI_STATUS_ON
			prey.stat = DEAD
			controller.validated_at -= AI_SCAN_INTERVAL
			if(!failure && movement.refill_greedy_path(controller))
				failure = "the greedy refill kept stepping towards a dead target"
	if(movement)
		movement.stop_moving_towards(controller)
	if(failure)
		TEST_FAIL(failure)

/// Spawners can give a target before the first Life() call.
/datum/unit_test/behavior_tree_bridge_installs_controller/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/creature/cult/C = allocate(/mob/living/simple_animal/hostile/creature/cult, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[1 + BT_TEST_CHASE_START_DISTANCE])
	TEST_ASSERT(!C.ai_controller, "the creature already has a controller; the test no longer covers the lazy install")

	var/new_target = C.FindTarget()
	C.GiveTarget(new_target)
	C.MoveToTarget()
	var/datum/ai_controller/controller = C.ai_controller
	TEST_ASSERT_NOTNULL(controller, "the bridge calls did not install a controller")
	TEST_ASSERT(new_target == prey && controller.blackboard[BB_TARGET] == prey, "FindTarget()/GiveTarget() did not leave the prey on the blackboard")
	TEST_ASSERT(controller.ai_movement.has_path(controller), "MoveToTarget() did not start a chase before the first Life() tick")

/datum/unit_test/behavior_tree_replaced_controller_unregisters_events/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/datum/ai_controller/old_controller = B.ai_controller
	TEST_ASSERT_NOTNULL(old_controller, "the bear has no AI controller")

	var/datum/ai_controller/new_controller = allocate(/datum/ai_controller, B)
	TEST_ASSERT(B.ai_controller == new_controller, "the new controller was not attached")
	for(var/event_type in B.registered_events)
		for(var/key in B.registered_events[event_type])
			var/list/handler = B.registered_events[event_type][key]
			TEST_ASSERT(handler[1] != old_controller, "the pawn still lists the replaced controller for [event_type]")

/datum/unit_test/behavior_tree_parallel_repeat_secondary_delay/start()
	var/datum/ai_controller/controller = allocate(/datum/ai_controller)
	var/datum/bt_node/composite/parallel/node = allocate(/datum/bt_node/composite/parallel)
	node.repeat_secondary = TRUE
	node.repeat_secondary_delay = BT_TEST_REPEAT_DELAY
	var/datum/bt_node/ai_behavior/test/succeed/first = allocate(/datum/bt_node/ai_behavior/test/succeed)
	var/datum/bt_node/ai_behavior/test/succeed/second = allocate(/datum/bt_node/ai_behavior/test/succeed)
	var/datum/bt_node/ai_behavior/test/succeed/third = allocate(/datum/bt_node/ai_behavior/test/succeed)
	node.children = list(first, second, third)
	node.finalize_node(controller, list())

	node.tick(controller, 1)
	node.tick(controller, 1)
	TEST_ASSERT(second.perform_calls == 1 && third.perform_calls == 1, "the delayed secondaries ran [second.perform_calls]/[third.perform_calls] times; expected 1 each")
	TEST_ASSERT_EQUAL(first.perform_calls, 2, "the primary child did not tick every pass")

/// Counts shots while a hivebot chases, optionally with blocked steps.
/datum/unit_test/proc/unit_test_bt_ranged_chase_shots(force_blocks)
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/hivebot/strong/H = allocate(/mob/living/simple_animal/hostile/hivebot/strong, line[1])
	H.wander = 0
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, line[5])
	M.maxHealth = 100000
	M.health = 100000
	var/datum/ai_controller/controller = H.ai_controller
	if(!controller)
		return "the hivebot has no AI controller"
	H.GiveTarget(M)
	H.ranged_cooldown = 0
	var/shots = 0
	var/datum/ai_movement/basic/movement = controller.ai_movement
	for(var/i in 1 to 104)
		if(i % 4 == 0)
			// The target keeps walking: 4 and 5 tiles ahead in turn.
			M.forceMove(M.loc == line[5] ? line[6] : line[5])
		if(i % 8 == 0)
			H.ranged_cooldown = max(0, H.ranged_cooldown - 1)
		if(force_blocks && i == 10 && istype(movement))
			movement.step_blocked[controller] = TRUE
		var/before = H.ranged_cooldown
		unit_test_bt_pass(controller)
		if(H.ranged_cooldown > before)
			shots++
		if(controller.blackboard[BB_TARGET] != M)
			return "the hivebot lost its target on pass [i]"
	// The next run starts on an empty corridor.
	qdel(M)
	qdel(H)
	return shots

/// A ranged mob keeps firing on its cooldown while it chases a moving target,
/// also when its walk is blocked (nothing under the ranged stance may hold
/// RUNNING ahead of use_ability).
/datum/unit_test/behavior_tree_ranged_fires_while_chasing/start()
	for(var/force_blocks in list(FALSE, TRUE))
		var/result = unit_test_bt_ranged_chase_shots(force_blocks)
		if(istext(result))
			return TEST_FAIL(result)
		if(result < 4 || result > 5)
			return TEST_FAIL("[result] shots in 26 s while chasing[force_blocks ? " with blocked steps" : ""], expected 4 or 5 (one per cooldown)")

/// Returns the hog's finder for `source_type`.
/proc/unit_test_bt_finder_for(datum/ai_controller/controller, source_type)
	for(var/datum/bt_node/ai_behavior/acquire_target/finder in unit_test_bt_finders(controller.behavior_nodes))
		if(finder.target_source_type == source_type)
			return finder
	return null

/datum/unit_test/behavior_tree_hog_enemy_preempts_food/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/spacehog/H = allocate(/mob/living/simple_animal/hostile/spacehog, line[1])
	H.wander = 0
	// Hogs get their controller lazily, on the first Life() tick.
	var/datum/ai_controller/controller = H.ensure_ai_controller()
	var/datum/bt_node/ai_behavior/acquire_target/food_finder = controller ? unit_test_bt_finder_for(controller, /datum/target_source/hog_food) : null
	TEST_ASSERT_NOTNULL(food_finder, "the hog has no food finder")
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/food = allocate(/obj/item/weapon/reagent_containers/food/snacks/cracker, line[5])
	var/failure = null
	for(var/stage in list("appears", "attacks"))
		controller.blackboard[BB_TARGET] = food
		controller.target_acquirer = food_finder
		unit_test_bt_pass(controller)
		if(controller.blackboard[BB_TARGET] != food)
			failure = "the hog dropped its food target with nobody around ([stage])"
			break
		var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, line[2])
		M.maxHealth = 100000
		M.health = 100000
		if(stage == "appears")
			for(var/i in 1 to 4)
				unit_test_bt_pass(controller)
				if(controller.blackboard[BB_TARGET] == M)
					break
			if(controller.blackboard[BB_TARGET] != M)
				failure = "an enemy next to a foraging hog was not targeted within 1 s"
		else
			H.adjustBruteLoss(1)
			if(controller.blackboard[BB_TARGET] != M)
				failure = "a hog damaged while foraging did not target the monkey at once"
		qdel(M)
		unit_test_bt_pass(controller)
		if(failure)
			break
	if(failure)
		TEST_FAIL(failure)

/// Drives the walker on a simulated clock: one call of process() per world
/// tick for up to `max_ticks` ticks, moving the walker's step deadline back one
/// tick each time instead of letting real time pass (the MC may skip ticker
/// fires under load, which made a real-time version of this test flaky).
/// Returns the tick numbers on which the pawn changed tile.
/proc/unit_test_bt_simulate_steps(datum/ai_controller/controller, max_ticks)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	var/mob/living/pawn = controller.pawn
	var/list/step_ticks = list()
	var/turf/last = get_turf(pawn)
	for(var/tick in 1 to max_ticks)
		movement.process(controller)
		if(get_turf(pawn) != last)
			last = get_turf(pawn)
			step_ticks += tick
		if(!isnull(movement.next_step_time[controller]))
			movement.next_step_time[controller] -= world.tick_lag
	return step_ticks

/// Checks that consecutive steps are exactly the ticks the walker's schedule
/// allows for `delay` deciseconds: the first tick at which the delay minus half
/// a tick has passed (never earlier, never a tick later).
/proc/unit_test_bt_check_step_ticks(list/step_ticks, delay, what)
	if(length(step_ticks) < 3)
		return "[what]: only [length(step_ticks)] steps"
	var/expected = Ceiling((delay - world.tick_lag / 2) / world.tick_lag)
	for(var/i in 2 to length(step_ticks))
		var/gap = step_ticks[i] - step_ticks[i - 1]
		if(gap != expected)
			return "[what]: steps [gap] ticks ([round(gap * world.tick_lag, 0.01)] ds) apart, expected [expected] ticks ([round(expected * world.tick_lag, 0.01)] ds) for move_to_delay [delay] (deciseconds)"
	if(expected * world.tick_lag < delay - world.tick_lag / 2 - 0.001 || expected * world.tick_lag >= delay + world.tick_lag / 2)
		return "[what]: the schedule steps every [expected * world.tick_lag] ds for a [delay] ds delay"
	return null

/datum/unit_test/behavior_tree_step_rate/start()
	var/list/line = unit_test_bt_corridor()
	var/delay = 3
	var/max_ticks = Ceiling(delay * 6 / world.tick_lag)
	var/failure = null
	// Chase.
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	B.wander = 0
	B.move_to_delay = delay
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, line[length(line)])
	M.anchored = TRUE
	var/datum/ai_controller/controller = B.ai_controller || B.ensure_ai_controller()
	controller.set_ai_status(AI_STATUS_OFF)
	if(!controller.ai_movement.start_moving_towards(controller, M))
		failure = "the chase did not start"
	else
		failure = unit_test_bt_check_step_ticks(unit_test_bt_simulate_steps(controller, max_ticks), delay, "chase")
	controller.ai_movement.stop_moving_towards(controller)
	// The retreat starts on an empty corridor.
	qdel(M)
	qdel(B)
	if(failure)
		return TEST_FAIL(failure)
	// Retreat: the keep-distance leaf seeds the path, the walker walks it.
	B = allocate(/mob/living/simple_animal/hostile/bear, line[2])
	B.wander = 0
	B.move_to_delay = delay
	M = allocate(/mob/living/carbon/monkey, line[1])
	M.anchored = TRUE
	controller = B.ai_controller || B.ensure_ai_controller()
	controller.set_ai_status(AI_STATUS_OFF)
	controller.blackboard[BB_TARGET] = M
	var/datum/bt_node/ai_behavior/flee_target/retreat/leaf = allocate(/datum/bt_node/ai_behavior/flee_target/retreat)
	leaf.flee_distance = length(line) - 1
	leaf.owning_controller = controller
	if(!(leaf.perform(0.25, controller) & AI_BEHAVIOR_SUCCEEDED))
		failure = "the retreat did not start"
	else
		failure = unit_test_bt_check_step_ticks(unit_test_bt_simulate_steps(controller, max_ticks), delay, "retreat")
	controller.ai_movement.stop_moving_towards(controller)
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_crowd_step/start()
	// The middle of the clear test area: the target in the centre, the blocker
	// west of it and the carp west of the blocker, with free floor all round.
	var/turf/center = get_test_centre()
	var/mob/living/carbon/monkey/target = allocate(/mob/living/carbon/monkey, center)
	target.anchored = TRUE
	var/mob/living/carbon/monkey/blocker = allocate(/mob/living/carbon/monkey, get_test_turf(3, 4))
	blocker.anchored = TRUE
	var/mob/living/simple_animal/hostile/carp/C = allocate(/mob/living/simple_animal/hostile/carp, get_test_turf(2, 4))
	C.wander = 0
	var/datum/ai_controller/controller = C.ai_controller
	var/failure = null
	if(!controller)
		failure = "the carp has no AI controller"
	else
		controller.set_ai_status(AI_STATUS_OFF)
		var/datum/ai_movement/basic/movement = controller.ai_movement
		if(!movement.start_moving_towards(controller, target))
			failure = "the chase did not start"
		else
			movement.process(controller)
			if(!target.Adjacent(C))
				failure = "a carp blocked by another mob did not slide to a free side of its target (at [C.x - center.x],[C.y - center.y])"
			else if(movement.take_blocked(controller))
				failure = "the slide was reported as a blocked step"
	if(failure)
		TEST_FAIL(failure)

/// Returns the first node of `node_type` in the controller's resolved tree.
/proc/unit_test_bt_find_node(datum/ai_controller/controller, node_type)
	var/list/to_visit = controller.behavior_nodes ? controller.behavior_nodes.Copy() : list()
	var/index = 1
	while(index <= length(to_visit))
		var/datum/bt_node/node = to_visit[index++]
		if(istype(node, node_type))
			return node
		var/list/children = node.get_children()
		if(children)
			to_visit += children
	return null

/// Returns two east-west adjacent open floors in the middle of the test area, with
/// room to walk round them, and a thin window on the west tile facing east between
/// them.
/datum/unit_test/proc/unit_test_bt_window_pair()
	var/list/pair = unit_test_bt_floor_pair()
	var/obj/structure/window/W = allocate(/obj/structure/window, pair[1])
	W.change_dir(EAST)
	return list(pair[1], pair[2], W)

/datum/unit_test/behavior_tree_cat_kill_needs_adjacency/start()
	var/list/spot = unit_test_bt_window_pair()
	var/obj/structure/window/W = spot[3]
	var/mob/living/simple_animal/cat/C = allocate(/mob/living/simple_animal/cat, spot[1])
	C.wander = 0
	var/mob/living/simple_animal/mouse/M = allocate(/mob/living/simple_animal/mouse, spot[2])
	M.anchored = TRUE
	M.wander = 0
	var/datum/ai_controller/controller = C.ai_controller
	var/failure = null
	if(!controller)
		failure = "the cat has no AI controller"
	else if(M.Adjacent(C))
		failure = "the window does not separate the cat and the mouse; the test setup is wrong"
	else
		controller.blackboard[BB_TARGET] = M
		for(var/i in 1 to 16)
			unit_test_bt_pass(controller)
		if(M.stat == DEAD)
			failure = "the cat killed a mouse through a thin window"
		else
			qdel(W)
			W = null
			controller.blackboard[BB_TARGET] = M
			for(var/i in 1 to 4)
				unit_test_bt_pass(controller)
			if(M.stat != DEAD)
				failure = "the cat did not kill an adjacent mouse on open floor"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_parrot_needs_adjacency/start()
	var/list/spot = unit_test_bt_window_pair()
	var/obj/structure/window/W = spot[3]
	var/mob/living/simple_animal/parrot/P = allocate(/mob/living/simple_animal/parrot, spot[1])
	P.wander = 0
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, spot[2])
	M.anchored = TRUE
	var/datum/ai_controller/controller = P.ai_controller
	var/failure = null
	if(!controller)
		failure = "the parrot has no AI controller"
	else if(M.Adjacent(P))
		failure = "the window does not separate the parrot and the monkey; the test setup is wrong"
	else
		var/health_before = M.health
		P.parrot_interest = M
		P.parrot_state = 18 // PARROT_SWOOP | PARROT_ATTACK
		for(var/i in 1 to 16)
			P.parrot_interest = M
			P.parrot_state = 18
			unit_test_bt_pass(controller)
		if(M.health < health_before)
			failure = "the parrot clawed a monkey through a thin window"
		else
			// Stealing a loose item across the window.
			var/obj/item/weapon/coin/iron/coin = allocate(/obj/item/weapon/coin/iron, spot[2])
			for(var/i in 1 to 16)
				P.parrot_interest = coin
				P.parrot_state = 10 // PARROT_SWOOP | PARROT_STEAL
				unit_test_bt_pass(controller)
			if(P.held_item == coin || coin.loc == P)
				failure = "the parrot stole an item through a thin window"
			else
				qdel(W)
				W = null
				for(var/i in 1 to 16)
					if(M.health < health_before)
						break
					P.parrot_interest = M
					P.parrot_state = 18
					unit_test_bt_pass(controller)
				if(M.health >= health_before)
					failure = "the parrot did not attack an adjacent monkey"
	if(failure)
		TEST_FAIL(failure)

/// TRUE when teleport_near() would find a landing spot in view of `T`.
/proc/unit_test_bt_teleport_landing(turf/T)
	for(var/turf/L in view(T, 4))
		if(L.density || (locate(/obj/machinery/door) in L.contents) || (locate(/obj/structure/window) in L.contents))
			continue
		return TRUE
	return FALSE

/// Returns an open floor at least `min_dist` tiles from `from` on z1, with somewhere
/// for teleport_near() to land, or null. It searches the whole z-level: the
/// roboduck test needs a floor further away than the test area reaches.
/proc/unit_test_bt_far_floor(turf/from, min_dist)
	for(var/turf/T in block(locate(10, 10, 1), locate(world.maxx - 10, world.maxy - 10, 1)))
		if(T.x % 3 || T.y % 3)
			continue
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T) || get_area(T).type == /area)
			continue
		if(!unit_test_bt_teleport_landing(T))
			continue
		if(from && get_dist(T, from) < min_dist)
			continue
		return T
	return null

/datum/unit_test/behavior_tree_roboduck_teleports_again/start()
	// The duck starts in the middle of the test area. The test needs a floor 35
	// tiles away, far outside the area: the enemy is moved there, and the duck
	// teleports after it and back, and may shoot there. Both are allocate()d, so
	// they go when the test ends wherever they are.
	var/turf/first = get_test_centre()
	var/turf/second = unit_test_bt_far_floor(first, 35)
	TEST_ASSERT_NOTNULL(second, "no floor 35 tiles from the test area on z1")
	var/mob/living/simple_animal/hostile/roboduck/D = allocate(/mob/living/simple_animal/hostile/roboduck, first)
	D.wander = 0
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, get_step(first, EAST))
	M.anchored = TRUE
	M.maxHealth = 100000
	M.health = 100000
	D.enemies += M
	var/datum/ai_controller/controller = D.ensure_ai_controller()
	var/failure = null
	if(!controller)
		failure = "the roboduck has no AI controller"
	else
		controller.find_target_now()
		for(var/turf/goal in list(second, first))
			M.forceMove(goal)
			var/back = FALSE
			for(var/i in 1 to 12)
				unit_test_bt_pass(controller)
				D.next_teleport_time -= SS_WAIT_AI_CONTROLLERS
				if(get_dist(D, M) < D.vision_range)
					back = TRUE
					break
			if(!back)
				failure = "the roboduck did not teleport back to an enemy moved [get_dist(D, M)] tiles away within 3 s"
				break
	if(failure)
		TEST_FAIL(failure)

/// Bear whose special state never ends on its own, for the fear interrupt.
/mob/living/simple_animal/complex/bear/unit_test_special

/mob/living/simple_animal/complex/bear/unit_test_special/complex_special_action(seconds_per_tick)
	return FALSE

/// Spawns a complex bear for the interrupt tests and lets its tree settle.
/datum/unit_test/proc/unit_test_bt_complex_bear(turf/T, bear_type = /mob/living/simple_animal/complex/bear)
	var/mob/living/simple_animal/complex/bear/B = allocate(bear_type, T)
	B.wander = FALSE
	B.nutrition = B.max_food
	B.set_objects_in_view(list())
	return B

/// Runs passes until the leaf of `leaf_type` is running; returns the pass count
/// or 0.
/proc/unit_test_bt_until_running(datum/ai_controller/controller, leaf_type, max_passes)
	var/datum/bt_node/ai_behavior/leaf = unit_test_bt_find_node(controller, leaf_type)
	if(!leaf)
		return 0
	for(var/i in 1 to max_passes)
		unit_test_bt_pass(controller)
		if(leaf.running)
			return i
	return 0

/datum/unit_test/behavior_tree_complex_revenge_interrupts_hunt/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1])
	var/mob/living/carbon/monkey/food = allocate(/mob/living/carbon/monkey, line[length(line)])
	food.anchored = TRUE
	var/mob/living/carbon/monkey/attacker = allocate(/mob/living/carbon/monkey, line[2])
	attacker.anchored = TRUE
	var/datum/ai_controller/controller = B.ai_controller
	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else
		B.nutrition = 0
		B.food_target = food
		if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_hunt, 8))
			failure = "the hungry bear did not start hunting; the test setup is wrong"
		else
			B.aggro_drawn(attacker)
			if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_revenge, 4))
				failure = "a hunting complex animal did not turn on its attacker within 1 s"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_complex_hunger_interrupts_flee/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1])
	var/mob/living/carbon/monkey/threat = allocate(/mob/living/carbon/monkey, line[3])
	threat.anchored = TRUE
	var/datum/ai_controller/controller = B.ai_controller
	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else
		B.flee_target = threat
		if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_flee, 8))
			failure = "the bear did not start fleeing; the test setup is wrong"
		else
			B.nutrition = 0
			if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_hunt, 12))
				failure = "a fleeing complex animal that got hungry did not go hunting within 3 s"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_complex_territory_interrupts_flee/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1])
	B.behavior_flags |= ANIMAL_BEHAVIOR_TERRITORIAL
	B.territory = line[1]
	var/mob/living/carbon/monkey/threat = allocate(/mob/living/carbon/monkey, line[4])
	threat.anchored = TRUE
	var/mob/living/carbon/monkey/trespasser = allocate(/mob/living/carbon/monkey, line[3])
	trespasser.anchored = TRUE
	var/datum/ai_controller/controller = B.ai_controller
	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else
		B.flee_target = threat
		if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_flee, 8))
			failure = "the bear did not start fleeing; the test setup is wrong"
		else
			B.set_objects_in_view(list(trespasser))
			if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_territory, 12))
				failure = "a fleeing territorial animal did not defend against a trespasser within 3 s"
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_complex_fear_interrupts_special/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1], /mob/living/simple_animal/complex/bear/unit_test_special)
	var/mob/living/carbon/monkey/threat = allocate(/mob/living/carbon/monkey, line[3])
	threat.anchored = TRUE
	var/datum/ai_controller/controller = B.ai_controller
	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else
		B.special_mode = TRUE
		if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_special, 8))
			failure = "the bear did not start its special action; the test setup is wrong"
		else
			B.flee_target = threat
			if(!unit_test_bt_until_running(controller, /datum/bt_node/ai_behavior/complex_action/complex_flee, 12))
				failure = "an animal in its special action did not flee a threat within 3 s"
	if(failure)
		TEST_FAIL(failure)


/// Simulated clock for unit_test_bt_ss_pass(), in deciseconds.
var/unit_test_bt_sim_now = 0
/// controller -> unit_test_bt_sim_now of its last pass.
var/list/unit_test_bt_sim_last = list()

/// One simulated SSai_controllers pass for `controller`, through the
/// subsystem's own loop (tick_ai_controllers(): the idle schedule's skip and the
/// real elapsed time since the controller's last pass). Returns TRUE when the
/// controller was passed.
/proc/unit_test_bt_ss_pass(datum/ai_controller/controller)
	// Forget deleted controllers, so the list does not keep them (and their pawns) referenced for the rest of the run.
	var/list/gone = list()
	for(var/datum/ai_controller/old as anything in unit_test_bt_sim_last) //as anything: also visits null keys left by hard deletes
		if(QDELETED(old))
			gone += old
	unit_test_bt_sim_last -= gone
	unit_test_bt_pass_index++
	unit_test_bt_sim_now += SS_WAIT_AI_CONTROLLERS
	var/last = unit_test_bt_sim_last[controller]
	if(isnull(last))
		last = unit_test_bt_sim_now - SS_WAIT_AI_CONTROLLERS
	controller.last_select_behaviors_time = world.time - (unit_test_bt_sim_now - last)
	controller.watched = TRUE
	controller.watched_until = world.time + 100000
	if(istype(controller.pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = controller.pawn
		unit_test_bt_next_pass(animal.ai_action_interval)
		unit_test_bt_next_pass(animal.ai_wander_interval)
	var/before = controller.passes_run
	SSai_controllers.tick_ai_controllers(list(controller), SS_WAIT_AI_CONTROLLERS / 10)
	. = controller.passes_run != before
	if(.)
		unit_test_bt_sim_last[controller] = unit_test_bt_sim_now
	unit_test_bt_shift_deadlines(controller, SS_WAIT_AI_CONTROLLERS)

/// An idle hostile controller is passed about once a second by the subsystem's
/// own loop (its finder's slot), and on the very next pass after anything hands
/// it something to do: damage, a target, a status change, find_target_now(),
/// a blackboard write, a retaliation.
/datum/unit_test/behavior_tree_idle_schedule/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	B.wander = 0
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/bt_node/ai_behavior/acquire_target/node = controller?.default_acquire_node
	var/failure = null
	if(!node || !controller.idle_schedule)
		failure = "the bear has no finder or is not on the idle schedule"
	else
		node.target_source_type = /datum/target_source/enemies/unit_test_counter
		var/datum/target_source/enemies/unit_test_counter/source = node.get_target_source()
		var/passes = 0
		for(var/i in 1 to 40)
			if(unit_test_bt_ss_pass(controller))
				passes++
		if(passes < 9 || passes > 12)
			failure = "an idle controller was passed [passes] times in 10 s, expected about 10"
		else if(source.scans != 10)
			failure = "an idle controller searched [source.scans] times in 10 s, expected 10"
		else
			var/list/wakes = list(
				"damage" = "damage",
				"GiveTarget()" = "give",
				"find_target_now()" = "find",
				"a blackboard write" = "bb",
				"a status change" = "status",
			)
			var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
			for(var/what in wakes)
				// Back on the idle schedule first.
				if(controller.blackboard[BB_TARGET])
					B.LoseTarget()
				for(var/i in 1 to 8)
					unit_test_bt_ss_pass(controller)
				if(!controller.next_pass_time)
					failure = "the controller did not go back on the idle schedule before testing [what]"
					break
				switch(wakes[what])
					if("damage")
						B.adjustBruteLoss(1)
					if("give")
						B.GiveTarget(M)
					if("find")
						controller.find_target_now()
					if("bb")
						controller.set_blackboard_key("unit_test_key", TRUE)
					if("status")
						controller.set_ai_status(AI_STATUS_OFF)
						controller.set_ai_status(AI_STATUS_ON)
				if(!unit_test_bt_ss_pass(controller))
					failure = "an idle controller was not passed on the next pass after [what]"
					break
	if(failure)
		TEST_FAIL(failure)

/// A retaliator that is hit (Retaliate()) is woken, and so are the allies it
/// hands its enemies to.
/datum/unit_test/behavior_tree_idle_schedule_retaliate/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/retaliate/clown/C = allocate(/mob/living/simple_animal/hostile/retaliate/clown, pair[1])
	C.wander = 0
	var/datum/ai_controller/controller = C.ai_controller
	var/failure = null
	if(!controller)
		failure = "the clown has no AI controller"
	else
		for(var/i in 1 to 8)
			unit_test_bt_ss_pass(controller)
		if(!controller.next_pass_time)
			failure = "the idle clown is not on the idle schedule"
		else
			C.Retaliate()
			if(!unit_test_bt_ss_pass(controller))
				failure = "a retaliator was not passed on the next pass after Retaliate()"
	if(failure)
		TEST_FAIL(failure)

/// Counts wander steps instead of taking them.
/mob/living/simple_animal/cow/unit_test_wander
	var/steps = 0

/mob/living/simple_animal/cow/unit_test_wander/take_wander_step()
	steps++

/// On the idle schedule the wander leaf keeps its rate: one step per
/// turns_per_move x 2 s, banked over the real time between passes.
/datum/unit_test/behavior_tree_idle_schedule_wander/start()
	var/list/pair = unit_test_bt_floor_pair()
	for(var/turns in list(5, 1))
		var/mob/living/simple_animal/cow/unit_test_wander/W = allocate(/mob/living/simple_animal/cow/unit_test_wander, pair[1])
		W.turns_per_move = turns
		W.stop_automated_movement = FALSE
		W.wander = TRUE
		var/datum/ai_controller/controller = W.ai_controller
		TEST_ASSERT(controller && controller.idle_schedule, "the cow has no controller on the idle schedule")
		var/passes = 0
		// 120 s.
		for(var/i in 1 to 480)
			if(unit_test_bt_ss_pass(controller))
				passes++
		var/expected = 120 / (turns * 2)
		var/steps = W.steps
		qdel(W) // Each cow goes before the next one wanders from the same turf
		if(steps < expected - 1 || steps > expected)
			return TEST_FAIL("turns_per_move [turns]: [steps] wander steps in 120 s on the idle schedule, expected [expected - 1]-[expected]")
		if(passes > 130)
			return TEST_FAIL("turns_per_move [turns]: an idle wanderer was passed [passes] times in 120 s, expected about 120")

/// A stored target that stops being valid is dropped within 1 s, and the attack
/// that falls due in that second does not land on it.
/datum/unit_test/behavior_tree_invalid_target_never_attacked/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	B.wander = 0
	B.stat_attack = 0
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, pair[2])
	M.anchored = TRUE
	M.maxHealth = 100000
	M.health = 100000
	var/datum/ai_controller/controller = B.ai_controller
	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else
		controller.find_target_now()
		var/attacked = FALSE
		for(var/i in 1 to 4)
			unit_test_bt_pass(controller)
			if(!isnull(controller.blackboard[BB_NEXT_ATTACK_TIME]))
				attacked = TRUE
				break
		if(!attacked)
			failure = "the bear never attacked the adjacent monkey; the test setup is wrong"
		else
			// Let the prey die just before the next bite, while the last target check is
			// still recent.
			for(var/i in 1 to 7)
				unit_test_bt_pass(controller)
			M.stat = DEAD
			var/next_attack = controller.blackboard[BB_NEXT_ATTACK_TIME]
			for(var/i in 1 to 4)
				unit_test_bt_pass(controller)
				next_attack -= SS_WAIT_AI_CONTROLLERS
				if(controller.blackboard[BB_NEXT_ATTACK_TIME] > next_attack + 0.01)
					failure = "the bear attacked a target CanAttack() refuses (dead, stat_attack 0)"
					break
			if(!failure && controller.blackboard[BB_TARGET] == M)
				failure = "a target that stopped being valid was still stored 1 s later"
	if(failure)
		TEST_FAIL(failure)

/// The faction skip in scan_candidates() returns exactly the candidates of the
/// unskipped scan.
/datum/unit_test/behavior_tree_faction_skip_equivalent/start()
	// The crowd stands in the clear 5x3 block round the centre of the test area.
	var/turf/center = get_test_centre()
	var/list/crowd = list()
	var/list/crowd_types = list(/mob/living/simple_animal/hostile/carp, /mob/living/simple_animal/hostile/carp, /mob/living/simple_animal/hostile/bear, /mob/living/carbon/monkey, /mob/living/carbon/human, /mob/living/simple_animal/hostile/hivebot, /mob/living/simple_animal/hostile/giant_spider, /mob/living/simple_animal/corgi)
	var/i = 0
	for(var/crowd_type in crowd_types)
		i++
		var/mob/living/L = allocate(crowd_type, locate(center.x - 2 + (i % 5), center.y - 1 + round(i / 5), center.z))
		L.anchored = TRUE
		crowd += L
	var/list/pawn_types = list(
		/mob/living/simple_animal/hostile/carp,
		/mob/living/simple_animal/hostile/bear,
		/mob/living/simple_animal/hostile/hivebot/strong,
		/mob/living/simple_animal/hostile/giant_spider/nurse,
		/mob/living/simple_animal/hostile/alien,
		/mob/living/simple_animal/hostile/retaliate/clown,
		/mob/living/simple_animal/hostile/viscerator,
		/mob/living/simple_animal/hostile/humanoid/russian,
	)
	var/failure = null
	var/datum/target_source/enemies/source = allocate(/datum/target_source/enemies)
	for(var/pawn_type in pawn_types)
		var/mob/living/simple_animal/hostile/H = allocate(pawn_type, center)
		// A carp of the crowd's own faction, then one that attacks its own kind.
		for(var/attack_same in list(0, 1, 2))
			H.attack_same = attack_same
			source.faction_skip = TRUE
			var/list/with_skip = source.scan_candidates(null, H, 7)
			source.faction_skip = FALSE
			var/list/without_skip = source.scan_candidates(null, H, 7)
			if(length(with_skip) != length(without_skip) || length(with_skip - without_skip))
				failure = "[pawn_type] (attack_same [attack_same]): the faction skip found [length(with_skip)] candidates, the full scan [length(without_skip)]"
				break
		qdel(H) // Each pawn goes before the next one scans, so it is never a candidate
		if(failure)
			break
	if(failure)
		TEST_FAIL(failure)

/// Pets search every two seconds, hostiles every second.
/datum/unit_test/behavior_tree_pet_finder_rate/start()
	var/list/trees = list(
		"bt_corgi_tree" = list(bt_corgi_tree(), AI_ACTION_INTERVAL),
		"bt_mouse_tree" = list(bt_mouse_tree(), AI_ACTION_INTERVAL),
		"cat" = list(bt_hunting_idle_tree(/mob/living/simple_animal/mouse, AI_ACTION_INTERVAL), AI_ACTION_INTERVAL),
		"bt_hostile_combat_tree" = list(bt_hostile_combat_tree(), BT_FIND_TARGET_RATE),
		"bt_ranged_hostile_tree" = list(bt_ranged_hostile_tree(), BT_FIND_TARGET_RATE),
	)
	for(var/name in trees)
		var/list/entry = trees[name]
		var/datum/ai_controller/controller = allocate(/datum/ai_controller)
		controller.behavior_nodes = list(entry[1])
		controller.initialize_behavior_tree()
		var/datum/bt_node/composite/parallel/P = controller.behavior_nodes[1]
		var/failure = null
		if(!istype(P) || P.repeat_secondary_delay != entry[2])
			failure = "[name]: the finder runs every [istype(P) ? P.repeat_secondary_delay : "?"] ds, expected [entry[2]]"
		else
			for(var/datum/bt_node/ai_behavior/acquire_target/finder in unit_test_bt_finders(controller.behavior_nodes))
				if(finder.search_interval != entry[2] || finder.get_target_source().poll_cap != entry[2])
					failure = "[name]: a finder rolls its chances over [finder.search_interval] ds, expected [entry[2]]"
		if(failure)
			return TEST_FAIL(failure)
	// The cat's real tree.
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/cat/C = allocate(/mob/living/simple_animal/cat, pair[1])
	var/datum/bt_node/composite/parallel/P = C.ai_controller?.behavior_nodes[1]
	var/delay = istype(P) ? P.repeat_secondary_delay : null
	if(delay != AI_ACTION_INTERVAL)
		return TEST_FAIL("the cat's prey finder runs every [delay] ds, expected [AI_ACTION_INTERVAL]")


/// allow_msg() walks the clients instead of building range(src,16): for every
/// placement a client's mob can have, "on a turf, same z, within 16 tiles" is
/// exactly "in range(src,16)".
/datum/unit_test/behavior_tree_complex_allow_msg_range/start()
	var/list/line = unit_test_bt_corridor()
	var/turf/start = line[1]
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(start)
	var/list/placements = list()
	// The ghosts 16 and 17 tiles away and the mob on another z-level are outside the
	// test area, on whatever turf is there. They are allocate()d, so they go when
	// the test ends.
	for(var/offset in list(16, 17))
		var/turf/T = locate(start.x + offset, start.y, start.z)
		if(T)
			placements["ghost at [offset] tiles"] = allocate(/mob/dead/observer, T)
	placements["living mob on a turf"] = allocate(/mob/living/carbon/monkey, line[3])
	var/obj/structure/closet/locker = allocate(/obj/structure/closet, line[4])
	var/mob/living/carbon/monkey/hidden = allocate(/mob/living/carbon/monkey, locker)
	placements["mob inside a locker"] = hidden
	if(world.maxz >= 2)
		var/turf/far = locate(start.x, start.y, 2)
		if(far)
			placements["mob on another z level"] = allocate(/mob/living/carbon/monkey, far)
	var/failure = null
	var/list/in_range = range(B, 16)
	for(var/what in placements)
		var/mob/M = placements[what]
		if(B.player_mob_near(M) != (M in in_range))
			failure = "[what]: allow_msg() says [B.player_mob_near(M) ? "near" : "not near"], range(src,16) says [(M in in_range) ? "in range" : "out of range"]"
			break
	if(!failure)
		var/old_answer = FALSE
		for(var/mob/m in in_range)
			if(m.client)
				old_answer = TRUE
		if(B.allow_msg() != old_answer)
			failure = "with the test world's clients allow_msg() says [B.allow_msg()], the old range() scan [old_answer]"
	if(failure)
		TEST_FAIL(failure)

/// The surroundings list is built on demand: Life() builds none, a reader gets
/// the same list for 2 s and a fresh one after.
/datum/unit_test/behavior_tree_complex_view_on_demand/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/complex/bear/B = allocate(/mob/living/simple_animal/complex/bear, pair[1])
	var/failure = null
	B.Life()
	if(!isnull(B.cache_objects_in_view))
		failure = "Life() built the surroundings list"
	else
		var/list/first = B.get_objects_in_view()
		if(B.get_objects_in_view() != first)
			failure = "a second reader within 2 s got a new list"
		else
			B.cache_objects_in_view_at -= AI_ACTION_INTERVAL
			if(B.get_objects_in_view() == first)
				failure = "a reader 2 s later got the old list"
	if(failure)
		TEST_FAIL(failure)

/// Returns a floor turf with a clear 7x7 block around it (for the roam tests): the
/// centre of the test area.
/datum/unit_test/proc/unit_test_bt_open_block()
	return get_test_centre()

/// Runs a pending roam search to the end, as the movement ticker would, and
/// returns the most nodes one step expanded.
/proc/unit_test_bt_finish_roam(datum/ai_controller/controller)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	var/most = 0
	var/guard = 0
	while(movement.roam_searches[controller] && guard++ < 100)
		most = max(most, movement.step_roam_search(controller, AI_ROAM_SEARCH_NODES))
	return most

/// The path get_path_to(pawn, goal, 30, 0, null, TRUE, null, TRUE, FALSE, FALSE,
/// TRUE) returns, by a search that never sleeps.
/proc/unit_test_bt_plain_path(mob/pawn, turf/goal)
	var/datum/pathfind/search = new(pawn, goal, null, 30, 0, TRUE, null, FALSE, FALSE, TRUE)
	var/list/path
	if(!search.begin_search())
		path = search.path
	else
		search.step_search(0, FALSE)
		path = search.finish_search()
	qdel(search)
	if(length(path))
		return path.Copy(2)
	return list()

/datum/unit_test/behavior_tree_complex_roam_search/start()
	var/turf/center = unit_test_bt_open_block()
	var/failure = null
	var/list/spawned = list()
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(locate(center.x - 3, center.y, center.z))
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/ai_movement/basic/movement = controller.ai_movement
	// 1. A goal tile with a grille on it, and a grille in the straight line so
	// the cheap route fails: the walk ends next to the goal.
	var/turf/goal = locate(center.x + 1, center.y + 1, center.z)
	spawned += allocate(/obj/structure/grille, goal)
	spawned += allocate(/obj/structure/grille, locate(center.x - 2, center.y, center.z))
	B.ai_roam_to(goal)
	unit_test_bt_finish_roam(controller)
	var/list/path = movement.paths[controller]
	if(!length(path))
		failure = "a roam towards a blocked tile got no path"
	else if(get_dist(path[length(path)], goal) != 1)
		failure = "a roam towards a blocked tile ends [get_dist(path[length(path)], goal)] tiles from it, expected next to it"
	movement.stop_moving_towards(controller)
	for(var/atom/A in spawned)
		qdel(A)
	spawned.Cut()
	// 2. An enterable tile enclosed by grilles on its four sides: the search is
	// capped and the walk goes to the closest tile it found.
	if(!failure)
		// Within the bear's roam range (roam_range()), so the goal itself is searched.
		B.forceMove(locate(center.x - 1, center.y, center.z))
		goal = locate(center.x + 2, center.y, center.z)
		for(var/direction in cardinal)
			spawned += allocate(/obj/structure/grille, get_step(goal, direction))
		var/searches = jps_searches
		B.ai_roam_to(goal)
		var/most = unit_test_bt_finish_roam(controller)
		path = movement.paths[controller]
		if(jps_searches == searches)
			failure = "a roam towards an enclosed tile ran no search; the test setup is wrong"
		else if(most > AI_ROAM_SEARCH_NODES)
			failure = "a roam search expanded [most] nodes in one step, the per-step budget is [AI_ROAM_SEARCH_NODES]"
		else if(jps_last_nodes > AI_ROAM_SEARCH_NODES + 1)
			failure = "the roam search towards an enclosed tile expanded [jps_last_nodes] nodes, cap [AI_ROAM_SEARCH_NODES]"
		else if(!length(path) || get_dist(path[length(path)], goal) > 1)
			failure = "a roam towards an enclosed tile does not get as close as it can ([length(path) ? get_dist(path[length(path)], goal) : "no path"])"
		movement.stop_moving_towards(controller)
		for(var/atom/A in spawned)
			qdel(A)
		spawned.Cut()
	// 3. A reachable goal behind an obstacle: onto the goal, by the same path as
	// the plain search.
	if(!failure)
		// A four-tile path round the grille: within the bear's roam range.
		B.forceMove(locate(center.x - 2, center.y, center.z))
		goal = locate(center.x, center.y, center.z)
		spawned += allocate(/obj/structure/grille, locate(center.x - 1, center.y, center.z))
		// The plain search without get_path_to(): that one can sleep (waiting
		// for a pathfinder slot, CHECK_TICK), and the test must stay in one tick.
		var/list/old_path = unit_test_bt_plain_path(B, goal)
		var/turf/bear_turf = get_turf(B)
		B.ai_roam_to(goal)
		unit_test_bt_finish_roam(controller)
		var/list/new_path = movement.paths[controller]
		if(!length(old_path))
			failure = "the reachable roam goal has no path; the test setup is wrong"
		else if(bear_turf != locate(center.x - 2, center.y, center.z) || get_turf(B) != bear_turf)
			failure = "the bear moved during the test; the test setup is wrong"
		else if(length(new_path) != length(old_path) || length(new_path - old_path))
			var/list/roam_tiles = list()
			for(var/turf/step_turf in new_path)
				roam_tiles += "[step_turf.x - center.x],[step_turf.y - center.y]"
			var/list/plain_tiles = list()
			for(var/turf/step_turf in old_path)
				plain_tiles += "[step_turf.x - center.x],[step_turf.y - center.y]"
			failure = "the roam path differs from the plain search's path ([length(new_path)] vs [length(old_path)] steps): roam [jointext(roam_tiles, " ")], plain [jointext(plain_tiles, " ")], bear at [B.x - center.x],[B.y - center.y], centre [center.x],[center.y]"
		else if(new_path[length(new_path)] != goal)
			failure = "a reachable roam goal is not walked onto"
		movement.stop_moving_towards(controller)
	if(failure)
		TEST_FAIL(failure)

/// Where the detour tests put the pocket: in the middle row of the test area, two
/// tiles from its west edge. The roam goals then fall in the area's east column,
/// AI_ROAM_RANGE_MIN + 2 tiles east of the pocket's back column. The pocket's
/// open side is the column just west of the area, which the detour runs through
/// to get round the pocket by the area's bottom row; the test only reads it.
/datum/unit_test/proc/unit_test_bt_pocket_centre()
	return get_test_turf(2, 4)

/// A pocket of grilles around `center`, open to the west: a pawn in its back
/// column (x = center.x) needs 12 steps to get east of it. Returns the grilles.
/datum/unit_test/proc/unit_test_bt_roam_pocket(turf/center)
	var/list/grilles = list()
	for(var/dy in -3 to 3)
		grilles += allocate(/obj/structure/grille, locate(center.x + 1, center.y + dy, center.z))
	for(var/dx in -2 to 0)
		grilles += allocate(/obj/structure/grille, locate(center.x + dx, center.y + 3, center.z))
		grilles += allocate(/obj/structure/grille, locate(center.x + dx, center.y - 3, center.z))
	return grilles

/// A bear for the detour tests: slow enough that its roam range is
/// AI_ROAM_RANGE_MIN, far less than the 12 steps out of the pocket.
/datum/unit_test/proc/unit_test_bt_straggler(turf/T)
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(T)
	B.movespeed = AI_ACTION_INTERVAL / AI_ROAM_RANGE_MIN
	return B

/// A roam goal east of the pocket and beyond `pawn`'s roam range, so the roam
/// plan makes no progress and a detour search starts.
/proc/unit_test_bt_detour_goal(mob/living/pawn)
	var/datum/ai_movement/basic/movement = pawn.ai_controller.ai_movement
	var/range = movement.roam_range(pawn)
	return locate(min(world.maxx, pawn.x + range + 2), pawn.y, pawn.z)

/// A straggler's detour search runs on the movement ticker while the animal
/// takes its wander steps. A later roam goal a few tiles away keeps the search,
/// and the finished path is joined from where the animal stands.
/datum/unit_test/behavior_tree_complex_roam_detour_wander/start()
	// The pocket fills the west half of the test area and the roam goals fall in
	// its east column (see unit_test_bt_pocket_centre()).
	var/turf/center = unit_test_bt_pocket_centre()
	unit_test_bt_roam_pocket(center)
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_straggler(center)
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/ai_movement/basic/movement = controller.ai_movement
	var/turf/start = get_turf(B)
	var/turf/goal = unit_test_bt_detour_goal(B)
	var/failure = null
	B.ai_roam_to(goal)
	var/datum/pathfind/search = movement.roam_searches[controller]
	if(!search)
		failure = "a roam goal past the pocket started no detour search; the test setup is wrong"
	else
		movement.step_roam_search(controller, 2)
		// Two wander steps, west then north, and the next roam goal 3 tiles off.
		B.forceMove(get_step(B, WEST))
		B.forceMove(get_step(B, NORTH))
		B.ai_roam_to(locate(goal.x, goal.y + 3, goal.z))
		if(get_turf(B) != locate(center.x - 1, center.y + 1, center.z))
			failure = "the wander steps did not move the bear; the test setup is wrong"
		else if(movement.roam_searches[controller] != search)
			failure = "the detour search was dropped or restarted by the wander steps or a roam goal 3 tiles off"
		else
			unit_test_bt_finish_roam(controller)
			var/list/path = movement.paths[controller]
			if(!length(path))
				failure = "the finished detour was thrown away after the wander steps"
			else if(get_dist(B, path[1]) != 1)
				failure = "the detour path does not start next to the bear ([get_dist(B, path[1])] tiles)"
			else if(get_dist(path[length(path)], goal) >= get_dist(start, goal))
				failure = "the detour path gets no closer to the goal"
			else
				var/turf/at = get_turf(B)
				for(var/turf/step_turf in path)
					if(get_dist(at, step_turf) != 1 || at.LinkBlockedWithAccess(step_turf, B))
						failure = "the detour path has a step the bear cannot take ([at.x - center.x],[at.y - center.y] to [step_turf.x - center.x],[step_turf.y - center.y])"
						break
					at = step_turf
	movement.stop_moving_towards(controller)
	if(failure)
		TEST_FAIL(failure)

/// Five stragglers start detour searches together: on the movement ticker's
/// per-tick node floor alone (the time budget aside) every one gets its path
/// within 5 * AI_ROAM_DETOUR_NODES / AI_ROAM_SEARCH_TICK_NODES world ticks.
/datum/unit_test/behavior_tree_complex_roam_detour_queue/start()
	// The pocket fills the west half of the test area and the roam goals fall in
	// its east column (see unit_test_bt_pocket_centre()).
	var/turf/center = unit_test_bt_pocket_centre()
	unit_test_bt_roam_pocket(center)
	var/list/bears = list()
	var/failure = null
	// Only these searches on the ticker: the world's own would share the budget.
	var/list/world_searches = ai_roam_searching
	ai_roam_searching = list()
	for(var/dy in -2 to 2)
		var/mob/living/simple_animal/complex/bear/B = unit_test_bt_straggler(locate(center.x, center.y + dy, center.z))
		bears += B
		B.ai_roam_to(unit_test_bt_detour_goal(B))
		var/datum/ai_movement/basic/movement = B.ai_controller.ai_movement
		if(!movement.roam_searches[B.ai_controller])
			failure = "a straggler in the pocket started no detour search; the test setup is wrong"
	var/bound = -round(-5 * AI_ROAM_DETOUR_NODES / AI_ROAM_SEARCH_TICK_NODES)
	var/ticks = 0
	while(!failure && length(ai_roam_searching) && ticks < bound)
		SSai_movement.advance_roam_searches()
		ticks++
	if(!failure && length(ai_roam_searching))
		failure = "[length(ai_roam_searching)] of 5 detour searches still pending after [ticks] world ticks"
	if(!failure)
		for(var/mob/living/simple_animal/complex/bear/B in bears)
			var/datum/ai_movement/basic/movement = B.ai_controller.ai_movement
			if(!length(movement.paths[B.ai_controller]))
				failure = "a straggler got no detour path"
				break
	ai_roam_searching = world_searches
	for(var/mob/living/simple_animal/complex/bear/B in bears)
		B.ai_controller.ai_movement.stop_moving_towards(B.ai_controller)
	if(failure)
		TEST_FAIL(failure)

/// Counts what the idle complex animal does.
/mob/living/simple_animal/complex/bear/unit_test_idle
	var/wander_steps = 0
	var/roam_goals = 0

/mob/living/simple_animal/complex/bear/unit_test_idle/take_wander_step()
	wander_steps++

/mob/living/simple_animal/complex/bear/unit_test_idle/ai_roam_to(turf/destination)
	roam_goals++

/// Runs a simulated minute for an idle complex bear and returns its counts.
/datum/unit_test/proc/unit_test_bt_idle_complex_minute(turf/T, schedule)
	var/mob/living/simple_animal/complex/bear/unit_test_idle/B = unit_test_bt_complex_bear(T, /mob/living/simple_animal/complex/bear/unit_test_idle)
	B.wander = TRUE
	B.turns_per_move = 2
	var/datum/ai_controller/controller = B.ai_controller
	controller.idle_schedule = schedule
	var/list/polls = list()
	for(var/datum/bt_node/decorator/complex_interrupt/watch in controller.polling_observers)
		if(watch.polling_interval_deciseconds)
			polls[watch.interrupt] = 0
	var/list/last_polls = list()
	var/start_passes = controller.passes_run
	for(var/i in 1 to 240)
		for(var/datum/bt_node/decorator/complex_interrupt/watch in controller.polling_observers)
			if(watch.polling_interval_deciseconds)
				last_polls[watch.interrupt] = watch.last_poll_time
		unit_test_bt_ss_pass(controller)
		for(var/datum/bt_node/decorator/complex_interrupt/watch in controller.polling_observers)
			// unit_test_bt_ss_pass() shifted it back one pass: a poll stamped it now.
			if(watch.polling_interval_deciseconds && watch.last_poll_time > last_polls[watch.interrupt] - SS_WAIT_AI_CONTROLLERS / 2)
				polls[watch.interrupt]++
	var/list/result = list("passes" = controller.passes_run - start_passes, "wander" = B.wander_steps, "roam" = B.roam_goals)
	for(var/key in polls)
		result["poll [key]"] = polls[key]
	qdel(B) // The second minute starts with a fresh bear on the same turf
	return result

/// An idle complex animal is passed about once per 2 s, with the same wander
/// steps, roam goals and interrupt polls as when it is passed every 0.25 s.
/datum/unit_test/behavior_tree_complex_idle_schedule/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/list/every_pass = unit_test_bt_idle_complex_minute(pair[1], FALSE)
	var/list/scheduled = unit_test_bt_idle_complex_minute(pair[1], TRUE)
	if(scheduled["passes"] < 28 || scheduled["passes"] > 34)
		return TEST_FAIL("an idle complex animal was passed [scheduled["passes"]] times in a minute, expected about 30 (every pass: [every_pass["passes"]])")
	for(var/key in every_pass)
		if(key == "passes")
			continue
		if(abs(every_pass[key] - scheduled[key]) > 1)
			return TEST_FAIL("[key]: [scheduled[key]] in a minute on the idle schedule, [every_pass[key]] when passed every 0.25 s")
	if(every_pass["roam"] < 25)
		return TEST_FAIL("only [every_pass["roam"]] roam goals in a minute; the test setup is wrong")

/// aggro_drawn(), an attack that sends a non-retaliating animal fleeing and a
/// pack member's rally_hunt() each bring the next pass at once.
/datum/unit_test/behavior_tree_complex_idle_wakes/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, line[length(line)])
	M.anchored = TRUE
	var/failure = null
	for(var/what in list("aggro_drawn()", "an attack (flee)", "rally_hunt()"))
		var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1])
		var/mob/living/simple_animal/complex/bear/ally = null
		var/datum/ai_controller/controller = B.ai_controller
		for(var/i in 1 to 12)
			unit_test_bt_ss_pass(controller)
		if(!controller.next_pass_time)
			failure = "[what]: the idle bear is not on the idle schedule; the test setup is wrong"
		else
			switch(what)
				if("aggro_drawn()")
					B.aggro_drawn(M)
				if("an attack (flee)")
					B.behavior_flags &= ~ANIMAL_BEHAVIOR_RETALIATE
					B.unarmed_attacked(M, 0, BRUTE, LIMB_CHEST)
				if("rally_hunt()")
					ally = unit_test_bt_complex_bear(line[2])
					ally.set_objects_in_view(list(B))
					ally.rally_hunt(M)
			if(!unit_test_bt_ss_pass(controller))
				failure = "an idle complex animal was not passed on the next pass after [what]"
		// The next wake starts with fresh bears on the same turfs.
		if(ally)
			qdel(ally)
		qdel(B)
		if(failure)
			break
	if(failure)
		TEST_FAIL(failure)

/datum/unit_test/behavior_tree_object_searcher_rate/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/giant_spider/S = allocate(/mob/living/simple_animal/hostile/giant_spider, pair[1])
	S.wander = 0
	S.search_objects = 1
	var/datum/ai_controller/controller = S.ensure_ai_controller()
	var/datum/bt_node/ai_behavior/acquire_target/node = controller?.default_acquire_node
	TEST_ASSERT_NOTNULL(node, "the spider has no target finder")
	node.target_source_type = /datum/target_source/enemies/unit_test_counter
	var/datum/target_source/enemies/unit_test_counter/source = node.get_target_source()
	for(var/i in 1 to 80)
		unit_test_bt_pass(controller)
	var/with_objects = source.scans
	S.search_objects = 0
	for(var/i in 1 to 80)
		unit_test_bt_pass(controller)
	var/without_objects = source.scans - with_objects
	if(with_objects < 9 || with_objects > 11)
		return TEST_FAIL("[with_objects] searches in 20 s while searching for objects, expected 10")
	if(without_objects < 19 || without_objects > 21)
		return TEST_FAIL("[without_objects] searches in 20 s after object search stopped, expected 20")

/datum/unit_test/behavior_tree_unconscious_pawn_is_inert/start()
	var/list/pair = unit_test_bt_floor_pair()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, pair[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, pair[2])
	var/datum/ai_controller/controller = B.ai_controller
	B.stat = UNCONSCIOUS
	unit_test_bt_pass(controller)
	TEST_ASSERT(!controller.blackboard[BB_TARGET] && !B.FindTarget(), "an unconscious bear acquired a target")
	controller.set_blackboard_key(BB_TARGET, prey)
	unit_test_bt_pass(controller)
	TEST_ASSERT_EQUAL(prey.getBruteLoss(), 0, "an unconscious bear attacked")
	B.stat = CONSCIOUS
	unit_test_bt_pass(controller)
	TEST_ASSERT(prey.getBruteLoss() > 0, "the bear did not attack once it woke")

/datum/unit_test/behavior_tree_failed_search_backs_off/start()
	var/list/line = unit_test_bt_corridor()
	var/mob/living/simple_animal/hostile/bear/B = allocate(/mob/living/simple_animal/hostile/bear, line[1])
	var/mob/living/carbon/monkey/prey = allocate(/mob/living/carbon/monkey, line[BT_TEST_SHORT_PATH_BUDGET + 2])
	allocate(/obj/structure/table, line[2])
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/ai_movement/movement = controller.ai_movement
	TEST_ASSERT(!movement.start_moving_towards(controller, prey, BT_TEST_SHORT_PATH_BUDGET), "the short budget reached the prey")
	// A search with the full budget finds the way round the table, so a one-step greedy path means none ran.
	movement.start_moving_towards(controller, prey)
	TEST_ASSERT_EQUAL(length(movement.paths[controller]), 1, "a failed search was repeated at once")
	unit_test_bt_shift_deadlines(controller, AI_PATH_RETRY_DELAY)
	movement.start_moving_towards(controller, prey)
	TEST_ASSERT(length(movement.paths[controller]) > 1, "the search was not retried after the delay")

/datum/unit_test/behavior_tree_cornered_flee_sidesteps/start()
	var/turf/pen = get_test_centre()
	var/mob/living/simple_animal/hostile/deer/D = allocate(/mob/living/simple_animal/hostile/deer, pen)
	var/mob/living/carbon/monkey/threat = allocate(/mob/living/carbon/monkey, locate(pen.x, pen.y - 3, pen.z))
	// A dead end two tiles wide: the deer can only shuffle between them.
	for(var/list/offset in list(list(-1, 0), list(2, 0), list(0, 1), list(1, 1), list(2, 1)))
		allocate(/obj/structure/table, locate(pen.x + offset[1], pen.y + offset[2], pen.z))
	var/datum/ai_movement/basic/movement = D.ai_controller.ai_movement
	D.get_spooked(threat)
	var/moves = 0
	for(var/i in 1 to 12)
		var/turf/before = D.loc
		unit_test_bt_pass(D.ai_controller)
		movement.next_step_time -= D.ai_controller
		movement.process(D.ai_controller)
		moves += D.loc != before
		TEST_ASSERT(get_dist(D, threat) >= 2, "the fleeing deer walked up to the threat")
	TEST_ASSERT(moves >= 6, "a cornered deer moved [moves] times in 12 passes")

#undef BT_TEST_CORRIDOR_STEPS
#undef BT_TEST_CHASE_START_DISTANCE
#undef BT_TEST_SHORT_PATH_BUDGET
#undef BT_TEST_BEYOND_DIRECT_RANGE
#undef BT_TEST_REPEAT_DELAY
