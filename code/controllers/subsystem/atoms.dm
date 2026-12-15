var/datum/subsystem/atoms/SSatoms

/datum/subsystem/atoms
	name       = "Atoms"
	init_order = SS_INIT_ATOMS
	flags      = SS_NO_FIRE

	/// Atoms that asked for late initialization (returned INITIALIZE_HINT_LATELOAD during mapload), each with the
	/// run that owns it: a map load's batch source, or null for the world sweep. A run late-initializes only its own,
	/// so a load doesn't run another load's LateInitialize() while that one is still initializing its atoms.
	var/list/late_init_atoms = list()
	/// The run initializing atoms right now (see late_init_atoms), and the atoms it has initialized so far,
	/// those that initialize() procs create included. Set only while an atom initializes or late-initializes.
	var/current_run
	var/list/current_run_atoms
	/// Tracks bad initialize() calls: atom type || bitflags of problems (see BAD_INIT_* defines).
	var/list/BadInitializeCalls = list()
	// Current initialization state: the base /datum/subsystem/initialized var, holding one of
	// INITIALIZATION_INSSATOMS (0, the default), INITIALIZATION_INNEW_MAPLOAD or INITIALIZATION_INNEW_REGULAR.

	/// The batch of the map load placing its atoms right now, if any: list(source, list of atoms it created).
	/// Map loads don't nest: one can't start while another places its atoms, or from an atom's setup during a load.
	var/list/open_batch
	/// Batches paused while their loader yields; source -> its atom list. Other loads may run meanwhile.
	var/list/paused_batches = list()
	/// The state to return to when the open batch closes.
	var/base_initialized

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
	late_init_atoms = SSatoms.late_init_atoms
	open_batch = SSatoms.open_batch
	paused_batches = SSatoms.paused_batches
	base_initialized = SSatoms.base_initialized

/**
 * Starts deferring initialize() for atoms created by a map load. `source` identifies the load.
 *
 * Atoms created until the matching map_loader_stop() are initialized together when it runs, so each
 * initialize() sees the whole loaded map. Their initialize() gets only `mapload`, not the other
 * arguments given to new. Before SSatoms has started, atoms are deferred anyway and its world sweep
 * initializes them.
 *
 * Map loads don't nest. Returns FALSE, and the load must not happen, if another load is placing its atoms
 * or this is called from an atom's initialize() or LateInitialize() during a load or the world sweep.
 * Loads may take turns while one yields (map_loader_pause()).
 */
/datum/subsystem/atoms/proc/map_loader_begin(source)
	if(open_batch || current_run_atoms)
		// Logged, not a runtime: one would end whatever started the load along with it
		var/callee/loader = caller?.caller // Past /dmm_suite/load_map()
		WARNING("Map load [source] refused: [open_batch ? "map load [open_batch[1]] is placing its atoms" : "it was started from an atom's setup during a map load"], and map loads don't nest. Started by [loader ? "[loader.proc] ([loader.file]:[loader.line])" : "unknown"]")
		return FALSE
	base_initialized = initialized
	open_batch = list(source, list())
	initialized = INITIALIZATION_INSSATOMS
	return TRUE

/// Ends the batch opened by map_loader_begin(source) and initializes its atoms.
/// Returns the atoms it initialized, those their initialize() procs made included.
/datum/subsystem/atoms/proc/map_loader_stop(source)
	var/list/atoms = close_batch(source)
	if(initialized == INITIALIZATION_INSSATOMS)
		return list() // Not started yet: the world sweep initializes everything.
	return atoms | InitializeAtoms(atoms, source)

/// Lets atoms created while a loader yields initialize normally; resume with map_loader_resume().
/datum/subsystem/atoms/proc/map_loader_pause(source)
	paused_batches[source] = close_batch(source)

/datum/subsystem/atoms/proc/map_loader_resume(source)
	if(open_batch) // Can't happen: a load only yields with its batch closed
		stack_trace("Map load [source] resumed while map load [open_batch[1]] is placing its atoms")
		return
	base_initialized = initialized
	open_batch = list(source, paused_batches[source] || list())
	paused_batches -= source
	initialized = INITIALIZATION_INSSATOMS

/// Closes the open batch, which must be source's, and returns its atoms.
/datum/subsystem/atoms/proc/close_batch(source)
	if(!open_batch || open_batch[1] != source)
		stack_trace("Map load batch [source] closed without being open")
		return list()
	var/list/atoms = open_batch[2]
	open_batch = null
	initialized = base_initialized
	return atoms

/// Called from /atom/New while initialize() is deferred. The arguments given to new other than the location
/// are not kept: the deferred initialize() gets only `mapload`.
/datum/subsystem/atoms/proc/defer_atom(atom/A)
	if(open_batch && base_initialized != INITIALIZATION_INSSATOMS) // Before SSatoms starts, its world sweep finds them.
		var/list/batch_atoms = open_batch[2]
		batch_atoms += A

/**
 * Runs initialize(TRUE) on every atom that hasn't been initialized yet, then LateInitialize() on those that asked for it.
 *
 * If `atoms` is provided (a map load's batch), only those atoms are initialized, with `initialized` set to
 * INITIALIZATION_INNEW_MAPLOAD until their LateInitialize() calls are done; whenever CreateAtoms() yields,
 * the state outside the batch applies instead. Otherwise every atom in the world is considered, and the
 * caller sets the state.
 */
/datum/subsystem/atoms/proc/InitializeAtoms(list/atoms, source)
	if(initialized == INITIALIZATION_INSSATOMS)
		return list()
	var/list/run_atoms = list()

	// For a batch, the state in effect outside it. A list, so it stays current if CreateAtoms() runtimes.
	var/list/outer_state
	if(atoms)
		outer_state = list(initialized)
		initialized = INITIALIZATION_INNEW_MAPLOAD

	CreateAtoms(atoms, outer_state, source, run_atoms)

	// Until none are left: an atom a LateInitialize() creates may ask for its own.
	// The world sweep takes every one left, like the atoms it initializes.
	var/late_count = 0
	while(TRUE)
		var/list/late = list()
		for(var/atom/A in late_init_atoms)
			if(!atoms || late_init_atoms[A] == source)
				late += A
		if(!late.len)
			break
		late_init_atoms -= late
		late_count += late.len
		for(var/atom/A in late)
			if(QDELETED(A))
				continue
			var/previous_run = current_run
			var/list/previous_run_atoms = current_run_atoms
			current_run = source
			current_run_atoms = run_atoms
			A.LateInitialize()
			current_run = previous_run
			current_run_atoms = previous_run_atoms
	if(late_count)
		log_debug("Late initialized [late_count] atoms", FALSE)

	if(outer_state)
		initialized = outer_state[1]
	return run_atoms

/**
 * Actually calls initialize(TRUE) on the atoms. Exists so a runtime in the initialization logic
 * doesn't leave `initialized` in a broken state.
 *
 * For a batch, `outer_state` is a one-item list holding the state outside the batch: it applies while
 * this proc sleeps, so atoms other code creates meanwhile initialize as they would outside the batch,
 * and it is updated on waking, as another load may have changed the state in the meantime.
 */
/datum/subsystem/atoms/proc/CreateAtoms(list/atoms, list/outer_state, source, list/run_atoms)
	var/list/mapload_arg = list(TRUE)
	var/previous_run = current_run
	var/list/previous_run_atoms = current_run_atoms

	if(atoms)
		for(var/I in 1 to atoms.len)
			var/atom/A = atoms[I]
			if(A && !A.initialized)
				if(TICK_CHECK)
					initialized = outer_state[1]
					stoplag()
					outer_state[1] = initialized
					initialized = INITIALIZATION_INNEW_MAPLOAD
					if(!A || A.initialized) // Initialized while we slept
						continue
				previous_run = current_run
				previous_run_atoms = current_run_atoms
				current_run = source
				current_run_atoms = run_atoms
				InitAtom(A, TRUE, mapload_arg)
				current_run = previous_run
				current_run_atoms = previous_run_atoms
	else
		// Atoms created while this sleeps initialize at once with mapload TRUE, so none is missed.
		for(var/atom/A in world)
			if(!A.initialized)
				previous_run = current_run
				previous_run_atoms = current_run_atoms
				current_run = null
				current_run_atoms = run_atoms
				InitAtom(A, FALSE, mapload_arg)
				current_run = previous_run
				current_run_atoms = previous_run_atoms
				if(TICK_CHECK)
					stoplag()

/**
 * Initializes a single atom, calling initialize(mapload, ...) on it.
 *
 * `from_template` is set when the atom came from an explicit list passed to InitializeAtoms()
 * (e.g. a loaded map template) rather than the world sweep. The actual mapload boolean passed to
 * initialize() lives in `arguments[1]`. When /atom/New initializes the atom at once, the rest of
 * `arguments` are the ones given to new; an atom whose initialize() was deferred gets only `list(TRUE)`.
 *
 * Returns TRUE if the atom was deleted during initialization, FALSE otherwise.
 */
/datum/subsystem/atoms/proc/InitAtom(atom/A, from_template = FALSE, list/arguments)
	if(initialized == INITIALIZATION_INSSATOMS)
		defer_atom(A)
		return FALSE

	if(QDELETED(A))
		// Was qdel'd before it could be initialized (e.g. cleaned up while waiting for SSatoms to run)
		BadInitializeCalls[A.type] |= BAD_INIT_QDEL_BEFORE
		return TRUE

	if(current_run_atoms)
		current_run_atoms += A
	var/start_time = world.time
	var/hint = A.initialize(arglist(arguments))
	if(world.time != start_time) // Game time only moves on if initialize() slept, however long it took on the wall clock
		BadInitializeCalls[A.type] |= BAD_INIT_SLEPT

	var/qdeleted = FALSE
	switch(hint)
		if(INITIALIZE_HINT_NORMAL)
			// pass
		if(INITIALIZE_HINT_LATELOAD)
			if(arguments[1]) // mapload
				// Its run's, or for one that initializes in New() while a load is open (INITIALIZE_IMMEDIATE), that load's
				var/owner = current_run
				if(!current_run_atoms && open_batch)
					owner = open_batch[1]
				late_init_atoms[A] = owner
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
