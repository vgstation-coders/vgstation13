// Ported from the intent of tgstation's basic mob target sources.
// Without tgstation's signals to announce changes, the finder asks the source
// for candidates each time it searches.

/datum/target_source
	/// world.time of the last poll_elapsed() call.
	var/last_poll_time = 0
	/// Longest elapsed time poll_elapsed() reports: the finder's interval.
	var/poll_cap = AI_SCAN_INTERVAL

/// Seconds since the previous call, for chances that a source rolls while it
/// searches. The tree's finder searches once per BT_FIND_TARGET_RATE and only
/// while it has no target, so a poll stands for at most one search interval.
/datum/target_source/proc/poll_elapsed()
	. = last_poll_time ? min(world.time - last_poll_time, poll_cap) : poll_cap
	last_poll_time = world.time
	. /= 10

/datum/target_source/proc/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	return list()

/// Defaults to the closest candidate.
/datum/target_source/proc/pick_target(datum/ai_controller/controller, mob/living/pawn, list/candidates)
	var/atom/best = null
	var/best_distance = INFINITY
	for(var/atom/candidate in candidates)
		var/distance = get_dist(pawn, candidate)
		if(distance < best_distance)
			best_distance = distance
			best = candidate
	return best

/datum/target_source/proc/configure(list/config)
	for(var/key in config)
		vars[key] = config[key]

/// Sources that follow held items can provide their own reach checks.
/datum/target_source/proc/is_reachable_target(datum/ai_controller/controller, mob/living/pawn, atom/existing, search_range)
	if(!existing || !pawn || QDELETED(existing) || QDELETED(pawn))
		return FALSE
	if(!isturf(existing.loc))
		var/mob/living/simple_animal/hostile/hostile_pawn = istype(pawn, /mob/living/simple_animal/hostile) ? pawn : null
		if(!hostile_pawn)
			return FALSE
		var/atom/container = hostile_pawn.ai_chase_anchor(existing)
		if(!container || container == existing)
			return FALSE
		return container.z == pawn.z && get_dist(pawn, container) <= search_range
	return existing.z == pawn.z && get_dist(pawn, existing) <= search_range

/datum/target_source/proc/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	return TRUE

/datum/target_source/enemies
	/// Apply the base faction rule before isValidTarget()/CanAttack() in
	/// scan_candidates(). Off only to compare in the unit tests.
	var/faction_skip = TRUE

/// Hostile types whose CanAttack()/isValidTarget() may accept a living mob the
/// base hostile faction rule rejects (they answer without calling ..(): lizard,
/// glow orb, magmaw, syphoner, mantini, the gourmonger's own copy, the wolf's
/// alpha rules, the necro zombie's food check) or have side effects a skipped
/// call would lose (the supermatter humanoid irradiates every candidate, the
/// wolf whimpers at campfires, the roboduck trims its enemies list). Every other
/// override only adds refusals before or after ..(), so the skip changes
/// nothing for them.
var/list/bt_faction_skip_excluded = list(
	/mob/living/simple_animal/hostile/lizard,
	/mob/living/simple_animal/hostile/glow_orb,
	/mob/living/simple_animal/hostile/asteroid/magmaw,
	/mob/living/simple_animal/hostile/syphoner,
	/mob/living/simple_animal/hostile/mantini,
	/mob/living/simple_animal/hostile/gourmonger,
	/mob/living/simple_animal/hostile/wolf,
	/mob/living/simple_animal/hostile/necro/zombie,
	/mob/living/simple_animal/hostile/humanoid/supermatter,
	/mob/living/simple_animal/hostile/roboduck,
)
/// type -> TRUE/FALSE cache for faction_skip_allowed().
var/list/bt_faction_skip_by_type = list()

/datum/target_source/enemies/proc/faction_skip_allowed(mob/living/simple_animal/hostile/pawn)
	. = bt_faction_skip_by_type[pawn.type]
	if(isnull(.))
		. = TRUE
		for(var/excluded in bt_faction_skip_excluded)
			if(istype(pawn, excluded))
				. = FALSE
				break
		bt_faction_skip_by_type[pawn.type] = .

/datum/target_source/enemies/pick_target(datum/ai_controller/controller, mob/living/pawn, list/candidates)
	var/mob/living/simple_animal/hostile/hostile_pawn = istype(pawn, /mob/living/simple_animal/hostile) ? pawn : null
	if(hostile_pawn && length(candidates))
		var/atom/preferred = hostile_pawn.ai_preferred_target(candidates)
		if(preferred)
			return preferred
		var/list/scored = evaluate_list(candidates, hostile_pawn.target_rules)
		if(length(scored))
			return scored[1]
	return ..()

/datum/target_source/enemies/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	return scan_candidates(controller, pawn, search_range)

/// The full scan (ohearers()/oview() plus the CanAttack() filter on every
/// candidate): the expensive part of a target search. Subtypes that can answer
/// without it (an unprovoked retaliator) skip calling it.
/datum/target_source/enemies/proc/scan_candidates(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/list/candidates = list()
	var/mob/living/simple_animal/hostile/hostile_pawn = istype(pawn, /mob/living/simple_animal/hostile) ? pawn : null
	// The base hostile CanAttack() faction rule, applied before the per-mob
	// filters so a crowd of carp does not run isValidTarget()/CanAttack() on
	// each other. Only where it gives the same answer (see faction_skip_allowed()).
	var/skip_faction = faction_skip && hostile_pawn && hostile_pawn.search_objects < 2 && faction_skip_allowed(hostile_pawn)
	var/my_faction
	var/attack_same
	var/attack_faction
	if(skip_faction)
		my_faction = hostile_pawn.faction
		attack_same = hostile_pawn.attack_same
		attack_faction = hostile_pawn.attack_faction
	// Use ohearers() when ignoring objects so mobs can notice enemies through walls.
	// Object searches use oview() instead.
	var/list/in_range
	if(hostile_pawn && !hostile_pawn.search_objects)
		in_range = ohearers(search_range, pawn)
		for(var/obj/mecha/M in mechas_list)
			if(get_dist(M, pawn) <= search_range && can_see(pawn, M, search_range))
				in_range += M
	else
		in_range = oview(search_range, pawn)
	for(var/atom/candidate in in_range)
		if(candidate == pawn)
			continue
		if(isliving(candidate))
			var/mob/living/living_candidate = candidate
			if(skip_faction)
				var/their_faction = living_candidate.faction
				if((their_faction == my_faction && !attack_same) || (their_faction != my_faction && attack_same == 2) || (attack_faction && their_faction != attack_faction))
					continue
			// CanAttack() is vg's "would I attack this" contract: hostile mobs
			// override it with faction and stat_attack rules (embalmers and nurse
			// spiders target dead bodies), while the base simple_animal version
			// only allows targets already in crit. isValidTarget() holds the
			// per-mob filters (cultist hexes, poisonous animals, pacify auras).
			if(istype(pawn, /mob/living/simple_animal))
				var/mob/living/simple_animal/animal = pawn
				var/mob/living/simple_animal/hostile/hostile_animal = istype(pawn, /mob/living/simple_animal/hostile) ? pawn : null
				if(hostile_animal && !hostile_animal.isValidTarget(candidate))
					continue
				if(!animal.CanAttack(candidate))
					continue
			else if(living_candidate.stat == DEAD)
				continue
			candidates += candidate
			continue
		// Objects (lights, bots, mechas) only while the pawn still searches for
		// them; hostile/adjustBruteLoss drops search_objects when a mob fights back.
		// Even mobs that ignore loose objects can attack a visible mech if its pilot is
		// a valid target.
		if(hostile_pawn && (hostile_pawn.search_objects || istype(candidate, /obj/mecha)) && hostile_pawn.CanAttack(candidate))
			candidates += candidate
	return candidates

/datum/target_source/enemies/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = pawn
		if(istype(pawn, /mob/living/simple_animal/hostile))
			var/mob/living/simple_animal/hostile/hostile_animal = pawn
			if(!hostile_animal.isValidTarget(existing))
				return FALSE
		return animal.CanAttack(existing)
	return TRUE

/// Prefers the lowest health fraction so pack hunters finish wounded prey instead of scattering damage.
/datum/target_source/enemies/wounded
/datum/target_source/enemies/wounded/pick_target(datum/ai_controller/controller, mob/living/pawn, list/candidates)
	var/mob/living/best = null
	var/best_fraction = INFINITY
	for(var/mob/living/candidate in candidates)
		var/fraction = candidate.maxHealth > 0 ? candidate.health / candidate.maxHealth : 1
		if(fraction < best_fraction)
			best_fraction = fraction
			best = candidate
	return best

/// A mob set to attack on sight also looks beyond its enemies list.
/datum/target_source/enemies/retaliate

/datum/target_source/enemies/retaliate/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/mob/living/simple_animal/hostile/retaliate/retaliator = pawn
	if(!istype(retaliator))
		return list()
	if(length(retaliator.enemies))
		for(var/mob/living/enemy in retaliator.ListTargets() & retaliator.enemies)
			if(enemy.stat && !enemy.reagents?.has_reagent(KILLERPHEROMONES))
				retaliator.enemies -= enemy
	if(retaliator.hostile)
		return ..()
	if(!length(retaliator.enemies))
		return list()
	var/list/candidates = ..()
	candidates &= retaliator.enemies
	return candidates

/datum/target_source/enemies/retaliate/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	var/mob/living/simple_animal/hostile/retaliate/retaliator = pawn
	if(istype(retaliator) && !retaliator.hostile && !(existing in retaliator.enemies))
		return FALSE
	return ..()

/// Mimics stay disguised and passive until angered (opened, pulled or hit).
/datum/target_source/enemies/mimic

/datum/target_source/enemies/mimic/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/mob/living/simple_animal/hostile/mimic/mimic_pawn = pawn
	if(!istype(mimic_pawn) || !mimic_pawn.angry)
		return list()
	return ..()

/// Choose prey by type rather than CanAttack() so a friendly cat can hunt mice.
/datum/target_source/prey
	var/prey_type = null

/datum/target_source/prey/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/list/candidates = list()
	if(pawn.resting)
		return candidates
	for(var/mob/living/candidate in oview(search_range, pawn))
		if(candidate == pawn || candidate.stat == DEAD)
			continue
		if(!isturf(candidate.loc))
			continue
		// A caged mouse shares the cage's turf, so checking the turf alone would let
		// cats hunt it.
		if(candidate.locked_to && istype(candidate.locked_to, /obj/item/critter_cage))
			continue
		if(prey_type && !istype(candidate, prey_type))
			continue
		candidates += candidate
	return candidates

/datum/target_source/prey/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	if(prey_type && !istype(existing, prey_type))
		return FALSE
	if(isliving(existing))
		var/mob/living/living_prey = existing
		if(living_prey.stat == DEAD)
			return FALSE
		if(living_prey.locked_to && istype(living_prey.locked_to, /obj/item/critter_cage))
			return FALSE
	return TRUE

/datum/target_source/food
	var/include_held = TRUE

/datum/target_source/food/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/list/candidates = list()
	if(!pawn)
		return candidates
	var/atom/craved = pawn.ai_wants_food() ? null : pawn.ai_craved_food()
	if(!craved && !pawn.ai_wants_food())
		return candidates
	// One view() for both loops: the same list the two calls returned.
	var/list/seen = view(search_range, pawn)
	for(var/obj/item/weapon/reagent_containers/food/snacks/snack in seen)
	if(craved)
		if((craved in seen) || (craved.loc in seen))
			candidates += craved
		return candidates
		if(isturf(snack.loc))
			candidates += snack
	if(include_held)
		for(var/mob/living/carbon/holder in seen)
			for(var/obj/item/held in holder.held_items)
				if(istype(held, /obj/item/weapon/reagent_containers/food/snacks))
					candidates += held
	return candidates

/datum/target_source/food/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	return istype(existing, /obj/item/weapon/reagent_containers/food/snacks) && !QDELETED(existing)

/datum/target_source/food/is_reachable_target(datum/ai_controller/controller, mob/living/pawn, atom/existing, search_range)
	if(!existing || !pawn || QDELETED(existing) || QDELETED(pawn))
		return FALSE
	var/atom/holder = existing.loc
	if(isliving(holder))
		return holder in oview(search_range, pawn)
	return ..()

/// The pointing mob is stored back on a corgi pawn so the reaction can tell friend from foe.
/datum/target_source/pointer
	/// Percent chance to actually react to a point; the owner always gets through.
	var/follow_chance = 35
	var/list/callers = list()
	var/list/ignored_points = list()

/datum/target_source/pointer/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	callers = list()
	for(var/obj/effect/decal/point/stale in ignored_points)
		if(QDELETED(stale))
			ignored_points -= stale
	var/list/candidates = list()
	var/mob/living/simple_animal/corgi/corgi = istype(pawn, /mob/living/simple_animal/corgi) ? pawn : null
	for(var/obj/effect/decal/point/pointer in view(search_range, pawn))
		var/atom/pointer_target = pointer.target
		if(!pointer_target || pointer_target == pawn || QDELETED(pointer_target))
			continue
		if(callers[pointer_target] || (pointer in ignored_points))
			continue
		// The owner always gets the corgi's attention; strangers only sometimes.
		if((!corgi || !corgi.master || pointer.pointer != corgi.master) && !prob(follow_chance))
			ignored_points += pointer
			corgi?.emote("me", 1, "stares into space with a blank expression.")
			continue
		callers[pointer_target] = pointer.pointer
		candidates += pointer_target
	return candidates

/datum/target_source/pointer/pick_target(datum/ai_controller/controller, mob/living/pawn, list/candidates)
	var/atom/best = ..()
	if(best)
		var/mob/living/simple_animal/corgi/corgi = istype(pawn, /mob/living/simple_animal/corgi) ? pawn : null
		if(corgi)
			corgi.pointer_caller = callers[best]
	return best

/datum/target_source/wires
	/// Percent chance per two seconds of looking for cables.
	var/chew_chance = 10

/datum/target_source/wires/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/list/candidates = list()
	var/mob/living/simple_animal/mouse/mouse = istype(pawn, /mob/living/simple_animal/mouse) ? pawn : null
	if(mouse && !mouse.can_chew_wires)
		return candidates
	var/elapsed = poll_elapsed()
	if(!SPT_PROB_PER(chew_chance, 2, elapsed))
		return candidates
	for(var/obj/structure/cable/wire in view(search_range, pawn))
		candidates += wire
	return candidates

/datum/target_source/wires/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	return istype(existing, /obj/structure/cable) && !QDELETED(existing)
