/datum/map_element/fixedvault/centcomm
    name = "central command"
    file_path = "maps/odyssey/centcomm.dmm"
    vz_type = VZ_PROTECTED

/datum/map_element/fixedvault/centcomm/initialize(list/objects)
    ..()
    location.get_virtual_z()?.keep_active() // It has its own z-level on other maps, which never pauses
    // Odyssey packs centcomm into a virtual_z on a dynamic zLevel instead of its own
    // real z-level, so /obj/machinery/account_database/initialize()'s `z == map.zCentcomm`
    // check never matches and crew would spawn with no bank accounts.
    if(isnull(centcomm_account_db))
        for(var/obj/machinery/account_database/db in objects)
            centcomm_account_db = db
            break

/datum/map/active/is_centcomm(var/datum/virtual_z/vz)
    return istype(vz?.map_element, /datum/map_element/fixedvault/centcomm)

/datum/map_element/fixedvault/derelict
    name = "derelict space station"
    file_path = "maps/odyssey/derelict.dmm"
    vz_type = VZ_SPACE

/datum/map_element/fixedvault/dj_sat
    name = "abandoned DJ satellite"
    file_path = "maps/odyssey/dj_sat.dmm"
    vz_type = VZ_SPACE

/datum/map_element/fixedvault/vox_parking
    name = "Vox parking station"
    file_path = "maps/odyssey/vox_parking.dmm"
    vz_type = VZ_PARKING
