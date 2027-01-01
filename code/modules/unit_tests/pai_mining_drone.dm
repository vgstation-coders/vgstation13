/// The pAI slot framework lives on /atom/movable, so a mining drone can host a card without the old destructive mind transfer.
/datum/unit_test/pai_mining_drone
	abstract_type = /datum/unit_test/pai_mining_drone
	// The middle of the test area: open floor at least two tiles deep in every direction,
	// so the drone can step, shoot along and be moved to a free tile next to it.
	var/turf/centre

/datum/unit_test/pai_mining_drone/New()
	..()
	centre = get_test_centre()

/datum/unit_test/pai_mining_drone/proc/make_pai(atom/where)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/pilot = allocate(/mob/living/silicon/pai, card)
	card.setPersonality(pilot)
	return pilot

/datum/unit_test/pai_mining_drone/proc/make_drone(turf/where)
	return allocate(/mob/living/simple_animal/hostile/mining_drone, where)

// Returns TRUE if the card ended up in the drone's slot. Callers stop the test if it didn't.
/datum/unit_test/pai_mining_drone/proc/slot_pai(var/mob/living/simple_animal/hostile/mining_drone/drone, var/obj/item/device/paicard/card, var/mob/user)
	if(user && (card in user.held_items))
		user.drop_item(card)
	card.forceMove(drone)
	drone.install_pai(card)
	drone.state_controls_pai(card)
	TEST_ASSERT_EQUAL(card.loc, drone, "The pAI card left the drone while being installed.")
	TEST_ASSERT_EQUAL(drone.integratedpai, card, "Installing a pAI card did not put it in the drone's slot.")
	return TRUE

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

// A floor tile with a plain rock wall east of it. The rock is a turf of the test area,
// which the runner changes back to floor after the test.
/datum/unit_test/pai_mining_drone/proc/make_floor_and_rock()
	var/turf/base = centre
	var/turf/unsimulated/mineral/rock = get_step(base, EAST)
	rock = rock.ChangeTurf(/turf/unsimulated/mineral)
	rock.mining_difficulty = MINE_DIFFICULTY_NORM
	return list(base, rock)

/datum/unit_test/pai_mining_drone/proc/attack_log_has(mob/M, out_text)
	for(var/entry in M.attack_log)
		if(findtext(entry, out_text))
			return TRUE
	return FALSE

/datum/unit_test/pai_mining_drone/inserts_and_ejects/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	var/inserted = drone.try_insert_pai(card, user)
	TEST_ASSERT_EQUAL(inserted, TRUE, "Inserting a pAI card into a mining drone was not handled.")
	TEST_ASSERT_EQUAL(card.loc, drone, "An inserted pAI card is not inside the mining drone.")
	TEST_ASSERT_EQUAL(pilot.loc, card, "Inserting the card took the pAI out of it.")
	var/has_remove_verb = (/atom/movable/proc/remove_pai in drone.verbs)
	TEST_ASSERT_EQUAL(has_remove_verb, TRUE, "A mining drone holding a pAI card has no verb to remove it.")

	var/obj/item/device/paicard/ejected = drone.eject_integratedpai_if_present()
	TEST_ASSERT_EQUAL(ejected, card, "Ejecting the pAI did not return the card that was inserted.")
	TEST_ASSERT_EQUAL(card.loc, centre, "An ejected pAI card did not land under the mining drone.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "The mining drone still holds a pAI card after ejecting it.")
	TEST_ASSERT_EQUAL(drone.pAImove_delayer, null, "The mining drone kept its pAI move delayer after the card was ejected.")
	has_remove_verb = (/atom/movable/proc/remove_pai in drone.verbs)
	TEST_ASSERT_EQUAL(has_remove_verb, FALSE, "The mining drone kept the verb to remove a pAI card after ejecting it.")

/datum/unit_test/pai_mining_drone/refuses_empty_card/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, centre)
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	var/result = drone.try_insert_pai(card, user)
	TEST_ASSERT_EQUAL(result, TRUE, "Inserting an empty pAI card into a mining drone was not handled.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone accepted a pAI card with no pAI in it.")
	TEST_ASSERT_EQUAL(card.loc, user, "An empty pAI card refused by a mining drone left the user's hand.")

/datum/unit_test/pai_mining_drone/pai_refused_by_player_drone/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	// A ckey is enough to stand in for a client here; the old path refused on
	// player control, and the drone slot must do the same before the delay.
	drone.ckey = "pai_test"
	var/result = drone.try_insert_pai(card, user)
	TEST_ASSERT_EQUAL(result, TRUE, "Inserting a pAI card into a player-controlled mining drone was not handled.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone controlled by a player accepted a pAI card.")
	TEST_ASSERT_EQUAL(card.loc, user, "A pAI card refused by a player-controlled mining drone left the user's hand.")
	TEST_ASSERT_EQUAL(drone.can_insert_pai(card, user), FALSE, "A mining drone controlled by a player says it can take a pAI card.")

/datum/unit_test/pai_mining_drone/pai_controls_drone/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return

	var/move_dir = clear_dir(drone)
	TEST_ASSERT_EQUAL(move_dir != 0, TRUE, "There is no free tile next to the mining drone to drive it to.")
	var/turf/start_turf = get_turf(drone)
	pilot.relaymove(move_dir)
	TEST_ASSERT_EQUAL(get_turf(drone), get_step(start_turf, move_dir), "The slotted pAI could not drive the mining drone onto a free tile.")
	TEST_ASSERT_EQUAL(get_turf(pilot), get_turf(drone), "The slotted pAI did not move along with the mining drone.")

	var/old_mode = drone.search_objects
	pilot.ClickOn(drone, "")
	TEST_ASSERT_EQUAL(drone.search_objects != old_mode, TRUE, "The slotted pAI clicking the mining drone did not toggle its mode.")

	var/obj/item/stack/ore/iron/ore = allocate(/obj/item/stack/ore/iron, get_turf(drone))
	pilot.ClickOn(ore, "")
	TEST_ASSERT_EQUAL(ore.loc, drone, "The slotted pAI clicking ore under the mining drone did not collect it.")

	var/turf/ai_turf = get_turf(drone)
	drone.Life()
	TEST_ASSERT_EQUAL(get_turf(drone), ai_turf, "The mining drone's AI moved it while a pAI was driving it.")

/datum/unit_test/pai_mining_drone/ranged_control/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
	if(!slot_pai(drone, card, user))
		return

	pilot.ClickOn(drone, "")
	TEST_ASSERT_EQUAL(drone.ranged, 1, "The mining drone switched to combat mode by its pAI cannot fire at range.")
	TEST_ASSERT_EQUAL(drone.projectiletype, /obj/item/projectile/kinetic, "A mining drone driven by a pAI does not fire kinetic blasts.")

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
	TEST_ASSERT_EQUAL(target_turf != null, TRUE, "There is no clear line of two tiles from the mining drone to put a target at.")
	var/mob/living/simple_animal/hostile/carp/target = allocate(/mob/living/simple_animal/hostile/carp, target_turf)
	pilot.ClickOn(target, "")
	TEST_ASSERT_EQUAL(drone.ranged_cooldown > 0, TRUE, "The slotted pAI clicking a mob two tiles away did not make the mining drone fire at it.")

/datum/unit_test/pai_mining_drone/card_deletion_clears_visuals/start()
	for(var/state in list("mining_drone_eye", "mining_drone_offense_eye", "mining_drone_eye_pai"))
		TEST_ASSERT_EQUAL(has_icon('icons/obj/aibots.dmi', state), TRUE, "icons/obj/aibots.dmi has no [state] icon state for the mining drone's eye.")
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye_pai", "A mining drone with a pAI in it does not show the pAI eye.")

	qdel(card)
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone still holds its pAI card after the card was deleted.")
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye", "A mining drone kept the pAI eye after its pAI card was deleted.")
	TEST_ASSERT_EQUAL(drone.pAImove_delayer, null, "A mining drone kept its pAI move delayer after its pAI card was deleted.")

/datum/unit_test/pai_mining_drone/action_buttons/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return

	var/datum/action/toggle = find_action(pilot, "Toggle minebot mode")
	var/datum/action/unload = find_action(pilot, "Unload minebot ore")
	var/datum/action/disconnect = find_action(pilot, "Disconnect from minebot")
	TEST_ASSERT_EQUAL(toggle != null, TRUE, "A pAI slotted into a mining drone has no button to toggle its mode.")
	TEST_ASSERT_EQUAL(unload != null, TRUE, "A pAI slotted into a mining drone has no button to unload its ore.")
	TEST_ASSERT_EQUAL(disconnect != null, TRUE, "A pAI slotted into a mining drone has no button to disconnect from it.")
	TEST_ASSERT_EQUAL(has_icon(toggle.icon_icon, toggle.button_icon_state), TRUE, "The minebot mode toggle button's icon state does not exist.")
	TEST_ASSERT_EQUAL(has_icon(unload.icon_icon, unload.button_icon_state), TRUE, "The minebot ore unload button's icon state does not exist.")
	TEST_ASSERT_EQUAL(has_icon(disconnect.icon_icon, disconnect.button_icon_state), TRUE, "The minebot disconnect button's icon state does not exist.")

	var/old_mode = drone.search_objects
	toggle.Trigger()
	TEST_ASSERT_EQUAL(drone.search_objects != old_mode, TRUE, "The minebot mode toggle button did not toggle the mining drone's mode.")

	var/obj/item/stack/ore/iron/ore = allocate(/obj/item/stack/ore/iron, drone)
	unload.Trigger()
	TEST_ASSERT_EQUAL(ore.loc, get_turf(drone), "The minebot ore unload button did not drop the mining drone's ore under it.")

	disconnect.Trigger()
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "The minebot disconnect button did not take the pAI card out of the mining drone.")
	TEST_ASSERT_EQUAL(card.loc, centre, "The pAI card disconnected from a mining drone did not land under it.")

/datum/unit_test/pai_mining_drone/no_carrier_actions/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(pilot.get_valid_pai_carrier(), null, "A pAI slotted into a mining drone found a carrier.")

	drone.eject_integratedpai_if_present()
	user.put_in_hands(card)
	TEST_ASSERT_EQUAL(pilot.get_valid_pai_carrier(), user, "A pAI held by a human after leaving a mining drone did not find them as its carrier.")

/datum/unit_test/pai_mining_drone/insert_delay_and_interruption/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	TEST_ASSERT_EQUAL(drone.get_pai_insert_delay(), 3 SECONDS, "Inserting a pAI card into a mining drone does not take three seconds.")
	TEST_ASSERT_EQUAL(drone.can_insert_pai(card, user), TRUE, "A mining drone refused a pAI card held by the user.")
	var/turf/start = get_turf(user)
	TEST_ASSERT_EQUAL(do_after_default_checks(user, FALSE, start, drone, drone.loc, TRUE, card), TRUE, "Inserting a pAI card into a mining drone is interrupted when nothing moved.")

	var/turf/away = get_step(centre, NORTH)
	user.forceMove(away)
	TEST_ASSERT_EQUAL(do_after_default_checks(user, FALSE, start, drone, drone.loc, TRUE, card), FALSE, "Inserting a pAI card into a mining drone is not interrupted when the user moves.")

	user.forceMove(start)
	drone.forceMove(away)
	TEST_ASSERT_EQUAL(do_after_default_checks(user, FALSE, start, drone, start, TRUE, card), FALSE, "Inserting a pAI card into a mining drone is not interrupted when the drone moves.")
	drone.forceMove(start)

	card.forceMove(away)
	TEST_ASSERT_EQUAL(drone.can_insert_pai(card, user), FALSE, "A mining drone can take a pAI card that left the user's hand.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone took a pAI card that left the user's hand.")

	// Real try_insert_pai refusal path: without a user, can_insert_pai() refuses the card up front
	// (it is in the human's hands, not a null user's), so do_after() is never reached.
	user.put_in_hands(card)
	TEST_ASSERT_EQUAL(drone.try_insert_pai(card, null), TRUE, "Inserting a pAI card into a mining drone without a user was not handled.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone took a pAI card that nobody inserted.")

/datum/unit_test/pai_mining_drone/wander_paused_while_linked/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	drone.wander = TRUE
	drone.turns_per_move = 1
	drone.turns_since_move = 0
	var/turf/start = get_turf(drone)
	for(var/i in 1 to 5)
		drone.Life()
	TEST_ASSERT_EQUAL(get_turf(drone), start, "A mining drone wandered off while a pAI was driving it.")

/datum/unit_test/pai_mining_drone/destroy_in_nullspace/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	drone.forceMove(null)
	qdel(drone)
	TEST_ASSERT_EQUAL(!!QDELETED(card), TRUE, "Deleting a mining drone in nullspace did not delete the pAI card it held.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone deleted in nullspace still holds its pAI card.")
	TEST_ASSERT_EQUAL(drone.pAImove_delayer, null, "A mining drone deleted in nullspace kept its pAI move delayer.")

/datum/unit_test/pai_mining_drone/pai_death_unlinks_drone/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	var/list/actions = drone.pai_actions.Copy()
	pilot.death(0)
	TEST_ASSERT_EQUAL(!!QDELETED(pilot), TRUE, "A pAI that died in a mining drone was not deleted.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone still holds the card of a pAI that died in it.")
	TEST_ASSERT_EQUAL(isturf(card.loc), TRUE, "The card of a pAI that died in a mining drone was not dropped on the floor.")
	TEST_ASSERT_EQUAL(card.pai, null, "The card of a pAI that died still refers to it.")
	TEST_ASSERT_EQUAL(drone.projectiletype, /obj/item/projectile/beam, "A mining drone kept firing kinetic blasts after its pAI died.")
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye", "A mining drone kept the pAI eye after its pAI died.")
	TEST_ASSERT_EQUAL(drone.Life() != 0, TRUE, "A mining drone's AI did not take over again after its pAI died.")
	for(var/datum/action/A in actions)
		TEST_ASSERT_EQUAL(A.owner, null, "The [A.name] button still has an owner after the pAI driving the mining drone died.")

/datum/unit_test/pai_mining_drone/pai_delete_unlinks_drone/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	var/list/actions = drone.pai_actions.Copy()
	qdel(pilot)
	TEST_ASSERT_EQUAL(!!QDELETED(pilot), TRUE, "A pAI in a mining drone was not deleted by qdel().")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone still holds the card of a pAI that was deleted in it.")
	TEST_ASSERT_EQUAL(isturf(card.loc), TRUE, "The card of a pAI deleted in a mining drone was not dropped on the floor.")
	TEST_ASSERT_EQUAL(card.pai, null, "The card of a deleted pAI still refers to it.")
	TEST_ASSERT_EQUAL(drone.projectiletype, /obj/item/projectile/beam, "A mining drone kept firing kinetic blasts after its pAI was deleted.")
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye", "A mining drone kept the pAI eye after its pAI was deleted.")
	TEST_ASSERT_EQUAL(drone.Life() != 0, TRUE, "A mining drone's AI did not take over again after its pAI was deleted.")
	for(var/datum/action/A in actions)
		TEST_ASSERT_EQUAL(A.owner, null, "The [A.name] button still has an owner after the pAI driving the mining drone was deleted.")

/datum/unit_test/pai_mining_drone/death_ejects_card/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	drone.death()
	TEST_ASSERT_EQUAL(isturf(card.loc), TRUE, "A mining drone that died did not drop its pAI card on the floor.")
	TEST_ASSERT_EQUAL(card.loc != drone, TRUE, "A mining drone that died kept its pAI card.")

/datum/unit_test/pai_mining_drone/gib_ejects_card/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	drone.gib()
	TEST_ASSERT_EQUAL(isturf(card.loc), TRUE, "A mining drone that was gibbed did not drop its pAI card on the floor.")
	TEST_ASSERT_EQUAL(card.loc != drone, TRUE, "A mining drone that was gibbed kept its pAI card.")

/datum/unit_test/pai_mining_drone/destroy_ejects_card/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	qdel(drone)
	TEST_ASSERT_EQUAL(isturf(card.loc), TRUE, "A mining drone that was deleted did not drop its pAI card on the floor.")

/datum/unit_test/pai_mining_drone/actions_clear_on_eject_and_delete/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(find_action(pilot, "Toggle minebot mode") != null, TRUE, "A pAI slotted into a mining drone has no button to toggle its mode.")
	drone.eject_integratedpai_if_present()
	TEST_ASSERT_EQUAL(find_action(pilot, "Toggle minebot mode"), null, "A pAI ejected from a mining drone kept the button to toggle its mode.")
	TEST_ASSERT_EQUAL(find_action(pilot, "Unload minebot ore"), null, "A pAI ejected from a mining drone kept the button to unload its ore.")
	TEST_ASSERT_EQUAL(find_action(pilot, "Disconnect from minebot"), null, "A pAI ejected from a mining drone kept the button to disconnect from it.")

	user.put_in_hands(card)
	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(find_action(pilot, "Toggle minebot mode") != null, TRUE, "A pAI slotted into a mining drone a second time has no button to toggle its mode.")
	drone.on_pai_card_destroyed(card)
	TEST_ASSERT_EQUAL(find_action(pilot, "Toggle minebot mode"), null, "A pAI whose card was destroyed in a mining drone kept the button to toggle its mode.")
	TEST_ASSERT_EQUAL(find_action(pilot, "Unload minebot ore"), null, "A pAI whose card was destroyed in a mining drone kept the button to unload its ore.")
	TEST_ASSERT_EQUAL(find_action(pilot, "Disconnect from minebot"), null, "A pAI whose card was destroyed in a mining drone kept the button to disconnect from it.")
	TEST_ASSERT_EQUAL(drone.integratedpai, null, "A mining drone still holds a pAI card that was destroyed.")

/datum/unit_test/pai_mining_drone/projectiletype_after_eject/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(drone.projectiletype, /obj/item/projectile/kinetic, "A mining drone driven by a pAI does not fire kinetic blasts.")
	drone.eject_integratedpai_if_present()
	TEST_ASSERT_EQUAL(drone.projectiletype, /obj/item/projectile/beam, "A mining drone kept firing kinetic blasts after its pAI was ejected.")

/datum/unit_test/pai_mining_drone/ai_resumes_after_eject/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(drone.Life(), 0, "A mining drone's AI ran while a pAI was driving it.")
	// Life() makes the drone's AI controller on its first call: here, with the pAI already slotted.
	TEST_ASSERT_NOTNULL(drone.ai_controller, "Life() did not give the mining drone an AI controller.")
	TEST_ASSERT_EQUAL(drone.ai_controller.ai_status, AI_STATUS_OFF, "A mining drone's behavior tree was switched on while a pAI was driving it.")
	drone.eject_integratedpai_if_present()
	TEST_ASSERT_EQUAL(drone.Life() != 0, TRUE, "A mining drone's AI did not take over again after its pAI was ejected.")
	TEST_ASSERT_EQUAL(drone.ai_controller.ai_status, AI_STATUS_ON, "A mining drone's behavior tree stayed off after its pAI was ejected.")

// A drone whose behavior tree is already running hands over to the pAI, stays
// idle when hit, and takes over again when the card is deleted.
/datum/unit_test/pai_mining_drone/tree_parked_while_linked/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
	drone.ensure_ai_controller()
	TEST_ASSERT_NOTNULL(drone.ai_controller, "The mining drone got no AI controller.")
	TEST_ASSERT_EQUAL(drone.ai_controller.ai_status, AI_STATUS_ON, "A mining drone's behavior tree was off before any pAI was slotted.")

	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(drone.ai_controller.ai_status, AI_STATUS_OFF, "Slotting a pAI left the mining drone's behavior tree running.")

	drone.SetOffenseBehavior()
	allocate(/mob/living/simple_animal/hostile/carp, get_step(drone, EAST))
	drone.adjustBruteLoss(5)
	TEST_ASSERT(!drone.is_legacy_engaged(), "A hit gave a pAI-driven mining drone a target of its own.")
	TEST_ASSERT_EQUAL(drone.ai_controller.ai_status, AI_STATUS_OFF, "A hit switched a pAI-driven mining drone's behavior tree back on.")

	qdel(card)
	TEST_ASSERT_NULL(drone.integratedpai, "Deleting the card left it in the mining drone's slot.")
	TEST_ASSERT_EQUAL(drone.ai_controller.ai_status, AI_STATUS_ON, "A mining drone's behavior tree stayed off after its pAI card was deleted.")

/datum/unit_test/pai_mining_drone/eye_overlay_after_mode_toggle/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye_pai", "A mining drone with a pAI in it does not show the pAI eye.")
	pilot.ClickOn(drone, "")
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye_pai", "A mining drone lost the pAI eye when its pAI toggled its mode.")
	drone.eject_integratedpai_if_present()
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_offense_eye", "A mining drone left in combat mode by its ejected pAI does not show the combat eye.")

/datum/unit_test/pai_mining_drone/rock_wall_fire/start()
	var/list/turfs = make_floor_and_rock()
	var/turf/base = turfs[1]
	var/turf/rock = turfs[2]
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, base)
	var/mob/living/silicon/pai/pilot = make_pai(base)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(base)

	if(!slot_pai(drone, card, user))
		return
	pilot.ClickOn(drone, "")
	TEST_ASSERT_EQUAL(drone.ranged, TRUE, "The mining drone switched to combat mode by its pAI cannot fire at range.")
	pilot.ClickOn(rock, "")
	TEST_ASSERT_EQUAL(drone.ranged_cooldown > 0, TRUE, "The slotted pAI clicking a rock wall did not make the mining drone fire at it.")
	var/obj/item/projectile/kinetic/proj
	for(var/obj/item/projectile/kinetic/P in range(3, drone))
		proj = P
		break
	TEST_ASSERT_EQUAL(proj != null, TRUE, "The mining drone fired at a rock wall but no kinetic blast was found near it.")
	proj.to_bump(rock)
	TEST_ASSERT_EQUAL(istype(rock, /turf/unsimulated/mineral), FALSE, "A kinetic blast from a mining drone driven by a pAI did not mine the rock wall it hit.")

/datum/unit_test/pai_mining_drone/melee_click_delay/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	pilot.ClickOn(drone, "")
	var/mob/living/simple_animal/hostile/carp/target = allocate(/mob/living/simple_animal/hostile/carp, get_step(drone, EAST))
	var/start_health = target.health
	pilot.ClickOn(target, "")
	TEST_ASSERT_EQUAL(target.health < start_health, TRUE, "The slotted pAI clicking a carp next to the mining drone did not hurt it.")
	var/hit_health = target.health
	pilot.ClickOn(target, "")
	TEST_ASSERT_EQUAL(target.health, hit_health, "The slotted pAI could make the mining drone hit again before its attack delay was over.")

/datum/unit_test/pai_mining_drone/melee_respects_faction/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)

	if(!slot_pai(drone, card, user))
		return
	pilot.ClickOn(drone, "")
	var/mob/living/simple_animal/cow/target = allocate(/mob/living/simple_animal/cow, get_step(drone, EAST))
	target.faction = drone.faction //Same faction on purpose, rather than relying on both defaults matching.
	var/start_health = target.health
	pilot.ClickOn(target, "")
	TEST_ASSERT_EQUAL(target.health, start_health, "The slotted pAI made the mining drone attack a cow of its own faction.")

/datum/unit_test/pai_mining_drone/emp_reaches_slotted_pai/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	pai.software += SOFT_RT // Redundant Threading: the EMP silences for a fixed 15 seconds and cannot kill the pAI
	var/obj/item/device/paicard/card = pai.card
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
	TEST_ASSERT(slot_pai(drone, card, user), "The card could not be slotted into the mining drone.")
	TEST_ASSERT_EQUAL(pai.silence_time, null, "The pAI started out silenced.")

	drone.emp_act(2)

	TEST_ASSERT(pai.silence_time && pai.silence_time > world.time, "The mining drone EMP did not reach its slotted pAI.")
	TEST_ASSERT_EQUAL(drone.integratedpai, card, "The EMP unslotted the card from the mining drone.")
	TEST_ASSERT_EQUAL(card.loc, drone, "The EMP moved the card out of the mining drone.")

/// A drone that cannot push off in zero-g and a gravity-less floor, so the zero-g refusal is reachable in the test area.
/mob/living/simple_animal/hostile/mining_drone/pai_move_no_gravity
/mob/living/simple_animal/hostile/mining_drone/pai_move_no_gravity/Process_Spacemove(check_drift)
	return FALSE

/turf/simulated/floor/pai_move_no_gravity
/turf/simulated/floor/pai_move_no_gravity/has_gravity(mob/M)
	return FALSE

/datum/unit_test/pai_mining_drone/pai_attack_clears_state/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
	if(!slot_pai(drone, card, user))
		return
	pilot.ClickOn(drone, "")
	var/mob/living/simple_animal/hostile/carp/target = allocate(/mob/living/simple_animal/hostile/carp, get_step(drone, EAST))
	pilot.ClickOn(target, "")
	TEST_ASSERT(!drone.is_legacy_engaged(), "A pAI melee attack left the drone engaged with a target.")
	TEST_ASSERT_NULL(drone.target, "A pAI melee attack left a target on the drone.")

	var/obj/item/tool/weldingtool/welder = allocate(/obj/item/tool/weldingtool, get_turf(user))
	welder.welding = TRUE
	drone.health = drone.maxHealth - 20
	drone.attackby(welder, user)
	TEST_ASSERT_EQUAL(drone.health, drone.maxHealth - 10, "A welder could not repair the drone after a pAI attack.")

	qdel(target)
	TEST_ASSERT_NULL(drone.target, "Deleting the pAI attack target left a stale reference.")

/datum/unit_test/pai_mining_drone/pai_attack_logs_as_pai/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
	if(!slot_pai(drone, card, user))
		return
	pilot.ClickOn(drone, "")
	var/mob/living/simple_animal/hostile/carp/melee_target = allocate(/mob/living/simple_animal/hostile/carp, get_step(drone, EAST))
	pilot.ClickOn(melee_target, "")
	TEST_ASSERT(attack_log_has(pilot, "melee attacked"), "The pAI melee attack was not logged to the pAI.")
	TEST_ASSERT(attack_log_has(melee_target, pilot.name), "The pAI melee target log does not name the pAI.")

	var/mob/living/simple_animal/hostile/carp/shot_target = allocate(/mob/living/simple_animal/hostile/carp, get_test_turf(6, 6))
	drone.ranged = TRUE
	drone.ranged_cooldown = 0
	drone.attack_delayer.next_allowed = 0
	pilot.ClickOn(shot_target, "")
	TEST_ASSERT(attack_log_has(pilot, "shot"), "The pAI ranged attack was not logged to the pAI.")
	TEST_ASSERT(attack_log_has(shot_target, pilot.name), "The pAI shot target log does not name the pAI.")

/datum/unit_test/pai_mining_drone/pai_move_checks/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, centre)
	var/mob/living/silicon/pai/pilot = make_pai(centre)
	var/obj/item/device/paicard/card = pilot.card
	user.put_in_hands(card)
	var/mob/living/simple_animal/hostile/mining_drone/pai_move_no_gravity/drone = allocate(/mob/living/simple_animal/hostile/mining_drone/pai_move_no_gravity, centre)
	if(!slot_pai(drone, card, user))
		return

	drone.canmove = 0
	var/turf/start = get_turf(drone)
	drone.pAImove_delayer.next_allowed = 0
	TEST_ASSERT_EQUAL(drone.pAImove(pilot, EAST), FALSE, "A pAI moved a drone that cannot move.")
	TEST_ASSERT_EQUAL(get_turf(drone), start, "A pAI stepped a drone that cannot move.")
	drone.canmove = 1

	drone.pAImove_delayer.next_allowed = 0
	TEST_ASSERT(drone.pAImove(pilot, EAST), "A pAI could not step the drone on normal floor.")
	TEST_ASSERT_EQUAL(get_turf(drone), get_step(start, EAST), "The pAI step did not move the drone on normal floor.")

	var/turf/no_gravity = get_test_turf(0, 8)
	no_gravity.ChangeTurf(/turf/simulated/floor/pai_move_no_gravity)
	drone.forceMove(no_gravity)
	TEST_ASSERT_EQUAL(no_gravity.has_gravity(drone), FALSE, "The test turf still has gravity.")
	TEST_ASSERT_EQUAL(drone.Process_Spacemove(0), FALSE, "The test drone can still push off.")
	drone.pAImove_delayer.next_allowed = 0
	TEST_ASSERT_EQUAL(drone.pAImove(pilot, EAST), FALSE, "A pAI moved the drone in zero-g without a push-off.")
	TEST_ASSERT_EQUAL(get_turf(drone), no_gravity, "The drone drifted in zero-g under pAI input.")

/datum/unit_test/pai_mining_drone/emp_darkens_eye/start()
	for(var/ending in list("recover", "silenced_before_slotting", "death", "eject", "delete"))
		var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
		pai.software += SOFT_RT // Without it the EMP's 20% kill roll would make this test flaky.
		var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
		if(ending == "silenced_before_slotting")
			pai.emp_act(2)
		if(!slot_pai(drone, pai.card, null))
			return
		if(ending != "silenced_before_slotting")
			pai.emp_act(2)
		TEST_ASSERT_EQUAL(eye_state(drone), null, "A mining drone kept its eye lit while its pAI was silenced ([ending]).")
		var/datum/timedevent/relight = drone.active_timers?[1]
		TEST_ASSERT(relight, "Nothing is set to relight the eye of a mining drone with a silenced pAI ([ending]).")
		TEST_ASSERT(abs(relight.timeToRun - pai.silence_time) <= world.tick_lag, "The eye relight is not timed to the end of the pAI silence ([ending]).")
		switch(ending)
			if("death")
				pai.death(0)
			if("eject")
				drone.eject_integratedpai_if_present()
			if("delete")
				qdel(pai.card)
			else
				pai.silence_time = null
				relight.callBack.invoke()
		TEST_ASSERT_EQUAL(eye_state(drone), drone.integratedpai ? "mining_drone_eye_pai" : "mining_drone_eye", "A mining drone has the wrong eye after the pAI silence ended ([ending]).")

// A second EMP while the pAI is still silenced resets silence_time (it does not
// stack), so the one pending relight must move to the later end: the first EMP's
// timer must not light the eye early, and no second timer may be left behind.
/datum/unit_test/pai_mining_drone/emp_twice_eye/start()
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	pai.software += SOFT_RT // Without it each EMP's 20% kill roll would make this test flaky.
	var/mob/living/simple_animal/hostile/mining_drone/drone = make_drone(centre)
	if(!slot_pai(drone, pai.card, null))
		return
	pai.emp_act(2)
	var/datum/timedevent/first = drone.active_timers?[1]
	TEST_ASSERT(first, "Nothing is set to relight the eye after the first EMP.")
	var/first_end = pai.silence_time
	sleep(1 SECONDS) // The second EMP lands partway through the silence.
	TEST_ASSERT(world.time < first_end, "The silence ended before the second EMP.")
	pai.emp_act(2)
	TEST_ASSERT(pai.silence_time > first_end, "The second EMP did not move the end of the silence.")
	TEST_ASSERT_EQUAL(eye_state(drone), null, "A mining drone lit its eye again while its pAI was silenced a second time.")
	TEST_ASSERT_EQUAL(length(drone.active_timers), 1, "A mining drone has a stale or duplicate eye timer after a second EMP.")
	TEST_ASSERT(QDELETED(first), "The first EMP's relight timer is still pending after a second EMP.")
	var/datum/timedevent/second = drone.active_timers[1]
	TEST_ASSERT(abs(second.timeToRun - pai.silence_time) <= world.tick_lag, "The eye relight is not timed to the end of the second silence.")
	// The silence ends, and the eye lights up.
	pai.silence_time = null
	second.callBack.invoke()
	qdel(second) // The timer subsystem drops a timer that has run.
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye_pai", "A mining drone did not relight its eye after the second silence ended.")
	// A third EMP, after the eye has relit.
	pai.emp_act(2)
	TEST_ASSERT_EQUAL(eye_state(drone), null, "A mining drone kept its eye lit when its pAI was silenced after a relight.")
	TEST_ASSERT_EQUAL(length(drone.active_timers), 1, "A mining drone has no single eye timer after an EMP following a relight.")
	var/datum/timedevent/third = drone.active_timers[1]
	TEST_ASSERT(abs(third.timeToRun - pai.silence_time) <= world.tick_lag, "The eye relight is not timed to the end of the third silence.")
	pai.silence_time = null
	third.callBack.invoke()
	qdel(third)
	
	TEST_ASSERT_EQUAL(eye_state(drone), "mining_drone_eye_pai", "A mining drone did not relight its eye after the third silence ended.")
