// Geometry derived from the approved v5 action strip (render.py in
// E:\Temp\opencode\vg-mech-ac6-grounded), quantised from its 64 px display
// canvas to the native 32 px game button. BYOND icon y grows upward.
#define MECH_READOUT_UPDATE_INTERVAL (0.5 SECONDS)
#define MECH_READOUT_EDGE_INSET 1
#define MECH_READOUT_HEALTH_CRITICAL 25
#define MECH_READOUT_HEALTH_WARNING 50
#define MECH_READOUT_CELL_LOW 15
#define MECH_READOUT_LEFT 3
#define MECH_READOUT_RIGHT 30
#define MECH_READOUT_RAIL_LEFT 5
#define MECH_READOUT_RAIL_RIGHT 28
#define MECH_READOUT_BAR_HEIGHT 1
#define MECH_READOUT_HEALTH_Y 29
#define MECH_READOUT_CELL_Y 4
#define MECH_READOUT_POWER_LEFT 2
#define MECH_READOUT_POWER_RIGHT 30
#define MECH_READOUT_CELL_SEGMENTS 10
#define MECH_READOUT_CELL_SEGMENT_WIDTH 2
#define MECH_READOUT_CELL_STEP 3
#define MECH_READOUT_ITEM_LEFT 6
#define MECH_READOUT_ITEM_RIGHT 27
#define MECH_READOUT_ITEM_FILL_LEFT 7
#define MECH_READOUT_ITEM_FILL_RIGHT 26
#define MECH_READOUT_ITEM_BAR_Y 4
#define MECH_READOUT_ITEM_SHADE_BOTTOM 4
#define MECH_READOUT_ITEM_SHADE_TOP 29
#define MECH_READOUT_ITEM_CORNER_TOP 30
#define MECH_READOUT_ITEM_CORNER_BOTTOM 3
#define MECH_READOUT_CORNER_LEFT 3
#define MECH_READOUT_CORNER_RIGHT 30
#define MECH_READOUT_CORNER_ARM 5
#define MECH_READOUT_CHECK_X 14
#define MECH_READOUT_CHECK_Y 8
#define MECH_READOUT_TEXT_Y 5
#define MECH_READOUT_FONT 'icons/ui/font_8x8.dmi'
#define MECH_READOUT_FONT_SPACING 5
#define MECH_READOUT_SHADE_COLOR rgb(8, 15, 22, 113)
#define MECH_READOUT_SHADOW "#0b1218"
#define MECH_READOUT_TRACK "#49525a"
#define MECH_READOUT_CRITICAL "#ff8581"
#define MECH_READOUT_WARNING "#ffc477"
#define MECH_READOUT_HEALTH "#f5fafc"
#define MECH_READOUT_CELL "#c0dbe5"
#define MECH_READOUT_SELECTED "#f5fafc"
#define MECH_READOUT_READY "#f5fafc"
#define MECH_READOUT_TEXT_COLOR "#f5fafc"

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

/obj/abstract/screen/movable/spell_master/proc/create_spell_button(var/spell/spell)
	return new /obj/abstract/screen/spell

/// Called from Login() after the generic pass has re-added this master to the
/// holder's screen, so a subclass can reconnect controls that need a logged-in holder.
/obj/abstract/screen/movable/spell_master/proc/on_holder_login(mob/holder_mob)
	return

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
	usr.client?.tooltips.show(src, mouse=params, title=name, content="Click and drag while closed to move this around the screen")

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

	var/obj/abstract/screen/spell/newscreen = create_spell_button(spell)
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
	var/action_readout_timer = TIMER_ID_NULL

	//open and close states are defined later
	override_icon = 'icons/mecha/mecha.dmi'
	screen_loc = ui_alien_master

/obj/abstract/screen/movable/spell_master/mech/create_spell_button(var/spell/spell)
	if(istype(spell, /spell/mech))
		var/spell/mech/mech_spell = spell
		if(mech_spell.linked_equipment)
			return new /obj/abstract/screen/spell/mech_equipment
	return ..()

/obj/abstract/screen/movable/spell_master/mech/proc/get_linked_mech()
	for(var/obj/abstract/screen/spell/mech_equipment/equipment_button in spell_objects)
		if(equipment_button.linked_mech())
			return equipment_button.linked_mech()
	for(var/obj/abstract/screen/spell/spell_button in spell_objects)
		if(istype(spell_button.spell, /spell/mech))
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

/obj/abstract/screen/movable/spell_master/mech/on_holder_login(mob/pilot)
	if(!is_current_mech_pilot(pilot))
		return
	if(pilot.client)
		pilot.client.screen += src
	toggle_open(2)

/obj/abstract/screen/movable/spell_master/mech/on_holder_logout(mob/pilot)
	stop_action_readout_updates()

/obj/abstract/screen/movable/spell_master/mech/proc/update_mech_readout()
	var/obj/mecha/mech = get_linked_mech()
	if(!mech || QDELETED(mech) || !is_current_mech_pilot(spell_holder))
		if(mech_readout_icon)
			overlays -= mech_readout_icon
			mech_readout_icon = null
		return

	var/icon/readout = icon('icons/mecha/mech_action_overlay.dmi', "blank")

	// Upper spar: continuous integrity rail with a recessed shadow and end caps.
	var/integrity = readout_integrity_percent(mech)
	var/integrity_color = integrity <= MECH_READOUT_HEALTH_CRITICAL ? MECH_READOUT_CRITICAL : integrity <= MECH_READOUT_HEALTH_WARNING ? MECH_READOUT_WARNING : MECH_READOUT_HEALTH
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_LEFT, MECH_READOUT_HEALTH_Y - 1, MECH_READOUT_RIGHT, MECH_READOUT_HEALTH_Y - 1)
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_LEFT, MECH_READOUT_HEALTH_Y + 1, MECH_READOUT_RIGHT, MECH_READOUT_HEALTH_Y + 1)
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_LEFT + 1, MECH_READOUT_HEALTH_Y, MECH_READOUT_LEFT + 1, MECH_READOUT_HEALTH_Y)
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_RIGHT - 1, MECH_READOUT_HEALTH_Y, MECH_READOUT_RIGHT - 1, MECH_READOUT_HEALTH_Y)
	readout.DrawBox(MECH_READOUT_HEALTH, MECH_READOUT_LEFT, MECH_READOUT_HEALTH_Y - 1, MECH_READOUT_LEFT, MECH_READOUT_HEALTH_Y + 1)
	readout.DrawBox(MECH_READOUT_HEALTH, MECH_READOUT_RIGHT, MECH_READOUT_HEALTH_Y - 1, MECH_READOUT_RIGHT, MECH_READOUT_HEALTH_Y + 1)
	readout.DrawBox(MECH_READOUT_TRACK, MECH_READOUT_RAIL_LEFT, MECH_READOUT_HEALTH_Y, MECH_READOUT_RAIL_RIGHT, MECH_READOUT_HEALTH_Y)
	var/rail_length = MECH_READOUT_RAIL_RIGHT - MECH_READOUT_RAIL_LEFT + 1
	var/filled = clamp(round(rail_length * integrity / 100), 0, rail_length)
	if(integrity > 0 && !filled)
		filled = 1
	if(filled)
		readout.DrawBox(integrity_color, MECH_READOUT_RAIL_LEFT, MECH_READOUT_HEALTH_Y, MECH_READOUT_RAIL_LEFT + filled - 1, MECH_READOUT_HEALTH_Y)

	// Lower spar: ten matching power segments in their own dark rail.
	var/cell_percent = readout_cell_percent(mech)
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_POWER_LEFT, MECH_READOUT_CELL_Y - 1, MECH_READOUT_POWER_RIGHT, MECH_READOUT_CELL_Y - 1)
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_POWER_LEFT, MECH_READOUT_CELL_Y + 1, MECH_READOUT_POWER_RIGHT, MECH_READOUT_CELL_Y + 1)
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_POWER_LEFT, MECH_READOUT_CELL_Y, MECH_READOUT_POWER_RIGHT, MECH_READOUT_CELL_Y)
	if(isnull(cell_percent))
		// A red cross over the dark rail marks a missing cell; 0% stays an uncrossed rail.
		readout.DrawBox(MECH_READOUT_CRITICAL, MECH_READOUT_POWER_LEFT + 1, MECH_READOUT_CELL_Y - 1, MECH_READOUT_POWER_LEFT + 1, MECH_READOUT_CELL_Y + 1)
		readout.DrawBox(MECH_READOUT_CRITICAL, MECH_READOUT_POWER_LEFT, MECH_READOUT_CELL_Y, MECH_READOUT_POWER_LEFT + 2, MECH_READOUT_CELL_Y)
	else
		var/segments = clamp(round(MECH_READOUT_CELL_SEGMENTS * cell_percent / 100), 0, MECH_READOUT_CELL_SEGMENTS)
		if(cell_percent > 0 && !segments)
			segments = 1
		var/segment_color = cell_percent <= MECH_READOUT_CELL_LOW ? MECH_READOUT_CRITICAL : cell_percent <= MECH_READOUT_HEALTH_WARNING ? MECH_READOUT_WARNING : MECH_READOUT_CELL
		for(var/segment in 1 to MECH_READOUT_CELL_SEGMENTS)
			var/segment_x = MECH_READOUT_POWER_LEFT + (segment - 1) * MECH_READOUT_CELL_STEP
			readout.DrawBox(segment <= segments ? segment_color : MECH_READOUT_TRACK, segment_x, MECH_READOUT_CELL_Y, segment_x + MECH_READOUT_CELL_SEGMENT_WIDTH - 1, MECH_READOUT_CELL_Y)

	if(mech_readout_icon)
		overlays -= mech_readout_icon
	mech_readout_icon = readout
	overlays += mech_readout_icon

/// Chassis integrity as the existing get_health() percentage, clamped for the rail.
/// Null when there is no chassis to read; a real 0% is still a number.
/obj/abstract/screen/movable/spell_master/mech/proc/readout_integrity_percent(obj/mecha/mech)
	if(!mech || QDELETED(mech))
		return null
	return clamp(round(mech.get_health()), 0, 100)

/// Cell charge for the cell rail, or null when there is no usable installed cell.
/// This intentionally reads the chassis cell only: shared power (a relay) can keep a
/// module available with no cell, but that is not a cell charge reading.
/obj/abstract/screen/movable/spell_master/mech/proc/readout_cell_percent(obj/mecha/mech)
	if(!mech || QDELETED(mech) || !mech.cell || QDELETED(mech.cell))
		return null
	return clamp(round(mech.cell.percent()), 0, 100)

/obj/abstract/screen/movable/spell_master/mech/proc/start_action_readout_updates()
	if(action_readout_timer != TIMER_ID_NULL || !showing || !spell_holder?.client || !(src in spell_holder.client.screen))
		return
	action_readout_timer = addtimer(new /callback(src, nameof(src::update_action_readouts())), MECH_READOUT_UPDATE_INTERVAL, TIMER_LOOP | TIMER_STOPPABLE)
	update_action_readouts()

/obj/abstract/screen/movable/spell_master/mech/proc/stop_action_readout_updates()
	if(action_readout_timer != TIMER_ID_NULL)
		deltimer(action_readout_timer)
		action_readout_timer = TIMER_ID_NULL
	if(mech_readout_icon)
		overlays -= mech_readout_icon
		mech_readout_icon = null
	for(var/obj/abstract/screen/spell/mech_equipment/equipment_button in spell_objects)
		equipment_button.clear_action_readout()

/obj/abstract/screen/movable/spell_master/mech/proc/update_action_readouts()
	if(!showing || !spell_holder?.client || !(src in spell_holder.client.screen))
		stop_action_readout_updates()
		return
	update_mech_readout()
	for(var/obj/abstract/screen/spell/mech_equipment/equipment_button in spell_objects)
		equipment_button.update_action_readout()

/obj/abstract/screen/movable/spell_master/mech/toggle_open(var/forced_state = 0)
	..()
	if(showing)
		start_action_readout_updates()
	else
		stop_action_readout_updates()

/obj/abstract/screen/movable/spell_master/mech/Destroy()
	stop_action_readout_updates()
	..()

// The approved strip's fourth state is an illustrative read-only co-pilot view.
// This branch has no co-pilot readout and adds no pAI control system: only the
// seated pilot's own buttons are rendered.
/obj/abstract/screen/spell/mech_equipment
	var/icon/action_readout_icon

/// Draws a stepped selection bracket: a one-pixel white L on the corner path,
/// with its one-pixel shadow outside it (away from the button centre).
/// x_dir and y_dir point inward.
/obj/abstract/screen/spell/mech_equipment/proc/draw_selection_corner(var/icon/canvas, var/x, var/y, var/x_dir, var/y_dir)
	if(!canvas)
		return
	var/long_x = x + x_dir * (MECH_READOUT_CORNER_ARM - 1)
	var/long_y = y + y_dir * (MECH_READOUT_CORNER_ARM - 1)
	canvas.DrawBox(MECH_READOUT_SHADOW, min(x - x_dir, long_x), y - y_dir, max(x - x_dir, long_x), y - y_dir)
	canvas.DrawBox(MECH_READOUT_SHADOW, x - x_dir, min(y - y_dir, long_y), x - x_dir, max(y - y_dir, long_y))
	canvas.DrawBox(MECH_READOUT_SELECTED, min(x, long_x), y, max(x, long_x), y)
	canvas.DrawBox(MECH_READOUT_SELECTED, x, min(y, long_y), x, max(y, long_y))

/// Draws digits and dots with the repository's existing 8x8 bitmap font.
/// The glyph pixels are plotted one by one: inserting a glyph icon would merge
/// its DMI states into the readout icon and change the readout's dimensions.
/obj/abstract/screen/spell/mech_equipment/proc/draw_bitmap_text(var/icon/canvas, var/text, var/x, var/y)
	if(!canvas || !text)
		return
	for(var/index = 1 to length(text))
		var/character = copytext(text, index, index + 1)
		var/icon/glyph = icon(MECH_READOUT_FONT, character)
		var/glyph_x = x + (index - 1) * MECH_READOUT_FONT_SPACING
		for(var/gx in 1 to glyph.Width())
			for(var/gy in 1 to glyph.Height())
				if(!glyph.GetPixel(gx, gy))
					continue
				canvas.DrawBox(MECH_READOUT_SHADOW, glyph_x + gx, y + gy - 2, glyph_x + gx, y + gy - 2)
				canvas.DrawBox(MECH_READOUT_TEXT_COLOR, glyph_x + gx - 1, y + gy - 1, glyph_x + gx - 1, y + gy - 1)

/obj/abstract/screen/spell/mech_equipment/proc/linked_mech()
	if(!istype(spell, /spell/mech))
		return null
	var/spell/mech/mech_spell = spell
	if(!mech_spell.linked_mech || QDELETED(mech_spell.linked_mech))
		return null
	return mech_spell.linked_mech

/obj/abstract/screen/spell/mech_equipment/proc/update_action_readout()
	if(!istype(spell, /spell/mech))
		clear_action_readout()
		return
	var/spell/mech/mech_spell = spell
	var/obj/mecha/mech = linked_mech()
	var/obj/item/mecha_parts/mecha_equipment/equipment = mech_spell.linked_equipment
	if(!mech || !equipment || QDELETED(equipment) || !(equipment in mech.equipment) || mech.occupant != spellmaster?.spell_holder)
		clear_action_readout()
		return

	var/icon/readout = icon('icons/mecha/mech_action_overlay.dmi', "blank")
	var/selected = (mech.selected == equipment) ? TRUE : FALSE
	var/remaining = equipment.get_cooldown_remaining()
	var/cooldown = (remaining > 0) ? TRUE : FALSE
	var/available = action_available()
	var/sweep_width = MECH_READOUT_ITEM_FILL_RIGHT - MECH_READOUT_ITEM_FILL_LEFT + 1
	var/progress = cooldown ? (equipment.equip_cooldown > 0 ? clamp(1 - (remaining / equipment.equip_cooldown), 0, 1) : 0) : 1
	var/sweep_x = MECH_READOUT_ITEM_FILL_LEFT + round(sweep_width * progress)

	if(cooldown)
		// Inward shading ends where the inset progress line ends.
		if(sweep_x <= MECH_READOUT_RIGHT)
			readout.DrawBox(MECH_READOUT_SHADE_COLOR, sweep_x, MECH_READOUT_ITEM_SHADE_BOTTOM, MECH_READOUT_RIGHT, MECH_READOUT_ITEM_SHADE_TOP)

	// Bottom rail: full white when ready, amber up to the sweep while cooling.
	readout.DrawBox(MECH_READOUT_SHADOW, MECH_READOUT_ITEM_LEFT, MECH_READOUT_ITEM_BAR_Y - 1, MECH_READOUT_ITEM_RIGHT, MECH_READOUT_ITEM_BAR_Y + 1)
	if(cooldown)
		if(sweep_x > MECH_READOUT_ITEM_FILL_LEFT)
			readout.DrawBox(MECH_READOUT_WARNING, MECH_READOUT_ITEM_FILL_LEFT, MECH_READOUT_ITEM_BAR_Y, sweep_x - 1, MECH_READOUT_ITEM_BAR_Y)
	else
		readout.DrawBox(MECH_READOUT_READY, MECH_READOUT_ITEM_FILL_LEFT, MECH_READOUT_ITEM_BAR_Y, MECH_READOUT_ITEM_FILL_RIGHT, MECH_READOUT_ITEM_BAR_Y)

	if(selected)
		draw_selection_corner(readout, MECH_READOUT_CORNER_LEFT, MECH_READOUT_ITEM_CORNER_TOP, 1, -1)
		draw_selection_corner(readout, MECH_READOUT_CORNER_RIGHT, MECH_READOUT_ITEM_CORNER_TOP, -1, -1)
		draw_selection_corner(readout, MECH_READOUT_CORNER_LEFT, MECH_READOUT_ITEM_CORNER_BOTTOM, 1, 1)
		draw_selection_corner(readout, MECH_READOUT_CORNER_RIGHT, MECH_READOUT_ITEM_CORNER_BOTTOM, -1, 1)

	if(available && !cooldown)
		for(var/point in list(list(MECH_READOUT_CHECK_X, MECH_READOUT_CHECK_Y), list(MECH_READOUT_CHECK_X + 1, MECH_READOUT_CHECK_Y - 1), list(MECH_READOUT_CHECK_X + 2, MECH_READOUT_CHECK_Y - 2), list(MECH_READOUT_CHECK_X + 3, MECH_READOUT_CHECK_Y - 1), list(MECH_READOUT_CHECK_X + 4, MECH_READOUT_CHECK_Y), list(MECH_READOUT_CHECK_X + 5, MECH_READOUT_CHECK_Y + 1)))
			readout.DrawBox(MECH_READOUT_SHADOW, point[1] + 1, point[2], point[1] + 1, point[2])
			readout.DrawBox(MECH_READOUT_READY, point[1], point[2], point[1], point[2])

	if(cooldown)
		var/countdown = "[round(remaining / (1 SECONDS), 0.1)]"
		var/text_width = (length(countdown) - 1) * MECH_READOUT_FONT_SPACING + 6
		draw_bitmap_text(readout, countdown, max(1, round((WORLD_ICON_SIZE - text_width) / 2) + 1), MECH_READOUT_TEXT_Y)

	if(action_readout_icon)
		overlays -= action_readout_icon
	action_readout_icon = readout
	overlays += action_readout_icon

/obj/abstract/screen/spell/mech_equipment/proc/action_available()
	var/obj/mecha/mech = linked_mech()
	if(!mech || !istype(spell, /spell/mech) || mech.occupant != spellmaster?.spell_holder)
		return FALSE
	var/spell/mech/mech_spell = spell
	var/obj/item/mecha_parts/mecha_equipment/equipment = mech_spell.linked_equipment
	if(!equipment || QDELETED(equipment) || !(equipment in mech.equipment) || equipment.crit_fail)
		return FALSE
	// Pure readiness poll: is_ready() can clear the cooldown flag and send cockpit updates.
	// is_ready_pure() also keeps a module busy for reasons other than a cooldown (scythe,
	// loaded sleeper) while still treating an elapsed cooldown as usable.
	if(!equipment.is_ready_pure())
		return FALSE
	if(!mech_spell.is_readout_ready(spellmaster?.spell_holder))
		return FALSE
	if(equipment.energy_drain && !mech.has_charge(equipment.energy_drain))
		return FALSE
	return TRUE

/obj/abstract/screen/spell/mech_equipment/proc/clear_action_readout()
	maptext = null
	if(action_readout_icon)
		overlays -= action_readout_icon
		action_readout_icon = null

/obj/abstract/screen/spell/mech_equipment/Destroy()
	clear_action_readout()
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
