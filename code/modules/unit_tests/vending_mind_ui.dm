// Tests for the diegetic vending machine interfaces, see code/_onclick/mindUI/vending/vending_window.dm

// Every machine with a diegetic interface has a schema that draws its shelf, its product bin and its controls
/datum/unit_test/vending_mind_ui_schemas/start()
	for(var/controls_type in subtypesof(/datum/mind_ui/vending_controls))
		var/datum/mind_ui/vending_controls/controls = controls_type
		var/controls_schema = initial(controls.schema_id)
		if(!get_mind_ui_schema(controls_schema))
			TEST_FAIL("[controls_type] has the schema \"[controls_schema]\", which doesn't exist.")
	var/machines = 0
	for(var/vending_type in typesof(/obj/machinery/vending))
		var/obj/machinery/vending/prototype = vending_type
		var/schema_id = initial(prototype.mind_ui_schema)
		if(!schema_id)
			continue
		machines++
		var/datum/mind_ui_schema/S = get_mind_ui_schema(schema_id)
		if(!S)
			TEST_FAIL("[vending_type] has the mind_ui_schema \"[schema_id]\", which doesn't exist.")
			continue
		for(var/list/problem in S.problems)
			if(problem["level"] == "error")
				TEST_FAIL("[S.file]: [problem["path"]]: [problem["message"]]")
		if(!vending_shelf_size(S.data))
			TEST_FAIL("[S.file] has no child repeating \"products\", so [vending_type] shows no products.")
		// The coin slot is optional: wall machines like the NanoMed take no coins
		var/list/missing = list("bin", "display", "balance", "cancel", "card_reader", "hatch")
		for(var/list/element in S.data["elements"])
			missing -= element["id"]
			// Clicks anywhere in the bin's opening take what's in it, not only clicks on the item
			if(element["id"] == "bin" && !(isnum(element["hit_width"]) && isnum(element["hit_height"])))
				TEST_FAIL("[S.file]'s bin has no hit_width and hit_height, so only the item in it can be clicked.")
			if(element["id"] == "balance" && text2path(element["type"]) != /obj/abstract/mind_ui_element/vending_display/balance)
				TEST_FAIL("[S.file]'s balance display is a [element["type"]].")
			if(element["id"] == "cancel" && element["action"] != "clear")
				TEST_FAIL("[S.file]'s CANCEL key does \"[element["action"]]\" instead of cancelling.")
		for(var/id in missing)
			TEST_FAIL("[S.file] has no element with the id \"[id]\", so [vending_type] has no [replacetext(id, "_", " ")].")
		var/has_wires = FALSE
		var/has_owner_panel = FALSE
		for(var/list/child in S.data["children"])
			var/child_type = text2path(child["type"])
			if(child_type == /datum/mind_ui/vending_controls/wire_panel)
				has_wires = TRUE
			else if(child_type == /datum/mind_ui/vending_controls/owner_panel)
				has_owner_panel = TRUE
		if(!has_wires)
			TEST_FAIL("[S.file] has no /datum/mind_ui/vending_controls/wire_panel child, so [vending_type]'s wires can't be reached.")
		if(initial(prototype.is_custom_machine) && !has_owner_panel)
			TEST_FAIL("[S.file] has no /datum/mind_ui/vending_controls/owner_panel child, so [vending_type]'s owner can't stock it.")
	if(machines < 56)
		TEST_FAIL("Only [machines] vending machines have a diegetic interface, there should be at least 56.")
	// Machines without a schema of their own get the generic one
	var/obj/machinery/vending/base = /obj/machinery/vending
	TEST_ASSERT_EQUAL(initial(base.mind_ui_schema), "vending_generic", "Vending machines without a schema of their own don't get the generic one.")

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

// The slot showing the product of that index, if it's on the shelf
/datum/mind_ui/window/vending/unit_test/proc/FindProduct(var/index)
	for(var/datum/mind_ui/ui in GetTree())
		for(var/obj/abstract/mind_ui_element/hoverable/vending_product/E in ui.elements)
			if(E.index == index && !E.invisibility)
				return E
	return null

/datum/mind_ui/window/vending/unit_test/proc/FindWire(var/colour)
	for(var/datum/mind_ui/ui in GetTree())
		for(var/obj/abstract/mind_ui_element/hoverable/vending_wire/E in ui.elements)
			if(E.colour == colour && !E.invisibility)
				return E
	return null

// The first line of the message W's display shows, if any.
/proc/vending_test_message(var/datum/mind_ui/window/vending/W)
	return W?.message ? W.message[1] : null

/datum/unit_test/vending_mind_ui/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cigarette/V = allocate(/obj/machinery/vending/cigarette, beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1

	// Without a client, attack_hand() keeps using the HTML window
	if(V.open_mind_ui(H))
		TEST_FAIL("open_mind_ui() opened the diegetic interface for a mob without a client.")

	// A ghost that can re-enter its body keeps a reference to the body's mind while mind.current stays the body. It gets the HTML
	// window, unless it's an admin's. This one has no client, so it isn't.
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer, H)
	TEST_ASSERT_EQUAL(ghost.mind, M, "A ghost that can re-enter its body doesn't have the body's mind, so this test proves nothing.")
	if(ghost.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema))
		TEST_FAIL("OpenWindow() opened a window for a ghost whose mind's current mob is its body.")
	if(M.activeWindows.len)
		TEST_FAIL("A window opened for a ghost was added to its body's mind.")
		M.CloseAllWindows()

	// An admin's ghost sees and uses its own window, apart from the one its body has open
	var/datum/mind_ui/window/vending/unit_test/body_window = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	var/datum/mind_ui/window/vending/unit_test/ghost_window = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema, ghost)
	TEST_ASSERT_NOTNULL(body_window, "The body's window didn't open")
	TEST_ASSERT_NOTNULL(ghost_window, "The ghost's window didn't open")
	if(ghost_window == body_window || body_window.gcDestroyed)
		TEST_FAIL("The ghost's window replaced its body's.")
	TEST_ASSERT_EQUAL(body_window.GetUser(), H, "The body's window isn't shown to the body.")
	var/datum/mind_ui/ghost_wires = ghost_window.GetSubUI(/datum/mind_ui/vending_controls/wire_panel)
	TEST_ASSERT_EQUAL(ghost_wires.failsafe.GetUser(), ghost, "The elements of the ghost's window aren't shown to the ghost.")
	if(!ghost_window.CanInteract(ghost) || ghost_window.CanInteract(H))
		TEST_FAIL("The ghost's window can't be used by the ghost, or can be by its body.")
	// It can't pick up what's in the product bin, and trying to is no runtime error
	var/obj/item/weapon/bikehorn/binned = allocate(/obj/item/weapon/bikehorn, beside)
	TEST_ASSERT_EQUAL(V.mind_ui_bin_item(), binned, "The bin doesn't show the item on the machine's tile, so this test proves nothing.")
	ghost_window.Act("take")
	TEST_ASSERT_EQUAL(binned.loc, beside, "A ghost took an item out of the product bin.")
	qdel(binned)
	TEST_ASSERT_EQUAL(M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema, ghost), ghost_window, "Opening the ghost's window again didn't return the open one.")
	ghost.mind = null
	qdel(ghost)
	if(!ghost_window.gcDestroyed || body_window.gcDestroyed)
		TEST_FAIL("Deleting the ghost didn't close its window, or closed its body's.")
	body_window.Close()

	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	TEST_ASSERT_NOTNULL(W, "The cigarette machine's window didn't open")
	if(!W.active)
		TEST_FAIL("The window wasn't displayed.")
	// The cigarette machine shows 4 rows of 2 packs, like its sprite
	TEST_ASSERT_EQUAL(W.shelf_size, 8, "The cigarette machine's shelf doesn't have the 4 rows of 2 packs of its sprite.")
	TEST_ASSERT_EQUAL(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), min(V.product_records.len, W.shelf_size), "The cigarette machine's shelf doesn't show as many products as fit on it.")
	if(!W.GetSchemaElement("bin") || !W.GetSchemaElement("balance") || !W.GetSchemaElement("cancel") || !W.GetSubUI(/datum/mind_ui/vending_controls/wire_panel))
		TEST_FAIL("The window is missing its product bin, its balance display, its CANCEL key or its wires.")

	// The display shows the price and stock of the product under the mouse. A click on a product with a price waits for its
	// payment, which a click on another product doesn't change, and CANCEL stops it.
	var/datum/data/vending_product/first = V.product_records[1]
	first.price = 50
	W.SetHovered(1)
	var/list/lines = W.GetDisplayLines()
	TEST_ASSERT_EQUAL(lines[1], "$50", "The display doesn't show the price of the product under the mouse.")
	TEST_ASSERT_EQUAL(lines[2], "[first.amount] LEFT", "The display doesn't show how many are left of the product under the mouse.")
	W.SetHovered(0)
	lines = W.GetBalanceLines()
	TEST_ASSERT_EQUAL(lines[1], "NO ID", "The balance display doesn't say there is no ID.")
	W.Act("buy", list("index" = "1"))
	TEST_ASSERT_EQUAL(V.currently_vending, first, "A click on a product with a price didn't wait for its payment.")
	lines = W.GetDisplayLines()
	TEST_ASSERT_EQUAL(lines[1], "PAY", "The display doesn't ask for the payment of the product clicked.")
	W.Act("buy", list("index" = "2"))
	TEST_ASSERT_EQUAL(V.currently_vending, first, "A click on another product changed the product waiting for its payment.")
	TEST_ASSERT_EQUAL(vending_test_message(W), "PAY OR", "A click on another product while one waits for its payment doesn't say to pay or cancel.")
	W.Act("clear")
	if(V.currently_vending)
		TEST_FAIL("CANCEL didn't cancel the payment.")

	// Free products are vended at once by a click on them, and drop into the bin
	var/datum/data/vending_product/second = V.product_records[2]
	second.price = 0
	var/amount = second.amount
	var/obj/abstract/mind_ui_element/hoverable/vending_product/slot = W.FindProduct(2)
	if(!slot)
		TEST_FAIL("The second product isn't on the shelf.")
	else
		slot.OnClick(H, "")
		TEST_ASSERT_EQUAL(second.amount, amount - 1, "A click on a free product didn't vend it.")
		if(!W.CountElements(/obj/abstract/mind_ui_element/effect))
			TEST_FAIL("Nothing dropped into the product bin.")
	V.vend_ready = 1

	// Clicks for no product
	W.Act("buy", list("index" = "99"))
	TEST_ASSERT_EQUAL(vending_test_message(W), "ERROR", "A click for a product past the end of the shelf didn't show an error.")
	W.Act("buy", list("index" = "two"))
	TEST_ASSERT_EQUAL(vending_test_message(W), "ERROR", "A click for a product whose index isn't a number didn't show an error.")
	W.Act("clear")
	if(W.message)
		TEST_FAIL("CANCEL didn't clear the display.")

	// What lies on the machine's tile, which the window covers, shows in the product bin, which hands it over
	var/obj/abstract/mind_ui_element/hoverable/vending_bin/bin = W.GetSchemaElement("bin")
	if(!istype(bin))
		TEST_FAIL("The product bin is [bin ? bin.type : "missing"].")
	else
		if(!(bin in fast_objects))
			TEST_FAIL("The product bin isn't checked twice a second.")
		// Its blank icon is stretched over the whole opening, which takes clicks; the item it shows isn't stretched
		var/list/box = vending_hit_box(bin)
		if(!box)
			TEST_FAIL("The cigarette machine's bin has no hit box.")
		else
			TEST_ASSERT_EQUAL(bin.mouse_opacity, 2, "The product bin doesn't take clicks over its whole opening.")
			var/matrix/stretch = bin.transform
			TEST_ASSERT_EQUAL(stretch.a, box[3] / world.icon_size, "The product bin isn't stretched to the width of its opening.")
			TEST_ASSERT_EQUAL(stretch.e, box[4] / world.icon_size, "The product bin isn't stretched to the height of its opening.")
			TEST_ASSERT_EQUAL(stretch.c, box[1] + (box[3] - world.icon_size) / 2, "The product bin isn't moved across to the middle of its opening.")
			TEST_ASSERT_EQUAL(stretch.f, box[2] + (box[4] - world.icon_size) / 2, "The product bin isn't moved up to the middle of its opening.")
		var/obj/item/weapon/paper/dropped = allocate(/obj/item/weapon/paper, beside)
		bin.process()
		TEST_ASSERT_EQUAL(bin.shown, "\ref[dropped]", "The product bin doesn't show what lies on the machine's tile.")
		W.Act("take")
		TEST_ASSERT_EQUAL(H.get_active_hand(), dropped, "Taking from the product bin didn't put what it showed in the user's hand.")
		bin.process()
		if(bin.shown == "\ref[dropped]")
			TEST_FAIL("The product bin still shows what was taken out of it.")
		H.drop_item(dropped, H.loc)
		qdel(dropped)

	// Dragging the window by its move button puts the middle of the button where the mouse button is let go, and leaves it there
	var/obj/abstract/mind_ui_element/hoverable/movable/handle = W.GetSchemaElement("move")
	if(!istype(handle))
		TEST_FAIL("The window has no move button.")
	else
		var/icon/handle_icon = icon(handle.icon, handle.icon_state)
		for(var/drag = 1 to 2) // MouseUp() and MouseDrop() both move it
			handle.MoveLoc("screen-loc=3:16,4:16")
			var/list/where = mind_ui_screen_loc_pixels(handle.screen_loc, getviewsize(world.view))
			if(!where)
				TEST_FAIL("The move button's screen_loc \"[handle.screen_loc]\" can't be read.")
				break
			TEST_ASSERT_EQUAL(where[1] + round(handle_icon.Width() / 2), 2 * WORLD_ICON_SIZE + 16, "Dragging the window didn't put the middle of its move button across where the mouse button was let go.")
			TEST_ASSERT_EQUAL(where[2] + round(handle_icon.Height() / 2), 3 * WORLD_ICON_SIZE + 16, "Dragging the window didn't put the middle of its move button up where the mouse button was let go.")

	// A coin unlocks the premium shelf, and taking it back hides it again
	var/obj/item/weapon/coin/iron/coin = allocate(/obj/item/weapon/coin/iron, H.loc)
	H.put_in_hands(coin)
	W.Act("coin")
	TEST_ASSERT_EQUAL(V.coin, coin, "The coin slot didn't take the coin held.")
	TEST_ASSERT_EQUAL(W.category, VEND_CAT_COIN, "Putting a coin in didn't show the premium shelf.")
	TEST_ASSERT_EQUAL(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), V.coin_records.len, "The premium shelf doesn't show every premium product.")
	W.Act("remove_coin")
	if(V.coin)
		TEST_FAIL("The coin wasn't given back.")
	update_mind_uis(V)
	TEST_ASSERT_EQUAL(W.category, VEND_CAT_NORMAL, "Taking the coin back didn't hide the premium shelf.")

	// Hacked machines show their contraband shelf
	V.extended_inventory = 1
	W.Act("category", list("dir" = "1"))
	TEST_ASSERT_EQUAL(W.category, VEND_CAT_HIDDEN, "Switching shelves on a hacked machine didn't show its contraband shelf.")
	TEST_ASSERT_EQUAL(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), V.hidden_records.len, "The contraband shelf doesn't show every contraband product.")

	// The maintenance hatch, and the wires behind it
	H.drop_item(H.get_active_hand(), H.loc)
	var/obj/item/tool/screwdriver/screwdriver = allocate(/obj/item/tool/screwdriver, H.loc)
	H.put_in_hands(screwdriver)
	W.Act("hatch")
	if(!V.panel_open)
		TEST_FAIL("The screwdriver didn't open the maintenance hatch.")
	TEST_ASSERT_EQUAL(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_wire), V.wires.wires.len, "Opening the maintenance hatch doesn't show every wire behind it.")
	H.drop_item(screwdriver, H.loc)
	var/obj/item/tool/wirecutters/cutters = allocate(/obj/item/tool/wirecutters, H.loc)
	H.put_in_hands(cutters)
	// The ID scan wire: wire colours are shuffled every round, and cutting the shock wire would electrify the machine and
	// stun the test's mob on its next try, or the firing wire start throwing stock at it
	var/colour = V.wires.GetColour(VENDING_WIRE_IDSCAN)
	if(!V.wires.CanReach(H))
		TEST_FAIL("[H] at ([H.x], [H.y], [H.z]) in [H.loc] can't reach the wires of [V] at ([V.x], [V.y], [V.z]) in [V.loc].")
	if(!V.wires.CanUse(H))
		TEST_FAIL("[H] can't use the wires: dexterity [H.dexterity_check()], incapacitated [H.incapacitated()], lying [H.lying], electrified [V.seconds_electrified].")
	if(V.wires.GetTool(H) != cutters)
		TEST_FAIL("[H] is holding [V.wires.GetTool(H)] instead of the wirecutters.")
	W.Act("wire", list("colour" = colour))
	if(!V.wires.IsColourCut(colour))
		TEST_FAIL("The wirecutters didn't cut the [colour] wire.")
	W.Act("wire", list("colour" = colour))
	if(V.wires.IsColourCut(colour))
		TEST_FAIL("The wirecutters didn't mend the [colour] wire.")

	// Assemblies attached to a wire show on it: signalers with a sprite of their own, the others as they look
	H.drop_item(cutters, H.loc)
	var/obj/item/device/assembly/timer/timer = allocate(/obj/item/device/assembly/timer, H.loc)
	H.put_in_hands(timer)
	W.Act("wire", list("colour" = colour))
	if(V.wires.GetAttached(colour) != timer)
		TEST_FAIL("The timer wasn't attached to the [colour] wire.")
	var/obj/abstract/mind_ui_element/hoverable/vending_wire/wire = W.FindWire(colour)
	if(!wire)
		TEST_FAIL("The [colour] wire isn't on the wire panel.")
	else
		TEST_ASSERT_EQUAL(wire.overlays.len, 1, "The [colour] wire doesn't show the timer attached to it.")
		var/image/timer_art = vending_wire_assembly_art(wire.icon, timer)
		TEST_ASSERT_EQUAL(timer_art.icon_state, timer.icon_state, "A timer attached to a wire isn't drawn as it looks.")
		var/obj/item/device/assembly/signaler/signaler = allocate(/obj/item/device/assembly/signaler, H.loc)
		var/image/signaler_art = vending_wire_assembly_art(wire.icon, signaler)
		TEST_ASSERT_EQUAL(signaler_art.icon_state, "signaler", "A signaler attached to a wire isn't drawn with its own sprite.")
		qdel(signaler)
	W.Act("wire", list("colour" = colour)) // with an empty hand, takes it back
	if(V.wires.IsAttached(colour) || timer.loc != H)
		TEST_FAIL("Clicking the [colour] wire with an empty hand didn't give the timer back.")
	H.drop_item(timer, H.loc)
	H.put_in_hands(cutters)

	// Losing power closes the window
	V.stat |= NOPOWER
	update_mind_uis(V)
	if(!W.gcDestroyed)
		TEST_FAIL("The window stayed open on an unpowered machine.")
		qdel(W)

// The window closes as soon as its machine is out of reach: when its user moves, or else at the product bin's next check
/datum/unit_test/vending_mind_ui_reach/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/turf/away = get_step(centre, WEST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_reach_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cigarette/V = allocate(/obj/machinery/vending/cigarette, beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0

	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		TEST_FAIL("The cigarette machine's window didn't open.")
	else
		H.forceMove(away)
		if(!W.gcDestroyed)
			TEST_FAIL("Stepping away from the machine didn't close its window.")
			qdel(W)

	// Moves the window isn't told about
	H.forceMove(centre)
	W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		TEST_FAIL("The cigarette machine's window didn't open again.")
	else
		H.loc = away
		var/obj/abstract/mind_ui_element/hoverable/vending_bin/bin = W.GetSchemaElement("bin")
		bin?.process()
		if(!W.gcDestroyed)
			TEST_FAIL("The product bin didn't close the window of a machine out of reach.")
			qdel(W)

	M.current = null
	H.mind = null

// Shelves with more products than slots have pages, and machines with an ID lock refuse those without access
/datum/unit_test/vending_mind_ui_paging/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_paging_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/machinery/vending/boozeomat/V = allocate(/obj/machinery/vending/boozeomat, beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1

	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	TEST_ASSERT_NOTNULL(W, "The Booze-O-Mat's window didn't open")
	var/products = V.product_records.len
	TEST_ASSERT(products > W.shelf_size, "The Booze-O-Mat has [products] products for [W.shelf_size] slots, so its shelf has no second page to test")
	var/pages = -round(-products / W.shelf_size)
	TEST_ASSERT_EQUAL(W.GetPageCount(), pages, "The Booze-O-Mat's shelf doesn't have a page for every [W.shelf_size] products.")
	TEST_ASSERT_EQUAL(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), W.shelf_size, "The Booze-O-Mat's first page doesn't fill its shelf.")

	// The last page shows what's left, and the next page after it is the first one
	for(var/i = 1 to pages - 1)
		W.Act("page", list("dir" = "1"))
	TEST_ASSERT_EQUAL(W.page, pages, "Paging forward didn't reach the last page.")
	TEST_ASSERT_EQUAL(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product), products - (pages - 1) * W.shelf_size, "The last page doesn't show the products left over.")
	W.Act("page", list("dir" = "1"))
	TEST_ASSERT_EQUAL(W.page, 1, "The next page after the last one isn't the first one.")

	// Products on the next page are clicked there, but not sold without access to the bar
	var/index = W.shelf_size + 1
	var/datum/data/vending_product/R = V.product_records[index]
	R.price = 0
	var/amount = R.amount
	W.Act("page", list("dir" = "1"))
	var/obj/abstract/mind_ui_element/hoverable/vending_product/slot = W.FindProduct(index)
	if(!slot)
		TEST_FAIL("Product [index] isn't on the second page.")
	else
		slot.OnClick(H, "")
		TEST_ASSERT_EQUAL(vending_test_message(W), "DENIED", "A click on a product without access to the bar didn't say access is denied.")
		TEST_ASSERT_EQUAL(R.amount, amount, "A product was sold to someone without access to the bar.")

	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id, centre)
	card.access = list(access_bar)
	H.put_in_hands(card)
	W.Act("buy", list("index" = "[index]"))
	TEST_ASSERT_EQUAL(R.amount, amount - 1, "A product on the second page wasn't sold to someone with access to the bar.")

	qdel(W)

// Products are drawn like a new one of their item: every product of every diegetic machine can be made and drawn on the screen.
// What isn't an item (the mobs and machines some machines sell), and the products of machines that don't make them, are drawn
// with their type's icon, and machines that hide their products draw a wrapped package for each.
/datum/unit_test/vending_mind_ui_product_art/start()
	var/turf/centre = get_test_centre()
	var/list/sampled = list()
	for(var/vending_type in typesof(/obj/machinery/vending))
		var/obj/machinery/vending/prototype = vending_type
		if(!initial(prototype.mind_ui_schema))
			continue
		var/obj/machinery/vending/V = allocate(vending_type, centre)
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
				TEST_FAIL("[vending_type] can't draw [path].")
				continue
			if(art.plane != FLOAT_PLANE || art.pixel_x != vending_art_centring(art.icon, art.icon_state) || art.pixel_y)
				TEST_FAIL("[path] is drawn on plane [art.plane] at ([art.pixel_x], [art.pixel_y]), instead of centred on the product slot.")
			if(V.mind_ui_hide_products)
				if(art.icon_state != "mystery")
					TEST_FAIL("[vending_type] hides its products, but draws [path] as [art.icon_state].")
			else if(!V.mind_ui_make_products || !ispath(path, /obj/item))
				var/atom/movable/thing = path
				if(art.icon != initial(thing.icon) || art.icon_state != initial(thing.icon_state))
					TEST_FAIL("[vending_type] should draw [path] with its type's icon, but doesn't.")
		qdel(V)
	if(!sampled.len)
		TEST_FAIL("No product of a diegetic vending machine was drawn.")
	// Sprites drawn off the middle of their icon are centred on their slot
	if(vending_art_centring('icons/obj/drinks.dmi', "groans") >= 0)
		TEST_FAIL("The Groans can, drawn right of the middle of its icon, isn't moved left to centre it on its slot.")
	if(vending_art_centring('icons/obj/drinks.dmi', "cola"))
		TEST_FAIL("The cola can, drawn in the middle of its icon, is moved [vending_art_centring('icons/obj/drinks.dmi', "cola")] pixels.")

// Every machine with a diegetic interface, subtypes that inherit one included, opens it with its first page of products,
// and paging through each of its shelves shows every product of that shelf once
/datum/unit_test/vending_mind_ui_every_machine/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_every_machine_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	// A new machine in an unpowered area shuts down up to 1.5 seconds later, which this long test could be in the middle of
	var/area/A = get_area(beside)
	var/old_requires_power = A.requires_power
	A.requires_power = FALSE
	for(var/vending_type in typesof(/obj/machinery/vending))
		var/obj/machinery/vending/prototype = vending_type
		if(!initial(prototype.mind_ui_schema))
			continue
		var/obj/machinery/vending/V = allocate(vending_type, beside)
		if(!V.product_records.len)
			V.build_inventories()
		V.stat = 0
		var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
		if(!W)
			TEST_FAIL("[vending_type]'s window didn't open.")
		else
			var/shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
			var/expected = min(V.product_records.len, W.shelf_size)
			if(shown != expected)
				TEST_FAIL("[vending_type] shows [shown] products on its first page, instead of [expected].")
			if(!W.GetSchemaElement("bin") || !W.GetSchemaElement("balance") || !W.GetSchemaElement("cancel") || !W.GetSubUI(/datum/mind_ui/vending_controls/wire_panel))
				TEST_FAIL("[vending_type]'s window is missing its product bin, its balance display, its CANCEL key or its wires.")
			for(var/problem in vending_test_every_shelf(V, W))
				TEST_FAIL("[vending_type]: [problem].")
			qdel(W)
		qdel(V)
	A.requires_power = old_requires_power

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
	var/turf/centre = get_test_centre()
	beside = get_step(centre, EAST)
	H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_odd_machines_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	Lotto()
	ZamSnax()
	Raider()
	Deepvein()
	Artifact()
	CustomMachine()

// The helpers below are called one after the other, so their checks use TEST_FAIL() instead of the TEST_ASSERT macros:
// those would only return from the helper, skipping its Close() and leaving its machine beside the human for the next one.

// A new machine of vending_type beside the human, with its window open for them
/datum/unit_test/vending_mind_ui_odd_machines/proc/Open(var/vending_type)
	var/obj/machinery/vending/V = allocate(vending_type, beside)
	V.stat = 0
	V.vend_ready = 1
	var/datum/mind_ui/window/vending/unit_test/W = H.mind.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		TEST_FAIL("[vending_type]'s window didn't open.")
		qdel(V)
	return W

// Gives the human a new thing of item_type to hold, instead of what they held
/datum/unit_test/vending_mind_ui_odd_machines/proc/Hold(var/item_type)
	var/obj/item/held = H.get_active_hand()
	if(held)
		qdel(held)
	var/obj/item/I = allocate(item_type, H.loc)
	H.put_in_hands(I)
	return I

/datum/unit_test/vending_mind_ui_odd_machines/proc/Close(var/datum/mind_ui/window/vending/unit_test/W)
	var/obj/machinery/vending/V = W.host
	qdel(W)
	qdel(V)

// The Lotto machine's card reader cashes winning tickets, and its ticker shows the jackpot
/datum/unit_test/vending_mind_ui_odd_machines/proc/Lotto()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/lotto)
	if(!W)
		return
	var/obj/abstract/mind_ui_element/vending_ticker/ticker = W.FindElement(/obj/abstract/mind_ui_element/vending_ticker)
	if(!ticker || !findtext(ticker.ticker_text, "JACKPOT"))
		TEST_FAIL("The Lotto machine's ticker doesn't show the jackpot: \"[ticker?.ticker_text]\".")
	var/obj/abstract/mind_ui_element/hoverable/vending_card_reader/reader = W.FindElement(/obj/abstract/mind_ui_element/hoverable/vending_card_reader)
	var/obj/item/toy/lotto_ticket/gold_rush/ticket = Hold(/obj/item/toy/lotto_ticket/gold_rush)
	if(!reader?.AcceptsItem(ticket, H))
		TEST_FAIL("The Lotto machine's card reader doesn't take lotto tickets.")
	ticket.revealed = TRUE
	ticket.iswinner = TRUE
	ticket.winnings = 50
	var/jackpot = station_jackpot
	W.Act("swipe")
	if(!ticket.gcDestroyed)
		TEST_FAIL("The Lotto machine didn't take the winning ticket.")
	if (station_jackpot != jackpot - 50)
		TEST_FAIL("Cashing a winning ticket of $50 took the jackpot from $[jackpot] to $[station_jackpot].")
	if(!(locate(/obj/item/weapon/spacecash) in beside))
		TEST_FAIL("The Lotto machine didn't pay the winning ticket.")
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
		TEST_FAIL("Zam Snax's card reader takes lotto tickets, which only the Lotto machine cashes.")
	var/obj/item/weapon/coin/reticulite/coin = Hold(/obj/item/weapon/coin/reticulite)
	W.Act("coin")
	if (V.coin != coin)
		TEST_FAIL("Zam Snax's coin slot didn't take the reticulite coin, it holds [V.coin || "nothing"].")
	if (W.category != VEND_CAT_COIN)
		TEST_FAIL("Putting a reticulite coin in Zam Snax didn't show its premium shelf, but shelf [W.category].")
	if(!V.get_item_by_type(/obj/item/weapon/reagent_containers/food/snacks/vreemdkoekje))
		TEST_FAIL("The reticulite coin didn't add its product to Zam Snax.")
	var/shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
	if (shown != V.coin_records.len)
		TEST_FAIL("Zam Snax's premium shelf shows [shown] products instead of its [V.coin_records.len].")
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
		TEST_FAIL("The Raider Surplus's coin slot takes iron coins.")
	var/obj/item/weapon/coin/raider/coin = Hold(/obj/item/weapon/coin/raider)
	if(!slot?.AcceptsItem(coin, H))
		TEST_FAIL("The Raider Surplus's coin slot doesn't take raider coins.")
	W.Act("coin")
	if (V.coin != coin)
		TEST_FAIL("The Raider Surplus's coin slot didn't take the raider coin, it holds [V.coin || "nothing"].")
	if (W.category != VEND_CAT_COIN)
		TEST_FAIL("Putting a raider coin in the Raider Surplus didn't show its premium shelf, but shelf [W.category].")
	var/shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
	if (shown != V.coin_records.len)
		TEST_FAIL("The Raider Surplus's premium shelf shows [shown] products instead of its [V.coin_records.len].")
	Close(W)

// The Deepvein store only sells for scrip, which goes in the card reader. Like its HTML window, its shelves are empty.
/datum/unit_test/vending_mind_ui_odd_machines/proc/Deepvein()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/deepvein)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	var/list/lines = W.GetDisplayLines()
	if (lines[1] != "EMPTY")
		TEST_FAIL("The Deepvein store's display shows \"[lines[1]]\" instead of saying its shelves are empty.")
	var/datum/data/vending_product/R = V.get_item_by_type(/obj/item/weapon/reagent_containers/food/snacks/sausage)
	var/amount = R?.amount
	var/obj/item/voucher/free_item/scrip/sausage/scrip = Hold(/obj/item/voucher/free_item/scrip/sausage)
	W.Act("swipe")
	if(!scrip.gcDestroyed)
		TEST_FAIL("The Deepvein store didn't take the scrip.")
	if (R?.amount != amount - 1)
		TEST_FAIL("The Deepvein store didn't sell the sausage the scrip is for: it has [R?.amount] left, it had [amount].")
	Close(W)

// The mysterious snack vendor hides what its products are, and changes them as it's used
/datum/unit_test/vending_mind_ui_odd_machines/proc/Artifact()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/artifact)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	Hold(/obj/item/weapon/coin/iron)
	W.Act("coin")
	if (W.category != VEND_CAT_COIN)
		TEST_FAIL("Putting a coin in the mysterious snack vendor didn't show its premium shelf, but shelf [W.category].")
	for(var/list/entry in W.GetPageEntries(H))
		if(entry["name"] != "Unknown")
			TEST_FAIL("The mysterious snack vendor names one of its products [entry["name"]].")
	var/image/art = V.mind_ui_product_image(V.coin_records[1])
	if(art?.icon_state != "mystery")
		TEST_FAIL("The mysterious snack vendor shows what its first product is: [art?.icon_state].")
	V.build_inventories()
	var/shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
	var/expected = min(V.coin_records.len, W.shelf_size)
	if (shown != expected)
		TEST_FAIL("After the mysterious snack vendor changed its products, its shelf shows [shown] of them instead of [expected].")
	Close(W)

// The Sales machine, a custom machine, uses the generic interface. In edit mode, its owner stocks it through the stock chute
// of the owner panel, removes its sold out products and hides them, and deletes its slogans.
/datum/unit_test/vending_mind_ui_odd_machines/proc/CustomMachine()
	var/datum/mind_ui/window/vending/unit_test/W = Open(/obj/machinery/vending/sale)
	if(!W)
		return
	var/obj/machinery/vending/V = W.host
	if (V.mind_ui_schema != "vending_generic")
		TEST_FAIL("The Sales machine uses the schema \"[V.mind_ui_schema]\" instead of the generic one.")
	var/obj/abstract/mind_ui_element/chute = W.GetSchemaElement("stock")
	if(!chute)
		TEST_FAIL("The Sales machine's window has no stock chute.")
		Close(W)
		return
	if(chute.parent.active)
		TEST_FAIL("The owner panel shows out of edit mode.")
	var/obj/item/tool/wrench/wrench = Hold(/obj/item/tool/wrench)
	W.Act("stock")
	if(V.product_records.len || wrench.loc == V)
		TEST_FAIL("The Sales machine was stocked out of edit mode.")

	V.edit_mode = TRUE
	W.Refresh()
	if(!chute.parent.active)
		TEST_FAIL("The owner panel doesn't show in edit mode.")
	if(!chute.AcceptsItem(wrench, H))
		TEST_FAIL("The stock chute doesn't take a wrench.")
	W.Act("stock")
	if(V.product_records.len != 1 || !(wrench in V.custom_stock))
		TEST_FAIL("The stock chute didn't put the wrench up for sale.")
		Close(W)
		return
	var/datum/data/vending_product/R = V.product_records[1]
	var/image/art = V.mind_ui_product_image(R)
	if(art?.icon != wrench.icon || art?.icon_state != wrench.icon_state)
		TEST_FAIL("The Sales machine draws the wrench as [art?.icon]:[art?.icon_state].")
	var/shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
	if (shown != 1)
		TEST_FAIL("The Sales machine's shelf shows [shown] products instead of the wrench put up for sale.")

	// In edit mode, the owner's first click on a product selects it for the owner panel, and the second buys it
	R.price = 10
	W.Act("buy", list("index" = "1"))
	if (W.selected != 1)
		TEST_FAIL("The owner's first click on a product in edit mode didn't select it, product [W.selected] is selected.")
	if(V.currently_vending)
		TEST_FAIL("The first click on a product in edit mode bought it instead of selecting it.")
	W.Act("buy", list("index" = "1"))
	if (V.currently_vending != R)
		TEST_FAIL("The owner's second click on the selected product didn't buy it.")
	W.Act("clear")
	W.Act("clear")
	if (W.selected != 0)
		TEST_FAIL("Cancelling twice didn't deselect the product, product [W.selected] is still selected.")

	// Sold out products can be hidden, then removed
	R.amount = 0
	V.custom_stock -= wrench
	W.Act("sold_out")
	if(!V.dont_render_OOS)
		TEST_FAIL("The owner panel didn't hide the sold out products.")
	shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
	if (shown != 0)
		TEST_FAIL("The Sales machine's shelf still shows [shown] products once the sold out ones are hidden.")
	W.Act("sold_out")
	shown = W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_product)
	if (shown != 1)
		TEST_FAIL("The Sales machine's shelf shows [shown] products instead of its sold out one, once those show again.")
	W.Act("buy", list("index" = "1"))
	W.Act("remove_entry")
	if(V.product_records.len)
		TEST_FAIL("The owner panel didn't remove the sold out product.")

	// Slogans are deleted by their position
	V.product_slogans = list("Buy!", "Sell!", "Buy!")
	W.Act("delete_slogan", list("slogan" = "3"))
	if (V.product_slogans.len != 2)
		TEST_FAIL("Deleting a slogan left [V.product_slogans.len] slogans out of 3.")
	else if (V.product_slogans[2] != "Sell!")
		TEST_FAIL("Deleting the third slogan deleted another one: the second is now \"[V.product_slogans[2]]\".")
	Close(W)

// What the HTML window refuses or refreshes, the diegetic one does too
/datum/unit_test/vending_mind_ui_parity/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/turf/other_side = get_step(centre, WEST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_parity_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cola/V = allocate(/obj/machinery/vending/cola, beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1
	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	TEST_ASSERT_NOTNULL(W, "The cola machine's window didn't open")
	var/datum/data/vending_product/R = V.product_records[1]
	R.price = 0
	var/amount = R.amount

	// Nothing is sold to someone lying down, but they still see the machine
	H.lying = TRUE
	W.Act("buy", list("index" = "1"))
	TEST_ASSERT_EQUAL(R.amount, amount, "A product was sold to someone lying down.")
	if(W.gcDestroyed)
		TEST_FAIL("Lying down closed the window.")
		W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	H.lying = FALSE
	V.vend_ready = 1

	// The coin stays in while a premium product waits for its payment, which it pays for
	var/obj/item/weapon/coin/iron/coin = allocate(/obj/item/weapon/coin/iron, H.loc)
	H.put_in_hands(coin)
	W.Act("coin")
	TEST_ASSERT_EQUAL(V.coin, coin, "The coin slot didn't take the coin held.")
	var/datum/data/vending_product/premium = V.coin_records[1]
	premium.price = 25
	W.Act("buy", list("index" = "1"))
	TEST_ASSERT_EQUAL(V.currently_vending, premium, "A click on a premium product with a price didn't wait for its payment.")
	W.Act("remove_coin")
	TEST_ASSERT_EQUAL(V.coin, coin, "The coin was given back while a premium product waited for its payment.")
	TEST_ASSERT_EQUAL(vending_test_message(W), "PAY OR", "Taking the coin back while a premium product waits for its payment doesn't say to pay or cancel.")
	W.Act("clear")
	W.Act("remove_coin")
	if(V.coin)
		TEST_FAIL("The coin wasn't given back once the payment was cancelled.")

	// Cyborgs only get the products with a price when their module lets them buy, like MoMMIs, and only those see them as free
	var/datum/data/vending_product/priced = V.product_records[2]
	priced.price = 50
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot, centre)
	var/mob/living/silicon/robot/mommi/mommi = allocate(/mob/living/silicon/robot/mommi, centre)
	mommi.module = new /obj/item/weapon/robot_module/mommi(mommi)
	for(var/mob/living/silicon/robot/silicon in list(borg, mommi))
		var/can_buy = (silicon == mommi)
		var/datum/mind/silicon_mind = new("vending_mind_ui_parity_[silicon == mommi ? "mommi" : "borg"]") // Not allocate()d: minds must never be deleted
		silicon_mind.current = silicon
		silicon.mind = silicon_mind
		var/datum/mind_ui/window/vending/unit_test/silicon_window = silicon_mind.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
		if(!silicon_window)
			TEST_FAIL("[silicon]'s window didn't open.")
			continue
		TEST_ASSERT_EQUAL(V.mind_ui_price_text(R, silicon), "FREE", "[silicon] doesn't see a free product as free.")
		var/expected_price = can_buy ? "FREE" : "$50"
		TEST_ASSERT_EQUAL(V.mind_ui_price_text(priced, silicon), expected_price, "[silicon] sees the wrong price for a product with a price: only cyborgs whose module lets them buy see it as free.")
		var/free_amount = R.amount
		silicon_window.Act("buy", list("index" = "1"))
		TEST_ASSERT_EQUAL(R.amount, free_amount - 1, "[silicon] wasn't given a free product.")
		V.vend_ready = 1
		var/expected_amount = can_buy ? priced.amount - 1 : priced.amount
		silicon_window.Act("buy", list("index" = "2"))
		TEST_ASSERT_EQUAL(priced.amount, expected_amount, "[silicon] got a product with a price although its module doesn't let it buy, or didn't get it although it does.")
		if(!can_buy)
			TEST_ASSERT_EQUAL(vending_test_message(silicon_window), "REFUSED", "[silicon]'s display doesn't say it was refused the product with a price.")
		V.vend_ready = 1
		if(V.currently_vending)
			TEST_FAIL("[silicon] was asked to pay.")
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
		TEST_FAIL("The emptied cola machine's first product isn't sold out: \"[slot?.tooltip_content]\".")
	var/obj/structure/vendomatpack/cola/pack = allocate(/obj/structure/vendomatpack/cola, centre)
	V.normal_refill(pack, H)
	if(!slot || findtext(slot.tooltip_content, "SOLD OUT"))
		TEST_FAIL("The refilled cola machine's first product still shows sold out: \"[slot?.tooltip_content]\".")

	// Opening another machine's window closes this one, whatever their schemas
	var/obj/machinery/vending/snack/other = allocate(/obj/machinery/vending/snack, other_side)
	other.stat = 0
	var/datum/mind_ui/window/vending/unit_test/other_window = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, other, other.mind_ui_schema)
	if(!other_window)
		TEST_FAIL("The snack machine's window didn't open.")
	if(!W.gcDestroyed)
		TEST_FAIL("Opening the snack machine's window left the cola machine's open.")
		qdel(W)
	qdel(other_window)
	qdel(other)
	qdel(V)

	// The machines whose update_icon() is their own show their maintenance hatch opening too
	var/obj/item/tool/screwdriver/screwdriver = allocate(/obj/item/tool/screwdriver, H.loc)
	for(var/vending_type in list(/obj/machinery/vending/meat, /obj/machinery/vending/sale))
		var/obj/machinery/vending/machine = allocate(vending_type, beside)
		machine.stat = 0
		W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, machine, machine.mind_ui_schema)
		if(!W)
			TEST_FAIL("[vending_type]'s window didn't open.")
		else
			machine.togglePanelOpen(screwdriver, H)
			if(!machine.panel_open)
				TEST_FAIL("The screwdriver didn't open [vending_type]'s maintenance hatch.")
			else if(W.CountElements(/obj/abstract/mind_ui_element/hoverable/vending_wire) != machine.wires.wires.len)
				TEST_FAIL("Opening [vending_type]'s maintenance hatch didn't show its wires.")
			qdel(W)
		qdel(machine)

	M.current = null
	H.mind = null

// An electrified machine shocks whoever uses its window, like each use of the HTML window does, and sells them nothing.
// The shock is powered by the APC of the machine's area, which the test area has.
/datum/unit_test/vending_mind_ui_electrified/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_electrified_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/machinery/vending/cola/V = allocate(/obj/machinery/vending/cola, beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1
	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	if(!W)
		TEST_FAIL("The cola machine's window didn't open.")
	else
		var/datum/data/vending_product/R = V.product_records[1]
		R.price = 0
		var/amount = R.amount
		V.seconds_electrified = 30
		W.Act("buy", list("index" = "1"))
		TEST_ASSERT_EQUAL(R.amount, amount, "An electrified machine sold a product through its window.")
		if(!H.incapacitated())
			TEST_FAIL("Buying from an electrified machine didn't shock the buyer.")
		qdel(W)
	M.current = null
	H.mind = null

// The balance display shows the money on the ID held or worn, and the products it can't pay for are greyed out
/datum/unit_test/vending_mind_ui_balance/start()
	var/turf/centre = get_test_centre()
	var/turf/beside = get_step(centre, EAST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, centre)
	var/datum/mind/M = new("vending_mind_ui_balance_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/machinery/vending/snack/V = allocate(/obj/machinery/vending/snack, beside)
	if(!V.product_records.len)
		V.build_inventories()
	V.stat = 0
	V.vend_ready = 1
	var/datum/mind_ui/window/vending/unit_test/W = M.OpenWindow(/datum/mind_ui/window/vending/unit_test, V, V.mind_ui_schema)
	TEST_ASSERT_NOTNULL(W, "The snack machine's window didn't open")
	var/list/lines = W.GetBalanceLines()
	TEST_ASSERT_EQUAL(lines[1], "NO ID", "The balance display doesn't say there is no ID.")
	var/obj/abstract/mind_ui_element/hoverable/vending_product/slot = W.FindProduct(1)
	var/datum/data/vending_product/first = V.product_records[1]
	if(slot && slot.tooltip_content != "[first.amount] remaining")
		TEST_FAIL("The first product's tooltip doesn't say how many are left: \"[slot.tooltip_content]\".")

	first.price = 50
	var/datum/data/vending_product/second = V.product_records[2]
	second.price = 10
	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id, centre)
	card.update_virtual_wallet(20)
	H.put_in_hands(card)
	W.Refresh()
	TEST_ASSERT_EQUAL(W.balance, 20, "The window doesn't read the money on the ID held.")
	lines = W.GetBalanceLines()
	TEST_ASSERT_EQUAL(lines[1], "BALANCE", "The balance display doesn't say it shows the balance of the ID held.")
	TEST_ASSERT_EQUAL(lines[2], "$20", "The balance display doesn't show the money on the ID held.")
	slot = W.FindProduct(1)
	if(!slot)
		TEST_FAIL("The first product isn't on the shelf.")
	else if(!slot.Unaffordable(first, slot.parent.ResolveSchemaPath("product"), W))
		TEST_FAIL("The product the ID can't pay for isn't greyed out.")
	slot = W.FindProduct(2)
	if(slot && slot.Unaffordable(second, slot.parent.ResolveSchemaPath("product"), W))
		TEST_FAIL("The product the ID can pay for is greyed out.")

	qdel(W)
	M.current = null
	H.mind = null
