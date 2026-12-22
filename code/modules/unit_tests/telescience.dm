// The telepad console's Z coordinate is a vLevel id, which has nothing to do with the number of physical z-levels.
/datum/unit_test/telescience_targets
	uses_test_area = FALSE

/datum/unit_test/telescience_targets/start()
	var/datum/virtual_z/open = map.addVLevel(20)
	open.teleJammed = VZ_TELEPORTATION_ALLOWED
	var/datum/virtual_z/forbidden = map.addVLevel(20)
	forbidden.teleJammed = VZ_TELEPORTATION_FORBIDDEN
	var/datum/virtual_z/protected = map.addVLevel(20)
	protected.level_type = VZ_PROTECTED
	protected.teleJammed = VZ_TELEPORTATION_ALLOWED
	var/obj/machinery/computer/telescience/console = allocate(/obj/machinery/computer/telescience, locate(open.x_min + 10, open.y_min + 10, open.z()))
	QDEL_NULL(console.cell) // So tampering with it can't set it off

	TEST_ASSERT(console.can_target_vlevel(open.id), "The console refuses an ordinary vLevel, [open.id]")
	TEST_ASSERT(!console.can_target_vlevel(protected.id), "The console accepts a protected vLevel")
	TEST_ASSERT(!console.can_target_vlevel(forbidden.id), "The console accepts a vLevel that forbids teleporting")
	TEST_ASSERT(!console.can_target_vlevel(0), "The console accepts Z 0")
	TEST_ASSERT(!console.can_target_vlevel(protected.id + 1), "The console accepts a Z past the last vLevel")

	var/list/picked = list()
	for(var/i in 1 to 100)
		console.npc_tamper_act(null)
		picked["[console.z_co]"] = TRUE
		if(console.z_co != 1 && !console.can_target_vlevel(console.z_co)) // It starts at 1
			TEST_FAIL("Tampering set the Z coordinate to [console.z_co], which the console doesn't accept")
			return
	TEST_ASSERT(picked.len > 1, "Tampering never changed the Z coordinate")
