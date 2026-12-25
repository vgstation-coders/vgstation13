/datum/unit_test/mob_deletion
	abstract_type = /datum/unit_test/mob_deletion

/// A transmogrified mob holds its original and is held by it, so each used to delete the other until the stack limit.
/datum/unit_test/mob_deletion/transmogrified/start()
	for(var/delete_original in list(FALSE, TRUE))
		var/mob/original = allocate(/mob/living/carbon/human)
		var/mob/new_form = original.transmogrify(/mob/living/simple_animal/corgi)
		var/obj/container = new_form.transmogged_from
		qdel(delete_original ? original : new_form)
		TEST_ASSERT(new_form.gcDestroyed, "the new form was left behind")
		TEST_ASSERT(original.gcDestroyed, "the original was left behind")
		TEST_ASSERT(container.gcDestroyed, "the original's container was left behind")

/// An astral projection has to end when its body is nowhere, like when it is on another z-level.
/datum/unit_test/mob_deletion/projection_without_body/start()
	var/mob/living/simple_animal/astral_projection/projection = allocate(/mob/living/simple_animal/astral_projection)
	projection.anchor = allocate(/mob/living/carbon/human)
	projection.anchor.forceMove(null)
	projection.Life()
	sleep(world.tick_lag) // death() spawns the rest
	TEST_ASSERT(projection.projection_destroyed, "the projection went on without its body")

/// The upgrades of a robot module are types, which can't be deleted.
/datum/unit_test/mob_deletion/upgraded_robot/start()
	var/mob/living/silicon/robot/robot = allocate(/mob/living/silicon/robot)
	robot.pick_module(ENGINEERING_MODULE)
	robot.install_upgrade(robot, /obj/item/borg/upgrade/vtec)
	TEST_ASSERT(robot.module.upgrades.len, "the upgrade was not installed")
	qdel(robot)
