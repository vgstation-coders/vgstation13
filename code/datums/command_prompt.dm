// Who answers for the ship's captain, highest first. With none of them playing, the first player who readied up in
// the lobby does, else the first who joined late (see ready_order).
var/global/list/ship_command_order = list(
	/datum/job/captain,
	/datum/job/hop, // The First Mate on the Odyssey
	/datum/job/chief_engineer,
	/datum/job/rd,
)

// Returns the acting captain among candidates: the first of them in command_order (job types, highest first), else
// the one who signed on first (ready_order). Only living crew count. Null if nobody qualifies.
/proc/get_acting_captain(list/mob/candidates, list/command_order = ship_command_order)
	var/list/mob/crew = list()
	for(var/mob/M in candidates)
		if(can_act_as_captain(M))
			crew += M
	for(var/job_type in command_order)
		for(var/mob/M in crew)
			if(istype(job_master?.GetJob(M.mind.assigned_role), job_type))
				return M
	for(var/ready_ckey in ready_order)
		for(var/mob/M in crew)
			if(ckey(M.mind.key) == ready_ckey)
				return M

// Can M answer for the ship? Living crew only: no ghosts, nobody who came from off-station ("MODE" roles), and
// nobody whose job keeps them off the crew manifest, such as traders.
/proc/can_act_as_captain(mob/M)
	if(QDELETED(M) || M.stat == DEAD || !M.mind)
		return FALSE
	if(!ishuman(M) && !issilicon(M))
		return FALSE
	if(!M.mind.assigned_role || M.mind.assigned_role == "MODE")
		return FALSE
	var/datum/job/J = job_master?.GetJob(M.mind.assigned_role)
	return !J?.no_crew_manifest

// A decision that belongs to whoever commands the ship, such as its name. It waits as a HUD alert on the acting
// captain until it's answered or closed, and changes hands with the command: a captain who joins late takes it
// over, and a dead or disconnected one hands it down. Subtypes set the alert's name and desc, and ask the question
// in ask().
/datum/command_prompt
	var/name = "Command decision" // The alert's title
	var/desc = "Click to decide." // The alert's tooltip
	var/list/command_order // Job types that can hold it, highest first. Null: ship_command_order.
	var/refresh_delay = 5 SECONDS // How often it checks who should hold it
	var/category // The alert's category, unique to this prompt
	var/mob/holder // Who has the alert
	var/mob/asking // Who has the question open
	var/started = FALSE
	var/closed = FALSE

/datum/command_prompt/New()
	..()
	category = "command_prompt_\ref[src]"
	if(!command_order)
		command_order = ship_command_order

/datum/command_prompt/Destroy()
	close()
	..()

// Gives the alert to the acting captain, and keeps it with whoever that is until the prompt is closed.
/datum/command_prompt/proc/start()
	set waitfor = FALSE
	if(started || closed)
		return
	started = TRUE
	while(!closed)
		refresh()
		sleep(refresh_delay)

// Moves the alert to whoever should hold it now.
/datum/command_prompt/proc/refresh()
	if(closed)
		return
	var/mob/new_holder = find_holder()
	if(new_holder != holder || (holder && !holder.alerts[category])) // An alert cleared from under us comes back
		hand_to(new_holder)

/datum/command_prompt/proc/find_holder()
	return get_acting_captain(get_candidates(), command_order)

// Everyone who could hold the prompt: the mobs of connected players.
/datum/command_prompt/proc/get_candidates()
	. = list()
	for(var/client/C in clients)
		if(C.mob)
			. += C.mob

/datum/command_prompt/proc/hand_to(mob/new_holder)
	var/mob/old_holder = holder
	holder = new_holder
	if(!QDELETED(old_holder))
		old_holder.clear_alert(category)
	if(!new_holder)
		return
	var/obj/abstract/screen/alert/command_prompt/alert = new_holder.throw_alert(category, /obj/abstract/screen/alert/command_prompt)
	if(!alert)
		return
	alert.prompt = src
	alert.name = name
	alert.desc = desc
	if(new_holder != old_holder)
		to_chat(new_holder, "<span class='notice'>[handed_message()]</span>")
		log_game("[name]: prompt handed to [key_name(new_holder)].")

// What a new holder is told.
/datum/command_prompt/proc/handed_message()
	return "[name]: click the alert."

/datum/command_prompt/proc/clicked(mob/user)
	set waitfor = FALSE
	if(closed || user != holder || asking == user)
		return
	asking = user
	var/answered = ask(user)
	if(asking == user)
		asking = null
	if(answered)
		close()

// Asks user the question. Returns TRUE once it's answered, which closes the prompt. Whatever user is asked, check
// still_holding() once they reply: the prompt may have moved on or closed while they thought about it.
/datum/command_prompt/proc/ask(mob/user)
	return TRUE

/datum/command_prompt/proc/still_holding(mob/user)
	return !closed && user == holder

// Takes the alert away for good.
/datum/command_prompt/proc/close()
	if(closed)
		return
	closed = TRUE
	asking = null
	hand_to(null)

/obj/abstract/screen/alert/command_prompt
	icon_state = "text"
	emph = TRUE
	var/datum/command_prompt/prompt

/obj/abstract/screen/alert/command_prompt/Destroy()
	prompt = null
	..()

/obj/abstract/screen/alert/command_prompt/Click(location, control, params)
	if(params2list(params)["shift"])
		return ..()
	prompt?.clicked(usr)
