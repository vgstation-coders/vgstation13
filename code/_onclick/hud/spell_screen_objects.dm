// Native 32x32 Mech Modules master readout: two vertical gauges on the side edges.
// Each gauge is a dark plate 4 px wide with a thin line 2 px wide inside it, filled from the
// bottom up. Health is on the left (plate x 2..5, line x 3..4) and the battery on the right
// (plate x 28..31, line x 29..30). The two gauges mirror each other about the button centre
// (x becomes 33 - x). Columns 1 and 32 and the sprite area between the gauges stay empty.
#define MECH_READOUT_UPDATE_INTERVAL (0.5 SECONDS)
#define MECH_READOUT_HEALTH_CRITICAL 25
#define MECH_READOUT_HEALTH_WARNING 50
#define MECH_READOUT_CELL_LOW 15
#define MECH_READOUT_PLATE_WIDTH 4
#define MECH_READOUT_HEALTH_PLATE_X 2
#define MECH_READOUT_CELL_PLATE_X 28
#define MECH_READOUT_PLATE_BOTTOM 4
#define MECH_READOUT_PLATE_TOP 28
/// The line sits 1 px inside the plate on every side.
#define MECH_READOUT_LINE_WIDTH 2
#define MECH_READOUT_LINE_BOTTOM (MECH_READOUT_PLATE_BOTTOM + 1)
#define MECH_READOUT_LINE_TOP (MECH_READOUT_PLATE_TOP - 1)
#define MECH_READOUT_LINE_HEIGHT (MECH_READOUT_LINE_TOP - MECH_READOUT_LINE_BOTTOM + 1)
/// The readout is drawn on a fully transparent 32x32 canvas.
#define MECH_READOUT_CANVAS_ICON 'icons/effects/32x32.dmi'
#define MECH_READOUT_CANVAS_STATE "blank"
#define MECH_READOUT_PLATE "#2e2e2e"
#define MECH_READOUT_TRACK "#575757"
#define MECH_READOUT_CRITICAL "#9f0000"
#define MECH_READOUT_WARNING "#cc6600"
#define MECH_READOUT_HEALTH "#339900"
#define MECH_READOUT_CELL "#10679e"

/// The drag hint every ability button holder shows in its tooltip.
#define SPELL_MASTER_DRAG_TOOLTIP "Click and drag while closed to move this around the screen"

/obj/abstract/screen/movable/spell_master
	name = "Spells"
	icon = 'icons/mob/screen_spells.dmi'
	var/icon/override_icon
	icon_state = "wiz_spell_ready"
	var/list/obj/abstract/screen/spell/spell_objects = list()
	var/showing = 0
	globalscreen = 1
	var/open_state = "master_open"
	var/closed_state = "master_closed"

	screen_loc = ui_spell_master

	var/mob/spell_holder
	var/length = 9

/// Called from Logout() before the holder's client goes away, so a subclass can
/// stop anything that must not keep running while logged out.
/obj/abstract/screen/movable/spell_master/proc/on_holder_logout(mob/holder_mob)
	return

/obj/abstract/screen/movable/spell_master/Destroy()
	..()
	for(var/obj/abstract/screen/spell/spells in spell_objects)
		spells.spellmaster = null
	spell_objects = null
	if(spell_holder)
		spell_holder.spell_masters -= src
		if(spell_holder.client && spell_holder.client.screen)
			spell_holder.client.screen -= src
		spell_holder = null

/obj/abstract/screen/movable/spell_master/MouseDrop()
	if(showing)
		return

	return ..()

/obj/abstract/screen/movable/spell_master/MouseEntered(location,control,params)
	//openToolTip(usr,src,params,title = name,content = "Click and drag while closed to move this around the screen")
	usr.client?.tooltips.show(src, mouse=params, title=name, content=SPELL_MASTER_DRAG_TOOLTIP)

/obj/abstract/screen/movable/spell_master/MouseExited()
	usr.client?.tooltips.hide()

/obj/abstract/screen/movable/spell_master/Click()
	if(!spell_objects.len)
		qdel(src)
		return

	toggle_open()

/obj/abstract/screen/movable/spell_master/proc/toggle_open(var/forced_state = 0)
	if(showing && (forced_state != 2))
		for(var/obj/abstract/screen/spell/O in spell_objects)
			if(spell_holder && spell_holder.client)
				spell_holder.client.screen -= O
			O.handle_icon_updates = 0
		showing = 0
		overlays.len = 0
	else if(forced_state != 1)
		open_spellmaster()
		update_spells(1)
		showing = 1
		overlays.len = 0
	var/spellmaster_icon = null
	if(override_icon && (override_icon != icon))
		spellmaster_icon = image(icon = override_icon, icon_state = (showing ? open_state : closed_state))
	else
		spellmaster_icon = showing ? open_state : closed_state
	overlays.Add(spellmaster_icon)

/obj/abstract/screen/movable/spell_master/proc/open_spellmaster()
	var/list/screen_loc_xy = splittext(screen_loc,",")

	//Create list of X offsets
	var/list/screen_loc_X = splittext(screen_loc_xy[1],":")
	var/x_position = decode_screen_X(screen_loc_X[1])
	var/x_pix = screen_loc_X[2]

	//Create list of Y offsets
	var/list/screen_loc_Y = splittext(screen_loc_xy[2],":")
	var/y_position = decode_screen_Y(screen_loc_Y[1])
	var/y_pix = screen_loc_Y[2]

	for(var/i = 1; i <= spell_objects.len; i++)
		var/obj/abstract/screen/spell/S = spell_objects[i]
		var/xpos = x_position + (x_position < (world.view+1) ? 1 : -1)*(i%length)
		var/ypos = y_position + (y_position < (world.view+1) ? round(i/length) : -round(i/length))
		S.screen_loc = "[encode_screen_X(xpos)]:[x_pix],[encode_screen_Y(ypos)]:[y_pix]"
		if(spell_holder && spell_holder.client)
			spell_holder.client.screen += S
			S.handle_icon_updates = 1

/obj/abstract/screen/movable/spell_master/proc/add_spell(var/spell/spell)
	if(!spell)
		return

	if(spell.spell_flags & NO_BUTTON) //no button to add if we don't get one
		return
	if(spell.connected_button) //we have one already, for some reason
		if(spell.connected_button in spell_objects)
			return
		else
			spell_objects.Add(spell.connected_button)
			toggle_open(2)
			return

	var/obj/abstract/screen/spell/newscreen = new /obj/abstract/screen/spell
	newscreen.spellmaster = src
	newscreen.spell = spell
	newscreen.icon = src.icon
	newscreen.icon_state = src.icon_state

	spell.connected_button = newscreen

	if(!spell.override_base) //if it's not set, we do basic checks
		if(spell.spell_flags & CONSTRUCT_CHECK)
			newscreen.spell_base = "const" //construct spells
		else
			newscreen.spell_base = "wiz" //wizard spells
	else
		newscreen.spell_base = spell.override_base
	newscreen.name = spell.name
	newscreen.update_charge(1)
	spell_objects.Add(newscreen)
	toggle_open(2) //forces the icons to refresh on screen

/obj/abstract/screen/movable/spell_master/mech/add_spell(var/spell/mech/MS)
	// Work out the cooldown fill first, so a new button is drawn with the right state.
	MS.sync_equipment_cooldown()
	..()
	var/mechaIcon = MS.linked_mech.initial_icon
	open_state = "[mechaIcon]-open"
	closed_state = "[mechaIcon]"
	//Force it to be open
	toggle_open(2)

/obj/abstract/screen/movable/spell_master/proc/remove_spell(var/spell/spell)
	qdel(spell.connected_button)

	spell.connected_button = null

	if(spell_objects?.len)
		toggle_open(showing + 1)
	else
		qdel(src)

/obj/abstract/screen/movable/spell_master/proc/silence_spells(var/amount)
	for(var/obj/abstract/screen/spell/spell in spell_objects)
		spell.spell.silenced = amount
		spell.update_charge(1)

/obj/abstract/screen/movable/spell_master/proc/update_spells(forced = 0, mob/user)
	if(user && user.client)
		if(!(src in user.client.screen))
			user.client.screen += src
	for(var/obj/abstract/screen/spell/spell in spell_objects)
		spell.update_charge(forced)

/obj/abstract/screen/movable/spell_master/proc/on_holder_death(mob/user)
	for(var/obj/abstract/screen/spell/spell in spell_objects)
		spell.spell.on_holder_death(user)


/obj/abstract/screen/movable/spell_master/genetic
	name = "Mutant Powers"
	icon_state = "genetic_spell_ready"

	open_state = "genetics_open"
	closed_state = "genetics_closed"

	screen_loc = ui_genetic_master

/obj/abstract/screen/movable/spell_master/alien
	name = "Alien Abilities"
	icon_state = "alien_spell_ready"

	open_state = "alien_open"
	closed_state = "alien_closed"

	screen_loc = ui_alien_master
	length = 9

/obj/abstract/screen/movable/spell_master/grue
	name = "Grue Abilities"
	icon_state = "grue_spell_ready"

	open_state = "grue_open"
	closed_state = "grue_closed"

	screen_loc = ui_alien_master

/obj/abstract/screen/movable/spell_master/malf
	name = "Malfunction Modules"
	icon_state = "malf_spell_ready"

	open_state = "malf_open"
	closed_state = "malf_closed"

	screen_loc = ui_alien_master

/obj/abstract/screen/movable/spell_master/racial
	name = "Racial Abilities"
	icon_state = "racial_spell_ready"

	open_state = "genetics_open"
	closed_state = "genetics_closed"

	screen_loc = ui_racial_master

/obj/abstract/screen/movable/spell_master/time
	name = "Time Powers"
	icon_state = "time_spell_ready"

	open_state = "time_open"
	closed_state = "time_closed"

	screen_loc = ui_alien_master

/obj/abstract/screen/movable/spell_master/bloodcult
	name = "Blood Magic"
	icon_state = "cult_spell_ready"

	open_state = "cult_open"
	closed_state = "cult_closed"

/obj/abstract/screen/movable/spell_master/spider
	name = "Spider"
	icon_state = "spider_spell_ready"

	open_state = "spider_open"
	closed_state = "spider_closed"

/obj/abstract/screen/movable/spell_master/mech
	name = "Mech Modules"
	icon_state = "mech_spell_ready"
	icon = 'icons/mecha/mecha_equipment.dmi'
	var/icon/mech_readout_icon
	/// What the current readout icon shows, so an unchanged readout is not redrawn.
	var/mech_readout_state
	/// Whether the readout icon is currently on the overlays.
	var/mech_readout_shown = FALSE
	var/action_readout_timer = TIMER_ID_NULL

	//open and close states are defined later
	override_icon = 'icons/mecha/mecha.dmi'
	screen_loc = ui_alien_master

/obj/abstract/screen/movable/spell_master/mech/proc/get_linked_mech()
	for(var/obj/abstract/screen/spell/spell_button in spell_objects)
		if(!istype(spell_button.spell, /spell/mech))
			continue
		var/spell/mech/mech_spell = spell_button.spell
		if(mech_spell.linked_mech && !QDELETED(mech_spell.linked_mech))
			return mech_spell.linked_mech
	return null

/obj/abstract/screen/movable/spell_master/mech/proc/is_current_mech_pilot(mob/pilot)
	if(!pilot)
		return FALSE
	var/obj/mecha/mech = get_linked_mech()
	if(!mech || QDELETED(mech) || mech.occupant != pilot)
		return FALSE
	return TRUE

/obj/abstract/screen/movable/spell_master/mech/on_holder_logout(mob/pilot)
	stop_action_readout_updates()

/// Removes the readout overlay and forgets what it showed.
/obj/abstract/screen/movable/spell_master/mech/proc/clear_mech_readout()
	if(mech_readout_icon)
		overlays -= mech_readout_icon
		mech_readout_icon = null
	mech_readout_state = null
	mech_readout_shown = FALSE

/// Number of rows of a gauge line to fill for a percentage: the exact ratio rounded down, and
/// any percentage above 0 shows at least one row.
/obj/abstract/screen/movable/spell_master/mech/proc/readout_fill_rows(percent)
	var/rows = clamp(round(MECH_READOUT_LINE_HEIGHT * percent / 100), 0, MECH_READOUT_LINE_HEIGHT)
	if(percent > 0 && !rows)
		rows = 1
	return rows

/// Draws one gauge: the dark plate, the empty track inside it, and the fill from the bottom up.
/obj/abstract/screen/movable/spell_master/mech/proc/draw_readout_gauge(icon/readout, plate_x, filled, fill_color)
	readout.DrawBox(MECH_READOUT_PLATE, plate_x, MECH_READOUT_PLATE_BOTTOM, plate_x + MECH_READOUT_PLATE_WIDTH - 1, MECH_READOUT_PLATE_TOP)
	readout.DrawBox(MECH_READOUT_TRACK, plate_x + 1, MECH_READOUT_LINE_BOTTOM, plate_x + MECH_READOUT_LINE_WIDTH, MECH_READOUT_LINE_TOP)
	if(filled)
		readout.DrawBox(fill_color, plate_x + 1, MECH_READOUT_LINE_BOTTOM, plate_x + MECH_READOUT_LINE_WIDTH, MECH_READOUT_LINE_BOTTOM + filled - 1)

/// Draws the health and battery gauges. The icon is only rebuilt when what the gauges show has
/// changed (rows filled, colours, missing cell); otherwise the existing icon is kept.
/obj/abstract/screen/movable/spell_master/mech/proc/update_mech_readout()
	var/obj/mecha/mech = get_linked_mech()
	if(!mech || QDELETED(mech) || !is_current_mech_pilot(spell_holder))
		clear_mech_readout()
		return

	// Left gauge: health. The colours compare the exact percentage; only the row count is rounded down.
	var/integrity = readout_integrity_percent(mech)
	var/integrity_color = integrity <= MECH_READOUT_HEALTH_CRITICAL ? MECH_READOUT_CRITICAL : integrity <= MECH_READOUT_HEALTH_WARNING ? MECH_READOUT_WARNING : MECH_READOUT_HEALTH
	var/filled = readout_fill_rows(integrity)

	// Right gauge: battery, filled the same way. Null means there is no cell at all.
	var/cell_percent = readout_cell_percent(mech)
	var/cell_filled = 0
	var/cell_color = MECH_READOUT_CELL
	if(!isnull(cell_percent))
		cell_filled = readout_fill_rows(cell_percent)
		cell_color = cell_percent <= MECH_READOUT_CELL_LOW ? MECH_READOUT_CRITICAL : cell_percent <= MECH_READOUT_HEALTH_WARNING ? MECH_READOUT_WARNING : MECH_READOUT_CELL

	var/state = "[filled]|[integrity_color]|[cell_filled]|[cell_color]|[isnull(cell_percent)]"
	if(mech_readout_icon && state == mech_readout_state)
		// Nothing changed. Put the overlay back only if something cleared it.
		if(!mech_readout_shown)
			overlays -= mech_readout_icon
			overlays += mech_readout_icon
			mech_readout_shown = TRUE
		return

	var/icon/readout = icon(MECH_READOUT_CANVAS_ICON, MECH_READOUT_CANVAS_STATE)
	draw_readout_gauge(readout, MECH_READOUT_HEALTH_PLATE_X, filled, integrity_color)
	draw_readout_gauge(readout, MECH_READOUT_CELL_PLATE_X, cell_filled, cell_color)
	if(isnull(cell_percent))
		// No cell: the battery line is dashed red, alternating rows of red and the plate colour,
		// starting with red at the bottom. A real 0% shows an empty track without dashes.
		for(var/row in 1 to MECH_READOUT_LINE_HEIGHT)
			var/row_y = MECH_READOUT_LINE_BOTTOM + row - 1
			readout.DrawBox((row % 2) ? MECH_READOUT_CRITICAL : MECH_READOUT_PLATE, MECH_READOUT_CELL_PLATE_X + 1, row_y, MECH_READOUT_CELL_PLATE_X + MECH_READOUT_LINE_WIDTH, row_y)

	if(mech_readout_icon)
		overlays -= mech_readout_icon
	mech_readout_icon = readout
	mech_readout_state = state
	overlays += mech_readout_icon
	mech_readout_shown = TRUE

/// Chassis integrity as the existing get_health() percentage (not rounded), clamped to 0..100.
/// Null when there is no chassis to read; a real 0% is still a number.
/obj/abstract/screen/movable/spell_master/mech/proc/readout_integrity_percent(obj/mecha/mech)
	if(!mech || QDELETED(mech))
		return null
	return clamp(mech.get_health(), 0, 100)

/// Charge of the installed cell as an exact percentage (not rounded), or null when there is no
/// usable installed cell. It uses the exact charge ratio, because cell.percent() rounds down and
/// would show a nearly empty cell as empty. A cell with no capacity reads 0.
/obj/abstract/screen/movable/spell_master/mech/proc/readout_cell_percent(obj/mecha/mech)
	if(!mech || QDELETED(mech) || !mech.cell || QDELETED(mech.cell))
		return null
	if(mech.cell.maxcharge <= 0)
		return 0
	return clamp(100 * mech.cell.charge / mech.cell.maxcharge, 0, 100)

/// Whole percentage for the tooltip: the nearest whole number, except that a value above 0 never
/// shows less than 1% (a gauge that draws a row must not read 0%) and a value below 100 never
/// shows more than 99% (100% is only for a value that is really full).
/obj/abstract/screen/movable/spell_master/mech/proc/readout_whole_percent(percent)
	if(percent <= 0)
		return 0
	if(percent >= 100)
		return 100
	return clamp(floor(percent + 0.5), 1, 99)

/// What the tooltip of the master says about the two gauges, using the same exact percentages the
/// gauges draw. Null when there is no linked mech or the viewer is not its pilot, so the normal
/// tooltip is used. Lines are joined with <br> like the spell tooltips.
/obj/abstract/screen/movable/spell_master/mech/proc/mech_readout_tooltip(mob/user)
	var/obj/mecha/mech = get_linked_mech()
	if(!mech || QDELETED(mech) || !is_current_mech_pilot(user))
		return null
	var/cell_percent = readout_cell_percent(mech)
	var/dat = "Left bar: integrity [readout_whole_percent(readout_integrity_percent(mech))]%"
	if(isnull(cell_percent))
		dat += "<br>Right bar: no power cell"
	else
		dat += "<br>Right bar: power [readout_whole_percent(cell_percent)]%"
	dat += "<br>[SPELL_MASTER_DRAG_TOOLTIP]"
	return dat

/// The tooltip is built when the mouse enters, so it does not refresh while the mouse stays over
/// the button (the same as the spell buttons).
/obj/abstract/screen/movable/spell_master/mech/MouseEntered(location,control,params)
	var/tooltip = mech_readout_tooltip(usr)
	if(isnull(tooltip))
		return ..()
	usr.client?.tooltips.show(src, mouse=params, title=name, content=tooltip)

/// The gauges are drawn whether the module list is open or closed.
/obj/abstract/screen/movable/spell_master/mech/proc/refresh_action_readout()
	update_mech_readout()

/// Puts the cached readout back on the button, on top of the master icon, if something cleared it.
/obj/abstract/screen/movable/spell_master/mech/proc/restore_mech_readout()
	if(!mech_readout_icon || mech_readout_shown)
		return
	overlays -= mech_readout_icon
	overlays += mech_readout_icon
	mech_readout_shown = TRUE

/// Keeps the gauges on the button and refreshed while the pilot has a client, whether the module
/// list is open or closed. toggle_open() clears the overlays, so this puts the cached readout back
/// first (even without a client), then starts the refresh timer if it is not running yet.
/obj/abstract/screen/movable/spell_master/mech/proc/start_action_readout_updates()
	mech_readout_shown = FALSE
	restore_mech_readout()
	if(action_readout_timer == TIMER_ID_NULL)
		if(!spell_holder?.client || !(src in spell_holder.client.screen))
			return
		action_readout_timer = addtimer(new /callback(src, nameof(src::update_action_readouts())), MECH_READOUT_UPDATE_INTERVAL, TIMER_LOOP | TIMER_STOPPABLE)
	refresh_action_readout()

/obj/abstract/screen/movable/spell_master/mech/proc/stop_action_readout_updates()
	if(action_readout_timer != TIMER_ID_NULL)
		deltimer(action_readout_timer)
		action_readout_timer = TIMER_ID_NULL
	clear_mech_readout()

/obj/abstract/screen/movable/spell_master/mech/proc/update_action_readouts()
	if(!spell_holder?.client || !(src in spell_holder.client.screen) || !is_current_mech_pilot(spell_holder))
		stop_action_readout_updates()
		return
	update_mech_readout()

/// Module buttons take their cooldown fill from the chassis cooldown on every redraw. A button is also
/// redrawn when its cooldown length changed since it was drawn (cooling to ready, ready to busy),
/// because a plain refresh skips a button whose fill is unchanged, and a button that goes back to
/// ready has a fill of 0 just like one that has only just started cooling.
/obj/abstract/screen/movable/spell_master/mech/update_spells(forced = 0, mob/user)
	for(var/obj/abstract/screen/spell/spell_button in spell_objects)
		var/spell/mech/mech_spell = spell_button.spell
		if(istype(mech_spell))
			mech_spell.sync_equipment_cooldown()
			if(spell_button.last_charge_max != mech_spell.charge_cooldown_max)
				spell_button.update_charge(TRUE)
	..()

/// The gauges stay on the button when the module list is closed. toggle_open() clears the overlays,
/// so the readout is put back after every toggle, in both directions. The overlays are cleared first
/// because the base toggle adds the button icon again even when the state does not change, which
/// would stack copies of it (login closes the master twice).
/obj/abstract/screen/movable/spell_master/mech/toggle_open(var/forced_state = 0)
	overlays.len = 0
	..()
	start_action_readout_updates()

/obj/abstract/screen/movable/spell_master/mech/Destroy()
	stop_action_readout_updates()
	..()

/obj/abstract/screen/movable/spell_master/changeling
	name = "Changeling Abilities"
	icon_state = "changeling_spell_ready"

	open_state = "ling-open"
	closed_state = "ling-closed"

	screen_loc = ui_alien_master

/obj/abstract/screen/movable/spell_master/pulse_demon
	name = "Pulse Demon Abilities"
	icon_state = "pulsedemon_spell_ready"

	open_state = "pd_open"
	closed_state = "pd_closed"

	screen_loc = ui_alien_master

//////////////ACTUAL SPELLS//////////////
//This is what you click to cast things//
/////////////////////////////////////////
/obj/abstract/screen/spell
	icon = 'icons/mob/screen_spells.dmi'
	icon_state = "wiz_spell_base"
	var/spell_base = "wiz"
	var/last_charge = 0 //not a time, but the last remembered charge value
	var/last_charge_max = 0 //the cooldown length the button was last drawn with
	globalscreen = 1
	var/spell/spell = null
	var/handle_icon_updates = 0
	var/obj/abstract/screen/movable/spell_master/spellmaster

	var/icon/last_charged_icon
	var/channeling_image

/obj/abstract/screen/spell/MouseEntered(location,control,params)
	if(!spell)
		return
	var/dat = spell.generate_tooltip()
	//openToolTip(usr,src,params,title = name,content = dat)
	usr.client?.tooltips.show(src, mouse=params, title=name, content=dat)

/obj/abstract/screen/spell/MouseExited()
	usr.client?.tooltips.hide()

/obj/abstract/screen/spell/Destroy()
	..()
	spell = null
	last_charged_icon = null
	if(spellmaster)
		spellmaster.spell_objects -= src
		if(spellmaster.spell_holder && spellmaster.spell_holder.client)
			spellmaster.spell_holder.client.screen -= src
			remove_channeling()
	if(spellmaster && !spellmaster.spell_objects.len)
		qdel(spellmaster)
	spellmaster = null

/obj/abstract/screen/spell/proc/update_charge(var/forced_update = 0)
	if(!spell)
		qdel(src)
		return

	if((last_charge == spell.charge_counter || !handle_icon_updates) && !forced_update)
		return //nothing to see here

	var/spell_icon = null
	if(spell.override_icon && (spell.override_icon != icon))
		spell_icon = image(icon = spell.override_icon, icon_state = spell.hud_state, dir = spell.icon_direction)
	else
		spell_icon = spell.hud_state
	overlays -= spell_icon

	if((spell.charge_type & SP_RECHARGE) || (spell.charge_type & SP_CHARGES) || (spell.charge_type & SP_GRADUAL))
		if(spell.charge_counter < spell.charge_cooldown_max)
			icon_state = "[spell_base]_spell_base"
			if(spell.charge_counter > 0)
				var/icon/partial_charge = icon(src.icon, "[spell_base]_spell_ready")
				partial_charge.Crop(1, 1, partial_charge.Width(), round(partial_charge.Height() * spell.charge_counter / spell.charge_cooldown_max))
				overlays += partial_charge
				if(last_charged_icon)
					overlays -= last_charged_icon
				last_charged_icon = partial_charge
			else if(last_charged_icon)
				overlays -= last_charged_icon
				last_charged_icon = null
		else
			icon_state = "[spell_base]_spell_ready"
			if(last_charged_icon)
				overlays -= last_charged_icon
	else
		icon_state = "[spell_base]_spell_ready"
	overlays += spell_icon

	last_charge = spell.charge_counter
	last_charge_max = spell.charge_cooldown_max

	overlays -= image(icon = icon, icon_state = "silence")
	if(spell.silenced)
		overlays += image(icon = icon, icon_state = "silence")

/obj/abstract/screen/spell/Click(location, control, params)
	if(!usr || !spell)
		qdel(src)
		return

	if((spell.spell_flags & IS_HARMFUL) && usr.is_pacified(VIOLENCE_DEFAULT))
		return

	var/list/param_list = params2list(params)
	if(param_list["middle"])
		if(spell.on_right_click(usr))
			return

	spell.perform(usr)
	update_charge(1)

//Helper proc, does not remove channeling
/obj/abstract/screen/spell/proc/add_channeling()
	var/image/channel = image(icon = icon, loc = src, icon_state = "channeled", layer = src.layer + 1)
	channeling_image = channel
	if(spellmaster && spellmaster.spell_holder && spellmaster.spell_holder.client)
		spellmaster.spell_holder.client.images += channeling_image

/obj/abstract/screen/spell/proc/remove_channeling()
	if(spellmaster && spellmaster.spell_holder && spellmaster.spell_holder.client)
		spellmaster.spell_holder.client.images -= channeling_image
	channeling_image = null
