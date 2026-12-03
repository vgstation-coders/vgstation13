/datum/unit_test/mecha_generator_button/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)

	if(M.selected != G)
		fail("The generator did not become selected when attached.")
	M.selected = null

	G.activate()
	if(M.selected != G)
		fail("Pressing the generator's action button did not select it.")
	if(G.active)
		fail("Pressing the generator's action button toggled it on immediately instead of selecting it.")

	G.alt_action()
	if(!G.active)
		fail("Pressing the selected generator's action button did not turn it on.")
	G.alt_action()
	if(G.active)
		fail("Pressing the selected generator's action button again did not turn it off.")

	qdel(M)
