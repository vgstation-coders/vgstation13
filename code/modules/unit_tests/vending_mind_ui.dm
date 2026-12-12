// Tests for the diegetic vending machine interfaces, see code/_onclick/mindUI/vending/vending_window.dm

// Every machine with a diegetic interface has a schema that draws its shelf, its product bin and its controls
/datum/unit_test/vending_mind_ui_schemas/start()
	for(var/controls_type in subtypesof(/datum/mind_ui/vending_controls))
		var/datum/mind_ui/vending_controls/controls = controls_type
		var/controls_schema = initial(controls.schema_id)
		if(!get_mind_ui_schema(controls_schema))
			fail("[controls_type] has the schema \"[controls_schema]\", which doesn't exist.")
	var/machines = 0
	for(var/vending_type in typesof(/obj/machinery/vending))
		var/obj/machinery/vending/prototype = vending_type
		var/schema_id = initial(prototype.mind_ui_schema)
		if(!schema_id)
			continue
		machines++
		var/datum/mind_ui_schema/S = get_mind_ui_schema(schema_id)
		if(!S)
			fail("[vending_type] has the mind_ui_schema \"[schema_id]\", which doesn't exist.")
			continue
		for(var/list/problem in S.problems)
			if(problem["level"] == "error")
				fail("[S.file]: [problem["path"]]: [problem["message"]]")
		if(!vending_shelf_size(S.data))
			fail("[S.file] has no child repeating \"products\", so [vending_type] shows no products.")
		// The coin slot is optional: wall machines like the NanoMed take no coins
		var/list/missing = list("bin", "display", "card_reader", "hatch")
		for(var/list/element in S.data["elements"])
			missing -= element["id"]
		for(var/id in missing)
			fail("[S.file] has no element with the id \"[id]\", so [vending_type] has no [replacetext(id, "_", " ")].")
		var/has_keypad = FALSE
		var/has_wires = FALSE
		var/has_owner_panel = FALSE
		for(var/list/child in S.data["children"])
			var/child_type = text2path(child["type"])
			if(ispath(child_type, /datum/mind_ui/vending_controls/keypad))
				has_keypad = TRUE
			else if(child_type == /datum/mind_ui/vending_controls/wire_panel)
				has_wires = TRUE
			else if(child_type == /datum/mind_ui/vending_controls/owner_panel)
				has_owner_panel = TRUE
		if(!has_keypad)
			fail("[S.file] has no /datum/mind_ui/vending_controls/keypad child, so [vending_type] has no keypad.")
		if(!has_wires)
			fail("[S.file] has no /datum/mind_ui/vending_controls/wire_panel child, so [vending_type]'s wires can't be reached.")
		if(initial(prototype.is_custom_machine) && !has_owner_panel)
			fail("[S.file] has no /datum/mind_ui/vending_controls/owner_panel child, so [vending_type]'s owner can't stock it.")
	if(machines < 56)
		fail("Only [machines] vending machines have a diegetic interface, there should be at least 56.")
	// Machines without a schema of their own get the generic one
	var/obj/machinery/vending/base = /obj/machinery/vending
	assert_eq(initial(base.mind_ui_schema), "vending_generic")

/datum/mind_ui/window/vending/unit_test

/datum/mind_ui/window/vending/unit_test/GetState(var/mob/user)
	return always_state

/datum/mind_ui/window/vending/unit_test/proc/CountElements(var/element_type)
	. = 0
	for(var/datum/mind_ui/ui in GetTree())
		for(var/obj/abstract/mind_ui_element/E in ui.elements)
			if(istype(E, element_type) && !E.invisibility)
				.++

/datum/mind_ui/window/vending/unit_test/proc/FindElement(var/element_type)
	for(var/datum/mind_ui/ui in GetTree())
		for(var/obj/abstract/mind_ui_element/E in ui.elements)
			if(istype(E, element_type) && !E.invisibility)
				return E
	return null

/datum/mind_ui/window/vending/unit_test/proc/FindWire(var/colour)
	for(var/datum/mind_ui/ui in GetTree())
		for(var/obj/abstract/mind_ui_element/hoverable/vending_wire/E in ui.elements)
			if(E.colour == colour && !E.invisibility)
				return E
	return null

// Deletes what a test left on turfs, except what was there before it. The view helper's mob (see dview()) can be left there by the code being tested, and must never be deleted.
/proc/vending_test_clean_up(var/list/turfs, var/list/already_there)
	for(var/turf/T in turfs)
		for(var/atom/movable/AM in T.contents - already_there)
			if(!istype(AM, /mob/dview))
				vending_test_delete(AM)

// Deletes something a test made. The view helper's mob can also be left inside a machine, like the trade probe with its random
// stock, so it's taken out first.
/proc/vending_test_delete(var/atom/movable/AM)
	for(var/mob/dview/helper in AM)
		helper.loc = null
	qdel(AM)

// The first line W's display shows instead of the code typed, if any. Checks compare this rather than a ?: expression, which
// assert_eq() would read wrong: it doesn't put its arguments in brackets.
/proc/vending_test_message(var/datum/mind_ui/window/vending/W)
	return W?.message ? W.message[1] : null

/datum/unit_test/vending_mind_ui/start()
	// Inside the station like the other tests: on run_loc_bottom_left, space transit carries the human away from the machine
	var/turf/centre = locate(100, 100, 1)
	var/turf/beside = locate(101, 100, 1)
	var/list/already_there = centre.contents + beside.contents
	var/mob/living/carbon/human/H = new(centre)
	var/datum/mind/M = new("vending_mind_ui_unit_test")
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cigarette/V = new(beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1

	// Without a client, attack_hand() keeps using the HTML window
	if(V.open_mind_ui(H))
		fail("open_mind_ui() opened the diegetic interface for a mob without a client.")

	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		fail("The cigarette machine's window didn't open.")
		qdel(V)
		qdel(H)
		return
	if(!W.active)
		fail("The window wasn't displayed.")
	// The cigarette machine shows 4 rows of 2 packs, like its sprite
	assert_eq(W.shelf_size, 8)
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), min(V.product_records.len, W.shelf_size))
	if(!W.GetSchemaElement("bin") || !W.GetSubUI(/datum/mind_ui/vending_controls/keypad) || !W.GetSubUI(/datum/mind_ui/vending_controls/wire_panel))
		fail("The window is missing its product bin, its keypad or its wires.")

	// Typing a code shows its product's price, E starts paying for it, C cancels
	var/datum/data/vending_product/first = V.product_records[1]
	first.price = 50
	W.Act("key", list("key" = "0"))
	W.Act("key", list("key" = "1"))
	assert_eq(W.input, "01")
	var/list/lines = W.GetDisplayLines()
	assert_eq(lines[1], "01")
	assert_eq(lines[2], "$50")
	W.Act("enter")
	assert_eq(V.currently_vending, first)
	lines = W.GetDisplayLines()
	assert_eq(lines[1], "PAY")
	W.Act("key", list("key" = "5"))
	assert_eq(W.input, "")
	W.Act("clear")
	if(V.currently_vending)
		fail("C didn't cancel the payment.")

	// Free products are vended at once, and drop into the bin
	var/datum/data/vending_product/second = V.product_records[2]
	second.price = 0
	var/amount = second.amount
	W.Act("select", list("code" = "02"))
	assert_eq(W.input, "02")
	W.Act("enter")
	assert_eq(second.amount, amount - 1)
	if(!W.CountElements(/obj/abstract/mind_ui_element/effect))
		fail("Nothing dropped into the product bin.")
	V.vend_ready = 1

	// Codes without a product
	W.Act("key", list("key" = "9"))
	W.Act("key", list("key" = "9"))
	W.Act("enter")
	assert_eq(W.input, "")
	assert_eq(vending_test_message(W), "ERROR")

	// What lies on the machine's tile, which the window covers, shows in the product bin, which hands it over
	var/obj/abstract/mind_ui_element/hoverable/vending_bin/bin = W.GetSchemaElement("bin")
	if(!istype(bin))
		fail("The product bin is [bin ? bin.type : "missing"].")
	else
		if(!(bin in fast_objects))
			fail("The product bin isn't checked twice a second.")
		var/obj/item/weapon/paper/dropped = new(beside)
		bin.process()
		assert_eq(bin.shown, "\ref[dropped]")
		W.Act("take")
		assert_eq(H.get_active_hand(), dropped)
		bin.process()
		if(bin.shown == "\ref[dropped]")
			fail("The product bin still shows what was taken out of it.")
		H.drop_item(dropped, H.loc)
		qdel(dropped)

	// Dragging the window by its move button puts the middle of the button where the mouse button is let go, and leaves it there
	var/obj/abstract/mind_ui_element/hoverable/movable/handle = W.GetSchemaElement("move")
	if(!istype(handle))
		fail("The window has no move button.")
	else
		var/icon/handle_icon = icon(handle.icon, handle.icon_state)
		for(var/drag = 1 to 2) // MouseUp() and MouseDrop() both move it
			handle.MoveLoc("screen-loc=3:16,4:16")
			var/list/where = mind_ui_screen_loc_pixels(handle.screen_loc, getviewsize(world.view))
			if(!where)
				fail("The move button's screen_loc \"[handle.screen_loc]\" can't be read.")
				break
			assert_eq(where[1] + round(handle_icon.Width() / 2), 2 * WORLD_ICON_SIZE + 16)
			assert_eq(where[2] + round(handle_icon.Height() / 2), 3 * WORLD_ICON_SIZE + 16)

	// A coin unlocks the premium shelf, and taking it back hides it again
	var/obj/item/weapon/coin/iron/coin = new(H.loc)
	H.put_in_hands(coin)
	W.Act("coin")
	assert_eq(V.coin, coin)
	assert_eq(W.category, VEND_CAT_COIN)
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), V.coin_records.len)
	W.Act("remove_coin")
	if(V.coin)
		fail("The coin wasn't given back.")
	update_mind_uis(V)
	assert_eq(W.category, VEND_CAT_NORMAL)

	// Hacked machines show their contraband shelf
	V.extended_inventory = 1
	W.Act("category", list("dir" = "1"))
	assert_eq(W.category, VEND_CAT_HIDDEN)
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), V.hidden_records.len)

	// The maintenance hatch, and the wires behind it
	H.drop_item(H.get_active_hand(), H.loc)
	var/obj/item/tool/screwdriver/screwdriver = new(H.loc)
	H.put_in_hands(screwdriver)
	W.Act("hatch")
	if(!V.panel_open)
		fail("The screwdriver didn't open the maintenance hatch.")
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_wire), V.wires.wires.len)
	H.drop_item(screwdriver, H.loc)
	var/obj/item/tool/wirecutters/cutters = new(H.loc)
	H.put_in_hands(cutters)
	var/colour = V.wires.wires[1]
	if(!V.wires.CanReach(H))
		fail("[H] at ([H.x], [H.y], [H.z]) in [H.loc] can't reach the wires of [V] at ([V.x], [V.y], [V.z]) in [V.loc].")
	if(!V.wires.CanUse(H))
		fail("[H] can't use the wires: dexterity [H.dexterity_check()], incapacitated [H.incapacitated()], lying [H.lying], electrified [V.seconds_electrified].")
	if(V.wires.GetTool(H) != cutters)
		fail("[H] is holding [V.wires.GetTool(H)] instead of the wirecutters.")
	W.Act("wire", list("colour" = colour))
	if(!V.wires.IsColourCut(colour))
		fail("The wirecutters didn't cut the [colour] wire.")
	W.Act("wire", list("colour" = colour))
	if(V.wires.IsColourCut(colour))
		fail("The wirecutters didn't mend the [colour] wire.")

	// Assemblies attached to a wire show on it: signalers with a sprite of their own, the others as they look
	H.drop_item(cutters, H.loc)
	var/obj/item/device/assembly/timer/timer = new(H.loc)
	H.put_in_hands(timer)
	W.Act("wire", list("colour" = colour))
	if(V.wires.GetAttached(colour) != timer)
		fail("The timer wasn't attached to the [colour] wire.")
	var/obj/abstract/mind_ui_element/hoverable/vending_wire/wire = W.FindWire(colour)
	if(!wire)
		fail("The [colour] wire isn't on the wire panel.")
	else
		if(!findtext(wire.tooltip_content, "[timer]"))
			fail("The [colour] wire's tooltip doesn't name the timer attached to it: [wire.tooltip_content]")
		assert_eq(wire.overlays.len, 1)
		var/image/timer_art = vending_wire_assembly_art(wire.icon, timer)
		assert_eq(timer_art.icon_state, timer.icon_state)
		var/obj/item/device/assembly/signaler/signaler = new(H.loc)
		var/image/signaler_art = vending_wire_assembly_art(wire.icon, signaler)
		assert_eq(signaler_art.icon_state, "signaler")
		qdel(signaler)
	W.Act("wire", list("colour" = colour)) // with an empty hand, takes it back
	if(V.wires.IsAttached(colour) || timer.loc != H)
		fail("Clicking the [colour] wire with an empty hand didn't give the timer back.")
	H.drop_item(timer, H.loc)
	H.put_in_hands(cutters)

	// Losing power closes the window
	V.stat |= NOPOWER
	update_mind_uis(V)
	if(!W.gcDestroyed)
		fail("The window stayed open on an unpowered machine.")
		qdel(W)

	// The test area is only cleared around run_loc_bottom_left, so remove the human, the machine and what they dropped
	qdel(cutters)
	vending_test_clean_up(list(centre, beside), already_there)

// The window closes as soon as its machine is out of reach: when its user moves, or else at the product bin's next check
/datum/unit_test/vending_mind_ui_reach/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/beside = locate(101, 100, 1)
	var/turf/away = locate(99, 100, 1)
	var/list/already_there = centre.contents + beside.contents + away.contents
	var/mob/living/carbon/human/H = new(centre)
	var/datum/mind/M = new("vending_mind_ui_reach_unit_test")
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cigarette/V = new(beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0

	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		fail("The cigarette machine's window didn't open.")
	else
		H.forceMove(away)
		if(!W.gcDestroyed)
			fail("Stepping away from the machine didn't close its window.")
			qdel(W)

	// Moves the window isn't told about
	H.forceMove(centre)
	W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		fail("The cigarette machine's window didn't open again.")
	else
		H.loc = away
		var/obj/abstract/mind_ui_element/hoverable/vending_bin/bin = W.GetSchemaElement("bin")
		bin?.process()
		if(!W.gcDestroyed)
			fail("The product bin didn't close the window of a machine out of reach.")
			qdel(W)

	M.current = null
	H.mind = null
	vending_test_clean_up(list(centre, beside, away), already_there)

// Shelves with more products than slots have pages, and machines with an ID lock refuse those without access
/datum/unit_test/vending_mind_ui_paging/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/beside = locate(101, 100, 1)
	var/list/already_there = centre.contents + beside.contents
	var/mob/living/carbon/human/H = new(centre)
	var/datum/mind/M = new("vending_mind_ui_paging_unit_test")
	M.current = H
	H.mind = M
	var/obj/machinery/vending/boozeomat/V = new(beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1

	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		fail("The Booze-O-Mat's window didn't open.")
		qdel(V)
		qdel(H)
		return
	var/products = V.product_records.len
	if(products <= W.shelf_size)
		fail("The Booze-O-Mat has [products] products for [W.shelf_size] slots, so its shelf has no second page to test.")
	var/pages = -round(-products / W.shelf_size)
	assert_eq(W.GetPageCount(), pages)
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), W.shelf_size)

	// The last page shows what's left, and the next page after it is the first one
	for(var/i = 1 to pages - 1)
		W.Act("page", list("dir" = "1"))
	assert_eq(W.page, pages)
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), products - (pages - 1) * W.shelf_size)
	W.Act("page", list("dir" = "1"))
	assert_eq(W.page, 1)

	// Codes reach products on other pages, but not without access to the bar
	var/index = W.shelf_size + 1
	var/datum/data/vending_product/R = V.product_records[index]
	var/amount = R.amount
	var/code = W.FormatCode(index)
	for(var/i = 1 to length(code))
		W.Act("key", list("key" = copytext(code, i, i + 1)))
	assert_eq(W.input, code)
	W.Act("enter")
	assert_eq(vending_test_message(W), "DENIED")
	assert_eq(R.amount, amount)

	var/obj/item/weapon/card/id/card = new(centre)
	card.access = list(access_bar)
	H.put_in_hands(card)
	W.Act("enter")
	assert_eq(R.amount, amount - 1)

	qdel(W)
	qdel(card)
	vending_test_clean_up(list(centre, beside), already_there)

// Products are drawn like a new one of their item: every product of every diegetic machine can be made and drawn on the screen.
// What isn't an item (the mobs and machines some machines sell), and the products of machines that don't make them, are drawn
// with their type's icon, and machines that hide their products draw a wrapped package for each.
/datum/unit_test/vending_mind_ui_product_art/start()
	var/turf/centre = locate(100, 100, 1)
	var/list/sampled = list()
	for(var/vending_type in typesof(/obj/machinery/vending))
		var/obj/machinery/vending/prototype = vending_type
		if(!initial(prototype.mind_ui_schema))
			continue
		var/obj/machinery/vending/V = new vending_type(centre)
		var/list/paths = V.products + V.contraband + V.premium + V.vouched
		if(istype(V, /obj/machinery/vending/old_vendotron)) // its stock is picked at random from these
			var/obj/machinery/vending/old_vendotron/O = V
			paths |= O.commonStock + O.uncommonStock + O.rareStock
		for(var/path in paths)
			var/key = "[V.mind_ui_hide_products] [path]"
			if(sampled[key])
				continue
			sampled[key] = TRUE
			var/datum/data/vending_product/R = new
			R.product_path = path
			var/image/art = V.mind_ui_product_image(R)
			if(!art)
				fail("[vending_type] can't draw [path].")
				continue
			if(art.plane != FLOAT_PLANE || art.pixel_x != vending_art_centring(art.icon, art.icon_state) || art.pixel_y)
				fail("[path] is drawn on plane [art.plane] at ([art.pixel_x], [art.pixel_y]), instead of centred on the product slot.")
			if(V.mind_ui_hide_products)
				if(art.icon_state != "mystery")
					fail("[vending_type] hides its products, but draws [path] as [art.icon_state].")
			else if(!V.mind_ui_make_products || !ispath(path, /obj/item))
				var/atom/movable/thing = path
				if(art.icon != initial(thing.icon) || art.icon_state != initial(thing.icon_state))
					fail("[vending_type] should draw [path] with its type's icon, but doesn't.")
		vending_test_delete(V)
	if(!sampled.len)
		fail("No product of a diegetic vending machine was drawn.")
	// Sprites drawn off the middle of their icon are centred on their slot
	if(vending_art_centring('icons/obj/drinks.dmi', "groans") >= 0)
		fail("The Groans can, drawn right of the middle of its icon, isn't moved left to centre it on its slot.")
	if(vending_art_centring('icons/obj/drinks.dmi', "cola"))
		fail("The cola can, drawn in the middle of its icon, is moved [vending_art_centring('icons/obj/drinks.dmi', "cola")] pixels.")

// Every machine with a diegetic interface, subtypes that inherit one included, opens it with its first page of products,
// and paging through each of its shelves shows every product of that shelf once
/datum/unit_test/vending_mind_ui_every_machine/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/beside = locate(101, 100, 1)
	var/list/already_there = centre.contents + beside.contents
	var/mob/living/carbon/human/H = new(centre)
	var/datum/mind/M = new("vending_mind_ui_every_machine_unit_test")
	M.current = H
	H.mind = M
	for(var/vending_type in typesof(/obj/machinery/vending))
		var/obj/machinery/vending/prototype = vending_type
		if(!initial(prototype.mind_ui_schema))
			continue
		var/obj/machinery/vending/V = new vending_type(beside)
		if(!V.product_records.len)
			V.build_inventories()
		V.stat = 0
		var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
		if(!W)
			fail("[vending_type]'s window didn't open.")
		else
			var/shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
			var/expected = min(V.product_records.len, W.shelf_size)
			if(shown != expected)
				fail("[vending_type] shows [shown] products on its first page, instead of [expected].")
			if(!W.GetSchemaElement("bin") || !W.GetSubUI(/datum/mind_ui/vending_controls/keypad) || !W.GetSubUI(/datum/mind_ui/vending_controls/wire_panel))
				fail("[vending_type]'s window is missing its product bin, its keypad or its wires.")
			for(var/problem in vending_test_every_shelf(V, W))
				fail("[vending_type]: [problem].")
			qdel(W)
		vending_test_delete(V)
	vending_test_clean_up(list(centre, beside), already_there)

// Hacks V and puts a coin in it so every shelf it has shows, then pages through each shelf of W.
// Returns the failures, so the test can name the machine they come from.
/proc/vending_test_every_shelf(var/obj/machinery/vending/V, var/datum/mind_ui/window/vending/unit_test/W)
	. = list()
	V.extended_inventory = 1
	if(!V.coin)
		V.coin = new /obj/item/weapon/coin/iron(V)
	W.Refresh()
	var/list/categories = W.GetCategories()
	var/list/visited = list()
	for(var/i = 1 to categories.len)
		if(W.category in visited)
			. += "switching shelves came back to shelf [W.category] after [visited.len] of its [categories.len] shelves"
			break
		visited += W.category
		var/list/records = W.GetRecords()
		var/pages = W.GetPageCount()
		var/shown = 0
		for(var/page = 1 to pages)
			shown += W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
			W.Act("page", list("dir" = "1"))
		if(shown != records.len)
			. += "shelf [W.category] shows [shown] products over its [pages] pages, instead of [records.len]"
		if(W.page != 1)
			. += "shelf [W.category] is on page [W.page] after paging through it, instead of back on page 1"
		W.Act("category", list("dir" = "1"))
	if(W.category != VEND_CAT_NORMAL)
		. += "cycling through its [categories.len] shelves ends on shelf [W.category], instead of the standard one"

// The machines with mechanics of their own, used through their diegetic interface
/datum/unit_test/vending_mind_ui_odd_machines
	var/turf/beside
	var/mob/living/carbon/human/H

/datum/unit_test/vending_mind_ui_odd_machines/start()
	var/turf/centre = locate(100, 100, 1)
	beside = locate(101, 100, 1)
	var/list/already_there = centre.contents + beside.contents
	H = new(centre)
	var/datum/mind/M = new("vending_mind_ui_odd_machines_unit_test")
	M.current = H
	H.mind = M
	Lotto()
	ZamSnax()
	Raider()
	Deepvein()
	Artifact()
	CustomMachine()
	vending_test_clean_up(list(centre, beside), already_there)

// A new machine of vending_type beside the human, with its window open for them
/datum/unit_test/vending_mind_ui_odd_machines/proc/Open(var/vending_type)
	var/obj/machinery/vending/V = new vending_type(beside)
	V.stat = 0
	V.vend_ready = 1
	var/datum/mind_ui/window/vending/unit_test/W = H.mind.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		fail("[vending_type]'s window didn't open.")
		qdel(V)
	return W

// Gives the human a new thing of item_type to hold, instead of what they held
/datum/unit_test/vending_mind_ui_odd_machines/proc/Hold(var/item_type)
	var/obj/item/held = H.get_active_hand()
	if(held)
		qdel(held)
	var/obj/item/I = new item_type(H.loc)
	H.put_in_hands(I)
	return I

/datum/unit_test/vending_mind_ui_odd_machines/proc/Close(var/datum/mind_ui/window/vending/unit_test/W)
	var/obj/machinery/vending/V = W.host
	qdel(W)
	vending_test_delete(V)

// The Lotto machine's card reader cashes winning tickets, and its ticker shows the jackpot
/datum/unit_test/vending_mind_ui_odd_machines/proc/Lotto()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/lotto)
	if(!W)
		return
	var/obj/abstract/mind_ui_element/vending_ticker/ticker = W.FindElement(/obj/abstract/mind_ui_element/vending_ticker)
	if(!ticker || !findtext(ticker.ticker_text, "JACKPOT"))
		fail("The Lotto machine's ticker doesn't show the jackpot: \"[ticker?.ticker_text]\".")
	var/obj/abstract/mind_ui_element/hoverable/vending_card_reader/reader = W.FindElement(/obj/abstract/mind_ui_element/hoverable/vending_card_reader)
	var/obj/item/toy/lotto_ticket/gold_rush/ticket = Hold(/obj/item/toy/lotto_ticket/gold_rush)
	if(!reader?.AcceptsItem(ticket, H))
		fail("The Lotto machine's card reader doesn't take lotto tickets.")
	ticket.revealed = TRUE
	ticket.iswinner = TRUE
	ticket.winnings = 50
	var/jackpot = station_jackpot
	W.Act("swipe")
	if(!ticket.gcDestroyed)
		fail("The Lotto machine didn't take the winning ticket.")
	assert_eq(station_jackpot, jackpot - 50)
	if(!(locate(/obj/item/weapon/spacecash) in beside))
		fail("The Lotto machine didn't pay the winning ticket.")
	Close(W)

// Zam Snax adds a product to its premium shelf when given a reticulite coin
/datum/unit_test/vending_mind_ui_odd_machines/proc/ZamSnax()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/zamsnax)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	var/obj/abstract/mind_ui_element/hoverable/vending_card_reader/reader = W.FindElement(/obj/abstract/mind_ui_element/hoverable/vending_card_reader)
	var/obj/item/toy/lotto_ticket/gold_rush/ticket = Hold(/obj/item/toy/lotto_ticket/gold_rush)
	if(reader?.AcceptsItem(ticket, H))
		fail("Zam Snax's card reader takes lotto tickets, which only the Lotto machine cashes.")
	var/obj/item/weapon/coin/reticulite/coin = Hold(/obj/item/weapon/coin/reticulite)
	W.Act("coin")
	assert_eq(V.coin, coin)
	assert_eq(W.category, VEND_CAT_COIN)
	if(!V.get_item_by_type(/obj/item/weapon/reagent_containers/food/snacks/vreemdkoekje))
		fail("The reticulite coin didn't add its product to Zam Snax.")
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), V.coin_records.len)
	Close(W)

// The Raider Surplus only sells premium products, for raider coins
/datum/unit_test/vending_mind_ui_odd_machines/proc/Raider()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/raider)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	var/obj/abstract/mind_ui_element/hoverable/vending_coin_slot/slot = W.FindElement(/obj/abstract/mind_ui_element/hoverable/vending_coin_slot)
	var/obj/item/weapon/coin/iron/iron = Hold(/obj/item/weapon/coin/iron)
	if(slot?.AcceptsItem(iron, H))
		fail("The Raider Surplus's coin slot takes iron coins.")
	var/obj/item/weapon/coin/raider/coin = Hold(/obj/item/weapon/coin/raider)
	if(!slot?.AcceptsItem(coin, H))
		fail("The Raider Surplus's coin slot doesn't take raider coins.")
	W.Act("coin")
	assert_eq(V.coin, coin)
	assert_eq(W.category, VEND_CAT_COIN)
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), V.coin_records.len)
	Close(W)

// The Deepvein store only sells for scrip, which goes in the card reader. Like its HTML window, its shelves are empty.
/datum/unit_test/vending_mind_ui_odd_machines/proc/Deepvein()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/deepvein)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	var/list/lines = W.GetDisplayLines()
	assert_eq(lines[1], "EMPTY")
	var/datum/data/vending_product/R = V.get_item_by_type(/obj/item/weapon/reagent_containers/food/snacks/sausage)
	var/amount = R?.amount
	var/obj/item/voucher/free_item/scrip/sausage/scrip = Hold(/obj/item/voucher/free_item/scrip/sausage)
	W.Act("swipe")
	if(!scrip.gcDestroyed)
		fail("The Deepvein store didn't take the scrip.")
	assert_eq(R?.amount, amount - 1)
	Close(W)

// The mysterious snack vendor hides what its products are, and changes them as it's used
/datum/unit_test/vending_mind_ui_odd_machines/proc/Artifact()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/artifact)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	Hold(/obj/item/weapon/coin/iron)
	W.Act("coin")
	assert_eq(W.category, VEND_CAT_COIN)
	for(var/list/entry in W.GetPageEntries(H))
		if(entry["name"] != "Unknown")
			fail("The mysterious snack vendor names one of its products [entry["name"]].")
	var/image/art = V.mind_ui_product_image(V.coin_records[1])
	if(art?.icon_state != "mystery")
		fail("The mysterious snack vendor shows what its first product is: [art?.icon_state].")
	V.build_inventories()
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), min(V.coin_records.len, W.shelf_size))
	Close(W)

// The Sales machine, a custom machine, uses the generic interface. In edit mode, its owner stocks it through the stock chute
// of the owner panel, removes its sold out products and hides them, and deletes its slogans.
/datum/unit_test/vending_mind_ui_odd_machines/proc/CustomMachine()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/sale)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	assert_eq(V.mind_ui_schema, "vending_generic")
	var/obj/abstract/mind_ui_element/chute = W.GetSchemaElement("stock")
	if(!chute)
		fail("The Sales machine's window has no stock chute.")
		Close(W)
		return
	if(chute.parent.active)
		fail("The owner panel shows out of edit mode.")
	var/obj/item/tool/wrench/wrench = Hold(/obj/item/tool/wrench)
	W.Act("stock")
	if(V.product_records.len || wrench.loc == V)
		fail("The Sales machine was stocked out of edit mode.")

	V.edit_mode = TRUE
	W.Refresh()
	if(!chute.parent.active)
		fail("The owner panel doesn't show in edit mode.")
	if(!chute.AcceptsItem(wrench, H))
		fail("The stock chute doesn't take a wrench.")
	W.Act("stock")
	if(V.product_records.len != 1 || !(wrench in V.custom_stock))
		fail("The stock chute didn't put the wrench up for sale.")
		Close(W)
		return
	var/datum/data/vending_product/R = V.product_records[1]
	var/image/art = V.mind_ui_product_image(R)
	if(art?.icon != wrench.icon || art?.icon_state != wrench.icon_state)
		fail("The Sales machine draws the wrench as [art?.icon]:[art?.icon_state].")
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), 1)

	// Sold out products can be hidden, then removed
	R.amount = 0
	V.custom_stock -= wrench
	W.Act("sold_out")
	if(!V.dont_render_OOS)
		fail("The owner panel didn't hide the sold out products.")
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), 0)
	W.Act("sold_out")
	assert_eq(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), 1)
	W.Act("select", list("code" = "01"))
	W.Act("remove_entry")
	if(V.product_records.len)
		fail("The owner panel didn't remove the sold out product.")

	// Slogans are deleted by their position
	V.product_slogans = list("Buy!", "Sell!", "Buy!")
	W.Act("delete_slogan", list("slogan" = "3"))
	assert_eq(V.product_slogans.len, 2)
	assert_eq(V.product_slogans[2], "Sell!")
	Close(W)

// What the HTML window refuses or refreshes, the diegetic one does too
/datum/unit_test/vending_mind_ui_parity/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/beside = locate(101, 100, 1)
	var/turf/other_side = locate(99, 100, 1)
	var/list/already_there = centre.contents + beside.contents + other_side.contents
	var/mob/living/carbon/human/H = new(centre)
	var/datum/mind/M = new("vending_mind_ui_parity_unit_test")
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cola/V = new(beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1
	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		fail("The cola machine's window didn't open.")
		vending_test_clean_up(list(centre, beside, other_side), already_there)
		return
	var/datum/data/vending_product/R = V.product_records[1]
	R.price = 0
	var/amount = R.amount

	// Nothing is sold to someone lying down, but they still see the machine
	H.lying = TRUE
	W.Act("select", list("code" = "01"))
	W.Act("enter")
	assert_eq(R.amount, amount)
	if(W.gcDestroyed)
		fail("Lying down closed the window.")
		W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	H.lying = FALSE
	V.vend_ready = 1

	// The coin stays in while a premium product waits for its payment, which it pays for
	var/obj/item/weapon/coin/iron/coin = new(H.loc)
	H.put_in_hands(coin)
	W.Act("coin")
	assert_eq(V.coin, coin)
	var/datum/data/vending_product/premium = V.coin_records[1]
	premium.price = 25
	W.Act("select", list("code" = "01"))
	W.Act("enter")
	assert_eq(V.currently_vending, premium)
	W.Act("remove_coin")
	assert_eq(V.coin, coin)
	assert_eq(vending_test_message(W), "PAY")
	W.Act("clear")
	W.Act("remove_coin")
	if(V.coin)
		fail("The coin wasn't given back once the payment was cancelled.")

	// Cyborgs only get the products with a price when their module lets them buy, like MoMMIs, and only those see them as free
	var/datum/data/vending_product/priced = V.product_records[2]
	priced.price = 50
	var/mob/living/silicon/robot/borg = new(centre)
	var/mob/living/silicon/robot/mommi/mommi = new(centre)
	mommi.module = new /obj/item/weapon/robot_module/mommi(mommi)
	for(var/mob/living/silicon/robot/silicon in list(borg, mommi))
		var/can_buy = (silicon == mommi)
		var/datum/mind/silicon_mind = new("vending_mind_ui_parity_[silicon == mommi ? "mommi" : "borg"]")
		silicon_mind.current = silicon
		silicon.mind = silicon_mind
		var/datum/mind_ui/window/vending/unit_test/silicon_window = silicon_mind.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
		if(!silicon_window)
			fail("[silicon]'s window didn't open.")
			continue
		assert_eq(V.mind_ui_price_text(R, silicon), "FREE")
		var/expected_price = can_buy ? "FREE" : "$50" // not in assert_eq(), see vending_test_message()
		assert_eq(V.mind_ui_price_text(priced, silicon), expected_price)
		var/free_amount = R.amount
		silicon_window.Act("select", list("code" = "01"))
		silicon_window.Act("enter")
		assert_eq(R.amount, free_amount - 1)
		V.vend_ready = 1
		var/expected_amount = can_buy ? priced.amount - 1 : priced.amount
		silicon_window.Act("select", list("code" = "02"))
		silicon_window.Act("enter")
		assert_eq(priced.amount, expected_amount)
		if(!can_buy)
			assert_eq(vending_test_message(silicon_window), "REFUSED")
		V.vend_ready = 1
		if(V.currently_vending)
			fail("[silicon] was asked to pay.")
			V.cancel_purchase()
		qdel(silicon_window)
		silicon_mind.current = null
		silicon.mind = null
	qdel(borg)
	qdel(mommi)
	priced.price = 0

	// A refill shows on the shelf at once
	for(var/datum/data/vending_product/product in V.product_records)
		product.amount = 0
	W.Refresh()
	var/obj/abstract/mind_ui_element/hoverable/vending_product/slot = W.FindElement(/obj/abstract/mind_ui_element/hoverable/vending_product)
	if(!slot || !findtext(slot.tooltip_content, "SOLD OUT"))
		fail("The emptied cola machine's first product isn't sold out: \"[slot?.tooltip_content]\".")
	var/obj/structure/vendomatpack/cola/pack = new(centre)
	V.normal_refill(pack, H)
	if(!slot || findtext(slot.tooltip_content, "SOLD OUT"))
		fail("The refilled cola machine's first product still shows sold out: \"[slot?.tooltip_content]\".")

	// Opening another machine's window closes this one, whatever their schemas
	var/obj/machinery/vending/snack/other = new(other_side)
	other.stat = 0
	var/datum/mind_ui/window/vending/unit_test/other_window = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, other, other.mind_ui_schema)
	if(!other_window)
		fail("The snack machine's window didn't open.")
	if(!W.gcDestroyed)
		fail("Opening the snack machine's window left the cola machine's open.")
		qdel(W)
	qdel(other_window)
	qdel(other)
	qdel(V)

	// The machines whose update_icon() is their own show their maintenance hatch opening too
	var/obj/item/tool/screwdriver/screwdriver = new(H.loc)
	for(var/vending_type in list(/obj/machinery/vending/meat, /obj/machinery/vending/sale))
		var/obj/machinery/vending/machine = new vending_type(beside)
		machine.stat = 0
		W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, machine, machine.mind_ui_schema)
		if(!W)
			fail("[vending_type]'s window didn't open.")
		else
			machine.togglePanelOpen(screwdriver, H)
			if(!machine.panel_open)
				fail("The screwdriver didn't open [vending_type]'s maintenance hatch.")
			else if(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_wire) != machine.wires.wires.len)
				fail("Opening [vending_type]'s maintenance hatch didn't show its wires.")
			qdel(W)
		qdel(machine)
	qdel(screwdriver)

	M.current = null
	H.mind = null
	vending_test_clean_up(list(centre, beside, other_side), already_there)

// An electrified machine shocks whoever uses its window, like each use of the HTML window does, and sells them nothing.
// In the bar, whose APC powers the shock: the arrival shuttle the other tests use has none.
/datum/unit_test/vending_mind_ui_electrified/start()
	var/turf/centre = locate(109, 104, 1)
	var/turf/beside = locate(110, 104, 1)
	var/list/already_there = centre.contents + beside.contents
	var/mob/living/carbon/human/H = new(centre)
	var/datum/mind/M = new("vending_mind_ui_electrified_unit_test")
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cola/V = new(beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1
	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		fail("The cola machine's window didn't open.")
	else
		var/datum/data/vending_product/R = V.product_records[1]
		R.price = 0
		var/amount = R.amount
		V.seconds_electrified = 30
		W.Act("select", list("code" = "01"))
		W.Act("enter")
		assert_eq(R.amount, amount)
		if(!H.incapacitated())
			fail("Buying from an electrified machine didn't shock the buyer.")
		qdel(W)
	M.current = null
	H.mind = null
	vending_test_clean_up(list(centre, beside), already_there)
