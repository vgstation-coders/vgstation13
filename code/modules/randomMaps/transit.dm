//Dynamically generated transit areas - welcome to the future
//Now with 100% less map elements due to virtual z-levels


//generate_transit_area proc
//Arguments: shuttle (/datum/shuttle object), direction (of the transit turfs), create_borders = 1 (if 0, people are not teleported when stepping out)
//Returns: docking port
/proc/generate_transit_area(datum/shuttle/shuttle)
	// A shuttle whose area isn't on the map (like the trade shuttle on test maps) has no size or docking port to build a transit area from
	if(!shuttle.linked_area || !shuttle.linked_port)
		return null

	var/obj/docking_port/destination/old_port = shuttle.transit_port
	if(shuttle.fits_own_vlevel(old_port, shuttle.get_transit_buffer())) // It already has one
		return old_port

	var/datum/virtual_z/transit_vz = map.addTransitVLevel(shuttle)

	//Transit turfs placed - place the docking port!
	//First, find the shuttle docking port's location relative to the shuttle's lower left corner
	var/list/offsets = shuttle.get_docking_port_offset()
	var/port_x = offsets[1]
	var/port_y = offsets[2]

	//Now calculate the location of the destination docking port
	//Docking ports dock like this: [  ][->][<-][  ], so the resulting coordinates will have to be shifted 1 turf in the direction of the shuttle docking port
	//Otherwise both arrows will be on the same turf
	var/dest_x = transit_vz.x_min + shuttle.get_transit_buffer() + port_x
	var/dest_y = transit_vz.y_min + shuttle.get_transit_buffer() + port_y
	var/turf/destination_turf = get_step(locate(dest_x, dest_y, transit_vz.z()), shuttle.linked_port.dir)

	var/obj/docking_port/destination/transit/result = new(destination_turf)
	result.dir = turn(shuttle.linked_port.dir, 180)

	shuttle.remove_own_vlevel(old_port)
	return result

//generate_parking_area proc
//Creates a small virtual z-level with space turfs for a shuttle to park in, with its docking_clearance of extra room around it
//Arguments: shuttle (/datum/shuttle object)
//Returns: docking port
/proc/generate_parking_area(datum/shuttle/shuttle)
	var/buffer = SHUTTLE_PARKING_BUFFER + shuttle.docking_clearance
	var/list/dims = shuttle.get_size()
	if(!dims)
		return null
	var/obj/docking_port/destination/old_port = shuttle.parking_port
	if(shuttle.fits_own_vlevel(old_port, buffer)) // It already has one
		return old_port
	var/shuttle_width = dims[1]
	var/shuttle_height = dims[2]
	var/datum/virtual_z/parking_vz = create_parking_vlevel(shuttle, shuttle_width + 2*buffer, shuttle_height + 2*buffer)

	var/list/offsets = shuttle.get_docking_port_offset()
	var/port_x = offsets[1]
	var/port_y = offsets[2]

	var/dest_x = parking_vz.x_min + buffer + port_x
	var/dest_y = parking_vz.y_min + buffer + port_y

	. = create_destination_port_facing(locate(dest_x, dest_y, parking_vz.z()), shuttle.linked_port.dir, "[shuttle.name] deep space parking")
	if(old_port && shuttle.overmap_ship?.parking_port == old_port)
		shuttle.overmap_ship.set_parking_port(.)
	shuttle.remove_own_vlevel(old_port)

//create_parking_vlevel proc
//Allocates an empty VZ_PARKING virtual z-level linked to a shuttle
//Arguments: shuttle (/datum/shuttle object), size_x, size_y, name (optional)
//Returns: virtual z-level
/proc/create_parking_vlevel(datum/shuttle/shuttle, size_x, size_y, name)
	var/datum/virtual_z/parking_vz = map.addVLevel(size_x, size_y)
	parking_vz.name = name ? name : "[shuttle.name] - parking area"
	parking_vz.level_type = VZ_PARKING
	parking_vz.linked_shuttle = shuttle
	return parking_vz

//create_destination_port_facing proc
//Places a destination docking port that a shuttle docking port on shuttle_port_turf, facing shuttle_port_dir, docks with
//Docking ports dock like this: [  ][->][<-][  ], so the destination port goes one turf in front of the shuttle port, facing back at it
//Arguments: shuttle_port_turf, shuttle_port_dir, areaname (optional)
//Returns: docking port, or null if that turf is off the map
/proc/create_destination_port_facing(turf/shuttle_port_turf, shuttle_port_dir, areaname)
	var/turf/destination_turf = get_step(shuttle_port_turf, shuttle_port_dir)
	if(!destination_turf)
		return null
	var/obj/docking_port/destination/result = new(destination_turf)
	result.dir = turn(shuttle_port_dir, 180)
	if(areaname)
		result.areaname = areaname
	return result
