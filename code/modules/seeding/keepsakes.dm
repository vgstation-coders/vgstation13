// Hands a player what they bought with Overtime Credits for this round (see shop.dm) when they spawn: keepsakes come in a
// box, and starting cash goes into their bank account, or into the box if their job has no account.

/proc/equip_seeding_picks(var/mob/living/carbon/human/H, var/ckey)
	if(!config.seeding_incentives || !SSseeding || !istype(H) || !ckey)
		return
	var/list/picks = SSseeding.round_picks[ckey]
	if(!picks)
		return
	var/list/keepsakes = seeding_keepsake_paths(picks)
	var/cash = 0
	if((SEEDING_PERK_CASH in picks) && !SSseeding.cash_paid[ckey])
		SSseeding.cash_paid[ckey] = TRUE
		cash = SEEDING_CASH_AMOUNT
		var/datum/money_account/account = H.mind && H.mind.initial_account
		if(account)
			account.money += cash
			new /datum/transaction(account, "Overtime Credits", cash, "Nanotrasen Payroll", send2PDAs = FALSE)
			to_chat(H, "<span class='notice'>Your Overtime Credits put $[cash] in your bank account.</span>")
			cash = 0
	if(!keepsakes.len && !cash)
		return
	var/obj/item/weapon/storage/box/graveyard_shift/box = new(get_turf(H))
	for(var/path in keepsakes)
		new path(box)
	if(cash)
		dispense_cash(cash, box)
	if(istype(H.back, /obj/item/weapon/storage))
		var/obj/item/weapon/storage/backpack = H.back
		if(backpack.can_be_inserted(box, TRUE))
			backpack.handle_item_insertion(box, TRUE)
			to_chat(H, "<span class='notice'>Your [box.name] are in your [backpack.name].</span>")
			return
	if(H.put_in_hands(box))
		to_chat(H, "<span class='notice'>You're holding your [box.name].</span>")
		return
	to_chat(H, "<span class='notice'>Your [box.name] are on the floor beneath you.</span>")

/obj/item/weapon/storage/box/graveyard_shift
	name = "graveyard shift keepsakes"
	desc = "Mementos of the quiet hours."
	on_armory_manifest = FALSE
	fits_ignoring_w_class = list(
		"/obj/item/clothing/head/beanie/graveyard_shift",
		"/obj/item/clothing/suit/storage/wintercoat/hoodie/graveyard_shift",
	)

// The keepsakes' sprites are their base item's, redrawn in midnight blue with moons and stars. They're
// "graveyard_*" states in the base item's .dmi files, with vox, insectoid and fat versions where the base has them.

/obj/item/clothing/accessory/medal/graveyard_shift
	name = "graveyard shift pin"
	desc = "A small enamel pin of a crescent moon, for crew who keep the station running through the quiet hours."
	icon_state = "graveyard_pin"
	_color = "graveyard_pin"

/obj/item/clothing/accessory/armband/linen/graveyard_shift
	name = "graveyard shift armband"
	desc = "A midnight-blue armband with a reflective stripe, worn by graveyard shift regulars."
	icon_state = "graveyard_armband"
	_color = "graveyard_armband"
	color = null

/obj/item/clothing/head/beanie/graveyard_shift
	name = "night watch beanie"
	desc = "A midnight-blue beanie with a crescent moon, for crew who keep the station company through the quiet hours."
	icon_state = "graveyard_beanie"

/obj/item/clothing/suit/storage/wintercoat/hoodie/graveyard_shift
	name = "graveyard shift hoodie"
	desc = "A midnight-blue hoodie with a crescent moon on the chest. Stitched across the back: I KEPT THE LIGHTS ON."
	icon_state = "graveyard_hoodie"
	item_state = "graveyard_hoodie"
