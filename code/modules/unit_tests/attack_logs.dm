// What ends up in a mob's attack_log, which admins read to work out who did what to whom.

/datum/unit_test/attack_logs
	abstract_type = /datum/unit_test/attack_logs

/datum/unit_test/attack_logs/proc/make_human(name, dx = 0, dy = 0)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(dx, dy))
	H.real_name = name
	H.name = name
	return H

// How many of the mob's entries contain every one of the texts.
/datum/unit_test/attack_logs/proc/count_entries(mob/M, list/texts)
	. = 0
	for(var/entry in M.attack_log)
		var/matches = TRUE
		for(var/text in texts)
			if(!findtext(entry, text))
				matches = FALSE
				break
		if(matches)
			.++

/datum/unit_test/attack_logs/proc/give_cryokinesis(mob/living/carbon/human/caster)
	var/spell/targeted/cryokinesis/S = new
	caster.add_spell(S)
	return S

/datum/unit_test/attack_logs/clicked_spell/start()
	var/mob/living/carbon/human/caster = make_human("Attack Log Caster")
	var/mob/living/carbon/human/victim = make_human("Attack Log Victim", 1)
	var/spell/targeted/cryokinesis/S = give_cryokinesis(caster)
	usr = caster
	var/cast = S.channeled_spell(victim)
	usr = null
	TEST_ASSERT(cast, "Cryokinesis was not cast on the victim.")
	TEST_ASSERT_EQUAL(count_entries(caster, list(S.name, victim.name)), 1, "The caster's log does not name the victim once.")
	TEST_ASSERT_EQUAL(count_entries(victim, list(S.name, caster.name)), 1, "The victim's log does not name the caster once.")

/datum/unit_test/attack_logs/spell_with_several_targets/start()
	var/mob/living/carbon/human/caster = make_human("Attack Log Caster")
	var/mob/living/carbon/human/first = make_human("First Attack Log Victim", 1)
	var/mob/living/carbon/human/second = make_human("Second Attack Log Victim", 2)
	var/spell/targeted/cryokinesis/S = give_cryokinesis(caster)
	S.perform(caster, TRUE, list(first, first, second))
	TEST_ASSERT_EQUAL(count_entries(caster, list(S.name)), 1, "One cast did not add one entry to the caster's log.")
	TEST_ASSERT_EQUAL(count_entries(caster, list(first.name, second.name)), 1, "The caster's log does not name both victims.")
	TEST_ASSERT_EQUAL(count_entries(first, list(S.name)), 1, "A victim targeted twice by one cast does not have one entry.")
	TEST_ASSERT_EQUAL(count_entries(second, list(S.name)), 1, "The second victim does not have one entry.")

/datum/unit_test/attack_logs/spell_on_self/start()
	var/mob/living/carbon/human/caster = make_human("Attack Log Caster")
	var/spell/targeted/cryokinesis/S = give_cryokinesis(caster)
	S.spell_flags |= INCLUDEUSER
	S.perform(caster, TRUE, list(caster))
	TEST_ASSERT_EQUAL(count_entries(caster, list(S.name)), 1, "A spell cast on oneself did not add one entry.")

// Telepathy and remote viewing are used on people all the time, and don't harm them.
/datum/unit_test/attack_logs/contact_spell/start()
	var/mob/living/carbon/human/caster = make_human("Attack Log Caster")
	var/mob/living/carbon/human/target = make_human("Attack Log Target", 1)
	var/spell/targeted/cryokinesis/S = give_cryokinesis(caster)
	S.spell_flags |= TALKED_BEFORE
	S.perform(caster, TRUE, list(target))
	TEST_ASSERT_EQUAL(count_entries(caster, list(S.name)), 1, "The cast is not in the caster's log.")
	TEST_ASSERT_EQUAL(count_entries(target, list(S.name)), 0, "A spell that only makes contact was logged as an attack on its target.")

/datum/unit_test/attack_logs/log_follows_mind/start()
	var/mob/living/carbon/human/player = make_human("Attack Log Player")
	player.mind = new /datum/mind("attack_logs_unit_test") // Not allocate()d: minds must never be deleted
	player.mind.current = player
	player.attack_log += "unit test entry"
	var/mob/living/carbon/human/changed = player.Humanize("Human")
	allocated += changed // Made by the transformation
	TEST_ASSERT_EQUAL(count_entries(changed, list("unit test entry")), 1, "A transformed player's new body does not have their old log once.")

	// Off to another body and back again, like a mind swap.
	var/mob/living/carbon/human/other = make_human("Attack Log Other", 1)
	var/datum/mind/mind = changed.mind
	mind.transfer_to(other)
	mind.transfer_to(changed)
	TEST_ASSERT_EQUAL(count_entries(other, list("unit test entry")), 1, "The second body does not have the old log once.")
	TEST_ASSERT_EQUAL(count_entries(changed, list("unit test entry")), 1, "Going back to a body doubled its log.")

// The clone gets the log from its record too, which stops at the scan.
/datum/unit_test/attack_logs/log_follows_cloning/start()
	var/mob/living/carbon/human/player = make_human("Attack Log Player")
	player.mind = new /datum/mind("attack_logs_unit_test") // Not allocate()d: minds must never be deleted
	player.mind.current = player
	player.attack_log += "before the scan"

	var/obj/machinery/cloning/clonepod/pod = allocate(/obj/machinery/cloning/clonepod)
	var/datum/dna2/record/R = allocate(/datum/dna2/record)
	R.dna = player.dna.Clone()
	R.mind = "\ref[player.mind]"
	R.attack_log = player.attack_log.Copy()
	player.attack_log += "after the scan"

	var/mob/living/carbon/human/clone = pod.growclone(R, null, TRUE, TRUE, TRUE)
	TEST_ASSERT_NOTNULL(clone, "The clonepod did not grow a clone.")
	TEST_ASSERT_EQUAL(count_entries(clone, list("before the scan")), 1, "The clone does not have the log from before the scan once.")
	TEST_ASSERT_EQUAL(count_entries(clone, list("after the scan")), 1, "The clone does not have the log from after the scan once.")

/datum/unit_test/attack_logs/succumb/start()
	var/mob/living/carbon/human/victim = make_human("Attack Log Victim")
	victim.adjustOxyLoss(victim.maxHealth + 20)
	victim.updatehealth()
	victim.succumb_proc()
	TEST_ASSERT_EQUAL(victim.stat, DEAD, "The victim did not succumb.")
	TEST_ASSERT_EQUAL(count_entries(victim, list("\[[copytext(time_stamp(), 1, 3)]", "succumbed")), 1, "Succumbing was not logged with the time.")

// Thrown items are blamed on their fingerprintslast.
/datum/unit_test/attack_logs/telekinetic_throw/start()
	var/mob/living/carbon/human/toucher = make_human("Attack Log Toucher")
	var/mob/living/carbon/human/thrower = make_human("Attack Log Thrower", 1)
	toucher.key = "AttackLogToucher"
	thrower.key = "AttackLogThrower"
	thrower.mutations += M_TK
	var/obj/item/weapon/storage/toolbox/thrown = allocate(/obj/item/weapon/storage/toolbox, get_test_turf(2, 0))
	thrown.add_fingerprint(toucher)
	TEST_ASSERT(length(thrown.fingerprints), "Touching the toolbox left no fingerprints, so this test proves nothing.")

	var/obj/item/tk_grab/grab = allocate(/obj/item/tk_grab, thrower)
	grab.host = thrower
	grab.focus = thrown
	grab.afterattack(get_test_turf(4, 0), thrower)
	TEST_ASSERT(grab.last_throw, "The toolbox was not thrown.")
	TEST_ASSERT_EQUAL(thrown.fingerprintslast, thrower.key, "A telekinetic throw is blamed on the wrong person.")

	var/obj/item/weapon/storage/toolbox/untouched = allocate(/obj/item/weapon/storage/toolbox, get_test_turf(2, 1))
	grab.focus = untouched
	grab.last_throw = 0
	grab.afterattack(get_test_turf(4, 1), thrower)
	TEST_ASSERT_EQUAL(untouched.fingerprintslast, thrower.key, "A telekinetic throw of an untouched item is not blamed on the thrower.")
	TEST_ASSERT(islist(untouched.fingerprintshidden), "Throwing an untouched item left its hidden fingerprints as something other than a list.")
	// A keyed mob left in the test area would be replaced by a ghost when it is deleted.
	toucher.key = null
	thrower.key = null

// Building a girder, among others, leaves a hidden print right before a real one.
/datum/unit_test/attack_logs/hiddenprint_before_fingerprint/start()
	var/mob/living/carbon/human/toucher = make_human("Attack Log Toucher")
	var/mob/living/carbon/human/builder = make_human("Attack Log Builder", 1)
	toucher.key = "AttackLogToucher"
	builder.key = "AttackLogBuilder"
	var/obj/structure/girder/girder = allocate(/obj/structure/girder, get_test_turf(2, 0))
	girder.add_fingerprint(toucher)
	girder.add_hiddenprint(builder)
	var/blamed = girder.fingerprintslast
	girder.add_fingerprint(builder)
	toucher.key = null
	builder.key = null
	TEST_ASSERT_EQUAL(blamed, "AttackLogBuilder", "The hidden print did not record who left it.")
	TEST_ASSERT_EQUAL(length(girder.fingerprints), 2, "A hidden print kept the real fingerprint after it off the girder.")

/datum/unit_test/attack_logs/bolas/start()
	var/mob/living/carbon/human/thrower = make_human("Attack Log Thrower")
	var/mob/living/carbon/human/victim = make_human("Attack Log Victim", 1)
	var/mob/living/simple_animal/corgi/pet = allocate(/mob/living/simple_animal/corgi, get_test_turf(2, 0))
	var/obj/item/weapon/legcuffs/bolas/B = allocate(/obj/item/weapon/legcuffs/bolas, get_test_turf(1, 0))
	victim.m_intent = "walk"
	B.throw_impact(victim, 1, thrower)
	B.throw_impact(pet, 1, thrower)
	TEST_ASSERT_EQUAL(count_entries(victim, list("bolas", thrower.name)), 1, "The bolas are not in the human victim's log once.")
	TEST_ASSERT_EQUAL(count_entries(pet, list("bolas", thrower.name)), 1, "The bolas are not in the animal victim's log once.")
	TEST_ASSERT_EQUAL(count_entries(thrower, list("bolas", victim.name)), 1, "The bolas are not in the thrower's log once.")

/datum/unit_test/attack_logs/mecha
	abstract_type = /datum/unit_test/attack_logs/mecha
	var/obj/mecha/combat/gygax/mech
	var/mob/living/carbon/human/pilot
	var/mob/living/carbon/human/attacker

// Not in New(), as the runner empties the test area after that.
/datum/unit_test/attack_logs/mecha/start()
	mech = allocate(/obj/mecha/combat/gygax, get_test_turf(2, 2))
	pilot = make_human("Attack Log Pilot", 2, 2)
	attacker = make_human("Attack Log Attacker", 3, 2)
	mech.occupant = pilot

/datum/unit_test/attack_logs/mecha/Destroy()
	if(mech)
		mech.occupant = null
	mech = null
	pilot = null
	attacker = null
	return ..()

/datum/unit_test/attack_logs/mecha/melee/start()
	..()
	var/obj/item/weapon/storage/toolbox/T = allocate(/obj/item/weapon/storage/toolbox, get_test_turf(3, 2))
	mech.attackby(T, attacker)
	TEST_ASSERT_EQUAL(count_entries(pilot, list("toolbox", attacker.name, mech.name)), 1, "A melee attack is not in the pilot's log once.")
	TEST_ASSERT_EQUAL(count_entries(attacker, list("toolbox", pilot.name, mech.name)), 1, "A melee attack is not in the attacker's log once.")

	// The armor booster handles the attack in place of the exosuit.
	allocate(/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster, mech)
	mech.attackby(T, attacker)
	TEST_ASSERT_EQUAL(count_entries(pilot, list("toolbox", attacker.name)), 2, "A melee attack on an exosuit with an armor booster is not in the pilot's log once.")

/datum/unit_test/attack_logs/mecha/melee_unoccupied/start()
	..()
	mech.occupant = null
	mech.attackby(allocate(/obj/item/weapon/storage/toolbox, get_test_turf(3, 2)), attacker)
	TEST_ASSERT_EQUAL(count_entries(attacker, list("toolbox", mech.name)), 1, "An attack on an empty exosuit is not in the attacker's log once.")
	TEST_ASSERT_EQUAL(count_entries(pilot, list("toolbox")), 0, "An attack on an empty exosuit was logged for someone who is not in it.")

/datum/unit_test/attack_logs/mecha/shot/start()
	..()
	var/obj/item/projectile/bullet/P = allocate(/obj/item/projectile/bullet, get_test_turf(3, 2))
	P.firer = attacker
	mech.bullet_act(P)
	TEST_ASSERT_EQUAL(count_entries(pilot, list("shot", attacker.name, mech.name)), 1, "A shot is not in the pilot's log once.")
	TEST_ASSERT_EQUAL(count_entries(attacker, list("shot", pilot.name, mech.name)), 1, "A shot is not in the shooter's log once.")

/datum/unit_test/attack_logs/mecha/creatures/start()
	..()
	var/mob/living/carbon/alien/humanoid/hunter/alien = allocate(/mob/living/carbon/alien/humanoid/hunter, get_test_turf(1, 2))
	mech.attack_alien(alien)
	TEST_ASSERT_EQUAL(count_entries(pilot, list(alien.name, mech.name)), 1, "An alien's attack is not in the pilot's log once.")
	var/mob/living/simple_animal/hostile/carp/carp = allocate(/mob/living/simple_animal/hostile/carp, get_test_turf(2, 1))
	mech.attack_animal(carp)
	TEST_ASSERT_EQUAL(count_entries(pilot, list(carp.name, mech.name)), 1, "An animal's attack is not in the pilot's log once.")

/datum/unit_test/attack_logs/mecha/punch/start()
	..()
	pilot.a_intent = I_HURT
	mech.melee_action(attacker)
	TEST_ASSERT_EQUAL(count_entries(attacker, list("mech punched", pilot.name, mech.name)), 1, "An exosuit's punch is not in its victim's log once.")
	TEST_ASSERT_EQUAL(count_entries(pilot, list("mech punched", attacker.name, mech.name)), 1, "An exosuit's punch is not in its pilot's log once.")

// The server log says that a gun went off "due to being disarmed" when Fire() is told so.
/obj/item/weapon/gun/unit_test_point_blank/attack_logs
	var/recorded_struggle

/obj/item/weapon/gun/unit_test_point_blank/attack_logs/Fire(atom/target, mob/living/user, params, reflex = 0, struggle = 0, use_shooter_turf = FALSE)
	recorded_struggle = struggle
	return ..()

/datum/unit_test/attack_logs/point_blank_is_no_struggle/start()
	var/mob/living/carbon/human/shooter = make_human("Attack Log Shooter")
	var/mob/living/carbon/human/victim = make_human("Attack Log Victim", 1)
	var/obj/item/weapon/gun/unit_test_point_blank/attack_logs/gun = allocate(/obj/item/weapon/gun/unit_test_point_blank/attack_logs)
	shooter.put_in_hands(gun)
	shooter.a_intent = I_HURT
	gun.attack(victim, shooter)
	TEST_ASSERT(gun.fired, "The point-blank attack did not fire a shot.")
	TEST_ASSERT(!gun.recorded_struggle, "A point-blank shot was logged as an accident from being disarmed.")

// The security records console signs the comments made on it with the name and rank it was logged into with.
/datum/unit_test/attack_logs/security_records_login/start()
	var/obj/machinery/computer/secure_data/console = allocate(/obj/machinery/computer/secure_data)
	console.stat = 0
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot) // Before the AI, which it would try to connect to
	log_in(console, borg)
	TEST_ASSERT_EQUAL(console.authenticated, borg.name, "A cyborg is not logged in under its name.")
	TEST_ASSERT_EQUAL(console.rank, "[borg.modtype] [borg.braintype]", "A cyborg is logged in with the wrong rank.")

	// Changing a crewmember's rank needs the captain's, HoP's or a silicon's login.
	var/datum/data/record/record = new
	data_core.general += record
	console.active1 = record
	usr = borg
	console.Topic("", list("choice" = "Edit Field", "field" = "rank"))
	usr = null
	data_core.general -= record
	TEST_ASSERT(findtext(console.temp, "Change Rank"), "A cyborg can no longer change ranks.")

	var/mob/living/silicon/ai/ai = allocate(/mob/living/silicon/ai, run_loc_bottom_left, null, null, TRUE)
	log_in(console, ai)
	TEST_ASSERT_EQUAL(console.authenticated, ai.name, "An AI is not logged in under its name.")
	TEST_ASSERT_EQUAL(console.rank, "AI", "An AI is logged in with the wrong rank.")

/datum/unit_test/attack_logs/security_records_login/proc/log_in(obj/machinery/computer/secure_data/console, mob/user)
	usr = user
	console.Topic("", list("choice" = "Log In"))
	usr = null
