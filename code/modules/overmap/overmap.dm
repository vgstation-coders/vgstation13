/// d, the short way along a span whose ends meet: over -span/2 up to span/2. Exactly halfway round, it goes east or north.
/proc/overmap_short_way(d, span)
	if(span <= 0)
		return d
	d -= span * round(d / span)
	return d > span / 2 ? d - span : d

/// How far east (b - a) the chart takes you from x a to x b. On a chart whose edges wrap (one that's flown, see
/// /datum/overmap/var/navigable) that's the short way round.
/proc/overmap_dx(ax, bx)
	var/datum/overmap/O = SSovermap?.overmap
	return O?.navigable ? overmap_short_way(bx - ax, O.width) : bx - ax

/// As overmap_dx(), north from y a to y b
/proc/overmap_dy(ay, by)
	var/datum/overmap/O = SSovermap?.overmap
	return O?.navigable ? overmap_short_way(by - ay, O.height) : by - ay

/// Distance from (ax, ay) to (bx, by), the short way round a chart whose edges wrap
/proc/overmap_distance(ax, ay, bx, by)
	return sqrt(overmap_dx(ax, bx) ** 2 + overmap_dy(ay, by) ** 2)

/// Length of the path from (fx, fy) through each waypoint (list(x, y)) in order, then to (tx, ty)
/proc/overmap_path_length(fx, fy, list/waypoints, tx, ty)
	. = 0
	for(var/list/W in waypoints)
		. += overmap_distance(fx, fy, W[1], W[2])
		fx = W[1]
		fy = W[2]
	. += overmap_distance(fx, fy, tx, ty)

/**
 * # Overmap
 *
 * One sector chart. Holds every overmap object, places new points of interest and resolves docking ports to the
 * object they belong to. Maps subclass this to anchor their fixed sites and tune ships (see maps/odyssey/overmap.dm).
 */
/datum/overmap
	var/name = "Uncharted Sector"
	/// Chart size in overmap units
	var/width = 60
	var/height = 60
	/// Randomly placed points of interest keep at least this far from each other
	var/min_spacing = 6
	/// Randomly placed points of interest keep this far from the chart edge
	var/edge_margin = 3
	/// No overmap trip is shorter than this, however close the two points are
	var/min_travel_time = 20 SECONDS
	/// Speed (units per second) for ships configure_ship() doesn't tune
	var/default_ship_speed = 0.2
	/// Shuttle types that never go on the chart
	var/list/untracked_shuttles = list(/datum/shuttle/escape)
	/**
	 * Whether ships fly across this chart: consoles plot courses on it and trips take time by distance.
	 * FALSE charts the sector for show only (wall star maps). Shuttles keep their own consoles and timing, and are
	 * drawn crossing the chart while they're in hyperspace.
	 * A chart that's flown is a loop: its edges wrap, and every distance and bearing on it takes the short way round
	 * (overmap_dx()).
	 */
	var/navigable = TRUE

	var/list/datum/overmap_object/objects = list()
	var/list/datum/overmap_object/ship/ships = list()
	var/next_id = 0

/// Called once by SSovermap after shuttles are set up
/datum/overmap/proc/setup()
	place_sites()
	for(var/datum/planet_type/P in SSmapping.planets)
		register_planet(P)
	for(var/datum/encounter/E in SSmapping.encounters)
		register_encounter(E)
	for(var/datum/virtual_z/vz in map.vLevels)
		register_vlevel(vz)
	if(map.ship_shuttle)
		track(map.ship_shuttle)
	scan_shuttles()

/// Maps override this to put their fixed sites in chosen regions before the generic sweep places the rest
/datum/overmap/proc/place_sites()
	return

/// Moves travelling ships, and runs the helm of every ship on engines. Called every SSovermap fire.
/datum/overmap/proc/tick()
	for(var/datum/overmap_object/ship/S in ships)
		if(S.engine_driven)
			S.helm_tick()
		else if(S.state == OVERMAP_SHIP_TRAVELING)
			S.travel_tick()
		if(S.state == OVERMAP_SHIP_CRUISING)
			S.cruise_tick()

/// Whether a ship flown by hand is in hyperspace, so the chart moves every OVERMAP_FAST_TICK rather than OVERMAP_SLOW_TICK
/datum/overmap/proc/wants_fast_tick()
	for(var/datum/overmap_object/ship/S in ships)
		if(S.moving_under_engines())
			return TRUE
	return FALSE

//////////////////////////////
// Objects
//////////////////////////////

/datum/overmap/proc/add_object(datum/overmap_object/O)
	if(O in objects)
		return
	O.overmap = src
	O.id = "om[++next_id]"
	objects += O
	if(istype(O, /datum/overmap_object/ship))
		ships += O

/datum/overmap/proc/remove_object(datum/overmap_object/O)
	objects -= O
	ships -= O
	for(var/datum/overmap_object/ship/S in ships)
		if(S.anchor == O)
			S.anchor = null // The next scan_shuttles() finds where it is now
		if(S.origin == O)
			S.origin = null
		if(S.target == O)
			S.target = null // Keeps flying to target_x/y; travel_tick() sees if its port went too
		if(S.backdrop_planet == O)
			S.update_orbit_backdrop()

/datum/overmap/proc/find_by_id(id)
	for(var/datum/overmap_object/O in objects)
		if(O.id == id)
			return O

/// Puts O at a random free spot (inside rect = list(x1, y1, x2, y2) if given) and adds it to the chart
/datum/overmap/proc/place(datum/overmap_object/O, list/rect = null)
	var/list/pos = find_free_position(rect)
	O.x = pos[1]
	O.y = pos[2]
	add_object(O)
	return O

/// Returns list(x, y): a random spot at least min_spacing from other points of interest, or the roomiest of the tries
/datum/overmap/proc/find_free_position(list/rect = null)
	var/x1 = edge_margin
	var/y1 = edge_margin
	var/x2 = width - edge_margin
	var/y2 = height - edge_margin
	if(rect)
		x1 = clamp(rect[1], 0, width)
		y1 = clamp(rect[2], 0, height)
		x2 = clamp(rect[3], x1, width)
		y2 = clamp(rect[4], y1, height)
	var/best_x = (x1 + x2) / 2
	var/best_y = (y1 + y2) / 2
	var/best_clearance = -1
	for(var/attempt = 1 to 40)
		var/try_x = rand(round(x1 * 10), round(x2 * 10)) / 10
		var/try_y = rand(round(y1 * 10), round(y2 * 10)) / 10
		var/clearance = clearance_at(try_x, try_y)
		if(clearance >= min_spacing)
			return list(try_x, try_y)
		if(clearance > best_clearance)
			best_clearance = clearance
			best_x = try_x
			best_y = try_y
	return list(best_x, best_y)

/**
 * Puts O at a random free spot min_dist to max_dist from (cx, cy) and adds it to the chart.
 * The bearing is in degrees counterclockwise from east, between arc_from and arc_to.
 */
/datum/overmap/proc/place_near(datum/overmap_object/O, cx, cy, min_dist, max_dist, arc_from = 0, arc_to = 360)
	var/best_x = clamp(cx + min_dist, edge_margin, width - edge_margin)
	var/best_y = clamp(cy, edge_margin, height - edge_margin)
	var/best_clearance = -1
	for(var/attempt = 1 to 40)
		var/angle = rand(arc_from, arc_to)
		var/dist = rand(round(min_dist * 10), round(max_dist * 10)) / 10
		var/try_x = clamp(round(cx + dist * cos(angle), 0.1), edge_margin, width - edge_margin)
		var/try_y = clamp(round(cy + dist * sin(angle), 0.1), edge_margin, height - edge_margin)
		var/clearance = clearance_at(try_x, try_y)
		if(clearance >= min_spacing)
			best_x = try_x
			best_y = try_y
			break
		if(clearance > best_clearance)
			best_clearance = clearance
			best_x = try_x
			best_y = try_y
	O.x = best_x
	O.y = best_y
	add_object(O)
	return O

/// Distance from (px, py) to the nearest point of interest
/datum/overmap/proc/clearance_at(px, py)
	. = INFINITY
	for(var/datum/overmap_object/poi/P in objects)
		if(istype(P, /datum/overmap_object/poi/deep_space))
			continue
		. = min(., overmap_distance(px, py, P.x, P.y))

//////////////////////////////
// Points of interest
//////////////////////////////

/// Whether a vLevel gets a generic site from the sweep. Planets and encounters register through their own procs.
/datum/overmap/proc/should_register_vlevel(datum/virtual_z/vz)
	if(!vz || vz.overmap_poi)
		return FALSE
	if(vz in map.systemVLevels)
		return FALSE
	if(vz.linked_shuttle) // Transit and parking areas belong to a ship
		return FALSE
	if(vz.planet) // Registers when it finishes generating
		return FALSE
	for(var/datum/encounter/E in SSmapping.encounters)
		if(E.v == vz)
			return FALSE
	if(vz.level_type == VZ_TRANSIT || vz.level_type == VZ_PROTECTED)
		return FALSE
	return TRUE

/datum/overmap/proc/register_vlevel(datum/virtual_z/vz)
	if(!should_register_vlevel(vz))
		return null
	if(vz.level_type == VZ_PLANET)
		return add_site(vz, null, OVERMAP_KIND_PLANET, sprite = "planet_moon")
	return add_site(vz)

/// Adds a fixed site for vz, inside rect if given. Returns the existing PoI if vz already has one.
/datum/overmap/proc/add_site(datum/virtual_z/vz, site_name = null, kind = OVERMAP_KIND_SITE, list/rect = null, secret = FALSE, sprite = null)
	if(!vz)
		return null
	if(vz.overmap_poi)
		return vz.overmap_poi
	return place(new_site(vz, site_name, kind, secret, sprite), rect)

/// A fixed site for vz that isn't on the chart yet: place() or place_near() puts it there
/datum/overmap/proc/new_site(datum/virtual_z/vz, site_name = null, kind = OVERMAP_KIND_SITE, secret = FALSE, sprite = null)
	var/datum/overmap_object/poi/site/S = new()
	S.name = site_name || vlevel_display_name(vz)
	S.kind = kind
	S.secret = secret
	if(sprite)
		S.sprite = sprite
	S.link_vlevel(vz)
	return S

/// Charts one docking port apart from its vLevel, at (px, py) on the chart: see /datum/overmap_object/poi/dock.
/// Returns the existing PoI if D already has one.
/datum/overmap/proc/add_dock_site(obj/docking_port/destination/D, site_name = null, kind = OVERMAP_KIND_STATION, px, py, sprite = null)
	if(!D)
		return null
	if(D.overmap_poi)
		return D.overmap_poi
	var/datum/overmap_object/poi/dock/S = new()
	S.name = site_name || capitalize(D.areaname)
	S.kind = kind
	if(sprite)
		S.sprite = sprite
	S.link_dock(D)
	S.x = clamp(px, 0, width)
	S.y = clamp(py, 0, height)
	add_object(S)
	return S

/datum/overmap/proc/vlevel_display_name(datum/virtual_z/vz)
	if(vz.map_element)
		return capitalize(vz.map_element.name)
	return vz.name

/// The vLevel a map element of this type was loaded into
/datum/overmap/proc/find_element_vlevel(element_type)
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(istype(vz.map_element, element_type))
			return vz

/datum/overmap/proc/find_vlevel_named(vlevel_name)
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(vz.name == vlevel_name)
			return vz

/// The map's z-level z, unless there is none or it's a dynamic level that vLevels are packed into
/datum/overmap/proc/base_zlevel(z)
	if(!isnum(z) || z < 1 || z > map.zLevels.len)
		return null
	var/datum/zLevel/level = map.zLevels[z]
	if(!istype(level) || istype(level, /datum/zLevel/dynamic))
		return null
	return level

/// The vLevel spanning all of z-level z (see /datum/map/proc/linkVLevel())
/datum/overmap/proc/base_vlevel(z)
	var/datum/zLevel/level = base_zlevel(z)
	if(!level)
		return null
	for(var/datum/virtual_z/vz in level.virtual_z_levels)
		if(vz.id == z)
			return vz

/datum/overmap/proc/register_planet(datum/planet_type/P)
	if(!P?.v || P.v.overmap_poi)
		return null
	if(SSmapping.generating && SSmapping.current_planet == P) // Not done yet; registers when it is
		return null
	var/datum/overmap_object/poi/planet/O = new()
	O.planet = P
	O.name = P.planet_name
	O.desc = P.desc
	var/type_text = "[P.type]"
	O.subkind = copytext(type_text, findlasttext(type_text, "/") + 1) // "desert", "lava"...
	O.sprite = "planet_[P.icon_state]" // The planet scanner's art, at half size
	O.link_vlevel(P.v)
	return place(O)

/datum/overmap/proc/register_encounter(datum/encounter/E)
	if(!E?.v || E.v.overmap_poi)
		return null
	var/datum/overmap_object/poi/encounter/O = new()
	O.encounter = E
	O.name = E.encounter_name
	O.desc = E.desc
	O.link_vlevel(E.v)
	return place(O)

//////////////////////////////
// Ships
//////////////////////////////

/// Tracks shuttles that are on the chart but have no ship yet, and refreshes the ones that do
/datum/overmap/proc/scan_shuttles()
	for(var/datum/shuttle/S in shuttles)
		if(S.overmap_ship)
			S.overmap_ship.refresh_anchor()
		else if(should_track(S))
			track(S)

/datum/overmap/proc/should_track(datum/shuttle/S)
	if(!S || S.overmap_ship || !S.linked_area || !S.linked_port || !S.current_port)
		return FALSE
	if(is_type_in_list(S, untracked_shuttles))
		return FALSE
	return !!object_for_port(S.current_port)

/datum/overmap/proc/track(datum/shuttle/S)
	if(!S || S.overmap_ship || !S.linked_area || !S.linked_port)
		return null
	var/datum/overmap_object/ship/O = new(S)
	O.speed = default_ship_speed
	add_object(O)
	if(navigable && !S.transit_port) // Overmap trips wait in hyperspace
		var/obj/docking_port/destination/transit/T = generate_transit_area(S)
		if(T)
			S.set_transit_dock(T)
	configure_ship(O)
	O.refresh_anchor()
	return O

/// Maps override this to set speed, rerouting, deep space stops and small craft range per shuttle
/datum/overmap/proc/configure_ship(datum/overmap_object/ship/O)
	return

/// The sector's own ship, which star maps not mounted on a ship follow. Maps override this.
/datum/overmap/proc/home_ship()
	return null

/datum/overmap/proc/ship_for_shuttle(datum/shuttle/S)
	return S?.overmap_ship

/// The overmap object a docking port belongs to, or null if the port is off the chart
/datum/overmap/proc/object_for_port(obj/docking_port/destination/D)
	if(!D || !D.loc)
		return null
	for(var/datum/overmap_object/ship/S in ships)
		if(!S.shuttle)
			continue
		if(D == S.parking_port)
			return S.deep_space
		if(D in S.shuttle.docking_ports_aboard)
			return S
	// Only a PoI on this overmap: a unit test's overmap shares ports and vLevels that the map's own overmap has charted
	if(D.overmap_poi?.overmap == src)
		return D.overmap_poi
	var/datum/virtual_z/vz = D.get_virtual_z()
	if(vz?.overmap_poi?.overmap == src)
		return vz.overmap_poi
	// Another port in a ship's parking vLevel, like one made to dock alongside it (code/datums/docking.dm), is in deep space with it
	var/datum/overmap_object/ship/owner = vz?.linked_shuttle?.overmap_ship
	if(owner?.deep_space && vz.level_type == VZ_PARKING && owner.parking_port?.get_virtual_z() == vz)
		return owner.deep_space
	return null
