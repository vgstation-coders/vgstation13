/* Shuttle loader: loads a shuttle from its own DMM instead of baking it into the map file.

A map lists /datum/map_element/shuttle subtypes in /datum/map/load_shuttles. During map init:
1. spawn_shuttle(), from SSmapping after the fixedvaults: allocates a VZ_PARKING vLevel big enough for
   the shuttle plus parking_buffer on each side, loads the DMM in its middle, and places a destination
   port in front of the shuttle's docking port, unless the DMM already maps one there.
2. The shuttle datum's initialize(), from setup_shuttles(): docks the shuttle to that port.
3. finalize(), at the end of setup_shuttles(): adds the parking port to the shuttle's destinations and
   gives the shuttle a transit vLevel, unless it uses NO_TRANSIT. If start_port_type is set, it then moves
   the shuttle to that port, so it starts the round docked somewhere on the map.

load_shuttle() runs all of that at once, for loading a shuttle mid-round.

Requirements and limits:
- The shuttle datum must already exist, created with a starting area path:
  var/global/datum/shuttle/foo/foo_shuttle = new(starting_area = /area/shuttle/foo)
- Areas are shared by type, so a shuttle type can only be loaded once, and its areas can't be
  mapped anywhere else.
- Fill the DMM's empty tiles with /turf/template_noop and /area/template_noop. The map loader
  resolves a plain /area to whatever area instance it finds first.
*/

// Every shuttle map element that loaded successfully, in load order
var/global/list/datum/map_element/shuttle/loaded_shuttle_elements = list()

/datum/map_element/shuttle
	name = "shuttle"
	file_path = null
	vz_type = VZ_PARKING

	// Exact type of the existing /datum/shuttle this DMM is the body of. Required.
	var/shuttle_datum_path = null

	// Empty space between the shuttle and the edges of its parking vLevel. Null means SHUTTLE_PARKING_BUFFER.
	// Anything up to TRANSITIONEDGE would let crew drift away as soon as they step outside, so it's raised past it.
	var/parking_buffer = null

	// Minimum parking vLevel size. The vLevel is never smaller than the shuttle plus parking_buffer on each side.
	var/parking_width = 0
	var/parking_height = 0

	// Optional destination port type already on the map, like a berth at a station. finalize() adds it to the shuttle's
	// destinations and moves the shuttle there, so it starts the round docked at it instead of in its parking vLevel.
	var/start_port_type = null

	// Set by spawn_shuttle()
	var/datum/shuttle/shuttle
	var/datum/virtual_z/parking_vz
	var/obj/docking_port/destination/parking_port
	var/created_parking_port = FALSE // FALSE if the DMM had its own destination port in front of the shuttle

	// Set by finalize() when the shuttle moved to its start_port_type
	var/obj/docking_port/destination/start_port

// Returns the existing shuttle datum of exactly this type. Subtypes don't count, so /datum/shuttle/escape doesn't return an escape pod.
/proc/find_shuttle_datum(shuttle_path)
	for(var/datum/shuttle/S in all_shuttle_datums)
		if(S.type == shuttle_path)
			return S

// Loads the shuttle into a new parking vLevel and places its parking port. Returns TRUE on success.
// The shuttle isn't usable until its initialize() and then finalize() have run; load_shuttle() does all of it.
/datum/map_element/shuttle/proc/spawn_shuttle()
	if(shuttle)
		warning("[type]: spawn_shuttle() called twice")
		return FALSE
	if(!file_path)
		warning("[type]: no file_path set")
		return FALSE
	if(!shuttle_datum_path)
		warning("[type]: no shuttle_datum_path set")
		return FALSE

	var/datum/shuttle/S = find_shuttle_datum(shuttle_datum_path)
	if(!S)
		warning("[type]: no /datum/shuttle of type [shuttle_datum_path] exists")
		return FALSE
	if(!S.starting_area_path)
		warning("[type]: [shuttle_datum_path] wasn't created with a starting area path, so its loaded areas can't be found")
		return FALSE
	S.resolve_linked_areas()
	for(var/area/A in S.linked_areas)
		if(A.contents.len)
			warning("[type]: [S.name] ([shuttle_datum_path]) is already on the map, and a shuttle type can only exist once")
			return FALSE

	assign_dimensions()
	if(!width || !height)
		warning("[type]: couldn't read the dimensions of [file_path]")
		return FALSE

	// vLevels can't be freed, so catch a DMM that lacks the shuttle's areas or a main docking port before allocating one.
	// The checks after load() still catch a port mapped outside the shuttle's areas.
	var/dmm = file2text(file_path)
	if(!findtext(dmm, "[S.starting_area_path]"))
		warning("[type]: [file_path] doesn't map [S.starting_area_path]")
		return FALSE
	var/static/regex/main_port_regex = regex(@"/obj/docking_port/shuttle(?!/dynamic\b)(?!\w)")
	if(!main_port_regex.Find(dmm))
		warning("[type]: [file_path] has no /obj/docking_port/shuttle other than dynamic docking ports")
		return FALSE

	var/buffer = (isnull(parking_buffer) ? SHUTTLE_PARKING_BUFFER : parking_buffer) + S.docking_clearance
	if(buffer <= TRANSITIONEDGE)
		warning("[type]: parking_buffer [buffer] is within TRANSITIONEDGE, using [TRANSITIONEDGE + 1] instead")
		buffer = TRANSITIONEDGE + 1
	var/vz_width = max(parking_width, width + buffer * 2)
	var/vz_height = max(parking_height, height + buffer * 2)

	parking_vz = create_parking_vlevel(S, vz_width, vz_height, "[name] parking")
	parking_vz.level_type = vz_type

	// Center the shuttle. load() takes the coordinates just below and left of the first loaded turf.
	var/x_offset = round((vz_width - width) / 2)
	var/y_offset = round((vz_height - height) / 2)
	if(!load(parking_vz.x_min - 1 + x_offset, parking_vz.y_min - 1 + y_offset, parking_vz.z()))
		warning("[type]: failed to load [file_path]")
		return FALSE

	// The areas have turfs now
	S.resolve_linked_areas()

	var/obj/docking_port/shuttle/shuttle_port = S.find_primary_docking_port()
	if(!shuttle_port)
		warning("[type]: [file_path] has no /obj/docking_port/shuttle inside [S.starting_area_path]")
		return FALSE

	var/turf/dock_turf = shuttle_port.get_docking_turf()
	if(!dock_turf)
		warning("[type]: the shuttle's docking port points off the map")
		return FALSE
	// A destination port mapped into the DMM in front of the shuttle's port is its home dock. Otherwise make one.
	parking_port = locate(/obj/docking_port/destination) in dock_turf
	if(!parking_port)
		parking_port = create_destination_port_facing(get_turf(shuttle_port), shuttle_port.dir)
		created_parking_port = TRUE

	shuttle = S
	S.parking_port = parking_port
	loaded_shuttle_elements += src
	return TRUE

// Runs after the shuttle datum's initialize(). Makes the parking port a destination and sets up transit.
/datum/map_element/shuttle/proc/finalize()
	if(!shuttle?.linked_port)
		warning("[type]: [shuttle ? shuttle.name : shuttle_datum_path] has no docking port after initialize(), so it can't move")
		return

	if(parking_port)
		if(created_parking_port)
			parking_port.areaname = "[shuttle.name] parking"
		shuttle.add_dock(parking_port)

	// The transit port isn't added as a destination. Shuttles that want it selectable (like the Odyssey's "Hyperspace") can add it in post_setup().
	if(!shuttle.transit_port && shuttle.use_transit != NO_TRANSIT)
		var/obj/docking_port/destination/transit/transit = generate_transit_area(shuttle)
		if(transit)
			shuttle.set_transit_dock(transit)

	if(start_port_type)
		move_to_start_port()

// Moves the shuttle from its parking port to the first free port of start_port_type
/datum/map_element/shuttle/proc/move_to_start_port()
	var/obj/docking_port/destination/D
	for(var/obj/docking_port/destination/candidate in all_docking_ports)
		if(istype(candidate, start_port_type) && !candidate.docked_with)
			D = candidate
			break
	if(!D)
		warning("[type]: no free [start_port_type] on the map, so [shuttle.name] stays in its parking vLevel")
		return
	shuttle.add_dock(D)
	if(!shuttle.move_to_dock(D, ignore_innacuracy = TRUE) || shuttle.current_port != D)
		warning("[type]: [shuttle.name] couldn't move to [D.areaname], so it stays in its parking vLevel")
		return
	start_port = D

// Map init: loads every entry in map.load_shuttles. setup_shuttles() initializes and finalizes them.
/proc/load_map_shuttles()
	for(var/T in map.load_shuttles)
		var/datum/map_element/shuttle/ME
		if(ispath(T, /datum/map_element/shuttle))
			ME = new T
		else if(istype(T, /datum/map_element/shuttle))
			ME = T
		else
			warning("load_map_shuttles: ignoring [T], which isn't a /datum/map_element/shuttle path or instance")
			continue
		ME.spawn_shuttle()

// Mid-round: loads a shuttle element and makes it ready to fly. Takes a /datum/map_element/shuttle path or instance.
// Returns the shuttle datum, or null on failure.
/proc/load_shuttle(element)
	var/datum/map_element/shuttle/ME
	if(ispath(element, /datum/map_element/shuttle))
		ME = new element
	else if(istype(element, /datum/map_element/shuttle))
		ME = element
	else
		warning("load_shuttle: [element] isn't a /datum/map_element/shuttle path or instance")
		return null

	if(!ME.spawn_shuttle())
		return null
	ME.parking_vz.initialize_turfs()

	var/datum/shuttle/S = ME.shuttle
	shuttles |= S // setup_shuttles() drops shuttles whose areas weren't loaded yet
	S.initialize()
	if(!S.linked_port)
		warning("load_shuttle: [S.name] ([S.type]) has no docking port after initialize()")
		return null
	ME.finalize()
	S.post_setup()
	return S
