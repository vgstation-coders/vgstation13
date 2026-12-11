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
	var/result = drone.try_insert_pai(card, user)
	assert_eq(result, TRUE)
	assert_eq(card.loc, drone)
	assert_eq(drone.integratedpai, card)

/datum/unit_test/pai_mining_drone/proc/find_action(mob/M, action_name)
	for(var/datum/action/A in M.actions)
		if(A.name == action_name)
			return A
	return null

/datum/unit_test/pai_mining_drone/proc/eye_state(var/mob/living/simple_animal/hostile/mining_drone/drone)
	// vars[] keeps this compiling before the drone side exists, so the test can
	// go red on an unported base instead of failing to compile.
	if(!("eye_overlay" in drone.vars))
		return null
	var/image/eye = drone.vars["eye_overlay"]
	if(eye)
		return eye.icon_state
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

/datum/unit_test/pai_mining_drone/inserts_and_ejects/start()
	var/mob/living/carbon/human/user = new(centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	slot_pai(drone, card, user)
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
	var/mob/living/simple_animal/hostile/asteroid/goldgrub/target = new(target_turf)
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
