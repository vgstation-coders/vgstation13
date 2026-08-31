/datum
	var/list/datum_components
	var/list/active_timers
	var/list/open_uis

/**
 * Called on all atoms at round start when the Atoms subsystem loads after the map and vaults are loaded in.
 *
 * Vital notes:
 * When overriding this proc on an atom, set src.initialized or call the /atom/ level parent somehow. Otherwise, things may get initialized twice in vaults.
 * This proc is called only by the atoms subsystem itself (during pregame), unless manually called (by New() usually).
 * If you include this in New(), check for SSatoms.initialized so that you don't initialize whatever you're spawning in twice.
 * if(ticker) isn't good enough, vaults can spawn in after the ticker is started but before the Atoms subsystem is started.
 */
/datum/proc/initialize()
	return TRUE

//Called when a variable is edited by admin powers
//Return 1 to block the varedit!
/datum/proc/variable_edited(variable_name, old_value, new_value)
	return
