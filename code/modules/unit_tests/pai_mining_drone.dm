// The pAI slot framework lives on /atom/movable, so a mining drone can host a
// card without the old destructive mind transfer. These tests pin the drone
// side: insertion/ejection, pAI control, ranged control, the shell actions,
// the eye overlays, and the carrier gate.
/datum/unit_test/pai_mining_drone
	var/turf/centre

/datum/unit_test/pai_mining_drone/start()

/datum/unit_test/pai_mining_drone/New()
	..()
	centre = locate(100, 100, 1)

/datum/unit_test/pai_mining_drone/proc/make_pai(atom/where)
	var/obj/item/device/paicard/card = new(where)
	var/mob/living/silicon/pai/pilot = new(card)
	card.setPersonality(pilot)
	return pilot

/datum/unit_test/pai_mining_drone/proc/make_drone(turf/where)
	return new /mob/living/simple_animal/hostile/mining_drone(where)

/datum/unit_test/pai_mining_drone/proc/slot_pai(var/mob/living/simple_animal/hostile/mining_drone/drone, var/obj/item/device/paicard/card, var/mob/user)
	if(user && (card in user.held_items))
		user.drop_item(card)
	card.forceMove(drone)
	drone.install_pai(card)
	drone.state_controls_pai(card)
	assert_eq(card.loc, drone)
	assert_eq(drone.integratedpai, card)

/datum/unit_test/pai_mining_drone/proc/find_action(mob/M, action_name)
	for(var/datum/action/A in M.actions)
		if(A.name == action_name)
			return A
	return null

/datum/unit_test/pai_mining_drone/proc/eye_state(var/mob/living/simple_animal/hostile/mining_drone/drone)
	if(drone.eye_overlay)
		return drone.eye_overlay.icon_state
	return null

/datum/unit_test/pai_mining_drone/proc/clear_dir(atom/A)
	for(var/d in cardinal)
		var/turf/T = get_step(A, d)
		if(!T || T.density)
			continue
		var/blocked = FALSE
		for(var/atom/thing in T)
			if(thing.density && thing != A)
				blocked = TRUE
		if(!blocked)
			return d
	return 0

/datum/unit_test/pai_mining_drone/proc/clean_type(atom/where, wanted_type)
	for(var/atom/A in range(2, where))
		if(istype(A, wanted_type))
			qdel(A)

/datum/unit_test/pai_mining_drone/proc/cleanup(var/mob/living/simple_animal/hostile/mining_drone/drone, var/obj/item/device/paicard/card, var/mob/user, var/list/extra)
	if(card)
		qdel(card)
	if(drone)
		qdel(drone)
	if(user)
		qdel(user)
	if(extra)
		for(var/atom/A in extra)
			qdel(A)
	for(var/obj/item/projectile/P in range(10, centre))
		qdel(P)

/datum/unit_test/pai_mining_drone/proc/make_floor_and_rock()
	var/turf/base = locate(115, 115, 1)
	base = base.ChangeTurf(/turf/simulated/floor)
	var/turf/unsimulated/mineral/rock = get_step(base, EAST)
	rock = rock.ChangeTurf(/turf/unsimulated/mineral)
	rock.mining_difficulty = MINE_DIFFICULTY_NORM
	return list(base, rock)

/datum/unit_test/pai_mining_drone/inserts_and_ejects/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	var/inserted = drone.try_insert_pai(card, user)
	assert_eq(inserted, TRUE)
	assert_eq(card.loc, drone)
	assert_eq(pilot.loc, card)
	var/has_remove_verb = (/atom/movable/proc/remove_pai in drone.verbs)
	assert_eq(has_remove_verb, TRUE)

	var/obj/item/device/paicard/ejected = drone.eject_integratedpai_if_present()
	assert_eq(ejected, card)
	assert_eq(card.loc, centre)
	assert_eq(drone.integratedpai, null)
	assert_eq(drone.pAImove_delayer, null)
	has_remove_verb = (/atom/movable/proc/remove_pai in drone.verbs)
	assert_eq(has_remove_verb, FALSE)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/refuses_empty_card/start()
	var/mob/living/carbon/human/user = new(centre)
	var/obj/item/device/paicard/card = new(centre)
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	var/result = drone.try_insert_pai(card, user)
	assert_eq(result, TRUE)
	assert_eq(drone.integratedpai, null)
	assert_eq(card.loc, user)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/pai_refused_by_player_drone/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	// A ckey is enough to stand in for a client here; the old path refused on
	// player control, and the drone slot must do the same before the delay.
	drone.ckey = "pai_test"
	var/result = drone.try_insert_pai(card, user)
	assert_eq(result, TRUE)
	assert_eq(drone.integratedpai, null)
	assert_eq(card.loc, user)
	assert_eq(drone.can_insert_pai(card, user), FALSE)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/pai_controls_drone/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)

	// Movement comes from the pAI's relaymove, not from moving the pAI itself.
	var/move_dir = clear_dir(drone)
	assert_eq(move_dir != 0, TRUE)
	var/turf/start_turf = get_turf(drone)
	pilot.relaymove(move_dir)
	assert_eq(get_turf(drone), get_step(start_turf, move_dir))
	assert_eq(get_turf(pilot), get_turf(drone))

	// Clicking the drone toggles its mode.
	var/old_mode = drone.search_objects
	pilot.ClickOn(drone, "")
	assert_eq(drone.search_objects != old_mode, TRUE)

	// Clicking ore collects it from the drone's turf.
	var/obj/item/stack/ore/iron/ore = new(get_turf(drone))
	pilot.ClickOn(ore, "")
	assert_eq(ore.loc, drone)

	// The hostile AI must not wander while the link is active.
	var/turf/ai_turf = get_turf(drone)
	drone.Life()
	assert_eq(get_turf(drone), ai_turf)

	cleanup(drone, card, user, list(ore))

/datum/unit_test/pai_mining_drone/ranged_control/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
	slot_pai(drone, card, user)

	// Switch to combat mode, which is the only mode with ranged control.
	pilot.ClickOn(drone, "")
	assert_eq(drone.ranged, 1)
	assert_eq(drone.projectiletype, /obj/item/projectile/kinetic)

	var/turf/target_turf
	for(var/d in cardinal)
		var/turf/one = get_step(drone, d)
		if(!one)
			continue
		var/turf/two = get_step(one, d)
		if(!two || one.density || two.density)
			continue
		var/blocked = FALSE
		for(var/atom/thing in one)
			if(thing.density && thing != drone)
				blocked = TRUE
		for(var/atom/thing in two)
			if(thing.density)
				blocked = TRUE
		if(!blocked)
			target_turf = two
			break
	assert_eq(target_turf != null, TRUE)
	var/mob/living/simple_animal/hostile/carp/target = new(target_turf)
	pilot.ClickOn(target, "")
	assert_eq(drone.ranged_cooldown > 0, TRUE)

	cleanup(drone, card, user, list(target))

/datum/unit_test/pai_mining_drone/card_deletion_clears_visuals/start()
	for(var/state in list("mining_drone_eye", "mining_drone_offense_eye", "mining_drone_eye_pai"))
		assert_eq(has_icon('icons/obj/aibots.dmi', state), TRUE)
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	assert_eq(eye_state(drone), "mining_drone_eye_pai")

	qdel(card)
	assert_eq(drone.integratedpai, null)
	assert_eq(eye_state(drone), "mining_drone_eye")
	assert_eq(drone.pAImove_delayer, null)

	cleanup(drone, null, user)

/datum/unit_test/pai_mining_drone/action_buttons/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)

	var/datum/action/toggle = find_action(pilot, "Toggle minebot mode")
	var/datum/action/unload = find_action(pilot, "Unload minebot ore")
	var/datum/action/disconnect = find_action(pilot, "Disconnect from minebot")
	assert_eq(toggle != null, TRUE)
	assert_eq(unload != null, TRUE)
	assert_eq(disconnect != null, TRUE)
	assert_eq(has_icon(toggle.icon_icon, toggle.button_icon_state), TRUE)
	assert_eq(has_icon(unload.icon_icon, unload.button_icon_state), TRUE)
	assert_eq(has_icon(disconnect.icon_icon, disconnect.button_icon_state), TRUE)

	var/old_mode = drone.search_objects
	toggle.Trigger()
	assert_eq(drone.search_objects != old_mode, TRUE)

	var/obj/item/stack/ore/iron/ore = new(drone)
	unload.Trigger()
	assert_eq(ore.loc, get_turf(drone))

	disconnect.Trigger()
	assert_eq(drone.integratedpai, null)
	assert_eq(card.loc, centre)

	cleanup(drone, card, user, list(ore))

/datum/unit_test/pai_mining_drone/no_carrier_actions/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	assert_eq(pilot.get_valid_pai_carrier(), null)

	drone.eject_integratedpai_if_present()
	user.put_in_hands(card)
	assert_eq(pilot.get_valid_pai_carrier(), user)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/insert_delay_and_interruption/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	assert_eq(drone.get_pai_insert_delay(), 3 SECONDS)
	assert_eq(drone.can_insert_pai(card, user), TRUE)
	var/turf/start = get_turf(user)
	assert_eq(do_after_default_checks(user, FALSE, start, drone, drone.loc, TRUE, card), TRUE)

	// The user moved.
	var/turf/away = get_step(centre, NORTH)
	user.forceMove(away)
	assert_eq(do_after_default_checks(user, FALSE, start, drone, drone.loc, TRUE, card), FALSE)

	// The host moved.
	user.forceMove(start)
	drone.forceMove(away)
	assert_eq(do_after_default_checks(user, FALSE, start, drone, start, TRUE, card), FALSE)
	drone.forceMove(start)

	// The card left the hand.
	card.forceMove(away)
	assert_eq(drone.can_insert_pai(card, user), FALSE)
	assert_eq(drone.integratedpai, null)

	// Real try_insert_pai abort path: do_after() returns 0 without a user.
	user.put_in_hands(card)
	assert_eq(drone.try_insert_pai(card, null), TRUE)
	assert_eq(drone.integratedpai, null)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/wander_paused_while_linked/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	drone.wander = TRUE
	drone.turns_per_move = 1
	drone.turns_since_move = 0
	var/turf/start = get_turf(drone)
	for(var/i in 1 to 5)
		drone.Life()
	assert_eq(get_turf(drone), start)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/destroy_in_nullspace/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	drone.forceMove(null)
	qdel(drone)
	assert_eq(!!QDELETED(card), TRUE)
	assert_eq(drone.integratedpai, null)
	assert_eq(drone.pAImove_delayer, null)

	qdel(user)

/datum/unit_test/pai_mining_drone/pai_death_unlinks_drone/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	var/list/actions = drone.pai_actions.Copy()
	pilot.death(0)
	assert_eq(!!QDELETED(pilot), TRUE)
	assert_eq(drone.integratedpai, null)
	assert_eq(isturf(card.loc), TRUE)
	assert_eq(card.pai, null)
	assert_eq(drone.projectiletype, /obj/item/projectile/beam)
	assert_eq(eye_state(drone), "mining_drone_eye")
	assert_eq(drone.Life() != 0, TRUE)
	for(var/datum/action/A in actions)
		assert_eq(A.owner, null)

	card.pai = null
	qdel(card)
	qdel(user)

/datum/unit_test/pai_mining_drone/pai_delete_unlinks_drone/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	var/list/actions = drone.pai_actions.Copy()
	qdel(pilot)
	assert_eq(!!QDELETED(pilot), TRUE)
	assert_eq(drone.integratedpai, null)
	assert_eq(isturf(card.loc), TRUE)
	assert_eq(card.pai, null)
	assert_eq(drone.projectiletype, /obj/item/projectile/beam)
	assert_eq(eye_state(drone), "mining_drone_eye")
	assert_eq(drone.Life() != 0, TRUE)
	for(var/datum/action/A in actions)
		assert_eq(A.owner, null)

	card.pai = null
	qdel(card)
	qdel(user)

/datum/unit_test/pai_mining_drone/death_ejects_card/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	drone.death()
	assert_eq(isturf(card.loc), TRUE)
	assert_eq(card.loc != drone, TRUE)
	clean_type(centre, /obj/effect/decal/remains/robot)

	qdel(card)
	qdel(user)

/datum/unit_test/pai_mining_drone/gib_ejects_card/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	drone.gib()
	assert_eq(isturf(card.loc), TRUE)
	assert_eq(card.loc != drone, TRUE)
	clean_type(centre, /obj/effect/decal/remains/robot)

	qdel(card)
	qdel(user)

/datum/unit_test/pai_mining_drone/destroy_ejects_card/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	qdel(drone)
	assert_eq(isturf(card.loc), TRUE)

	qdel(card)
	qdel(user)

/datum/unit_test/pai_mining_drone/actions_clear_on_eject_and_delete/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	assert_eq(find_action(pilot, "Toggle minebot mode") != null, TRUE)
	drone.eject_integratedpai_if_present()
	assert_eq(find_action(pilot, "Toggle minebot mode"), null)
	assert_eq(find_action(pilot, "Unload minebot ore"), null)
	assert_eq(find_action(pilot, "Disconnect from minebot"), null)

	user.put_in_hands(card)
	slot_pai(drone, card, user)
	assert_eq(find_action(pilot, "Toggle minebot mode") != null, TRUE)
	drone.on_pai_card_destroyed(card)
	assert_eq(find_action(pilot, "Toggle minebot mode"), null)
	assert_eq(find_action(pilot, "Unload minebot ore"), null)
	assert_eq(find_action(pilot, "Disconnect from minebot"), null)
	assert_eq(drone.integratedpai, null)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/projectiletype_after_eject/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	assert_eq(drone.projectiletype, /obj/item/projectile/kinetic)
	drone.eject_integratedpai_if_present()
	assert_eq(drone.projectiletype, /obj/item/projectile/beam)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/ai_resumes_after_eject/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	assert_eq(drone.Life(), 0)
	drone.eject_integratedpai_if_present()
	assert_eq(drone.Life() != 0, TRUE)

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/eye_overlay_after_mode_toggle/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	assert_eq(eye_state(drone), "mining_drone_eye_pai")
	pilot.ClickOn(drone, "")
	assert_eq(eye_state(drone), "mining_drone_eye_pai")
	drone.eject_integratedpai_if_present()
	assert_eq(eye_state(drone), "mining_drone_offense_eye")

	cleanup(drone, card, user)

/datum/unit_test/pai_mining_drone/rock_wall_fire/start()
	var/turf/base_old = locate(115, 115, 1)
	var/base_type = base_old.type
	var/turf/rock_old = get_step(base_old, EAST)
	var/rock_type = rock_old.type
	var/list/turfs = make_floor_and_rock()
	var/turf/base = turfs[1]
	var/turf/rock = turfs[2]
	var/mob/living/carbon/human/user = new(base)
	var/mob/living/silicon/pai/pilot = make_pai(base)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(base)

	slot_pai(drone, card, user)
	pilot.ClickOn(drone, "")
	assert_eq(drone.ranged, TRUE)
	pilot.ClickOn(rock, "")
	assert_eq(drone.ranged_cooldown > 0, TRUE)
	var/obj/item/projectile/kinetic/proj
	for(var/obj/item/projectile/kinetic/P in range(3, drone))
		proj = P
		break
	assert_eq(proj != null, TRUE)
	if(proj)
		proj.to_bump(rock)
		qdel(proj)
	assert_eq(istype(rock, /turf/unsimulated/mineral), FALSE)

	cleanup(drone, card, user)
	clean_type(rock, /obj/item/stack/ore)
	clean_type(base, /obj/item/stack/ore)
	base.ChangeTurf(base_type)
	rock.ChangeTurf(rock_type)

/datum/unit_test/pai_mining_drone/melee_click_delay/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	pilot.ClickOn(drone, "")
	var/mob/living/simple_animal/hostile/carp/target = new(get_step(drone, EAST))
	var/start_health = target.health
	pilot.ClickOn(target, "")
	assert_eq(target.health < start_health, TRUE)
	var/hit_health = target.health
	pilot.ClickOn(target, "")
	assert_eq(target.health, hit_health)

	cleanup(drone, card, user, list(target))

/datum/unit_test/pai_mining_drone/melee_respects_faction/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
	pilot.ClickOn(drone, "")
	var/mob/living/simple_animal/cow/target = new(get_step(drone, EAST))
	var/start_health = target.health
	pilot.ClickOn(target, "")
	assert_eq(target.health, start_health)

	cleanup(drone, card, user, list(target))
