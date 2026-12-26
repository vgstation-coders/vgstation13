/datum/unit_test/borer
	abstract_type = /datum/unit_test/borer

// A slime person melts into a puddle when they die, so a borer inside has to be let out first.
/datum/unit_test/borer/detach_from_slime/start()
	var/mob/living/carbon/human/slime/test_slime = allocate(/mob/living/carbon/human/slime)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	TEST_ASSERT(test_borer.perform_infestation(test_slime), "the borer could not infest the slime person")
	test_slime.death()
	var/obj/item/weapon/gun/hookshot/flesh/test_fleshshot = locate(/obj/item/weapon/gun/hookshot/flesh) in run_loc_bottom_left
	if(test_fleshshot)
		qdel(test_fleshshot)
		TEST_FAIL("A borer in a slime person that died left a flesh hookshot on the floor.")
	TEST_ASSERT_NULL(test_borer.host, "the borer is still attached to the slime person that died")
	TEST_ASSERT_EQUAL(test_borer.loc, run_loc_bottom_left, "The borer was not let out onto the floor when its slime host died.")

/// A host limb can be destroyed while a borer is implanted. Detach must still
/// clear the host references instead of runtimeing on the missing organ.
/datum/unit_test/borer/detach_without_host_organ/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.perform_infestation(host)
	var/limb = test_borer.hostlimb
	TEST_ASSERT(limb, "the borer did not record a host limb")

	// Simulate the limb organ datum being destroyed while the borer is inside.
	var/datum/organ/external/limb_organ = host.get_organ(limb)
	host.organs_by_name[limb] = null
	test_borer.detach()

	var/failure = null
	if(test_borer.host)
		failure = "detach left the borer attached to the host"
	else if(test_borer.hostlimb)
		failure = "detach left the host limb set"
	// detach() could not reach the organ, so the borer is still registered in
	// it. Unregister it, or deleting the host deletes the borer a second time.
	limb_organ.implants -= test_borer
	// Restore the organ so deleting the host does not hit the unrelated
	// internal-organ teardown path for a missing parent limb.
	host.organs_by_name[limb] = limb_organ
	if(failure)
		TEST_FAIL(failure)

/// perform_infestation() must look the organ up before touching the host state.
/// A host whose limb organ is gone has to refuse the infestation instead of
/// half-attaching the borer to it.
/datum/unit_test/borer/infestation_without_organ/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	var/datum/organ/external/head/head_organ = host.get_organ(LIMB_HEAD)
	host.organs_by_name[LIMB_HEAD] = null

	var/attached = test_borer.perform_infestation(host, LIMB_HEAD)

	var/failure = null
	if(attached)
		failure = "perform_infestation() accepted a host with no head organ"
	else if(test_borer.host)
		failure = "a refused infestation left the borer with a host"
	else if(test_borer.hostlimb)
		failure = "a refused infestation left the host limb set"
	else if(test_borer.loc == host)
		failure = "the borer was moved into the host anyway"

	// Restore the organ so deleting the host does not hit the missing-parent path.
	host.organs_by_name[LIMB_HEAD] = head_organ
	if(failure)
		TEST_FAIL(failure)

/// Callers branch on the result of perform_infestation(), so a successful
/// infestation has to report success instead of falling off the end of the proc.
/datum/unit_test/borer/infestation_returns_success/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	var/attached = test_borer.perform_infestation(host)

	TEST_ASSERT(attached, "a successful infestation did not return a truthy value")
	TEST_ASSERT_EQUAL(test_borer.host, host, "The borer did not record its host.")
	TEST_ASSERT_EQUAL(test_borer.loc, host, "The borer was not moved inside its host.")
	TEST_ASSERT(host.has_brain_worms(), "the host did not report the borer")

/// Transferring a host's borers has to keep them inside the new host. A false
/// failure result used to run the "popped out" branch on a normal transfer.
/datum/unit_test/borer/transfer_keeps_borer_inside/start()
	var/mob/living/carbon/human/source = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.perform_infestation(source)
	source.transferBorers(target)

	TEST_ASSERT_EQUAL(test_borer.host, target, "The transfer left the borer without the new host.")
	TEST_ASSERT_EQUAL(test_borer.loc, target, "The transfer did not move the borer inside the new host.")

/// Reviving a body with its severed head puts the borer that rode the head back
/// inside the body. The reattach path must not drop it on the turf.
/datum/unit_test/borer/head_reattach_keeps_borer_inside/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.perform_infestation(host)
	var/datum/organ/external/head/head_organ = host.get_organ(LIMB_HEAD)
	var/obj/item/organ/external/head/head_item = head_organ.droplimb(TRUE, TRUE, TRUE, FALSE)
	if(head_item)
		allocated += head_item // Spawned by the code under test, so not allocate()d

	TEST_ASSERT(istype(head_item), "the head did not come off")
	TEST_ASSERT_EQUAL(head_item.borer, test_borer, "The severed head did not keep the borer.")
	host.revive()
	TEST_ASSERT_EQUAL(test_borer.host, host, "The reattached head left the borer without a host.")
	TEST_ASSERT_EQUAL(test_borer.loc, host, "The reattached head put the borer on the turf instead of inside the body.")

/// An arm borer can't follow into a host without arms, but the others still have to.
/datum/unit_test/borer/transfer_to_monkey_keeps_head_borer/start()
	var/mob/living/carbon/human/source = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/monkey/target = allocate(/mob/living/carbon/monkey)
	var/mob/living/simple_animal/borer/arm_borer = allocate(/mob/living/simple_animal/borer)
	var/mob/living/simple_animal/borer/head_borer = allocate(/mob/living/simple_animal/borer)

	arm_borer.perform_infestation(source, LIMB_RIGHT_ARM) // First, so it's the first one transferred
	head_borer.perform_infestation(source, LIMB_HEAD)
	source.transferBorers(target)

	TEST_ASSERT_NULL(arm_borer.host, "The arm borer was put in a monkey.")
	TEST_ASSERT_EQUAL(head_borer.host, target, "The head borer was left behind.")

/// A borer that was cold when it got in must not keep freezing inside a warm host.
/datum/unit_test/borer/host_warms_borer/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.bodytemperature = T0C - 100
	test_borer.oxygen_alert = 1
	test_borer.perform_infestation(host)
	test_borer.Life()

	TEST_ASSERT_EQUAL(test_borer.health, test_borer.maxHealth, "The borer was hurt by the cold inside its host.")
	TEST_ASSERT_EQUAL(test_borer.oxygen_alert, 0, "The borer still has a suffocation alert inside its host.")

/// Chemicals are what a borer saves an unconscious host with, so they have to keep coming until the host is dead.
/datum/unit_test/borer/chemicals_from_unconscious_host/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.perform_infestation(host)
	host.stat = UNCONSCIOUS
	var/before = test_borer.chemicals
	test_borer.Life()
	TEST_ASSERT(test_borer.chemicals > before, "an unconscious host gave the borer no chemicals")

	host.stat = DEAD
	before = test_borer.chemicals
	test_borer.Life()
	TEST_ASSERT_EQUAL(test_borer.chemicals, before, "A dead host gave the borer chemicals.")

/// Only the player panel's links are for admins. The rest, like examining what someone wears, are for the borer.
/datum/unit_test/borer/links/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.perform_infestation(host)
	test_borer.machine = allocate(/obj/item/tool/wrench)
	usr = test_borer
	test_borer.Topic("", list("mach_close" = "test"))
	test_borer.Topic("", list("act" = "detach"))
	usr = null

	TEST_ASSERT_NULL(test_borer.machine, "a link that every mob can use did nothing for the borer")
	TEST_ASSERT_EQUAL(test_borer.host, host, "The borer used an admin link.")

/// Whatever a borer is buckled to moves it around, even once it's in a host.
/datum/unit_test/borer/buckled_infestation/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)
	var/obj/structure/bed/chair/vehicle/wheelchair/chair = allocate(/obj/structure/bed/chair/vehicle/wheelchair)

	chair.buckle_mob(test_borer, host)
	TEST_ASSERT_NULL(test_borer.locked_to, "the borer was buckled into a wheelchair")

	chair.lock_atom(test_borer)
	TEST_ASSERT(test_borer.perform_infestation(host), "the buckled borer could not infest the host")
	TEST_ASSERT_NULL(test_borer.locked_to, "the borer is still buckled")
	chair.forceMove(get_test_turf(1, 0))
	TEST_ASSERT_EQUAL(test_borer.loc, host, "The wheelchair pulled the borer out of its host.")

/// Borers prod people to get their attention, but one in a host must not give itself away.
/datum/unit_test/borer/prod
	var/prods = 0

/datum/unit_test/borer/prod/proc/count_prod(mob/living/attacker, mob/living/attacked)
	prods++

/datum/unit_test/borer/prod/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.register_event(/event/unarmed_attack, src, nameof(src::count_prod()))
	victim.attack_animal(test_borer)
	TEST_ASSERT_EQUAL(prods, 1, "The borer did not prod someone.")
	test_borer.perform_infestation(victim)
	victim.attack_animal(test_borer)
	TEST_ASSERT_EQUAL(prods, 1, "The borer prodded its host from the inside.")

/// The arm of a borer's host picks up what the host could, and nothing heavier.
/datum/unit_test/borer/arm_pickup/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)
	var/obj/item/anvil/anvil = allocate(/obj/item/anvil)
	var/obj/item/tool/wrench/wrench = allocate(/obj/item/tool/wrench)

	test_borer.perform_infestation(host, LIMB_RIGHT_ARM)
	test_borer.extend_o_arm_unlocked = 1
	test_borer.extend_o_arm.rewinding = 1 // So it can't shoot at what it doesn't pick up

	test_borer.ClickOn(anvil)
	TEST_ASSERT_NULL(host.get_held_item_by_index(GRASP_RIGHT_HAND), "the borer picked up an anvil")
	var/datum/chain/flesh/chain = new
	chain.parent_borer = test_borer
	chain.pick_up_item(host, anvil)
	chain.undergoing_deletion = 1 // It would check on its links forever
	TEST_ASSERT_NULL(host.get_held_item_by_index(GRASP_RIGHT_HAND), "the borer reeled an anvil into the host's hand")
	test_borer.ClickOn(wrench)
	TEST_ASSERT_EQUAL(host.get_held_item_by_index(GRASP_RIGHT_HAND), wrench, "The borer did not pick up a wrench.")

/// An item that left the host's hand must not turn up at the end of the borer's arm.
/datum/unit_test/borer/arm_forgets_item/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)
	var/obj/item/tool/wrench/wrench = allocate(/obj/item/tool/wrench)

	test_borer.perform_infestation(host, LIMB_RIGHT_ARM)
	var/obj/item/weapon/gun/hookshot/flesh/arm = test_borer.extend_o_arm

	// What pressing Q leaves behind while the arm is not out.
	host.put_in_r_hand(wrench)
	arm.to_be_dropped = wrench
	host.drop_item(wrench)
	arm.process_chambered()
	arm.hook.shot_from = arm
	arm.hook.forceMove(get_test_turf(2, 0))
	arm.hook.drop_item()
	TEST_ASSERT_EQUAL(wrench.loc, host.loc, "The arm teleported an item that was dropped before the swing.")

	// Thrown in the middle of a swing.
	host.put_in_r_hand(wrench)
	arm.hook.update_icon()
	TEST_ASSERT_NOTNULL(arm.item_overlay, "the arm does not show the item it swings")
	host.drop_item(wrench)
	arm.hook.drop_item()
	TEST_ASSERT_NULL(arm.item_overlay, "the arm still shows an item the host let go of")

/datum/unit_test/borer/analysis_shows_toxins/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.perform_infestation(host, LIMB_CHEST)
	host.adjustToxLoss(30)
	var/report = test_borer.format_host_data(test_borer.get_host_data())
	TEST_ASSERT(findtext(report, "Toxin Content %: [host.getToxLoss()]<"), "the host analysis does not show the toxin damage")

/// A borer that is destroyed, with its host or alone, didn't choose to ghost, so its ghost can still become another borer.
/datum/unit_test/borer/gibbed_ghost_can_return/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.key = "gibbed_borer_test"
	test_borer.perform_infestation(host)
	host.dropBorers(1)
	check_ghost("gibbed_borer_test")

	test_borer = allocate(/mob/living/simple_animal/borer)
	test_borer.key = "dusted_borer_test"
	test_borer.supermatter_act(null, SUPERMATTER_DUST)
	check_ghost("dusted_borer_test")

/datum/unit_test/borer/gibbed_ghost_can_return/proc/check_ghost(ghost_key)
	var/list/ghosts = list()
	for(var/mob/dead/observer/O in get_test_turf(0, 0))
		if(O.key == ghost_key)
			ghosts += O
	allocated += ghosts
	TEST_ASSERT_EQUAL(ghosts.len, 1, "[ghost_key] did not become one ghost")
	var/mob/dead/observer/ghost = ghosts[1]
	TEST_ASSERT(ghost.can_reenter_corpse, "[ghost_key]'s ghost counts as having left its body by choice")

/// A borer controlling a dead monkey would read and speak in deadchat.
/datum/unit_test/borer/monkey_death_releases_control/start()
	var/mob/living/carbon/monkey/host = allocate(/mob/living/carbon/monkey)
	var/mob/living/simple_animal/borer/test_borer = allocate(/mob/living/simple_animal/borer)

	test_borer.perform_infestation(host)
	// What do_bonding() does, without its questions
	host.key = "monkey_borer_test"
	test_borer.controlling = 1
	host.death()

	TEST_ASSERT(!test_borer.controlling, "the borer still controls the dead monkey")
	TEST_ASSERT_EQUAL(test_borer.ckey, ckey("monkey_borer_test"), "The player was not put back in the borer.")
	test_borer.key = null
