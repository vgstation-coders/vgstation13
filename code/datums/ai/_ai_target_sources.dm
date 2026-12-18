// Target sources for the behavior tree port.
//
// A target source splits "who could I attack" from "which one do I pick", so the
// acquire_target leaf stays generic and a mob only declares its priority by
// setting target_source_type (as a typepath or through a descriptor).
//
// Ported from the intent of tgstation's basic mob target sources; vg has no
// DCS signals, so sources are polled by the leaf each time it runs.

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

/// Returns every candidate this source considers valid right now.
/datum/target_source/proc/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	return list()

/// Picks one candidate from find_targets(); null means "nothing worth chasing".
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

/// Applies descriptor config to the source (same convention as bt_node).
/datum/target_source/proc/configure(list/config)
	for(var/key in config)
		vars[key] = config[key]

/// Returns TRUE while an existing target is still in range and on a turf.
/// The legacy `AttackTarget()` dropped anything missing from `ListTargets()`;
/// the expensive part of that was rebuilding a view list every tick, so this is
/// the cheap version: contained targets (a cocoon, a locker) are unreachable and
/// far-away targets are dropped. Sources that track contained targets (a snack
/// in someone's hand) override this.
/// Legacy `MoveToTarget()` made one exception for hidden targets: when it could
/// not see the target it asked `FindHidden()` and broke the closet/disposal/
/// sleeper open instead of losing the target (`hostile.dm:308-314`). Mirror that
/// here so the tree keeps chasing the container; a container the pawn cannot
/// smash (or a non-hiding container such as a cocoon) still drops the target.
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
		// Legacy measured the range to `target.loc`, not to the contained mob.
		return get_dist(pawn, container) <= search_range
	return get_dist(pawn, existing) <= search_range

/// Returns TRUE while this source still considers the stored target valid.
/datum/target_source/proc/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	return TRUE

/// Living mobs the pawn is able to attack. Picks through the same fuzzy rules
/// the legacy hostile AI used so target priority is unchanged.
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
		// The blackboard already keeps the current target, so the old
		// "stay on the closest target" pruning is not needed here.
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
	// Legacy ListTargets() scanned ohearers() while the mob was not searching for
	// objects: hostiles noticed targets through walls. Object searchers used
	// oview() so they did not chase loot through the hull.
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
		// Legacy ListTargets() added mechs unconditionally while !search_objects
		// (hostile.dm:148-150), so an occupied mech is a candidate even for a mob
		// that ignores loose objects. CanAttack() still rejects an empty mech and
		// applies the pilot's faction/stat rules through CanAttack(M.occupant).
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

/// Like enemies, but prefers the candidate with the lowest health fraction so
/// pack hunters finish wounded prey instead of scattering damage.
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

/// Only fights mobs the pawn already considers enemies. The legacy
/// /hostile/retaliate base keeps that list ("enemies") and fills it on damage;
/// a behavior-tree retaliator shares the same list, so it stays passive until
/// something attacks it. The legacy ListTargets() order is kept: the `hostile`
/// switch (the malfunctioning combat drone) makes it an ordinary hostile, an
/// empty enemies list costs no scan at all, and only then is the normal scan
/// narrowed to the enemies.
/datum/target_source/enemies/retaliate

/datum/target_source/enemies/retaliate/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/mob/living/simple_animal/hostile/retaliate/retaliator = pawn
	if(!istype(retaliator))
		return list()
	if(retaliator.hostile)
		return ..()
	if(!length(retaliator.enemies))
		return list()
	var/list/candidates = ..()
	candidates &= retaliator.enemies
	return candidates

/// Legacy MoveToTarget() dropped a target that fell out of ListTargets(): once
/// the drone's hostile spell ends (or the enemies list is cleared), a target
/// that is not an enemy is no longer valid.
/datum/target_source/enemies/retaliate/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	var/mob/living/simple_animal/hostile/retaliate/retaliator = pawn
	if(istype(retaliator) && !retaliator.hostile && !(existing in retaliator.enemies))
		return FALSE
	return ..()

/// Like enemies, but only once the mimic has been angered (opened, pulled or
/// hit). Keeps mimics disguised and passive until something disturbs them.
/datum/target_source/enemies/mimic

/datum/target_source/enemies/mimic/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/mob/living/simple_animal/hostile/mimic/mimic_pawn = pawn
	if(!istype(mimic_pawn) || !mimic_pawn.angry)
		return list()
	return ..()

/// Hunts a specific mob type (the cat's mice, future falconry, etc). Deliberately
/// does not use CanAttack(): a friendly mob still needs prey it is not allowed to
/// "attack". Only mobs standing on a turf are considered, so caged or held prey
/// is ignored like the legacy cat did.
/datum/target_source/prey
	/// Typepath every candidate must match.
	var/prey_type = null

/datum/target_source/prey/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/list/candidates = list()
	for(var/mob/living/candidate in oview(search_range, pawn))
		if(candidate == pawn || candidate.stat == DEAD)
			continue
		if(!isturf(candidate.loc))
			continue
		// Legacy cat only hunted mice it could kill: a mouse locked in a critter
		// cage stays on the cage's turf (critter_cage/lock_atom() forceMoves it)
		// but was excluded from the kill (cat.dm:92 at a60da86c3a1).
		if(candidate.locked_to && istype(candidate.locked_to, /obj/item/critter_cage))
			continue
		if(prey_type && !istype(candidate, prey_type))
			continue
		candidates += candidate
	return candidates

/datum/target_source/prey/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	if(prey_type && !istype(existing, prey_type))
		return FALSE
	// A dead prey is no longer food (legacy cat re-scanned with `!snack.stat`),
	// and caged prey is off-limits even if it somehow reached the blackboard.
	if(isliving(existing))
		var/mob/living/living_prey = existing
		if(living_prey.stat == DEAD)
			return FALSE
		if(living_prey.locked_to && istype(living_prey.locked_to, /obj/item/critter_cage))
			return FALSE
	return TRUE

/// Snacks a pet wants to eat: loose snacks on a turf and snacks held by a human.
/// Only active while the pawn reports hunger through ai_wants_food().
/datum/target_source/food
	/// Include snacks held by humans (the corgi begs for those).
	var/include_held = TRUE

/datum/target_source/food/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/list/candidates = list()
	if(!pawn || !pawn.ai_wants_food())
		return candidates
	// One view() for both loops: the same list the two calls returned.
	var/list/seen = view(search_range, pawn)
	for(var/obj/item/weapon/reagent_containers/food/snacks/snack in seen)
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
	if(isliving(holder))//A held snack is visible through the mob holding it.
		return holder in oview(search_range, pawn)
	return ..()

/// Follows someone's point emote. The pointer target is picked and the pointing
/// mob is stored back on a corgi pawn so the reaction can tell friend from foe.
/datum/target_source/pointer
	/// Percent chance to actually react to a point; the owner always gets through.
	var/follow_chance = 35
	/// target -> pointing mob for the candidates found this poll.
	var/list/callers = list()
	/// Point effects that already lost their roll. The legacy corgi rolled once
	/// per point, while a point stays visible over several searches.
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

/// Chewable cables for wire-chewing mice. Gated by a chance so the mouse does not
/// spend all its time hunting cables.
/datum/target_source/wires
	/// Percent chance per 2 s (the legacy Life() roll) that a search yields any cable.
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
