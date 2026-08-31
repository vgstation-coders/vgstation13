var/datum/subsystem/atoms/SSatoms

/datum/subsystem/atoms
	name       = "Atoms"
	init_order = SS_INIT_ATOMS
	flags      = SS_NO_FIRE

	/// Atoms queued for initialization while the subsystem hasn't started yet (created before SS_INIT_ATOMS, e.g. by the maploader).
	var/list/created_atoms = list()
	/// Atoms that asked for late initialization (returned INITIALIZE_HINT_LATELOAD during mapload).
	var/list/late_init_atoms = list()
	/// Tracks bad initialize() calls: atom type || bitflags of problems (see BAD_INIT_* defines).
	var/list/BadInitializeCalls = list()
	/// Current initialization state. One of INITIALIZATION_INSSATOMS, INITIALIZATION_INNEW_MAPLOAD or INITIALIZATION_INNEW_REGULAR.
	// Uses the base /datum/subsystem/initialized var (defaults to 0 = INITIALIZATION_INSSATOMS).

/datum/subsystem/atoms/New()
	NEW_SS_GLOBAL(SSatoms)

/datum/subsystem/atoms/Initialize(start_timeofday)
	initialized = INITIALIZATION_INNEW_MAPLOAD
	InitializeAtoms()
	initialized = INITIALIZATION_INNEW_REGULAR
	..()

/datum/subsystem/atoms/Recover()
	initialized = SSatoms.initialized
	if(initialized == INITIALIZATION_INNEW_MAPLOAD)
		InitializeAtoms()
	BadInitializeCalls = SSatoms.BadInitializeCalls
	created_atoms = SSatoms.created_atoms
	late_init_atoms = SSatoms.late_init_atoms

/**
 * Runs initialize(mapload) on every atom that hasn't been initialized yet.
 *
 * If `atoms` is provided, only those atoms are initialized. Otherwise every atom in the world is
 * considered. Any atoms created while the subsystem is in the INITIALIZATION_INSSATOMS state end up
 * in `created_atoms` and are picked up here as well.
 */
/datum/subsystem/atoms/proc/InitializeAtoms(list/atoms, list/atoms_to_return)
	if(initialized == INITIALIZATION_INSSATOMS)
		return

	CreateAtoms(atoms, atoms_to_return)

	if(late_init_atoms.len)
		for(var/I in 1 to late_init_atoms.len)
			var/atom/A = late_init_atoms[I]
			if(QDELETED(A))
				continue
			A.LateInitialize()
		log_debug("Late initialized [late_init_atoms.len] atoms", FALSE)
		late_init_atoms.Cut()

	if (created_atoms)
		atoms_to_return += created_atoms
		created_atoms = null

/**
 * Actually calls initialize(mapload) on the atoms. Exists so a runtime in the initialization logic
 * doesn't leave `initialized` in a broken state.
 */
/datum/subsystem/atoms/proc/CreateAtoms(list/atoms, list/atoms_to_return = null)
	if (atoms_to_return)
		LAZYINITLIST(created_atoms)

	var/list/mapload_arg = list(TRUE)

	if(atoms)
		for(var/I in 1 to atoms.len)
			var/atom/A = atoms[I]
			if(!A.initialized)
				if(TICK_CHECK)
					stoplag()
				InitAtom(A, TRUE, mapload_arg)
	else
		for(var/atom/A in world)
			if(!A.initialized)
				InitAtom(A, FALSE, mapload_arg)
				if(TICK_CHECK)
					stoplag()

/**
 * Initializes a single atom, calling initialize(mapload, ...) on it.
 *
 * `from_template` is set when the atom came from an explicit list passed to InitializeAtoms()
 * (e.g. a loaded map template) rather than the world sweep. The actual mapload boolean passed to
 * initialize() lives in `arguments[1]` (see /atom/New).
 *
 * Returns TRUE if the atom was deleted during initialization, FALSE otherwise.
 */
/datum/subsystem/atoms/proc/InitAtom(atom/A, from_template = FALSE, list/arguments)
	if(initialized == INITIALIZATION_INSSATOMS)
		created_atoms += A
		return FALSE

	if(QDELETED(A))
		// Was qdel'd before it could be initialized (e.g. cleaned up while waiting for SSatoms to run)
		BadInitializeCalls[A.type] |= BAD_INIT_QDEL_BEFORE
		return TRUE

	var/start_tick = world.timeofday
	var/hint = A.initialize(arglist(arguments))
	var/time = world.timeofday - start_tick
	if(time > 10) // initializes that take over a second are suspicious
		BadInitializeCalls[A.type] |= BAD_INIT_SLEPT

	var/qdeleted = FALSE
	switch(hint)
		if(INITIALIZE_HINT_NORMAL)
			// pass
		if(INITIALIZE_HINT_LATELOAD)
			if(arguments[1]) // mapload
				late_init_atoms += A
			else
				A.LateInitialize()
		if(INITIALIZE_HINT_QDEL)
			qdel(A)
			qdeleted = TRUE
		else
			BadInitializeCalls[A.type] |= BAD_INIT_NO_HINT

	if(!A) // possible harddel
		qdeleted = TRUE
	else if(!A.initialized)
		BadInitializeCalls[A.type] |= BAD_INIT_DIDNT_INIT

	return qdeleted || QDELETED(A)

/datum/subsystem/atoms/Shutdown()
	var/initlog = InitLog()
	if(initlog)
		text2file(initlog, "data/logs/initialize.log")

/datum/subsystem/atoms/proc/InitLog()
	. = ""
	for(var/path in BadInitializeCalls)
		. += "Path : [path] \n"
		var/fails = BadInitializeCalls[path]
		if(fails & BAD_INIT_DIDNT_INIT)
			. += "- Didn't call the /atom/initialize(mapload) parent\n"
		if(fails & BAD_INIT_NO_HINT)
			. += "- Didn't return an initialize hint\n"
		if(fails & BAD_INIT_QDEL_BEFORE)
			. += "- Qdel'd before initialize() ran\n"
		if(fails & BAD_INIT_SLEPT)
			. += "- Slept during initialize()\n"
