/datum/map_element/ruin/ironchef
	file_path = "maps/ruins/urban/ironchef_ruin.dmm"
	ruin_type = RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

// FALLOUT SHELTER
// The overseer kept the door shut long after the surface was safe, until the north wall caved in
// on something radioactive. The residents are still here. The guard welded herself into the armoury with the rifles.
/datum/map_element/ruin/fallout_shelter
	name = "Fallout Shelter"
	desc = "A sealed bunker whose overseer never opened the door. The residents are still inside, and they have not aged well."
	file_path = "maps/ruins/urban/fallout_shelter.dmm"
	ruin_type = RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/obj/item/weapon/paper/ruin/overseer_log
	name = "overseer's log"
	info = {"<b>SHELTER 13 - OVERSEER'S LOG</b><br><br>
Day 1. Door sealed. 22 residents, three years of rations, one very loud generator. Morale good.<br>
Day 210. Surface readings dropping. Kowalski asked to open the door. Request denied. Protocol is protocol.<br>
Day 403. Surface readings safe. Kowalski asked again. I told him the readings could be wrong. He said I just like being in charge. Request denied.<br>
Day 404. The north wall came down. The rock behind it glows at night. Moved everyone south.<br>
Day 450. Half the residents are sick. Peeling skin, no hair. They do not sleep any more. They just stand in the dorms.<br>
Day 461. Petrova welded herself into the armoury with the rifles. Smart woman.<br>
Day 470. Kowalski has been standing outside my door for six hours. I could open the main door now. I think I will finally take his advice."}

/obj/abstract/map/spawner/ruin/common/fallout_shelter
	amount = 2
	to_spawn = list(
		/obj/item/clothing/suit/armor/vest,
		/obj/item/clothing/head/helmet,
		/obj/item/weapon/melee/classic_baton,
		/obj/item/weapon/storage/pill_bottle/radiation,
	)

/obj/abstract/map/spawner/ruin/uncommon/fallout_shelter
	to_spawn = list(
		/obj/item/weapon/gun/energy/laser/retro,
		/obj/item/weapon/shield/riot,
		/obj/abstract/spawn_all/ruin_rad_suit,
	)

/obj/abstract/map/spawner/ruin/rare/fallout_shelter
	to_spawn = list(
		/obj/item/weapon/gun/energy/gun/nuclear,
		/obj/item/clothing/suit/armor/heavy,
	)

/obj/abstract/map/spawner/ruin/very_rare/fallout_shelter
	to_spawn = list(
		/obj/item/weapon/gun/energy/radgun,
		/obj/item/weapon/gun/energy/laser/rifle,
	)

// ROADSIDE FUEL STOP
// A hold-up that went wrong for everyone. The robber shot the clerk, grabbed the till and wrapped
// the getaway car around a fuel pump. He had the office safe's code on him: it was an inside job.
/datum/map_element/ruin/fuel_stop
	name = "Roadside Fuel Stop"
	desc = "A gas station where a hold-up went wrong for everyone involved. The getaway car only got as far as the pumps."
	file_path = "maps/ruins/urban/fuel_stop.dmm"
	ruin_type = RUIN_TYPE_URBAN|RUIN_TYPE_TROPICAL
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/fuel_stop/initialize(list/objects)
	..(objects)
	var/obj/item/weapon/storage/secure/safe/fuel_stop/safe = locate() in objects
	var/obj/item/weapon/paper/ruin/fuel_stop_receipt/receipt = locate() in objects
	if(safe && receipt)
		receipt.info = "A fuel stop receipt for one (1) pack of gum. On the back, in the clerk's handwriting:<br><br><b>[safe.l_code]</b><br><br>Underneath, in someone else's: <i>don't forget your cut, Dale.</i>"
		receipt.update_icon()

/obj/item/weapon/paper/ruin/fuel_stop_receipt
	name = "crumpled receipt"

// A wall safe with a random code and the manager's emergency fund inside.
/obj/item/weapon/storage/secure/safe/fuel_stop
	name = "office safe"
	desc = "The manager's safe. A sticker on the door reads: THE STAFF DO NOT KNOW THE CODE."
	items_to_spawn = list(/obj/item/weapon/spacecash/c100 = 2)

/obj/item/weapon/storage/secure/safe/fuel_stop/initialize(mapload)
	. = ..()
	l_code = "[rand(10000, 99999)]"
	l_set = 1
	if(prob(40))
		new /obj/item/weapon/gun/projectile/shotgun/doublebarrel(src)
	if(prob(12))
		new /obj/item/weapon/spacecash/c1000(src)
	if(prob(3))
		new /obj/item/weapon/gun/projectile/deagle/gold(src)

/obj/abstract/map/spawner/ruin/common/fuel_stop
	amount = 2
	to_spawn = list(
		/obj/item/toy/lotto_ticket/gold_rush,
		/obj/item/toy/lotto_ticket/diamond_hands,
		/obj/item/toy/lotto_ticket/phazon_fortune,
	)

/obj/abstract/map/spawner/ruin/uncommon/fuel_stop
	to_spawn = list(
		/obj/item/weapon/gun/projectile/pistol,
	)

/obj/abstract/map/spawner/ruin/rare/fuel_stop
	to_spawn = list(
		/obj/item/toy/lotto_ticket/supermatter_surprise,
	)

// THE BIG TOP
// A travelling circus whose last show went badly. The human cannonball was fired straight into the tent wall,
// the clowns turned on the ringmaster backstage, and the mime in the ring has not broken character since.
// Step into the ring and the show starts again.
/datum/map_element/ruin/big_top
	name = "The Big Top"
	desc = "A travelling circus tent whose last show went very badly. The clowns are still here, and the show must go on."
	file_path = "maps/ruins/urban/big_top.dmm"
	ruin_type = RUIN_TYPE_URBAN|RUIN_TYPE_GENERIC
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/big_top/initialize(list/objects)
	..(objects)
	// The ringmaster kept his bananium by the stack, not by the sheet.
	var/obj/structure/closet/crate/chest/big_top/trunk = locate() in objects
	if(trunk)
		for(var/obj/item/stack/sheet/mineral/clown/B in trunk)
			B.add(rand(4, 9))
			B.update_icon()

/obj/effect/narration/ruin/big_top
	msg = "<span class='notice'>The bleachers are empty and the popcorn has gone stale. Somewhere in the dark, a bike horn squeaks once.</span>"
	play_sound = 'sound/items/bikehorn.ogg'

// They are not waiting to be hit first.
/mob/living/simple_animal/hostile/retaliate/clown/big_top
	desc = "The greasepaint has run, but the smile has not. The show must go on."
	hostile = 1
	faction = "big_top"
	environment_smash_flags = 0
	speak = list("HONK!", "Step right up!", "Welcome to the show!", "Take your seat!", "Tough crowd!")
	speak_chance = 5
	min_oxy = 0
	max_tox = 0
	max_co2 = 0
	minbodytemp = 0
	maxbodytemp = 1000

/mob/living/simple_animal/hostile/retaliate/clown/big_top/initialize(mapload)
	. = ..()
	name = "[pick("Bonzo", "Giggles", "Pickles", "Sprinkles", "Wobbles", "Mr. Honkers", "Dimples")] the Clown"
	real_name = name

// Stonefied at round start. He would like you to believe it is part of the act.
/mob/living/simple_animal/hostile/retaliate/mime/big_top
	name = "Marcel the Magnificent"
	desc = "Frozen mid-routine, palms pressed flat against a wall that is not there. He has not moved since the last show. He is just staying in character."

/obj/structure/siege_cannon/big_top
	name = "circus cannon"
	desc = "A cannon painted in carnival stripes, still aimed squarely at the tent wall. Somebody was supposed to adjust it before the show."
	icon_state = "clownnon"
	beenClowned = TRUE

/obj/item/clothing/head/hardhat/red/big_top
	name = "human cannonball's helmet"
	desc = "Painted with gold stars and the words THE AMAZING ZOOMO. The front is flattened, in roughly the shape of a tent wall."

/obj/item/clothing/head/that/big_top
	name = "ringmaster's top hat"
	desc = "A tall silk top hat with a crushed crown. There is a clown-sized footprint on it."

/obj/effect/decal/big_top_clownprints
	name = "bloody clown prints"
	desc = "Huge, flapping footprints in old blood. Several pairs of them, all walking away from the body."
	icon = 'icons/effects/fluidtracks.dmi'
	icon_state = "clown2"
	color = "#7a0b0b"
	gender = PLURAL

/obj/structure/closet/crate/chest/big_top
	name = "ringmaster's trunk"
	desc = "A battered steamer trunk plastered with tour stickers. Stencilled on the lid: PROPERTY OF THE RINGMASTER. HANDS OFF, CLOWNS."

// Switched off until the show starts.
/obj/machinery/floodlight/big_top
	name = "spotlight"
	desc = "A big stage spotlight, aimed at the ring. The battery is still good."

/obj/effect/trap/ruin_ambush/big_top
	mob_type = /mob/living/simple_animal/hostile/retaliate/clown/big_top
	amount = 3
	msg = "<span class='userdanger'>The lights come up. HONK.</span>"

/obj/effect/trap/ruin_ambush/big_top/activate(atom/movable/AM)
	..()
	playsound(src, 'sound/items/AirHorn.ogg', 75, 1)
	for(var/obj/machinery/floodlight/big_top/spotlight in range(7, src))
		spotlight.on = 1
		spotlight.set_light(spotlight.brightness_on)
		spotlight.update_icon()
	// One show per audience: every other trigger tile in the ring goes quiet.
	for(var/obj/effect/trap/ruin_ambush/big_top/other in ruin_find_in_range(/obj/effect/trap/ruin_ambush/big_top, 7, src))
		if(other != src)
			other.activated = 1
			qdel(other)

/obj/abstract/spawn_all/big_top_clown_suit
	to_spawn = list(
		/obj/item/clothing/suit/space/clown,
		/obj/item/clothing/head/helmet/space/clown,
	)

// Everything you need to build a H.O.N.K., except the patience.
/obj/abstract/spawn_all/big_top_honk_kit
	to_spawn = list(
		/obj/item/mecha_parts/chassis/honker,
		/obj/item/mecha_parts/part/honker_torso,
		/obj/item/mecha_parts/part/honker_head,
		/obj/item/mecha_parts/part/honker_left_arm,
		/obj/item/mecha_parts/part/honker_right_arm,
		/obj/item/mecha_parts/part/honker_left_leg,
		/obj/item/mecha_parts/part/honker_right_leg,
		/obj/item/weapon/circuitboard/mecha/honker/main,
		/obj/item/weapon/circuitboard/mecha/honker/peripherals,
		/obj/item/weapon/circuitboard/mecha/honker/targeting,
	)

/obj/abstract/map/spawner/ruin/common/big_top
	amount = 3
	to_spawn = list(
		/obj/item/weapon/bikehorn,
		/obj/item/weapon/reagent_containers/food/snacks/pie,
		/obj/item/weapon/reagent_containers/food/snacks/grown/banana,
		/obj/item/clothing/mask/gas/clown_hat,
		/obj/item/clothing/shoes/clown_shoes,
		/obj/item/toy/crayon/rainbow,
		/obj/item/clothing/accessory/waterflower,
		/obj/item/weapon/storage/box/balloons,
	)

/obj/abstract/map/spawner/ruin/uncommon/big_top
	to_spawn = list(
		/obj/item/stack/sheet/mineral/clown,
		/obj/item/cannonball/bananium,
		/obj/item/weapon/coin/clown,
	)

/obj/abstract/map/spawner/ruin/rare/big_top
	to_spawn = list(
		/obj/item/clothing/shoes/clown_shoes/advanced,
		/obj/item/weapon/bikehorn/syndicate,
		/obj/abstract/spawn_all/big_top_clown_suit,
	)

/obj/abstract/map/spawner/ruin/very_rare/big_top
	to_spawn = list(
		/obj/abstract/spawn_all/big_top_honk_kit,
		/obj/item/weapon/gun/banannon,
	)
