/datum/map_element/ruin/abandoned_hut
	file_path = "maps/ruins/jungle/abandoned_hut.dmm"
//	count=4
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/witch
	file_path = "maps/ruins/jungle/alchemistwitch.dmm"
//	count=1
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/bar
	file_path = "maps/ruins/jungle/bar.dmm"
//	count=3
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE|RUIN_TYPE_TROPICAL
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/campfire
	file_path = "maps/ruins/jungle/campfire_s.dmm"
//	count=6
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/campfire_corpse
	file_path = "maps/ruins/jungle/campfire_s_deadguy.dmm"
//	count=6
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/j5a
	file_path = "maps/ruins/jungle/cheater.dmm"
	can_rotate = FALSE
//	count=2
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/crashed_tractor
	file_path = "maps/ruins/jungle/crashed_tractor.dmm"
//	count=3
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/druid
	file_path = "maps/ruins/jungle/druids_shack.dmm"
//	count=1
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/logging
	file_path = "maps/ruins/jungle/logging.dmm"
//	count=3
	ruin_type = RUIN_TYPE_JUNGLE
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/podbaby
	file_path = "maps/ruins/jungle/podbaby.dmm"
//	count=3
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/pond
	file_path = "maps/ruins/jungle/pond.dmm"
	can_rotate = FALSE
//	count=4
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_TROPICAL|RUIN_TYPE_JUNGLE|RUIN_TYPE_WET
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/deadhunter
	file_path = "maps/ruins/jungle/slain_hunter.dmm"
//	count=3
	ruin_type = RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/sunbath
	file_path = "maps/ruins/jungle/sunbath.dmm"
	can_rotate = FALSE
//	count=3
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE|RUIN_TYPE_TROPICAL
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/taxidermy
	file_path = "maps/ruins/jungle/taxi.dmm"
//	count=2
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/drunkard
	file_path = "maps/ruins/jungle/wasted.dmm"
//	count=4
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/zoo
	file_path = "maps/ruins/jungle/zoo.dmm"
	can_rotate = FALSE
//	count=1
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE|RUIN_TYPE_TROPICAL|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

// BEST IN SHOW
// The colony's horticulture fair was judged in this greenhouse. Entry 13, a giant tomato called Big Red, took first prize,
// and then the rest of the killer tomato patch ate the judging panel where it stood. Big Red is still sitting by its tray.
/datum/map_element/ruin/prize_greenhouse
	name = "Best in Show"
	desc = "A colony greenhouse still dressed up for a horticulture fair. The judges never left, and neither did the winner."
	file_path = "maps/ruins/jungle/prize_greenhouse.dmm"
	ruin_type = RUIN_TYPE_JUNGLE|RUIN_TYPE_TROPICAL
	cost = RUIN_COST_MEDIUM

/obj/effect/narration/ruin/prize_greenhouse
	shared = TRUE
	msg = "<span class='notice'>Every tray in here has a numbered entry card. The biggest one, at the far end, has a ribbon pinned to it, and the prizes are still waiting on the tables beside it.</span>"

// A show tray with its entry already grown. It stays exactly as the fair left it until somebody tends to it.
/obj/machinery/portable_atmospherics/hydroponics/prize_greenhouse
	var/start_seed
	var/dormant = TRUE

/obj/machinery/portable_atmospherics/hydroponics/prize_greenhouse/New()
	..()
	prize_greenhouse_plant()

/obj/machinery/portable_atmospherics/hydroponics/prize_greenhouse/spawned_by_map_element(datum/map_element/ME, list/objects)
	..()
	if(!seed)
		prize_greenhouse_plant()

/obj/machinery/portable_atmospherics/hydroponics/prize_greenhouse/proc/prize_greenhouse_plant()
	if(!start_seed || !SSplant)
		return
	var/datum/seed/S = SSplant.seeds[start_seed]
	if(!S)
		return
	seed = S
	dead = 0
	age = S.maturation + 1
	growth_level = S.growth_stages
	lastproduce = age
	harvest = 1
	add_planthealth(S.endurance)
	lastcycle = world.time
	update_icon(TRUE)

/obj/machinery/portable_atmospherics/hydroponics/prize_greenhouse/process()
	if(dormant)
		return
	..()

/obj/machinery/portable_atmospherics/hydroponics/prize_greenhouse/attack_hand(mob/user)
	dormant = FALSE
	return ..()

/obj/machinery/portable_atmospherics/hydroponics/prize_greenhouse/attackby(obj/item/O, mob/user)
	dormant = FALSE
	return ..()

/obj/item/clothing/accessory/ribbon_medal/gold/prize_greenhouse
	name = "first-prize ribbon"
	desc = "A blue ribbon with a gold medal on the end, engraved FIRST PRIZE - BEST IN SHOW. Someone pinned it to the tray with great ceremony."

/obj/item/clothing/accessory/ribbon_medal/silver/prize_greenhouse
	name = "second-prize ribbon"
	desc = "A blue ribbon with a silver medal on the end, engraved SECOND PRIZE. Nobody was left to hand it out."

/obj/item/weapon/storage/bag/clipboard/prize_greenhouse
	name = "judge's clipboard"
	desc = "A judge's scoresheet is clipped to it. Entry 13, Big Red: size 10, colour 10, firmness 10. Temperament has been left blank."

/obj/effect/decal/remains/human/prize_greenhouse
	desc = "What the tomatoes left of a fair judge. There are seeds in the ribcage."

// The ripe ones that dropped off the vines. They go for anyone they can see.
/mob/living/simple_animal/hostile/retaliate/tomato/prize_greenhouse
	name = "killer tomato"
	desc = "A ripe beefsteak tomato with a mouthful of teeth. It has developed a taste for judges."
	hostile = 1

// Entry 13 itself. It sits by its tray looking pleased with its ribbon, until someone hits it or crosses the judges' line.
/mob/living/simple_animal/hostile/retaliate/tomato/prize_greenhouse/big_red
	name = "Big Red"
	desc = "The first-prize tomato, as big as a beanbag chair. Something about the way it is sitting suggests it has eaten recently."
	hostile = 0
	wander = 0
	maxHealth = 80
	health = 80
	melee_damage_lower = 8
	melee_damage_upper = 12

/mob/living/simple_animal/hostile/retaliate/tomato/prize_greenhouse/big_red/New()
	..()
	var/matrix/M = matrix()
	M.Scale(1.6)
	transform = M

/mob/living/simple_animal/hostile/retaliate/tomato/prize_greenhouse/big_red/proc/wake_up()
	hostile = 1
	wander = 1

// The judges' line in front of the prize table. Crossing it shakes the prize vines: the ripe ones drop off and Big Red wakes up.
/obj/effect/trap/ruin_ambush/prize_greenhouse
	mob_type = /mob/living/simple_animal/hostile/retaliate/tomato/prize_greenhouse
	amount = 3
	msg = "<span class='userdanger'>The prize vines shudder as you cross the judges' line. Ripe tomatoes thud to the floor all around you, and every one of them has teeth!</span>"

/obj/effect/trap/ruin_ambush/prize_greenhouse/activate(atom/movable/AM)
	..()
	for(var/obj/effect/trap/ruin_ambush/prize_greenhouse/other in ruin_find_in_range(/obj/effect/trap/ruin_ambush/prize_greenhouse, 8, src))
		if(other != src)
			qdel(other)
	for(var/mob/living/simple_animal/hostile/retaliate/tomato/prize_greenhouse/big_red/red in range(8, src))
		red.wake_up()

// The potting bench by the door.
/obj/abstract/map/spawner/ruin/common/prize_greenhouse
	amount = 3
	to_spawn = list(
		/obj/item/seeds/tomatoseed,
		/obj/item/seeds/pumpkinseed,
		/obj/item/seeds/watermelonseed,
		/obj/item/seeds/cornseed,
		/obj/item/seeds/carrotseed,
		/obj/item/weapon/minihoe,
		/obj/item/weapon/hatchet,
		/obj/item/device/analyzer/plant_analyzer,
		/obj/item/weapon/reagent_containers/glass/bottle/eznutrient,
		/obj/item/weapon/storage/bag/plants,
	)

// The prize table: hampers nobody lived to collect.
/obj/abstract/map/spawner/ruin/uncommon/prize_greenhouse
	amount = 2
	wrap_name = "runner-up's hamper"
	wrap_desc = "A gift-wrapped prize hamper from the fair. The tag says RUNNER-UP."
	to_spawn = list(
		/obj/item/seeds/bluespacetomatoseed,
		/obj/item/seeds/ghostpepperseed,
		/obj/item/seeds/ambrosiadeusseed,
		/obj/item/seeds/glowberryseed,
		/obj/item/seeds/silverpearseed,
		/obj/item/weapon/reagent_containers/glass/bottle/mutagen,
		/obj/item/weapon/reagent_containers/glass/bottle/robustharvest,
		/obj/item/clothing/gloves/botanic_leather,
	)

/obj/abstract/map/spawner/ruin/rare/prize_greenhouse
	wrap_name = "prize hamper"
	wrap_desc = "A gift-wrapped prize hamper from the fair. The tag says FIRST PRIZE, and something has taken a bite out of it."
	to_spawn = list(
		/obj/item/weapon/scythe,
		/obj/item/weapon/storage/bag/plants/portactor,
		/obj/item/weapon/storage/bag/plants/reaper,
		/obj/item/clothing/glasses/hud/hydro,
		/obj/item/seeds/goldappleseed,
		/obj/item/seeds/diamondcarrotseed,
	)

/obj/abstract/map/spawner/ruin/very_rare/prize_greenhouse
	wrap_name = "grand prize hamper"
	wrap_desc = "The fair's grand prize, still in its wrapping. The organisers clearly expected great things from this year's growers."
	to_spawn = list(
		/obj/item/seeds/pomegrenadeseed,
		/obj/item/seeds/bluespacebananaseed,
		/obj/structure/bed/chair/vehicle/mower,
	)

// SHIPWRECK COVE
// A smuggler's boat ran aground here and the crew never got her off the rocks. The captain died sitting against his strongbox,
// and the only one left who knows its combination is his parrot, who has been shouting it at the empty cabin ever since.
/datum/map_element/ruin/shipwreck_cove
	name = "Shipwreck Cove"
	desc = "A smuggler's boat run aground and left to rot. The crew are long dead, but the captain's parrot is still guarding his strongbox."
	file_path = "maps/ruins/jungle/shipwreck_cove.dmm"
	ruin_type = RUIN_TYPE_JUNGLE|RUIN_TYPE_TROPICAL|RUIN_TYPE_WET
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/shipwreck_cove/initialize(list/objects)
	..(objects)
	var/obj/item/weapon/storage/secure/safe/shipwreck_cove/box = locate() in objects
	var/mob/living/simple_animal/parrot/shipwreck_cove/parrot = locate() in objects
	if(box && parrot)
		parrot.learn_code(box.l_code)
		parrot.parrot_perch = box
		if(parrot.loc == box.loc)
			parrot.parrot_state = PARROT_PERCH
			parrot.icon_state = "parrot_sit"

/obj/effect/narration/ruin/shipwreck_cove
	shared = TRUE
	msg = "<span class='notice'>The hull is stove in where she hit the rocks. Somewhere aft, a bird is screeching numbers at nobody.</span>"

// The captain's strongbox. Only he knew the combination, and he said it out loud in front of the parrot once too often.
/obj/item/weapon/storage/secure/safe/shipwreck_cove
	name = "captain's strongbox"
	desc = "An iron-bound sea chest with a five-digit combination lock set into the lid."
	icon_state = "chestsecure"
	icon_opened = "chestsecureopen"
	items_to_spawn = list(
		/obj/item/weapon/coin/gold = 5,
		/obj/item/weapon/coin/silver = 5,
	)

/obj/item/weapon/storage/secure/safe/shipwreck_cove/New()
	..()
	l_code = "[rand(10000, 99999)]"
	l_set = 1
	if(prob(40))
		if(prob(50))
			new /obj/item/weapon/gun/projectile/colt(src)
		else
			new /obj/item/stack/sheet/mineral/gold(src, 5)
	if(prob(12))
		if(prob(50))
			new /obj/item/stack/sheet/mineral/diamond(src, 5)
		else
			new /obj/item/weapon/blunderbuss/flawless(src)
	if(prob(3))
		if(prob(50))
			new /obj/item/weapon/melee/energy/sword/pirate(src)
		else
			new /obj/item/weapon/storage/bag/money/treasure(src)

/obj/item/weapon/storage/secure/safe/shipwreck_cove/Topic(href, href_list)
	..()
	shipwreck_cove_lid()

/obj/item/weapon/storage/secure/safe/shipwreck_cove/emag_act(mob/user)
	..()
	shipwreck_cove_lid()

// The chest sprite has its own open state, so swap to it instead of stacking the safe's door overlays on top.
/obj/item/weapon/storage/secure/safe/shipwreck_cove/proc/shipwreck_cove_lid()
	overlays.len = 0
	icon_state = code_locked ? "chestsecure" : "chestsecureopen"

// The captain's parrot. It has outlived the whole crew and still roosts on the strongbox.
// It squawks the combination every 15 to 25 seconds while someone is in earshot, on top of its usual pirate talk.
/mob/living/simple_animal/parrot/shipwreck_cove
	name = "Doubloon"
	desc = "The captain's parrot, scruffy and sunburnt. It has outlived the whole crew on wild fruit and spite."
	has_headset = 0
	speak = list("Arr!", "Pieces of eight! Pieces of eight!", "Yo ho ho!", "Dead men tell no tales!", "Rocks! ROCKS! BAWWK!", "Where's the rum?", "Shiver me timbers!", "Abandon ship!")
	speak_chance = 10
	melee_damage_lower = 0
	melee_damage_upper = 0
	parrot_damage_upper = 0
	desired_perches = list(/obj/item/weapon/storage/secure/safe/shipwreck_cove)
	// Kept apart from speak, because the parrot's mimicry overwrites speak lines with whatever it hears.
	var/list/code_lines = list()
	var/next_code_squawk = 0

/mob/living/simple_animal/parrot/shipwreck_cove/proc/learn_code(code)
	var/spelled = ""
	for(var/i = 1 to length(code))
		if(i > 1)
			spelled += "-"
		spelled += copytext(code, i, i + 1)
	code_lines = list(
		"Squawk! [spelled]! [spelled]!",
		"Cap'n's box! [spelled]! BAWWK!",
		"[spelled]! Pieces of eight!",
		"Don't tell the crew! [spelled]!",
	)

/mob/living/simple_animal/parrot/shipwreck_cove/handle_automated_speech()
	if(code_lines.len && world.time >= next_code_squawk && !client && !stat)
		for(var/mob/M in get_hearers_in_view(7, src))
			if(M.client)
				next_code_squawk = world.time + rand(15 SECONDS, 25 SECONDS)
				say(pick(code_lines))
				return
	..()

/obj/effect/decal/remains/human/shipwreck_cove_captain
	name = "captain's remains"
	desc = "He died sitting up, his back against the strongbox and a rum bottle by his hand. Whatever is in that box, he meant to keep it."

/obj/effect/decal/remains/human/shipwreck_cove_crew
	desc = "Bones in sun-bleached rags. The crew never got her off the rocks."

// What is left of the mainmast, still standing out of the deck.
/obj/structure/shipwreck_cove_mast
	name = "mainmast"
	desc = "The ship's mainmast, cracked but still standing. A few rags of sail and rigging flap from the yard."
	icon = 'icons/obj/flora/pinetrees.dmi'
	icon_state = "festivus_pole"
	pixel_x = -16
	density = 1
	anchored = 1
	layer = FLY_LAYER
	plane = ABOVE_HUMAN_PLANE

/obj/structure/shipwreck_cove_mast/New()
	..()
	// The pole sprite is grey metal; this colour matrix turns its greys into weathered wood without darkening them.
	color = list(0.47, 0.32, 0.18, 0.47, 0.32, 0.18, 0.47, 0.32, 0.18)

/obj/structure/reagent_dispensers/cauldron/barrel/wood/shipwreck_cove
	name = "rum cask"
	desc = "A cask of the smugglers' cargo. It still sloshes."

/obj/structure/reagent_dispensers/cauldron/barrel/wood/shipwreck_cove/New()
	..()
	reagents.add_reagent(RUM, 200)

/obj/item/weapon/sword/scimitar/shipwreck_cove
	name = "cutlass"
	desc = "A short, heavy sailor's sword, pitted with salt."

// A sea chest that went over the side when she struck. It has settled in the deep water off the stern.
/obj/structure/closet/crate/chest/shipwreck_cove
	name = "sunken sea chest"
	desc = "A barnacled sea chest, half buried in the silt. It went over the side when she struck."

/obj/abstract/spawn_all/shipwreck_cove_diamonds
	to_spawn = list(
		/obj/item/weapon/coin/diamond,
		/obj/item/weapon/coin/diamond,
		/obj/item/weapon/coin/diamond,
	)

// Scattered across the deck where the crew dropped them.
/obj/abstract/map/spawner/ruin/common/shipwreck_cove
	amount = 2
	to_spawn = list(
		/obj/item/weapon/reagent_containers/food/drinks/bottle/rum,
		/obj/item/weapon/coin/gold,
		/obj/item/weapon/coin/silver,
		/obj/item/weapon/sword/sabre,
		/obj/item/weapon/sword/scimitar/shipwreck_cove,
	)

// In the sunken sea chest.
/obj/abstract/map/spawner/ruin/uncommon/shipwreck_cove
	to_spawn = list(
		/obj/item/clothing/suit/pirate,
		/obj/item/weapon/storage/fancy/cigarettes/goldencarp,
		/obj/item/binoculars,
		/obj/item/weapon/gun/projectile/colt,
	)

/obj/abstract/map/spawner/ruin/rare/shipwreck_cove
	to_spawn = list(
		/obj/abstract/spawn_all/shipwreck_cove_diamonds,
		/obj/item/weapon/gun/energy/lasmusket/flawless,
	)
