/*
	mind_ui, started on 2021/07/22 by Deity.

	instead of being stored in the mob like /datum/hud, this one is stored in a mob's /datum/mind

	A mind can store several separate mind_uis, think of each one as its own menu/pop-up, that in turns contains a list of /obj/mind_ui_element,
	or other /datum/mind_ui that

	* mind datums and their elements should avoid holding references to atoms in the real world, other than a window's host.

	There are two kinds of root mind UIs:

	* Persistent UIs (HUDs, like the cult, blob or malf panels) have a uniqueID. A mind has at most one of each, stored in its
	  activeUIs list, and they're shown and hidden with mob.DisplayUI(ID) and mob.HideUI(ID). They live as long as the mind.

	* Windows (/datum/mind_ui/window) are interfaces for one specific datum, their host (a machine, an item, a z-level...).
	  Open one with mob.OpenWindow(type, host), which shows it to that mob, or with mind.OpenWindow(type, host), which shows it
	  to the mind's current mob. Ghosts that can re-enter their body are refused unless they're admins, see /mob/proc/CanUseMindWindows().
	  A mob has at most one window of each type per host. They're stored in its mind's activeWindows.
	  - Who may use a window is decided by a TGUI state, by default the host's own (see /datum/mind_ui/window/proc/GetState()),
	    so range, incapacitation, silicon and admin ghost rules match the host's TGUI interface. The state is checked again
	    whenever the user or the host moves, and before every click.
	  - A window is closed and deleted when its state returns UI_CLOSE, when its host or its user is destroyed, when the user
	    logs out or changes body, or when Close() is called.
	  - A host pushes its changes to every window open on it with update_mind_uis(host), and closes them with close_mind_uis(host).
	    Hosts that aren't /atom/movable must call close_mind_uis(src) in their Destroy().
	  - Window elements should override OnClick(), AcceptsItem() and OnItemUse() rather than Click(), so that clicks go through
	    the window's state and the user's click cooldowns. Actions that change the host should go through Act(), which calls
	    host.mind_ui_act() and then refreshes every window open on that host.

	Child UIs (sub_uis_to_spawn) don't need a uniqueID: reach them from their parent with GetSubUI(type).

	A UI can be written in code, in data, or both:

	* Code-driven UIs list their element and child types in element_types_to_spawn and sub_uis_to_spawn, as always.
	* Data-driven UIs are described by a JSON schema in code/_onclick/mindUI/schemas/, which can be edited with Mind Control:
	  live in game from the Debug tab (in builds with MIND_CONTROL_ENABLED), or by opening html/mind_control.html in a browser.
	  Open one as a window with mind.OpenSchemaWindow(schema_id, host).
	* A code-driven UI that sets schema_id also builds the schema's elements and children, after its own.
	See code/_onclick/mindUI/_mindUI_schema.dm and code/_onclick/mindUI/schemas/README.md.
*/


// During game setup we fill a list with the IDs and types of every /datum/mind_ui subtypes
var/mind_ui_init = FALSE
var/list/mind_ui_ID2type = list()

/proc/init_mind_ui()
	if (mind_ui_init)
		return
	mind_ui_init = TRUE
	for (var/mind_ui_type in subtypesof(/datum/mind_ui))
		var/datum/mind_ui/ui = mind_ui_type
		var/ID = initial(ui.uniqueID)
		if (!ID)
			continue
		if (ID in mind_ui_ID2type)
			warning("Mind UI types [mind_ui_ID2type[ID]] and [mind_ui_type] share the uniqueID \"[ID]\", only one of them can be registered per mind.")
		mind_ui_ID2type[ID] = mind_ui_type
	get_mind_ui_schemas() // reads the schemas in code/_onclick/mindUI/schemas/
#if MIND_CONTROL_ENABLED
	mind_control_start_live() // lets tools on this machine reload them, see _mind_control.dm
#endif

//////////////////////MIND UI PROCS/////////////////////////////

// Every root UI of this mind: the persistent UI trees and the open windows.
/datum/mind/proc/GetRootUIs()
	var/list/roots = list()
	for (var/mind_ui in activeUIs)
		var/datum/mind_ui/ui = activeUIs[mind_ui]
		if (ui)
			roots |= ui.GetAncestor()
	roots |= activeWindows
	return roots

/datum/mind/proc/ResendAllUIs() // Re-sends all mind uis to client.screen, called on mob/living/Login()
	for (var/datum/mind_ui/root in GetRootUIs())
		for (var/datum/mind_ui/ui in root.GetTree())
			ui.SendToClient()

/datum/mind/proc/RemoveAllUIs() // Removes all mind uis from client.screen and closes the windows, called on mob/Logout()
	CloseAllWindows()
	for (var/datum/mind_ui/root in GetRootUIs())
		for (var/datum/mind_ui/ui in root.GetTree())
			ui.RemoveFromClient()


/datum/mind/proc/DisplayUI(var/ui_ID)
	var/datum/mind_ui/ui
	if (ui_ID in activeUIs)
		ui = activeUIs[ui_ID]
	else
		if (!(ui_ID in mind_ui_ID2type))
			return
		var/ui_type = mind_ui_ID2type[ui_ID]
		ui = new ui_type(src)
	if(!ui.Valid())
		ui.Hide()
	else
		ui.Display()

/datum/mind/proc/HideUI(var/ui_ID)
	if (ui_ID in activeUIs)
		var/datum/mind_ui/ui = activeUIs[ui_ID]
		ui.Hide()

/datum/mind/proc/UpdateUIScreenLoc()
	for (var/datum/mind_ui/root in GetRootUIs())
		for (var/datum/mind_ui/ui in root.GetTree())
			ui.UpdateUIScreenLoc()

// Returns this mind's window of that exact type open on that host, if there is one.
// If schema_id is given, the window must also be built from that schema. If viewer is given, it must be shown to that mob.
/datum/mind/proc/GetWindow(var/window_type, var/datum/host, var/schema_id = null, var/mob/viewer = null)
	for (var/datum/mind_ui/window/W in activeWindows)
		if (W.type == window_type && W.host == host && (!schema_id || W.schema_id == schema_id) && (!viewer || W.GetUser() == viewer))
			return W
	return null

// Opens the window of that type on that host, or displays the one already open, and returns it.
// schema_id builds the window from that schema, on top of what its type spawns. See _mindUI_schema.dm
// viewer is the mob that sees and uses it, our current mob by default. Admin ghosts aren't their mind's current mob.
// Returns null if the user isn't allowed to use it.
/datum/mind/proc/OpenWindow(var/window_type, var/datum/host, var/schema_id = null, var/mob/viewer = null)
	if (!ispath(window_type, /datum/mind_ui/window))
		CRASH("OpenWindow() was called with [window_type], which isn't a /datum/mind_ui/window.")
	viewer ||= current
	var/datum/mind_ui/window/W = GetWindow(window_type, host, schema_id, viewer)
	if (!W)
		var/datum/mind_ui/window/prototype = window_type
		var/single = initial(prototype.single_instance)
		var/list/schema_root = schema_id ? get_mind_ui_schema(schema_id)?.data : null
		if (schema_root && !isnull(schema_root["single_instance"]))
			single = schema_root["single_instance"]
		if (single)
			for (var/datum/mind_ui/window/other in activeWindows.Copy())
				if (other.type == window_type && other.schema_id == (schema_id || initial(prototype.schema_id)) && other.GetUser() == viewer)
					other.Close()
		W = new window_type(src, null, host, schema_id, viewer)
	if (QDELETED(W))
		return null
	W.Display()
	if (QDELETED(W))
		return null
	return W

/datum/mind/proc/CloseAllWindows()
	for (var/datum/mind_ui/window/W in activeWindows.Copy())
		W.Close()

//////////////////////MOB SHORTCUT PROCS////////////////////////

/mob/proc/ResendAllUIs()
	if (mind)
		mind.ResendAllUIs()

/mob/proc/RemoveAllUIs()
	if (mind)
		mind.RemoveAllUIs()

/mob/proc/DisplayUI(var/ui_ID)
	if (mind)
		mind.DisplayUI(ui_ID)

/mob/proc/HideUI(var/ui_ID)
	if (mind)
		mind.HideUI(ui_ID)

/mob/proc/UpdateUIScreenLoc()
	if (mind)
		mind.UpdateUIScreenLoc()

// Whether this mob can be shown windows. Ghosts that can re-enter their body keep a reference to its mind, while mind.current
// stays the body. Only admins among them can use machines, so the others are refused and keep the HTML windows, which show them more.
/mob/proc/CanUseMindWindows()
	return mind && (mind.current == src || isAdminGhost(src))

// Return null without opening anything if this mob can't be shown windows, see CanUseMindWindows()
/mob/proc/OpenWindow(var/window_type, var/datum/host, var/schema_id = null)
	if (CanUseMindWindows())
		return mind.OpenWindow(window_type, host, schema_id, src)

/mob/proc/OpenSchemaWindow(var/schema_id, var/datum/host)
	if (CanUseMindWindows())
		return mind.OpenSchemaWindow(schema_id, host, src)

/mob/proc/UpdateUIElementIcon(var/element_type)
	if (client)
		var/obj/abstract/mind_ui_element/element = locate(element_type) in client.screen
		if (element)
			element.UpdateIcon()

/mob/proc/UpdateAllElementIcons()
	if (client)
		for (var/obj/abstract/mind_ui_element/element in client.screen)
			element.UpdateIcon()

//////////////////////WINDOW HOSTS//////////////////////////////

// host datum -> list of the /datum/mind_ui/window open on it
var/list/mind_ui_windows_by_host = list()

// Makes every window open on host read it again and redraw. Call it whenever something those windows display changes.
/proc/update_mind_uis(var/datum/host)
	if (!host)
		return
	var/list/windows = mind_ui_windows_by_host[host]
	if (!windows)
		return
	for (var/datum/mind_ui/window/W in windows.Copy())
		W.Refresh()

// Closes every window open on host.
/proc/close_mind_uis(var/datum/host)
	if (!host)
		return
	var/list/windows = mind_ui_windows_by_host[host]
	if (!windows)
		return
	for (var/datum/mind_ui/window/W in windows.Copy())
		W.Close()

// Called by /datum/mind_ui/proc/Act() on the host of the window. Return TRUE if the action was handled,
// which refreshes every window open on the host.
/datum/proc/mind_ui_act(var/action, var/list/params, var/mob/user, var/datum/mind_ui/window/ui)
	return FALSE


////////////////////////////////////////////////////////////////////
//																  //
//							  MIND UI							  //
//																  //
////////////////////////////////////////////////////////////////////

/datum/mind_ui
	var/uniqueID = null			// Persistent UIs only. Registers the UI in mind.activeUIs so DisplayUI()/HideUI() can find it. It must be unique among mind_ui types. Leave it null on windows, and on children only reached through their parent.
	var/datum/mind/mind
	var/list/elements = list()	// the objects displayed by the UI. Those can be both non-interactable objects (background/fluff images, foreground shaders) and clickable interace buttons.
	var/list/subUIs	= list()	// children UI. Closing the parent UI closes all the children.
	var/datum/mind_ui/parent = null
	var/offset_x = 0 //KEEP THESE AT 0, they are set by /obj/abstract/mind_ui_element/hoverable/movable/
	var/offset_y = 0
	var/offset_layer = MIND_UI_GROUP_A

	var/x = "CENTER"
	var/y = "CENTER"

	var/list/element_types_to_spawn = list()
	var/list/sub_uis_to_spawn = list()

	var/display_with_parent = FALSE
	var/never_move = FALSE	//for when you don't want a child UI to get moved along with its parent

	var/active = TRUE

	var/obj/abstract/mind_ui_element/failsafe/failsafe	// All mind UI datums include one of those so we can detect if the elements somehow disappeared from client.screen

	var/schema_id = null	// The schema this UI is also built from, after element_types_to_spawn and sub_uis_to_spawn. See _mindUI_schema.dm

/datum/mind_ui/New(var/datum/mind/M, var/datum/mind_ui/parent_ui)
	if (!istype(M))
		qdel(src)
		return
	mind = M
	parent = parent_ui
	if (parent?.schema_spawning) // a DM type placed by its parent's schema, see SpawnSchemaChild()
		from_schema = TRUE
		schema_depth = parent.schema_depth + 1
		schema_context = parent.schema_spawning_context
	if (uniqueID)
		var/datum/mind_ui/previous = mind.activeUIs[uniqueID]
		if (previous && previous != src)
			warning("Mind UI [type] replaced [previous.type] as \"[uniqueID]\" in the activeUIs of [mind.key]'s mind.")
		mind.activeUIs[uniqueID] = src
	..()
	var/list/node = GetSchemaNode()
	if (node)
		ApplySchemaNode(node)
	SpawnElements()
	for (var/ui_type in sub_uis_to_spawn)
		var/datum/mind_ui/child = new ui_type(mind, src)
		subUIs += child
	if (node)
		BuildSchema(node)
	SendToClient()

/datum/mind_ui/Destroy()
	if (schema_id)
		mind_ui_schema_unregister(src)
	schema_node = null
	schema_context = null
	schema_repeats = null
	schema_data = null
	for (var/datum/mind_ui/child in subUIs.Copy())
		qdel(child)
	subUIs.Cut()
	for (var/obj/abstract/mind_ui_element/element in elements.Copy())
		qdel(element) // also removes it from client.screen
	elements.Cut()
	failsafe = null
	if (mind)
		if (uniqueID && mind.activeUIs[uniqueID] == src)
			mind.activeUIs -= uniqueID
		mind = null
	if (parent)
		parent.subUIs -= src
		parent = null
	..()

/datum/mind_ui/proc/SpawnElements()
	failsafe = new (null, src)
	elements += failsafe
	for (var/element_type in element_types_to_spawn)
		elements += new element_type(null, src)

// Send every element to the client, called on Login() and when the UI is first added to a mind
/datum/mind_ui/proc/SendToClient()
	var/mob/M = GetUser()
	if (M)
		if (!M.client)
			return

		if (!Valid() || !display_with_parent) // Makes sure the UI isn't still active when we should have lost it (such as coming out of a mecha while disconnected)
			Hide(TRUE)

		for (var/obj/abstract/mind_ui_element/element in elements)
			M.client.screen |= element

// Removes every element from the client, called on Logout()
/datum/mind_ui/proc/RemoveFromClient()
	var/mob/M = GetUser()
	if (M)
		if (!M.client)
			return

		M.client.screen -= elements

// Makes every element visible
/datum/mind_ui/proc/Display()
	if (!Valid())
		Hide(TRUE)
		return
	active = TRUE

	var/mob/M = GetUser()
	if (failsafe && M?.client && !(failsafe in M.client.screen))
		SendToClient() // The elements disappeared from the client screen due to some fuckery, send them back!

	SyncSchema(FALSE) // the loop below displays the copies it adds
	for (var/obj/abstract/mind_ui_element/element in elements)
		element.Appear()
	for (var/datum/mind_ui/child in subUIs)
		if (child.display_with_parent)
			if(child.Valid())
				child.Display()
			else
				child.Hide()

/datum/mind_ui/proc/Hide(var/override = FALSE)
	active = FALSE
	HideChildren(override)
	HideElements(override)

/datum/mind_ui/proc/HideChildren(var/override = FALSE)
	for (var/datum/mind_ui/child in subUIs)
		child.Hide(override)

/datum/mind_ui/proc/HideElements(var/override = FALSE)
	for (var/obj/abstract/mind_ui_element/element in elements)
		if (override)
			element.invisibility = 101
		else
			element.Hide()

/datum/mind_ui/proc/Valid()
	return TRUE

/datum/mind_ui/proc/UpdateUIScreenLoc()
	for (var/obj/abstract/mind_ui_element/element in elements)
		element.UpdateUIScreenLoc()

/datum/mind_ui/proc/HideParent(var/levels=0)
	if (levels <= 0)
		var/datum/mind_ui/ancestor = GetAncestor()
		ancestor.Hide()
		return
	else
		var/datum/mind_ui/to_hide = src
		while (levels > 0)
			if (to_hide.parent)
				levels--
				to_hide = to_hide.parent
			else
				break
		to_hide.Hide()

/datum/mind_ui/proc/GetAncestor()
	RETURN_TYPE(/datum/mind_ui)
	if (parent)
		return parent.GetAncestor()
	else
		return src

// The mob this UI is shown to: the mind's current mob, or the one its window was opened for
/datum/mind_ui/proc/GetUser()
	return parent ? parent.GetUser() : mind?.current

/datum/mind_ui/window/GetUser()
	return watched_user || ..()

//////////////////// TREE AND HOST ////////////////////

// This UI and every UI below it, each parent before its children.
/datum/mind_ui/proc/GetTree()
	. = list(src)
	for (var/datum/mind_ui/child in subUIs)
		. += child.GetTree()

/datum/mind_ui/proc/IsWindow()
	return istype(GetAncestor(), /datum/mind_ui/window)

// The host of the window this UI is part of, if any.
/datum/mind_ui/proc/GetHost()
	var/datum/mind_ui/window/W = GetAncestor()
	if (istype(W))
		return W.host
	return null

// The first UI of that type below this one (children first, then their children).
/datum/mind_ui/proc/GetSubUI(var/ui_type)
	for (var/datum/mind_ui/child in subUIs)
		if (istype(child, ui_type))
			return child
	for (var/datum/mind_ui/child in subUIs)
		var/datum/mind_ui/found = child.GetSubUI(ui_type)
		if (found)
			return found
	return null

// The first element of that type in this UI, or in this UI and the UIs below it if recursive.
/datum/mind_ui/proc/GetElement(var/element_type, var/recursive = FALSE)
	var/obj/abstract/mind_ui_element/element = locate(element_type) in elements
	if (element || !recursive)
		return element
	for (var/datum/mind_ui/child in subUIs)
		element = child.GetElement(element_type, TRUE)
		if (element)
			return element
	return null

//////////////////// ELEMENTS ////////////////////

// Adds an element to this UI after it was created, and sends it to the client.
// element is either an element type, or an element that was created with this UI as its parent (for elements with extra New() arguments).
/datum/mind_ui/proc/AddElement(var/element)
	var/obj/abstract/mind_ui_element/E = element
	if (ispath(element, /obj/abstract/mind_ui_element))
		E = new element(null, src)
	if (!istype(E) || E.gcDestroyed)
		return null
	if (E.parent != src)
		CRASH("AddElement() was given [E] ([E.type]), whose parent is [E.parent] instead of [src] ([type]).")
	elements |= E
	var/mob/M = GetUser()
	var/client/C = M?.client
	if (C)
		C.screen |= E
	if (active)
		E.Appear()
	else
		E.invisibility = 101
	return E

// Removes an element from this UI and deletes it.
/datum/mind_ui/proc/RemoveElement(var/obj/abstract/mind_ui_element/element)
	if (element && element.parent == src)
		qdel(element)

// Removes and deletes every element of that type, except the failsafe.
/datum/mind_ui/proc/ClearElements(var/element_type = /obj/abstract/mind_ui_element)
	for (var/obj/abstract/mind_ui_element/element in elements.Copy())
		if (element != failsafe && istype(element, element_type))
			qdel(element)

// Plays effect_state of effect_icon once (with flick()) at that offset on top of this UI, then removes it after duration.
/datum/mind_ui/proc/FlickEffect(var/effect_icon, var/effect_state, var/pos_x = 0, var/pos_y = 0, var/duration = 1 SECONDS, var/effect_layer = MIND_UI_FRONT + 1)
	var/obj/abstract/mind_ui_element/effect/E = new (null, src)
	E.icon = effect_icon
	E.effect_layer = effect_layer
	E.offset_x = pos_x
	E.offset_y = pos_y
	E.UpdateUIScreenLoc()
	AddElement(E)
	flick(effect_state, E)
	addtimer(new /callback(src, nameof(src::RemoveElement()), E), duration)
	return E

//////////////////// INTERACTION ////////////////////

// Whether user may interact with this UI right now. Windows check their status, persistent UIs leave it to their elements.
/datum/mind_ui/proc/CanInteract(var/mob/user)
	if (!user || user != GetUser())
		return FALSE
	var/datum/mind_ui/window/W = GetAncestor()
	if (!istype(W))
		return TRUE
	if (!W.UpdateStatus())
		return FALSE
	return W.status >= UI_INTERACTIVE

// Asks the host of the window to perform action, see /datum/proc/mind_ui_act(). Returns what the host returned.
/datum/mind_ui/proc/Act(var/action, var/list/params)
	var/mob/user = GetUser()
	if (!CanInteract(user))
		return FALSE
	var/datum/mind_ui/window/W = GetAncestor()
	if (!istype(W) || !W.host)
		return FALSE
	var/datum/H = W.host
	. = H.mind_ui_act(action, params || list(), user, W)
	if (. && !H.gcDestroyed)
		update_mind_uis(H)

// Redraws the UI by calling UpdateIcon() on the elements of this UI and of its displayed children.
// Override it to also rebuild elements that depend on the host, and call ..()
/datum/mind_ui/proc/Refresh()
	if (!active)
		return
	SyncSchema()
	for (var/obj/abstract/mind_ui_element/element in elements)
		element.UpdateIcon()
	for (var/datum/mind_ui/child in subUIs)
		child.Refresh()

// Closes the window this UI is part of, which deletes it. Persistent UIs are only hidden.
/datum/mind_ui/proc/Close()
	var/datum/mind_ui/root = GetAncestor()
	if (istype(root, /datum/mind_ui/window))
		qdel(root)
	else
		root.Hide()

// Shifts this UI, and every child that isn't never_move, by (dx, dy) pixels.
/datum/mind_ui/proc/MoveBy(var/dx, var/dy)
	offset_x += dx
	offset_y += dy
	UpdateUIScreenLoc()
	for (var/datum/mind_ui/child in subUIs)
		if (!child.never_move)
			child.MoveBy(dx, dy)

////////////////////////////////////////////////////////////////////
//																  //
//							  WINDOW							  //
//																  //
////////////////////////////////////////////////////////////////////
// A mind UI that is an interface for a host datum. See the comment at the top of this file.
// Windows are always roots: don't put one in sub_uis_to_spawn.

/datum/mind_ui/window
	var/datum/host = null		// The datum this window is an interface for. Can be null for windows that aren't about anything in particular.
	var/status = UI_INTERACTIVE	// The UI_* status computed by the last UpdateStatus()
	var/single_instance = FALSE	// If TRUE, opening this window closes the other windows of the same type that the mind has open, whatever their host.
	var/mob/watched_user = null	// The mob that sees and uses this window, whose movement and deletion we're listening to. See GetUser()

/datum/mind_ui/window/New(var/datum/mind/M, var/datum/mind_ui/parent_ui, var/datum/host_datum, var/schema, var/mob/viewer)
	uniqueID = null // windows are found through mind.activeWindows, never through activeUIs
	host = host_datum
	if (schema)
		schema_id = schema
	if (istype(M))
		watched_user = viewer || M.current // before ..(), which sends the elements to their client
	..(M, parent_ui)
	if (gcDestroyed || !mind)
		return
	mind.activeWindows += src
	mind.register_event(/event/after_mind_transfer, src, nameof(src::OnMindTransferred()))
	if (host)
		if (!mind_ui_windows_by_host[host])
			mind_ui_windows_by_host[host] = list()
		mind_ui_windows_by_host[host] += src
		if (istype(host, /atom/movable))
			host.register_event(/event/moved, src, nameof(src::OnTrackedMoved()))
			host.register_event(/event/destroyed, src, nameof(src::OnTrackedDestroyed()))
	if (watched_user)
		watched_user.register_event(/event/moved, src, nameof(src::OnTrackedMoved()))
		watched_user.register_event(/event/destroyed, src, nameof(src::OnTrackedDestroyed()))

/datum/mind_ui/window/Destroy()
	if (mind)
		mind.activeWindows -= src
		mind.unregister_event(/event/after_mind_transfer, src, nameof(src::OnMindTransferred()))
	if (host)
		var/list/windows = mind_ui_windows_by_host[host]
		if (windows)
			windows -= src
			if (!windows.len)
				mind_ui_windows_by_host -= host
		if (istype(host, /atom/movable))
			host.unregister_event(/event/moved, src, nameof(src::OnTrackedMoved()))
			host.unregister_event(/event/destroyed, src, nameof(src::OnTrackedDestroyed()))
		host = null
	if (watched_user)
		watched_user.unregister_event(/event/moved, src, nameof(src::OnTrackedMoved()))
		watched_user.unregister_event(/event/destroyed, src, nameof(src::OnTrackedDestroyed()))
	..() // also removes the elements from watched_user's screen
	watched_user = null

// The TGUI state deciding whether user can use this window. Defaults to the host's own TGUI state, override it to use another one.
/datum/mind_ui/window/proc/GetState(var/mob/user)
	if (host)
		return host.ui_state(user)
	return null

// Returns the UI_* status of this window for user. Override it for windows with rules a TGUI state can't express.
/datum/mind_ui/window/proc/ComputeStatus(var/mob/user)
	if (!user || !Valid())
		return UI_CLOSE
	if (!host)
		return UI_INTERACTIVE
	if (host.gcDestroyed)
		return UI_CLOSE
	var/datum/ui_state/state = GetState(user)
	if (!state)
		return UI_INTERACTIVE
	if (isatom(host.ui_host(user)))
		return host.ui_status(user, state)
	return state.can_use_topic(host, user) // ui_status() measures distances, which only works for hosts on the map

// Computes the status again, and closes the window if it can't be used anymore. Returns FALSE if the window got closed.
/datum/mind_ui/window/proc/UpdateStatus()
	if (gcDestroyed)
		return FALSE
	status = ComputeStatus(GetUser())
	if (status <= UI_CLOSE)
		Close()
		return FALSE
	return TRUE

/datum/mind_ui/window/Display()
	if (!UpdateStatus())
		return
	..()

/datum/mind_ui/window/Refresh()
	if (!UpdateStatus())
		return
	..()

/datum/mind_ui/window/proc/OnTrackedMoved(var/atom/movable/mover)
	UpdateStatus()

/datum/mind_ui/window/proc/OnTrackedDestroyed(var/datum/thing)
	Close()

/datum/mind_ui/window/proc/OnMindTransferred(var/datum/mind/mind)
	Close()

////////////////////////////////////////////////////////////////////
//																  //
//							 UI ELEMENT							  //
//																  //
////////////////////////////////////////////////////////////////////

/obj/abstract/mind_ui_element
	name = "Undefined UI Element"
	icon = 'icons/ui/32x32.dmi'
	icon_state = ""
	mouse_opacity = 1
	plane = HUD_PLANE

	var/base_icon_state

	var/datum/mind_ui/parent = null
	var/element_flags = 0
	//MINDUI_FLAG_PROCESSING - Adds the element to processing_objects and calls process()
	//MINDUI_FLAG_FAST_PROCESSING - Adds the element to fast_objects, which calls process() every half second
	//MINDUI_FLAG_TOOLTIP	 - Displays a tooltip upon mouse hovering (only for /obj/abstract/mind_ui_element/hoverable !)

	var/offset_x = 0
	var/offset_y = 0
	var/base_layer = null	// The layer this element is drawn at before its UI's offset_layer is added. Null uses the type's layer.

/obj/abstract/mind_ui_element/initialize(mapload, datum/mind_ui/P)
	. = ..()
	if (!istype(P))
		return INITIALIZE_HINT_QDEL
	base_icon_state = icon_state
	parent = P
	UpdateUIScreenLoc()

	if (element_flags & MINDUI_FLAG_PROCESSING)
		processing_objects.Add(src)
	if (element_flags & MINDUI_FLAG_FAST_PROCESSING)
		fast_objects.Add(src)

/obj/abstract/mind_ui_element/Destroy()
	if (element_flags & MINDUI_FLAG_PROCESSING)
		processing_objects.Remove(src)
	if (element_flags & MINDUI_FLAG_FAST_PROCESSING)
		fast_objects.Remove(src)
	if (schema_def && parent)
		var/datum/mind_ui/root = parent.GetAncestor()
		root.schema_element_count = max(0, root.schema_element_count - 1)
	schema_def = null
	if (parent)
		var/mob/M = GetUser()
		if (M?.client)
			M.client.screen -= src
		parent.elements -= src
		if (parent.failsafe == src)
			parent.failsafe = null
		parent = null
	..()

// Clicks without modifiers go to OnClick(), or to OnItemUse() if the user holds an item the element accepts.
// On windows, they first have to pass the window's status check and the user's click cooldowns.
// Elements that override Click() directly skip all of that.
/obj/abstract/mind_ui_element/Click(location, control, params)
	var/list/modifiers = params2list(params)
	if (modifiers["shift"] || modifiers["ctrl"] || modifiers["alt"] || modifiers["middle"] || modifiers["right"])
		return ..() // examining, alt-clicking movable elements back in place, etc
	var/mob/user = usr
	if (parent?.IsWindow())
		if (!user || user != GetUser())
			return
		if (!user.click_delayer)
			user.click_delayer = new
		if (user.click_delayer.blocked())
			return
		user.click_delayer.setDelay(1)
		if (!parent.CanInteract(user))
			return
	var/obj/item/held = user?.get_active_hand()
	if (held && AcceptsItem(held, user))
		if (user.attack_delayer.blocked())
			return
		OnItemUse(held, user, params)
		return
	OnClick(user, params)

// Called when the element is clicked. Elements of persistent UIs fall back on the default click behaviour.
/obj/abstract/mind_ui_element/proc/OnClick(var/mob/user, var/params)
	if (!parent?.IsWindow())
		user?.ClickOn(src, params) // what /atom/Click() does

// Whether clicking this element while holding I calls OnItemUse() rather than OnClick().
// Hoverable elements also use an accepted item as the mouse cursor while hovered.
/obj/abstract/mind_ui_element/proc/AcceptsItem(var/obj/item/I, var/mob/user)
	return FALSE

// Called rather than OnClick() when the element is clicked with an item it accepts. The mind UI equivalent of attackby().
/obj/abstract/mind_ui_element/proc/OnItemUse(var/obj/item/I, var/mob/user, var/params)
	return

/obj/abstract/mind_ui_element/proc/GetHost()
	return parent?.GetHost()

// Shortcut for /datum/mind_ui/proc/Act()
/obj/abstract/mind_ui_element/proc/Act(var/action, var/list/params)
	return parent?.Act(action, params)

/obj/abstract/mind_ui_element/proc/CanAppear()
	return TRUE

/obj/abstract/mind_ui_element/proc/Appear()
	if (invisibility)
		invisibility = 0
		UpdateIcon(TRUE)
	else
		invisibility = 0
		UpdateIcon()

/obj/abstract/mind_ui_element/proc/Hide()
	if (!parent || !parent.active) // we check again for it due to potential spawn() use, and inconsistencies caused by quick UI toggling
		invisibility = 101

//In case we want to make a specific element disappear, and not because the mind UI is inactive.
/obj/abstract/mind_ui_element/proc/Disappear()
	invisibility = 101

/obj/abstract/mind_ui_element/proc/GetUser()
	return parent?.GetUser()

/obj/abstract/mind_ui_element/proc/UpdateUIScreenLoc()
	screen_loc = "[parent.x]:[offset_x + parent.offset_x],[parent.y]:[offset_y+parent.offset_y]"
	layer = (isnull(base_layer) ? initial(layer) : base_layer) + parent.offset_layer

/obj/abstract/mind_ui_element/proc/UpdateIcon(var/appear = FALSE)
	return

/obj/abstract/mind_ui_element/proc/String2Image(var/string,var/spacing=6,var/image_font='icons/ui/font_8x8.dmi',var/_color="#FFFFFF",var/_pixel_x = 0,var/_pixel_y = 0) // only supports numbers right now
	if (!string)
		return image(image_font,"")

	var/image/result = image(image_font,"")
	for (var/i = 1 to length(string))
		var/image/I = image(image_font,copytext(string,i,i+1))
		I.pixel_x = (i - 1) * spacing
		result.overlays += I
	result.color = _color
	result.pixel_x = _pixel_x
	result.pixel_y = _pixel_y
	return result

/obj/abstract/mind_ui_element/proc/String2Maptext(var/string,var/font="Consolas",var/font_size="8pt",var/_color="#FFFFFF",var/_pixel_x = 0,var/_pixel_y = 0)
	if (!string)
		return image(icon = null)

	var/image/I_shadow = image(icon = null)
	I_shadow.maptext = {"<span style="color:#000000;font-size:[font_size];font-family:'[font]';">[string]</span>"}
	I_shadow.maptext_height = 512
	I_shadow.maptext_width = 512
	I_shadow.maptext_x = 1 + _pixel_x
	I_shadow.maptext_y = -1 + _pixel_y
	var/image/I = image(icon = null)
	I.maptext = {"<span style="color:[_color];font-size:[font_size];font-family:'[font]';">[string]</span>"}
	I.maptext_height = 512
	I.maptext_width = 512
	I.maptext_x = _pixel_x
	I.maptext_y = _pixel_y

	overlays += I_shadow
	overlays += I


/obj/abstract/mind_ui_element/proc/SlideUIElement(var/new_x = 0, var/new_y = 0, var/duration, var/layer = MIND_UI_BACK, var/hide_after = FALSE)
	invisibility = 101
	var/image/ui_image = image(icon, src, icon_state, layer)
	ui_image.overlays = overlays
	var/mob/U = GetUser()
	if (!U)
		return
	U.client.images |= ui_image
	animate(ui_image, pixel_x = new_x - offset_x, pixel_y = new_y - offset_y,  time = duration)
	spawn(duration)
		offset_x = new_x
		offset_y = new_y
		UpdateUIScreenLoc()
		U.client.images -= ui_image
		if(!hide_after)
			invisibility = 0

/obj/abstract/mind_ui_element/failsafe
	icon_state = "blank"
	mouse_opacity = 0

// Spawned by /datum/mind_ui/proc/FlickEffect()
/obj/abstract/mind_ui_element/effect
	icon_state = ""
	mouse_opacity = 0
	var/effect_layer = MIND_UI_FRONT + 1

/obj/abstract/mind_ui_element/effect/UpdateUIScreenLoc()
	..()
	layer = effect_layer + parent.offset_layer

////////////////// HOVERABLE ////////////////////////
// Make use of MouseEntered/MouseExited to allow for effects and behaviours related to simply hovering above the element

/obj/abstract/mind_ui_element/hoverable
	var/hovering = FALSE
	var/tooltip_title = "Undefined UI Element"
	var/tooltip_content = ""
	var/tooltip_theme = "default"
	var/hover_state = TRUE
	var/client/cursor_client = null	// the client whose mouse cursor we replaced with the item they hold, which may have changed mobs since
	var/previous_cursor = null		// the cursor we replaced
	var/item_cursor = null			// the cursor we replaced it with

/obj/abstract/mind_ui_element/hoverable/Destroy()
	if (hovering)
		StopHovering()
		hovering = 0
	..()

/obj/abstract/mind_ui_element/hoverable/MouseEntered(location,control,params)
	StartHovering(location,control,params)
	hovering = 1

/obj/abstract/mind_ui_element/hoverable/MouseExited()
	StopHovering()
	hovering = 0

/obj/abstract/mind_ui_element/hoverable/Hide()
	..()
	StopHovering()
	hovering = 0

/obj/abstract/mind_ui_element/hoverable/Disappear()
	..()
	StopHovering()
	hovering = 0

/obj/abstract/mind_ui_element/hoverable/proc/StartHovering(var/location,var/control,var/params)
	if (hover_state)
		icon_state = "[base_icon_state]-hover"
	if (element_flags & MINDUI_FLAG_TOOLTIP)
		var/mob/M = GetUser()
		if (M)
			M.client?.tooltips.show(src,mouse=params,title = tooltip_title, content=tooltip_content, theme=tooltip_theme)
	UpdateItemCursor()

/obj/abstract/mind_ui_element/hoverable/proc/StopHovering()
	if (hover_state)
		icon_state = "[base_icon_state]"
	if (element_flags & MINDUI_FLAG_TOOLTIP)
		var/mob/M = GetUser()
		if (M)
			M.client?.tooltips.hide()
	RestoreCursor()

/obj/abstract/mind_ui_element/hoverable/MouseDrop(over_object, src_location, over_location, src_control, over_control, params)
	. = ..()
	DraggedOnto(over_object)

// BYOND calls neither MouseEntered() nor MouseExited() during a drag. When one that started here ends over something else, the next
// call is that thing's MouseEntered(), without a MouseExited() for this element.
/obj/abstract/mind_ui_element/hoverable/proc/DraggedOnto(var/over_object)
	if (hovering && over_object != src)
		StopHovering()
		hovering = 0

// The click may have used up the item shown as the cursor
/obj/abstract/mind_ui_element/hoverable/Click(location, control, params)
	. = ..()
	if (hovering)
		UpdateItemCursor()

// If the user holds an item this element accepts, show that item as their mouse cursor. If not, give them their own cursor back.
/obj/abstract/mind_ui_element/hoverable/proc/UpdateItemCursor()
	var/mob/M = GetUser()
	var/obj/item/held = M?.get_active_hand()
	if (!M?.client || !held || !AcceptsItem(held, M))
		RestoreCursor()
		return
	if (!cursor_client)
		cursor_client = M.client
		previous_cursor = cursor_client.mouse_pointer_icon
	cursor_client.mouse_pointer_icon = mind_ui_item_cursor(held)
	item_cursor = cursor_client.mouse_pointer_icon // BYOND doesn't give back the /icon it was set to

/obj/abstract/mind_ui_element/hoverable/proc/RestoreCursor()
	if (cursor_client && cursor_client.mouse_pointer_icon == item_cursor) // something else may have changed it since, like the end of a drag
		cursor_client.mouse_pointer_icon = previous_cursor
	cursor_client = null
	previous_cursor = null
	item_cursor = null

var/list/mind_ui_item_cursors = list()

// The icon of I, scaled up to be used as a mouse cursor.
/proc/mind_ui_item_cursor(var/obj/item/I)
	var/key = "[I.icon]:[I.icon_state]"
	var/icon/cursor = mind_ui_item_cursors[key]
	if (!cursor)
		cursor = icon(I.icon, I.icon_state, SOUTH, 1)
		cursor.Scale(cursor.Width() * 2, cursor.Height() * 2) // same scaling as the cursor of movable elements
		mind_ui_item_cursors[key] = cursor
	return cursor


////////////////// MOVABLE ////////////////////////
// Make use of MouseDown/MouseUp/MouseDrop to allow for relocating of the element
// By setting "move_whole_ui" to TRUE, the element will cause its entire parent UI to move with it.

/obj/abstract/mind_ui_element/hoverable/movable
	var/move_whole_ui = FALSE
	var/move_root_ui = FALSE	// With move_whole_ui, moves the root UI (and so every UI of the tree) rather than only the element's own UI. For window title bars.
	var/moving = FALSE
	var/icon/movement

/obj/abstract/mind_ui_element/hoverable/movable/AltClick(mob/user) // Alt+Click defaults to reset the offset
	ResetLoc()

/obj/abstract/mind_ui_element/hoverable/movable/MouseDown(location, control, params)
	if (!movement)
		var/icon/I = new(icon, icon_state)
		I.Blend('icons/mouse/mind_ui.dmi', ICON_OVERLAY, I.Width()/2-16, I.Height()/2-16)
		I.Scale(2* I.Width(),2* I.Height()) // doubling the size to account for players generally having more or less a 960x960 resolution
		var/rgba = "#FFFFFF" + copytext(rgb(0,0,0,191), 8)
		I.Blend(rgba, ICON_MULTIPLY)
		movement = I

	var/mob/M = GetUser()
	if (!M)
		return
	M.client.mouse_pointer_icon = movement
	moving = TRUE

/obj/abstract/mind_ui_element/hoverable/movable/MouseUp(location, control, params)
	var/mob/M = GetUser()
	if (!M)
		return
	M.client.mouse_pointer_icon = initial(M.client.mouse_pointer_icon)
	if (moving)
		MoveLoc(params)

/obj/abstract/mind_ui_element/hoverable/movable/MouseDrop(over_object, src_location, over_location, src_control, over_control, params)
	var/mob/M = GetUser()
	if (!M)
		return
	M.client.mouse_pointer_icon = initial(M.client.mouse_pointer_icon)
	MoveLoc(params)

// The UI that move_whole_ui moves
/obj/abstract/mind_ui_element/hoverable/movable/proc/GetMovedUI()
	RETURN_TYPE(/datum/mind_ui)
	return move_root_ui ? parent.GetAncestor() : parent

/obj/abstract/mind_ui_element/hoverable/movable/proc/MoveLoc(var/params)
	moving = FALSE
	var/list/PM = params2list(params)
	if(!PM || !PM["screen-loc"])
		return

	//where the element is and where the mouse button was released, in pixels from the bottom left corner of the screen
	var/list/view_size = getviewsize(get_view_size())
	var/list/start = mind_ui_screen_loc_pixels(screen_loc, view_size)
	var/list/dest = mind_ui_screen_loc_pixels(PM["screen-loc"], view_size)
	if (!start || !dest)
		return

	//the offset between the two, so that the middle of the element ends under the mouse, which we can then add to either the element or the whole UI
	var/icon/I = new(icon,icon_state)
	var/dx = dest[1] - round(I.Width()/2) - start[1]
	var/dy = dest[2] - round(I.Height()/2) - start[2]
	if (move_whole_ui)
		GetMovedUI().MoveBy(dx, dy)
	else
		offset_x += dx
		offset_y += dy
		UpdateUIScreenLoc()

/obj/abstract/mind_ui_element/hoverable/movable/proc/ResetLoc()
	if (move_whole_ui)
		var/datum/mind_ui/moved = GetMovedUI()
		moved.MoveBy(-moved.offset_x, -moved.offset_y)
	else
		offset_x = initial(offset_x)
		offset_y = initial(offset_y)
		UpdateUIScreenLoc()

// Pixels from the bottom left corner of a screen view_size tiles big (list(width, height), see getviewsize()) to where screen_loc puts
// the bottom left corner of something, as list(x, y). Takes one position, like "CENTER-2:5,TOP:-3" or "8:16,7:1", with or without
// the map control's name in front like mouse parameters give it. Null if it can't read it.
/proc/mind_ui_screen_loc_pixels(var/screen_loc, var/list/view_size)
	if (!istext(screen_loc) || !islist(view_size) || view_size.len < 2)
		return null
	var/list/coordinates = splittext(screen_loc, ",")
	if (coordinates.len != 2)
		return null
	var/list/X = splittext(coordinates[1], ":")
	var/list/Y = splittext(coordinates[2], ":")
	if (X.len > 2) // "mapwindow.map:8:16"
		X.Cut(1, X.len - 1)
	var/x = mind_ui_anchor_pixels(X[1], view_size[1])
	var/y = mind_ui_anchor_pixels(Y[1], view_size[2])
	if (isnull(x) || isnull(y))
		return null
	if (X.len > 1)
		x += text2num(X[2]) || 0
	if (Y.len > 1)
		y += text2num(Y[2]) || 0
	return list(x, y)

// Pixels from the left (or bottom) edge of a screen size tiles wide (or high) to the left (or bottom) edge of the tile an anchor
// stands for: LEFT, RIGHT, CENTER, WEST, EAST, TOP, BOTTOM, NORTH or SOUTH, plus or minus some tiles, or a tile number counted from 1.
// Null if it isn't an anchor.
/proc/mind_ui_anchor_pixels(var/anchor, var/size)
	var/regex/R = regex(@"^(LEFT|RIGHT|CENTER|WEST|EAST|TOP|BOTTOM|NORTH|SOUTH)?([+-]?\d+)?$")
	if (!istext(anchor) || !length(anchor) || !isnum(size) || !R.Find(anchor))
		return null
	var/number = R.group[2]
	var/tiles = number ? text2num(replacetext(number, "+", "")) : 0
	switch (R.group[1])
		if ("LEFT", "WEST", "BOTTOM", "SOUTH")
			return tiles * WORLD_ICON_SIZE
		if ("RIGHT", "EAST", "TOP", "NORTH")
			return (size - 1 + tiles) * WORLD_ICON_SIZE
		if ("CENTER") // half a tile off the edge of a tile on screens an even number of tiles across, like BYOND does
			return (size - 1) * WORLD_ICON_SIZE / 2 + tiles * WORLD_ICON_SIZE
	return (tiles - 1) * WORLD_ICON_SIZE

////////////////// WINDOW CONTROLS ////////////////////////
// Generic close and move buttons. Subtype them to give them an offset.

/obj/abstract/mind_ui_element/hoverable/close
	name = "Close"
	icon = 'icons/ui/16x16.dmi'
	icon_state = "close"
	layer = MIND_UI_BUTTON
	mouse_opacity = 1

// Skips the window's status check on purpose: users can always get rid of a window.
/obj/abstract/mind_ui_element/hoverable/close/Click()
	parent?.Close()

/obj/abstract/mind_ui_element/hoverable/movable/move
	name = "Move"
	icon = 'icons/ui/16x16.dmi'
	icon_state = "move"
	layer = MIND_UI_BUTTON
	mouse_opacity = 1
	move_whole_ui = TRUE
	move_root_ui = TRUE
