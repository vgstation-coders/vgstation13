// The ghost's spell bar, and the Ghost Roles window's list of recruitments

/datum/unit_test/ghost_bar/start()
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer)
	ghost.add_spell(new /spell/aoe_turf/boo)
	TEST_ASSERT_EQUAL(ghost.spell_masters.len, 1, "A ghost's spells should all share one bar.")

	var/obj/abstract/screen/movable/spell_master/bar/ghost/bar = ghost.spell_masters[1]
	TEST_ASSERT(istype(bar), "A ghost's spells are on a [bar.type] instead of the ghost bar.")
	TEST_ASSERT_EQUAL(bar.spell_objects.len, ghost.spell_list.len, "Wrong number of buttons on the ghost bar.")

	TEST_ASSERT_EQUAL(bar.slot_screen_loc(0), ui_spell_master, "The arrow should be in the top right corner.")
	TEST_ASSERT_EQUAL(bar.slot_screen_loc(ghost.spell_list.len - 1), "EAST-[ghost.spell_list.len]:16,NORTH-1:16", "Every button of a new ghost should fit in the first row.")

	// Dropped near the bottom left corner, 10 pixels right of the middle of the third tile
	bar.MouseDrop(null, params = "screen-loc=3:26,2:16")
	TEST_ASSERT_EQUAL(bar.slot_screen_loc(1), "WEST+3:10,SOUTH+1:0", "On the left of the screen, the buttons should go right.")
	TEST_ASSERT_EQUAL(bar.slot_screen_loc(12), "WEST+2:10,SOUTH+2:0", "A row should end before the edge of the screen and continue above.")

/datum/unit_test/ghost_recruiter_listing/start()
	var/obj/item/subject = allocate(/obj/item)
	var/datum/recruiter/recruiter = allocate(/datum/recruiter, subject)
	recruiter.display_name = "unit test"
	recruiter.player_volunteering = new /callback(src, nameof(src::ignore()))
	recruiter.player_not_volunteering = new /callback(src, nameof(src::ignore()))
	recruiter.recruited = new /callback(src, nameof(src::ignore()))

	recruiter.request_player()
	var/datum/ghost_recruitment/first = recruiter.recruitment
	TEST_ASSERT(first in ghost_roles.recruitments, "An open recruitment isn't listed.")
	TEST_ASSERT(first.is_open(), "A recruitment is closed right after it opened.")

	recruiter.request_player()
	TEST_ASSERT(!(first in ghost_roles.recruitments), "Asking again should replace the first listing.")
	var/datum/ghost_recruitment/second = recruiter.recruitment
	TEST_ASSERT(second in ghost_roles.recruitments, "The second request isn't listed.")

	second.closes_at = world.time
	TEST_ASSERT(!second.is_open(), "A recruitment is still open at its closing time.")
	qdel(recruiter)
	TEST_ASSERT(!(second in ghost_roles.recruitments), "The listing outlived its recruiter.")

/datum/unit_test/ghost_recruiter_listing/proc/ignore()
	return

// Every ruleset that polls ghosts needs a name to show and a working check
/datum/unit_test/ghost_dynamic_listing/start()
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer)
	for(var/ruleset_type in subtypesof(/datum/dynamic_ruleset/midround/from_ghosts) - /datum/dynamic_ruleset/midround/from_ghosts/faction_based)
		var/datum/dynamic_ruleset/midround/from_ghosts/ruleset = new ruleset_type
		if(!ruleset.role_category)
			continue
		var/datum/ghost_recruitment/dynamic/recruitment = new(1 MINUTES, ruleset)
		if(!recruitment.name)
			TEST_FAIL("[ruleset_type] has no name in the Ghost Roles window.")
		if(recruitment.can_apply(ghost))
			TEST_FAIL("[ruleset_type] accepts a ghost without a player.")
		qdel(recruitment)

/datum/unit_test/ghost_ignored_role/start()
	var/datum/dynamic_ruleset/midround/from_ghosts/ruleset = new /datum/dynamic_ruleset/midround/from_ghosts/ninja
	var/datum/ghost_recruitment/dynamic/first = new(1 MINUTES, ruleset)
	TEST_ASSERT(first.is_news_to("unittest"), "A new recruitment doesn't flash the button.")

	ghost_roles.toggle_ignore("unittest", first.name)
	TEST_ASSERT(!first.is_news_to("unittest"), "An ignored role still flashes the button.")
	TEST_ASSERT(first.is_news_to("unittest2"), "Ignoring a role silenced it for another player.")
	qdel(first)

	var/datum/ghost_recruitment/dynamic/second = new(1 MINUTES, ruleset)
	TEST_ASSERT(!second.is_news_to("unittest"), "An ignored role flashes the button when it recruits again.")
	ghost_roles.toggle_ignore("unittest", second.name)
	TEST_ASSERT(second.is_news_to("unittest"), "A role that is no longer ignored doesn't flash the button.")
	qdel(second)
