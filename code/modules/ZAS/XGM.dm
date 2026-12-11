/var/datum/xgm_data/XGM = new()

/datum/xgm_data
	// Maps gas ID to gas datum.
	var/list/gases = list()
	// Maps gas ID to gas datum, including only gases that have the XGM_GAS_NOTEWORTHY flag.
	var/list/noteworthy_gases = list()
	// The friendly, human-readable name for the gas.
	var/list/name = list()
	// Shorter and HTML formatted name of the gas, falls back to regular name if no short name is given.
	var/list/short_name = list()
	// Specific heat of the gas. Used for calculating heat capacity.
	var/list/specific_heat = list()
	// Molar mass of the gas. Reserved for specific entropy; not currently consumed.
	var/list/molar_mass = list()
	// Tile overlay of the gas if it has one.
	var/list/tile_overlay = list()
	// Overlay limits for the gas. There must be strictly more than this many moles per liter for the overlay to appear.
	var/list/overlay_limit = list()
	// Bit for each gas that has ever been visible. Zones combine them into their graphic var.
	// A gas keeps its bit when it loses its overlay, so bits are never reused or stale.
	var/list/overlay_flags = list()
	var/next_overlay_flag = 1
	// Flags of the gas.
	var/list/flags = list()

	// All possible gas reactions in no particular order.
	var/list/reactions = list()

/datum/xgm_data/New()
	for(var/p in subtypesof(/datum/gas))
		var/datum/gas/gas = new p()

		if(!add(gas))
			stack_trace("Could not register gas '[gas.id]' from typepath '[p]': invalid or duplicate id, or more than XGM_MAX_GASES gases")
	for(var/reaction_path in subtypesof(/datum/gas_reaction))
		reactions += new reaction_path

/datum/xgm_data/proc/add(var/datum/gas/gas)
	if(!gas || !gas.id)
		return FALSE
	if(gases[gas.id])
		return FALSE
	return update(gas)

/datum/xgm_data/proc/update(var/datum/gas/gas)
	if(!gas || !gas.id)
		return FALSE
	if(!gases[gas.id] && gases.len >= XGM_MAX_GASES)
		return FALSE
	gases[gas.id] = gas
	if(gas.flags & XGM_GAS_NOTEWORTHY)
		noteworthy_gases[gas.id] = gas
	else
		noteworthy_gases.Remove(gas.id)
	name[gas.id] = gas.name
	short_name[gas.id] = gas.short_name || gas.name
	specific_heat[gas.id] = gas.specific_heat
	molar_mass[gas.id] = gas.molar_mass
	flags[gas.id] = gas.flags
	if(gas.tile_overlay?.len && isnum(gas.overlay_limit))
		//At most XGM_MAX_GASES gases each take one bit, so this stays within 24 bits.
		if(!overlay_flags[gas.id])
			overlay_flags[gas.id] = next_overlay_flag
			next_overlay_flag <<= 1
		tile_overlay[gas.id] = gas.tile_overlay
		overlay_limit[gas.id] = gas.overlay_limit
	else
		tile_overlay.Remove(gas.id)
		overlay_limit.Remove(gas.id)
	return TRUE

/datum/xgm_data/proc/update_id(var/id)
	if(gases[id])
		return update(gases[id])
	return FALSE

/datum/xgm_data/proc/update_all()
	for(var/id in gases)
		update_id(id)


// Debug-only panel. Runtime gas edits are not persisted across rounds.
/datum/xgm_data/ui_interact(mob/user, ui_key = "main", var/datum/nanoui/ui = null, var/force_open = NANOUI_FOCUS)
	if(!user || !user.check_rights(R_VAREDIT))
		return

	var/list/data = list()
	var/list/data_gases = list()
	for(var/g in gases)
		var/list/L = list()
		L["id"] = g
		L["name"] = name[g]
		data_gases[++data_gases.len] = L //We have to use this syntax because += will concatenate the lists instead.
	data["gases"] = data_gases

	//Everything below this point is taken directly from an example implementation, other than the args to create the new UI.
	ui = nanomanager.try_update_ui(user, src, ui_key, ui, data, force_open)

	if (!ui)
		// The ui does not exist, so we'll create a new one.
		ui = new(user, src, ui_key, "XGM_data.tmpl", "XGM Debug Panel", 550, 410, ignore_distance = TRUE)
		// When the UI is first opened this is the data it will use.
		ui.set_initial_data(data)
		// Open the new ui window.
		ui.open()
		// Auto update every Master Controller tick.
		ui.set_auto_update(1)

/datum/xgm_data/Topic(href, href_list)
	if(..())
		return TRUE
	if(!check_rights(R_VAREDIT)) //Can't do anything useful with this without +VAREDIT anyway
		return FALSE

	if(href_list["edit"])
		usr.client.debug_variables(gases[href_list["edit"]])
		return TRUE

	if(href_list["update"])
		update_id(href_list["update"])
		return TRUE

	if(href_list["create"])
		if(gases.len >= XGM_MAX_GASES)
			alert("XGM is limited to [XGM_MAX_GASES] gases because of how tile overlays are tracked. See XGM_MAX_GASES.", "Too many gases")
			return TRUE
		var/id = input("Enter new gasid") as text|null
		if(!isnull(id))
			id = trim(id)
			if(!id)
				alert("Gas id cannot be empty.", "Invalid gasid")
			else if(gases[id])
				alert("That gasid is already used.", "Duplicate gasid")
			else
				var/datum/gas/G = new()
				G.id = id
				add(G)
		return TRUE
