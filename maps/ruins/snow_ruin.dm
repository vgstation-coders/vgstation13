/datum/map_element/ruin/bearcave
	file_path = "maps/ruins/snow/bearcave.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/buriedbody
	file_path = "maps/ruins/snow/buriedbody.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/bus_stop
	file_path = "maps/ruins/snow/bus_stop.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW|RUIN_TYPE_URBAN
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/cabin
	file_path = "maps/ruins/snow/cabin.dmm"
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/construction_site
	file_path = "maps/ruins/snow/construction_site.dmm"
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/deerfeeder
	file_path = "maps/ruins/snow/deerfeeder.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/frozenpond
	file_path = "maps/ruins/snow/frozenpond.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/geysercluster
	file_path = "maps/ruins/snow/geysercluster.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/greatwhite
	file_path = "maps/ruins/snow/greatwhite.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/grove
	file_path = "maps/ruins/snow/grove.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/guncache
	file_path = "maps/ruins/snow/guncache.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/hotspring
	file_path = "maps/ruins/snow/hotspring.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/huntinggrounds
	file_path = "maps/ruins/snow/huntinggrounds.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/lostsnowmobile
	file_path = "maps/ruins/snow/lostsnowmobile.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/mine_patch
	file_path = "maps/ruins/snow/mine_patch.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/rockysnow
	file_path = "maps/ruins/snow/rockysnow.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/santacabin
	file_path = "maps/ruins/snow/santacabin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/thermalplant
	file_path = "maps/ruins/snow/thermalplant.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/trees
	file_path = "maps/ruins/snow/trees.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/unfrozen_pond
	file_path = "maps/ruins/snow/unfrozen_pond.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/witchsabbath
	file_path = "maps/ruins/snow/witchsabbath.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/wolfcave
	file_path = "maps/ruins/snow/wolfcave.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

// WEATHER STATION KILO
// The observer built one snowman for company. Every morning there were more of them, and they were closer to the window.
// The heater died, the observer nailed themselves into the instrument room, and the snowmen came round to that window to watch.
/datum/map_element/ruin/weather_station
	name = "Weather Station Kilo"
	desc = "A one-person weather station. Every snowman in the yard is facing its windows, and the observer stopped filing reports some time ago."
	file_path = "maps/ruins/snow/weather_station.dmm"
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/weather_station/initialize(list/objects)
	..(objects)
	// A turf's mapped temperature doesn't reach its air, so chill the rooms by hand. The heater has been dead for days.
	for(var/turf/simulated/floor/F in objects)
		var/datum/gas_mixture/air = F.return_air()
		if(air)
			air.temperature = 243

/obj/item/weapon/paper/ruin/weather_station_log
	name = "observation log - Kilo"
	info = {"<b>WEATHER STATION KILO - DAILY OBSERVATION LOG</b><br>
Observer: I. Halvorsen (sole staff)<br><br>
12 DEC. -38C, wind NW 15 knots. Built a snowman in the yard for company. Named him Gordon. Gordon is a good listener.<br>
13 DEC. -41C, calm. Gordon is closer to the window than I left him. Must have been the wind. There was no wind.<br>
15 DEC. -44C, calm. Three snowmen in the yard now. I only built Gordon.<br>
17 DEC. -46C, calm. Five. All facing the station. The heater has started ticking.<br>
18 DEC. Heater died. Not going out there for a new cell. Moved myself and the instruments into the instrument room and nailed the door shut.<br>
19 DEC. Barometer steady. Visibility excellent. They have all come round to this window. Gordon is wearing my hat.<br>
20 DEC. Can barely hold the pen. Seven of them now. I never gave Gordon a face.<br>
21 DEC. <i>(in a different hand)</i> -49C, calm. Observer is asleep. We will keep watch."}

/obj/effect/narration/ruin/weather_station_yard
	msg = "<span class='notice'>Every snowman in the yard is facing the station. There are no footprints in the snow around any of them.</span>"

/obj/effect/narration/ruin/weather_station_window
	shared = TRUE
	msg = "<span class='notice'>The snowmen pressed against the glass are all looking at the same spot. You are standing in it.</span>"

// The observer, frozen in the corner of the instrument room. The hat is outside, on Gordon.
/obj/effect/landmark/corpse/weather_station
	name = "I. Halvorsen"
	corpseuniform = /obj/item/clothing/under/wintercasualwear
	corpsesuit = /obj/item/clothing/suit/storage/wintercoat
	corpseshoes = /obj/item/clothing/shoes/winterboots

/obj/machinery/space_heater/weather_station
	desc = "The station's only heater. Its cell ran flat days ago, and nobody went outside for another one."

/obj/machinery/space_heater/weather_station/initialize(mapload)
	. = ..()
	cell.charge = 0
	update_icon()

/obj/structure/closet/weather_station
	name = "cold weather locker"
	desc = "Stencilled: ONE SET OF COLD WEATHER GEAR PER OBSERVER. DO NOT GO OUTSIDE WITHOUT IT. Someone has scrawled underneath: DO NOT GO OUTSIDE."

/obj/item/weapon/reagent_containers/food/drinks/thermos/weather_station
	name = "observer's thermos"
	desc = "Full of cocoa and still piping hot. The observer was saving it for a special occasion."

/obj/item/weapon/reagent_containers/food/drinks/thermos/weather_station/initialize(mapload)
	. = ..()
	reagents.add_reagent(HOT_COCO, 60)
	reagents.chem_temp = COOKTEMP_READY

// The watchers in the yard. They only look like ordinary snowmen.
/obj/structure/snowman/weather_station
	desc = "It is facing the station, like all of the others. Nobody built this one."
	icon_state = "snowman-full"

/obj/structure/snowman/weather_station/gordon
	name = "Gordon"
	desc = "The first one, pressed right up against the glass. He has a carrot nose and a very familiar hat."

/obj/structure/snowman/weather_station/gordon/initialize(mapload)
	. = ..()
	hat = new /obj/item/clothing/head/ushanka(src)
	overlays += image('icons/mob/head.dmi', hat.icon_state)

// What the watchers turn into once you are inside with them. Unlike the usual snowman, these never needed provoking.
/mob/living/simple_animal/hostile/retaliate/snowman/weather_station
	desc = "It is facing you. You are fairly sure it was facing you before you turned around, too."
	speak = list("Cold day, isn't it?", "Stay a while.", "We only want to look at you.", "It's warmer in here.")
	emote_see = list("stares")
	hostile = 1
	ranged = 0
	retreat_distance = null
	minimum_distance = 1
	health = 50
	maxHealth = 50
	melee_damage_lower = 8
	melee_damage_upper = 12
	attacktext = "hugs"

// Always hostile, so it keeps no grudge list to forget (and never says "Whatever.").
/mob/living/simple_animal/hostile/retaliate/snowman/weather_station/Retaliate()
	return

/mob/living/simple_animal/hostile/retaliate/snowman/weather_station/AttackingTarget()
	..()
	if(iscarbon(target))
		var/mob/living/carbon/C = target
		if(!(M_RESIST_COLD in C.mutations) && C.bodytemperature >= SNOWBALL_MINIMALTEMP)
			C.bodytemperature -= 5
			to_chat(C, "<span class='danger'>\The [src]'s embrace chills you to the bone.</span>")

// The tiles next to the body. Whichever is stepped on first empties the yard: the watchers leave the windows
// and come in behind you, and Gordon is still wearing the observer's hat.
/obj/effect/trap/ruin_ambush/weather_station
	mob_type = /mob/living/simple_animal/hostile/retaliate/snowman/weather_station
	amount = 3
	msg = "<span class='userdanger'>The window is empty. Behind you, something settles with a soft crunch, like fresh snow under a boot.</span>"

/obj/effect/trap/ruin_ambush/weather_station/activate(atom/movable/AM)
	var/obj/item/clothing/head/gordons_hat
	for(var/obj/structure/snowman/weather_station/S in range(10, src))
		if(S.hat && !gordons_hat)
			gordons_hat = S.hat
			S.hat = null
			gordons_hat.forceMove(get_turf(src))
		qdel(S)
	for(var/obj/effect/trap/ruin_ambush/weather_station/T in ruin_find_in_range(/obj/effect/trap/ruin_ambush/weather_station, 2, src))
		if(T != src)
			qdel(T)
	..()
	if(!gordons_hat)
		return
	for(var/mob/living/simple_animal/hostile/retaliate/snowman/weather_station/G in orange(1, get_turf(AM)))
		if(G.hat)
			continue
		G.name = "Gordon"
		G.hat = gordons_hat
		gordons_hat.forceMove(G)
		G.overlays += image('icons/mob/head.dmi', gordons_hat.icon_state)
		break

/obj/abstract/spawn_all/weather_station_furs
	to_spawn = list(
		/obj/item/clothing/suit/russofurcoat,
		/obj/item/clothing/head/russofurhat,
	)

/obj/abstract/map/spawner/ruin/common/weather_station
	amount = 2
	to_spawn = list(
		/obj/item/clothing/suit/storage/wintercoat,
		/obj/item/clothing/shoes/winterboots,
		/obj/item/clothing/gloves/mittens,
		/obj/item/clothing/mask/scarf/blue,
		/obj/item/clothing/ears/earmuffs,
		/obj/item/weapon/thermometer/electronic,
		/obj/item/device/analyzer,
		/obj/item/weapon/reagent_containers/food/drinks/thermos/weather_station,
		/obj/item/weapon/reagent_containers/food/drinks/h_chocolate,
	)

/obj/abstract/map/spawner/ruin/uncommon/weather_station
	to_spawn = list(
		/obj/item/clothing/suit/storage/wintercoat/fur,
		/obj/abstract/spawn_all/weather_station_furs,
		/obj/item/clothing/head/bearpelt/polar,
		/obj/item/clothing/suit/spaceblanket,
	)

/obj/abstract/map/spawner/ruin/rare/weather_station
	to_spawn = list(
		/obj/item/clothing/glasses/hud/thermal,
		/obj/item/clothing/glasses/scanner/night,
	)

/obj/abstract/map/spawner/ruin/very_rare/weather_station
	to_spawn = list(
		/obj/item/weapon/gun/energy/temperature,
	)

// FROZEN MAIL ROUTE
// A postal sled went nose-first into a snow drift. The carrier set off on foot and got four steps, because
// the sled dogs had already chewed through their harness. Nobody is ever going to sign for these parcels.
/datum/map_element/ruin/frozen_mail_route
	name = "Frozen Mail Route"
	desc = "A postal sled wrecked in a snow drift, its parcels strewn across the snow. The sled dogs are still here. So is the carrier, mostly."
	file_path = "maps/ruins/snow/frozen_mail_route.dmm"
	ruin_type = RUIN_TYPE_SNOW
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/frozen_mail_route/initialize(list/objects)
	..(objects)
	// Strap the mail crate back onto the sled. It has already taken in the parcels mapped onto its tile.
	var/obj/machinery/cart/cargo/toboggan/frozen_mail_route/sled = locate() in objects
	var/obj/structure/closet/crate/frozen_mail_route/crate = locate() in objects
	if(sled && crate)
		sled.load(crate)

/obj/effect/narration/ruin/frozen_mail_route
	shared = TRUE
	msg = "<span class='notice'>The carrier got four steps from the sled. One bony hand is still wrapped around the mailbag strap.</span>"

/obj/machinery/cart/cargo/toboggan/frozen_mail_route
	name = "postal sled"
	desc = "An Interplanetary Postal Service toboggan, buried nose-first in a drift. The harness lines have been chewed clean through."

/obj/structure/closet/crate/frozen_mail_route
	name = "first class mail crate"
	desc = "Stencilled: INTERPLANETARY POSTAL SERVICE. NEITHER SNOW NOR RAIN NOR GLOOM OF NIGHT. Someone has scratched underneath: NOR DOGS?"

/obj/structure/window/barricade/snow/frozen_mail_route
	name = "snow drift"
	desc = "A wind-packed bank of snow. Something went into it at speed."

/obj/item/weapon/storage/backpack/messenger/frozen_mail_route
	name = "mailbag"
	desc = "Property of the Interplanetary Postal Service. The canvas is frozen stiff and covered in tooth marks."
	items_to_spawn = list(
		/obj/item/device/destTagger,
		/obj/item/stack/package_wrap,
	)

// Feed them and they might remember who they used to pull for.
/obj/item/weapon/reagent_containers/food/snacks/meat/animal/frozen_mail_route
	name = "frozen dog ration"
	desc = "A slab of sled dog ration, frozen solid. The dogs used to come running for these."

/mob/living/simple_animal/hostile/wolf/frozen_mail_route
	name = "feral sled dog"
	desc = "A sled dog gone wild. A chewed-through harness still hangs off its shoulders."
	// Smaller than a real wolf, and hungrier.
	health = 60
	maxHealth = 60
	melee_damage_lower = 10
	melee_damage_upper = 14

/mob/living/simple_animal/hostile/wolf/pliable/frozen_mail_route
	name = "lead dog"
	desc = "The lead dog. It has not strayed far from the sled, and it keeps looking down the trail as if waiting for someone to call it."

// Undelivered parcels. Every one is wrapped by its spawner, so nobody knows what they got until they open it.
/obj/abstract/map/spawner/ruin/common/frozen_mail_route
	jiggle = 8
	wrap_name = "parcel (to: The Occupant)"
	wrap_desc = "Heavy, dense and faintly sticky. It has been regifted at least four times. You already know what it is."
	to_spawn = list(
		/obj/item/weapon/reagent_containers/food/snacks/sliceable/fruitcake,
	)

/obj/abstract/map/spawner/ruin/common/frozen_mail_route/grimsby
	wrap_name = "parcel (to: Mrs. Grimsby, Cargo Bay)"
	wrap_desc = "Soft and squishy. The return address just says GRANDMA, underlined three times."
	to_spawn = list(
		/obj/item/clothing/suit/jumper/christmas/red,
		/obj/item/clothing/suit/jumper/christmas/blue,
		/obj/item/clothing/suit/jumper/christmas/green,
		/obj/item/clothing/shoes/kneesocks,
		/obj/item/clothing/gloves/mittens,
		/obj/item/clothing/mask/scarf/red,
	)

/obj/abstract/map/spawner/ruin/common/frozen_mail_route/medbay
	wrap_name = "parcel (to: Medbay. PERISHABLE)"
	wrap_desc = "The PERISHABLE stamp has, itself, perished."
	to_spawn = list(
		/obj/item/weapon/storage/firstaid/regular,
		/obj/item/weapon/storage/firstaid/fire,
	)

/obj/abstract/map/spawner/ruin/common/frozen_mail_route/return_to_sender
	wrap_name = "parcel (RETURN TO SENDER)"
	wrap_desc = "Returned to sender, who returned it to sender, who returned it to sender. The original address has been crossed out so many times it is now just a hole."
	to_spawn = list(
		/obj/item/weapon/bikehorn,
		/obj/item/weapon/bikehorn/rubberducky,
	)

/obj/abstract/map/spawner/ruin/uncommon/frozen_mail_route
	jiggle = 8
	wrap_name = "parcel (to: Chief Engineer. URGENT)"
	wrap_desc = "Marked URGENT in three colours of ink. It is four months late."
	to_spawn = list(
		/obj/item/clothing/gloves/yellow,
		/obj/item/weapon/cell/high,
	)

/obj/abstract/map/spawner/ruin/uncommon/frozen_mail_route/christmas
	wrap_name = "parcel (FRAGILE - DO NOT OPEN UNTIL CHRISTMAS)"
	wrap_desc = "FRAGILE is stamped on every side. Something inside rattles, which is probably not a good sign."
	to_spawn = list(
		/obj/item/weapon/winter_gift/regular,
	)

/obj/abstract/map/spawner/ruin/rare/frozen_mail_route
	wrap_name = "parcel (to: Security. CONTENTS: STATIONERY)"
	wrap_desc = "Very heavy for stationery. It goes clunk."
	to_spawn = list(
		/obj/item/weapon/gun/projectile/pistol,
		/obj/item/weapon/gun/energy/laser,
	)

/obj/abstract/map/spawner/ruin/very_rare/frozen_mail_route
	wrap_name = "parcel (CONTENTS: DEFINITELY NOT AN EMAG)"
	wrap_desc = "Addressed to 'a friend' on an asteroid that is not on any chart. The customs form is filled out in crayon and signed NOT THE SYNDICATE."
	to_spawn = list(
		/obj/item/weapon/card/emag,
	)
