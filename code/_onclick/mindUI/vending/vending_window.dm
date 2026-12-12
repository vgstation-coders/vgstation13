/*
	Diegetic vending machine interfaces.

	Unless they turn off the "Diegetic vendors" game preference, players get a picture of the machine instead of its HTML window:
	its products on shelves behind the glass, a keypad, a coin slot, a card reader, a product bin and, once the maintenance
	hatch is unscrewed, its wires. They do everything the HTML window does.

	* A vending machine's mind_ui_schema (code/_onclick/mindUI/schemas/vending_<name>.json) draws the machine, and places
	  its shelf of products and its controls (display, ticker, coin slot, card reader, hatch, shelf and page buttons) where
	  its frame has room for them. They're the element types of vending_elements.dm, whose icons a schema can swap for others
	  with the same states (icons/ui/vending/parts_*.dmi, holders_*.dmi) to match its machine. Machines without a schema of
	  their own get vending_generic, a plain grey machine.
	  The keypad, the wire panel and the owner panel are shared schemas (vending_keypad*.json, vending_wire_panel.json,
	  vending_owner_panel.json), included as /datum/mind_ui/vending_controls children.
	* Custom machines (is_custom_machine, like the Sales machine) are stocked and priced by their owner: swiping the linked ID
	  on the card reader turns edit mode on, which shows the owner panel beside the machine.
	* The window (/datum/mind_ui/window/vending) remembers what each viewer typed and which shelf they look at. The machine
	  gives the data (/obj/machinery/vending/mind_ui_data()) and does the actions (/obj/machinery/vending/mind_ui_act()).
	* Products are drawn like a new one of their item, see /obj/machinery/vending/proc/mind_ui_product_image().

	Buying: click a product, or type its code on the keypad, to see its price, then press E. Products with a price
	then wait for a card swiped or cash inserted in the card reader, or a click on the reader to pay with the ID you wear.
	C cancels. What's bought drops on the machine's tile like with the HTML window, and shows in the product bin, which hands
	it over when clicked: the window covers that tile.

	The schemas centre the window on the screen. It closes as soon as the machine is out of reach.

	Giving a machine an interface of its own: copy one of the vending_*.json schemas (vending_generic.json is the plainest),
	change its frame, its controls' positions and its shelf (the "products" repeat: how many columns, how far apart, and its
	"max" products per page), then set the machine's mind_ui_schema to the new schema's id. Custom machines' schemas need the
	owner panel too.
*/

/datum/mind_ui/window/vending
	single_instance = TRUE
	var/category = VEND_CAT_NORMAL	// The shelf this viewer looks at, a VEND_CAT_*
	var/page = 1
	var/input = ""					// The product code typed, or picked by clicking a product
	var/list/message = null			// The two lines the display shows instead of the input, until message_timer runs out
	var/message_timer = null
	var/shelf_size = MIND_UI_SCHEMA_DEFAULT_REPEAT	// How many products one page of the shelf shows, the "max" of the schema's "products" repeat

/datum/mind_ui/window/vending/New(var/datum/mind/M, var/datum/mind_ui/parent_ui, var/datum/host_datum, var/schema)
	// One machine's window replaces another's, like the HTML window does. single_instance only replaces those with the same schema.
	if(istype(M))
		for(var/datum/mind_ui/window/vending/other in M.activeWindows.Copy())
			if(other.host != host_datum)
				other.Close()
	var/datum/mind_ui_schema/S = get_mind_ui_schema(schema)
	shelf_size = vending_shelf_size(S?.data) // before ..(), which already lays out the shelf
	..()

/datum/mind_ui/window/vending/Destroy()
	if(message_timer)
		deltimer(message_timer)
		message_timer = null
	..()

/datum/mind_ui/window/vending/RebuildSchema()
	var/datum/mind_ui_schema/S = get_mind_ui_schema(schema_id)
	shelf_size = vending_shelf_size(S?.data)
	..()

/datum/mind_ui/window/vending/Valid()
	var/obj/machinery/vending/V = host
	if(!istype(V) || V.gcDestroyed)
		return FALSE
	if(V.stat & (BROKEN|NOPOWER|FORCEDISABLE))
		return FALSE
	return ..()

// The machine has to be in reach, not just in sight: the window closes as soon as its user steps away from the machine, rather
// than staying until they're out of sight. Its product bin checks it twice a second too, see /obj/abstract/mind_ui_element/hoverable/vending_bin.
// Silicons and ghosts use machines from afar, by their state's own rules.
// Like attack_hand() and Topic(), the machine can't be used lying down.
/datum/mind_ui/window/vending/ComputeStatus(var/mob/user)
	. = ..()
	if(. <= UI_CLOSE || !isliving(user))
		return
	var/mob/living/L = user
	var/atom/movable/machine = host
	if(!issilicon(L) && L.shared_living_ui_distance(machine, viewcheck = FALSE) < UI_INTERACTIVE)
		return UI_CLOSE
	if(L.lying)
		return min(., UI_UPDATE)

// The "max" of the first child repeating "products" in a schema node, or in its children
/proc/vending_shelf_size(var/list/node)
	if(!islist(node))
		return MIND_UI_SCHEMA_DEFAULT_REPEAT
	var/list/children = node["children"]
	if(!islist(children))
		return 0
	for(var/list/child in children)
		if(!islist(child))
			continue
		if(child["repeat"] == "products")
			if(isnum(child["max"]))
				return clamp(round(child["max"]), 1, MIND_UI_SCHEMA_MAX_REPEAT)
			return MIND_UI_SCHEMA_DEFAULT_REPEAT
		var/found = vending_shelf_size(child)
		if(found)
			return found
	return 0

//////////////////// SHELVES ////////////////////

// The categories of products this viewer can see, in the order the shelf cycles through them
/datum/mind_ui/window/vending/proc/GetCategories()
	var/obj/machinery/vending/V = host
	. = list(VEND_CAT_NORMAL)
	if(!istype(V))
		return
	if(V.holiday_records.len)
		. += VEND_CAT_HOLIDAY
	if(V.extended_inventory && V.hidden_records.len)
		. += VEND_CAT_HIDDEN
	if(V.coin && V.coin_records.len)
		. += VEND_CAT_COIN

// Goes back to the standard shelf if the one we look at went away (the coin was taken back, the machine was fixed...)
/datum/mind_ui/window/vending/proc/CheckView()
	if(!(category in GetCategories()))
		category = VEND_CAT_NORMAL
		page = 1
		input = ""
	page = clamp(page, 1, GetPageCount())

/datum/mind_ui/window/vending/proc/GetRecords()
	var/obj/machinery/vending/V = host
	if(!istype(V))
		return list()
	var/list/records = V.GetCategoryRecords(category)
	return records || list()

// The products the shelf shows, by their index on it: all of them, except the sold out ones of machines whose owner hides them
/datum/mind_ui/window/vending/proc/GetShownIndexes()
	var/obj/machinery/vending/V = host
	var/list/records = GetRecords()
	var/hide_sold_out = istype(V) && V.dont_render_OOS
	. = list()
	for(var/i = 1 to records.len)
		var/datum/data/vending_product/R = records[i]
		if(hide_sold_out && R.amount <= 0)
			continue
		. += i

/datum/mind_ui/window/vending/proc/GetPageCount()
	var/list/shown = GetShownIndexes()
	if(shelf_size <= 0)
		return 1
	return max(1, -round(-shown.len / shelf_size)) // round() with one argument floors

// How many digits product codes have on this shelf
/datum/mind_ui/window/vending/proc/CodeLength()
	var/list/records = GetRecords()
	return max(2, length("[records.len]"))

/datum/mind_ui/window/vending/proc/FormatCode(var/index)
	var/code = "[index]"
	var/digits = CodeLength()
	while(length(code) < digits)
		code = "0[code]"
	return code

// The product the code typed stands for, on the shelf we look at
/datum/mind_ui/window/vending/proc/GetInputProduct()
	var/obj/machinery/vending/V = host
	if(!istype(V) || !input)
		return null
	return V.GetProductByID(text2num(input), category)

// What the shelf shows on this page: for each product, its code and what its tooltip says
/datum/mind_ui/window/vending/proc/GetPageEntries(var/mob/user)
	var/obj/machinery/vending/V = host
	var/list/records = GetRecords()
	var/list/shown = GetShownIndexes()
	var/list/entries = list()
	var/first = shelf_size > 0 ? (page - 1) * shelf_size + 1 : 1
	var/last = shelf_size > 0 ? min(shown.len, page * shelf_size) : shown.len
	for(var/position = first to last)
		var/i = shown[position]
		var/datum/data/vending_product/R = records[i]
		entries += list(list(
			"index" = i,
			"code" = FormatCode(i),
			"name" = R.product_name,
			"amount" = R.amount,
			"price" = V.mind_ui_price_text(R, user),
			"selected" = (input == FormatCode(i)),
			))
	return entries

/datum/mind_ui/window/vending/proc/ChangeCategory(var/direction)
	var/list/categories = GetCategories()
	var/position = categories.Find(category)
	if(!position)
		position = 1
	position = ((position - 1 + direction) % categories.len + categories.len) % categories.len + 1
	category = categories[position]
	page = 1
	input = ""
	ClearMessage(FALSE)

/datum/mind_ui/window/vending/proc/ChangePage(var/direction)
	var/pages = GetPageCount()
	page = ((page - 1 + direction) % pages + pages) % pages + 1
	ClearMessage(FALSE)

//////////////////// KEYPAD AND DISPLAY ////////////////////

/datum/mind_ui/window/vending/proc/PressKey(var/key)
	if(!istext(key) || length(key) != 1 || !findtext("0123456789", key))
		return
	ClearMessage(FALSE)
	if(length(input) >= CodeLength())
		input = ""
	input += key

// Shows two lines on the display for a while, instead of the code typed
/datum/mind_ui/window/vending/proc/ShowMessage(var/line1, var/line2 = "", var/duration = 2 SECONDS)
	if(message_timer)
		deltimer(message_timer)
	message = list(line1, line2)
	message_timer = addtimer(new /callback(src, nameof(src::MessageTimeout())), duration, TIMER_STOPPABLE)

/datum/mind_ui/window/vending/proc/MessageTimeout()
	message_timer = null
	message = null
	Refresh()

/datum/mind_ui/window/vending/proc/ClearMessage(var/refresh = TRUE)
	if(message_timer)
		deltimer(message_timer)
		message_timer = null
	message = null
	if(refresh)
		Refresh()

// The two lines of the display
/datum/mind_ui/window/vending/proc/GetDisplayLines()
	if(message)
		return message
	var/obj/machinery/vending/V = host
	if(!istype(V))
		return list("", "")
	if(V.currently_vending)
		return list("PAY", vending_led_price(max(0, V.currently_vending.price - V.credits_held)))
	if(!V.product_records.len && !V.coin_records.len)
		return list("EMPTY", "")
	if(!input)
		return list("--", "")
	if(length(input) < CodeLength())
		return list(input, "")
	var/datum/data/vending_product/R = GetInputProduct()
	if(!R)
		return list(input, "?")
	if(R.amount <= 0)
		return list(input, "SOLDOUT")
	return list(input, V.mind_ui_price_text(R, GetUser()))

// A price as the display shows it, in 7 characters at most
/proc/vending_led_price(var/price)
	if(price >= 1000000)
		return "$[round(price / 1000000)]M"
	if(price >= 100000)
		return "$[round(price / 1000)]K"
	return "$[price]"

//////////////////// VENDING ////////////////////

// Shows R dropping from its shelf into the product bin, for duration
/datum/mind_ui/window/vending/proc/ShowVend(var/datum/data/vending_product/R, var/duration)
	var/obj/machinery/vending/V = host
	if(!active || !istype(V))
		return
	var/obj/abstract/mind_ui_element/bin = GetSchemaElement("bin")
	if(!bin)
		return
	var/image/art = V.mind_ui_product_image(R)
	if(!art)
		return
	var/end_x = bin.offset_x + bin.parent.offset_x - offset_x
	var/end_y = bin.offset_y + bin.parent.offset_y - offset_y
	var/start_x = end_x
	var/start_y = end_y + 24
	var/scale = 1
	var/obj/abstract/mind_ui_element/hoverable/vending_product/slot = FindSlot(R)
	if(slot)
		start_x = slot.offset_x + slot.parent.offset_x - offset_x
		start_y = slot.offset_y + slot.parent.offset_y - offset_y + VENDING_PRODUCT_ART_Y
		if(isnum(slot.schema_def?["art_y"]))
			start_y += slot.schema_def["art_y"]
		scale = vending_art_scale(slot)
		flick("coil_moving", slot)
	var/obj/abstract/mind_ui_element/effect/E = new(null, src)
	E.icon = null
	E.overlays += art
	E.effect_layer = VENDING_LAYER_FALLING
	E.offset_x = start_x
	E.offset_y = start_y
	E.UpdateUIScreenLoc()
	if(scale != 1) // big products shrink to their real size as they fall into the bin
		E.transform = matrix(scale, 0, 0, 0, scale, 0)
	AddElement(E)
	// Screen objects are drawn without their pixel_x/pixel_y, so the fall is a translation of the transform
	animate(E, transform = matrix(1, 0, end_x - start_x, 0, 1, end_y - start_y), time = clamp(duration / 2, 2, 8), easing = QUAD_EASING | EASE_IN)
	addtimer(new /callback(src, nameof(src::RemoveElement()), E), max(duration, 1))

// The product slot showing R, if this viewer can see it
/datum/mind_ui/window/vending/proc/FindSlot(var/datum/data/vending_product/R)
	if(R.category != category)
		return null
	var/list/records = GetRecords()
	var/index = records.Find(R)
	if(!index)
		return null
	for(var/datum/mind_ui/ui in GetTree())
		for(var/obj/abstract/mind_ui_element/hoverable/vending_product/slot in ui.elements)
			if(slot.index == index && !slot.invisibility)
				return slot
	return null

//////////////////// CONTROLS ////////////////////
// The controls machines share whole: schemas that a machine's schema includes as children of these types, and places
// where its frame has room for them. Their positions are from their bottom left corner.

/datum/mind_ui/vending_controls
	display_with_parent = TRUE

/datum/mind_ui/vending_controls/New(var/datum/mind/M, var/datum/mind_ui/parent_ui)
	if(istype(parent_ui))
		x = parent_ui.x
		y = parent_ui.y
		offset_layer = parent_ui.offset_layer
	..()

// The keypad: 1 to 9 in 3 columns, then C, 0 and E. 29 pixels wide, 39 high.
/datum/mind_ui/vending_controls/keypad
	schema_id = "vending_keypad"

/datum/mind_ui/vending_controls/keypad/brass
	schema_id = "vending_keypad_brass"

/datum/mind_ui/vending_controls/keypad/chrome
	schema_id = "vending_keypad_chrome"

/datum/mind_ui/vending_controls/keypad/cheap
	schema_id = "vending_keypad_cheap"

/datum/mind_ui/vending_controls/keypad/dark
	schema_id = "vending_keypad_dark"

// The keypad of short machines: 1 to 5 and C, then 6 to 0 and E. 59 pixels wide, 19 high.
/datum/mind_ui/vending_controls/keypad/row
	schema_id = "vending_keypad_row"

/datum/mind_ui/vending_controls/keypad/row/brass
	schema_id = "vending_keypad_row_brass"

// The wires, their lights, the speaker switch and the return box printer, shown beside the machine while its hatch is open.
// 128 pixels wide, 112 high.
/datum/mind_ui/vending_controls/wire_panel
	schema_id = "vending_wire_panel"

// What the owner of a custom machine uses in edit mode, shown beside the machine while it's on: the stock chute, the price
// and removal of the selected product, the machine's name, its slogans, and whether sold out products show. 128 pixels wide, 200 high.
/datum/mind_ui/vending_controls/owner_panel
	schema_id = "vending_owner_panel"


////////////////////////////////////////////////////////////////////
//																  //
//						  THE VENDING MACHINE					  //
//																  //
////////////////////////////////////////////////////////////////////

// Opens the diegetic interface for user if this machine has one and they didn't turn it off. Returns TRUE if it did.
/obj/machinery/vending/proc/open_mind_ui(mob/user)
	if(!mind_ui_schema || !user?.mind || !user.client)
		return FALSE
	if(!user.client.prefs?.get_pref(/datum/preference_setting/toggle/diegetic_vendors))
		return FALSE
	if(!get_mind_ui_schema(mind_ui_schema))
		return FALSE
	if(!user.OpenWindow(/datum/mind_ui/window/vending, src, mind_ui_schema))
		return FALSE
	user << browse(null, "window=vending")
	return TRUE

/obj/machinery/vending/updateUsrDialog()
	..()
	update_mind_uis(src)

// What the product bin shows: the item on top of what lies on the machine's tile, where vended products, change and coins given
// back drop. The diegetic interface covers that tile, so its bin shows that item, and hands it over when clicked.
/obj/machinery/vending/proc/mind_ui_bin_item()
	var/turf/T = get_turf(src)
	if(!T)
		return null
	for(var/i = T.contents.len to 1 step -1)
		var/obj/item/I = T.contents[i]
		if(istype(I) && !I.anchored && !I.invisibility)
			return I
	return null

// Called by vend() before it vends R
/obj/machinery/vending/proc/mind_ui_vended(datum/data/vending_product/R)
	var/list/windows = mind_ui_windows_by_host[src]
	if(!windows)
		return
	for(var/datum/mind_ui/window/vending/W in windows)
		W.ShowVend(R, vend_delay)
		W.ShowMessage("VENDING", "", vend_delay)

// How the diegetic interface draws R: like a new one of its item, with the overlays and colours its New() gives it, so seed
// packets show their plant and drinks their contents. The products of custom machines are drawn like the first of them in
// stock. Returns a new image each time. Override it to give products other art.
/obj/machinery/vending/proc/mind_ui_product_image(datum/data/vending_product/R)
	if(!R || (!R.custom && !ispath(R.product_path, /atom/movable)))
		return null
	if(mind_ui_hide_products)
		return vending_slot_art(image('icons/ui/vending/parts.dmi', "mystery"))
	if(R.custom)
		var/obj/item/stocked = custom_stock_item(R)
		if(!stocked)
			return null
		var/image/stocked_art = image(null)
		stocked_art.appearance = stocked.appearance
		return vending_slot_art(stocked_art)
	if(!mind_ui_make_products)
		return vending_type_art(R.product_path)
	var/image/art = vending_product_appearances[R.product_path]
	if(!art)
		art = vending_sample_appearance(R.product_path)
		vending_product_appearances[R.product_path] = art
	var/image/copy = image(null)
	copy.appearance = art.appearance
	return copy

// The first item of the custom product R that's in stock, which is the next one vend() hands out
/obj/machinery/vending/proc/custom_stock_item(datum/data/vending_product/R)
	for(var/obj/item/I in custom_stock)
		if(I.product_name() == R.product_name)
			return I
	return null

// How each product type looks, sampled once a round, see vending_sample_appearance()
var/list/vending_product_appearances = list()

// Makes one of path to copy how it looks, then deletes it. Only items are made: what isn't one (the mobs and machines some
// machines sell) is drawn with its type's icon, and so are items that fail to be made.
/proc/vending_sample_appearance(var/path)
	if(!ispath(path, /obj/item))
		return vending_type_art(path)
	var/image/art = null
	var/atom/movable/sample
	try
		sample = new path(null)
		art = image(null)
		art.appearance = sample.appearance
	catch(var/exception/e)
		warning("Vending machines draw [path] with its type's icon, as making one to see how it looks failed: [e]")
		art = null
	if(sample)
		qdel(sample)
	if(!art)
		return vending_type_art(path)
	return vending_slot_art(art)

// How path looks from its type's icon alone, without making one
/proc/vending_type_art(var/path)
	var/atom/movable/prototype = path
	return vending_slot_art(image(initial(prototype.icon), initial(prototype.icon_state)))

// Puts art where a product slot draws it, whatever plane, offsets or effects the item it was copied from had, centred
// on its slot even when its sprite isn't centred in its icon
/proc/vending_slot_art(var/image/art)
	art.plane = FLOAT_PLANE
	art.layer = FLOAT_LAYER
	art.pixel_x = vending_art_centring(art.icon, art.icon_state)
	art.pixel_y = 0
	art.dir = SOUTH
	art.alpha = 255
	art.appearance_flags = 0
	art.mouse_opacity = 0
	art.maptext = null
	return art

// How far right to move a sprite so the middle of what it draws is in the middle of its icon. Sprites a pixel off stay
// where they are. Measured once a round for each icon state, see vending_art_centrings.
var/list/vending_art_centrings = list()

/proc/vending_art_centring(var/icon_file, var/icon_state)
	if(!icon_file)
		return 0
	var/key = "[icon_file]:[icon_state]"
	if(!isnull(vending_art_centrings[key]))
		return vending_art_centrings[key]
	var/icon/I = icon(icon_file, icon_state, SOUTH, 1)
	var/width = I.Width()
	var/height = I.Height()
	var/left = 0
	var/right = 0
	for(var/x = 1 to width)
		if(vending_art_column_drawn(I, x, height))
			left = x
			break
	if(left)
		for(var/x = width to left step -1)
			if(vending_art_column_drawn(I, x, height))
				right = x
				break
	. = 0
	if(left)
		var/shift = round((width + 1 - left - right) / 2)
		if(abs(shift) >= 2)
			. = shift
	vending_art_centrings[key] = .

/proc/vending_art_column_drawn(var/icon/I, var/x, var/height)
	for(var/y = 1 to height)
		if(I.GetPixel(x, y))
			return TRUE
	return FALSE

// How far up to move a sprite so the middle of what it draws is in the middle of its icon, like vending_art_centring() does
// across. Measured once a round for each icon state, see vending_art_raisings.
var/list/vending_art_raisings = list()

/proc/vending_art_raising(var/icon_file, var/icon_state)
	if(!icon_file)
		return 0
	var/key = "[icon_file]:[icon_state]"
	if(!isnull(vending_art_raisings[key]))
		return vending_art_raisings[key]
	var/icon/I = icon(icon_file, icon_state, SOUTH, 1)
	var/width = I.Width()
	var/height = I.Height()
	var/bottom = 0
	var/top = 0
	for(var/y = 1 to height)
		if(vending_art_row_drawn(I, y, width))
			bottom = y
			break
	if(bottom)
		for(var/y = height to bottom step -1)
			if(vending_art_row_drawn(I, y, width))
				top = y
				break
	. = 0
	if(bottom)
		. = round((height + 1 - bottom - top) / 2)
	vending_art_raisings[key] = .

/proc/vending_art_row_drawn(var/icon/I, var/y, var/width)
	for(var/x = 1 to width)
		if(I.GetPixel(x, y))
			return TRUE
	return FALSE

// What the scrolling ticker shows: the machine's ads, like the HTML window's marquee. Machines without ads have no ticker
// in their schema. Override it to show more.
/obj/machinery/vending/proc/mind_ui_ticker_messages()
	return product_ads.Copy()

// What the card reader takes: cards and cash to pay, and vouchers. Override it to take more.
/obj/machinery/vending/proc/mind_ui_reader_accepts(obj/item/I)
	return istype(I, /obj/item/weapon/card) || istype(I, /obj/item/weapon/spacecash) || istype(I, /obj/item/voucher)

// What the card reader's tooltip says while nothing is being paid for
/obj/machinery/vending/proc/mind_ui_reader_hint()
	if(is_custom_machine)
		if(!account_first_linked)
			return "Swipe your ID here to link your account to this machine. Once it's linked, swipe it again to stock the machine and set its prices."
		if(edit_mode)
			return "Edit mode is on. Swipe the linked ID here again to turn it off."
		return "Select a product and press E, then pay here with a card or cash. The owner swipes their ID here to stock the machine and set its prices."
	return "Select a product and press E, then pay here with a card or cash. Vouchers go here too."

// The price of R for user, as the display and tooltips show it
/obj/machinery/vending/proc/mind_ui_price_text(datum/data/vending_product/R, mob/user)
	if(!R.price || (user && mind_ui_vends_free(user)))
		return "FREE"
	return vending_led_price(R.price)

// Whether user gets the products with a price for free, see get_vend_mode(): admin ghosts, and the cyborgs whose module lets them
// buy, like MoMMIs. The other silicons are refused them.
/obj/machinery/vending/proc/mind_ui_vends_free(mob/user)
	if(isAdminGhost(user))
		return TRUE
	if(isrobot(user) && !is_custom_machine)
		var/mob/living/silicon/robot/borg = user
		return HAS_MODULE_QUIRK(borg, MODULE_CAN_BUY) ? TRUE : FALSE
	return FALSE

/proc/vending_category_name(var/category)
	switch(category)
		if(VEND_CAT_HOLIDAY)
			return Holiday ? "[Holiday] specials" : "[time2text(world.realtime, "Month")] specials"
		if(VEND_CAT_HIDDEN)
			return "Contraband"
		if(VEND_CAT_COIN)
			return "Premium"
	return "Standard"

/proc/vending_category_state(var/category)
	switch(category)
		if(VEND_CAT_HOLIDAY)
			return "holiday"
		if(VEND_CAT_HIDDEN)
			return "contraband"
		if(VEND_CAT_COIN)
			return "premium"
	return "standard"

/obj/machinery/vending/mind_ui_data(var/mob/user, var/datum/mind_ui/window/ui)
	. = list()
	.["name"] = name
	.["panel_open"] = panel_open ? TRUE : FALSE
	.["has_coin_slot"] = premium.len ? TRUE : FALSE
	.["coin"] = coin ? TRUE : FALSE
	.["coin_name"] = coin ? capitalize("[coin]") : "No coin inserted"
	.["pending"] = currently_vending ? TRUE : FALSE
	.["pending_name"] = currently_vending ? currently_vending.product_name : ""
	.["pending_price"] = currently_vending ? "[max(0, currently_vending.price - credits_held)]" : ""
	var/list/ticker = mind_ui_ticker_messages()
	.["has_ticker"] = ticker.len ? TRUE : FALSE
	.["edit_mode"] = edit_mode ? TRUE : FALSE

	var/datum/mind_ui/window/vending/W = ui
	if(istype(W))
		W.CheckView()
		if(edit_mode)
			mind_ui_owner_data(., W)
		.["category"] = W.category
		.["category_name"] = vending_category_name(W.category)
		.["category_state"] = vending_category_state(W.category)
		var/list/categories = W.GetCategories()
		.["show_categories"] = categories.len > 1
		.["products"] = W.GetPageEntries(user)
		.["page"] = W.page
		.["pages"] = W.GetPageCount()
		.["show_pages"] = W.GetPageCount() > 1
		.["page_text"] = "[W.page]/[W.GetPageCount()]"

	if(panel_open)
		var/list/wire_data = list()
		if(wires)
			for(var/colour in wires.wires)
				wire_data += list(list(
					"colour" = colour,
					"name" = (wires.check_wires && wires.wire_names) ? wires.GetWireName(wires.wires[colour]) : null,
					"cut" = wires.IsColourCut(colour) ? TRUE : FALSE,
					"attached" = wires.IsAttached(colour) ? TRUE : FALSE,
					))
		.["wires"] = wire_data
		.["led_orange"] = seconds_electrified ? "led_orange" : "led_off"
		.["orange_text"] = seconds_electrified ? "on" : "off"
		.["led_red"] = shoot_inventory ? "led_off" : "led_red_blink"
		.["red_text"] = shoot_inventory ? "off" : "blinking"
		.["led_green"] = extended_inventory ? "led_green" : "led_off"
		.["green_text"] = extended_inventory ? "on" : "off"
		.["led_id"] = scan_id ? "led_purple" : "led_yellow"
		.["id_text"] = scan_id ? "purple" : "yellow"
		.["printer_state"] = cardboard ? "printer_loaded" : "printer_empty"
		.["printer_text"] = cardboard ? "loaded. Ready for disassembly" : "unloaded. Insert cardboard"
		.["speaker_state"] = shut_up ? "speaker_off" : "speaker_on"
		.["speaker_text"] = shut_up ? "off" : "on"

// What the owner panel shows, in edit mode: see /datum/mind_ui/vending_controls/owner_panel. Acts on the product W's viewer selected.
/obj/machinery/vending/proc/mind_ui_owner_data(list/data, datum/mind_ui/window/vending/W)
	var/datum/data/vending_product/R = W.GetInputProduct()
	data["owner_selected"] = R ? copytext("[W.input] [uppertext(R.product_name)]", 1, 29) : "NONE"
	var/can_price = R && R.amount > 0
	data["price_state"] = can_price ? "price" : "price_off"
	data["price_tip"] = can_price ? "Sets the price of [R.product_name]. It's [R.price ? "$[R.price]" : "free"]." : "Select a product in stock to set its price."
	var/can_remove = R && R.amount <= 0
	data["remove_state"] = can_remove ? "remove" : "remove_off"
	data["remove_tip"] = can_remove ? "Takes [R.product_name] off the machine's list." : "Select a sold out product to take it off the machine's list."
	data["sold_out_state"] = dont_render_OOS ? "toggle_off" : "toggle_on"
	data["sold_out_tip"] = dont_render_OOS ? "Sold out products are hidden. Click to show them on the shelf." : "Sold out products show on the shelf. Click to hide them."
	var/can_add = product_slogans.len < CUSTOM_VENDING_MAX_SLOGANS
	data["add_state"] = can_add ? "add" : "add_off"
	data["add_tip"] = can_add ? "Adds a slogan the machine says now and then, of [CUSTOM_VENDING_MAX_SLOGAN_LENGTH] characters at most. It can have [CUSTOM_VENDING_MAX_SLOGANS]." : "The machine has [CUSTOM_VENDING_MAX_SLOGANS] slogans already. Delete one to add another."
	var/list/slogans = list()
	for(var/slogan in product_slogans)
		var/led = uppertext(vending_led_clean(slogan))
		if(length(led) > 23) // what fits on its line
			led = "[copytext(led, 1, 22)].."
		slogans += list(list("text" = slogan, "led" = led))
	data["slogans"] = slogans

// Every button of the diegetic interface ends here. See the top of this file.
/obj/machinery/vending/mind_ui_act(var/action, var/list/params, var/mob/user, var/datum/mind_ui/window/ui)
	var/datum/mind_ui/window/vending/W = ui
	if(!istype(W) || !user)
		return FALSE
	if(get_vend_mode(user) == VEND_REFUSED)
		return FALSE
	// An electrified machine shocks whoever touches it, like attack_hand() does each time the HTML window is used. The wires
	// shock through their own CanUse().
	if(action != "wire")
		if(seconds_electrified > 0)
			if(shock(user, 100))
				return FALSE
		else if(seconds_electrified)
			seconds_electrified = 0

	switch(action)
		// What only this viewer sees
		if("key")
			if(currently_vending)
				W.ShowMessage("PAY", "OR C")
			else
				W.PressKey(params["key"])
			playsound(src, 'sound/machines/click.ogg', 15, 1, -6)
			W.Refresh()
			return FALSE
		if("select")
			if(currently_vending)
				W.ShowMessage("PAY", "OR C")
			else
				W.input = "[params["code"]]"
				W.ClearMessage(FALSE)
			W.Refresh()
			return FALSE
		if("category")
			W.ChangeCategory(text2num(params["dir"]) < 0 ? -1 : 1)
			W.Refresh()
			return FALSE
		if("page")
			W.ChangePage(text2num(params["dir"]) < 0 ? -1 : 1)
			W.Refresh()
			return FALSE

		// What changes the machine
		if("clear")
			playsound(src, 'sound/machines/click.ogg', 15, 1, -6)
			if(!currently_vending)
				W.input = ""
				W.ClearMessage()
				return FALSE
			if(!vend_ready)
				return mind_ui_busy(user, W)
			cancel_purchase()
			W.input = ""
			W.ClearMessage(FALSE)
		if("enter")
			playsound(src, 'sound/machines/click.ogg', 15, 1, -6)
			mind_ui_enter(user, W)
		if("pay")
			if(!currently_vending)
				to_chat(user, "<span class='notice'>Select a product first.</span>")
				return FALSE
			if(!vend_ready)
				return mind_ui_busy(user, W)
			pay_with_worn_card(user)
		if("swipe")
			var/obj/item/I = user.get_active_hand()
			if(!I || !mind_ui_reader_accepts(I))
				return FALSE
			// Paying needs a product, but the owner of a custom machine swipes their ID to link it or to edit it
			if(!currently_vending && (istype(I, /obj/item/weapon/card) && !isEmag(I) && !is_custom_machine || istype(I, /obj/item/weapon/spacecash)))
				W.ShowMessage("SELECT", "ITEM")
				W.Refresh()
				return FALSE
			if(!vend_ready && currently_vending)
				return mind_ui_busy(user, W)
			attackby(I, user)
		if("coin")
			var/obj/item/I = user.get_active_hand()
			if(!I)
				return FALSE
			attackby(I, user)
			if(coin && coin_records.len)
				W.category = VEND_CAT_COIN
				W.page = 1
				W.input = ""
		if("remove_coin")
			// The coin pays for premium products, so it stays in while one waits for its payment
			if(currently_vending)
				W.ShowMessage("PAY", "OR C")
				W.Refresh()
				return FALSE
			if(!remove_coin(user))
				return FALSE
		if("take")
			var/obj/item/I = mind_ui_bin_item()
			if(!I)
				return FALSE
			if(user.get_active_hand())
				to_chat(user, "<span class='notice'>You need an empty hand to take \the [I] out of \the [src].</span>")
				return FALSE
			I.attack_hand(user)
		if("hatch")
			var/obj/item/I = user.get_active_hand()
			if(!I?.is_screwdriver(user))
				to_chat(user, "<span class='notice'>The maintenance hatch is screwed [panel_open ? "open" : "shut"]. You need a screwdriver.</span>")
				return FALSE
			attackby(I, user)
		if("wire")
			if(!mind_ui_wire(user, params["colour"]))
				return FALSE
		if("speaker")
			if(!panel_open)
				return FALSE
			if(!vend_ready)
				return mind_ui_busy(user, W)
			shut_up = !shut_up
			playsound(src, 'sound/machines/click.ogg', 25, 1, -6)

		// The owner panel of custom machines, in edit mode
		if("stock")
			var/obj/item/I = user.get_active_hand()
			if(!I || !stock_custom_item(I, user))
				return FALSE
		if("set_price")
			if(!set_custom_price(W.GetInputProduct(), user))
				return FALSE
		if("remove_entry")
			if(!delete_custom_entry(W.GetInputProduct(), user))
				return FALSE
			W.input = ""
		if("rename")
			if(!rename_custom_machine(user))
				return FALSE
		if("sold_out")
			if(!edit_mode)
				return FALSE
			dont_render_OOS = !dont_render_OOS
		if("add_slogan")
			if(!add_custom_slogan(user))
				return FALSE
		if("delete_slogan")
			if(!delete_custom_slogan(text2num(params["slogan"])))
				return FALSE
		else
			return FALSE

	add_fingerprint(user)
	updateUsrDialog() // refreshes the HTML windows and the diegetic ones
	return FALSE

/obj/machinery/vending/proc/mind_ui_busy(mob/user, datum/mind_ui/window/vending/W)
	to_chat(user, "<span class='warning'>[src] is busy, this action is unavailable.</span>")
	W.ShowMessage("BUSY")
	W.Refresh()
	return FALSE

// The E key: buys the product whose code was typed
/obj/machinery/vending/proc/mind_ui_enter(mob/user, datum/mind_ui/window/vending/W)
	if(currently_vending)
		W.ShowMessage("PAY", "OR C")
		return
	if(!vend_ready)
		mind_ui_busy(user, W)
		return
	var/datum/data/vending_product/R = W.GetInputProduct()
	if(!R)
		W.input = ""
		W.ShowMessage("ERROR")
		playsound(src, 'sound/machines/buzz-two.ogg', 15, 1, -6)
		return
	if(R.amount <= 0)
		W.ShowMessage("SOLDOUT")
		playsound(src, 'sound/machines/buzz-two.ogg', 15, 1, -6)
		return
	var/vend_mode = get_vend_mode(user, R)
	if(vend_mode == VEND_REFUSED)
		W.ShowMessage("REFUSED")
		return
	switch(request_vend(R, user, vend_mode == VEND_FREE))
		if(VEND_RESULT_DENIED)
			W.ShowMessage("DENIED")
		if(VEND_RESULT_NONE)
			W.ShowMessage("ERROR")
		if(VEND_RESULT_VENDED)
			W.input = ""
		if(VEND_RESULT_PENDING)
			W.input = ""
			W.ClearMessage(FALSE)

// Clicking a wire of the wire panel: cuts, pulses, attaches or detaches, depending on what user holds. Returns TRUE if it did something.
/obj/machinery/vending/proc/mind_ui_wire(mob/user, colour)
	if(!panel_open || !wires || !istext(colour) || !(colour in wires.wires))
		return FALSE
	if(!wires.CanReach(user))
		return FALSE
	if(!wires.CanUse(user)) // shocks them if the machine is electrified
		to_chat(user, "<span class='notice'>You are incapable of this right now.</span>")
		return FALSE
	var/obj/item/tool = wires.GetTool(user)
	var/action = null
	if(tool?.is_wirecutter(user))
		action = "cut"
	else if(tool?.is_multitool(user))
		action = "pulse"
	else if(istype(tool, /obj/item/device/assembly) || (!tool && wires.IsAttached(colour)))
		action = "attach"
	if(!action)
		to_chat(user, "<span class='notice'>You need wirecutters, a multitool or an assembly, like a signaler, to mess with the wires.</span>")
		return FALSE
	add_hiddenprint(user)
	wires.InteractColour(user, action, colour)
	return TRUE
