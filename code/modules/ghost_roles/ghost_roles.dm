// The Ghost Roles window: every role a ghost can take or apply for, opened from a button on the ghost's spell bar.
// Roles that can be taken at any time are /datum/ghost_role, see open_roles.dm.
// Roles that are being recruited for right now are /datum/ghost_recruitment, see recruitments.dm.
var/datum/ghost_role_controller/ghost_roles = new

/datum/ghost_role_controller
	/// type => instance of every /datum/ghost_role
	var/list/open_roles = list()
	/// Recruitments under way, oldest first
	var/list/datum/ghost_recruitment/recruitments = list()
	var/recruitments_started = 0
	/// ckey => names of the roles that player's button no longer flashes for. Lasts for the round.
	var/list/ignored_roles = list()

/datum/ghost_role_controller/New()
	..()
	for(var/role_type in subtypesof(/datum/ghost_role))
		open_roles[role_type] = new role_type

/// Why this ghost can't take that role right now, or null if they can
/datum/ghost_role_controller/proc/unavailable_reason(var/role_type, var/mob/dead/observer/O)
	var/datum/ghost_role/role = open_roles[role_type]
	return role.unavailable_reason(O)

/// Recruitments this ghost may apply for
/datum/ghost_role_controller/proc/recruitments_for(var/mob/dead/observer/O)
	. = list()
	for(var/datum/ghost_recruitment/R in recruitments)
		if(R.is_open() && R.can_apply(O))
			. += R

/// Whether this ghost's Ghost Roles button should flash
/datum/ghost_role_controller/proc/has_news_for(var/mob/dead/observer/O)
	if(!istype(O) || !O.client)
		return FALSE
	for(var/datum/ghost_recruitment/R in recruitments_for(O))
		if(R.is_news_to(O.ckey))
			return TRUE
	return FALSE

/datum/ghost_role_controller/proc/is_ignoring(var/ckey, var/role_name)
	return (role_name in ignored_roles[ckey])

/datum/ghost_role_controller/proc/toggle_ignore(var/ckey, var/role_name)
	if(!ignored_roles[ckey])
		ignored_roles[ckey] = list()
	ignored_roles[ckey] ^= role_name

/datum/ghost_role_controller/proc/update_alerts()
	for(var/mob/dead/observer/O in player_list)
		O.update_spell_alerts()

/datum/ghost_role_controller/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "GhostRoles", "Ghost Roles")
		ui.open()

/datum/ghost_role_controller/ui_state(mob/user)
	return global.observer_state

/datum/ghost_role_controller/ui_data(mob/user)
	var/list/data = list()
	var/list/recruiting = list()
	var/list/roles = list()
	data["recruiting"] = recruiting
	data["roles"] = roles
	var/mob/dead/observer/O = user
	if(!istype(O))
		return data

	var/saw_something_new = FALSE
	for(var/datum/ghost_recruitment/R in recruitments_for(O))
		if(!(O.ckey in R.seen_by))
			R.seen_by += O.ckey
			saw_something_new = TRUE
		recruiting += list(list(
			"id" = R.id,
			"name" = R.name,
			"desc" = R.desc,
			"major" = R.flashes,
			"ignored" = is_ignoring(O.ckey, R.name),
			"time_left" = isnull(R.closes_at) ? null : R.closes_at - world.time,
			"first_come" = R.first_come,
			"applicants" = R.applicant_count(),
			"applied" = R.has_applied(O),
		))
	if(saw_something_new)
		O.update_spell_alerts()

	for(var/role_type in open_roles)
		var/datum/ghost_role/role = open_roles[role_type]
		if(!role.unavailable_reason(O))
			roles += list(list(
				"id" = "[role_type]",
				"name" = role.name,
				"desc" = role.desc,
			))
	return data

/datum/ghost_role_controller/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/dead/observer/O = usr
	if(!istype(O))
		return

	switch(action)
		if("apply")
			for(var/datum/ghost_recruitment/R in recruitments_for(O))
				if(R.id == params["id"])
					R.toggle_application(O)
					return TRUE
		if("ignore")
			for(var/datum/ghost_recruitment/R in recruitments_for(O))
				if(R.id == params["id"] && R.flashes)
					toggle_ignore(O.ckey, R.name)
					return TRUE
		if("take")
			var/datum/ghost_role/role = open_roles[text2path(params["id"])]
			if(role)
				spawn() // Most roles ask for confirmation
					role.take(O)
				return TRUE
