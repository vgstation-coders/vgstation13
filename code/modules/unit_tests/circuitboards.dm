/datum/unit_test/circuitboards/start()
	var/list/abstract_types = list(
		/obj/item/weapon/circuitboard/sorting_machine,
		/obj/item/weapon/circuitboard/telecomms,
	)
	for(var/cb_type in subtypesof(/obj/item/weapon/circuitboard) - /obj/item/weapon/circuitboard/small) //blank base types
		var/obj/item/weapon/circuitboard/instance = allocate(cb_type)

		var/req_components = instance.req_components
		for(var/component in req_components)
			if(!ispath(component))
				if(istext(component))
					TEST_FAIL("[cb_type] specified [component] as a text string")
				else
					TEST_FAIL("[cb_type] specified an invalid [component]")
			var/component_amount = req_components[component]
			if(!isnum(component_amount))
				TEST_FAIL("[cb_type] specified an invalid amount for the [component] component: [component_amount]")

		var/build_path = instance.build_path
		var/board_type = instance.board_type
		qdel(instance) // Hundreds of boards: don't keep them all until the test ends
		if(cb_type in abstract_types)
			continue
		if(board_type == OTHER)
			continue

		if(!ispath(build_path))
			if(istext(build_path))
				TEST_FAIL("[cb_type] specified build_path as a text string")
			else
				TEST_FAIL("[cb_type] specified an invalid build_path")
