// Something that is recruiting ghosts right now. Create one when applications open and qdel() it when they close.
// The thing that recruits still keeps the list of applicants and picks from it. A subtype only tells the window how to read and change that list.
/datum/ghost_recruitment
	var/id
	var/name
	var/desc
	/// world.time applications close at, or null if it isn't known in advance
	var/closes_at
	/// Whether the Ghost Roles button flashes for it. Only for the big roles: posibrains and the like come up all the time.
	var/flashes = FALSE
	/// Whether the first ghost to click gets the role, instead of applicants being drawn when time runs out
	var/first_come = FALSE
	/// ckeys of the ghosts who had it listed in their window
	var/list/seen_by = list()

/datum/ghost_recruitment/New(var/duration)
	..()
	id = "[++ghost_roles.recruitments_started]"
	if(duration)
		closes_at = world.time + duration
	ghost_roles.recruitments += src
	if(flashes)
		ghost_roles.update_alerts()

/datum/ghost_recruitment/Destroy()
	ghost_roles.recruitments -= src
	if(flashes)
		ghost_roles.update_alerts()
	return ..()

/datum/ghost_recruitment/proc/is_open()
	return isnull(closes_at) || world.time < closes_at

/// Whether this player's Ghost Roles button should flash for it, if they may apply
/datum/ghost_recruitment/proc/is_news_to(var/ckey)
	return flashes && !(ckey in seen_by) && !ghost_roles.is_ignoring(ckey, name)

/datum/ghost_recruitment/proc/can_apply(var/mob/dead/observer/O)
	return FALSE

/datum/ghost_recruitment/proc/has_applied(var/mob/dead/observer/O)
	return FALSE

/datum/ghost_recruitment/proc/applicant_count()
	return 0

/datum/ghost_recruitment/proc/toggle_application(var/mob/dead/observer/O)
	return

// Dynamic's midround rulesets
/datum/ghost_recruitment/dynamic
	flashes = TRUE
	var/datum/dynamic_ruleset/midround/from_ghosts/ruleset

/datum/ghost_recruitment/dynamic/New(var/duration, var/datum/dynamic_ruleset/midround/from_ghosts/_ruleset)
	ruleset = _ruleset
	name = capitalize(initial(ruleset.role_category.id))
	if(ruleset.name != name)
		desc = ruleset.name
	..()

/datum/ghost_recruitment/dynamic/Destroy()
	ruleset = null
	return ..()

/datum/ghost_recruitment/dynamic/can_apply(var/mob/dead/observer/O)
	return ruleset.can_volunteer(O)

/datum/ghost_recruitment/dynamic/has_applied(var/mob/dead/observer/O)
	return (O in ruleset.applicants)

/datum/ghost_recruitment/dynamic/applicant_count()
	return ruleset.applicants.len

/datum/ghost_recruitment/dynamic/toggle_application(var/mob/dead/observer/O)
	ruleset.volunteer(O)

// Strike teams and ERTs
/datum/ghost_recruitment/striketeam
	flashes = TRUE
	var/datum/striketeam/team

/datum/ghost_recruitment/striketeam/New(var/duration, var/datum/striketeam/_team)
	team = _team
	name = team.striketeam_name
	desc = "[team.faction_name]: [team.mission]"
	..()

/datum/ghost_recruitment/striketeam/Destroy()
	team = null
	return ..()

/datum/ghost_recruitment/striketeam/can_apply(var/mob/dead/observer/O)
	return !jobban_isbanned(O, ROLE_STRIKE)

/datum/ghost_recruitment/striketeam/has_applied(var/mob/dead/observer/O)
	return (O.key in team.applicants)

/datum/ghost_recruitment/striketeam/applicant_count()
	return team.applicants.len

/datum/ghost_recruitment/striketeam/toggle_application(var/mob/dead/observer/O)
	team.volunteer(O)

// Everything that uses /datum/recruiter: posibrains, borer and grue eggs, wizard apprentices, golems...
/datum/ghost_recruitment/recruiter
	var/datum/recruiter/recruiter

/datum/ghost_recruitment/recruiter/New(var/duration, var/datum/recruiter/_recruiter)
	recruiter = _recruiter
	name = capitalize(recruiter.display_name)
	..()

/datum/ghost_recruitment/recruiter/Destroy()
	recruiter = null
	return ..()

/datum/ghost_recruitment/recruiter/can_apply(var/mob/dead/observer/O)
	return recruiter.check_observer(O)

/datum/ghost_recruitment/recruiter/has_applied(var/mob/dead/observer/O)
	return (O in recruiter.currently_querying)

/datum/ghost_recruitment/recruiter/applicant_count()
	return recruiter.currently_querying.len

/datum/ghost_recruitment/recruiter/toggle_application(var/mob/dead/observer/O)
	recruiter.volunteer(O)

// Dionae and other plants that need a player
/datum/ghost_recruitment/seed
	var/datum/seed/seed

/datum/ghost_recruitment/seed/New(var/duration, var/datum/seed/_seed)
	seed = _seed
	name = capitalize(seed.display_name)
	desc = "Someone is harvesting it."
	..()

/datum/ghost_recruitment/seed/Destroy()
	seed = null
	return ..()

/datum/ghost_recruitment/seed/can_apply(var/mob/dead/observer/O)
	return seed.check_observer(O)

/datum/ghost_recruitment/seed/has_applied(var/mob/dead/observer/O)
	return (O in seed.currently_querying)

/datum/ghost_recruitment/seed/applicant_count()
	return seed.currently_querying.len

/datum/ghost_recruitment/seed/toggle_application(var/mob/dead/observer/O)
	seed.volunteer(O)

// Alien embryos. They burst out when they're ready, so there is no closing time to show.
/datum/ghost_recruitment/alien_embryo
	name = "Alien larva"
	var/obj/item/alien_embryo/embryo

/datum/ghost_recruitment/alien_embryo/New(var/duration, var/obj/item/alien_embryo/_embryo)
	embryo = _embryo
	desc = "Growing inside [embryo.affected_mob]."
	..()

/datum/ghost_recruitment/alien_embryo/Destroy()
	embryo = null
	return ..()

/datum/ghost_recruitment/alien_embryo/can_apply(var/mob/dead/observer/O)
	return embryo.check_observer(O)

/datum/ghost_recruitment/alien_embryo/has_applied(var/mob/dead/observer/O)
	return (O in embryo.ghost_volunteers)

/datum/ghost_recruitment/alien_embryo/applicant_count()
	return embryo.ghost_volunteers.len

/datum/ghost_recruitment/alien_embryo/toggle_application(var/mob/dead/observer/O)
	embryo.volunteer(O)

// Soul blades planted on a cult altar, for dead cultists only
/datum/ghost_recruitment/soulblade
	name = "Soul Blade shade"
	desc = "A Soul Blade planted on an altar lets you return as its shade."
	first_come = TRUE
	var/obj/structure/cult/altar/altar

/datum/ghost_recruitment/soulblade/New(var/duration, var/obj/structure/cult/altar/_altar)
	altar = _altar
	..()

/datum/ghost_recruitment/soulblade/Destroy()
	altar = null
	return ..()

/datum/ghost_recruitment/soulblade/is_open()
	var/obj/item/weapon/melee/soulblade/blade = locate() in altar
	return blade && !blade.shade

/datum/ghost_recruitment/soulblade/can_apply(var/mob/dead/observer/O)
	return altar.can_become_shade(O)

/datum/ghost_recruitment/soulblade/toggle_application(var/mob/dead/observer/O)
	altar.become_shade(O)
