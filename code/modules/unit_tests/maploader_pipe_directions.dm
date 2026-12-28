// The map loader sets map-edited vars such as dir inside /atom/New(). A pipe that works out initialize_directions before it
// calls ..() would connect as if it had its default dir, so its neighbours wouldn't connect to it.
/datum/unit_test/maploader_pipe_directions/start()
	var/turf/T = get_test_centre()
	for(var/pipe_type in list(
		/obj/machinery/atmospherics/pipe/simple,
		/obj/machinery/atmospherics/pipe/manifold,
		/obj/machinery/atmospherics/pipe/layer_manifold,
		/obj/machinery/atmospherics/pipe/layer_adapter,
		/obj/machinery/atmospherics/pipe/simple/heat_exchanging,
		/obj/machinery/atmospherics/pipe/simple/heat_exchanging/junction,
		/obj/machinery/atmospherics/pipe/simple/heat_exchanging/he_manifold,
		/obj/machinery/atmospherics/unary/vent_pump,
		/obj/machinery/atmospherics/binary/valve,
		/obj/machinery/atmospherics/trinary/filter,
		))
		for(var/direction in cardinal)
			var/obj/machinery/atmospherics/pipe = maploader.instance_atom(pipe_type, list("dir" = direction), T.x, T.y, T.z, 0, TRUE)
			allocated += pipe
			var/loaded = "[pipe.initialize_directions] (heat exchange [pipe.initialize_directions_he])"
			pipe.update_dir()
			var/expected = "[pipe.initialize_directions] (heat exchange [pipe.initialize_directions_he])"
			if(loaded != expected)
				TEST_FAIL("[pipe_type] facing [dir2text(direction)] was loaded with initialize_directions [loaded], not [expected].")
