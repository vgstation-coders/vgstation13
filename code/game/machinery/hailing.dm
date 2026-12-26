// Hailing: calls between ships' bridges that don't go through telecomms.
//
// A hailing console and a hailing pad belong to the shuttle they stand on. Hailing a ship rings every free hailing
// console aboard it, and alerts the PDAs whose cartridges have Hail Alerts for that ship (PDA/cart/hailing.dm).
// Once a console answers, each pad projects the other end's caller: whoever placed the hail, and whoever answered it.
// The hologram stands on its pad, facing the pad's dir. It repeats what its caller says while the caller is in view
// of their own pad. A pad carries one hail at a time, however many consoles share it.

#define HAIL_RING_TIME (60 SECONDS)
#define HAIL_RING_INTERVAL (6 SECONDS)
/// How long a connected hail lasts with neither caller in view of their pad
#define HAIL_ABANDON_TIME (60 SECONDS)
/// How long a console waits between placing hails. The same as an AI holopad's requests.
#define HAIL_COOLDOWN (20 SECONDS)
#define HAIL_MISSED_LOG_LENGTH 5

#define HAIL_RINGING 1
#define HAIL_CONNECTED 2
#define HAIL_ENDED 3

var/list/obj/machinery/computer/hailing/hailing_consoles = list()
var/list/obj/machinery/hologram/hailing_pad/hailing_pads = list()
var/list/obj/item/weapon/cartridge/hail_cartridges = list()

/// The shuttle an area belongs to, if any
/proc/hail_shuttle_for_area(area/A)
	if(!A)
		return null
	for(var/datum/shuttle/S in shuttles)
		if(S.has_area(A))
			return S
	return null

/// What hailing consoles and PDAs call a ship: the ship's name this round, its name on the chart, or the shuttle's name
/proc/hail_ship_name(datum/shuttle/S)
	if(!S)
		return "unknown vessel"
	if(S == map.ship_shuttle)
		return map.get_ship_name()
	if(S.overmap_ship)
		return S.overmap_ship.name
	return capitalize(S.name)

/// The hail a ship's consoles are on, if any
/proc/hail_for_ship(datum/shuttle/S)
	for(var/obj/machinery/computer/hailing/C in hailing_consoles)
		if(C.current_hail && C.get_ship() == S)
			return C.current_hail
	return null

/// Alerts every PDA whose Hail Alerts follow this ship. Returns how many PDAs it alerted.
/proc/hail_alert_pdas(datum/shuttle/S, message)
	. = 0
	if(!S)
		return
	for(var/obj/item/weapon/cartridge/C in hail_cartridges)
		var/obj/item/device/pda/P = C.loc
		if(!istype(P) || P.cartridge != C || C.get_hail_shuttle() != S)
			continue
		.++
		var/datum/pda_app/messenger/M = locate(/datum/pda_app/messenger) in P.applications
		if(!M || !M.silent)
			playsound(P, 'sound/machines/twobeep.ogg', 50, 1)
			for(var/mob/O in hearers(3, get_turf(P)))
				O.show_message("[bicon(P)] *[M ? M.ttone : "beep"]*")
		var/mob/living/L = get_holder_of_type(P, /mob/living)
		if(L)
			to_chat(L, "[bicon(P)] <span class='info'><b>[message]</b></span>")

//////////////////////////////
// The call
//////////////////////////////

/datum/hail
	var/state = HAIL_RINGING
	var/started = 0
	var/next_ring = 0
	/// When either caller was last in view of their own pad, once connected
	var/last_attended = 0
	var/datum/shuttle/caller_ship
	var/datum/shuttle/target_ship
	var/obj/machinery/computer/hailing/caller_console
	var/obj/machinery/computer/hailing/answer_console
	var/obj/machinery/hologram/hailing_pad/caller_pad
	var/obj/machinery/hologram/hailing_pad/answer_pad
	/// Who placed the hail. The target's pad projects them.
	var/mob/living/caller_mob
	/// Who answered it. The caller's pad projects them.
	var/mob/living/answer_mob
	/// The target's consoles that are still ringing
	var/list/obj/machinery/computer/hailing/ringing = list()
	/// How many PDAs the hail alerted when it started
	var/pdas_alerted = 0
	/// Set while a line is being repeated, so nothing a hologram says is sent back
	var/relaying = FALSE

/datum/hail/New(obj/machinery/computer/hailing/from, mob/living/user, datum/shuttle/target)
	caller_console = from
	caller_mob = user
	caller_ship = from.get_ship()
	target_ship = target

/// Rings the target ship's free consoles. Returns FALSE, and rings nothing, if the caller's console or pad is busy, or
/// if none of the target's can take the hail. The target then gets a missed hail.
/datum/hail/proc/start()
	if(!caller_console.can_take_hail())
		return FALSE
	for(var/obj/machinery/computer/hailing/C in hailing_consoles)
		if(C.get_ship() == target_ship && C.can_take_hail())
			ringing += C
	if(!ringing.len)
		log_missed()
		return FALSE
	started = world.time
	caller_console.current_hail = src
	for(var/obj/machinery/computer/hailing/C in ringing)
		C.current_hail = src
		C.visible_message("<span class='notice'>\The [C] chimes: incoming hail from the [hail_ship_name(caller_ship)].</span>")
	ring()
	pdas_alerted = hail_alert_pdas(target_ship, "Incoming hail from the [hail_ship_name(caller_ship)]. Answer it at the hailing console.")
	log_game("[key_name(caller_mob)] hailed the [hail_ship_name(target_ship)] from the [hail_ship_name(caller_ship)].")
	update_consoles()
	return TRUE

/datum/hail/proc/ring()
	next_ring = world.time + HAIL_RING_INTERVAL
	for(var/obj/machinery/computer/hailing/C in ringing)
		playsound(C, 'sound/machines/chime.ogg', 50, 1)

/// Connects the hail. Each pad then projects the other end's caller.
/datum/hail/proc/answer(obj/machinery/computer/hailing/C, mob/living/user)
	if(state != HAIL_RINGING || !(C in ringing))
		return FALSE
	if(user == caller_mob) // One person on both pads would repeat their own lines back and forth
		return FALSE
	var/obj/machinery/hologram/hailing_pad/far_pad = caller_console.get_pad()
	var/obj/machinery/hologram/hailing_pad/near_pad = C.get_pad()
	if(!far_pad?.is_operational() || !near_pad?.is_operational())
		return FALSE
	if(far_pad.current_hail || near_pad.current_hail) // Already projecting another hail
		return FALSE
	state = HAIL_CONNECTED
	last_attended = world.time
	answer_console = C
	answer_mob = user
	ringing -= C
	for(var/obj/machinery/computer/hailing/other in ringing)
		other.current_hail = null
	ringing.Cut()
	caller_pad = far_pad
	answer_pad = near_pad
	caller_pad.project(src, answer_mob)
	answer_pad.project(src, caller_mob)
	caller_console.visible_message("<span class='notice'>\The [caller_console] chimes: the [hail_ship_name(target_ship)] answered the hail.</span>")
	log_game("[key_name(answer_mob)] answered the [hail_ship_name(caller_ship)]'s hail aboard the [hail_ship_name(target_ship)].")
	update_consoles()
	return TRUE

/datum/hail/proc/decline(obj/machinery/computer/hailing/C)
	if(state != HAIL_RINGING || !(C in ringing))
		return FALSE
	caller_console.visible_message("<span class='warning'>\The [caller_console] buzzes: the [hail_ship_name(target_ship)] declined the hail.</span>")
	end()
	return TRUE

/// Logs the hail as missed on every console aboard the target ship, and alerts the ship's PDAs
/datum/hail/proc/log_missed()
	for(var/obj/machinery/computer/hailing/C in hailing_consoles)
		if(C.get_ship() == target_ship)
			C.log_missed(caller_ship)
	hail_alert_pdas(target_ship, "Missed hail from the [hail_ship_name(caller_ship)].")

/// Ends the hail. A missed hail goes in the target consoles' logs and alerts the target's PDAs again.
/datum/hail/proc/end(missed = FALSE)
	if(state == HAIL_ENDED)
		return
	var/was_connected = (state == HAIL_CONNECTED)
	state = HAIL_ENDED
	if(caller_pad)
		caller_pad.clear_holo()
	if(answer_pad)
		answer_pad.clear_holo()
	for(var/obj/machinery/computer/hailing/C in ringing)
		C.current_hail = null
	if(missed)
		log_missed()
		caller_console?.visible_message("<span class='warning'>\The [caller_console] buzzes: nobody aboard the [hail_ship_name(target_ship)] answered.</span>")
	else if(was_connected)
		for(var/obj/machinery/computer/hailing/C in list(caller_console, answer_console))
			C.visible_message("<span class='notice'>\The [C] chimes: the hail has ended.</span>")
		log_game("The hail between the [hail_ship_name(caller_ship)] and the [hail_ship_name(target_ship)] ended.")
	if(caller_console?.current_hail == src)
		caller_console.current_hail = null
	if(answer_console?.current_hail == src)
		answer_console.current_hail = null
	update_consoles()
	ringing.Cut()
	caller_console = null
	answer_console = null
	caller_pad = null
	answer_pad = null
	caller_mob = null
	answer_mob = null

/// Called by the caller's console every machinery tick
/datum/hail/proc/tick()
	switch(state)
		if(HAIL_RINGING)
			if(!caller_console.can_hail() || QDELETED(caller_mob))
				drop_console(caller_console)
				return
			for(var/obj/machinery/computer/hailing/C in ringing.Copy())
				if(!C.can_hail())
					drop_console(C)
			if(state == HAIL_ENDED)
				return
			if(world.time >= started + HAIL_RING_TIME)
				end(missed = TRUE)
			else if(world.time >= next_ring)
				ring()
		if(HAIL_CONNECTED)
			if(!caller_console.can_hail() || !answer_console.can_hail() || QDELETED(caller_mob) || QDELETED(answer_mob) \
				|| QDELETED(caller_pad) || QDELETED(answer_pad) || !caller_pad.is_operational() || !answer_pad.is_operational())
				end()
				return
			if(caller_pad.can_hear_mob(caller_mob) || answer_pad.can_hear_mob(answer_mob))
				last_attended = world.time
			else if(world.time >= last_attended + HAIL_ABANDON_TIME)
				end()
				return
			caller_pad.refresh_projection()
			answer_pad.refresh_projection()

/// A console of this hail can't carry it any more: it or its pad broke, lost power, was EMPed or is going away.
/// A ringing hail goes on while any of the target's other consoles still ring, and is missed once none do.
/datum/hail/proc/drop_console(obj/machinery/computer/hailing/C)
	if(state == HAIL_RINGING)
		if(C != caller_console)
			ringing -= C
			C.current_hail = null
			if(!ringing.len)
				end(missed = TRUE)
			return
		caller_console.visible_message("<span class='warning'>\The [caller_console] buzzes: the hail dropped.</span>")
	end()

/// A pad heard something. Its caller's own lines are repeated by the hologram at the other end.
/datum/hail/proc/relay_speech(obj/machinery/hologram/hailing_pad/from_pad, datum/speech/speech)
	if(state != HAIL_CONNECTED || relaying)
		return
	var/mob/living/speaker
	var/obj/machinery/hologram/hailing_pad/to_pad
	if(from_pad == caller_pad)
		speaker = caller_mob
		to_pad = answer_pad
	else if(from_pad == answer_pad)
		speaker = answer_mob
		to_pad = caller_pad
	else
		return
	if(!speaker || speech.speaker != speaker || !to_pad?.holo)
		return
	var/datum/speech/copy = speech.clone()
	// The hologram speaks, so runechat shows over it, but under its caller's voice
	copy.speaker = to_pad.holo
	copy.radio = to_pad.holo
	copy.name = "[speech.name] (hologram)"
	relaying = TRUE
	to_pad.holo.send_speech(copy, copy.mode == SPEECH_MODE_WHISPER ? 1 : 7)
	relaying = FALSE
	qdel(copy)

/datum/hail/proc/update_consoles()
	for(var/obj/machinery/computer/hailing/C in list(caller_console, answer_console) + ringing)
		SStgui.update_uis(C)
		C.update_icon()

//////////////////////////////
// Console
//////////////////////////////

/obj/machinery/computer/hailing
	name = "hailing console"
	desc = "Hails other ships' bridges. A hail runs pad to pad over a quantum-entangled link, so it works with telecomms down."
	icon_state = "holocontrol"
	circuit = "/obj/item/weapon/circuitboard/hailing"
	light_color = LIGHT_COLOR_CYAN
	/// Forces the ship this console calls from. Null: the shuttle it stands on.
	var/datum/shuttle/hail_shuttle
	var/datum/hail/current_hail
	/// Hails nobody answered, newest first: each is list("ship" = name, "time" = time of day)
	var/list/missed_hails = list()
	/// When this console can place its next hail
	var/next_hail = 0

/obj/machinery/computer/hailing/initialize(mapload)
	. = ..()
	hailing_consoles += src

/obj/machinery/computer/hailing/Destroy()
	current_hail?.drop_console(src)
	hailing_consoles -= src
	..()

/obj/machinery/computer/hailing/proc/get_ship()
	return hail_shuttle || hail_shuttle_for_area(get_area(src))

/// The hailing pad this console projects on: the nearest one in its own area, or else the nearest one aboard its ship
/obj/machinery/computer/hailing/proc/get_pad()
	var/datum/shuttle/S = get_ship()
	if(!S)
		return null
	var/area/A = get_area(src)
	var/obj/machinery/hologram/hailing_pad/best
	var/best_distance
	for(var/obj/machinery/hologram/hailing_pad/P in hailing_pads)
		if(P.z != z || P.get_ship() != S)
			continue
		var/distance = get_dist(src, P) + (get_area(P) == A ? 0 : 1000)
		if(!best || distance < best_distance)
			best = P
			best_distance = distance
	return best

/// Whether this console can place, take or keep a hail: working, with a working pad aboard its ship
/obj/machinery/computer/hailing/proc/can_hail()
	if(!is_operational())
		return FALSE
	var/obj/machinery/hologram/hailing_pad/P = get_pad()
	return P?.is_operational()

/// Whether this console can place or take a new hail: it can hail, and neither it nor its pad is on a hail already
/obj/machinery/computer/hailing/proc/can_take_hail()
	return !current_hail && can_hail() && !pad_in_use()

/// Whether this console's pad is on a hail, whichever console it's for
/obj/machinery/computer/hailing/proc/pad_in_use()
	var/obj/machinery/hologram/hailing_pad/P = get_pad()
	return P?.is_in_use()

/// Hails a ship for someone at this console. Returns FALSE, and tells them why, if it can't.
/obj/machinery/computer/hailing/proc/place_hail(mob/living/user, datum/shuttle/target)
	if(!can_hail())
		to_chat(user, "<span class='warning'>\The [src] has no working hailing pad aboard.</span>")
		return FALSE
	if(!can_take_hail())
		to_chat(user, "<span class='warning'>The hailing pad is already on a hail.</span>")
		return FALSE
	if(world.time < next_hail)
		to_chat(user, "<span class='warning'>\The [src] placed a hail too recently.</span>")
		return FALSE
	next_hail = world.time + HAIL_COOLDOWN
	var/datum/hail/H = new(src, user, target)
	if(!H.start())
		to_chat(user, "<span class='warning'>The [hail_ship_name(target)] isn't taking hails right now.</span>")
		return FALSE
	return TRUE

/// The other ships with a hailing console
/obj/machinery/computer/hailing/proc/hailable_ships()
	. = list()
	var/datum/shuttle/own = get_ship()
	for(var/obj/machinery/computer/hailing/C in hailing_consoles)
		var/datum/shuttle/S = C.get_ship()
		if(S && S != own)
			. |= S

/obj/machinery/computer/hailing/proc/log_missed(datum/shuttle/from)
	missed_hails.Insert(1, list(list("ship" = hail_ship_name(from), "time" = worldtime2text())))
	if(missed_hails.len > HAIL_MISSED_LOG_LENGTH)
		missed_hails.Cut(HAIL_MISSED_LOG_LENGTH + 1)

/obj/machinery/computer/hailing/process()
	if(current_hail?.caller_console == src)
		current_hail.tick()
	return ..()

/obj/machinery/computer/hailing/emp_act(severity)
	current_hail?.drop_console(src)
	..()

/obj/machinery/computer/hailing/attackby(obj/item/W, mob/user)
	var/obj/item/weapon/cartridge/C = W
	if(istype(W, /obj/item/device/pda))
		var/obj/item/device/pda/P = W
		C = P.cartridge
	if(istype(C) && C.has_hail_alerts())
		var/datum/shuttle/S = get_ship()
		if(!S)
			to_chat(user, "<span class='warning'>\The [src] isn't aboard a ship.</span>")
			return TRUE
		C.hail_shuttle = S
		playsound(src, 'sound/machines/twobeep.ogg', 30, 1)
		to_chat(user, "<span class='notice'>You swipe \the [W] across \the [src]. Its Hail Alerts now follow the [hail_ship_name(S)].</span>")
		return TRUE
	return ..()

/obj/machinery/computer/hailing/attack_hand(mob/user)
	. = ..()
	if(.)
		return
	if(!isAI(user) && !Adjacent(user))
		return
	tgui_interact(user)

/obj/machinery/computer/hailing/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "HailingConsole", name)
		ui.open()
		ui.set_autoupdate(TRUE)

/obj/machinery/computer/hailing/ui_data(mob/user)
	var/list/data = list()
	var/datum/shuttle/own = get_ship()
	data["ship"] = own ? hail_ship_name(own) : null
	data["pad"] = !!get_pad()
	data["pad_in_use"] = !current_hail && pad_in_use()
	var/list/ships = list()
	if(own)
		for(var/datum/shuttle/S in hailable_ships())
			var/available = FALSE
			for(var/obj/machinery/computer/hailing/C in hailing_consoles)
				if(C.get_ship() == S && C.can_take_hail())
					available = TRUE
					break
			ships += list(list("name" = hail_ship_name(S), "ref" = "\ref[S]", "available" = available))
	data["ships"] = ships
	data["state"] = "idle"
	var/datum/hail/H = current_hail
	if(H)
		var/outgoing = (H.caller_console == src)
		data["other"] = hail_ship_name(outgoing ? H.target_ship : H.caller_ship)
		if(H.state == HAIL_RINGING)
			data["state"] = outgoing ? "outgoing" : "incoming"
			data["person"] = outgoing ? null : H.caller_mob?.name
			data["seconds_left"] = max(0, round((H.started + HAIL_RING_TIME - world.time) / 10))
		else if(H.state == HAIL_CONNECTED)
			data["state"] = "connected"
			data["person"] = outgoing ? H.answer_mob?.name : H.caller_mob?.name
	data["missed"] = missed_hails
	return data

/obj/machinery/computer/hailing/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	switch(action)
		if("hail")
			if(current_hail || !can_place_hail(user))
				return FALSE
			var/datum/shuttle/target = locate(params["ref"])
			if(!istype(target) || !(target in hailable_ships()))
				return FALSE
			place_hail(user, target)
			return TRUE
		if("answer")
			if(!current_hail || current_hail.caller_console == src || !can_place_hail(user))
				return FALSE
			if(!current_hail.answer(src, user))
				to_chat(user, "<span class='warning'>\The [src] couldn't connect the hail.</span>")
			return TRUE
		if("decline")
			if(!current_hail || current_hail.caller_console == src)
				return FALSE
			current_hail.decline(src)
			return TRUE
		if("end")
			if(!current_hail || (current_hail.state != HAIL_CONNECTED && current_hail.caller_console != src))
				return FALSE
			current_hail.end()
			return TRUE
		if("clear_missed")
			missed_hails.Cut()
			return TRUE

/// The pad projects whoever placed or answered the hail, so it has to be someone standing at the console
/obj/machinery/computer/hailing/proc/can_place_hail(mob/user)
	if(!isliving(user) || isAI(user))
		to_chat(user, "<span class='warning'>The hailing pad needs someone at the console to project.</span>")
		return FALSE
	return TRUE

/obj/item/weapon/circuitboard/hailing
	name = "Circuit board (Hailing Console)"
	desc = "A circuit board for running a computer that hails other ships."
	build_path = /obj/machinery/computer/hailing
	origin_tech = Tc_PROGRAMMING + "=2;" + Tc_MAGNETS + "=2"

//////////////////////////////
// Pad
//////////////////////////////

#define HAIL_HOLO_COLOR "#7DB4E1"

/obj/machinery/hologram/hailing_pad
	name = "hailing pad"
	desc = "A floor-mounted projector for ship-to-ship hails. It shows whoever is on the other end of the call."
	icon_state = "holopad0"
	flags = HEAR
	plane = ABOVE_TURF_PLANE
	layer = ABOVE_TILE_LAYER
	machine_flags = SCREWTOGGLE | CROWDESTROY
	/// Forces the ship this pad belongs to. Null: the shuttle it stands on.
	var/datum/shuttle/hail_shuttle
	var/datum/hail/current_hail
	/// Who the hologram shows
	var/mob/living/projected
	/// The appearance the hologram was last copied from
	var/projected_appearance

/obj/machinery/hologram/hailing_pad/initialize(mapload)
	. = ..()
	hailing_pads += src
	component_parts = newlist(
		/obj/item/weapon/circuitboard/hailing_pad,
		/obj/item/weapon/stock_parts/console_screen,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/micro_laser
	)

/obj/machinery/hologram/hailing_pad/Destroy()
	current_hail?.end()
	clear_holo()
	hailing_pads -= src
	..()

/obj/machinery/hologram/hailing_pad/proc/get_ship()
	return hail_shuttle || hail_shuttle_for_area(get_area(src))

/// Whether this pad is projecting a hail, or a console that uses it is on one that hasn't reached the pad yet
/obj/machinery/hologram/hailing_pad/proc/is_in_use()
	if(current_hail)
		return TRUE
	for(var/obj/machinery/computer/hailing/C in hailing_consoles)
		if(C.current_hail && C.get_pad() == src)
			return TRUE
	return FALSE

/// Whether someone is in view of this pad, so it would hear them talk
/obj/machinery/hologram/hailing_pad/proc/can_hear_mob(mob/living/M)
	return (src in get_hearers_in_view(7, M))

/obj/machinery/hologram/hailing_pad/proc/project(datum/hail/H, mob/living/M)
	current_hail = H
	projected = M
	projected_appearance = null
	if(!holo)
		holo = new /obj/effect/overlay/hologram/hail(loc)
	refresh_projection()
	icon_state = "holopad1"
	set_light(2, 0, HAIL_HOLO_COLOR)
	use_power = MACHINE_POWER_USE_ACTIVE
	visible_message("<span class='notice'>A holographic image of [M] flickers to life above \the [src].</span>")

/// Copies the caller's look again if it changed: clothes, held items, injuries
/obj/machinery/hologram/hailing_pad/proc/refresh_projection()
	var/obj/effect/overlay/hologram/hail/H = holo
	if(!istype(H) || !projected || projected.appearance == projected_appearance)
		return
	projected_appearance = projected.appearance
	H.copy_appearance(projected, dir)

/// Named like the AI holopad's, which /obj/machinery/hologram/Destroy() calls
/obj/machinery/hologram/hailing_pad/proc/clear_holo()
	current_hail = null
	projected = null
	projected_appearance = null
	icon_state = "holopad0"
	set_light(0)
	use_power = MACHINE_POWER_USE_IDLE
	if(holo)
		var/obj/effect/overlay/hologram/H = holo
		holo = null
		visible_message("<span class='notice'>The hologram above \the [src] fades away.</span>")
		animate(H, alpha = 0, time = 5)
		spawn(5)
			qdel(H)

/obj/machinery/hologram/hailing_pad/Hear(datum/speech/speech, rendered_message = "")
	// Radio traffic isn't relayed: neither what a radio plays nor the mumble of someone talking into one
	if(!current_hail || !speech.speaker || speech.frequency || ("spoken_into_radio" in speech.wrapper_classes))
		return
	current_hail.relay_speech(src, speech)

/obj/machinery/hologram/hailing_pad/emp_act(severity)
	// A ringing hail hasn't reached its pads yet, so find it through the consoles that use this one
	for(var/obj/machinery/computer/hailing/C in hailing_consoles)
		if(C.current_hail && C.get_pad() == src)
			C.current_hail.drop_console(C)
	current_hail?.end()

/obj/item/weapon/circuitboard/hailing_pad
	name = "Circuit Board (Hailing Pad)"
	desc = "A circuit board used to run a floor-mounted projector for ship-to-ship hails."
	build_path = /obj/machinery/hologram/hailing_pad
	board_type = MACHINE
	origin_tech = Tc_MAGNETS + "=2;" + Tc_PROGRAMMING + "=2"
	req_components = list(
		/obj/item/weapon/stock_parts/console_screen = 1,
		/obj/item/weapon/stock_parts/micro_laser = 3,
	)

//////////////////////////////
// Hologram
//////////////////////////////

// Tints a copied mob holo-blue: its brightness times HAIL_HOLO_COLOR, lifted a little so dark clothes still show.
var/list/hail_hologram_tint = list(
	0.22, 0.32, 0.40,
	0.43, 0.63, 0.78,
	0.08, 0.12, 0.15,
	0.02, 0.04, 0.06,
)

/obj/effect/overlay/hologram/hail
	name = "hologram"
	mouse_opacity = 1

/// Copies a mob's look, standing and facing the given way. Like a mirror's reflection (mirror_reflection.dm), every
/// overlay is moved onto the hologram's own plane, so the tint and the scanlines cover all of it.
/obj/effect/overlay/hologram/hail/proc/copy_appearance(mob/living/M, facing)
	var/mutable_appearance/MA = new(M)
	MA.name = "[M.name] (hologram)"
	MA.desc = "A flickering hologram of [M.name], projected from another ship."
	MA.plane = initial(plane)
	MA.layer = initial(layer)
	MA.dir = facing
	// Nudges like a handrail's belong to where the mob is, not to the pad. Big mobs' own centring stays.
	MA.pixel_x = initial(M.pixel_x)
	MA.pixel_y = initial(M.pixel_y)
	MA.pixel_w = initial(M.pixel_w)
	MA.pixel_z = initial(M.pixel_z)
	if(M.lying)
		MA.transform = matrix()
	MA.alpha = initial(alpha)
	MA.color = null
	MA.mouse_opacity = 1
	MA.render_target = null
	MA.appearance_flags = (MA.appearance_flags & ~KEEP_APART) | KEEP_TOGETHER | PIXEL_SCALE
	MA.overlays = mirror_flatten_planes(MA.overlays)
	MA.underlays = mirror_flatten_planes(MA.underlays)
	appearance = MA
	filters = list(
		filter(type = "color", color = hail_hologram_tint),
		filter(type = "alpha", icon = icon('icons/effects/effects.dmi', "scanline")),
	)

/obj/effect/overlay/hologram/hail/attack_hand(mob/living/user)
	user.visible_message("<span class='warning'>[user]'s hand passes straight through \the [src]!</span>", \
		"<span class='warning'>Your hand passes straight through \the [src]!</span>")

/obj/effect/overlay/hologram/hail/attackby(obj/item/W, mob/user)
	visible_message("<span class='warning'>\The [W] passes straight through \the [src]!</span>")
	return TRUE

#undef HAIL_HOLO_COLOR
