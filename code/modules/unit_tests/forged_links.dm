// Sends every link of every /obj window as someone who couldn't have the window open: a player can send any link at
// any time, so Topic() has to check them itself. .github/workflows/security.yml runs this every night, alone.
//
// Run python3 tools/ci/list_links.py first: it lists the links. Each goes to a new object, so this only sees what an
// object does right after it is made. Where even a healthy person beside the object changes nothing, a hole can't be seen
// either: those types are logged as NOT COVERED. Nor does it cover tgui windows, which use ui_act().

#define FORGED_LINKS_FILE "data/links.lk"

/datum/unit_test/forged_links
	nightly = TRUE
	/// Vars that only say who has the window open and at which page, and a glow that is made when first shown.
	var/list/ignored_vars = list("in_use", "_using", "screen", "curr_page", "viewing_channel", "moody_light")

/datum/unit_test/forged_links/start()
	TEST_ASSERT(fexists(FORGED_LINKS_FILE), "Run python3 tools/ci/list_links.py first.")
	var/list/table = json_decode(file2text(FORGED_LINKS_FILE))
	var/types = 0
	var/list/not_covered = list()
	for(var/type_name in table)
		var/path = text2path(type_name)
		if(!path) // In a file that isn't compiled
			continue
		types++
		var/list/senders = list(
			"out of reach" = new /mob/living/carbon/human(get_test_turf(0, 5)),
			"dead" = new /mob/living/carbon/human(run_loc_bottom_left),
			"unconscious" = new /mob/living/carbon/human(run_loc_bottom_left),
			"a ghost" = new /mob/dead/observer(run_loc_bottom_left),
		)
		var/mob/living/dead = senders["dead"]
		dead.stat = DEAD
		var/mob/living/unconscious = senders["unconscious"]
		unconscious.stat = UNCONSCIOUS
		unconscious.SetParalysis(100)
		var/list/worked_for = list()
		var/list/changed = list()
		for(var/who in senders)
			for(var/link in table[type_name])
				var/list/changed_now = send(path, senders[who], link)
				if(length(changed_now))
					worked_for |= who
					changed |= changed_now
			qdel(senders[who])
		if(length(worked_for))
			TEST_FAIL("[path]: a link worked for someone who is [english_list(worked_for)]. It changed: [english_list(changed)].")
		else if(!works_when_allowed(path, table[type_name]))
			not_covered += path
		clear_turf()
	world.log << "NOT COVERED: [length(not_covered)] of [types] types may have holes this test can't see: [jointext(not_covered, ", ")]"

/// Whether any of the links changes something for a healthy person beside the object.
/datum/unit_test/forged_links/proc/works_when_allowed(path, list/links)
	for(var/link in links)
		var/mob/living/carbon/human/healthy = new(run_loc_bottom_left) // A new one each time, as a link may hurt or move them
		var/list/changed = send(path, healthy, link)
		qdel(healthy)
		clear_turf()
		if(length(changed))
			return TRUE
	return FALSE

/datum/unit_test/forged_links/proc/clear_turf()
	for(var/atom/movable/leftover in run_loc_bottom_left)
		if(!is_test_area_fixture(leftover))
			qdel(leftover)

/// Returns the names of the vars the link changed.
/datum/unit_test/forged_links/proc/send(path, mob/sender, link)
	. = list()
	var/obj/target = new path(run_loc_bottom_left)
	if(QDELETED(target))
		return
	press(target, sender, "unit_test=1") // Some vars are only filled in on the first link
	var/list/before = read_vars(target)
	var/list/nearby = run_loc_bottom_left.contents.Copy()
	press(target, sender, link)
	if(QDELETED(target))
		return list("deleted")
	var/list/after = read_vars(target)
	for(var/name in before)
		if(before[name] != after[name])
			. += name
	for(var/atom/movable/made in run_loc_bottom_left.contents - nearby)
		. += "made \a [made]"
		qdel(made)
	qdel(target)

/datum/unit_test/forged_links/proc/press(obj/target, mob/sender, link)
	usr = sender
	// An object made alone may miss what its Topic() needs. A runtime changes nothing, so it's not what we look for.
	try
		target.Topic(link, params2list(link))
	catch
	usr = null

/datum/unit_test/forged_links/proc/read_vars(obj/target)
	. = list()
	for(var/name in target.vars - ignored_vars)
		if(name != "vars" && !findtext(name, "fingerprints"))
			.[name] = read_value(target.vars[name])

/datum/unit_test/forged_links/proc/read_value(value, inside_list = FALSE)
	if(istype(value, /matrix)) // A new one each time it is read
		return json_encode(value)
	if(!islist(value))
		return ref_or_text(value)
	var/list/values = value
	if(inside_list)
		return "list of [length(values)]"
	. = list()
	for(var/i in 1 to min(length(values), 50))
		var/key = values[i]
		. += ref_or_text(key)
		if(istext(key))
			. += read_value(values[key], inside_list = TRUE)
	return "[length(values)]: [jointext(., ",")]"

/datum/unit_test/forged_links/proc/ref_or_text(value)
	return isdatum(value) ? "\ref[value]" : "[value]"

#undef FORGED_LINKS_FILE
