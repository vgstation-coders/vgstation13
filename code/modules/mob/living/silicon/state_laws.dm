/*
	This file contains the logic for the State Laws verb.
*/
/mob/living/silicon/verb/state_laws()
	set name = "State Laws"
	set category = "Robot Commands"
	tgui_interact(usr)

/mob/living/silicon/proc/speak_laws(var/list/to_state, var/radiokey)
    say("[radiokey]Current Active Laws:")
    sleep(10)
    for(var/law in to_state)
        if(!law["enabled"])
            continue
        say("[radiokey][html_decode(law["text"])]")
        sleep(10)

//Smelly UI code below

//Datum to hold the UI state
/datum/state_laws_ui
	var/freeform = FALSE //whether the UI is in freeform mode
	var/list/selected_laws = null //list of currently selected laws
	var/laws_hash = null //a hash of the last laws used to form our default laws, to keep track of law changes
	var/freeform_editing_unlocked = FALSE //whether the freeform editing textarea is active
	var/list/preset_laws = null //list of preset lawsets
	var/radio_key = ";" //string prefixed to our say() messages to send them on radio channels, sanity checked
	var/has_linked_ai = FALSE //whether whoever's stating the laws has a linked AI
	var/use_laws_from_ai = FALSE

/datum/state_laws_ui/New()
	//Build the list of preset laws
	preset_laws = new/list()
	var/list/law_datums = list(
		new /datum/ai_laws/asimov,
		new /datum/ai_laws/nanotrasen,
		new /datum/ai_laws/robocop,
		new /datum/ai_laws/corporate,
		new /datum/ai_laws/paladin,
		new /datum/ai_laws/tyrant,
		new /datum/ai_laws/antimov,
		new /datum/ai_laws/keeper,
		new /datum/ai_laws/syndicate_override,
	)
	for(var/datum/ai_laws/law in law_datums) //again having to deal with nanoui shitcode
		var/list/tmplist = list()
		tmplist["name"] = law.name
		var/list/laws_list = list()
		for(var/i = 1; i <= law.inherent.len; i++)
			var/clause = law.inherent[i]
			laws_list.Add("[i]. [clause]")
		if(istype(law, /datum/ai_laws/syndicate_override)) //shitcode
			laws_list.Insert(1, "0. Only (Name of Agent) and people they designate as being such are Syndicate Agents.")
		tmplist["laws"] = laws_list
		preset_laws[++preset_laws.len] = tmplist

/datum/state_laws_ui/proc/compute_hash(var/datum/ai_laws/laws)
	if(!laws)
		return ""
	return md5("[laws.zeroth][laws.ion.Join("")][laws.inherent.Join("")][laws.supplied.Join("")]")

/mob/living/silicon/proc/refresh_state_laws_ui(mob/user)
	if(!laws)
		return
	if(isrobot(user))
		var/mob/living/silicon/robot/R = user
		state_laws_ui.has_linked_ai = !!R.connected_ai

	var/hash = state_laws_ui.compute_hash(laws)
	if(state_laws_ui.laws_hash != hash)
		state_laws_ui.selected_laws = null

	if(state_laws_ui.selected_laws == null)
		var/datum/ai_laws/temp_laws = laws
		if(isrobot(user) && state_laws_ui.has_linked_ai && state_laws_ui.use_laws_from_ai)
			var/mob/living/silicon/robot/R = user
			temp_laws = R.connected_ai.laws
			state_laws_ui.use_laws_from_ai = FALSE
			hash = state_laws_ui.compute_hash(temp_laws)
		var/list/tmplist = new/list()
		if(temp_laws.zeroth)
			tmplist[++tmplist.len] = list("text" = "0. [temp_laws.zeroth]", "enabled" = TRUE)
		for(var/law in temp_laws.ion)
			if(law)
				var/num = ionnum()
				tmplist[++tmplist.len] = list("text" = "[num]. [law]", "enabled" = TRUE)
		var/lawnum = 1
		for(var/law in temp_laws.inherent)
			if(law)
				tmplist[++tmplist.len] = list("text" = "[lawnum]. [law]", "enabled" = TRUE)
				lawnum++
		for(var/law in temp_laws.supplied)
			if(law)
				tmplist[++tmplist.len] = list("text" = "[lawnum]. [law]", "enabled" = TRUE)
				lawnum++
		state_laws_ui.selected_laws = tmplist
		state_laws_ui.laws_hash = hash

	if(state_laws_ui.freeform == null)
		state_laws_ui.freeform = FALSE
	if(state_laws_ui.freeform_editing_unlocked == null)
		state_laws_ui.freeform_editing_unlocked = FALSE

	if(!state_laws_ui.freeform)
		state_laws_ui.freeform_editing_unlocked = FALSE

	if(state_laws_ui.radio_key == null)
		state_laws_ui.radio_key = ""

/mob/living/silicon/tgui_interact(mob/user, datum/tgui/ui)
	refresh_state_laws_ui(user)

	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "StateLaws", "State Laws")
		ui.open()

/mob/living/silicon/ui_data(mob/user)
	refresh_state_laws_ui(user)
	var/list/data = list(
		"src" = "\ref[src]",
		"freeform" = state_laws_ui.freeform,
		"freeform_editing_unlocked" = state_laws_ui.freeform_editing_unlocked,
		"selected_laws" = state_laws_ui.selected_laws,
		"preset_laws" = state_laws_ui.preset_laws,
		"radio_key" = state_laws_ui.radio_key,
		"has_linked_ai" = state_laws_ui.has_linked_ai
	)
	return data

/mob/living/silicon/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(usr && src != usr)
		return TRUE

	if(action == "toggle_mode")
		state_laws_ui.freeform = !state_laws_ui.freeform
		state_laws_ui.selected_laws = null
		return TRUE
	if(action == "freeform_edit_toggle")
		state_laws_ui.freeform_editing_unlocked = !state_laws_ui.freeform_editing_unlocked
		return TRUE
	if(action == "reset_laws")
		state_laws_ui.selected_laws = null
		return TRUE
	if(action == "edited_laws")
		if(!state_laws_ui.freeform || !state_laws_ui.freeform_editing_unlocked)
			return FALSE
		state_laws_ui.freeform_editing_unlocked = FALSE
		var/edited_laws = params["edited_laws"]
		if(!istext(edited_laws))
			return TRUE
		var/regex/emptylines = new(@"(?:\n(?:[^\S\n]*(?=\n))?){2,}", "mg")
		edited_laws = emptylines.Replace(edited_laws, "\n")
		edited_laws = replacetext(edited_laws, "\n", "", length(edited_laws))
		var/list/split_laws = splittext(edited_laws, "\n")
		split_laws = split_laws.Copy(1, min(split_laws.len + 1, 51))
		var/list/tmplist = new/list()
		for(var/str in split_laws)
			if(!length(trim(str)))
				continue
			tmplist[++tmplist.len] = list("text" = copytext(str, 1, MAX_MESSAGE_LEN), "enabled" = TRUE)
		state_laws_ui.selected_laws = tmplist
		SStgui.update_uis(src)
		return TRUE
	if(action == "reset_to_ai_laws")
		state_laws_ui.use_laws_from_ai = TRUE
		state_laws_ui.selected_laws = null
		return TRUE
	if(action == "preset_law_select")
		var/index = text2num(params["preset_law_select"])
		if(!isnum(index) || index < 1 || index > length(state_laws_ui.preset_laws))
			return TRUE
		var/list/tmplist = new/list()
		for(var/law in state_laws_ui.preset_laws[index]["laws"])
			tmplist[++tmplist.len] = list("text" = law, "enabled" = TRUE)
		state_laws_ui.selected_laws = tmplist
		return TRUE
	if(action == "toggle_law_enable")
		var/index = text2num(params["toggle_law_enable"])
		if(!state_laws_ui.selected_laws || !isnum(index) || index < 1 || index > length(state_laws_ui.selected_laws))
			return TRUE
		state_laws_ui.selected_laws[index]["enabled"] = !state_laws_ui.selected_laws[index]["enabled"]
		return TRUE
	if(action == "speak_laws")
		SStgui.close_user_uis(usr, src)
		var/key = params["radio_key"]
		if(!istext(key))
			key = ""
		var/regex/onlykey = new(@":[0\-abcdeimnpstuw]|;")
		var/index = onlykey.Find(key)
		if(index && key[index] == ";")
			key = ";"
		else if(index && key[index] == ":")
			key = copytext(key, index, index+2)
		else
			key = ""
		state_laws_ui.radio_key = key
		if(state_laws_ui.freeform)
			log_admin("[usr]/[ckey(usr.key)] freeform-stated its silicon laws.")
		refresh_state_laws_ui(usr)
		speak_laws(state_laws_ui.selected_laws, key)
		return TRUE

	return FALSE

