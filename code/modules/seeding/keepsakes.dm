// Keepsakes: graveyard shift apparel, free to anyone who has earned enough Overtime Credits this month. Each one is
// handed out every time the player spawns, unless they've turned it off in the Overtime Credits window. Ids are saved
// in the ledger (keepsakes_off), so never change a live one.
//
// Unlocks are twice the minutes of play they should take at the low-pop rate of 2 credits a minute: 1, 3, 6 and 12 hours.
var/global/list/seeding_keepsakes = list(
	list("id" = "pin", "unlock" = 120, "path" = /obj/item/clothing/accessory/medal/graveyard_shift),
	list("id" = "armband", "unlock" = 360, "path" = /obj/item/clothing/accessory/armband/linen/graveyard_shift),
	list("id" = "beanie", "unlock" = 720, "path" = /obj/item/clothing/head/beanie/graveyard_shift),
	list("id" = "hoodie", "unlock" = 1440, "path" = /obj/item/clothing/suit/storage/wintercoat/hoodie/graveyard_shift),
)

/proc/seeding_keepsake(var/id)
	for(var/list/keepsake in seeding_keepsakes)
		if(keepsake["id"] == id)
			return keepsake

/proc/seeding_keepsake_ids(var/text)
	return splittext(text, ",") - ""

// The keepsakes this player gets when they spawn: the ones this month's earnings have unlocked, minus any turned off.
/datum/subsystem/seeding/proc/keepsake_paths(var/ckey)
	. = list()
	var/datum/seeding_record/R = ledger.get_record(ckey)
	if(!R)
		return
	var/earned = R.earned_in(seeding_month())
	var/list/off = seeding_keepsake_ids(R.keepsakes_off)
	for(var/list/keepsake in seeding_keepsakes)
		if(earned >= keepsake["unlock"] && !(keepsake["id"] in off))
			. += keepsake["path"]

// Turns a keepsake on or off for this player's future spawns. Locked ones can be turned off ahead of time.
/datum/subsystem/seeding/proc/set_keepsake(var/ckey, var/id, var/on)
	var/datum/seeding_record/R = ledger.get_record(ckey)
	if(!R || !seeding_keepsake(id))
		return FALSE
	var/list/off = seeding_keepsake_ids(R.keepsakes_off)
	if(on)
		off -= id
	else
		off |= id
	R.keepsakes_off = jointext(off, ",")
	return ledger.save_record(R)

// Hands a player their keepsakes and what they bought with Overtime Credits for this round (see shop.dm) when they
// spawn: keepsakes come in a box, and starting cash goes into their bank account, or into the box if their job has no
// account.
/proc/equip_seeding_picks(var/mob/living/carbon/human/H, var/ckey)
	if(!config.seeding_incentives || !SSseeding || !istype(H) || !ckey)
		return
	var/list/picks = SSseeding.round_picks[ckey]
	var/list/keepsakes = SSseeding.keepsake_paths(ckey)
	var/cash = 0
	if(picks && (SEEDING_PERK_CASH in picks) && !SSseeding.cash_paid[ckey])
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

// Run once the round start antags are set up. The ticker equips only the crew it creates (equipped: key -> mob), so this
// hands keepsakes and cash to the antags who started off the station, like wizards and nuclear operatives. Any other buyer
// who still hasn't had the cash they bought, like a silicon or someone who has left, gets its price back. Buyers in the
// lobby or observing keep it for when they join.
/datum/subsystem/seeding/proc/settle_roundstart_picks(var/list/equipped)
	if(!config.seeding_incentives)
		return
	for(var/mob/living/carbon/human/H in player_list)
		if(H.mind && H.mind.assigned_role == "MODE" && H.ckey && equipped[H.key] != H)
			equip_seeding_picks(H, H.ckey)
	for(var/ckey in round_picks)
		if(cash_paid[ckey] || !has_pick(ckey, SEEDING_PERK_CASH))
			continue
		var/mob/M = get_mob_by_key(ckey)
		if(M && (isnewplayer(M) || isobserver(M)))
			continue
		refund_pick(ckey, SEEDING_PERK_CASH, "Your starting cash couldn't be paid to you this round")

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
