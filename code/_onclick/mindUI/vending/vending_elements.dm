// The elements of the diegetic vending machine interfaces, see vending_window.dm
// They're placed by the vending schemas, and read the window they're in and its host.

#define VENDING_PRODUCT_ART_Y 1		// How high above the bottom of its slot a product is drawn
#define VENDING_LAYER_BIN 10.1875	// What lies in the product bin: above the shelves, below the products dropping into it
#define VENDING_LAYER_FALLING 10.25	// Products dropping into the bin: above the shelves, below the machine's frame
#define VENDING_LED_WIDTH 4			// Pixels from one character of the LED font to the next
#define VENDING_WIRE_ASSEMBLY_X 8	// Where the middle of an assembly attached to a wire is, from the bottom left of the wire's
#define VENDING_WIRE_ASSEMBLY_Y 36	// icon: where the middle of the signaler sprite of icons/ui/vending/wires.dmi is

// The state names of the LED font characters that aren't valid state names as they are
var/list/vending_led_names = list(
	"-" = "dash", "$" = "dollar", "." = "dot", ":" = "colon", "!" = "bang", "?" = "question", "'" = "apos", "," = "comma",
	"/" = "slash", "*" = "star", "&" = "amp", "%" = "percent", "+" = "plus", "#" = "hash", "(" = "lparen", ")" = "rparen",
	"\"" = "quote", "=" = "equals", "<" = "lt", ">" = "gt",
	)
var/list/vending_led_states = null

// A message without the characters that can't be printed, like text macros
/proc/vending_led_clean(var/message)
	message = "[message]"
	. = ""
	for(var/i = 1 to length(message))
		var/ascii = text2ascii(message, i)
		if(ascii >= 32 && ascii <= 126)
			. += ascii2text(ascii)

// How many pixels wide a message is in the LED font
/proc/vending_led_width(var/message)
	var/characters = length(vending_led_clean(message))
	return characters ? characters * VENDING_LED_WIDTH - 1 : 0

// The overlays that write a message in the LED font, starting at (x, y). Letters are capitals, missing characters are blanks.
/proc/vending_led_text(var/message, var/x = 0, var/y = 0, var/colour = "#ffffff")
	. = list()
	if(!vending_led_states)
		vending_led_states = icon_states('icons/ui/vending/led_font.dmi')
	message = uppertext(vending_led_clean(message))
	for(var/i = 1 to length(message))
		var/character = copytext(message, i, i + 1)
		var/state = vending_led_names[character] || character
		if(!(state in vending_led_states))
			continue
		var/image/I = image('icons/ui/vending/led_font.dmi', state)
		I.pixel_x = x + (i - 1) * VENDING_LED_WIDTH
		I.pixel_y = y
		I.color = colour
		. += I

// Hides an element a schema built if its show_if doesn't hold. Returns FALSE if it's hidden.
/proc/vending_show_if(var/obj/abstract/mind_ui_element/E)
	if(!E.parent)
		return FALSE
	if(E.schema_def && !E.parent.CheckSchemaCondition(E.schema_def["show_if"]))
		E.invisibility = 101
		return FALSE
	if(E.parent.active)
		E.invisibility = 0
	return TRUE

/proc/vending_window_of(var/obj/abstract/mind_ui_element/E)
	RETURN_TYPE(/datum/mind_ui/window/vending)
	var/datum/mind_ui/window/vending/W = E.parent?.GetAncestor()
	return istype(W) ? W : null

// The colours wires are drawn with, by the name /datum/wires gives them
var/list/vending_wire_colours = list(
	"red" = "#d42a2a", "blue" = "#2f5fe8", "green" = "#2fb53a", "black" = "#3a3a3a", "orange" = "#f08a1c", "brown" = "#8a5a2b",
	"gold" = "#e0b630", "gray" = "#9a9a9a", "cyan" = "#30d0e0", "navy" = "#24307a", "purple" = "#8a35c8", "pink" = "#f08ac0",
	"fuchsia" = "#e030c8", "aqua" = "#5ef0d0",
	)

// The schema's "text_color" of an element, if it has a valid one
/proc/vending_schema_colour(var/obj/abstract/mind_ui_element/E, var/default)
	var/colour = E.schema_def?["text_color"]
	return mind_ui_schema_valid_color(colour) ? colour : default

////////////////// DISPLAYS ////////////////////
// Beside the shelves: the price and stock of the product under the mouse, the price left to pay, or what the machine has to
// say. Two lines of 7 characters, 27 pixels wide and 12 high. The schema's "text_color" changes its colour.

/obj/abstract/mind_ui_element/vending_display
	name = "Display"
	icon = null
	icon_state = ""
	mouse_opacity = 0
	layer = MIND_UI_BUTTON
	var/line_gap = 7		// pixels from the bottom of the second line to the bottom of the first one
	var/colour = "#ffb32a"

/obj/abstract/mind_ui_element/vending_display/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	colour = vending_schema_colour(src, initial(colour))
	overlays.Cut()
	var/datum/mind_ui/window/vending/W = vending_window_of(src)
	if(!W)
		return
	var/list/lines = GetLines(W)
	overlays += vending_led_text(lines[1], 0, line_gap, colour)
	overlays += vending_led_text(lines[2], 0, 0, colour)

/obj/abstract/mind_ui_element/vending_display/proc/GetLines(var/datum/mind_ui/window/vending/W)
	return W.GetDisplayLines()

// The second display: the money on the ID you wear or hold, which pays for what you click
/obj/abstract/mind_ui_element/vending_display/balance
	name = "Balance"

/obj/abstract/mind_ui_element/vending_display/balance/GetLines(var/datum/mind_ui/window/vending/W)
	return W.GetBalanceLines()

////////////////// TICKER ////////////////////
// The LED strip of the machine, scrolling its ads like the HTML window's marquee. The schema's "text_width"
// is how many pixels wide the strip is, and its "text_color" the colour of the text.

/obj/abstract/mind_ui_element/vending_ticker
	name = "Ticker"
	icon = null
	icon_state = ""
	mouse_opacity = 0
	layer = MIND_UI_BUTTON
	var/characters = 29			// how many characters fit on the strip
	var/colour = "#ff4a32"
	var/step_delay = 3			// deciseconds between two steps of the scrolling
	var/ticker_text = ""
	var/position = 0
	var/ticking = FALSE

/obj/abstract/mind_ui_element/vending_ticker/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	var/width = schema_def?["text_width"]
	characters = isnum(width) ? max(1, round((width + 1) / VENDING_LED_WIDTH)) : initial(characters)
	colour = vending_schema_colour(src, initial(colour))
	var/obj/machinery/vending/V = GetHost()
	if(!istype(V))
		return
	var/datum/mind_ui/window/vending/W = vending_window_of(src)
	var/datum/data/vending_product/hovered = W?.GetHoveredProduct()
	var/list/messages = hovered ? list(hovered.product_name) : V.mind_ui_ticker_messages()
	var/new_text = ""
	for(var/i = 1 to messages.len)
		new_text += "[i > 1 ? " * " : ""][uppertext(vending_led_clean(messages[i]))]"
	if(messages.len > 1)
		new_text += " * "
	if(new_text != ticker_text)
		ticker_text = new_text
		position = 0
	Draw()
	if(!ticking && length(ticker_text) > characters)
		ticking = TRUE
		addtimer(new /callback(src, nameof(src::Step())), step_delay)

/obj/abstract/mind_ui_element/vending_ticker/proc/Step()
	ticking = FALSE
	if(gcDestroyed || !parent?.active || invisibility || length(ticker_text) <= characters)
		return
	position = (position + 1) % length(ticker_text)
	Draw()
	ticking = TRUE
	addtimer(new /callback(src, nameof(src::Step())), step_delay)

/obj/abstract/mind_ui_element/vending_ticker/proc/Draw()
	overlays.Cut()
	if(length(ticker_text) <= characters)
		var/margin = round((characters - length(ticker_text)) / 2) * VENDING_LED_WIDTH
		overlays += vending_led_text(ticker_text, margin, 0, colour)
		return
	var/shown = copytext(ticker_text + ticker_text, position + 1, position + 1 + characters)
	overlays += vending_led_text(shown, 0, 0, colour)

////////////////// LED TEXT ////////////////////
// A line of LED text: the schema's "text", with its templates, "text_color", and "text_align" in "text_width" pixels

/obj/abstract/mind_ui_element/vending_led_text
	name = ""
	icon = null
	icon_state = ""
	mouse_opacity = 0
	layer = MIND_UI_BUTTON

/obj/abstract/mind_ui_element/vending_led_text/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	overlays.Cut()
	if(!schema_def)
		return
	var/line = parent.FormatSchemaText(schema_def["text"])
	var/colour = vending_schema_colour(src, "#62ff5a")
	var/width = isnum(schema_def["text_width"]) ? schema_def["text_width"] : 32
	var/x = 0
	switch(schema_def["text_align"])
		if("center")
			x = round((width - vending_led_width(line)) / 2)
		if("right")
			x = width - vending_led_width(line)
	overlays += vending_led_text(line, max(0, x), 0, colour)

////////////////// PRODUCT ////////////////////
// One product on the shelf, in its spiral. Built by the schema's "products" repeat, as "product". Its label shows its price,
// amber if the ID you wear can't pay it, and a click buys it, see /obj/machinery/vending/proc/mind_ui_buy(). While the mouse
// is over it, the display shows its price and stock, and the ticker its name.

/obj/abstract/mind_ui_element/hoverable/vending_product
	name = "Product"
	icon = 'icons/ui/vending/parts.dmi'
	icon_state = "coil"
	layer = MIND_UI_BACK
	element_flags = MINDUI_FLAG_TOOLTIP
	var/index = 0	// of the product, in its category

// Products of the upper rows are drawn over the ones below them, whose tops reach their labels on tight shelves
/obj/abstract/mind_ui_element/hoverable/vending_product/UpdateUIScreenLoc()
	..()
	if(index)
		layer += max(0, MIND_UI_SCHEMA_MAX_REPEAT - index) * 0.0001

/obj/abstract/mind_ui_element/hoverable/vending_product/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	var/datum/mind_ui/window/vending/W = vending_window_of(src)
	var/obj/machinery/vending/V = GetHost()
	var/list/entry = parent.ResolveSchemaPath("product")
	if(!W || !istype(V) || !islist(entry))
		invisibility = 101
		return
	if(index != entry["index"])
		index = entry["index"]
		UpdateUIScreenLoc()
	var/datum/data/vending_product/R = V.GetProductByID(index, W.category)
	var/in_stock = R && R.amount > 0
	var/dimmed = in_stock && Unaffordable(R, entry, W)

	// What's behind the coil, back to front. BYOND draws each underlay added below the ones before it, so they're the overlays
	// of a single underlay, which are drawn in the order they're added.
	var/image/stack = image(null)
	stack.overlays += image(icon, entry["selected"] ? "slot_selected" : "slot")
	if(in_stock)
		var/image/art = V.mind_ui_product_image(R)
		if(art)
			var/scale = vending_art_scale(src)
			if(scale != 1)
				art.transform = matrix(scale, 0, 0, 0, scale, 0)
			if(isnum(schema_def?["art_y"]))
				art.pixel_y += schema_def["art_y"]
			for(var/depth = min(R.amount, 3) to 2 step -1) // the ones behind it, so you can tell how many are left
				var/image/behind = image(null)
				behind.appearance = art.appearance
				behind.pixel_x = art.pixel_x + (depth - 1) * 2 * scale
				behind.pixel_y = art.pixel_y + VENDING_PRODUCT_ART_Y + (depth - 1) * scale
				behind.color = depth == 2 ? "#a8a8a8" : "#787878"
				stack.overlays += behind
			art.pixel_y += VENDING_PRODUCT_ART_Y
			stack.overlays += art
	if(dimmed) // greyed out, like a product behind dusty glass
		stack.color = list(0.21, 0.21, 0.21, 0.5, 0.5, 0.5, 0.07, 0.07, 0.07)
	underlays.Cut()
	overlays.Cut()
	underlays += stack
	overlays += GetLabel(R, entry, in_stock, dimmed)

	name = entry["name"]
	tooltip_title = entry["name"]
	tooltip_content = GetTooltip(R, entry, in_stock, dimmed)

// How many times bigger a product slot draws its product: the schema's "art_scale", for shelves of a few big products
/proc/vending_art_scale(var/obj/abstract/mind_ui_element/E)
	var/scale = E?.schema_def?["art_scale"]
	return isnum(scale) && scale > 0 ? scale : 1

/obj/abstract/mind_ui_element/hoverable/vending_product/OnClick(var/mob/user, var/params)
	if(index)
		Act("buy", list("index" = "[index]"))

/obj/abstract/mind_ui_element/hoverable/vending_product/StartHovering(var/location, var/control, var/params)
	..()
	vending_window_of(src)?.SetHovered(index)

/obj/abstract/mind_ui_element/hoverable/vending_product/StopHovering()
	..()
	var/datum/mind_ui/window/vending/W = vending_window_of(src)
	if(W?.hovered == index)
		W.SetHovered(0)

// The label under the product: its price, green, amber if the ID you wear can't pay it, or red once it's sold out
/obj/abstract/mind_ui_element/hoverable/vending_product/proc/GetLabel(var/datum/data/vending_product/R, var/list/entry, var/in_stock, var/dimmed)
	var/text = "SOLD"
	if(in_stock)
		text = entry["price"] == "FREE" ? "FREE" : vending_label_price(R.price)
	. = list(image(icon, "price_label"))
	. += vending_led_text(text, 8 + round((17 - vending_led_width(text)) / 2), 1, !in_stock ? "#ff3a2a" : (dimmed ? "#ffb32a" : "#62ff5a"))

/obj/abstract/mind_ui_element/hoverable/vending_product/proc/GetTooltip(var/datum/data/vending_product/R, var/list/entry, var/in_stock, var/dimmed)
	if(!in_stock)
		return "<b>SOLD OUT</b>"
	var/datum/mind_ui/window/vending/W = vending_window_of(src)
	var/obj/machinery/vending/V = GetHost()
	var/stock = entry["price"] == "FREE" ? "Free, [R.amount] left." : "[entry["price"]], [R.amount] left."
	if(V?.edit_mode && W?.selected != index)
		return "[stock]<br>Click to select it for the owner panel, then again to buy it."
	if(entry["price"] == "FREE")
		return "[stock]<br>Click to take one."
	if(dimmed)
		return "[stock]<br>The ID you wear only has [vending_led_price(W.balance)]. Pay with cash in the card reader."
	if(isnull(W?.balance))
		return "[stock]<br>Click to buy it, then swipe a card or insert cash in the card reader."
	return "[stock]<br>Click to buy it with the ID you wear."

// Whether the viewer can't pay for R with the ID they wear, see /datum/mind_ui/window/vending/var/balance
/obj/abstract/mind_ui_element/hoverable/vending_product/proc/Unaffordable(var/datum/data/vending_product/R, var/list/entry, var/datum/mind_ui/window/vending/W)
	return entry["price"] != "FREE" && isnum(W.balance) && W.balance < R.price

// A price as a product label shows it, in 4 characters
/proc/vending_label_price(var/price)
	if(price < 1000)
		return "$[price]"
	if(price < 10000)
		return "$[round(price / 1000)]K"
	return "$$$$"

////////////////// PRODUCT BIN ////////////////////
// Where products drop. They really land on the machine's tile, with the change and the coins it gives back, which the window
// covers: the bin shows what's on top of that pile, and hands it over when clicked. Twice a second, it also checks that the
// machine is still in reach (see /datum/mind_ui/window/vending/ComputeStatus()), and what lies on its tile.
// Clicks anywhere in the bin's opening take what's in it: the schema's "hit_x", "hit_y", "hit_width" and "hit_height" give
// the opening, from the bin's bottom left. Without them, only the item itself takes clicks.

/obj/abstract/mind_ui_element/hoverable/vending_bin
	name = "Product bin"
	icon = 'icons/ui/32x32.dmi'
	icon_state = "blank"
	layer = VENDING_LAYER_BIN
	element_flags = MINDUI_FLAG_TOOLTIP | MINDUI_FLAG_FAST_PROCESSING
	hover_state = FALSE
	var/shown = null	// \ref of the item the bin shows, to notice when it's another

// Stretches the bin's blank icon over its opening, whose every pixel then takes clicks. The item it shows isn't stretched.
/obj/abstract/mind_ui_element/hoverable/vending_bin/proc/UpdateHitBox()
	var/list/box = vending_hit_box(src)
	if(!box)
		transform = null
		mouse_opacity = 1
		return
	transform = matrix(box[3] / world.icon_size, 0, box[1] + (box[3] - world.icon_size) / 2, 0, box[4] / world.icon_size, box[2] + (box[4] - world.icon_size) / 2)
	mouse_opacity = 2

// The box the schema's "hit_x", "hit_y", "hit_width" and "hit_height" give an element, as list(x, y, width, height) from its bottom left, or null
/proc/vending_hit_box(var/obj/abstract/mind_ui_element/E)
	var/list/def = E?.schema_def
	if(!def)
		return null
	var/width = def["hit_width"]
	var/height = def["hit_height"]
	if(!isnum(width) || !isnum(height) || width <= 0 || height <= 0)
		return null
	return list(isnum(def["hit_x"]) ? def["hit_x"] : 0, isnum(def["hit_y"]) ? def["hit_y"] : 0, width, height)

/obj/abstract/mind_ui_element/hoverable/vending_bin/process()
	var/datum/mind_ui/window/vending/W = vending_window_of(src)
	if(!W?.active || !W.UpdateStatus()) // closes the window if its machine is out of reach
		return
	var/obj/machinery/vending/V = GetHost()
	var/obj/item/I = istype(V) ? V.mind_ui_bin_item() : null
	if((I ? "\ref[I]" : null) != shown)
		UpdateIcon()

/obj/abstract/mind_ui_element/hoverable/vending_bin/UpdateIcon(var/appear = FALSE)
	UpdateHitBox()
	overlays.Cut()
	shown = null
	var/obj/machinery/vending/V = GetHost()
	var/obj/item/I = istype(V) ? V.mind_ui_bin_item() : null
	tooltip_title = "Product bin"
	tooltip_content = "Empty."
	if(!I)
		return
	shown = "\ref[I]"
	var/image/art = image(null)
	art.appearance = I.appearance
	art = vending_slot_art(art)
	art.appearance_flags = RESET_TRANSFORM // not stretched with the hit box
	art.mouse_opacity = 1 // clicked through the hole of the frame
	overlays += art
	tooltip_title = capitalize("[I]")
	tooltip_content = "In the product bin. Click to take it."

/obj/abstract/mind_ui_element/hoverable/vending_bin/OnClick(var/mob/user, var/params)
	Act("take")

////////////////// COIN SLOT ////////////////////

/obj/abstract/mind_ui_element/hoverable/vending_coin_slot
	name = "Coin slot"
	icon = 'icons/ui/vending/parts.dmi'
	icon_state = "coin_slot"
	layer = MIND_UI_BUTTON
	element_flags = MINDUI_FLAG_TOOLTIP

/obj/abstract/mind_ui_element/hoverable/vending_coin_slot/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	var/obj/machinery/vending/V = GetHost()
	if(!istype(V))
		return
	base_icon_state = V.coin ? "coin_slot_full" : "coin_slot"
	icon_state = hovering ? "[base_icon_state]-hover" : base_icon_state
	tooltip_title = "Coin slot"
	if(V.coin)
		tooltip_content = "[capitalize("[V.coin]")] is in the slot, the premium products are unlocked.<br>Click to get it back."
	else
		tooltip_content = "Insert a coin to unlock the premium products."

/obj/abstract/mind_ui_element/hoverable/vending_coin_slot/AcceptsItem(var/obj/item/I, var/mob/user)
	var/obj/machinery/vending/V = GetHost()
	if(!istype(V))
		return FALSE
	return is_type_in_list(I, V.accepted_coins) || istype(I, /obj/item/weapon/reagent_containers/food/snacks/customizable/candy/coin)

/obj/abstract/mind_ui_element/hoverable/vending_coin_slot/OnItemUse(var/obj/item/I, var/mob/user, var/params)
	flick("coin_slot_insert", src)
	Act("coin")

/obj/abstract/mind_ui_element/hoverable/vending_coin_slot/OnClick(var/mob/user, var/params)
	var/obj/machinery/vending/V = GetHost()
	if(istype(V) && V.coin)
		Act("remove_coin")
	else
		to_chat(user, "<span class='notice'>Insert a coin to unlock the premium products.</span>")

////////////////// CARD READER ////////////////////
// Where you pay: swipe a card, insert cash or a voucher, or click it to pay with the ID you wear

/obj/abstract/mind_ui_element/hoverable/vending_card_reader
	name = "Card reader"
	icon = 'icons/ui/vending/parts.dmi'
	icon_state = "card_reader"
	layer = MIND_UI_BUTTON
	element_flags = MINDUI_FLAG_TOOLTIP

/obj/abstract/mind_ui_element/hoverable/vending_card_reader/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	var/obj/machinery/vending/V = GetHost()
	if(!istype(V))
		return
	base_icon_state = V.currently_vending ? "card_reader_pay" : "card_reader"
	icon_state = hovering ? "[base_icon_state]-hover" : base_icon_state
	if(V.currently_vending)
		tooltip_title = "Pay for [V.currently_vending.product_name]"
		tooltip_content = "$[max(0, V.currently_vending.price - V.credits_held)] to pay. Swipe a card or insert cash, or click to pay with the ID you wear.<br>CANCEL stops paying for it."
	else
		tooltip_title = "Card reader"
		tooltip_content = V.mind_ui_reader_hint()

/obj/abstract/mind_ui_element/hoverable/vending_card_reader/AcceptsItem(var/obj/item/I, var/mob/user)
	var/obj/machinery/vending/V = GetHost()
	return istype(V) && V.mind_ui_reader_accepts(I)

/obj/abstract/mind_ui_element/hoverable/vending_card_reader/OnItemUse(var/obj/item/I, var/mob/user, var/params)
	flick("card_reader_swipe", src)
	Act("swipe")

/obj/abstract/mind_ui_element/hoverable/vending_card_reader/OnClick(var/mob/user, var/params)
	Act("pay")

////////////////// MAINTENANCE HATCH ////////////////////

/obj/abstract/mind_ui_element/hoverable/vending_hatch
	name = "Maintenance hatch"
	icon = 'icons/ui/vending/parts.dmi'
	icon_state = "hatch"
	layer = MIND_UI_BUTTON
	element_flags = MINDUI_FLAG_TOOLTIP

/obj/abstract/mind_ui_element/hoverable/vending_hatch/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	var/obj/machinery/vending/V = GetHost()
	if(!istype(V))
		return
	base_icon_state = V.panel_open ? "hatch_open" : "hatch"
	icon_state = hovering ? "[base_icon_state]-hover" : base_icon_state
	tooltip_title = "Maintenance hatch"
	tooltip_content = V.panel_open ? "Open. Screw it shut with a screwdriver." : "Unscrew it with a screwdriver to reach the wires."

/obj/abstract/mind_ui_element/hoverable/vending_hatch/AcceptsItem(var/obj/item/I, var/mob/user)
	return I.is_screwdriver(user)

/obj/abstract/mind_ui_element/hoverable/vending_hatch/OnItemUse(var/obj/item/I, var/mob/user, var/params)
	Act("hatch")

/obj/abstract/mind_ui_element/hoverable/vending_hatch/OnClick(var/mob/user, var/params)
	Act("hatch")

////////////////// WIRE ////////////////////
// One wire of the wire panel, built by a repeat of "wires", as "wire"

/obj/abstract/mind_ui_element/hoverable/vending_wire
	name = "Wire"
	icon = 'icons/ui/vending/wires.dmi'
	icon_state = "wire"
	layer = MIND_UI_BUTTON
	element_flags = MINDUI_FLAG_TOOLTIP
	var/colour = null

/obj/abstract/mind_ui_element/hoverable/vending_wire/UpdateIcon(var/appear = FALSE)
	if(!vending_show_if(src))
		return
	var/list/entry = parent.ResolveSchemaPath("wire")
	if(!islist(entry))
		invisibility = 101
		return
	colour = entry["colour"]
	color = vending_wire_colours[colour] || "#ffffff"
	base_icon_state = entry["cut"] ? "wire_cut" : "wire"
	icon_state = hovering ? "[base_icon_state]-hover" : base_icon_state
	overlays.Cut()
	var/obj/item/device/assembly/attached = null
	if(entry["attached"])
		var/obj/machinery/vending/V = GetHost()
		attached = istype(V) ? V.wires?.GetAttached(colour) : null
		overlays += vending_wire_assembly_art(icon, attached)
	name = "[colour] wire"
	tooltip_title = "[capitalize(colour)] wire[entry["name"] ? " ([entry["name"]])" : ""]"
	var/list/uses = list("[entry["cut"] ? "Mend" : "Cut"] it with wirecutters", "pulse it with a multitool")
	if(attached)
		uses += "click it to take \the [attached] back"
	else
		uses += "attach a signaler or another assembly"
	tooltip_content = "[jointext(uses, ", ")]."

// What the assembly A attached to a wire of the wire panel looks like. Signalers have a sprite of their own in the wire's icon
// (wire_icon); other assemblies are drawn as they look, the middle of their sprite where the signaler's is. A wire's colour
// doesn't tint either.
/proc/vending_wire_assembly_art(var/wire_icon, var/obj/item/device/assembly/A)
	if(!A || istype(A, /obj/item/device/assembly/signaler))
		var/image/signaler = image(wire_icon, "signaler")
		signaler.appearance_flags = RESET_COLOR
		return signaler
	var/image/art = image(null)
	art.appearance = A.appearance
	art = vending_slot_art(art) // the middle of its sprite in the middle of its icon
	art.pixel_x += VENDING_WIRE_ASSEMBLY_X - round(world.icon_size / 2)
	art.pixel_y = vending_art_raising(art.icon, art.icon_state) + VENDING_WIRE_ASSEMBLY_Y - round(world.icon_size / 2)
	art.appearance_flags = RESET_COLOR
	return art

/obj/abstract/mind_ui_element/hoverable/vending_wire/AcceptsItem(var/obj/item/I, var/mob/user)
	return I.is_wirecutter(user) || I.is_multitool(user) || istype(I, /obj/item/device/assembly)

/obj/abstract/mind_ui_element/hoverable/vending_wire/OnItemUse(var/obj/item/I, var/mob/user, var/params)
	Act("wire", list("colour" = colour))

/obj/abstract/mind_ui_element/hoverable/vending_wire/OnClick(var/mob/user, var/params)
	Act("wire", list("colour" = colour))
