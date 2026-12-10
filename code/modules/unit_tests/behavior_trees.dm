// Behavior tree port: state-ownership invariants.
//
// These cover the transitions the legacy Life() pipeline used to perform on its
// own (drop a target that left the view, drop object targets when damaged,
// restore object searching once nothing is left to fight) plus the cocoon guard
// that stops spin_cocoon() from nesting cocoons on every retry.
//
// The map's bottom-left corner is space and mobs spawned there are relocated, so
// the tests look for an open floor pair instead of using run_loc_bottom_left.
// Each test qdels what it creates; the framework's area cleanup cannot reach it.

/// Returns two adjacent open simulated floor turfs on z1, or null.
/proc/unit_test_bt_floor_pair()
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || T.density)
			continue
		var/turf/E = get_step(T, EAST)
		if(E && istype(E, /turf/simulated/floor) && !E.density)
			return list(T, E)
	return null

/datum/unit_test/behavior_tree_target_dropped_when_contained/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = new(pair[1])
	var/obj/item/device/radio/intercom/IC = new(pair[2])
	if(!Q.ai_controller)
		qdel(IC)
		qdel(Q)
		return fail("the queen spider has no AI controller")

	Q.ai_controller.blackboard[BB_TARGET] = IC
	var/vision_bump = 3
	Q.vision_range = Q.idle_vision_range + vision_bump
	Q.ai_search_objects_suspended = TRUE
	// Legacy AttackTarget() dropped targets that were no longer in ListTargets().
	var/obj/effect/spider/cocoon/C = new(get_turf(IC))
	IC.forceMove(C)
	for(var/i in 1 to 3)
		Q.ai_controller:SelectBehaviors(1)
		if(Q.ai_controller.blackboard[BB_TARGET] != IC)
			if(Q.vision_range != Q.idle_vision_range)
				qdel(IC)
				qdel(C)
				qdel(Q)
				return fail("dropping a target did not reset the vision range (legacy LoseAggro)")
			if(Q.ai_search_objects_suspended)
				qdel(IC)
				qdel(C)
				qdel(Q)
				return fail("dropping a target left object searching suspended")
			qdel(IC)
			qdel(C)
			qdel(Q)
			return
	qdel(IC)
	qdel(C)
	qdel(Q)
	fail("a cocooned target stayed on the blackboard")

/datum/unit_test/behavior_tree_damage_drops_object_target/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = new(pair[1])
	var/obj/item/device/radio/intercom/IC = new(pair[2])
	if(!Q.ai_controller)
		qdel(IC)
		qdel(Q)
		return fail("the queen spider has no AI controller")

	Q.ai_controller.blackboard[BB_TARGET] = IC
	Q.adjustBruteLoss(10)
	if(Q.search_objects)
		fail("damage did not suspend object searching")
	if(Q.ai_controller.blackboard[BB_TARGET])
		fail("the object target stayed on the blackboard after damage")
	if(!Q.ai_search_objects_suspended)
		fail("the suspended flag was not set")
	qdel(IC)
	qdel(Q)

/datum/unit_test/behavior_tree_restores_object_search/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = new(pair[1])
	var/datum/ai_controller/controller = new(Q)
	// A prey type that is not in the test world: no candidates, so the leaf takes
	// the "nothing left to fight" path (legacy LoseAggro()).
	var/datum/bt_node/ai_behavior/acquire_target/node = new
	node.target_source_type = /datum/target_source/prey
	node.target_source_config = list("prey_type" = /mob/living/simple_animal/hostile/monster/cyber_horror)

	Q.search_objects = 0
	Q.ai_search_objects_suspended = TRUE
	node.perform(1, controller)
	if(Q.search_objects != initial(Q.search_objects))
		fail("object searching was not restored once no target was left")
	if(Q.ai_search_objects_suspended)
		fail("the suspended flag was not cleared")
	qdel(node)
	qdel(controller)
	qdel(Q)

/datum/unit_test/behavior_tree_cocoon_guard/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/turf/target_turf = pair[2]
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = new(pair[1])
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/S = new(target_turf)
	new /obj/effect/spider/cocoon(target_turf)
	var/cocoons_before = 0
	for(var/obj/effect/spider/cocoon/found in target_turf)
		cocoons_before++

	// The guard must return before do_after(), so this call is instant and the
	// snack is not swallowed by a second, nested cocoon.
	Q.spin_cocoon(S)
	if(S.loc != target_turf)
		fail("a target on an already cocooned turf was moved again")
	var/cocoons_after = 0
	for(var/obj/effect/spider/cocoon/found in target_turf)
		cocoons_after++
	if(cocoons_after != cocoons_before)
		fail("spin_cocoon nested cocoons ([cocoons_before] -> [cocoons_after])")
	for(var/obj/effect/spider/cocoon/found in target_turf)
		qdel(found)
	qdel(S)
	qdel(Q)

/datum/unit_test/behavior_tree_movement_cadence/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	B.move_to_delay = 2
	var/datum/ai_controller/controller = new(B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!istype(movement))
		qdel(B)
		return fail("the controller has no basic movement adapter")

	// move_to_delay is in deciseconds, the delay the old Goto() chase loop slept
	// between steps (and the Lag of walk_to()/walk_away(), also deciseconds).
	var/expected = 2
	var/actual = movement.get_step_interval(controller)
	if(abs(actual - expected) > 0.001)
		fail("step interval [actual] does not match the legacy [expected] ds for move_to_delay 2")
	qdel(controller)
	qdel(B)

/// The movement adapter must never spend more than one step in a single world
/// tick: the old step-credit loop turned a whole second of walking into an
/// instant teleport during the planning tick.
/datum/unit_test/behavior_tree_movement_no_burst/start()
	// Other tests qdel mobs between ticks; a deferred qdel still blocks its turf,
	// so look for a pair that is actually clear instead of trusting the type.
	var/turf/from_turf = null
	var/turf/to_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/turf/E = get_step(T, EAST)
		if(E && istype(E, /turf/simulated/floor) && !is_blocked_turf(E))
			from_turf = T
			to_turf = E
			break
	if(!from_turf)
		return fail("no clear floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(from_turf)
	B.move_to_delay = 2
	var/datum/ai_controller/controller = new(B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!istype(movement) || !SSpathfinder)
		qdel(controller)
		qdel(B)
		return fail("the movement adapter or the pathfinder subsystem is missing")

	if(!movement.start_moving_towards(controller, to_turf))
		qdel(controller)
		qdel(B)
		return fail("the adapter could not start moving")
	if(!(controller in ai_movement_active))
		qdel(controller)
		qdel(B)
		return fail("the moving controller was not registered with SSai_movement")

	// The path may start one tile away; a map mob can also wander onto the
	// destination while get_path_to() stoplag()s, so do not require the Move to
	// succeed. The invariant is that only one step is attempted per tick.
	var/moved_first = movement.process(controller)
	var/next_due = movement.next_step_time[controller]
	var/turf/after_first = get_turf(B)
	var/moved_second = movement.process(controller)
	var/turf/after_second = get_turf(B)
	var/failure = null
	if(isnull(next_due) || next_due <= world.time)
		failure = "the adapter did not schedule the next step for a later tick"
	else if(moved_second || after_second != after_first)
		failure = "the adapter spent more than one step in the same world tick"
	else if(!moved_first && !movement.take_blocked(controller))
		failure = "a refused step neither moved the pawn nor reported a blocker"

	movement.stop_moving_towards(controller)
	if(controller in ai_movement_active)
		failure = failure || "stop_moving_towards() left the controller in the movement ticker"
	qdel(controller)
	qdel(B)
	if(failure)
		fail(failure)

/// Ranged mobs keep the legacy chase: a goliath with no retreat distance has to
/// close in while its tentacle attack cools down, not hold position at range.
/// A cached path stays valid while the target is still on the turf the path was
/// built for. Re-pathing on a step count made crowds recompute A* every second
/// against a target that had not moved.
/// An open corridor uses the straight-line route instead of A*: the path is
/// walkable, cardinal and ends adjacent to a melee prey. An obstacle in the line
/// removes the direct option so the caller falls back to get_path_to().
/// A due step must actually move the pawn. vg's living Move() can return null
/// while moving, so the adapter has to compare turfs instead of trusting the
/// return value; trusting it dropped the path after every step and made every
/// tree pawn crawl at one tile per planning tick.
/// The pacify-aura gate must still pacify a mob next to an aura mob, but must not
/// scan view() when no aura mob exists at all (the registry makes that case free).
/// It uses its own isolated floor so a qdel-pending aura mob from another test
/// cannot pacify the subject before the assertion.
/// The controller tick is independent of Life(), so the same gate has to hold in
/// SelectBehaviors(): a pacified hostile must not seed a chase or attack, and it
/// must resume planning once the aura goes away.
/datum/unit_test/behavior_tree_pacify_aura_gate/start()
	var/turf/from_turf = locate(60, 60, 1)
	var/turf/to_turf = locate(61, 60, 1)
	var/turf/prey_turf = locate(62, 60, 1)
	if(!from_turf || !to_turf || !prey_turf)
		return fail("the test map has no turfs at 60,60")
	if(!istype(from_turf, /turf/simulated/floor))
		new /turf/simulated/floor/plating(from_turf)
	if(!istype(to_turf, /turf/simulated/floor))
		new /turf/simulated/floor/plating(to_turf)
	if(!istype(prey_turf, /turf/simulated/floor))
		new /turf/simulated/floor/plating(prey_turf)
	var/mob/living/simple_animal/hostile/bear/B = new(from_turf)
	var/mob/living/simple_animal/capybara/K = null
	var/mob/living/carbon/monkey/prey = null
	var/failure = null
	if(B.is_pacified())
		failure = "a mob with no pacify aura nearby was already pacified"
	else
		K = new(to_turf)
		if(!(K in pacify_aura_mobs))
			failure = "the capybara's aura was not registered"
		else if(!B.is_pacified())
			failure = "an adjacent pacify aura did not pacify the mob"
		else
			prey = new(prey_turf)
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
	if(prey)
		qdel(prey)
	if(K)
		qdel(K)
	qdel(B)
	if(failure)
		fail(failure)

/// External code still talks to the legacy API: GiveTarget()/LoseTarget() must
/// seed and clear the tree's blackboard, not just the old target var.
/datum/unit_test/behavior_tree_give_target_bridge/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/mob/living/carbon/monkey/prey = new(pair[2])
	var/datum/ai_controller/controller = B.ai_controller
	if(!controller)
		qdel(prey)
		qdel(B)
		return fail("the bear has no AI controller")

	var/failure = null
	B.GiveTarget(prey)
	if(controller.blackboard[BB_TARGET] != prey)
		failure = "GiveTarget() did not seed BB_TARGET"
	else if(B.target != prey)
		failure = "GiveTarget() did not mirror the target onto the legacy var"
	else if(!B.ai_has_target())
		failure = "the pawn did not report the tree target"
	else
		B.LoseTarget()
		if(controller.blackboard[BB_TARGET])
			failure = "LoseTarget() left the tree target on the blackboard"
		else if(B.target)
			failure = "LoseTarget() left the legacy target set"
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// Wolves used to hand pack members a target by writing the legacy `target` var;
/// that must also seed the pack member's tree.
/datum/unit_test/behavior_tree_wolf_pack_target/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/wolf/alpha = new(pair[1])
	var/mob/living/simple_animal/hostile/wolf/pack = new(pair[2])
	var/mob/living/carbon/monkey/prey = new(pair[2])
	prey.maxHealth = 1000000
	prey.health = 1000000
	var/datum/ai_controller/alpha_controller = alpha.ai_controller
	if(!alpha_controller)
		alpha_controller = alpha.use_hostile_tree()
	var/datum/ai_controller/pack_controller = pack.ai_controller
	if(!pack_controller)
		pack_controller = pack.use_hostile_tree()
	alpha.pack_alpha = alpha
	pack.pack_alpha = alpha

	alpha.target = prey
	alpha.AttackingTarget()

	var/failure = null
	if(pack_controller.blackboard[BB_TARGET] != prey)
		failure = "the pack member's tree did not receive the alpha's target"
	qdel(prey)
	qdel(pack)
	qdel(alpha)
	if(failure)
		fail(failure)

/// A hostile stored in a lazarus capsule must stop planning, or the movement
/// ticker can walk it out of the capsule.
/datum/unit_test/behavior_tree_mobcapsule_pauses_ai/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/mob/living/carbon/monkey/prey = new(pair[2])
	var/mob/living/carbon/human/user = new(pair[1])
	var/obj/item/device/mobcapsule/capsule = new(pair[2])
	var/datum/ai_controller/controller = B.ai_controller
	if(!controller)
		qdel(capsule)
		qdel(user)
		qdel(prey)
		qdel(B)
		return fail("the bear has no AI controller")
	B.GiveTarget(prey)

	var/failure = null
	if(capsule.insert(B, user) != 1)
		failure = "the capsule refused the hostile"
	else if(controller.ai_status != AI_STATUS_OFF)
		failure = "the captured hostile kept its AI running"
	else if(controller.blackboard[BB_TARGET])
		failure = "the captured hostile kept its target"
	else
		capsule.dump_contents(user)
		if(controller.ai_status != AI_STATUS_ON)
			failure = "the released hostile did not resume its AI"
	qdel(capsule)
	qdel(user)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// Death parks the controller; a revive (lazarus injector or admin rejuvenate)
/// must put it back to work instead of leaving the mob standing inert.
/datum/unit_test/behavior_tree_revive_reenables_ai/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/datum/ai_controller/controller = B.ai_controller
	if(!controller)
		qdel(B)
		return fail("the bear has no AI controller")
	B.death()
	var/failure = null
	if(controller.ai_status != AI_STATUS_OFF)
		failure = "death left the controller running"
	else
		B.revive()
		B.Life() // simple animals become conscious again on their next Life() tick
		if(controller.ai_status != AI_STATUS_ON)
			failure = "revive left the controller parked"
	qdel(B)
	if(failure)
		fail(failure)

/// Legacy FindTarget() scanned oview(vision_range); the acquire leaf must keep
/// that reach instead of the generic fallback.
/datum/unit_test/behavior_tree_acquire_uses_vision_range/start()
	var/corridor_length = 5
	var/short_sight = 3
	var/long_sight = corridor_length + 1
	var/turf/base = null
	var/turf/prey_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || T.density)
			continue
		var/turf/candidate = T
		var/clear = TRUE
		for(var/i in 1 to corridor_length)
			candidate = get_step(candidate, EAST)
			if(!candidate || !istype(candidate, /turf/simulated/floor) || is_blocked_turf(candidate))
				clear = FALSE
				break
		if(clear)
			base = T
			prey_turf = candidate
			break
	if(!base)
		return fail("no clear [corridor_length]-tile corridor on z1")

	var/mob/living/simple_animal/hostile/bear/B = new(base)
	var/mob/living/carbon/monkey/prey = new(prey_turf)
	var/datum/ai_controller/controller = new(B)
	var/datum/bt_node/ai_behavior/acquire_target/node = new
	node.target_source_type = /datum/target_source/enemies

	var/failure = null
	B.vision_range = short_sight
	node.perform(1, controller)
	if(controller.blackboard[BB_TARGET])
		failure = "a mob with vision_range [short_sight] acquired a target [corridor_length] tiles away"
	else if(node.get_search_range(B) != short_sight)
		failure = "the acquire leaf ignored the pawn's vision range"
	else
		B.vision_range = long_sight
		node.perform(1, controller)
		if(controller.blackboard[BB_TARGET] != prey)
			failure = "a mob with vision_range [long_sight] did not acquire a target [corridor_length] tiles away"

	qdel(node)
	qdel(controller)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// The hamster's treadmill is a tree branch: it is detected on the pawn's turf
/// and dropped once the wheel is gone.
/datum/unit_test/hamster_wheel_tree/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hamster/H = new(pair[1])
	if(!H.ai_controller)
		qdel(H)
		return fail("the hamster has no AI controller")
	var/obj/machinery/power/treadmill/T = new(pair[1])
	var/datum/bt_node/ai_behavior/hamster_wheel/node = new
	var/failure = null
	if(!node.setup(H.ai_controller))
		failure = "the treadmill was not detected on the hamster's turf"
	else if(H.my_wheel != T)
		failure = "the hamster did not remember its wheel"
	else
		qdel(T)
		if(node.setup(H.ai_controller))
			failure = "a deleted wheel still counts as the hamster's wheel"
	qdel(node)
	qdel(H)
	if(failure)
		fail(failure)

/// The heavy's shield is a tree leaf now: it must toggle at the health line.
/datum/unit_test/grey_heavy_shield_toggle/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/humanoid/grey/soldier/heavy/heavy = new(pair[1])
	var/datum/bt_node/ai_behavior/grey_heavy_shield/node = new
	var/failure = null
	if(!heavy.ai_controller)
		failure = "the heavy has no AI controller"
	else
		heavy.health = GREY_HEAVY_SHIELD_HEALTH - 10
		node.perform(1, heavy.ai_controller)
		if(!heavy.shield_up)
			failure = "the shield did not raise below the health line"
		else
			heavy.health = GREY_HEAVY_SHIELD_HEALTH + 10
			node.perform(1, heavy.ai_controller)
			if(heavy.shield_up)
				failure = "the shield did not lower above the health line"
	qdel(node)
	qdel(heavy)
	if(failure)
		fail(failure)

/// The wounded space trooper backs off and returns when healed.
/datum/unit_test/grey_space_ranged_stance/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/humanoid/grey/soldier/space/ranged/trooper = new(pair[1])
	var/datum/bt_node/ai_behavior/grey_space_ranged_stance/node = new
	var/failure = null
	if(!trooper.ai_controller)
		failure = "the trooper has no AI controller"
	else
		trooper.health = GREY_SPACE_RANGED_DEFENSIVE_HEALTH - 10
		node.perform(1, trooper.ai_controller)
		if(!trooper.defensive_stance || trooper.retreat_distance != GREY_SPACE_RANGED_DEFENSIVE_DISTANCE)
			failure = "the wounded trooper did not back off"
		else
			trooper.health = GREY_SPACE_RANGED_DEFENSIVE_HEALTH + 10
			node.perform(1, trooper.ai_controller)
			if(trooper.defensive_stance || trooper.retreat_distance != GREY_SPACE_RANGED_FIRE_DISTANCE)
				failure = "the healed trooper did not return to the firing line"
	qdel(node)
	qdel(trooper)
	if(failure)
		fail(failure)

/// The lich's soul support left Life() for a tree branch; it still heals skeletons.
/datum/unit_test/lich_soul_support/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/humanoid/skellington/lich/lich = new(pair[1])
	var/mob/living/simple_animal/hostile/humanoid/skellington/skeleton = new(pair[2])
	if(!lich.ai_controller)
		lich.use_hostile_tree()
	var/before = skeleton.health
	var/datum/bt_node/ai_behavior/lich_soul_support/node = new
	var/failure = null
	if(!lich.ai_controller)
		failure = "the lich has no AI controller"
	else
		node.perform(1, lich.ai_controller)
		if(skeleton.health <= before)
			failure = "the skeleton was not healed by soul support"
	qdel(node)
	qdel(skeleton)
	qdel(lich)
	if(failure)
		fail(failure)

/// Legacy adjustBruteLoss acquired a target synchronously; the tree must do the
/// same instead of waiting for the next plan tick.
/datum/unit_test/behavior_tree_damage_acquires_immediately/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/mob/living/carbon/monkey/prey = new(pair[2])
	var/datum/ai_controller/controller = B.ai_controller
	if(!controller)
		qdel(prey)
		qdel(B)
		return fail("the bear has no AI controller")

	var/failure = null
	B.adjustBruteLoss(5)
	if(controller.blackboard[BB_TARGET] != prey)
		failure = "damage did not acquire the nearby target immediately"
	else if(B.target != prey)
		failure = "damage acquisition did not mirror the legacy target var"
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// External MoveToTarget() callers must get a path queued now, not after the
/// next plan pass.
/datum/unit_test/behavior_tree_move_to_target_seeds_path/start()
	var/turf/base = null
	var/turf/prey_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || T.density)
			continue
		var/turf/candidate = T
		var/clear = TRUE
		for(var/i in 1 to 4)
			candidate = get_step(candidate, EAST)
			if(!candidate || !istype(candidate, /turf/simulated/floor) || is_blocked_turf(candidate))
				clear = FALSE
				break
		if(clear)
			base = T
			prey_turf = candidate
			break
	if(!base)
		return fail("no clear four-tile corridor on z1")

	var/mob/living/simple_animal/hostile/bear/B = new(base)
	var/mob/living/carbon/monkey/prey = new(prey_turf)
	var/datum/ai_controller/controller = B.ai_controller
	if(!controller || !controller.ai_movement)
		qdel(prey)
		qdel(B)
		return fail("the bear has no AI movement adapter")

	var/failure = null
	B.GiveTarget(prey)
	B.MoveToTarget()
	if(!controller.ai_movement.has_path(controller))
		failure = "MoveToTarget() did not seed a path immediately"
	controller.ai_movement.stop_moving_towards(controller)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/datum/unit_test/behavior_tree_move_step_advances/start()
	var/turf/from_turf = null
	var/turf/to_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/turf/E = get_step(T, EAST)
		if(E && istype(E, /turf/simulated/floor) && !is_blocked_turf(E))
			from_turf = T
			to_turf = E
			break
	if(!from_turf)
		return fail("no clear floor pair on z1")

	var/mob/living/simple_animal/hostile/bear/B = new(from_turf)
	B.move_to_delay = 2
	var/datum/ai_controller/controller = new(B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!istype(movement))
		qdel(controller)
		qdel(B)
		return fail("the controller has no basic movement adapter")

	if(!movement.start_moving_towards(controller, to_turf))
		qdel(controller)
		qdel(B)
		return fail("the adapter could not start moving")

	var/moved = movement.process(controller)
	var/at_target = get_turf(B) == to_turf
	movement.stop_moving_towards(controller)
	qdel(controller)
	qdel(B)
	if(!moved)
		fail("a successful step was reported as blocked (Move() null return)")
	else if(!at_target)
		fail("the step was reported as successful but the pawn did not reach the target turf")

/datum/unit_test/behavior_tree_direct_path/start()
	var/turf/base = null
	var/turf/prey_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || T.density)
			continue
		var/turf/candidate = T
		var/clear = TRUE
		for(var/i in 1 to 4)
			candidate = get_step(candidate, EAST)
			if(!candidate || !istype(candidate, /turf/simulated/floor) || is_blocked_turf(candidate))
				clear = FALSE
				break
		if(clear)
			base = T
			prey_turf = candidate
			break
	if(!base)
		return fail("no clear four-tile corridor on z1")

	var/mob/living/simple_animal/hostile/bear/B = new(base)
	var/mob/living/carbon/monkey/prey = new(prey_turf)
	var/datum/ai_controller/controller = new(B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!istype(movement))
		qdel(controller)
		qdel(prey)
		qdel(B)
		return fail("the controller has no basic movement adapter")

	var/failure = null
	var/list/path = movement.try_direct_path(controller, prey)
	if(!islist(path))
		failure = "the open corridor did not produce a direct path"
	else if(length(path) != 3)
		failure = "the direct path covered [length(path)] steps instead of 3"
	else
		var/turf/middle = get_step(base, EAST)
		var/obj/structure/table/blocker = new(middle)
		if(movement.try_direct_path(controller, prey))
			failure = "a blocked corridor still produced a direct path"
		qdel(blocker)

	qdel(controller)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/datum/unit_test/behavior_tree_path_reused_while_goal_unchanged/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/mob/living/carbon/monkey/prey = new(pair[2])
	var/datum/ai_controller/controller = new(B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!istype(movement))
		qdel(controller)
		qdel(prey)
		qdel(B)
		return fail("the controller has no basic movement adapter")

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
	qdel(controller)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/datum/unit_test/behavior_tree_ranged_chases_to_min_distance/start()
	var/turf/base = null
	var/turf/prey_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || T.density)
			continue
		var/turf/candidate = T
		var/clear = TRUE
		for(var/i in 1 to 4)
			candidate = get_step(candidate, EAST)
			if(!candidate || !istype(candidate, /turf/simulated/floor) || is_blocked_turf(candidate))
				clear = FALSE
				break
		if(clear)
			base = T
			prey_turf = candidate
			break
	if(!base)
		return fail("no clear four-tile corridor on z1")

	var/mob/living/simple_animal/hostile/asteroid/goliath/goliath = new(base)
	var/mob/living/carbon/monkey/prey = new(prey_turf)
	prey.maxHealth = 1000000
	prey.health = 1000000
	var/datum/ai_controller/controller = goliath.ai_controller
	// Lazy controller install happens on the first Life(); do it explicitly so a
	// missing tree fails here instead of being hidden by a null check.
	if(!controller)
		controller = goliath.use_hostile_tree()
	goliath.GiveTarget(prey)
	// The first tick may take the ranged attack branch; the second must chase.
	controller.SelectBehaviors(1)
	controller.SelectBehaviors(1)

	var/failure = null
	if(get_dist(goliath, prey) <= goliath.minimum_distance)
		failure = "the test setup put the prey inside minimum_distance"
	else if(!controller.ai_movement.has_path(controller) && !(controller in ai_movement_active))
		failure = "the ranged goliath held position instead of chasing"

	controller.ai_movement.stop_moving_towards(controller)
	qdel(controller)
	qdel(prey)
	qdel(goliath)
	if(failure)
		fail(failure)

/datum/unit_test/behavior_tree_pathfinder_budget/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/datum/ai_controller/controller = new(B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!SSpathfinder || !SSpathfinder.mobs || !istype(movement))
		qdel(controller)
		qdel(B)
		return fail("the pathfinder cache or movement adapter is missing")

	// Pretend every pathfinder slot is taken. get_path_to() would stoplag() until
	// one frees up; the adapter must take the single greedy step instead.
	var/old_run = SSpathfinder.mobs.run
	SSpathfinder.mobs.run = SSpathfinder.mobs.lcount
	var/started = movement.start_moving_towards(controller, pair[2])
	SSpathfinder.mobs.run = old_run
	if(!started)
		fail("the adapter did not start moving on a busy pathfinder")
	var/list/path = movement.paths[controller]
	if(!islist(path) || length(path) != 1)
		fail("the adapter did not fall back to a single greedy step on a busy pathfinder")
	qdel(controller)
	qdel(B)

/datum/unit_test/behavior_tree_async_path
	var/received = FALSE
	var/list/received_path = null

/datum/unit_test/behavior_tree_async_path/proc/on_path(list/path)
	received = TRUE
	received_path = path

/datum/unit_test/behavior_tree_async_path/start()
	// unit_test_bt_floor_pair() only checks turf density, and its first pair on
	// the default map ends on a grille with windows: no path exists there until
	// some smash test happens to break it, which made this test order-dependent.
	var/list/pair = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/turf/E = get_step(T, EAST)
		if(E && istype(E, /turf/simulated/floor) && !is_blocked_turf(E))
			pair = list(T, E)
			break
	if(!pair)
		return fail("no clear floor pair on z1")
	if(!SSpathfinder)
		return fail("the pathfinder subsystem is missing")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/datum/path_request/request = new
	request.caller = B
	request.target = pair[2]
	request.skip_first = FALSE
	request.on_finish = new /callback(src, nameof(src::on_path()))
	SSpathfinder.queue_path(request)
	if(!(request in SSpathfinder.requests))
		qdel(B)
		return fail("the async request was not queued")
	SSpathfinder.requests -= request
	SSpathfinder.process_request(request)
	if(!received)
		fail("the async path callback did not run")
	else if(!islist(received_path) || !length(received_path))
		fail("the async request returned no path")
	qdel(B)

/datum/unit_test/behavior_tree_food_target_reachability/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = new(pair[1])
	var/mob/living/simple_animal/mouse/holder = new(pair[2])
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/snack = new(holder)
	var/datum/target_source/food/source = new

	// A snack in a visible mob's hand is a valid food target...
	if(!source.is_reachable_target(null, Q, snack, 7))
		fail("a snack held by a visible mob was considered unreachable")
	// ...but once it is inside a container it is gone, like any other target.
	var/obj/effect/spider/cocoon/C = new(get_turf(holder))
	snack.forceMove(C)
	if(source.is_reachable_target(null, Q, snack, 7))
		fail("a contained snack stayed reachable")
	qdel(snack)
	qdel(C)
	qdel(holder)
	qdel(Q)

/// Destructive complex animals have to smash the barrier between them and the
/// prey. The hunt leaf passes the chase target to fuckshitup(); reading the
/// legacy `target` var instead made the smash a no-op because the tree only
/// sets it at eating range.
/datum/unit_test/behavior_tree_complex_destructive_smash/start()
	var/turf/base = null
	var/turf/blocked = null
	var/turf/prey_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || T.density)
			continue
		var/turf/second = get_step(T, EAST)
		var/turf/third = get_step(second, EAST)
		if(second && third && istype(second, /turf/simulated/floor) && istype(third, /turf/simulated/floor) && !is_blocked_turf(second) && !is_blocked_turf(third))
			base = T
			blocked = second
			prey_turf = third
			break
	if(!base)
		return fail("no clear three-tile corridor on z1")

	var/mob/living/simple_animal/complex/bear/B = new(base)
	var/mob/living/carbon/monkey/prey = new(prey_turf)
	var/obj/structure/table/barrier = new(blocked)
	var/datum/ai_controller/controller = B.ai_controller
	if(!controller)
		qdel(barrier)
		qdel(prey)
		qdel(B)
		return fail("the bear has no AI controller")

	B.nutrition = 0
	B.food_target = prey
	var/datum/bt_node/ai_behavior/complex_action/complex_hunt/node = new
	node.perform(1, controller)

	var/failure = null
	if(!QDELETED(barrier) && barrier.loc == blocked)
		failure = "a destructive complex animal did not smash the table blocking its prey"
	qdel(node)
	qdel(barrier)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// Legacy MoveToTarget() attacked an adjacent target and then backed off while it
/// was inside retreat_distance. Melee mobs such as hogs set that var at runtime.
/datum/unit_test/behavior_tree_melee_retreat/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/spacehog/hog = new(pair[1])
	var/mob/living/carbon/monkey/prey = new(pair[2])
	prey.maxHealth = 100000
	prey.health = 100000
	var/datum/ai_controller/controller = hog.ai_controller
	if(!controller)
		controller = hog.use_hostile_tree()
	hog.retreat_distance = 8
	controller.blackboard[BB_TARGET] = prey
	controller.SelectBehaviors(1)

	var/failure = null
	if(!controller.ai_movement.has_path(controller))
		failure = "a melee mob inside retreat_distance did not back off"
	else if(prey.health >= prey.maxHealth)
		failure = "the melee mob did not attack the adjacent target before retreating"

	controller.ai_movement.stop_moving_towards(controller)
	qdel(prey)
	qdel(hog)
	if(failure)
		fail(failure)

/// Spiderlings have no attack; the legacy behavior was to acquire a threat and
/// flee. The ported idle tree dropped that branch entirely.
/datum/unit_test/behavior_tree_spiderling_flees/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/giant_spider/spiderling/S = new(pair[1])
	var/mob/living/carbon/human/prey = new(pair[2])
	var/datum/ai_controller/controller = S.ai_controller
	if(!controller)
		controller = S.use_hostile_tree()
	S.GiveTarget(prey)
	controller.SelectBehaviors(1)

	var/failure = null
	if(S.retreat_distance != 10)
		failure = "the spiderling did not enter its flee stance"
	else if(!controller.ai_movement.has_path(controller))
		failure = "the spiderling did not move away from the threat"

	controller.ai_movement.stop_moving_towards(controller)
	qdel(prey)
	qdel(S)
	if(failure)
		fail(failure)

/// Any tree pawn stored in a lazarus capsule must stop planning, not just
/// hostiles: the movement ticker reads the pawn, not its AI status.
/datum/unit_test/behavior_tree_capsule_parks_any_tree_pawn/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/cat/C = new(pair[1])
	var/mob/living/carbon/human/user = new(pair[1])
	var/obj/item/device/mobcapsule/capsule = new(pair[2])
	var/datum/ai_controller/controller = C.ai_controller
	if(!controller)
		qdel(capsule)
		qdel(user)
		qdel(C)
		return fail("the cat has no AI controller")

	var/failure = null
	if(capsule.insert(C, user) != 1)
		failure = "the capsule refused the cat"
	else if(controller.ai_status != AI_STATUS_OFF)
		failure = "the captured cat kept its AI running"
	else
		capsule.dump_contents(user)
		if(controller.ai_status != AI_STATUS_ON)
			failure = "the released cat did not resume its AI"
	qdel(capsule)
	qdel(user)
	qdel(C)
	if(failure)
		fail(failure)

/// Pass lengths (seconds) the elapsed-time tests replay: tgstation's 0.25 s
/// controller pass, a 1 s pass and the old 2 s Life() tick must all give the
/// same result.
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
			return fail("a chance of 0 or less passed")
		if(!SPT_PROB_PER(100, 2, 0.25) || !SPT_PROB_PER(250, 2, 1))
			return fail("a chance of 100 or more failed")
	if(abs(SPT_PROB_RATE(0.3, 2 / 2) - 0.3) > 0.0001)
		return fail("a whole period does not keep the chance")
	if(abs((1 - (1 - SPT_PROB_RATE(0.3, 1 / 2)) ** 2) - 0.3) > 0.0001)
		return fail("two 1 s rolls of a 2 s chance do not add up to it")
	if(abs((1 - (1 - SPT_PROB_RATE(0.3, 0.25 / 2)) ** 8) - 0.3) > 0.0001)
		return fail("eight 0.25 s rolls of a 2 s chance do not add up to it")

/// An interval pays out once per interval of elapsed time whatever the pass
/// length, also when passes land a world tick early or late, never on two
/// passes in a row, and only once after a long gap.
/datum/unit_test/behavior_tree_ai_interval/start()
	for(var/pass_length in unit_test_bt_pass_lengths())
		var/datum/ai_interval/interval = new
		var/dues = 0
		for(var/i in 1 to round(20 / pass_length))
			unit_test_bt_next_pass(interval)
			if(interval.due(pass_length, 2 SECONDS))
				dues++
		if(dues != 10)
			return fail("[dues] payouts in 20 s of [pass_length] s passes, expected 10")

	// 0.25 s controller passes land 0.231 or 0.264 s apart at tick_lag 0.33.
	var/datum/ai_interval/jitter = new
	var/dues = 0
	var/last_due = -100
	for(var/i in 1 to 160)
		unit_test_bt_next_pass(jitter)
		if(jitter.due(pick(0.231, 0.264), 2 SECONDS))
			if(i - last_due < 2)
				return fail("the interval paid out on two passes in a row")
			last_due = i
			dues++
	if(dues < 19 || dues > 21)
		return fail("[dues] payouts in about 40 s of jittery 0.25 s passes")

	var/datum/ai_interval/gap = new
	unit_test_bt_next_pass(gap)
	if(!gap.due(60, 2 SECONDS))
		return fail("the interval did not pay out after a long gap")
	unit_test_bt_next_pass(gap)
	if(gap.due(0.25, 2 SECONDS))
		return fail("a long gap made the interval pay out twice in a row")
	// Leaves asking again in the same world tick share the first answer.
	var/answer = gap.due(1, 2 SECONDS)
	if(gap.due(1, 2 SECONDS) != answer || gap.due(1, 2 SECONDS) != answer)
		return fail("asking twice in one pass banked the time twice")

/// Returns a floor turf on z1 whose four cardinal neighbours are clear, or null.
/proc/unit_test_bt_clear_block()
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/clear = TRUE
		for(var/direction in cardinal)
			var/turf/neighbor = get_step(T, direction)
			if(!neighbor || !istype(neighbor, /turf/simulated/floor) || is_blocked_turf(neighbor))
				clear = FALSE
				break
		if(clear)
			return T
	return null

/// Every controller-driven simple animal wanders through its tree, at its
/// pre-port rate: one step every turns_per_move x 2 s, whatever the pass length.
/datum/unit_test/behavior_tree_wander_interval/start()
	var/turf/T = unit_test_bt_clear_block()
	if(!T)
		return fail("no clear floor block on z1")
	var/failure = null
	var/datum/bt_node/ai_behavior/wander/node = new
	for(var/mob_type in list(/mob/living/simple_animal/cow, /mob/living/simple_animal/chicken, /mob/living/simple_animal/corgi, /mob/living/simple_animal/hostile/carp, /mob/living/simple_animal/hostile/bear))
		for(var/pass_length in unit_test_bt_pass_lengths())
			var/mob/living/simple_animal/animal = new mob_type(T)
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
			qdel(animal)
			if(failure)
				break
		if(failure)
			break
	qdel(node)
	if(failure)
		fail(failure)

/// The wander leaf honours `wander`, `stop_automated_movement` and a target, as
/// the pre-port Life() wander did; Life() no longer moves a mob with a controller.
/datum/unit_test/behavior_tree_wander_respects_legacy_flags/start()
	var/turf/T = unit_test_bt_clear_block()
	if(!T)
		return fail("no clear floor block on z1")
	var/mob/living/simple_animal/cow/cow = new(T)
	var/datum/ai_controller/controller = cow.ai_controller
	var/datum/bt_node/ai_behavior/wander/node = new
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
	qdel(node)
	qdel(cow)
	if(failure)
		fail(failure)

/// The chick and the capybara run the idle tree and keep their pre-port
/// `wander`; the capybara's rest switches it off and getting up switches it on.
/datum/unit_test/behavior_tree_idle_walkers_ported/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/chick/C = new /mob/living/simple_animal/chick(pair[1])
	var/mob/living/simple_animal/capybara/K = new /mob/living/simple_animal/capybara(pair[2])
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
	qdel(K)
	qdel(C)
	if(failure)
		fail(failure)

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
	controller.next_pacified_check -= ds
	controller.validated_at -= ds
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
		var/datum/ai_controller/controller = new
		controller.behavior_nodes = list(trees[name])
		controller.initialize_behavior_tree()
		failure = unit_test_bt_check_finders(name, controller.behavior_nodes)
		if(!failure && !controller.default_acquire_node)
			failure = "[name] has no default acquire node for find_target_now()"
		qdel(controller)
		if(failure)
			return fail(failure)

	// Trees built inline in New(): check the installed controllers.
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	for(var/mob_type in list(/mob/living/simple_animal/hostile/giant_spider/nurse, /mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, /mob/living/simple_animal/hostile/deer))
		var/mob/living/simple_animal/M = new mob_type(pair[1])
		if(!M.ai_controller)
			failure = "[mob_type] has no AI controller"
		else
			failure = unit_test_bt_check_finders("[mob_type]", M.ai_controller.behavior_nodes)
		qdel(M)
		if(failure)
			return fail(failure)

/// An idle hostile mob runs at most one target search per second over many
/// 0.25 s passes: its one finder runs on the side once a second.
/datum/unit_test/behavior_tree_target_scan_paced/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	B.wander = 0
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/bt_node/ai_behavior/acquire_target/node = controller?.default_acquire_node
	if(!node)
		qdel(B)
		return fail("the bear has no target finder")
	node.target_source_type = /datum/target_source/enemies/unit_test_counter
	var/datum/target_source/enemies/unit_test_counter/source = node.get_target_source()
	// 10 s of 0.25 s passes.
	for(var/i in 1 to 40)
		unit_test_bt_pass(controller)
	var/list/passes = source.scan_passes.Copy()
	qdel(B)
	if(length(passes) != 10)
		return fail("[length(passes)] target searches in 10 s of 0.25 s passes, expected 10")
	for(var/i in 2 to length(passes))
		if(passes[i] - passes[i - 1] != 4)
			return fail("two searches were [passes[i] - passes[i - 1]] passes apart, expected 4 (1 s)")

/// Legacy retaliate ListTargets(): an unprovoked retaliator does not scan at all;
/// the `hostile` switch (malfunctioning combat drone) makes it scan and attack
/// anyone, and a non-enemy target is dropped once the switch is off again.
/datum/unit_test/behavior_tree_retaliate_scan_gate/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/retaliate/clown/C = new(pair[1])
	var/mob/living/carbon/monkey/M = new(pair[2])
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
		for(var/i in 1 to 12)
			unit_test_bt_pass(controller)
		if(source.scans)
			failure = "an unprovoked retaliator ran [source.scans] scans in 3 s"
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
	qdel(M)
	qdel(C)
	if(failure)
		fail(failure)

/// A hostile mob notices a target that appears within 1 s and then attacks it.
/datum/unit_test/behavior_tree_target_acquired_within_second/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	B.wander = 0
	var/datum/ai_controller/controller = B.ai_controller
	var/failure = null
	if(!controller)
		qdel(B)
		return fail("the bear has no AI controller")
	// Settle into the finder's rhythm with nobody around.
	for(var/i in 1 to 6)
		unit_test_bt_pass(controller)
	var/mob/living/carbon/monkey/M = new(pair[2])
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
	qdel(M)
	qdel(B)
	if(failure)
		fail(failure)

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

/// A target that dies or is deleted is dropped within the old 2 s, with the
/// legacy LostTarget() side effects, and the loss hook fires once.
/datum/unit_test/behavior_tree_dead_target_dropped_once/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/unit_test_hooks/B = new(pair[1])
	B.wander = 0
	var/datum/ai_controller/controller = B.ai_controller
	if(!controller)
		qdel(B)
		return fail("the bear has no AI controller")
	var/failure = null
	for(var/stage in list("dies", "is deleted"))
		var/mob/living/carbon/monkey/M = new(pair[2])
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
			// 2 s of passes: the old game dropped it on its next Life().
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
		if(!QDELETED(M))
			qdel(M)
		if(failure)
			break
	qdel(B)
	if(failure)
		fail(failure)

/// Mobs woken together do not search on the same pass: each finder starts at
/// its own phase inside the second, and keeps one search per second.
/datum/unit_test/behavior_tree_finder_stagger/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/list/bears = list()
	var/list/sources = list()
	for(var/i in 1 to 2)
		var/mob/living/simple_animal/hostile/bear/B = new(pair[i])
		B.wander = 0
		bears += B
		var/datum/bt_node/ai_behavior/acquire_target/node = B.ai_controller?.default_acquire_node
		if(!node)
			QDEL_LIST(bears)
			return fail("a bear has no target finder")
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
	QDEL_LIST(bears)
	if(length(first_passes) != 3 || length(second_passes) != 3)
		return fail("[length(first_passes)] and [length(second_passes)] searches in 3 s, expected 3 each")
	for(var/pass in first_passes)
		if(pass in second_passes)
			return fail("two mobs woken together searched on the same pass ([pass])")

/// One melee attack per 2 s at 0.25 s passes, shared by every attack leaf of
/// the tree (a branch switch cannot attack inside the cooldown).
/datum/unit_test/behavior_tree_attack_cadence/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/Q = new(pair[1])
	var/mob/living/simple_animal/mouse/target = new(pair[2])
	// Keep the victim alive: a dead target makes the nurse cocoon it (5 s do_after)
	// and turns the cadence check into a slow test.
	target.maxHealth = 100000
	target.health = 100000
	var/datum/ai_controller/controller = new(Q)
	var/datum/bt_node/ai_behavior/attack_target/first = new
	var/datum/bt_node/ai_behavior/attack_target/second = new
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
	qdel(first)
	qdel(second)
	qdel(controller)
	qdel(target)
	qdel(Q)
	if(attacks != 10)
		fail("[attacks] attacks in 20 s of 0.25 s passes, expected 10")

/// Builds a one-bee swarm on `T` with the given intent for the bee tests.
/proc/unit_test_bt_swarm(turf/T, intent)
	var/mob/living/simple_animal/bee/swarm = new(T)
	var/datum/bee/B = new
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
	if(!pair)
		return fail("no open floor pair on z1")
	var/failure = null
	var/datum/bt_node/ai_behavior/bee_action/bee_upkeep/upkeep = new
	var/datum/bt_node/ai_behavior/bee_action/bee_pollinate/pollinate = new
	var/datum/bt_node/ai_behavior/bee_action/bee_combat/combat = new
	var/obj/machinery/apiary/hive = new(pair[1])
	var/mob/living/carbon/monkey/victim = new(pair[2])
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
			qdel(swarm)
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
		qdel(swarm)

	qdel(upkeep)
	qdel(pollinate)
	qdel(combat)
	qdel(victim)
	qdel(hive)
	if(failure)
		fail(failure)

/// Complex animals run their leaves on every pass. Schnapps forgives after 10 s
/// of fighting not counting the first pass, and a fight lands one attack per
/// 2 s, whatever the pass length.
/datum/unit_test/behavior_tree_complex_timers_elapsed_time/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/failure = null
	var/mob/living/carbon/monkey/victim = new(pair[2])
	victim.maxHealth = 100000
	victim.health = 100000
	var/datum/bt_node/ai_behavior/complex_action/complex_revenge/revenge = new

	for(var/pass_length in unit_test_bt_pass_lengths())
		var/mob/living/simple_animal/complex/crocodile/schnapps/croc = new(pair[1])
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
		qdel(croc)
		if(elapsed != 10)
			failure = "Schnapps forgave after [elapsed] s of [pass_length] s passes, expected 10"
			break

		var/mob/living/simple_animal/complex/bear/bear = new(pair[1])
		bear.wander = FALSE
		var/hits = 0
		for(var/i in 1 to round(20 / pass_length))
			unit_test_bt_next_pass(bear.ai_action_interval)
			var/health_before = victim.health
			bear.paced_attack(victim, pass_length)
			if(victim.health < health_before)
				hits++
		qdel(bear)
		if(hits != 10)
			failure = "a complex animal hit [hits] times in 20 s of [pass_length] s passes, expected 10"
			break

	qdel(revenge)
	qdel(victim)
	if(failure)
		fail(failure)

/// Records the order of the complex animal's wander step and attack.
/mob/living/simple_animal/complex/bear/unit_test_order
	var/list/events = list()

/mob/living/simple_animal/complex/bear/unit_test_order/take_wander_step()
	events += "step"

/mob/living/simple_animal/complex/bear/unit_test_order/attack(var/victim)
	events += "attack"
	return TRUE

/// The old complex animal Life() took its random wander step, then acted, in
/// every state. On the pass its 2 s interval comes due, the tree does the same:
/// the step first, then the attack, and nothing on the other passes.
/datum/unit_test/behavior_tree_complex_step_then_attack/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/carbon/monkey/victim = new(pair[2])
	victim.maxHealth = 100000
	victim.health = 100000
	var/mob/living/simple_animal/complex/bear/unit_test_order/bear = new(pair[1])
	bear.turns_per_move = 1
	bear.revenge_target = victim
	var/datum/bt_node/ai_behavior/complex_action/complex_revenge/revenge = new
	var/list/order = list()
	for(var/i in 1 to 8)
		unit_test_bt_next_pass(bear.ai_action_interval)
		bear.events.Cut()
		revenge.tick(bear.ai_controller, 0.25)
		order += "[jointext(bear.events, "+")]"
	qdel(revenge)
	qdel(bear)
	qdel(victim)
	// Eight 0.25 s passes: the interval comes due on the last one only.
	var/expected = list("", "", "", "", "", "", "", "step+attack")
	if(jointext(order, ",") != jointext(expected, ","))
		fail("passes did [jointext(order, ",")], expected [jointext(expected, ",")]")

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
	if(!pair)
		return fail("no open floor pair on z1")
	var/failure = null
	for(var/pass_length in list(0.25, 0.5, 1))
		var/mob/living/simple_animal/rampagingspacehog/unit_test_step_counter/hog = new(pair[1])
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
		qdel(hog)
		if(failure)
			break
	if(failure)
		fail(failure)

/// A cornered space hog panics by 2 once per 2 s of retreating, as the legacy
/// once-per-Life() MoveToTarget() did, not on every retreat pass.
/datum/unit_test/behavior_tree_hog_panic_bank/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/turf/behind = get_step(pair[1], WEST)
	if(!behind)
		return fail("the test floor has no turf west of it")
	var/obj/structure/grille/blocker = null
	if(!behind.density)
		blocker = new(behind)
	var/mob/living/carbon/monkey/threat = new(pair[2])
	var/failure = null
	for(var/pass_length in unit_test_bt_pass_lengths())
		var/mob/living/simple_animal/hostile/spacehog/piglet/hog = new(pair[1])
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
		qdel(hog)
		if(panic != 10)
			failure = "a cornered hog gained [panic] panic in 10 s of [pass_length] s passes, expected 10"
			break
	qdel(threat)
	if(blocker)
		qdel(blocker)
	if(failure)
		fail(failure)

/// The hog's curiosity roll is "odds percent per 2 s", rolled for the time
/// since the last search: none when no time passed, always at odds of 100 or more.
/datum/unit_test/behavior_tree_hog_curiosity_roll_scaled/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/spacehog/adult/hog = new(pair[1])
	var/datum/ai_controller/controller = hog.ai_controller
	if(!controller)
		controller = hog.use_hostile_tree()
	var/datum/target_source/hog_food/source = new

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
	qdel(source)
	qdel(hog)
	if(failure)
		fail(failure)

/// Legacy AttackTarget() gated melee on `target.Adjacent(src)`, not on
/// Chebyshev distance: a closed border windoor blocks the bite at distance 1.
/// The port used get_dist() <= 1 and bit through the glass.
/datum/unit_test/behavior_tree_melee_requires_adjacency/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/mob/living/carbon/monkey/prey = new(pair[2])
	prey.maxHealth = 100000
	prey.health = 100000
	var/datum/ai_controller/controller = new(B)
	var/datum/bt_node/ai_behavior/attack_target/node = new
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
		// Same turf distance, but a closed windoor owns the boundary: the legacy
		// Adjacent() gate refused this bite.
		var/obj/machinery/door/window/border = new(pair[1])
		border.dir = EAST
		border.density = 1
		controller.blackboard[BB_NEXT_ATTACK_TIME] = 0
		if(prey.Adjacent(B))
			failure = "a closed border windoor did not remove adjacency"
		else if(node.perform(1, controller) != AI_BEHAVIOR_FAILED)
			failure = "an unadjacent target was attacked through a closed windoor"
		else if(prey.health != health_after_bite)
			failure = "the bite landed through a closed windoor"
		qdel(border)

	qdel(node)
	qdel(controller)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// Legacy ListTargets() added occupied mechs even while !search_objects; the
/// port's object branch only ran for object searchers. An empty mech is still
/// not a target (CanAttack keeps the occupant gate).
/datum/unit_test/behavior_tree_occupied_mech_targeted/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/carp/C = new(pair[1])
	var/obj/mecha/working/ripley/R = new(pair[2])
	var/mob/living/carbon/human/pilot = new(pair[2])
	var/datum/target_source/enemies/source = new
	// Legacy vision_range is 12; keep the scan short so no map mob interferes.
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

	qdel(source)
	// Clearing the occupant first keeps Exited() from running the open-topped
	// visholder cleanup, which a bare spawn has no visholder for.
	R.occupant = null
	pilot.forceMove(get_turf(R))
	qdel(pilot)
	qdel(R)
	qdel(C)
	if(failure)
		fail(failure)

/// A corpse must stay on the blackboard for a mob whose stat_attack accepts it.
/// The port's acquire leaf rejected every dead target, then re-picked it on the
/// next pass, which churned LoseAggro()/Aggro() once per controller tick.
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
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/wolf/unit_test_aggro_counter/W = new(pair[1])
	var/mob/living/carbon/human/corpse = new(pair[2])
	corpse.maxHealth = 1000
	corpse.health = 0
	corpse.stat = DEAD
	W.nutrition = 250 // The wolf has to be hungry to eat a corpse.
	var/datum/ai_controller/controller = W.ai_controller
	if(!controller)
		controller = W.use_hostile_tree()

	var/failure = null
	if(!W.CanAttack(corpse))
		failure = "the wolf cannot attack a corpse at all"
	else
		W.GiveTarget(corpse)
		var/aggro_before = W.aggro_calls
		var/lose_aggro_before = W.lose_aggro_calls
		var/datum/bt_node/ai_behavior/acquire_target/node = controller.default_acquire_node
		if(!node)
			failure = "the wolf tree has no acquire node"
		else
			var/target_plan_ticks = 5
			for(var/i in 1 to target_plan_ticks)
				node.perform(1, controller)
				if(controller.blackboard[BB_TARGET] != corpse)
					failure = "the corpse target was dropped on plan tick [i]"
					break
			if(!failure && W.aggro_calls != aggro_before)
				failure = "re-picking the same corpse called Aggro() ([W.aggro_calls - aggro_before] times)"
			if(!failure && W.lose_aggro_calls != lose_aggro_before)
				failure = "keeping the same corpse called LoseAggro() ([W.lose_aggro_calls - lose_aggro_before] times)"

	qdel(corpse)
	qdel(W)
	if(failure)
		fail(failure)

/// A mouse locked in a critter cage sits on the cage's turf, so the old
/// isturf(loc) check still offered it to the cat. The legacy cat could not kill
/// caged mice and never hunted them.
/datum/unit_test/behavior_tree_caged_prey_ignored/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/cat/C = new(pair[1])
	var/mob/living/simple_animal/mouse/M = new(pair[2])
	var/obj/item/critter_cage/cage = new(pair[2])
	var/datum/target_source/prey/source = new
	source.prey_type = /mob/living/simple_animal/mouse

	var/failure = null
	if(!cage.lock_atom(M, cage.lock_type))
		failure = "the cage refused the mouse"
	else if(!isturf(M.loc))
		failure = "the caged mouse is not on a turf; the test does not exercise the cage rule"
	else if(M in source.find_targets(null, C, BT_DEFAULT_SEARCH_RANGE))
		failure = "a caged mouse was still offered as prey"
	else
		cage.unlock_atom(M)
		if(!(M in source.find_targets(null, C, BT_DEFAULT_SEARCH_RANGE)))
			failure = "an uncaged mouse was not offered as prey"

	qdel(source)
	qdel(cage)
	qdel(M)
	qdel(C)
	if(failure)
		fail(failure)

/// A mob inside a container reports z = 0 because its loc is the container.
/// The AI z gate has to read the containing turf, or every client that enters a
/// locker/mech/sleeper freezes the AI on their real z level.
/datum/unit_test/behavior_tree_container_z_level/start()
	var/turf/T = locate(80, 80, 1)
	if(!T)
		return fail("the test map has no turf at 80,80")
	var/obj/structure/closet/locker = new /obj/structure/closet(T)
	var/mob/living/carbon/human/H = new(T)
	var/turf/floor_z = get_turf(H)
	H.forceMove(locker)

	var/failure = null
	if(H.z != 0)
		failure = "the contained mob did not report z = 0; the test does not exercise the container case"
	else if(!SSai_controllers)
		failure = "the ai_controllers subsystem is missing"
	else if(SSai_controllers.get_mob_z_level(H) != floor_z.z)
		failure = "a contained mob reported z [SSai_controllers.get_mob_z_level(H)] instead of [floor_z.z]"
	else if(SSai_controllers.get_mob_z_level(H) == 0)
		failure = "a contained mob reported z 0"

	qdel(H)
	qdel(locker)
	if(failure)
		fail(failure)

/// BYOND Move() accepts any turf, so a cached path step that is no longer
/// adjacent would teleport the pawn. The movement ticker has to drop the stale
/// route instead of calling Move() blindly.
/datum/unit_test/behavior_tree_stale_path_step_rejected/start()
	var/turf/from_turf = null
	var/turf/to_turf = null
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/turf/E = get_step(T, EAST)
		if(E && istype(E, /turf/simulated/floor) && !is_blocked_turf(E))
			from_turf = T
			to_turf = E
			break
	if(!from_turf)
		return fail("no clear floor pair on z1")
	var/turf/far_turf = locate(min(world.maxx, from_turf.x + 3), from_turf.y, from_turf.z)
	if(!far_turf || get_dist(from_turf, far_turf) <= 1)
		return fail("no distant turf to build a stale step from")

	var/mob/living/simple_animal/hostile/bear/B = new(from_turf)
	var/datum/ai_controller/controller = new(B)
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!istype(movement))
		qdel(controller)
		qdel(B)
		return fail("the controller has no basic movement adapter")

	// A path step left over from before the pawn was displaced: still a valid
	// turf, but three tiles away.
	movement.paths[controller] = list(far_turf)
	movement.path_targets[controller] = to_turf
	movement.next_step_time[controller] = 0
	var/moved = movement.process(controller)
	var/failure = null
	if(moved)
		failure = "a non-adjacent cached step was reported as a move"
	else if(get_turf(B) != from_turf)
		failure = "a non-adjacent cached step teleported the pawn"
	else if(movement.has_path(controller))
		failure = "the stale path was not dropped"

	movement.stop_moving_towards(controller)
	qdel(controller)
	qdel(B)
	if(failure)
		fail(failure)

// ---------------------------------------------------------------------------
// Review round 2: chase revalidation, lazy bridge install, controller teardown,
// parallel bookkeeping, parked pawns and stale target state.
// ---------------------------------------------------------------------------

/// Tiles in the corridor the chase tests walk along (start tile excluded).
#define BT_TEST_CORRIDOR_STEPS 6
/// How far the prey starts from the chaser in the chase tests.
#define BT_TEST_CHASE_START_DISTANCE 3
/// A path budget smaller than the distance to the far goal.
#define BT_TEST_SHORT_PATH_BUDGET 3
/// How far past the direct-route range the far goal sits.
#define BT_TEST_BEYOND_DIRECT_RANGE 8
/// Delay of the parallel secondary repeat in the bookkeeping test.
#define BT_TEST_REPEAT_DELAY (5 SECONDS)

/// Returns a west-to-east list of BT_TEST_CORRIDOR_STEPS + 1 clear floor turfs on
/// z1, or null when the map has no such corridor.
/proc/unit_test_bt_corridor()
	for(var/turf/T in block(locate(1, 1, 1), locate(world.maxx, world.maxy, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/list/line = list(T)
		var/turf/candidate = T
		for(var/i in 1 to BT_TEST_CORRIDOR_STEPS)
			candidate = get_step(candidate, EAST)
			if(!candidate || !istype(candidate, /turf/simulated/floor) || is_blocked_turf(candidate))
				line = null
				break
			line += candidate
		if(line)
			return line
	return null

/// Returns the first move_to_target leaf of the controller's resolved tree.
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

/// Base MoveToTarget() ran `!CanAttack(target)` -> LoseTarget() on every tick
/// (before-clean hostile.dm:271-273). A blocking chase must drop a target that
/// died on the way instead of walking to the corpse.
/datum/unit_test/behavior_tree_chase_drops_dead_target/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(line[1])
	var/mob/living/carbon/monkey/prey = new(line[1 + BT_TEST_CHASE_START_DISTANCE])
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
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// Base MoveToTarget() fell through to LostTarget() when the target left
/// ListTargets() and was beyond vision_range (hostile.dm:292, 308-320).
/datum/unit_test/behavior_tree_chase_drops_out_of_vision_target/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(line[1])
	var/mob/living/carbon/monkey/prey = new(line[1 + BT_TEST_CHASE_START_DISTANCE])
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
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// The one legacy exception: a target hiding in a closet within range is still
/// chased (FindHidden(), hostile.dm:308-315).
/datum/unit_test/behavior_tree_chase_keeps_hidden_target/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(line[1])
	var/obj/structure/closet/locker = new(line[1 + BT_TEST_CHASE_START_DISTANCE])
	var/mob/living/carbon/monkey/prey = new(line[1 + BT_TEST_CHASE_START_DISTANCE])
	prey.forceMove(locker)
	var/datum/ai_controller/controller = B.ai_controller

	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else if(isturf(prey.loc))
		failure = "the prey is not inside the closet; the test does not exercise the hidden case"
	else
		B.GiveTarget(prey)
		for(var/i in 1 to 2)
			controller.SelectBehaviors(1)
		if(controller.blackboard[BB_TARGET] != prey)
			failure = "a target hiding in a closet within range was dropped"
		else if(!controller.ai_movement.has_path(controller))
			failure = "the chase did not walk towards the closet"
	qdel(prey)
	qdel(locker)
	qdel(B)
	if(failure)
		fail(failure)

/// The greedy fallback (no route found) used to ignore max_distance and walk
/// towards any living target forever.
/datum/unit_test/behavior_tree_greedy_fallback_respects_max_distance/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/turf/start_turf = line[1]
	var/mob/living/simple_animal/hostile/bear/B = new(start_turf)
	var/far_x = start_turf.x + AI_DIRECT_PATH_RANGE + BT_TEST_BEYOND_DIRECT_RANGE
	if(far_x > world.maxx)
		far_x = start_turf.x - AI_DIRECT_PATH_RANGE - BT_TEST_BEYOND_DIRECT_RANGE
	var/turf/far_turf = locate(far_x, start_turf.y, start_turf.z)
	var/mob/living/carbon/monkey/prey = far_turf ? new(far_turf) : null
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/ai_movement/basic/movement = controller ? controller.ai_movement : null

	var/failure = null
	if(!prey || !movement)
		failure = "no far goal or movement adapter for the test"
	else if(get_dist(B, prey) <= AI_DIRECT_PATH_RANGE)
		failure = "the far goal is inside the direct route range"
	else if(movement.start_moving_towards(controller, prey, BT_TEST_SHORT_PATH_BUDGET))
		failure = "the greedy fallback started a chase towards a target beyond max_distance"
	else if(movement.has_path(controller))
		failure = "a failed start left a path behind"
	if(movement)
		movement.stop_moving_towards(controller)
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// The movement ticker re-issues greedy steps by itself; it must stop when the
/// controller is OFF or the target stopped being a valid one.
/datum/unit_test/behavior_tree_greedy_refill_stops_when_invalid/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(line[1])
	var/mob/living/carbon/monkey/prey = new(line[length(line)])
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
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// Spawners (cult backup) call FindTarget()/GiveTarget()/MoveToTarget() right
/// after `new`, before Life() has installed the lazy controller.
/datum/unit_test/behavior_tree_bridge_installs_controller/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/hostile/creature/cult/C = new(line[1])
	var/mob/living/carbon/monkey/prey = new(line[1 + BT_TEST_CHASE_START_DISTANCE])

	var/failure = null
	if(C.ai_controller)
		failure = "the creature already has a controller; the test no longer covers the lazy install"
	else
		var/new_target = C.FindTarget()
		C.GiveTarget(new_target)
		C.MoveToTarget()
		var/datum/ai_controller/controller = C.ai_controller
		if(!controller)
			failure = "the bridge calls did not install a controller"
		else if(new_target != prey || controller.blackboard[BB_TARGET] != prey)
			failure = "FindTarget()/GiveTarget() did not leave the prey on the blackboard"
		else if(!controller.ai_movement.has_path(controller))
			failure = "MoveToTarget() did not start a chase before the first Life() tick"
	qdel(prey)
	qdel(C)
	if(failure)
		fail(failure)

/// Replacing a controller must drop the old one from the pawn's event lists.
/datum/unit_test/behavior_tree_replaced_controller_unregisters_events/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/datum/ai_controller/old_controller = B.ai_controller

	var/failure = null
	if(!old_controller)
		failure = "the bear has no AI controller"
	else
		var/datum/ai_controller/new_controller = new(B)
		for(var/event_type in B.registered_events)
			var/list/handlers = B.registered_events[event_type]
			for(var/key in handlers)
				var/list/handler = handlers[key]
				if(handler[1] == old_controller)
					failure = "the pawn still lists the replaced controller for [event_type]"
		if(!failure && B.ai_controller != new_controller)
			failure = "the new controller was not attached"
	qdel(B)
	if(failure)
		fail(failure)

/// secondary_ready_at was a bare list() indexed by child number: out of bounds.
/datum/unit_test/behavior_tree_parallel_repeat_secondary_delay/start()
	var/datum/ai_controller/controller = new
	var/datum/bt_node/composite/parallel/node = new
	node.repeat_secondary = TRUE
	node.repeat_secondary_delay = BT_TEST_REPEAT_DELAY
	var/datum/bt_node/ai_behavior/test/succeed/first = new
	var/datum/bt_node/ai_behavior/test/succeed/second = new
	var/datum/bt_node/ai_behavior/test/succeed/third = new
	node.children = list(first, second, third)
	node.finalize_node(controller, list())

	node.tick(controller, 1)
	node.tick(controller, 1)
	var/failure = null
	if(second.perform_calls != 1 || third.perform_calls != 1)
		failure = "the delayed secondaries ran [second.perform_calls]/[third.perform_calls] times; expected 1 each"
	else if(first.perform_calls != 2)
		failure = "the primary child did not tick every pass"
	qdel(node)
	qdel(controller)
	if(failure)
		fail(failure)

/// A capsule parks its pawn (AI OFF); a logout event must not undo that.
/datum/unit_test/behavior_tree_logout_keeps_capsuled_pawn_off/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/mob/living/carbon/human/user = new(pair[1])
	var/obj/item/device/mobcapsule/capsule = new(pair[2])
	var/datum/ai_controller/controller = B.ai_controller

	var/failure = null
	if(!controller)
		failure = "the bear has no AI controller"
	else if(capsule.insert(B, user) != 1)
		failure = "the capsule refused the bear"
	else
		controller.on_pawn_logout(B)
		if(controller.ai_status != AI_STATUS_OFF)
			failure = "a logout event re-enabled the AI of a pawn parked in a capsule"
		else
			capsule.dump_contents(user)
			if(controller.ai_status != AI_STATUS_ON)
				failure = "the released bear did not resume its AI"
	qdel(capsule)
	qdel(user)
	qdel(B)
	if(failure)
		fail(failure)

/// A snail in its shell is parked by its own Life(); a logout must not wake it.
/datum/unit_test/behavior_tree_logout_keeps_shelled_snail_off/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/snail/S = new(pair[1])
	var/datum/ai_controller/controller = S.ai_controller

	var/failure = null
	if(!controller)
		failure = "the snail has no AI controller"
	else
		S.recoil()
		if(controller.ai_status != AI_STATUS_OFF)
			failure = "the recoiling snail kept its AI on; the test setup is wrong"
		else
			controller.on_pawn_logout(S)
			if(controller.ai_status != AI_STATUS_OFF)
				failure = "a logout event woke a snail that is hiding in its shell"
	qdel(S)
	if(failure)
		fail(failure)

/// An OFF controller must not hold on to a target: the blackboard entry and the
/// chase leaf's own target go, the legacy `target` var stays (base kept it on
/// death), and re-enabling the controller acquires normally again.
/datum/unit_test/behavior_tree_off_clears_target_state/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(line[1])
	var/mob/living/carbon/monkey/prey = new(line[1 + BT_TEST_CHASE_START_DISTANCE])
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/bt_node/ai_behavior/move_to_target/chase = controller ? unit_test_bt_find_chase_node(controller) : null

	var/failure = null
	if(!controller || !chase)
		failure = "the bear has no controller or chase leaf"
	else
		B.GiveTarget(prey)
		controller.SelectBehaviors(1)
		if(chase.chase_target != prey)
			failure = "the chase leaf did not start on the prey; the test setup is wrong"
		else
			controller.on_pawn_death(B)
			if(controller.blackboard[BB_TARGET])
				failure = "an OFF controller kept its blackboard target"
			else if(chase.chase_target)
				failure = "an OFF controller kept its chase target"
			else if(B.target != prey)
				failure = "death cleared the legacy target var; the base kept it"
			else
				controller.set_ai_status(AI_STATUS_ON)
				controller.SelectBehaviors(1)
				if(controller.blackboard[BB_TARGET] != prey)
					failure = "the re-enabled controller did not acquire the prey again"
	qdel(prey)
	qdel(B)
	if(failure)
		fail(failure)

/// Runs the ranged-fire scene: a strong hivebot with its target kept 4-5 tiles
/// ahead and moved once a second, 26 s of 0.25 s passes, the legacy Life()
/// ranged cooldown counted down every 2 s. With `force_blocks` one blocked step
/// is reported to the chase 2.5 s in: a blocking chase reached through that
/// failure used to hold the stance for the rest of the chase, and the mob never
/// fired again. Returns the shot count, or a failure text.
/proc/unit_test_bt_ranged_chase_shots(force_blocks)
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return "no clear corridor on z1"
	var/mob/living/simple_animal/hostile/hivebot/strong/H = new(line[1])
	H.wander = 0
	var/mob/living/carbon/monkey/M = new(line[5])
	M.maxHealth = 100000
	M.health = 100000
	var/datum/ai_controller/controller = H.ai_controller
	if(!controller)
		qdel(M)
		qdel(H)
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
			qdel(M)
			qdel(H)
			return "the hivebot lost its target on pass [i]"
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
			return fail(result)
		if(result < 4 || result > 5)
			return fail("[result] shots in 26 s while chasing[force_blocks ? " with blocked steps" : ""], expected 4 or 5 (one per cooldown)")

/// Returns the hog's finder for `source_type`.
/proc/unit_test_bt_finder_for(datum/ai_controller/controller, source_type)
	for(var/datum/bt_node/ai_behavior/acquire_target/finder in unit_test_bt_finders(controller.behavior_nodes))
		if(finder.target_source_type == source_type)
			return finder
	return null

/// Old hog: FindTarget() ran every Life() tick while it foraged and damage looked
/// for a target at once. An enemy that appears replaces the food target within
/// 1 s, and damage while foraging takes the attacker at once.
/datum/unit_test/behavior_tree_hog_enemy_preempts_food/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/hostile/spacehog/H = new(line[1])
	H.wander = 0
	// Hogs get their controller lazily, on the first Life() tick.
	var/datum/ai_controller/controller = H.ensure_ai_controller()
	var/datum/bt_node/ai_behavior/acquire_target/food_finder = controller ? unit_test_bt_finder_for(controller, /datum/target_source/hog_food) : null
	if(!food_finder)
		qdel(H)
		return fail("the hog has no food finder")
	var/obj/item/weapon/reagent_containers/food/snacks/cracker/food = new(line[5])
	var/failure = null
	for(var/stage in list("appears", "attacks"))
		controller.blackboard[BB_TARGET] = food
		controller.target_acquirer = food_finder
		unit_test_bt_pass(controller)
		if(controller.blackboard[BB_TARGET] != food)
			failure = "the hog dropped its food target with nobody around ([stage])"
			break
		var/mob/living/carbon/monkey/M = new(line[2])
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
	qdel(food)
	qdel(H)
	if(failure)
		fail(failure)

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

/// A mob with move_to_delay N takes one step per N deciseconds while chasing and
/// while retreating, as the old Goto()/walk_away() loops did (they slept N
/// deciseconds between steps; N is not a count of world ticks). The walker is
/// driven on a simulated clock, one process() per world tick.
/datum/unit_test/behavior_tree_step_rate/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/delay = 3
	var/max_ticks = Ceiling(delay * 6 / world.tick_lag)
	var/failure = null
	// Chase.
	var/mob/living/simple_animal/hostile/bear/B = new(line[1])
	B.wander = 0
	B.move_to_delay = delay
	var/mob/living/carbon/monkey/M = new(line[length(line)])
	M.anchored = TRUE
	var/datum/ai_controller/controller = B.ai_controller || B.ensure_ai_controller()
	controller.set_ai_status(AI_STATUS_OFF)
	if(!controller.ai_movement.start_moving_towards(controller, M))
		failure = "the chase did not start"
	else
		failure = unit_test_bt_check_step_ticks(unit_test_bt_simulate_steps(controller, max_ticks), delay, "chase")
	controller.ai_movement.stop_moving_towards(controller)
	qdel(M)
	qdel(B)
	if(failure)
		return fail(failure)
	// Retreat: the keep-distance leaf seeds the path, the walker walks it.
	B = new(line[2])
	B.wander = 0
	B.move_to_delay = delay
	M = new(line[1])
	M.anchored = TRUE
	controller = B.ai_controller || B.ensure_ai_controller()
	controller.set_ai_status(AI_STATUS_OFF)
	controller.blackboard[BB_TARGET] = M
	var/datum/bt_node/ai_behavior/flee_target/retreat/leaf = new
	leaf.flee_distance = length(line) - 1
	leaf.owning_controller = controller
	if(!(leaf.perform(0.25, controller) & AI_BEHAVIOR_SUCCEEDED))
		failure = "the retreat did not start"
	else
		failure = unit_test_bt_check_step_ticks(unit_test_bt_simulate_steps(controller, max_ticks), delay, "retreat")
	controller.ai_movement.stop_moving_towards(controller)
	qdel(leaf)
	qdel(M)
	qdel(B)
	if(failure)
		fail(failure)

/// A melee chase whose step is blocked by another mob next to the target slides
/// to a free side of the target instead of dropping its route (the old chase's
/// step_to()/diagonal bursts got every carp of a crowd next to its victim).
/datum/unit_test/behavior_tree_crowd_step/start()
	// A 5x3 clear block: target in the middle of the east part.
	var/turf/center = null
	for(var/turf/T in block(locate(4, 4, 1), locate(world.maxx - 4, world.maxy - 4, 1)))
		if(!istype(T, /turf/simulated/floor))
			continue
		var/clear = TRUE
		for(var/turf/N in block(locate(T.x - 2, T.y - 1, 1), locate(T.x + 1, T.y + 1, 1)))
			if(!istype(N, /turf/simulated/floor) || is_blocked_turf(N))
				clear = FALSE
				break
		if(clear)
			center = T
			break
	if(!center)
		return fail("no clear 4x3 floor block on z1")
	var/mob/living/carbon/monkey/target = new(center)
	target.anchored = TRUE
	var/mob/living/carbon/monkey/blocker = new(locate(center.x - 1, center.y, 1))
	blocker.anchored = TRUE
	var/mob/living/simple_animal/hostile/carp/C = new(locate(center.x - 2, center.y, 1))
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
	qdel(C)
	qdel(blocker)
	qdel(target)
	if(failure)
		fail(failure)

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

/// Returns two east-west adjacent open floors with a thin window on the west
/// tile facing east between them, or null. The caller deletes the window.
/proc/unit_test_bt_window_pair()
	for(var/turf/T in block(locate(2, 2, 1), locate(world.maxx - 2, world.maxy - 2, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/turf/E = get_step(T, EAST)
		if(!E || !istype(E, /turf/simulated/floor) || is_blocked_turf(E))
			continue
		// Room to walk round the window.
		var/turf/N = get_step(T, NORTH)
		var/turf/NE = get_step(E, NORTH)
		if(!N || !NE || !istype(N, /turf/simulated/floor) || !istype(NE, /turf/simulated/floor) || is_blocked_turf(N) || is_blocked_turf(NE))
			continue
		var/obj/structure/window/W = new(T)
		W.change_dir(EAST)
		return list(T, E, W)
	return null

/// Old cat: a mouse is splatted only when Adjacent() (cat.dm:91-92), never
/// through a thin window; on open floor it is killed.
/datum/unit_test/behavior_tree_cat_kill_needs_adjacency/start()
	var/list/spot = unit_test_bt_window_pair()
	if(!spot)
		return fail("no floor pair for a window on z1")
	var/obj/structure/window/W = spot[3]
	var/mob/living/simple_animal/cat/C = new(spot[1])
	C.wander = 0
	var/mob/living/simple_animal/mouse/M = new(spot[2])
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
	if(W)
		qdel(W)
	qdel(M)
	qdel(C)
	if(failure)
		fail(failure)

/// Old parrot: attack and steal only when Adjacent() (parrot.dm:535, 565), never
/// across a thin window.
/datum/unit_test/behavior_tree_parrot_needs_adjacency/start()
	var/list/spot = unit_test_bt_window_pair()
	if(!spot)
		return fail("no floor pair for a window on z1")
	var/obj/structure/window/W = spot[3]
	var/mob/living/simple_animal/parrot/P = new(spot[1])
	P.wander = 0
	var/mob/living/carbon/monkey/M = new(spot[2])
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
			var/obj/item/weapon/coin/iron/coin = new(spot[2])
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
			qdel(coin)
	if(W)
		qdel(W)
	qdel(M)
	qdel(P)
	if(failure)
		fail(failure)

/// TRUE when teleport_near() would find somewhere to land in view of `T`: it needs a
/// non-dense turf without a door or window inside view(T, 4).
/proc/unit_test_bt_teleport_landing(turf/T)
	for(var/turf/L in view(T, 4))
		if(L.density || (locate(/obj/machinery/door) in L.contents) || (locate(/obj/structure/window) in L.contents))
			continue
		return TRUE
	return FALSE

/// Returns an open floor at least `min_dist` tiles from `from` on z1, with somewhere
/// for teleport_near() to land, or null.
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

/// Old roboduck: MoveToTarget() teleported next to a target at or beyond
/// vision_range on every Life() tick, not only once.
/datum/unit_test/behavior_tree_roboduck_teleports_again/start()
	var/turf/first = unit_test_bt_far_floor(null, 0)
	var/turf/second = unit_test_bt_far_floor(first, 35)
	if(!first || !second)
		return fail("no two floors 35 tiles apart on z1")
	var/mob/living/simple_animal/hostile/roboduck/D = new(first)
	D.wander = 0
	var/mob/living/carbon/monkey/M = new(get_step(first, EAST))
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
	qdel(M)
	qdel(D)
	if(failure)
		fail(failure)

/// Bear whose special state never ends on its own, for the fear interrupt.
/mob/living/simple_animal/complex/bear/unit_test_special

/mob/living/simple_animal/complex/bear/unit_test_special/complex_special_action(seconds_per_tick)
	return FALSE

/// Spawns a complex bear for the interrupt tests and lets its tree settle.
/proc/unit_test_bt_complex_bear(turf/T, bear_type = /mob/living/simple_animal/complex/bear)
	var/mob/living/simple_animal/complex/bear/B = new bear_type(T)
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

/// Old complex Life(): aggro_drawn() switched to ATTACKING in any state. A
/// hunting animal that is attacked is on its attacker within 1 s.
/datum/unit_test/behavior_tree_complex_revenge_interrupts_hunt/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1])
	var/mob/living/carbon/monkey/food = new(line[length(line)])
	food.anchored = TRUE
	var/mob/living/carbon/monkey/attacker = new(line[2])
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
	qdel(attacker)
	qdel(food)
	qdel(B)
	if(failure)
		fail(failure)

/// Old interrupt_hunger(): a fleeing animal that gets hungry goes hunting.
/datum/unit_test/behavior_tree_complex_hunger_interrupts_flee/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1])
	var/mob/living/carbon/monkey/threat = new(line[3])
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
	qdel(threat)
	qdel(B)
	if(failure)
		fail(failure)

/// Old interrupt_territory(): a fleeing territorial animal turns on a trespasser.
/datum/unit_test/behavior_tree_complex_territory_interrupts_flee/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1])
	B.behavior_flags |= ANIMAL_BEHAVIOR_TERRITORIAL
	B.territory = line[1]
	var/mob/living/carbon/monkey/threat = new(line[4])
	threat.anchored = TRUE
	var/mob/living/carbon/monkey/trespasser = new(line[3])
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
	qdel(trespasser)
	qdel(threat)
	qdel(B)
	if(failure)
		fail(failure)

/// Old interrupt_fear(): an animal busy with its special flavour flees a threat.
/datum/unit_test/behavior_tree_complex_fear_interrupts_special/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(line[1], /mob/living/simple_animal/complex/bear/unit_test_special)
	var/mob/living/carbon/monkey/threat = new(line[3])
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
	qdel(threat)
	qdel(B)
	if(failure)
		fail(failure)


/// Simulated clock for unit_test_bt_ss_pass(), in deciseconds.
var/unit_test_bt_sim_now = 0
/// controller -> unit_test_bt_sim_now of its last pass.
var/list/unit_test_bt_sim_last = list()

/// One simulated SSai_controllers pass for `controller`, through the
/// subsystem's own loop (tick_ai_controllers(): the idle schedule's skip and the
/// real elapsed time since the controller's last pass). Returns TRUE when the
/// controller was passed.
/proc/unit_test_bt_ss_pass(datum/ai_controller/controller)
	unit_test_bt_pass_index++
	unit_test_bt_sim_now += SS_WAIT_AI_CONTROLLERS
	var/last = unit_test_bt_sim_last[controller]
	if(isnull(last))
		last = unit_test_bt_sim_now - SS_WAIT_AI_CONTROLLERS
	controller.last_bt_tick = world.time - (unit_test_bt_sim_now - last)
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
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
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
			var/mob/living/carbon/monkey/M = new(pair[2])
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
			qdel(M)
	qdel(B)
	if(failure)
		fail(failure)

/// A retaliator that is hit (Retaliate()) is woken, and so are the allies it
/// hands its enemies to.
/datum/unit_test/behavior_tree_idle_schedule_retaliate/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/retaliate/clown/C = new(pair[1])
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
	qdel(C)
	if(failure)
		fail(failure)

/// Counts wander steps instead of taking them.
/mob/living/simple_animal/cow/unit_test_wander
	var/steps = 0

/mob/living/simple_animal/cow/unit_test_wander/take_wander_step()
	steps++

/// On the idle schedule the wander leaf keeps its rate: one step per
/// turns_per_move x 2 s, banked over the real time between passes.
/datum/unit_test/behavior_tree_idle_schedule_wander/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	for(var/turns in list(5, 1))
		var/mob/living/simple_animal/cow/unit_test_wander/W = new(pair[1])
		W.turns_per_move = turns
		W.stop_automated_movement = FALSE
		W.wander = TRUE
		var/datum/ai_controller/controller = W.ai_controller
		if(!controller || !controller.idle_schedule)
			qdel(W)
			return fail("the cow has no controller on the idle schedule")
		var/passes = 0
		// 120 s.
		for(var/i in 1 to 480)
			if(unit_test_bt_ss_pass(controller))
				passes++
		var/expected = 120 / (turns * 2)
		var/steps = W.steps
		qdel(W)
		if(steps < expected - 1 || steps > expected)
			return fail("turns_per_move [turns]: [steps] wander steps in 120 s on the idle schedule, expected [expected - 1]-[expected]")
		if(passes > 130)
			return fail("turns_per_move [turns]: an idle wanderer was passed [passes] times in 120 s, expected about 120")

/// A stored target that stops being valid is dropped within 1 s, and the attack
/// that falls due in that second does not land on it.
/datum/unit_test/behavior_tree_invalid_target_never_attacked/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	B.wander = 0
	B.stat_attack = 0
	var/mob/living/carbon/monkey/M = new(pair[2])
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
			// Just before the next attack falls due: well inside the gate's
			// one-second validation window.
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
	qdel(M)
	qdel(B)
	if(failure)
		fail(failure)

/// The faction skip in scan_candidates() returns exactly the candidates of the
/// unskipped scan.
/datum/unit_test/behavior_tree_faction_skip_equivalent/start()
	var/turf/center = null
	for(var/turf/T in block(locate(4, 4, 1), locate(world.maxx - 4, world.maxy - 4, 1)))
		if(!istype(T, /turf/simulated/floor) || is_blocked_turf(T))
			continue
		var/clear = TRUE
		for(var/turf/N in block(locate(T.x - 2, T.y - 1, 1), locate(T.x + 2, T.y + 1, 1)))
			if(!istype(N, /turf/simulated/floor) || is_blocked_turf(N))
				clear = FALSE
				break
		if(clear)
			center = T
			break
	if(!center)
		return fail("no clear 5x3 floor block on z1")
	var/list/crowd = list()
	var/list/crowd_types = list(/mob/living/simple_animal/hostile/carp, /mob/living/simple_animal/hostile/carp, /mob/living/simple_animal/hostile/bear, /mob/living/carbon/monkey, /mob/living/carbon/human, /mob/living/simple_animal/hostile/hivebot, /mob/living/simple_animal/hostile/giant_spider, /mob/living/simple_animal/corgi)
	var/i = 0
	for(var/crowd_type in crowd_types)
		i++
		var/mob/living/L = new crowd_type(locate(center.x - 2 + (i % 5), center.y - 1 + round(i / 5), 1))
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
	var/datum/target_source/enemies/source = new
	for(var/pawn_type in pawn_types)
		var/mob/living/simple_animal/hostile/H = new pawn_type(center)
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
		qdel(H)
		if(failure)
			break
	qdel(source)
	for(var/atom/A in crowd)
		qdel(A)
	if(failure)
		fail(failure)

/// Pets look for food, prey and points at their old Life() rate (2 s); hostile
/// enemy finders stay at 1 s.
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
		var/datum/ai_controller/controller = new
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
		qdel(controller)
		if(failure)
			return fail(failure)
	// The cat's real tree.
	var/list/pair = unit_test_bt_floor_pair()
	if(pair)
		var/mob/living/simple_animal/cat/C = new(pair[1])
		var/datum/bt_node/composite/parallel/P = C.ai_controller?.behavior_nodes[1]
		var/delay = istype(P) ? P.repeat_secondary_delay : null
		qdel(C)
		if(delay != AI_ACTION_INTERVAL)
			return fail("the cat's prey finder runs every [delay] ds, expected [AI_ACTION_INTERVAL]")


/// allow_msg() walks the clients instead of building range(src,16): for every
/// placement a client's mob can have, "on a turf, same z, within 16 tiles" is
/// exactly "in range(src,16)".
/datum/unit_test/behavior_tree_complex_allow_msg_range/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/turf/start = line[1]
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(start)
	var/list/placements = list()
	for(var/offset in list(16, 17))
		var/turf/T = locate(start.x + offset, start.y, start.z)
		if(T)
			placements["ghost at [offset] tiles"] = new /mob/dead/observer(T)
	placements["living mob on a turf"] = new /mob/living/carbon/monkey(line[3])
	var/obj/structure/closet/locker = new(line[4])
	var/mob/living/carbon/monkey/hidden = new(locker)
	placements["mob inside a locker"] = hidden
	if(world.maxz >= 2)
		var/turf/far = locate(start.x, start.y, 2)
		if(far)
			placements["mob on another z level"] = new /mob/living/carbon/monkey(far)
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
	for(var/what in placements)
		qdel(placements[what])
	qdel(locker)
	qdel(B)
	if(failure)
		fail(failure)

/// The surroundings list is built on demand: Life() builds none, a reader gets
/// the same list for 2 s and a fresh one after.
/datum/unit_test/behavior_tree_complex_view_on_demand/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/complex/bear/B = new(pair[1])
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
	qdel(B)
	if(failure)
		fail(failure)

/// Finds a floor turf with a clear 7x7 block around it (for the roam tests).
/proc/unit_test_bt_open_block(radius = 3)
	for(var/turf/T in block(locate(radius + 2, radius + 2, 1), locate(world.maxx - radius - 2, world.maxy - radius - 2, 1)))
		if(!istype(T, /turf/simulated/floor))
			continue
		var/clear = TRUE
		for(var/turf/N in block(locate(T.x - radius, T.y - radius, 1), locate(T.x + radius, T.y + radius, 1)))
			if(!istype(N, /turf/simulated/floor) || is_blocked_turf(N))
				clear = FALSE
				break
		if(clear)
			return T
	return null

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

/// Roam goals walk like the old walk_to(src, goal, 0): next to a tile nothing
/// can stand on, as close as possible to an enclosed one (at a bounded cost),
/// and onto a reachable one within the roam range by the same path the plain
/// search finds.
/datum/unit_test/behavior_tree_complex_roam_search/start()
	var/turf/center = unit_test_bt_open_block(3)
	if(!center)
		return fail("no clear 7x7 floor block on z1")
	var/failure = null
	var/list/spawned = list()
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(locate(center.x - 3, center.y, 1))
	var/datum/ai_controller/controller = B.ai_controller
	var/datum/ai_movement/basic/movement = controller.ai_movement
	// 1. A goal tile with a grille on it, and a grille in the straight line so
	// the cheap route fails: the walk ends next to the goal.
	var/turf/goal = locate(center.x + 1, center.y + 1, 1)
	spawned += new /obj/structure/grille(goal)
	spawned += new /obj/structure/grille(locate(center.x - 2, center.y, 1))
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
		B.forceMove(locate(center.x - 1, center.y, 1))
		goal = locate(center.x + 2, center.y, 1)
		for(var/direction in cardinal)
			spawned += new /obj/structure/grille(get_step(goal, direction))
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
		B.forceMove(locate(center.x - 2, center.y, 1))
		goal = locate(center.x, center.y, 1)
		spawned += new /obj/structure/grille(locate(center.x - 1, center.y, 1))
		// The plain search without get_path_to(): that one can sleep (waiting
		// for a pathfinder slot, CHECK_TICK), and the test must stay in one tick.
		var/list/old_path = unit_test_bt_plain_path(B, goal)
		var/turf/bear_turf = get_turf(B)
		B.ai_roam_to(goal)
		unit_test_bt_finish_roam(controller)
		var/list/new_path = movement.paths[controller]
		if(!length(old_path))
			failure = "the reachable roam goal has no path; the test setup is wrong"
		else if(bear_turf != locate(center.x - 2, center.y, 1) || get_turf(B) != bear_turf)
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
		for(var/atom/A in spawned)
			qdel(A)
	qdel(B)
	if(failure)
		fail(failure)

/// A pocket of grilles around `center` (inside a clear radius 4 block), open to
/// the west: a pawn in its back column (x = center.x) needs 12 steps to get east
/// of it. Returns the grilles.
/proc/unit_test_bt_roam_pocket(turf/center)
	var/list/grilles = list()
	for(var/dy in -3 to 3)
		grilles += new /obj/structure/grille(locate(center.x + 1, center.y + dy, 1))
	for(var/dx in -2 to 0)
		grilles += new /obj/structure/grille(locate(center.x + dx, center.y + 3, 1))
		grilles += new /obj/structure/grille(locate(center.x + dx, center.y - 3, 1))
	return grilles

/// A bear for the detour tests: slow enough that its roam range is
/// AI_ROAM_RANGE_MIN, far less than the 12 steps out of the pocket.
/proc/unit_test_bt_straggler(turf/T)
	var/mob/living/simple_animal/complex/bear/B = unit_test_bt_complex_bear(T)
	B.movespeed = AI_ACTION_INTERVAL / AI_ROAM_RANGE_MIN
	return B

/// A roam goal east of the pocket and beyond `pawn`'s roam range, so the roam
/// plan makes no progress and a detour search starts.
/proc/unit_test_bt_detour_goal(mob/living/pawn)
	var/datum/ai_movement/basic/movement = pawn.ai_controller.ai_movement
	var/range = movement.roam_range(pawn)
	return locate(min(world.maxx, pawn.x + range + 2), pawn.y, 1)

/// A straggler's detour search runs on the movement ticker while the animal
/// takes its wander steps. A later roam goal a few tiles away keeps the search,
/// and the finished path is joined from where the animal stands.
/datum/unit_test/behavior_tree_complex_roam_detour_wander/start()
	var/turf/center = unit_test_bt_open_block(4)
	if(!center)
		return fail("no clear 9x9 floor block on z1")
	var/list/spawned = unit_test_bt_roam_pocket(center)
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
		B.ai_roam_to(locate(goal.x, goal.y + 3, 1))
		if(get_turf(B) != locate(center.x - 1, center.y + 1, 1))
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
	qdel(B)
	for(var/atom/A in spawned)
		qdel(A)
	if(failure)
		fail(failure)

/// Five stragglers start detour searches together: on the movement ticker's
/// per-tick node floor alone (the time budget aside) every one gets its path
/// within 5 * AI_ROAM_DETOUR_NODES / AI_ROAM_SEARCH_TICK_NODES world ticks.
/datum/unit_test/behavior_tree_complex_roam_detour_queue/start()
	var/turf/center = unit_test_bt_open_block(4)
	if(!center)
		return fail("no clear 9x9 floor block on z1")
	var/list/spawned = unit_test_bt_roam_pocket(center)
	var/list/bears = list()
	var/failure = null
	// Only these searches on the ticker: the world's own would share the budget.
	var/list/world_searches = ai_roam_searching
	ai_roam_searching = list()
	for(var/dy in -2 to 2)
		var/mob/living/simple_animal/complex/bear/B = unit_test_bt_straggler(locate(center.x, center.y + dy, 1))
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
		qdel(B)
	for(var/atom/A in spawned)
		qdel(A)
	if(failure)
		fail(failure)

/// Counts what the idle complex animal does.
/mob/living/simple_animal/complex/bear/unit_test_idle
	var/wander_steps = 0
	var/roam_goals = 0

/mob/living/simple_animal/complex/bear/unit_test_idle/take_wander_step()
	wander_steps++

/mob/living/simple_animal/complex/bear/unit_test_idle/ai_roam_to(turf/destination)
	roam_goals++

/// Runs a simulated minute for an idle complex bear and returns its counts.
/proc/unit_test_bt_idle_complex_minute(turf/T, schedule)
	var/mob/living/simple_animal/complex/bear/unit_test_idle/B = unit_test_bt_complex_bear(T, /mob/living/simple_animal/complex/bear/unit_test_idle)
	B.wander = TRUE
	B.turns_per_move = 2
	var/datum/ai_controller/controller = B.ai_controller
	controller.idle_schedule = schedule
	var/list/polls = list()
	for(var/datum/bt_node/decorator/complex_interrupt/watch in controller.polling_observers)
		if(watch.polling_rate)
			polls[watch.interrupt] = 0
	var/list/last_polls = list()
	var/start_passes = controller.passes_run
	for(var/i in 1 to 240)
		for(var/datum/bt_node/decorator/complex_interrupt/watch in controller.polling_observers)
			if(watch.polling_rate)
				last_polls[watch.interrupt] = watch.last_poll_time
		unit_test_bt_ss_pass(controller)
		for(var/datum/bt_node/decorator/complex_interrupt/watch in controller.polling_observers)
			// unit_test_bt_ss_pass() shifted it back one pass: a poll stamped it now.
			if(watch.polling_rate && watch.last_poll_time > last_polls[watch.interrupt] - SS_WAIT_AI_CONTROLLERS / 2)
				polls[watch.interrupt]++
	var/list/result = list("passes" = controller.passes_run - start_passes, "wander" = B.wander_steps, "roam" = B.roam_goals)
	for(var/key in polls)
		result["poll [key]"] = polls[key]
	qdel(B)
	return result

/// An idle complex animal is passed about once per 2 s, with the same wander
/// steps, roam goals and interrupt polls as when it is passed every 0.25 s.
/datum/unit_test/behavior_tree_complex_idle_schedule/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/list/every_pass = unit_test_bt_idle_complex_minute(pair[1], FALSE)
	var/list/scheduled = unit_test_bt_idle_complex_minute(pair[1], TRUE)
	if(scheduled["passes"] < 28 || scheduled["passes"] > 34)
		return fail("an idle complex animal was passed [scheduled["passes"]] times in a minute, expected about 30 (every pass: [every_pass["passes"]])")
	for(var/key in every_pass)
		if(key == "passes")
			continue
		if(abs(every_pass[key] - scheduled[key]) > 1)
			return fail("[key]: [scheduled[key]] in a minute on the idle schedule, [every_pass[key]] when passed every 0.25 s")
	if(every_pass["roam"] < 25)
		return fail("only [every_pass["roam"]] roam goals in a minute; the test setup is wrong")

/// aggro_drawn(), an attack that sends a non-retaliating animal fleeing and a
/// pack member's rally_hunt() each bring the next pass at once.
/datum/unit_test/behavior_tree_complex_idle_wakes/start()
	var/list/line = unit_test_bt_corridor()
	if(!line)
		return fail("no clear corridor on z1")
	var/mob/living/carbon/monkey/M = new(line[length(line)])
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
		if(ally)
			qdel(ally)
		qdel(B)
		if(failure)
			break
	qdel(M)
	if(failure)
		fail(failure)

/// A hostile mob searching for objects runs its finder every 2 s (its old Life()
/// rate), and every second once it stops searching for objects.
/datum/unit_test/behavior_tree_object_searcher_rate/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/giant_spider/S = new(pair[1])
	S.wander = 0
	S.search_objects = 1
	var/datum/ai_controller/controller = S.ensure_ai_controller()
	var/datum/bt_node/ai_behavior/acquire_target/node = controller?.default_acquire_node
	if(!node)
		qdel(S)
		return fail("the spider has no target finder")
	node.target_source_type = /datum/target_source/enemies/unit_test_counter
	var/datum/target_source/enemies/unit_test_counter/source = node.get_target_source()
	for(var/i in 1 to 80)
		unit_test_bt_pass(controller)
	var/with_objects = source.scans
	S.search_objects = 0
	for(var/i in 1 to 80)
		unit_test_bt_pass(controller)
	var/without_objects = source.scans - with_objects
	qdel(S)
	if(with_objects < 9 || with_objects > 11)
		return fail("[with_objects] searches in 20 s while searching for objects, expected 10")
	if(without_objects < 19 || without_objects > 21)
		return fail("[without_objects] searches in 20 s after object search stopped, expected 20")

#undef BT_TEST_CORRIDOR_STEPS
#undef BT_TEST_CHASE_START_DISTANCE
#undef BT_TEST_SHORT_PATH_BUDGET
#undef BT_TEST_BEYOND_DIRECT_RANGE
#undef BT_TEST_REPEAT_DELAY
