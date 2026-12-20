/datum/unit_test/mecha_generator_button/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/G = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)

	if(M.selected != G)
		TEST_FAIL("The generator did not become selected when attached.")
	M.selected = null

	G.activate()
	if(M.selected != G)
		TEST_FAIL("Pressing the generator's action button did not select it.")
	if(G.active)
		TEST_FAIL("Pressing the generator's action button toggled it on immediately instead of selecting it.")

	G.alt_action()
	if(!G.active)
		TEST_FAIL("Pressing the selected generator's action button did not turn it on.")
	G.alt_action()
	if(G.active)
		TEST_FAIL("Pressing the selected generator's action button again did not turn it off.")

/// TRUE when the pixel is inside the inclusive box.
/proc/unit_test_mecha_pixel_in_box(var/px, var/py, var/x1, var/y1, var/x2, var/y2)
	return (px >= x1) && (px <= x2) && (py >= y1) && (py <= y2)

/// Describes the first non-zero pixel outside every box, or null when the icon only drew inside them.
/proc/unit_test_mecha_stray_pixel(var/icon/probe, var/list/boxes)
	for(var/px in 1 to WORLD_ICON_SIZE)
		for(var/py in 1 to WORLD_ICON_SIZE)
			if(!probe.GetPixel(px, py))
				continue
			var/allowed = FALSE
			for(var/list/box in boxes)
				if(unit_test_mecha_pixel_in_box(px, py, box[1], box[2], box[3], box[4]))
					allowed = TRUE
					break
			if(!allowed)
				return "[px],[py]"
	return null

/datum/unit_test/mecha_action_readouts/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot_mob = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot_mob
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)

	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot_mob.spell_masters)
		master = candidate
	if(!master)
		TEST_FAIL("Attaching mech equipment did not register the existing Mech Modules spell master.")
		return

	var/obj/abstract/screen/spell/mech_equipment/button = D.linked_spell.connected_button
	if(!istype(button))
		TEST_FAIL("Mech equipment did not receive the specialized readout screen button.")
		return

	if(!master.is_current_mech_pilot(pilot_mob))
		TEST_FAIL("The mech master did not recognize its seated pilot.")
	if(master.is_current_mech_pilot(null))
		TEST_FAIL("The mech master treated null as a current pilot while one was seated.")

	// icon() hands back an icon object even for a state the file does not have, so the real
	// validation is dimensions and pixels below, not a null check on its result.
	var/icon/blank_probe = icon('icons/mecha/mech_action_overlay.dmi', "blank")
	if(isnull(blank_probe))
		TEST_FAIL("The action-readout overlay resource did not load as a DM icon.")
		return
	if(blank_probe.Width() != WORLD_ICON_SIZE || blank_probe.Height() != WORLD_ICON_SIZE)
		TEST_FAIL("The action-readout overlay is [blank_probe.Width()]x[blank_probe.Height()], not the native [WORLD_ICON_SIZE]x[WORLD_ICON_SIZE] button size.")
		return

	master.update_mech_readout()
	button.update_action_readout()
	var/icon/master_icon = master.mech_readout_icon
	var/icon/button_icon = button.action_readout_icon
	if(isnull(master_icon) || isnull(button_icon))
		TEST_FAIL("The readout did not produce an icon for a healthy piloted mech.")
		return
	if(master_icon.Width() != WORLD_ICON_SIZE || master_icon.Height() != WORLD_ICON_SIZE)
		TEST_FAIL("The mech master readout is not confined to its native button dimensions.")
	if(button_icon.Width() != WORLD_ICON_SIZE || button_icon.Height() != WORLD_ICON_SIZE)
		TEST_FAIL("The equipment readout is not confined to its native button dimensions.")
	if(!button_icon.GetPixel(MECH_READOUT_CHECK_X, MECH_READOUT_CHECK_Y))
		TEST_FAIL("An available equipment button did not draw its ready check.")
	var/ready_fill_pixel = button_icon.GetPixel(MECH_READOUT_ITEM_FILL_LEFT, MECH_READOUT_ITEM_BAR_Y)
	if(!ready_fill_pixel)
		TEST_FAIL("A ready equipment button did not draw its full bottom ready bar.")
	for(var/pixel in 1 to MECH_READOUT_EDGE_INSET)
		for(var/axis in 1 to WORLD_ICON_SIZE)
			if(master_icon.GetPixel(pixel, axis) || master_icon.GetPixel(WORLD_ICON_SIZE + 1 - pixel, axis) || master_icon.GetPixel(axis, pixel) || master_icon.GetPixel(axis, WORLD_ICON_SIZE + 1 - pixel))
				TEST_FAIL("A mech master readout pixel fell within the required [MECH_READOUT_EDGE_INSET]-pixel edge inset.")
				break
			if(button_icon.GetPixel(pixel, axis) || button_icon.GetPixel(WORLD_ICON_SIZE + 1 - pixel, axis) || button_icon.GetPixel(axis, pixel) || button_icon.GetPixel(axis, WORLD_ICON_SIZE + 1 - pixel))
				TEST_FAIL("An equipment readout pixel fell within the required [MECH_READOUT_EDGE_INSET]-pixel edge inset: inset [pixel], axis [axis].")
				break

	// A healthy, fully charged mech must actually paint its two rails, and nothing outside them.
	if(!master_icon.GetPixel(MECH_READOUT_LEFT, MECH_READOUT_HEALTH_Y))
		TEST_FAIL("The full-integrity health rail did not draw its first pixel.")
	if(!master_icon.GetPixel(MECH_READOUT_LEFT, MECH_READOUT_CELL_Y))
		TEST_FAIL("The full cell rail did not draw its first pixel.")
	var/stray = unit_test_mecha_stray_pixel(master_icon, list(
		list(MECH_READOUT_LEFT, MECH_READOUT_HEALTH_Y - 1, MECH_READOUT_RIGHT, MECH_READOUT_HEALTH_Y + 1),
		list(MECH_READOUT_POWER_LEFT, MECH_READOUT_CELL_Y - 1, MECH_READOUT_POWER_RIGHT, MECH_READOUT_CELL_Y + 1),
	))
	if(stray)
		TEST_FAIL("The mech master readout drew a floating pixel outside its rails at [stray].")
	var/master_overlay_count = master.overlays.len
	master.update_mech_readout()
	if(master.overlays.len != master_overlay_count)
		TEST_FAIL("Repeated master refreshes accumulated readout overlays.")

	if(master.readout_integrity_percent(M) != 100)
		TEST_FAIL("A healthy Ripley did not render a clamped 100% integrity value.")
	if(!isnull(master.readout_integrity_percent(null)))
		TEST_FAIL("A missing chassis was reported as a numeric integrity value.")
	M.health = -initial(M.health)
	if(master.readout_integrity_percent(M) != 0)
		TEST_FAIL("Negative mech health was not clamped to zero for the readout.")
	M.health = initial(M.health) * 0.25
	if(master.readout_integrity_percent(M) != 25)
		TEST_FAIL("The readout did not track the current damaged health percentage.")
	M.health = initial(M.health) * 2
	if(master.readout_integrity_percent(M) != 100)
		TEST_FAIL("Integrity above full health was not clamped to 100.")
	M.health = initial(M.health) * 0.5
	if(master.readout_integrity_percent(M) != clamp(round(M.get_health()), 0, 100))
		TEST_FAIL("The readout did not use the chassis's own get_health() percentage.")
	M.health = initial(M.health)

	var/obj/item/weapon/cell/saved_cell = M.cell
	M.cell = null
	if(!isnull(master.readout_cell_percent(M)))
		TEST_FAIL("A missing mech cell was reported as a numeric charge value.")
	master.update_mech_readout()
	M.cell = saved_cell
	M.cell.charge = 0
	if(master.readout_cell_percent(M) != 0)
		TEST_FAIL("An installed empty cell was not distinguished from a missing cell.")
	M.cell.charge = M.cell.maxcharge * 0.08
	if(master.readout_cell_percent(M) != 8)
		TEST_FAIL("Low cell charge was not represented as its actual percentage.")
	M.cell.charge = M.cell.maxcharge
	if(master.readout_cell_percent(M) != 100)
		TEST_FAIL("A full cell was not represented as 100%.")
	var/obj/item/weapon/cell/deleted_cell = allocate(/obj/item/weapon/cell, T)
	M.cell = deleted_cell
	qdel(deleted_cell)
	if(!isnull(master.readout_cell_percent(M)))
		TEST_FAIL("A deleted cell was reported as a numeric charge value.")
	M.cell = saved_cell
	if(master.readout_cell_percent(M) < 0 || master.readout_cell_percent(M) > 100)
		TEST_FAIL("The cell readout escaped the 0–100% range.")

	if(M.selected != D)
		TEST_FAIL("The attached equipment was not shown as the selected module.")
	var/equip_ready_before = D.equip_ready
	var/cooldown_active_before = D.cooldown_active
	if(!button.action_available())
		TEST_FAIL("A ready, powered equipment button did not report its actual availability.")
	if(D.equip_ready != equip_ready_before || D.cooldown_active != cooldown_active_before)
		TEST_FAIL("A passive availability poll changed the module's ready/cooldown state.")

	var/spell/mech/unit_test_readout_probe/readout_probe = new(M, D)
	button.spell = readout_probe
	var/old_stat = pilot_mob.stat
	var/old_charge_counter = D.linked_spell.charge_counter
	var/old_selected = M.selected
	pilot_mob.stat = UNCONSCIOUS
	for(var/refresh in 1 to 10)
		button.update_action_readout()
	if(button.action_available() || readout_probe.cast_check_calls || M.selected != old_selected || D.linked_spell.charge_counter != old_charge_counter)
		TEST_FAIL("Passive HUD refresh called cast_check, treated an incapacitated pilot as ready, or changed spell/module state.")
	pilot_mob.stat = old_stat
	var/old_occupant = M.occupant
	M.occupant = null
	for(var/refresh in 1 to 10)
		button.update_action_readout()
	if(button.action_available() || readout_probe.cast_check_calls || M.selected != old_selected || D.linked_spell.charge_counter != old_charge_counter)
		TEST_FAIL("Passive HUD refresh treated a missing pilot as ready or changed spell/module state.")
	if(master.is_current_mech_pilot(null) || master.is_current_mech_pilot(pilot_mob))
		TEST_FAIL("An empty mech still reported a current pilot.")
	M.occupant = old_occupant
	button.spell = D.linked_spell
	qdel(readout_probe)

	// The readout shares the charge gate with the real cast path, including held-var costs.
	var/spell/mech/unit_test_holdvar_probe/holdvar_probe = new(M, D)
	button.spell = holdvar_probe
	var/old_nutrition = pilot_mob.nutrition
	pilot_mob.nutrition = holdvar_probe.holder_var_amount - 1
	var/nutrition_before = pilot_mob.nutrition
	if(holdvar_probe.is_readout_ready(pilot_mob))
		TEST_FAIL("A mech spell whose held reagent was below its cost still reported ready.")
	if(pilot_mob.nutrition != nutrition_before)
		TEST_FAIL("The readout changed the held variable it was only supposed to check.")
	if(holdvar_probe.check_charge(FALSE, pilot_mob, TRUE))
		TEST_FAIL("The silent charge check disagreed with its own held-var condition.")
	if(pilot_mob.nutrition != nutrition_before)
		TEST_FAIL("The silent charge check changed the held variable.")
	pilot_mob.nutrition = holdvar_probe.holder_var_amount
	nutrition_before = pilot_mob.nutrition
	if(!holdvar_probe.is_readout_ready(pilot_mob))
		TEST_FAIL("A mech spell whose held reagent met its cost did not report ready.")
	if(pilot_mob.nutrition != nutrition_before)
		TEST_FAIL("The readout consumed the held variable.")
	pilot_mob.nutrition = old_nutrition
	button.spell = D.linked_spell
	qdel(holdvar_probe)

	D.start_cooldown()
	if(D.equip_ready)
		TEST_FAIL("A started cooldown left the module flagged ready.")
	button.update_action_readout()
	var/icon/cooling_button_icon = button.action_readout_icon
	if(!cooling_button_icon || D.get_cooldown_remaining() <= 0)
		TEST_FAIL("A cooling equipment button did not show its actual remaining cooldown.")
	else
		var/cooling_fill_pixel = cooling_button_icon.GetPixel(MECH_READOUT_ITEM_FILL_LEFT, MECH_READOUT_ITEM_BAR_Y)
		if(!cooling_fill_pixel || cooling_fill_pixel == ready_fill_pixel)
			TEST_FAIL("The cooling progress bar was not drawn in its own colour.")
	if(button.action_available())
		TEST_FAIL("A cooling equipment button reported available.")
	var/overlay_count = button.overlays.len
	button.update_action_readout()
	if(button.overlays.len != overlay_count)
		TEST_FAIL("Repeated readout refreshes accumulated equipment-button overlays.")

	// Let the chassis cooldown elapse without running the refresh callback: the readout must
	// treat it as usable instead of staying busy forever on a stale equip_ready.
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	if(D.equip_ready)
		TEST_FAIL("The test expected the refresh callback to still be pending.")
	if(!button.action_available())
		TEST_FAIL("The readout stayed busy after the cooldown elapsed.")
	if(!D.is_ready_pure())
		TEST_FAIL("The pure readiness check did not treat an elapsed cooldown as usable.")
	button.update_action_readout()
	if(button.action_readout_icon.GetPixel(MECH_READOUT_ITEM_FILL_LEFT, MECH_READOUT_ITEM_BAR_Y) != ready_fill_pixel)
		TEST_FAIL("A ready equipment button did not restore its full ready bar.")
	D.refresh_ready_state()
	if(!D.equip_ready)
		TEST_FAIL("The refresh callback did not restore the module's ready state.")

	// A module can be busy without any cooldown: scythe.dm's weed loop does exactly this.
	D.set_ready_state(0)
	if(D.get_cooldown_remaining() > 0 || D.cooldown_active)
		TEST_FAIL("The test expected a busy module with no active cooldown.")
	if(D.is_ready())
		TEST_FAIL("is_ready() reported a manually busy module as ready.")
	if(D.equip_ready)
		TEST_FAIL("is_ready() changed the manually busy module's ready state.")
	if(D.is_ready_pure())
		TEST_FAIL("The pure readiness check reported a manually busy module as ready.")
	if(button.action_available())
		TEST_FAIL("The equipment button reported available while its module was manually busy.")
	D.set_ready_state(1)

	M.selected = null
	D.linked_spell.cast(list(pilot_mob), pilot_mob)
	if(M.selected != D)
		TEST_FAIL("The spell button's existing cast behavior no longer selects its module.")
	M.selected = null
	pilot_mob.stat = UNCONSCIOUS
	D.linked_spell.perform(pilot_mob)
	if(M.selected || D.linked_spell.charge_counter != old_charge_counter)
		TEST_FAIL("An incapacitated pilot's real spell-button perform path bypassed its original cast denial.")
	pilot_mob.stat = old_stat
	M.selected = D

	master.showing = TRUE
	var/timer_id = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	master.action_readout_timer = timer_id
	master.toggle_open(1)
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("Closing the mech modules panel left its repeating readout timer active.")

	var/obj/mecha/working/ripley/mk2/other_mech = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/other_pilot_mob = allocate(/mob/living/carbon/human, T)
	other_mech.occupant = other_pilot_mob
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/other_drill = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, other_mech)
	var/obj/abstract/screen/movable/spell_master/mech/other_master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in other_pilot_mob.spell_masters)
		other_master = candidate
	if(!other_master || other_master == master || other_drill.linked_spell.connected_button == button)
		TEST_FAIL("Two mechs shared a master or equipment button instance.")
	else
		other_mech.health = 0
		other_master.update_mech_readout()
		if(other_master.readout_integrity_percent(other_mech) != 0 || master.readout_integrity_percent(M) != 100)
			TEST_FAIL("Updating one mech's health readout changed the other mech's state.")

	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	M.Exited(pilot_mob)
	if(!QDELETED(master))
		TEST_FAIL("Ejecting the pilot failed to remove the mech spell master and stop its timer.")
	D.detach()
	if(D.linked_spell || !QDELETED(button))
		TEST_FAIL("Detaching equipment left a stale spell button or linked spell.")

/datum/unit_test/mecha_action_readouts/lifecycle/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot_mob = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot_mob
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot_mob.spell_masters)
		master = candidate
	if(!master)
		TEST_FAIL("Attaching mech equipment did not register the existing Mech Modules spell master.")
		return
	var/obj/abstract/screen/spell/mech_equipment/button = D.linked_spell.connected_button
	if(!istype(button))
		TEST_FAIL("Mech equipment did not receive the specialized readout screen button.")
		return

	// The login hook keeps the seated pilot's master open and leaves a running readout timer alone.
	master.toggle_open(2)
	if(!master.showing)
		TEST_FAIL("The mech modules master did not open for its pilot.")
	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	var/running_timer = master.action_readout_timer
	master.on_holder_login(pilot_mob)
	if(!master.showing)
		TEST_FAIL("The login hook closed the mech modules master.")
	if(master.action_readout_timer != running_timer)
		TEST_FAIL("The login hook replaced or stopped the running readout timer.")

	// Logout stops the timer and clears the readout overlays.
	button.update_action_readout()
	master.update_mech_readout()
	master.on_holder_logout(pilot_mob)
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("Logging out left the readout timer running.")
	if(button.action_readout_icon || master.mech_readout_icon)
		TEST_FAIL("Logging out left readout overlays behind.")

	// Login's generic pass closes every master; the mech hook runs after it and reopens.
	master.toggle_open(1)
	if(master.showing)
		TEST_FAIL("The generic login pass did not close the mech modules master.")
	master.on_holder_login(pilot_mob)
	if(!master.showing)
		TEST_FAIL("The mech login hook ran before the generic close, so the master stayed closed.")

	// An empty mech with no pilot is not a pilot match (null == null used to pass).
	M.occupant = null
	if(master.is_current_mech_pilot(null))
		TEST_FAIL("is_current_mech_pilot(null) reported TRUE for an empty mech.")
	M.occupant = pilot_mob

	// Destroy stops the timer directly.
	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	qdel(master)
	if(!QDELETED(master))
		TEST_FAIL("The mech modules master was not deleted.")
	else if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("Destroy left the readout timer running.")
	qdel(button)
	D.detach()

// A loaded sleeper is busy with no cooldown at all: the readout must not call it available.
/datum/unit_test/mecha_action_readouts/equipment_busy/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/medical/odysseus/M = allocate(/obj/mecha/medical/odysseus, T)
	var/mob/living/carbon/human/pilot_mob = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot_mob
	var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/sleeper, M)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human, get_step(T, NORTH))
	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot_mob.spell_masters)
		master = candidate
	var/obj/abstract/screen/spell/mech_equipment/button = S.linked_spell?.connected_button
	if(!master || !istype(button))
		TEST_FAIL("The sleeper did not register its mech master and equipment button.")
		return

	// Start the real load action, then let its cooldown elapse and run the load callback.
	S.action(patient)
	if(!S.cooldown_active)
		TEST_FAIL("The sleeper load did not start a cooldown.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.sleeper_load_finished(patient, M.loc, patient.loc)
	if(S.occupant != patient)
		TEST_FAIL("The sleeper did not take its patient.")

	// Loaded patient: no cooldown entry, no active cooldown, equip_ready FALSE.
	// is_ready() returns FALSE here without changing anything; the pure check must match it.
	if(S.get_cooldown_remaining() > 0 || S.cooldown_active || S.equip_ready)
		TEST_FAIL("A loaded sleeper was not in the expected busy state (remaining [S.get_cooldown_remaining()], cooldown_active [S.cooldown_active], equip_ready [S.equip_ready]).")
	if(S.is_ready())
		TEST_FAIL("is_ready() reported a loaded sleeper as ready.")
	if(S.equip_ready)
		TEST_FAIL("is_ready() changed the loaded sleeper's ready state.")
	if(S.is_ready_pure())
		TEST_FAIL("The pure readiness check reported a loaded sleeper as ready.")
	if(button.action_available())
		TEST_FAIL("The sleeper's equipment button reported available while a patient was loaded.")

	S.go_out()
	if(S.occupant)
		TEST_FAIL("The sleeper kept its patient after ejecting.")
	if(!S.equip_ready || !S.is_ready_pure() || !S.is_ready())
		TEST_FAIL("Ejecting the patient did not restore the sleeper's ready state.")
	if(!button.action_available())
		TEST_FAIL("The sleeper's equipment button stayed unavailable after ejecting.")
	S.detach()

/// Widths of the runs along one icon row that differ from the run's separator pixel.
/proc/unit_test_mecha_row_runs(var/icon/probe, var/y, var/x1, var/x2, var/separator_x)
	var/list/runs = list()
	if(!probe)
		return runs
	var/separator = probe.GetPixel(separator_x, y)
	var/current = 0
	for(var/x in x1 to x2)
		if(probe.GetPixel(x, y) == separator)
			if(current)
				runs += current
				current = 0
		else
			current++
	if(current)
		runs += current
	return runs

// Composite layers are exported separately and combined by E:\Temp\opencode\mech-action-visual\compose.py:
// BYOND's icon.Insert merges the layers' DMI states into a multi-state atlas instead of one image.

// Structural parity with the approved v5 action strip
// (E:\Temp\opencode\vg-mech-ac6-grounded/render.py), quantised from its 64 px
// display canvas to the native 32 px button. Every expectation below is derived
// from that art, not from the current implementation.
/datum/unit_test/mecha_action_readouts/visual_parity/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot_mob = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot_mob
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot_mob.spell_masters)
		master = candidate
	if(!master)
		TEST_FAIL("Attaching mech equipment did not register the existing Mech Modules spell master.")
		return
	var/obj/abstract/screen/spell/mech_equipment/button = D.linked_spell.connected_button
	if(!istype(button))
		TEST_FAIL("Mech equipment did not receive the specialized readout screen button.")
		return
	if(M.selected != D || button.spell != D.linked_spell)
		TEST_FAIL("The preview needs the drill selected on its own button.")
	master.toggle_open(2)
	if(!master.showing || master.open_state != "[M.initial_icon]-open")
		TEST_FAIL("The mech master is not showing the open Ripley state ([master.open_state]).")

	master.update_mech_readout()
	button.update_action_readout()
	var/icon/master_icon = master.mech_readout_icon
	var/icon/button_icon = button.action_readout_icon
	if(!master_icon || !button_icon)
		TEST_FAIL("The readouts did not produce icons.")
		return

	// Master hull spar: render.py draws shadow rows at 64 px y=4/8, caps at x=5/58
	// and a 50 px rail, i.e. a recessed 1 px shadow around a capped rail at native size.
	var/hull_white = master_icon.GetPixel(MECH_READOUT_LEFT, MECH_READOUT_HEALTH_Y)
	var/hull_shadow_above = master_icon.GetPixel(MECH_READOUT_LEFT + 1, MECH_READOUT_HEALTH_Y - 1)
	var/hull_shadow_below = master_icon.GetPixel(MECH_READOUT_LEFT + 1, MECH_READOUT_HEALTH_Y + 1)
	var/hull_shadow_side = master_icon.GetPixel(MECH_READOUT_LEFT + 1, MECH_READOUT_HEALTH_Y)
	if(!hull_white || !hull_shadow_above || !hull_shadow_below || !hull_shadow_side)
		TEST_FAIL("The hull spar is missing its cap or recessed shadow (the old flat white band).")
	if(hull_shadow_above != hull_shadow_below || hull_shadow_above == hull_white)
		TEST_FAIL("The hull spar shadow is not a matching recess around the rail.")
	if(master_icon.GetPixel(MECH_READOUT_RIGHT, MECH_READOUT_HEALTH_Y) != hull_white)
		TEST_FAIL("The hull spar end caps are not symmetric.")
	if(master_icon.GetPixel(MECH_READOUT_RAIL_LEFT, MECH_READOUT_HEALTH_Y) != master_icon.GetPixel(MECH_READOUT_RAIL_RIGHT, MECH_READOUT_HEALTH_Y))
		TEST_FAIL("A full hull did not fill its whole rail.")

	// Master power rail: render.py skips every fifth pixel, so the rail is ten
	// 4 px segments at 64 px = ten 2 px segments with 1 px gaps at native size.
	var/list/segment_runs = unit_test_mecha_row_runs(master_icon, MECH_READOUT_CELL_Y, MECH_READOUT_POWER_LEFT, MECH_READOUT_POWER_RIGHT, MECH_READOUT_POWER_LEFT + MECH_READOUT_CELL_SEGMENT_WIDTH)
	if(segment_runs.len != MECH_READOUT_CELL_SEGMENTS)
		TEST_FAIL("The power rail has [segment_runs.len] visible segments, not the approved [MECH_READOUT_CELL_SEGMENTS] (the old code drew 8).")
	else
		for(var/index in 1 to segment_runs.len)
			if(segment_runs[index] != MECH_READOUT_CELL_SEGMENT_WIDTH)
				TEST_FAIL("Power segment [index] is [segment_runs[index]] px wide, not [MECH_READOUT_CELL_SEGMENT_WIDTH].")
	if(!master_icon.GetPixel(MECH_READOUT_POWER_LEFT, MECH_READOUT_CELL_Y - 1))
		TEST_FAIL("The power rail has no recessed shadow.")

	// A damaged hull keeps the recess but only fills part of the rail.
	M.health = initial(M.health) * 0.25
	master.update_mech_readout()
	master_icon = master.mech_readout_icon
	var/damaged_first = master_icon.GetPixel(MECH_READOUT_RAIL_LEFT, MECH_READOUT_HEALTH_Y)
	var/damaged_last = master_icon.GetPixel(MECH_READOUT_RAIL_RIGHT, MECH_READOUT_HEALTH_Y)
	if(!damaged_first || damaged_first == damaged_last || damaged_last == hull_white)
		TEST_FAIL("A damaged hull did not show a partial rail.")
	if(master_icon.GetPixel(MECH_READOUT_LEFT + 1, MECH_READOUT_HEALTH_Y - 1) != hull_shadow_above)
		TEST_FAIL("The damaged hull lost its recessed shadow.")
	M.health = initial(M.health)

	// Selected equipment: stepped shadowed corner brackets, not plain white blocks.
	var/corner_shadow = button_icon.GetPixel(MECH_READOUT_CORNER_LEFT - 1, MECH_READOUT_ITEM_CORNER_TOP)
	var/corner_white = button_icon.GetPixel(MECH_READOUT_CORNER_LEFT, MECH_READOUT_ITEM_CORNER_TOP)
	if(!corner_shadow || !corner_white || corner_shadow == corner_white)
		TEST_FAIL("The selected corner is not a shadowed stepped bracket.")
	if(!button_icon.GetPixel(MECH_READOUT_CORNER_RIGHT, MECH_READOUT_ITEM_CORNER_BOTTOM))
		TEST_FAIL("The bottom-right selected corner is missing.")

	// Ready: full bottom ready bar and the check mark.
	var/ready_bar_left = button_icon.GetPixel(MECH_READOUT_ITEM_FILL_LEFT, MECH_READOUT_ITEM_BAR_Y)
	var/ready_bar_right = button_icon.GetPixel(MECH_READOUT_ITEM_FILL_RIGHT, MECH_READOUT_ITEM_BAR_Y)
	if(!ready_bar_left || ready_bar_left != ready_bar_right)
		TEST_FAIL("The ready state has no full bottom ready bar (the old code drew none).")
	if(!button_icon.GetPixel(MECH_READOUT_ITEM_LEFT, MECH_READOUT_ITEM_BAR_Y - 1))
		TEST_FAIL("The bottom ready bar has no recessed shadow.")
	if(!button_icon.GetPixel(MECH_READOUT_CHECK_X, MECH_READOUT_CHECK_Y))
		TEST_FAIL("The ready check is missing.")

	// Actual icons exported from BYOND for the external 32 px / integer-2x preview:
	// the exact layers the screen object draws, bottom first.
	if(!fcopy(icon(master.icon, master.icon_state), "data/mech_readout_layer_master_base.png"))
		TEST_FAIL("Could not export the master base layer.")
	if(!fcopy(icon(master.override_icon, master.open_state), "data/mech_readout_layer_master_chassis.png"))
		TEST_FAIL("Could not export the master chassis layer.")
	if(!fcopy(master.mech_readout_icon, "data/mech_readout_overlay_master.png"))
		TEST_FAIL("Could not export the master readout overlay.")
	if(!fcopy(icon(button.icon, button.icon_state), "data/mech_readout_layer_button_base.png"))
		TEST_FAIL("Could not export the button base layer.")
	if(!fcopy(icon(D.linked_spell.override_icon, D.linked_spell.hud_state), "data/mech_readout_layer_button_drill.png"))
		TEST_FAIL("Could not export the button drill layer.")
	if(!fcopy(button.action_readout_icon, "data/mech_readout_overlay_button.png"))
		TEST_FAIL("Could not export the button readout overlay.")

	// Cooling: amber sweep bar plus legible bitmap countdown inside the button.
	D.start_cooldown()
	M.equipment_cooldowns["[D.type]"] = world.time + 12
	button.update_action_readout()
	var/icon/cooling_icon = button.action_readout_icon
	if(!cooling_icon)
		TEST_FAIL("The cooling readout did not produce an icon.")
		return
	var/amber_pixel = cooling_icon.GetPixel(MECH_READOUT_ITEM_FILL_LEFT, MECH_READOUT_ITEM_BAR_Y)
	if(!amber_pixel || amber_pixel == ready_bar_left)
		TEST_FAIL("The cooling bar is not drawn in the approved amber (the old code used white).")
	var/countdown = "1.2"
	var/text_origin_x = max(1, round((WORLD_ICON_SIZE - ((length(countdown) - 1) * MECH_READOUT_FONT_SPACING + 6)) / 2) + 1)
	if(cooling_icon.GetPixel(text_origin_x + 2, MECH_READOUT_TEXT_Y + 7) != hull_white)
		TEST_FAIL("The countdown text is missing from the button icon (the old code used tiny maptext).")
	if(cooling_icon.GetPixel(text_origin_x + 2, MECH_READOUT_TEXT_Y + 8) == hull_white)
		TEST_FAIL("The countdown text escaped its native bounds.")
	if(!fcopy(button.action_readout_icon, "data/mech_readout_overlay_cooling.png"))
		TEST_FAIL("Could not export the cooling readout overlay.")

	// Low cell and damaged hull on the master.
	M.health = initial(M.health) * 0.25
	M.cell.charge = M.cell.maxcharge * 0.08
	master.update_mech_readout()
	if(!fcopy(master.mech_readout_icon, "data/mech_readout_overlay_master_low.png"))
		TEST_FAIL("Could not export the low-cell master overlay.")
	M.health = initial(M.health)
	M.cell.charge = M.cell.maxcharge

	master.toggle_open(1)
	D.detach()

/spell/mech/unit_test_readout_probe
	var/cast_check_calls = 0

/spell/mech/unit_test_readout_probe/cast_check(skipcharge = FALSE, mob/user = usr)
	cast_check_calls++
	return ..()

/spell/mech/unit_test_holdvar_probe
	charge_type = SP_HOLDVAR
	holder_var_type = "nutrition"
	holder_var_amount = 100

/datum/unit_test/mecha_equipment_cooldown/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/A = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)
	var/obj/item/mecha_parts/mecha_equipment/generator/B = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)

	A.start_cooldown()
	if(A.is_ready())
		TEST_FAIL("An equipment module reported ready immediately after starting its cooldown.")
	if(B.is_ready())
		TEST_FAIL("A second module of the same type bypassed the chassis cooldown.")
	if(M.get_equipment_cooldown(A.type) <= 0)
		TEST_FAIL("The chassis did not record a cooldown for the equipment type.")

/datum/unit_test/mecha_generator_critfail_deactivates/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/G = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)
	G.fuel.amount = G.max_fuel / G.fuel.perunit
	G.alt_action()
	if(!G.active)
		TEST_FAIL("The generator did not switch on before the critfail.")
	var/datum/global_iterator/mecha_generator/iterator = G.pr_mech_generator
	//Force the critfail shutdown rather than relying on the reliability roll.
	iterator.critfail_shutdown(G)
	if(G.active)
		TEST_FAIL("The generator still reported active after critfailing, so the cockpit would keep offering Deactivate.")
	if(iterator.active())
		TEST_FAIL("The generator's iterator kept running after critfailing.")

// reliability is the chance to work correctly: 100 never critfails, 0 always critfails.
/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy
	var/critfails = 0

/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy/critfail()
	critfails++

/datum/unit_test/mecha_generator_reliability_roll_direction/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy/reliable = allocate(/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy, M)
	var/datum/global_iterator/mecha_generator/reliable_iterator = reliable.pr_mech_generator
	reliable.fuel.amount = reliable.max_fuel / reliable.fuel.perunit
	reliable.reliability = 100
	reliable.set_active(TRUE)
	M.cell.charge = 0

	var/result = reliable_iterator.process(reliable)
	if(result != 1)
		TEST_FAIL("A generator at 100 reliability did not keep running (process() returned [result]).")
	if(reliable.critfails)
		TEST_FAIL("A generator at 100 reliability critfailed [reliable.critfails] times.")
	if(!reliable.active)
		TEST_FAIL("A generator at 100 reliability switched itself off.")
	if(M.cell.charge <= 0)
		TEST_FAIL("A generator at 100 reliability did not generate any power.")

	var/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy/unreliable = allocate(/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy, M)
	var/datum/global_iterator/mecha_generator/unreliable_iterator = unreliable.pr_mech_generator
	unreliable.fuel.amount = unreliable.max_fuel / unreliable.fuel.perunit
	unreliable.reliability = 0
	unreliable.set_active(TRUE)
	M.cell.charge = 0

	result = unreliable_iterator.process(unreliable)
	if(result != 0)
		TEST_FAIL("A generator at 0 reliability kept running after its critfail (process() returned [result]).")
	if(unreliable.critfails != 1)
		TEST_FAIL("A generator at 0 reliability critfailed [unreliable.critfails] times instead of once.")
	if(unreliable.active)
		TEST_FAIL("A generator at 0 reliability stayed active after critfailing.")
	if(M.cell.charge != 0)
		TEST_FAIL("A generator at 0 reliability generated power after critfailing.")

// The syringe gun synth holds its reagents under NOREACT until its reliability roll fails.
/datum/unit_test/mech_synth_reliability_roll_direction/start()
	var/obj/mecha/medical/odysseus/M = allocate(/obj/mecha/medical/odysseus, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/reliable = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/datum/global_iterator/mech_synth/reliable_synth = reliable.synth
	reliable.processed_reagents += BICARIDINE
	if(!(reliable.flags & NOREACT))
		TEST_FAIL("The syringe gun did not start holding its reagents under NOREACT.")
	M.cell.charge = M.cell.maxcharge

	reliable.reliability = 100
	var/result = reliable_synth.process(reliable)
	if(result != 1)
		TEST_FAIL("A syringe gun synth at 100 reliability did not process (process() returned [result]).")
	if(!(reliable.flags & NOREACT))
		TEST_FAIL("A syringe gun synth at 100 reliability critfailed and released its reagent stasis.")
	if(!reliable.reagents.total_volume)
		TEST_FAIL("A syringe gun synth at 100 reliability synthesized no reagent.")

	reliable.reliability = 1000
	result = reliable_synth.process(reliable)
	if(result != 1)
		TEST_FAIL("A syringe gun synth at 1000 reliability did not process (process() returned [result]).")
	if(!(reliable.flags & NOREACT))
		TEST_FAIL("A syringe gun synth at 1000 reliability critfailed and released its reagent stasis.")

	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/unreliable = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/datum/global_iterator/mech_synth/unreliable_synth = unreliable.synth
	unreliable.processed_reagents += BICARIDINE
	if(!(unreliable.flags & NOREACT))
		TEST_FAIL("The second syringe gun did not start holding its reagents under NOREACT.")
	unreliable.reliability = 0
	M.cell.charge = M.cell.maxcharge

	result = unreliable_synth.process(unreliable)
	if(result != 1)
		TEST_FAIL("A syringe gun synth at 0 reliability stopped processing (process() returned [result]).")
	if(unreliable.flags & NOREACT)
		TEST_FAIL("A syringe gun synth at 0 reliability never critfailed, so it kept its reagents under NOREACT.")
	if(!unreliable.reagents.total_volume)
		TEST_FAIL("A syringe gun synth at 0 reliability synthesized no reagent.")

/datum/unit_test/mecha_wormhole_lifetime_includes_cooldown/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/wormhole_generator/W = allocate(/obj/item/mecha_parts/mecha_equipment/wormhole_generator, M)
	for(var/i in 1 to MECHA_RANDOM_TEST_SAMPLES)
		var/lifetime = W.get_wormhole_lifetime()
		if(lifetime < W.equip_cooldown + WORMHOLE_LIFETIME_MIN || lifetime > W.equip_cooldown + WORMHOLE_LIFETIME_MAX)
			TEST_FAIL("A wormhole lifetime of [lifetime] is outside the equip cooldown plus the base lifetime range.")

/// Captures the cockpit messages the mecha equipment sends: a mech with no
/// occupant drops them before they reach a mob.
/obj/mecha/medical/odysseus/unit_test_message_sink
	var/list/shown_messages = list()

/obj/mecha/medical/odysseus/unit_test_message_sink/occupant_message(message, prevent_spam = FALSE)
	shown_messages += message

/datum/unit_test/mecha_syringe_analysis_is_paced/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/medical/odysseus/unit_test_message_sink/M = allocate(/obj/mecha/medical/odysseus/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/obj/item/weapon/reagent_containers/glass/beaker/B = allocate(/obj/item/weapon/reagent_containers/glass/beaker, T)
	// Not dupeable: reported at once and costs no cooldown. Then an already-known
	// reagent and two new ones: one cooldown each.
	B.reagents.add_reagent(COMNANOBOTS, 1)
	B.reagents.add_reagent(INAPROVALINE, 1)
	B.reagents.add_reagent(BICARIDINE, 1)
	B.reagents.add_reagent(KELOTANE, 1)
	S.analyze_reagents(B)
	if(length(M.shown_messages) != 2)
		TEST_FAIL("Expected the analysis header and the non-analysable failure at once, got [length(M.shown_messages)] messages.")
	else
		if(!findtext(M.shown_messages[1], "Analyzing reagents..."))
			TEST_FAIL("The first message was [M.shown_messages[1]].")
		if(!findtext(M.shown_messages[2], "Analysis of Combat Nanobots failed"))
			TEST_FAIL("The non-analysable reagent was not reported at once: [M.shown_messages[2]].")
	if(S.is_ready())
		TEST_FAIL("The syringe gun reported ready before the first analysable reagent's cooldown.")
	//Three analysable reagents (the known one plus the two new ones) cost three
	//cooldowns; the non-analysable one cost none.
	for(var/i in 1 to 3)
		// The time it is ready at is compared, not the time left: world.time is rarely a whole number, so the time left is rarely exact
		if(M.equipment_cooldowns["[S.type]"] != world.time + S.equip_cooldown)
			TEST_FAIL("The analysis did not start a full equip cooldown for step [i].")
		if(S.is_ready())
			TEST_FAIL("The syringe gun reported ready during analysis step [i].")
		//Simulate that cooldown elapsing, which is when the scheduled step runs. Only then does a cooldown
		//that is running again show the next reagent started one of its own.
		M.equipment_cooldowns["[S.type]"] = world.time - 1
		S.analyze_reagent_step()
	var/list/expected = list(
		"Analyzing reagents...",
		"Analysis of Combat Nanobots failed",
		"Analysis of Inaprovaline failed",
		"Reagent analyzed, identified as Bicaridine",
		"Reagent analyzed, identified as Kelotane",
		"Analysis complete.",
	)
	if(length(M.shown_messages) != length(expected))
		TEST_FAIL("Expected [length(expected)] messages, got [length(M.shown_messages)]: [jointext(M.shown_messages, " | ")]")
	else
		for(var/i in 1 to length(expected))
			if(!findtext(M.shown_messages[i], expected[i]))
				TEST_FAIL("Message [i] was [M.shown_messages[i]], expected [expected[i]].")
	if(S.analysis_pending)
		TEST_FAIL("The analysis chain did not finish after three cooldowns.")
	//The last equip cooldown has elapsed too.
	if(!S.is_ready())
		TEST_FAIL("The syringe gun stayed busy after the analysis chain finished.")

/datum/unit_test/mecha_syringe_analysis_abort_restores_ready/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/medical/odysseus/M = allocate(/obj/mecha/medical/odysseus, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/obj/item/weapon/reagent_containers/glass/beaker/B = allocate(/obj/item/weapon/reagent_containers/glass/beaker, T)
	B.reagents.add_reagent(BICARIDINE, 1)
	B.reagents.add_reagent(KELOTANE, 1)
	S.analyze_reagents(B)
	S.analyze_reagent_step() //learns Bicaridine and starts the next cooldown
	if(!S.analysis_success)
		TEST_FAIL("The first analysable reagent was not learned.")
	qdel(B)
	//The scheduled step has come due; the beaker is gone.
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.analyze_reagent_step()
	if(!S.equip_ready)
		TEST_FAIL("The aborted analysis left the gun not ready.")
	if(S.cooldown_active)
		TEST_FAIL("The aborted analysis left the gun's cooldown flag set.")
	if(S.analysis_success)
		TEST_FAIL("The aborted analysis left the success flag set.")
	if(S.analysis_pending)
		TEST_FAIL("The aborted analysis left the chain pending.")
	if(!S.is_ready())
		TEST_FAIL("The gun is not ready after the aborted analysis.")

/datum/unit_test/mecha_collector_starts_inactive/start()
	var/obj/item/mecha_parts/mecha_equipment/tool/collector/C = EASY_ALLOCATE()
	if(C.active)
		TEST_FAIL("The radiation collector module started with its switch on.")

/datum/unit_test/mecha_chassis_abilities_cast/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	for(var/mech_type in list(
		/obj/mecha/combat/gygax,
		/obj/mecha/combat/durand,
		/obj/mecha/combat/phazon,
		/obj/mecha/combat/marauder,
	))
		var/obj/mecha/M = allocate(mech_type, T)
		M.occupant = H
		if(!M.intrinsic_spells || !M.intrinsic_spells.len)
			TEST_FAIL("[M.type] has no chassis abilities to check.")
		for(var/spell/mech/S in M.intrinsic_spells)
			if(!S.cast_check(0, H))
				TEST_FAIL("[S.type] on [M.type] refused to cast for its pilot.")

		if(istype(M, /obj/mecha/combat/gygax))
			var/obj/mecha/combat/gygax/G = M
			var/spell/mech/gygax/overload/O = locate(/spell/mech/gygax/overload) in M.intrinsic_spells
			var/initial_step = G.step_in
			O.cast(list(H), H)
			if(!G.overload || G.step_in >= initial_step)
				TEST_FAIL("Gygax overload did not turn on and shorten the step time.")
			O.cast(list(H), H)
			if(G.overload || G.step_in != initial_step)
				TEST_FAIL("Gygax overload did not turn back off and restore the step time.")

		M.occupant = null
		qdel(M) // Each exosuit goes before the next one is checked with the same pilot

	//An ability that does belong to a module must still require that module to be fitted.
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)
	M.occupant = H
	if(!G.linked_spell.cast_check(0, H))
		TEST_FAIL("A fitted module's ability stopped casting for its pilot.")
	G.detach(T)
	M.occupant = null

/datum/unit_test/mecha_detached_jetpack_switches_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, M)
	J.turn_on()
	if(!J.active)
		TEST_FAIL("The jetpack did not switch on before it was detached.")
	J.detach(T)
	if(J.active)
		TEST_FAIL("A detached jetpack stayed switched on.")

/datum/unit_test/mecha_detached_cable_layer_switches_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/mecha/working/ripley/M2 = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/cable_layer, M)
	C.cable.amount = 5
	C.set_active(TRUE)
	C.detach()
	if(C.active)
		TEST_FAIL("A detached cable layer stayed switched on.")
	C.attach(M2)
	if(C.active)
		TEST_FAIL("A reattached cable layer came back switched on.")
	C.alt_action()
	if(!C.active)
		TEST_FAIL("A reattached cable layer could no longer be switched on.")

/datum/unit_test/mecha_salvaged_relay_switches_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = allocate(/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay, M)
	R.set_active(TRUE)
	var/obj/effect/decal/mecha_wreckage/WR = allocate(/obj/effect/decal/mecha_wreckage, T)
	WR.add_salvagable_equipment(R, 100)
	if(R.active)
		TEST_FAIL("A relay salvaged from a wreck stayed switched on.")
	//A relay that is off must not hand out its free charge to a mech with an empty cell.
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	M.cell.charge = 0
	if(M.get_charge())
		TEST_FAIL("A mech with an empty cell and an off relay reported [M.get_charge()] charge.")
	A.power_equip = power_equip

//A module's cooldown timers only check that it still has a chassis, so one salvaged from a destroyed exosuit must let go of it.
/datum/unit_test/mecha_salvaged_equipment_drops_chassis/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/firefighter/M = allocate(/obj/mecha/working/ripley/mk2/firefighter, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/E = allocate(/obj/item/mecha_parts/mecha_equipment/tool/extinguisher, M)
	E.action(allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, NORTH)))
	if(!length(E.active_timers))
		TEST_FAIL("The extinguisher did not schedule its callback, so there was nothing pending to check.")
	//Salvage it as the exosuit's Destroy() does, without the salvage roll, then destroy the exosuit.
	var/obj/effect/decal/mecha_wreckage/WR = allocate(/obj/effect/decal/mecha_wreckage, T)
	WR.add_salvagable_equipment(E, 100)
	qdel(M)
	if(E.loc != WR)
		TEST_FAIL("The salvaged extinguisher is not in the wreckage.")
	if(E.chassis)
		TEST_FAIL("The salvaged extinguisher still points at its destroyed exosuit, so its pending callback would run against it.")
	if(E.linked_spell)
		TEST_FAIL("The salvaged extinguisher kept its action button, which points at the destroyed exosuit.")
	for(var/datum/timedevent/event in E.active_timers)
		if(event.callBack && event.callBack.arguments && (M in event.callBack.arguments))
			TEST_FAIL("The salvaged extinguisher has a timer pending with the destroyed exosuit as an argument.")

// Modules that tidy up after themselves on their exosuit when deleted have none to tidy while they lie detached or in a wreck
/datum/unit_test/mecha_equipment_without_chassis_can_be_deleted/start()
	var/turf/T = get_test_centre()
	for(var/equipment_type in list(
		/obj/item/mecha_parts/mecha_equipment/tool/cable_layer,
		/obj/item/mecha_parts/mecha_equipment/repair_droid,
		/obj/item/mecha_parts/mecha_equipment/passive/rack,
	))
		//Detached by hand. A runtime in the module's Destroy() fails the test.
		var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
		var/obj/item/mecha_parts/mecha_equipment/detached = allocate(equipment_type, M)
		if(detached.chassis != M)
			TEST_FAIL("[equipment_type] did not fit on a Ripley, so nothing was checked for it.")
			continue
		detached.detach(T)
		qdel(detached)

		//Salvaged from the exosuit's wreck
		var/obj/item/mecha_parts/mecha_equipment/salvaged = allocate(equipment_type, M)
		var/obj/effect/decal/mecha_wreckage/WR = allocate(/obj/effect/decal/mecha_wreckage, T)
		WR.add_salvagable_equipment(salvaged, 100)
		qdel(M)
		if(salvaged.loc == WR && salvaged.chassis)
			TEST_FAIL("[equipment_type] salvaged into a wreck still points at its destroyed exosuit.")
		qdel(salvaged)
		qdel(WR)

/datum/unit_test/mecha_relay_without_cell/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = allocate(/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay, M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	QDEL_NULL(M.cell)
	if(!isnull(M.get_charge()))
		TEST_FAIL("A mech with an active relay and no cell reported [M.get_charge()] charge instead of none.")
	if(M.use_power(1))
		TEST_FAIL("A mech with no cell reported using power.")
	if(M.give_power(1))
		TEST_FAIL("A mech with no cell reported gaining power.")
	A.power_equip = power_equip

/datum/unit_test/mecha_relay_with_cell_overrides_charge/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = allocate(/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay, M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	M.cell.charge = 0
	var/relay_charge = R.get_mecha_charge()
	if(isnull(relay_charge))
		TEST_FAIL("An active relay in a powered area reported no charge.")
	if(M.get_charge() != relay_charge)
		TEST_FAIL("A mech with an active relay used the cell's [M.cell.charge] instead of the relay's [relay_charge].")
	A.power_equip = power_equip

/// Captures the cockpit messages the mecha equipment sends.
/obj/mecha/working/ripley/unit_test_message_sink
	var/list/shown_messages = list()

/obj/mecha/working/ripley/unit_test_message_sink/occupant_message(message, prevent_spam = FALSE)
	shown_messages += message

// The tests below start equipment actions whose callbacks are timers owned by the equipment. The equipment is
// allocate()d, so it is deleted when the test ends, even one that stopped early, and its timers go with it
// instead of firing during a later test. Deleting the exosuit alone wouldn't do: its wreckage keeps some of it.

/datum/unit_test/mecha_drill_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/turf/W = get_step(T, NORTH).ChangeTurf(/turf/simulated/wall)
	D.action(W)
	if(findtext(M.shown_messages.Join(" "), "too durable to drill through"))
		TEST_FAIL("The drill reported before its cooldown elapsed.")
	if(D.is_ready())
		TEST_FAIL("The drill is ready while it is drilling.")
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_undrillable_finished(W, M.loc)
	if(!findtext(M.shown_messages.Join(" "), "too durable to drill through"))
		TEST_FAIL("The drill did not report the durable wall after its cooldown.")
	if(!D.is_ready())
		TEST_FAIL("The drill is not ready after its cooldown.")
	var/mob/living/carbon/monkey/K = allocate(/mob/living/carbon/monkey, get_step(T, EAST))
	D.action(K)
	qdel(K)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	var/before = M.shown_messages.len
	D.drill_target_finished(K, M.loc, M.loc)
	if(M.shown_messages.len != before)
		TEST_FAIL("The drill reported for a target that went away.")
	if(!D.is_ready())
		TEST_FAIL("The drill is not ready after its target went away.")

/datum/unit_test/mecha_hydraulic_clamp_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	C.action(O)
	if(O in M.cargo)
		TEST_FAIL("The clamp loaded the crate before its cooldown.")
	if(C.is_ready())
		TEST_FAIL("The clamp is ready while it is loading.")
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O, M.loc)
	if(!(O in M.cargo) || O.loc != M)
		TEST_FAIL("The clamp did not load the crate after its cooldown.")
	if(!C.is_ready())
		TEST_FAIL("The clamp is not ready after its cooldown.")
	var/obj/structure/closet/crate/O2 = allocate(/obj/structure/closet/crate, get_step(T, SOUTH))
	C.action(O2)
	qdel(O2)
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O2, M.loc)
	if(O2 in M.cargo)
		TEST_FAIL("The clamp loaded a crate that went away.")
	if(!C.is_ready())
		TEST_FAIL("The clamp is not ready after its target went away.")

/datum/unit_test/mecha_safety_clamp_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	S.action(O)
	if(O in M.cargo)
		TEST_FAIL("The safety clamp loaded the crate before its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The safety clamp is ready while it is loading.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O, M.loc)
	if(!(O in M.cargo) || O.loc != M)
		TEST_FAIL("The safety clamp did not load the crate after its cooldown.")
	if(!S.is_ready())
		TEST_FAIL("The safety clamp is not ready after its cooldown.")
	var/obj/structure/closet/crate/O2 = allocate(/obj/structure/closet/crate, get_step(T, SOUTH))
	S.action(O2)
	qdel(O2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O2, M.loc)
	if(O2 in M.cargo)
		TEST_FAIL("The safety clamp loaded a crate that went away.")
	if(!S.is_ready())
		TEST_FAIL("The safety clamp is not ready after its target went away.")

/datum/unit_test/mecha_jetpack_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, M)
	J.active = TRUE
	J.energy_drain = 0
	//The jetpack only works in space: clear the support around the mech. The runner puts the floor back.
	var/turf/S = get_step(T, WEST)
	for(var/turf/N in orange(1, S))
		N.ChangeTurf(/turf/space)
	S.ChangeTurf(/turf/space)
	M.forceMove(S)
	M.dir = WEST
	J.on_mech_domove(EAST)
	if(!J.wait)
		TEST_FAIL("The jetpack did not start its movement debounce.")
	if(J.action_checks())
		TEST_FAIL("The jetpack accepted another move while waiting.")
	J.jetpack_thrust_finished()
	if(J.wait)
		TEST_FAIL("The jetpack stayed on cooldown after the callback.")
	if(!J.action_checks())
		TEST_FAIL("The jetpack is not usable after its debounce.")
	M.dir = WEST
	J.on_mech_domove(EAST)
	J.detach()
	J.jetpack_thrust_finished()
	if(J.wait)
		TEST_FAIL("The detached jetpack stayed on cooldown.")

/datum/unit_test/mecha_extinguisher_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/firefighter/M = allocate(/obj/mecha/working/ripley/mk2/firefighter, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/E = allocate(/obj/item/mecha_parts/mecha_equipment/tool/extinguisher, M)
	E.reagents.clear_reagents()
	var/obj/structure/reagent_dispensers/watertank/W = allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, NORTH))
	E.action(W)
	if(E.reagents.total_volume)
		TEST_FAIL("The extinguisher refilled before its cooldown.")
	if(E.is_ready())
		TEST_FAIL("The extinguisher is ready while it is refilling.")
	M.equipment_cooldowns["[E.type]"] = world.time - 1
	E.extinguisher_finished(W)
	if(!E.reagents.total_volume)
		TEST_FAIL("The extinguisher did not refill after its cooldown.")
	if(!E.is_ready())
		TEST_FAIL("The extinguisher is not ready after its cooldown.")
	E.reagents.clear_reagents()
	var/obj/structure/reagent_dispensers/watertank/W2 = allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, SOUTH))
	E.action(W2)
	qdel(W2)
	M.equipment_cooldowns["[E.type]"] = world.time - 1
	E.extinguisher_finished(W2)
	if(E.reagents.total_volume)
		TEST_FAIL("The extinguisher refilled from a tank that went away.")
	if(!E.is_ready())
		TEST_FAIL("The extinguisher is not ready after its target went away.")

/datum/unit_test/mecha_scythe_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/scythe/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/scythe, M)
	var/obj/machinery/portable_atmospherics/hydroponics/H = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_step(T, NORTH))
	S.action(H)
	if(QDELETED(H))
		TEST_FAIL("The scythe destroyed the tray before its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The scythe is ready while it is swinging.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.scythe_tray_finished(H)
	if(!QDELETED(H))
		TEST_FAIL("The scythe did not destroy the tray after its cooldown.")
	if(!S.is_ready())
		TEST_FAIL("The scythe is not ready after its cooldown.")
	var/obj/machinery/portable_atmospherics/hydroponics/H2 = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_step(T, SOUTH))
	S.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.scythe_tray_finished(H2)
	if(!S.is_ready())
		TEST_FAIL("The scythe is not ready after its target went away.")

/datum/unit_test/mecha_abductor_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/started = A.action(H)
	if(started != 1)
		TEST_FAIL("The abductor action did not return 1 on a successful start ([started]).")
	if(A.occupant)
		TEST_FAIL("The abductor abducted the target before its cooldown.")
	if(A.is_ready())
		TEST_FAIL("The abductor is ready while it is abducting.")
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.abductor_finished(H, M.loc, H.loc)
	if(A.occupant != H)
		TEST_FAIL("The abductor did not abduct the target after its cooldown.")
	if(!A.is_ready())
		TEST_FAIL("The abductor is not ready after its cooldown.")
	A.go_out()
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	A.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.abductor_finished(H2, M.loc, M.loc)
	if(A.occupant)
		TEST_FAIL("The abductor abducted a target that went away.")
	if(!A.is_ready())
		TEST_FAIL("The abductor is not ready after its target went away.")

/datum/unit_test/mecha_jail_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/jail/J = allocate(/obj/item/mecha_parts/mecha_equipment/tool/jail, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.handcuffed = 1
	J.action(H)
	if(H.loc == J)
		TEST_FAIL("The jail loaded the prisoner before its cooldown.")
	if(J.is_ready())
		TEST_FAIL("The jail is ready while it is loading.")
	M.equipment_cooldowns["[J.type]"] = world.time - 1
	J.jail_load_finished(H, M.loc, H.loc)
	if(H.loc != J)
		TEST_FAIL("The jail did not load the prisoner after its cooldown.")
	if(!J.is_ready())
		TEST_FAIL("The jail is not ready after its cooldown.")
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	H2.handcuffed = 1
	J.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[J.type]"] = world.time - 1
	J.jail_load_finished(H2, M.loc, M.loc)
	if(!J.is_ready())
		TEST_FAIL("The jail is not ready after its target went away.")

/datum/unit_test/mecha_sleeper_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/medical/odysseus/M = allocate(/obj/mecha/medical/odysseus, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/sleeper, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	S.action(H)
	if(S.occupant)
		TEST_FAIL("The sleeper took the patient before its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The sleeper is ready while it is loading.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.sleeper_load_finished(H, M.loc, H.loc)
	if(S.occupant != H)
		TEST_FAIL("The sleeper did not take the patient after its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The sleeper is ready while it is occupied.")
	S.go_out()
	if(!S.is_ready())
		TEST_FAIL("The sleeper is not ready after ejecting.")
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	S.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.sleeper_load_finished(H2, M.loc, M.loc)
	if(S.occupant)
		TEST_FAIL("The sleeper took a patient that went away.")
	if(!S.is_ready())
		TEST_FAIL("The sleeper is not ready after its target went away.")

/// The waits of the timers an equipment datum currently owns.
/proc/unit_test_mecha_timer_waits(datum/owner)
	var/list/waits = list()
	if(owner.active_timers)
		for(var/datum/timedevent/event in owner.active_timers)
			waits += event.wait
	return waits

/// Deletes the timers an equipment datum currently owns.
/proc/unit_test_mecha_drop_timers(datum/owner)
	if(!owner.active_timers)
		return
	var/list/timers = owner.active_timers.Copy()
	for(var/datum/timedevent/event in timers)
		deltimer(event)

/proc/unit_test_mecha_has_wait(list/waits, want)
	for(var/w in waits)
		if(abs(w - want) <= world.tick_lag)
			return TRUE
	return FALSE

/proc/unit_test_mecha_assert_scheduled(datum/owner, want, what)
	var/list/waits = unit_test_mecha_timer_waits(owner)
	if(!unit_test_mecha_has_wait(waits, want))
		return "[what] scheduled waits [waits.Join(", ")] instead of [want]."
	return null

/datum/unit_test/mecha_timer_wiring/start()
	var/turf/T = get_test_centre()
	//Drill: 15 * 10 for a reinforced wall, 15 * 2 for a wall, 15 * 1/3 rock, 15 * 1/2 sand.
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	D.action(get_step(T, NORTH).ChangeTurf(/turf/simulated/wall/r_wall))
	var/err = unit_test_mecha_assert_scheduled(D, 15 * 10, "The drill reinforced wall")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.action(get_step(T, EAST).ChangeTurf(/turf/simulated/wall))
	err = unit_test_mecha_assert_scheduled(D, 15 * 2, "The drill wall")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	M.dir = SOUTH
	D.action(get_step(T, SOUTH).ChangeTurf(/turf/unsimulated/mineral))
	err = unit_test_mecha_assert_scheduled(D, 15 * (1/3), "The drill rock")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	M.dir = WEST
	D.action(get_step(T, WEST).ChangeTurf(/turf/unsimulated/floor/asteroid))
	err = unit_test_mecha_assert_scheduled(D, 15 * (1/2), "The drill sand")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	qdel(M) // Each exosuit goes before the next one takes the same turf

	//The rest of the equipment: one cooldown, or the scaled sleep for the sleeper.
	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	C.action(allocate(/obj/structure/closet/crate, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(C, 15, "The hydraulic clamp")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(C)
	qdel(M)

	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/SC = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	SC.action(allocate(/obj/structure/closet/crate, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(SC, 15, "The safety clamp")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(SC)
	qdel(M)

	var/obj/mecha/working/ripley/mk2/firefighter/FM = allocate(/obj/mecha/working/ripley/mk2/firefighter, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/EX = allocate(/obj/item/mecha_parts/mecha_equipment/tool/extinguisher, FM)
	EX.action(allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(EX, 15, "The extinguisher")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(EX)
	qdel(FM)

	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/scythe/SY = allocate(/obj/item/mecha_parts/mecha_equipment/tool/scythe, M)
	SY.action(allocate(/obj/machinery/portable_atmospherics/hydroponics, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(SY, 20 * (1/2), "The scythe")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(SY)
	qdel(M)

	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, M)
	J.active = TRUE
	J.energy_drain = 0
	var/turf/S = get_step(T, WEST)
	for(var/turf/N in orange(1, S))
		N.ChangeTurf(/turf/space)
	S.ChangeTurf(/turf/space)
	M.forceMove(S)
	M.dir = WEST
	J.on_mech_domove(EAST)
	err = unit_test_mecha_assert_scheduled(J, 5, "The jetpack")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(J)
	qdel(M)
	//That space includes the centre turf: the sections below need the floor back under their exosuits.
	for(var/turf/N in orange(1, S))
		N.ChangeTurf(/turf/simulated/floor)
	S.ChangeTurf(/turf/simulated/floor)

	var/obj/mecha/combat/gygax/GM = allocate(/obj/mecha/combat/gygax, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/jail/JL = allocate(/obj/item/mecha_parts/mecha_equipment/tool/jail, GM)
	var/mob/living/carbon/human/JH = allocate(/mob/living/carbon/human, T)
	JH.handcuffed = 1
	JL.action(JH)
	err = unit_test_mecha_assert_scheduled(JL, 50, "The jail")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(JL)
	qdel(JH)
	qdel(GM)

	var/obj/mecha/medical/odysseus/OM = allocate(/obj/mecha/medical/odysseus, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/SL = allocate(/obj/item/mecha_parts/mecha_equipment/tool/sleeper, OM)
	var/mob/living/carbon/human/SH = allocate(/mob/living/carbon/human, T)
	SL.action(SH)
	err = unit_test_mecha_assert_scheduled(SL, 20 * 2, "The sleeper")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(SL)
	qdel(SH)
	qdel(OM)

	var/obj/mecha/combat/roswell/RM = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/AB = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, RM)
	var/mob/living/carbon/human/AH = allocate(/mob/living/carbon/human, T)
	AB.action(AH)
	err = unit_test_mecha_assert_scheduled(AB, 50, "The abductor")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(AB)
	qdel(AH)
	qdel(RM)

	var/obj/mecha/combat/roswell/PM = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/PA = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, PM)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/PP = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, PM)
	var/mob/living/carbon/human/PH = allocate(/mob/living/carbon/human, T)
	PH.forceMove(PA)
	PA.occupant = PH
	PP.probe_item = allocate(/obj/item/weapon/paper, T)
	PP.action(PM)
	err = unit_test_mecha_assert_scheduled(PP, 20 * 2.5, "The human prober")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(PP)
	//The runner puts back the turfs the wiring test touched.

/datum/unit_test/mecha_prober_cattle_occupant/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/P = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, M)
	var/mob/living/simple_animal/cow/C = allocate(/mob/living/simple_animal/cow, T)
	A.occupant = C
	C.forceMove(A)
	//The occupant is ejected before the scheduled callback runs.
	A.occupant = null
	var/health_before = C.health
	P.probe_cattle_finished(C, A)
	if(C.health != health_before)
		TEST_FAIL("The prober hurt a cow that was no longer in the abductor.")
	if(P.probing)
		TEST_FAIL("The prober left its probing flag set after the occupant went away.")

/datum/unit_test/mecha_drill_callbacks/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	var/turf/W = get_step(T, NORTH).ChangeTurf(/turf/simulated/wall)
	D.action(W)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_wall_finished(W, M.loc)
	if(!findtext(M.shown_messages.Join(" "), "tears through the last"))
		TEST_FAIL("The drill wall callback did not report the wall.")
	get_step(T, NORTH).ChangeTurf(/turf/simulated/floor)
	var/obj/structure/girder/G = allocate(/obj/structure/girder, get_step(T, EAST))
	D.drill_girder_finished(G, M.loc)
	if(!findtext(M.shown_messages.Join(" "), "Your drill destroys"))
		TEST_FAIL("The drill girder callback did not report the girder.")
	qdel(G)
	var/turf/MT = get_step(T, SOUTH).ChangeTurf(/turf/unsimulated/mineral)
	M.dir = SOUTH
	D.action(MT)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_mineral_finished(MT, M.loc)
	if(istype(MT, /turf/unsimulated/mineral))
		TEST_FAIL("The drill mineral callback did not dig the rock.")
	var/turf/unsimulated/floor/asteroid/ST = get_step(T, WEST).ChangeTurf(/turf/unsimulated/floor/asteroid)
	M.dir = WEST
	D.action(ST)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_sand_finished(ST, M.loc)
	if(!ST.dug)
		TEST_FAIL("The drill sand callback did not dig the sand.")

/datum/unit_test/mecha_clamp_unload/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/rack/crate_shelf/S = allocate(/obj/structure/rack/crate_shelf, get_step(T, NORTH))
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, M)
	M.cargo += O
	C.clamp_unload_finished(S, O)
	if(O in M.cargo)
		TEST_FAIL("The clamp unload callback left the crate in the cargo hold.")
	if(O.loc != S)
		TEST_FAIL("The clamp unload callback did not move the crate onto the shelf.")

/datum/unit_test/mecha_prober_callbacks/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/P = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.forceMove(A)
	A.occupant = H
	var/datum/organ/external/chest/affected = H.get_organ(LIMB_CHEST)
	var/obj/item/weapon/paper/I = allocate(/obj/item/weapon/paper, T)
	P.probe_item = I
	P.probe_human_finished(H, affected, A)
	if(P.probe_item)
		TEST_FAIL("The human probe callback did not consume the probe item.")
	if(affected.hidden != I)
		TEST_FAIL("The human probe callback did not hide the probe item.")
	if(P.probing)
		TEST_FAIL("The human probe callback left its probing flag set.")
	if(A.occupant)
		TEST_FAIL("The human probe callback did not eject the crew.")
	var/mob/living/simple_animal/cow/C = allocate(/mob/living/simple_animal/cow, T)
	A.occupant = C
	C.forceMove(A)
	var/health_before = C.health
	P.probe_cattle_finished(C, A)
	if(C.health >= health_before)
		TEST_FAIL("The cattle probe callback did not hurt the cow.")

/datum/unit_test/mecha_clamp_detach/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	C.action(O)
	C.detach()
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O, M.loc)
	if(O.anchored)
		TEST_FAIL("The detached clamp did not restore the crate's anchored state.")
	if(O in M.cargo)
		TEST_FAIL("The detached clamp moved the crate.")
	var/obj/mecha/working/ripley/M2 = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M2)
	var/obj/structure/closet/crate/O2 = allocate(/obj/structure/closet/crate, get_step(T, SOUTH))
	S.action(O2)
	S.detach()
	M2.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O2, M2.loc)
	if(O2.anchored)
		TEST_FAIL("The detached safety clamp did not restore the crate's anchored state.")
	if(O2 in M2.cargo)
		TEST_FAIL("The detached safety clamp moved the crate.")

//The loading timer is deleted with the clamp, so the clamp has to let go by itself.
/datum/unit_test/mecha_clamp_destroyed_mid_load/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	C.action(O)
	if(!O.anchored)
		TEST_FAIL("The clamp did not hold the crate while loading it.")
	qdel(C)
	if(O.anchored)
		TEST_FAIL("A clamp destroyed while loading left the crate anchored.")
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	S.action(O)
	if(!O.anchored)
		TEST_FAIL("The safety clamp did not hold the crate while loading it.")
	qdel(S)
	if(O.anchored)
		TEST_FAIL("A safety clamp destroyed while loading left the crate anchored.")

/datum/unit_test/mecha_clamp_failed_load_releases/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	//Someone climbs into the locker while it is being lifted.
	var/obj/structure/closet/L = allocate(/obj/structure/closet, get_step(T, NORTH))
	var/mob/living/carbon/monkey/K = allocate(/mob/living/carbon/monkey, get_step(T, NORTH))
	C.action(L)
	K.forceMove(L)
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(L, M.loc)
	if(L in M.cargo)
		TEST_FAIL("The clamp loaded a locker with someone inside.")
	if(L.anchored)
		TEST_FAIL("The clamp left a locker anchored after someone climbed into it.")
	qdel(K)
	qdel(L)
	//A girder is anchored by default. One that was loose when lifted goes back to loose.
	var/obj/structure/girder/G = allocate(/obj/structure/girder, get_step(T, NORTH))
	G.anchored = 0
	C.action(G)
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(G, null)
	if(G.anchored)
		TEST_FAIL("An aborted lift anchored an object that was loose.")
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	S.action(G)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(G, null)
	if(G.anchored)
		TEST_FAIL("An aborted safety clamp lift anchored an object that was loose.")

/datum/unit_test/mecha_drill_invulnerable_wall/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/turf/W = get_step(T, NORTH).ChangeTurf(/turf/simulated/wall/invulnerable)
	D.action(W)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	if(!D.is_ready())
		TEST_FAIL("The drill stayed busy after hitting a wall it cannot drill.")

/datum/unit_test/mecha_drill_pilot_left/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	//The pilot who started drilling has climbed out by the time the drill finishes.
	D.drill_target_finished(H, M.loc, H.loc, pilot)
	if(!H.getBruteLoss())
		TEST_FAIL("The drill did not finish on its target after the pilot left.")
	if(!length(pilot.attack_log))
		TEST_FAIL("The drill did not log the attack for the pilot who started it.")

/datum/unit_test/mecha_abductor_called_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	A.action(H)
	if(!M.pixel_y || !H.pixel_y || !M.underlays.len)
		TEST_FAIL("The abduction did not lift the ship and its target.")
	A.detach()
	if(M.pixel_y || M.underlays.len)
		TEST_FAIL("Detaching the abductor mid-abduction left the ship raised with its beam.")
	if(H.pixel_y)
		TEST_FAIL("Detaching the abductor mid-abduction left its target in the air.")
	A.abductor_finished(H, T, T)
	if(A.occupant)
		TEST_FAIL("A called-off abduction still took its target.")
	//The abduction timer is deleted with the abductor.
	A.attach(M)
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.action(H)
	qdel(A)
	if(H.pixel_y)
		TEST_FAIL("An abductor destroyed mid-abduction left its target in the air.")
	if(M.pixel_y || M.underlays.len)
		TEST_FAIL("An abductor destroyed mid-abduction left the ship raised with its beam.")

/datum/unit_test/mecha_prober_ejected_human/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/P = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/datum/organ/external/affected = H.get_organ(LIMB_GROIN)
	var/obj/item/weapon/paper/I = allocate(/obj/item/weapon/paper, P)
	P.probe_item = I
	//The human was ejected and someone else abducted before the probe finished.
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	H2.forceMove(A)
	A.occupant = H2
	P.probe_human_finished(H, affected, A)
	if(affected.hidden)
		TEST_FAIL("The prober implanted a human who had left the abductor.")
	if(P.probe_item != I)
		TEST_FAIL("The failed probe lost its item.")
	if(A.occupant != H2)
		TEST_FAIL("The failed probe ejected the abductor's new occupant.")
	if(P.probing)
		TEST_FAIL("The failed probe left its probing flag set.")
	A.go_out()
