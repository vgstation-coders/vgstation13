/* Shuttle-to-shuttle docking

A shuttle whose dockability isn't SHUTTLE_DOCKING_PROHIBITED can ask another such shuttle to let it dock alongside.
Both have to be parked in open space (a VZ_PARKING or VZ_SPACE vLevel), and on the overmap both stopped within
SHIP_DOCK_RANGE of each other (see in_docking_range()). The initiator flies into the target's vLevel and parks with one
of its dynamic ports against one of the target's, so the two airlocks meet.

Ships on the overmap that are farther apart agree on a rendezvous point first: request_rendezvous() asks the target to
meet there. Once it's accepted, both crews fly to the point, and when they're in range the initiator docks without
asking again (dock_at_rendezvous()).

A /datum/shuttle_dock_request goes through these states:
	PENDING: request_docking() found a usable pair of ports and asked the target, or request_rendezvous() asked it
		to meet. The target accepts or rejects, the initiator cancels, or the request expires after
		SDR_REQUEST_TIMEOUT.
	MEETING: a rendezvous was accepted. Both ships fly to the point. The initiator docks once they're in range, or
		either crew calls it off.
	INBOUND: begin_approach() checked everything again, placed a temporary destination port where the initiator's
		docking port will land, reserved both dynamic ports and the turfs the initiator's hull will cover,
		and sent the initiator on its way. If the target leaves while the initiator is in transit and has nowhere
		to turn back to, the request lets the target go but stays INBOUND, keeping the footprint reserved, until the
		initiator lands at the empty spot. Then it ends.
	DOCKED: the initiator arrived.
	ENDED: one of the shuttles left, or the approach was called off. The temporary port is deleted once the
		initiator is no longer on it or flying to it.

Docked shuttles don't drag each other along, unless the target's docking_link_policy() says so. When either one starts a
departure countdown, both crews are told and the doors at the dock are closed. When it actually moves, the dock is released
and the other shuttle stays where it is. A target that departs calls off any approach still under way.
*/

#if SDR_DEBUG_PORT_SELECTION
#define SDR_DEBUG(msg) message_admins("\[SDR\] " + (msg))
#else
#define SDR_DEBUG(msg)
#endif

/datum/shuttle_dock_request
	var/datum/shuttle/initiator // Flies over and docks
	var/datum/shuttle/target // Gets docked to
	var/obj/docking_port/shuttle/dynamic/pa // Dynamic port on the initiator
	var/obj/docking_port/shuttle/dynamic/pb // Dynamic port on the target
	var/obj/docking_port/destination/dock_request/dest // Temporary port the initiator's docking port docks with
	var/list/footprint // Turfs the initiator's hull and the shuttles it carries along will cover. Reserved while INBOUND, so nobody else plans to dock there.
	var/state = SDR_STATE_PENDING
	var/expires_at = 0
	var/list/rendezvous // list(x, y) on the overmap where the ships meet, for a rendezvous. Null for a request to dock now.
	var/forced = FALSE // An admin sent it: the approach starts however far apart the ships are
	var/target_left = FALSE // INBOUND only: the target left while the initiator was in transit with nowhere to turn back to, so it's only flying to the empty spot

// The temporary destination port of an accepted request
/obj/docking_port/destination/dock_request
	areaname = "docking port"

/datum/shuttle_dock_request/New(datum/shuttle/initiator, datum/shuttle/target)
	..()
	src.initiator = initiator
	src.target = target
	expires_at = world.time + SDR_REQUEST_TIMEOUT

/datum/shuttle_dock_request/proc/clear_pending()
	if(initiator.pending_request == src)
		initiator.pending_request = null
	if(target.pending_request == src)
		target.pending_request = null

// Clears the rendezvous from both shuttles
/datum/shuttle_dock_request/proc/clear_meeting()
	if(initiator.rendezvous_request == src)
		initiator.rendezvous_request = null
	if(target.rendezvous_request == src)
		target.rendezvous_request = null

/datum/shuttle_dock_request/proc/dock_location()
	var/area/A = get_area(pb)
	return A ? A.name : target.name

// The rendezvous point as the crews read it
/datum/shuttle_dock_request/proc/point_text()
	return rendezvous ? "[round(rendezvous[1], 0.1)], [round(rendezvous[2], 0.1)]" : ""

// The other shuttle in this request, from S's side
/datum/shuttle_dock_request/proc/other(datum/shuttle/S)
	RETURN_TYPE(/datum/shuttle)
	return S == initiator ? target : initiator

// Answers a pending request with yes. A rendezvous is agreed: both ships fly to the point. A request to dock now
// starts the approach (see begin_approach()).
// instant moves the initiator straight into place instead of flying it over (admins, unit tests).
// Returns SDR_OK_ACCEPTED, or the SDR_ERR_* code that made it fail.
/datum/shuttle_dock_request/proc/accept(instant = FALSE)
	if(state != SDR_STATE_PENDING)
		return SDR_ERR_FAILED
	clear_pending()
	if(rendezvous && !instant)
		return meet()
	return begin_approach(instant)

// A rendezvous was accepted. Both ships fly to the point, and once they're in range the initiator docks.
/datum/shuttle_dock_request/proc/meet()
	state = SDR_STATE_ENDED // Until it's agreed
	var/code = initiator.check_rendezvous_with(target)
	if(code)
		fail(code)
		return code
	state = SDR_STATE_MEETING
	initiator.rendezvous_request = src
	target.rendezvous_request = src
	initiator.docking_announce("[target.name] agreed to meet at [point_text()]. Dock with them once both ships are there.")
	target.docking_announce("Meeting [initiator.name] at [point_text()]. They'll dock once both ships are there.")
	return SDR_OK_ACCEPTED

// The initiator docks at the agreed rendezvous, without asking the target again. Returns SDR_OK_ACCEPTED or an SDR_ERR_* code.
// Out of range, or if the approach can't start, the rendezvous stands, to try again from there.
/datum/shuttle_dock_request/proc/dock_at_rendezvous()
	if(state != SDR_STATE_MEETING)
		return SDR_ERR_FAILED
	if(!initiator.in_docking_range(target))
		return SDR_ERR_OUT_OF_RANGE
	clear_meeting()
	. = begin_approach()
	if(state == SDR_STATE_ENDED)
		state = SDR_STATE_MEETING
		initiator.rendezvous_request = src
		target.rendezvous_request = src

// Starts the approach of an accepted request. Everything is checked again and the port pair is picked again, since
// either shuttle may have moved or been docked to since the request was made.
/datum/shuttle_dock_request/proc/begin_approach(instant = FALSE)
	state = SDR_STATE_ENDED // Until the approach is under way

	var/code = initiator.check_docking_with(target, instant)
	if(!code && !instant && !forced && !initiator.in_docking_range(target))
		code = SDR_ERR_OUT_OF_RANGE
	if(code)
		fail(code)
		return code
	var/list/errors = list(SDR_ERR_NO_COMPATIBLE_PORT)
	var/list/pair = initiator.find_dock_pair(target, errors)
	if(!pair)
		fail(errors[1])
		return errors[1]
	pa = pair[1]
	pb = pair[2]
	footprint = pair[3]
	dest = initiator.create_dock_destination(src, pair[4])
	if(!dest)
		fail(SDR_ERR_FAILED)
		return SDR_ERR_FAILED

	// One dock at a time: leaving for this one ends the previous one
	var/datum/shuttle_dock_request/previous = initiator.active_dock
	if(previous)
		previous.seal_airlocks()
		previous.end("Undocking from [previous.target.name].", "[initiator.name] is undocking. Closing the airlocks at the dock.")

	state = SDR_STATE_INBOUND
	pa.reserved_by = src
	pb.reserved_by = src
	initiator.active_dock = src
	target.visiting_requests |= src
	initiator.docking_announce("Docking with [target.name] approved. Beginning approach.")
	target.docking_announce("Docking with [initiator.name] approved. They will dock at [dock_location()].")

	if(instant)
		initiator.move_to_dock(dest, ignore_innacuracy = TRUE) // Calls arrived()
		if(state != SDR_STATE_DOCKED)
			end("Docking maneuver failed.", "[initiator.name] failed to dock.")
			return SDR_ERR_FAILED
	else
		initiator.travel_to(dest)
		if(initiator.destination_port != dest)
			end("Docking approach couldn't be started.", "[initiator.name] failed to begin its approach.")
			return SDR_ERR_FAILED
	return SDR_OK_ACCEPTED

/datum/shuttle_dock_request/proc/fail(code)
	state = SDR_STATE_ENDED
	var/reason = initiator.dock_request_error_message(code)
	initiator.docking_announce("Docking with [target.name] failed: [reason]")
	target.docking_announce("Docking with [initiator.name] failed: [reason]")

// What the crews call this request
/datum/shuttle_dock_request/proc/kind_text()
	return rendezvous ? "Rendezvous request" : "Docking request"

/datum/shuttle_dock_request/proc/reject(reason)
	if(state != SDR_STATE_PENDING)
		return FALSE
	state = SDR_STATE_ENDED
	clear_pending()
	if(istext(reason))
		reason = trim(strip_html(reason, 140))
	else
		reason = null
	initiator.docking_announce("[kind_text()] denied by [target.name][reason ? ": [reason]" : "."]")
	target.docking_announce("[kind_text()] from [initiator.name] denied.")
	return TRUE

/datum/shuttle_dock_request/proc/cancel()
	if(state != SDR_STATE_PENDING)
		return FALSE
	state = SDR_STATE_ENDED
	clear_pending()
	initiator.docking_announce("[kind_text()] to [target.name] withdrawn.")
	target.docking_announce("[kind_text()] from [initiator.name] withdrawn.")
	return TRUE

// Either crew calls off an agreed rendezvous
/datum/shuttle_dock_request/proc/call_off(datum/shuttle/by)
	if(state != SDR_STATE_MEETING)
		return FALSE
	var/datum/shuttle/other = other(by)
	end(null, null)
	by.docking_announce("Rendezvous with [other.name] called off.")
	other.docking_announce("[by.name] called off the rendezvous.")
	return TRUE

/datum/shuttle_dock_request/proc/expire()
	if(state != SDR_STATE_PENDING)
		return FALSE
	state = SDR_STATE_ENDED
	clear_pending()
	initiator.docking_announce("[kind_text()] to [target.name] timed out.")
	target.docking_announce("[kind_text()] from [initiator.name] timed out.")
	return TRUE

// The initiator reached its temporary port
/datum/shuttle_dock_request/proc/arrived()
	if(state != SDR_STATE_INBOUND)
		return
	if(target_left)
		end("Arrived at the docking position. [target.name] has left, so there's nothing to dock with.")
		return
	state = SDR_STATE_DOCKED
	footprint = null // Its hull is there now, and areas taken by shuttles are already off limits
	initiator.docking_announce("Docking complete. Docked to [target.name] at [dock_location()].")
	target.docking_announce("[initiator.name] has docked at [dock_location()].")

// Ends the request in any state: frees both ports, and deletes the temporary port unless the initiator is on it or flying to it.
/datum/shuttle_dock_request/proc/end(initiator_message, target_message)
	if(state == SDR_STATE_ENDED)
		return
	if(state == SDR_STATE_PENDING)
		clear_pending()
	clear_meeting()
	state = SDR_STATE_ENDED
	if(pa?.reserved_by == src)
		pa.reserved_by = null
	if(pb?.reserved_by == src)
		pb.reserved_by = null
	if(initiator.active_dock == src)
		initiator.active_dock = null
	target.visiting_requests -= src
	footprint = null
	if(dest && initiator.current_port != dest && initiator.destination_port != dest)
		initiator.discard_dock_destination(dest)
	if(initiator_message)
		initiator.docking_announce(initiator_message)
	if(target_message)
		target.docking_announce(target_message)

// The target is leaving while the initiator is still on its way. A flight still counting down is called off,
// and one already in transit turns back to where it came from. If that's taken, it carries on to the empty spot,
// which stays reserved until it lands there (see arrived()).
/datum/shuttle_dock_request/proc/abort_approach(reason)
	if(state != SDR_STATE_INBOUND)
		return
	var/datum/shuttle/S = initiator
	var/outcome = ""
	if(S.destination_port == dest)
		if(S.transit_port && S.current_port == S.transit_port)
			if(S.previous_port && !S.previous_port.docked_with)
				S.destination_port = S.previous_port
				outcome = " Returning to [S.previous_port.areaname]."
			else
				// Let the target go, but keep our port and the footprint until we land
				target_left = TRUE
				if(pb?.reserved_by == src)
					pb.reserved_by = null
				target.visiting_requests -= src
				S.docking_announce("Docking aborted: [reason] There's nowhere to turn back to, so we're carrying on to the docking position.")
				target.docking_announce("[S.name]'s approach has been called off.")
				return
		else
			S.cancel_flight()
			outcome = " Flight cancelled."
	end("Docking aborted: [reason][outcome]", "[S.name]'s approach has been called off.")

// Closes the doors at the dock on both shuttles
/datum/shuttle_dock_request/proc/seal_airlocks()
	for(var/obj/docking_port/shuttle/dynamic/P in list(pa, pb))
		for(var/obj/machinery/door/door in range(1, P))
			if(istype(door, /obj/machinery/door/airlock) || istype(door, /obj/machinery/door/unpowered/shuttle))
				spawn(0)
					door.close()

/* Dynamic docking port: a spot on a shuttle's hull where another shuttle can dock alongside, facing outward.
 * Mappers place them in shuttle DMMs. A shuttle that allows docking but has none gets one on its main docking port.
 * Never picked as the shuttle's main docking port (see /datum/shuttle/proc/find_primary_docking_port).
 */
/obj/docking_port/shuttle/dynamic
	name = "dynamic docking port"
	icon_state = "docking_dynamic"
	areaname = "dynamic docking port"
	warn_admins_on_loss = FALSE // Not the shuttle's main port, so losing one doesn't break anything

	// If not empty, only shuttles that istype() one of these may dock here
	var/list/shuttle_whitelist = null
	// Shuttles that istype() one of these may not dock here
	var/list/shuttle_blacklist = null

	// The accepted request using this port, while INBOUND or DOCKED
	var/datum/shuttle_dock_request/reserved_by

/obj/docking_port/shuttle/dynamic/Destroy()
	reserved_by?.end("Docking aborted: a docking port was destroyed.", "Docking aborted: a docking port was destroyed.")
	reserved_by = null
	if(linked_shuttle)
		linked_shuttle.dynamic_ports -= src
	..()

/obj/docking_port/shuttle/dynamic/can_shuttle_move(datum/shuttle/S)
	return S && linked_shuttle == S

/obj/docking_port/shuttle/dynamic/proc/allows_shuttle(datum/shuttle/S)
	if(!S)
		return FALSE
	if(length(shuttle_whitelist))
		var/matched = FALSE
		for(var/T in shuttle_whitelist)
			if(istext(T))
				T = text2path(T)
			if(T && istype(S, T))
				matched = TRUE
				break
		if(!matched)
			return FALSE
	for(var/T in shuttle_blacklist)
		if(istext(T))
			T = text2path(T)
		if(T && istype(S, T))
			return FALSE
	return TRUE

/datum/shuttle/proc/docking_announce(message)
	for(var/obj/machinery/computer/shuttle_control/C in control_consoles)
		C.announce(message)

// The vLevel the shuttle is sitting in, or null while it's moving. A shuttle let go by the one it was docked to
// (see cast_off_docked_shuttle()) is adrift there with no current_port, but it's parked all the same.
/datum/shuttle/proc/get_parked_vlevel()
	if(moving)
		return null
	if(current_port)
		return current_port.get_virtual_z()
	return linked_port?.get_virtual_z()

// True if the shuttle is parked in open space (VZ_PARKING or VZ_SPACE) and not moving
/datum/shuttle/proc/is_in_dockable_vlevel()
	var/datum/virtual_z/vz = get_parked_vlevel()
	if(!vz)
		return FALSE
	return vz.level_type == VZ_PARKING || vz.level_type == VZ_SPACE

// The checks request_docking() and accept() share. Returns 0 if src may dock at target now, or an SDR_ERR_* code.
/datum/shuttle/proc/check_docking_with(datum/shuttle/target, ignore_cooldown = FALSE)
	if(!target || target == src)
		return SDR_ERR_SELF
	if(dockability == SHUTTLE_DOCKING_PROHIBITED || target.dockability == SHUTTLE_DOCKING_PROHIBITED)
		return SDR_ERR_PROHIBITED
	if(!linked_port || !dynamic_ports.len || !target.dynamic_ports.len)
		return SDR_ERR_NO_COMPATIBLE_PORT
	if(moving || target.moving)
		return SDR_ERR_TRANSIT
	if(!is_in_dockable_vlevel() || !target.is_in_dockable_vlevel())
		return SDR_ERR_BAD_LOCATION
	if(lockdown || (!ignore_cooldown && !can_move()))
		return SDR_ERR_CANT_MOVE
	return 0

// Whether src and target are close enough on the overmap to dock now: both stopped within SHIP_DOCK_RANGE of each other.
// Shuttles that aren't both on the same chart are in range, as there's no distance between them, and so are shuttles on
// a chart nobody flies (a station map's), where their trips are only drawn.
/datum/shuttle/proc/in_docking_range(datum/shuttle/target)
	var/datum/overmap_object/ship/A = overmap_ship
	var/datum/overmap_object/ship/B = target?.overmap_ship
	if(!A?.overmap || A.overmap != B?.overmap || !A.overmap.navigable)
		return TRUE
	if(A.state != OVERMAP_SHIP_IDLE || B.state != OVERMAP_SHIP_IDLE)
		return FALSE
	return overmap_distance(A.get_x(), A.get_y(), B.get_x(), B.get_y()) <= SHIP_DOCK_RANGE

// The checks request_rendezvous() and meet() share. Returns 0 if src may ask target to meet, or an SDR_ERR_* code.
/datum/shuttle/proc/check_rendezvous_with(datum/shuttle/target)
	if(!target || target == src)
		return SDR_ERR_SELF
	if(dockability == SHUTTLE_DOCKING_PROHIBITED || target.dockability == SHUTTLE_DOCKING_PROHIBITED)
		return SDR_ERR_PROHIBITED
	if(!linked_port || !dynamic_ports.len || !target.dynamic_ports.len)
		return SDR_ERR_NO_COMPATIBLE_PORT
	if(lockdown)
		return SDR_ERR_CANT_MOVE
	if((rendezvous_request && rendezvous_request.other(src) != target) || (target.rendezvous_request && target.rendezvous_request.other(target) != src))
		return SDR_ERR_BUSY
	var/datum/overmap_object/ship/A = overmap_ship
	var/datum/overmap_object/ship/B = target.overmap_ship
	if(!A?.overmap || A.overmap != B?.overmap || !A.overmap.navigable || !A.parking_port || !B.parking_port || A.state == OVERMAP_SHIP_OFFMAP || B.state == OVERMAP_SHIP_OFFMAP)
		return SDR_ERR_CANT_MEET
	return 0

// Asks target to meet src at (px, py) on the overmap, where src docks once both ships are there.
// Returns an SDR_OK_* or SDR_ERR_* code.
/datum/shuttle/proc/request_rendezvous(datum/shuttle/target, px, py, mob/requester)
	if(pending_request || target?.pending_request)
		return SDR_ERR_BUSY
	var/code = check_rendezvous_with(target)
	if(code)
		return code
	var/datum/overmap/OM = overmap_ship.overmap
	if(requester)
		log_game("[key_name(requester)] asked [target.name] ([target.type]) to meet [name] ([type]) at [round(px, 0.1)],[round(py, 0.1)]")
	// One rendezvous at a time between the two: a new point replaces the agreed one
	rendezvous_request?.end(null, null)
	var/datum/shuttle_dock_request/req = new(src, target)
	req.rendezvous = list(round(clamp(px, 0, OM.width), 0.1), round(clamp(py, 0, OM.height), 0.1))
	if(target.auto_accept_requests)
		docking_announce("[target.name] automatically accepted our rendezvous request.")
		target.docking_announce("Automatically accepted a rendezvous request from [name].")
		return req.accept()

	pending_request = req
	target.pending_request = req
	docking_announce("Rendezvous request sent. Awaiting a response from [target.name].")
	target.docking_announce("[name] asks to meet at [req.point_text()] and dock.")
	spawn(SDR_REQUEST_TIMEOUT)
		req.expire()
	return SDR_OK_PENDING

// Asks target to let src dock alongside it. force skips the target's answer and the overmap range (admins).
// instant also skips the flight and docks src straight away (admins, unit tests).
// Returns an SDR_OK_* or SDR_ERR_* code.
/datum/shuttle/proc/request_docking(datum/shuttle/target, mob/requester, force = FALSE, instant = FALSE)
	if(pending_request || target?.pending_request)
		return SDR_ERR_BUSY
	var/code = check_docking_with(target, instant)
	if(code)
		return code
	if(!force && !instant && !in_docking_range(target))
		return SDR_ERR_OUT_OF_RANGE
	var/list/errors = list(SDR_ERR_NO_COMPATIBLE_PORT)
	if(!find_dock_pair(target, errors))
		return errors[1]

	if(requester)
		log_game("[key_name(requester)] requested docking of [name] ([type]) with [target.name] ([target.type])")
	var/datum/shuttle_dock_request/req = new(src, target)
	req.forced = force
	if(force || instant || target.auto_accept_requests)
		if(!force && !instant)
			docking_announce("[target.name] automatically accepted our docking request.")
			target.docking_announce("Automatically accepted a docking request from [name].")
		return req.accept(instant)

	pending_request = req
	target.pending_request = req
	docking_announce("Docking request sent. Awaiting a response from [target.name].")
	target.docking_announce("Incoming docking request from [name].")
	spawn(SDR_REQUEST_TIMEOUT)
		req.expire()
	return SDR_OK_PENDING

/datum/shuttle/proc/dock_request_error_message(code)
	switch(code)
		if(SDR_ERR_SELF)
			return "A shuttle can't dock with itself."
		if(SDR_ERR_BUSY)
			return "A docking request is already awaiting a response."
		if(SDR_ERR_TRANSIT)
			return "One of the shuttles is in flight."
		if(SDR_ERR_BAD_LOCATION)
			return "Both shuttles must be parked in open space."
		if(SDR_ERR_NO_COMPATIBLE_PORT)
			return "No compatible docking ports are free."
		if(SDR_ERR_NO_ROOM)
			return "There isn't enough clear space alongside the other shuttle."
		if(SDR_ERR_PROHIBITED)
			return "One of the shuttles doesn't accept docking."
		if(SDR_ERR_CANT_MOVE)
			return "The shuttle is locked down or its engines are still cooling down."
		if(SDR_ERR_FAILED)
			return "The docking approach couldn't be started."
		if(SDR_ERR_OUT_OF_RANGE)
			return "The ships must both be stopped within [SHIP_DOCK_RANGE] units of each other."
		if(SDR_ERR_CANT_MEET)
			return "Both ships must be able to stop in deep space to meet."
	return "Unknown error ([code])."

// Every turf in the shuttle's areas, ie everything a move takes along
/datum/shuttle/proc/hull_turfs()
	. = list()
	for(var/area/A in linked_areas)
		for(var/turf/T in A.contents)
			. += T

// Clockwise rotation, in degrees, that turns pa to face pb. Null if that needs a rotation src can't do.
/datum/shuttle/proc/dock_rotation(obj/docking_port/shuttle/dynamic/pa, obj/docking_port/shuttle/dynamic/pb)
	var/rotation = dir2angle(turn(pb.dir, 180)) - dir2angle(pa.dir)
	if(rotation < 0)
		rotation += 360
	if(rotation && !can_rotate)
		return null
	return rotation

/* Docking links: what happens to the shuttles docked to src when it flies. Each is docked to a destination port aboard src,
 * or alongside it through a /datum/shuttle_dock_request. docking_link_policy() decides for each of them, by where the
 * flight ends. It's asked again for each leg, when src leaves and when it lands, since a ship can change course on the way:
 * - DOCK_LINK_CARRY: it comes along, as part of the same /datum/shuttle_move_plan. If it has no room where src lands, it's
 *   let go before src leaves.
 * - DOCK_LINK_RELEASE: it's let go before src leaves.
 * - DOCK_LINK_RELEASE_ON_ARRIVAL: it comes along through hyperspace, and is let go at its own parking spot in deep space
 *   before src lands. On a flight that skips hyperspace it's let go before src leaves.
 * - DOCK_LINK_BLOCK: src can't set a course while it's docked. It comes along on moves that doesn't stop: a flight that's
 *   already counting down, one out of hyperspace, or an admin's.
 * A round-end jump doesn't ask: it lets go of them all first (see release_docked_shuttles()).
 */

// What src does with S, docked to it, on a flight to D: one of the DOCK_LINK_* policies. D is null while src only looks
// for room alongside another shuttle.
/datum/shuttle/proc/docking_link_policy(datum/shuttle/S, obj/docking_port/D)
	var/datum/shuttle_dock_request/R = S.active_dock
	return (R?.target == src && R.state == SDR_STATE_DOCKED) ? DOCK_LINK_RELEASE : DOCK_LINK_CARRY

// Would S, docked to src, come along on a flight to D? landing asks about the move that ends the flight, rather than the
// one into hyperspace.
/datum/shuttle/proc/will_carry_along(datum/shuttle/S, obj/docking_port/D = destination_port, landing = FALSE)
	switch(docking_link_policy(S, D))
		if(DOCK_LINK_RELEASE)
			return FALSE
		if(DOCK_LINK_RELEASE_ON_ARRIVAL)
			return !landing
	return TRUE

// Every shuttle docked to src, associated with the port it's docked to
/datum/shuttle/proc/docked_shuttles()
	. = list()
	for(var/obj/docking_port/destination/dock in docking_ports_aboard)
		var/datum/shuttle/S = carried_shuttle_at(dock)
		if(S)
			.[S] = dock
	for(var/datum/shuttle_dock_request/R in visiting_requests)
		if(R.state == SDR_STATE_DOCKED)
			.[R.initiator] = R.dest

// Lets go of S, docked to src, before src moves without it. Its crew is told why.
/datum/shuttle/proc/release_docked_shuttle(datum/shuttle/S, why)
	var/datum/shuttle_dock_request/R = S.active_dock
	if(R?.state == SDR_STATE_DOCKED)
		R.seal_airlocks()
	// Left in hyperspace it would be stranded there, so it drops out at its own parking spot, where src is on the overmap
	if(in_hyperspace())
		var/obj/docking_port/destination/spot = S.ensure_parking_port()
		var/datum/overmap_object/chart_spot = S.overmap_ship?.deep_space
		if(chart_spot && chart_spot.overmap == overmap_ship?.overmap)
			chart_spot.x = overmap_ship.get_x()
			chart_spot.y = overmap_ship.get_y()
		if(spot && !spot.docked_with && S.move_to_dock(spot, ignore_innacuracy = TRUE))
			S.overmap_ship?.refresh_anchor()
			S.docking_announce("Docking clamps released: [why]. The shuttle has dropped out of hyperspace.")
			return
	if(R?.state == SDR_STATE_DOCKED)
		R.end("Docking clamps released: [why].", "Released [S.name].")
	else
		cast_off_docked_shuttle(S, why)

// Lets go of every shuttle docked to src, whatever its policy: a round-end jump takes none of them along
/datum/shuttle/proc/release_docked_shuttles(why)
	for(var/datum/shuttle/S in docked_shuttles())
		log_game("[S.name] ([S.type]) was undocked from [name] ([type]): [why].")
		release_docked_shuttle(S, why)

// Tells whoever asked if a shuttle docked to src keeps it from setting a course for D. Returns TRUE if one does.
/datum/shuttle/proc/links_block_travel(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast, mob/user)
	if(transit_port && current_port == transit_port) // It mustn't strand src in hyperspace
		return FALSE
	for(var/datum/shuttle/S in docked_shuttles())
		if(docking_link_policy(S, D) != DOCK_LINK_BLOCK)
			continue
		var/msg = link_block_message(S)
		if(broadcast)
			broadcast.announce(msg)
		else if(user)
			to_chat(user, "<span class='warning'>[msg]</span>")
		return TRUE
	return FALSE

/datum/shuttle/proc/link_block_message(datum/shuttle/S)
	return "No course can be set while the [S.name] is docked with us."

// The shuttle docked to dock, a destination port aboard src. Null if there's none.
/datum/shuttle/proc/carried_shuttle_at(obj/docking_port/destination/dock)
	if(QDELETED(dock))
		return null
	var/obj/docking_port/shuttle/P = dock.docked_with
	if(!istype(P) || P == linked_port)
		return null
	return P.linked_shuttle

// Where S goes, carried along at dock, when src moves so that the turf old_pivot lands on new_pivot, turned clockwise
// by rotation degrees: list(the turf S's docking port lands on, S's own rotation), or null if that's off the map.
/datum/shuttle/proc/carried_landing(datum/shuttle/S, obj/docking_port/destination/dock, turf/old_pivot, turf/new_pivot, rotation)
	var/c = round(cos(rotation), 1)
	var/s = round(sin(rotation), 1)
	var/dx = dock.x - old_pivot.x
	var/dy = dock.y - old_pivot.y
	var/turf/new_dock = locate(new_pivot.x + c * dx + s * dy, new_pivot.y - s * dx + c * dy, new_pivot.z)
	var/new_dir = turn(dock.dir, -rotation)
	var/turf/landing = new_dock ? get_step(new_dock, new_dir) : null
	if(!landing)
		return null
	return list(landing, S.rotation_to_face(turn(new_dir, 180)))

// Fills shuttle_areas with every shuttle's areas, and blocked with the turfs other shuttles' approaches have reserved
/datum/shuttle/proc/get_docking_obstacles(list/shuttle_areas, list/blocked)
	for(var/datum/shuttle/S in shuttles)
		for(var/area/A in S.linked_areas)
			shuttle_areas[A] = TRUE
		var/datum/shuttle_dock_request/R = S.active_dock
		if(S != src && R?.state == SDR_STATE_INBOUND)
			for(var/turf/T in R.footprint)
				blocked[T] = TRUE

/* Picks the dynamic ports for src to dock at target with. Returns list(pa, pb, footprint, rotation), or null and sets out_error[1].
 * Both ports must be free and admit the other shuttle, src must be able to turn to line them up, and its hull must land
 * on clear space, along with the hulls of the shuttles docked to it that it carries along (see /datum/shuttle_move_plan/docking).
 * Ports whose whitelist admits the other shuttle are preferred over the rest (on either side), then pairs that need no rotation.
 */
/datum/shuttle/proc/find_dock_pair(datum/shuttle/target, list/out_error)
	SDR_DEBUG("find_dock_pair: [name] -> [target?.name]")
	var/datum/virtual_z/vz = target?.get_parked_vlevel()
	if(!vz)
		if(out_error)
			out_error[1] = SDR_ERR_BAD_LOCATION
		return null

	var/list/shuttle_areas = list()
	var/list/blocked = list()
	get_docking_obstacles(shuttle_areas, blocked)

	var/list/hulls = list()
	var/found_compatible = FALSE
	var/list/best = null
	var/best_score = -1
	for(var/obj/docking_port/shuttle/dynamic/pa in dynamic_ports)
		// A port we're docked somewhere else with is free, since accepting this request undocks us from there
		if((pa.reserved_by && pa.reserved_by != active_dock) || !pa.allows_shuttle(target))
			SDR_DEBUG("skip pa ([pa.x],[pa.y]): [pa.reserved_by ? "in use" : "doesn't admit [target.type]"]")
			continue
		for(var/obj/docking_port/shuttle/dynamic/pb in target.dynamic_ports)
			if(pb.reserved_by || !pb.allows_shuttle(src))
				SDR_DEBUG("skip pb ([pb.x],[pb.y]): [pb.reserved_by ? "in use" : "doesn't admit [type]"]")
				continue
			var/rotation = dock_rotation(pa, pb)
			if(isnull(rotation))
				SDR_DEBUG("skip pa ([pa.x],[pa.y]) dir [pa.dir] / pb ([pb.x],[pb.y]) dir [pb.dir]: needs a rotation [name] can't do")
				continue
			found_compatible = TRUE
			var/score = (length(pa.shuttle_whitelist) ? 2 : 0) + (length(pb.shuttle_whitelist) ? 2 : 0) + (rotation ? 0 : 1)
			if(score <= best_score)
				continue
			// pa lands on the turf pb faces
			var/datum/shuttle_move_plan/docking/plan = new(src, shuttle_areas, blocked)
			plan.to_vz = vz
			plan.hulls = hulls
			plan.map(get_turf(pa), pb.get_docking_turf(), rotation)
			if(plan.problem || plan.left_behind.len)
				SDR_DEBUG("skip pa ([pa.x],[pa.y]) / pb ([pb.x],[pb.y]): [plan.problem || "a shuttle docked to the [name] can't come along"]")
				continue
			SDR_DEBUG("candidate pa ([pa.x],[pa.y]) / pb ([pb.x],[pb.y]), rotation [rotation], score [score]")
			best = list(pa, pb, plan.footprint, rotation)
			best_score = score

	if(!best && out_error)
		out_error[1] = found_compatible ? SDR_ERR_NO_ROOM : SDR_ERR_NO_COMPATIBLE_PORT
	return best

// Places the temporary destination port that puts req.pa against req.pb once src's docking port docks with it
/datum/shuttle/proc/create_dock_destination(datum/shuttle_dock_request/req, rotation)
	var/turf/anchor = get_step(req.pb, req.pb.dir)
	if(!anchor)
		return null
	var/c = round(cos(rotation), 1)
	var/s = round(sin(rotation), 1)
	var/dx = linked_port.x - req.pa.x
	var/dy = linked_port.y - req.pa.y
	var/turf/port_turf = locate(anchor.x + c * dx + s * dy, anchor.y - s * dx + c * dy, anchor.z)
	var/port_dir = turn(linked_port.dir, -rotation)
	var/turf/dest_turf = port_turf ? get_step(port_turf, port_dir) : null
	if(!dest_turf)
		return null
	var/obj/docking_port/destination/dock_request/dest = new(dest_turf)
	dest.dir = turn(port_dir, 180)
	dest.areaname = "[req.target.name] docking port"
	// New() guessed the refill area from the turf north of the port, which can be either shuttle. Use what's under the hull.
	var/area/A = get_area(port_turf)
	dest.refill_area = A?.type
	add_dock(dest)
	temporary_destinations |= dest
	return dest

/datum/shuttle/proc/discard_dock_destination(obj/docking_port/destination/D)
	temporary_destinations -= D
	remove_dock(D)
	if(!QDELETED(D))
		D.stop_warning_lights()
		qdel(D)

// Calls off a flight whose countdown hasn't finished. actually_travel_to() sees destination_port change and stops there.
// The shuttle never left, so its engines don't need to cool down from it.
/datum/shuttle/proc/cancel_flight()
	destination_port?.stop_warning_lights()
	current_port?.stop_warning_lights()
	destination_port = null
	moving = 0
	last_moved = last_moved_before_flight
	if(overmap_ship) // The course plotted for this flight, or the next one would follow it
		overmap_ship.planned_point = null
		overmap_ship.planned_waypoints = null
	reset_visuals()

// Called when a flight to D stopped short: forbid_movement() kept src from leaving, or move_to_dock() couldn't land it.
// An approach to a dock ends there, freeing the ports and the footprint it reserved.
/datum/shuttle/proc/docking_flight_aborted(obj/docking_port/D)
	var/datum/shuttle_dock_request/R = active_dock
	if(R?.state == SDR_STATE_INBOUND && D == R.dest)
		R.end("Docking approach aborted: the shuttle couldn't reach the dock.", "[name]'s approach has been called off.")

// Called by actually_travel_to() when a departure countdown starts. Warns shuttles docked with or flying to src, and
// closes the doors at the docks. Approaches aren't called off yet, since the countdown can still be aborted
// (see docking_departure_committed()).
/datum/shuttle/proc/docking_departure_scheduled(obj/docking_port/D)
	var/datum/shuttle_dock_request/R = active_dock
	if(R?.state == SDR_STATE_DOCKED && D != R.dest)
		R.seal_airlocks()
		docking_announce("Undocking from [R.target.name]. Closing the airlocks at the dock.")
		R.target.docking_announce("[name] is undocking. Closing the airlocks at the dock.")
	var/landing = !enters_hyperspace()
	for(var/datum/shuttle_dock_request/V in visiting_requests)
		if(V.state == SDR_STATE_INBOUND)
			V.initiator.docking_announce("[name] is preparing to depart. Our approach will be called off if it leaves before we dock.")
		else if(V.state == SDR_STATE_DOCKED && will_carry_along(V.initiator, D, landing))
			V.initiator.docking_announce("[name] is departing for [D.areaname] and will take us along.")
			docking_announce("Departing with [V.initiator.name] docked.")
		else if(V.state == SDR_STATE_DOCKED)
			V.seal_airlocks()
			V.initiator.docking_announce("[name] is departing and will release us. Closing the airlocks at the dock.")
			docking_announce("Departing. Releasing [V.initiator.name] and closing the airlocks at the dock.")

// Called by actually_travel_to() once a departure countdown has run out and nothing stopped src from leaving.
// Calls off approaches to src, and closes the doors at docks made during the countdown.
/datum/shuttle/proc/docking_departure_committed(obj/docking_port/D)
	var/landing = !enters_hyperspace()
	for(var/datum/shuttle_dock_request/V in visiting_requests.Copy())
		if(V.state == SDR_STATE_INBOUND)
			V.abort_approach("[name] is departing.")
		else if(V.state == SDR_STATE_DOCKED && !will_carry_along(V.initiator, D, landing))
			V.seal_airlocks()

// Called after src moved from old_port to D (see /datum/shuttle_move/proc/arrive()). old_port and D are the same port when src was carried
// along by the shuttle that port is aboard, but src still moved away from whoever docked with it.
/datum/shuttle/proc/docking_moved(obj/docking_port/old_port, obj/docking_port/D)
	var/datum/shuttle_dock_request/R = active_dock
	if(R)
		if(D == R.dest)
			R.arrived()
		else if(R.state == SDR_STATE_DOCKED || D != transit_port)
			// Left the dock, or went somewhere other than the dock or the transit on the way to it
			R.end("Undocked from [R.target.name].", "[name] has undocked.")
	// Shuttles docked alongside came along, or were let go before the move (see release_docked_shuttle())
	for(var/datum/shuttle_dock_request/V in visiting_requests.Copy())
		if(V.state == SDR_STATE_INBOUND)
			V.abort_approach("[name] has departed.")
	if(old_port != D && (old_port in temporary_destinations))
		discard_dock_destination(old_port)

// Ends every request src is part of
/datum/shuttle/proc/end_all_docking(reason)
	pending_request?.end("Docking request ended: [reason]", "Docking request ended: [reason]")
	rendezvous_request?.end("Rendezvous ended: [reason]", "Rendezvous ended: [reason]")
	active_dock?.end("Docking ended: [reason]", "Docking ended: [reason]")
	for(var/datum/shuttle_dock_request/V in visiting_requests.Copy())
		V.end("Docking ended: [reason]", "Docking ended: [reason]")

#undef SDR_DEBUG
