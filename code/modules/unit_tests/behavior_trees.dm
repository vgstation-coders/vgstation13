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
	var/datum/bt_node/ai_behavior/attack_target/node = new
	controller.blackboard[BB_TARGET] = target

	// Legacy hostile Life() attacked once per 2 s tick; the first attack lands and
	// starts the cooldown, the next tick must not attack again.
	node.do_attack(controller, target)
	if(node.next_attack_time <= world.time)
		fail("the first attack did not start the cooldown")
	var/health_after_first = target.health
	node.do_attack(controller, target)
	if(target.health != health_after_first)
		fail("the leaf attacked twice inside the legacy 2 s cadence")
	if(node.next_attack_time <= world.time)
		fail("the attack cooldown was not refreshed")
	qdel(node)
	qdel(controller)
	qdel(target)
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

	// move_to_delay is in world ticks, exactly like walk_to()/Goto() before the
	// port, so the adapter interval is move_to_delay * world.tick_lag.
	var/expected = 2 * world.tick_lag
	var/actual = movement.get_step_interval(controller)
	if(abs(actual - expected) > 0.001)
		fail("step interval [actual] does not match the legacy [expected] for move_to_delay 2")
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
/// Idle-only mobs are behavior too: the chick and the capybara now run an idle
/// tree, and their flavor timers (growth, rest) must not re-enable the legacy
/// wander alongside it.
/datum/unit_test/behavior_tree_idle_walkers_ported/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/chick/C = new /mob/living/simple_animal/chick(pair[1])
	var/mob/living/simple_animal/capybara/K = new /mob/living/simple_animal/capybara(pair[2])
	var/failure = null
	if(!C.ai_controller || !islist(C.ai_controller.behavior_nodes) || !length(C.ai_controller.behavior_nodes))
		failure = "the chick has no idle behavior tree"
	else if(C.wander)
		failure = "the chick kept legacy wandering enabled"
	else if(!K.ai_controller || !islist(K.ai_controller.behavior_nodes) || !length(K.ai_controller.behavior_nodes))
		failure = "the capybara has no idle behavior tree"
	else if(K.wander)
		failure = "the capybara kept legacy wandering enabled"
	else
		// Waking up from a rest must not switch the legacy wander back on.
		K.lying = TRUE
		K.update_icons()
		K.Move(get_step(K, EAST))
		if(K.wander)
			failure = "the capybara re-enabled legacy wandering when it woke up"
		C.Life()
		if(C.amount_grown <= 0)
			failure = "the chick stopped growing after the tree install"
	qdel(K)
	qdel(C)
	if(failure)
		fail(failure)

/// The pacify-aura gate must still pacify a mob next to an aura mob, but must not
/// scan view() when no aura mob exists at all (the registry makes that case free).
/// It uses its own isolated floor so a qdel-pending aura mob from another test
/// cannot pacify the subject before the assertion.
/datum/unit_test/behavior_tree_pacify_aura_gate/start()
	var/turf/from_turf = locate(60, 60, 1)
	var/turf/to_turf = locate(61, 60, 1)
	if(!from_turf || !to_turf)
		return fail("the test map has no turfs at 60,60")
	if(!istype(from_turf, /turf/simulated/floor))
		new /turf/simulated/floor/plating(from_turf)
	if(!istype(to_turf, /turf/simulated/floor))
		new /turf/simulated/floor/plating(to_turf)
	var/mob/living/simple_animal/hostile/bear/B = new(from_turf)
	var/mob/living/simple_animal/capybara/K = null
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
			K.set_pacify_aura(FALSE)
			if(K in pacify_aura_mobs)
				failure = "clearing the aura left the mob in the registry"
			else if(B.is_pacified())
				failure = "the mob stayed pacified after the aura was cleared"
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

/// The tree wander must not fight the legacy Life() wander or a mob that paused
/// its automated movement (feeding, cocooning).
/datum/unit_test/behavior_tree_wander_respects_legacy_flags/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/hostile/bear/B = new(pair[1])
	var/datum/ai_controller/controller = new(B)
	var/datum/bt_node/ai_behavior/wander/node = new
	node.move_chance = 100
	node.cooldown = 0

	var/failure = null
	B.wander = TRUE
	if(node.perform(1, controller) != AI_BEHAVIOR_FAILED)
		failure = "a hostile with legacy wander enabled still wandered from the tree"
	else
		B.wander = FALSE
		if(node.perform(1, controller) == AI_BEHAVIOR_FAILED)
			failure = "a hostile without legacy wander could not wander from the tree"

	// The permanent stop flag (set by tree mobs to switch legacy wander off)
	// must not freeze the tree once `wander` is already 0.
	var/mob/living/simple_animal/cow/paused = null
	var/datum/ai_controller/paused_controller = null
	if(!failure)
		paused = new(pair[2])
		paused_controller = new(paused)
		paused.wander = TRUE
		paused.stop_automated_movement = TRUE
		if(node.perform(1, paused_controller) != AI_BEHAVIOR_FAILED)
			failure = "a frozen animal still wandered from the tree"
		else
			paused.wander = FALSE
			if(node.perform(1, paused_controller) == AI_BEHAVIOR_FAILED)
				failure = "the permanent stop flag froze a tree-driven animal"

	if(paused_controller)
		qdel(paused_controller)
	if(paused)
		qdel(paused)
	qdel(node)
	qdel(controller)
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
/// next 1 s plan tick.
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
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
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

/// Mobs ported from the 2 s Life() pipeline must plan at that cadence; the
/// controller tick alone runs at 1 s and would double their timers.
/datum/unit_test/behavior_tree_life_tick_plan_interval/start()
	var/list/pair = unit_test_bt_floor_pair()
	if(!pair)
		return fail("no open floor pair on z1")
	var/mob/living/simple_animal/complex/bear/B = new(pair[1])
	var/mob/living/simple_animal/bee/bee = new(pair[2])
	var/mob/living/simple_animal/hostile/spacehog/hog = new(pair[2])
	var/datum/ai_controller/hog_controller = hog.ai_controller
	if(!hog_controller)
		hog_controller = hog.use_hostile_tree()

	var/failure = null
	if(!B.ai_controller || B.ai_controller.plan_interval != 2 SECONDS)
		failure = "the complex animal did not keep the 2 s planning cadence"
	else if(!bee.ai_controller || bee.ai_controller.plan_interval != 2 SECONDS)
		failure = "the bee swarm did not keep the 2 s planning cadence"
	else if(!hog_controller || hog_controller.plan_interval != 2 SECONDS)
		failure = "the space hog did not keep the 2 s planning cadence"

	qdel(hog)
	qdel(bee)
	qdel(B)
	if(failure)
		fail(failure)
