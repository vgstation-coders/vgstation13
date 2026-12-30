// GEOTHERMAL TAP
// The crew pushed the heat loop past its limits and a magmaw climbed up the exchanger pipes.
// They nailed the bunk room shut from the inside and waited for an evac that never came.
// The foreman's locker still holds the plant's good gear.
/datum/map_element/ruin/geothermal_tap
	name = "Abandoned Geothermal Tap"
	desc = "A prefab power plant on a lava pool. Something climbed up the heat loop, and the crew barricaded themselves in to wait for an evac that never came."
	file_path = "maps/ruins/lava/geothermal_tap.dmm"
	ruin_type = RUIN_TYPE_LAVA
	cost = RUIN_COST_MEDIUM

/obj/effect/narration/ruin/geothermal_tap
	msg = "<span class='notice'>The barricade was nailed up from the other side. Every scorch mark is on this one.</span>"

/obj/structure/closet/ruin_foreman
	name = "foreman's locker"
	desc = "A battered locker with a hand-painted sign: HANDS OFF. THIS MEANS YOU, DEREK."

/obj/abstract/map/spawner/ruin/common/geothermal_tap
	amount = 2
	to_spawn = list(
		/obj/item/clothing/suit/fire/firefighter,
		/obj/item/clothing/head/hardhat/red,
		/obj/item/clothing/glasses/welding,
		/obj/item/weapon/storage/firstaid/fire,
		/obj/item/weapon/tank/plasma,
	)

/obj/abstract/map/spawner/ruin/uncommon/geothermal_tap
	to_spawn = list(
		/obj/item/clothing/suit/fire/heavy,
		/obj/item/weapon/storage/belt/utility/full,
		/obj/item/clothing/gloves/yellow,
		/obj/item/weapon/cell/super,
	)

/obj/abstract/map/spawner/ruin/rare/geothermal_tap
	to_spawn = list(
		/obj/item/clothing/suit/space/rig/atmos,
		/obj/item/device/rcd/matter/engineering/pre_loaded,
	)

/obj/abstract/map/spawner/ruin/very_rare/geothermal_tap
	to_spawn = list(
		/obj/item/clothing/suit/space/rig/atmos/gold,
	)

// ASHEN SHRINE
// A shrine to a saint of fire. Her worshippers knelt here until they turned to stone, and the ash
// on the floor still remembers how to stand up when someone reaches for her relic.
/datum/map_element/ruin/ashen_shrine
	name = "Ashen Shrine"
	desc = "A sandstone shrine to a saint of fire, ringed by lava. Her faithful are still kneeling, and her relic is still on the altar."
	file_path = "maps/ruins/lava/ashen_shrine.dmm"
	ruin_type = RUIN_TYPE_LAVA
	cost = RUIN_COST_MEDIUM

/obj/effect/narration/ruin/ashen_shrine
	msg = "<span class='notice'>The coals on the altar are still warm. Nobody has tended them in a very long time.</span>"

/obj/effect/trap/ruin_ambush/ashen_shrine
	mob_type = /mob/living/simple_animal/hostile/necro/skeleton
	amount = 3
	msg = "<span class='userdanger'>The ash at your feet stirs, gathers, and stands up. The faithful have come to defend their saint!</span>"

/obj/abstract/map/spawner/ruin/common/ashen_shrine
	amount = 2
	to_spawn = list(
		/obj/item/weapon/kitchen/utensil/knife/large/ritual,
		/obj/item/weapon/coin/gold,
		/obj/item/candle,
		/obj/item/weapon/reagent_containers/food/drinks/golden_cup,
	)

/obj/abstract/map/spawner/ruin/uncommon/ashen_shrine
	to_spawn = list(
		/obj/item/clothing/mask/morphing/goliath,
		/obj/item/asteroid/hivelord_core,
		/obj/item/weapon/glow_orb,
		/obj/item/clothing/suit/fire/heavy,
	)

/obj/abstract/map/spawner/ruin/rare/ashen_shrine
	to_spawn = list(
		/obj/item/weapon/spellbook/oneuse/fireball,
		/obj/item/weapon/gun/projectile/flamethrower/full,
	)

/obj/abstract/map/spawner/ruin/very_rare/ashen_shrine
	to_spawn = list(
		/obj/item/cursed_hand_crown,
	)

// SUNKEN MINING RIG
// A fresh lava flow cut the rail line in half. The crew's haul spilled across the rock, and a
// goldgrub has been eating its way through it ever since. Kill it before it burrows away to get the ore back.
/datum/map_element/ruin/sunken_mining_rig
	name = "Sunken Mining Rig"
	desc = "A mining crawler and its rail line, cut in half by a fresh lava flow. A goldgrub is eating the spilled haul."
	file_path = "maps/ruins/lava/sunken_mining_rig.dmm"
	ruin_type = RUIN_TYPE_LAVA
	cost = RUIN_COST_LIGHT

/obj/abstract/map/spawner/ruin/common/sunken_mining_rig
	amount = 2
	to_spawn = list(
		/obj/item/weapon/storage/bag/ore,
		/obj/item/device/flashlight/lantern,
		/obj/item/weapon/pickaxe/shovel,
		/obj/item/clothing/glasses/scanner/meson,
	)

/obj/abstract/map/spawner/ruin/uncommon/sunken_mining_rig
	to_spawn = list(
		/obj/item/weapon/pickaxe/jackhammer,
		/obj/item/stack/ore/gold,
		/obj/item/stack/ore/uranium,
	)

/obj/abstract/map/spawner/ruin/rare/sunken_mining_rig
	to_spawn = list(
		/obj/item/weapon/gun/energy/kinetic_accelerator,
		/obj/item/weapon/pickaxe/plasmacutter,
		/obj/item/stack/ore/diamond,
	)

/obj/abstract/map/spawner/ruin/very_rare/sunken_mining_rig
	to_spawn = list(
		/obj/item/clothing/suit/space/rig/mining,
		/obj/item/weapon/pickaxe/diamond,
	)

// SYNDICATE DROP POD
// A lone operative's drop pod came down on the wrong planet, on a basalt island in a lava sea. He mined the ground
// in a ring around the crash, sat down against the hull and waited for an extraction that never came.
// The landing welded his gear locker shut. He kept the code to his case where he would not lose it.
/datum/map_element/ruin/syndicate_drop_pod
	name = "Syndicate Drop Pod"
	desc = "A syndicate drop pod that came down on the wrong planet. Its operative mined the ground around the crash and waited for an extraction that never came."
	file_path = "maps/ruins/lava/syndicate_drop_pod.dmm"
	ruin_type = RUIN_TYPE_LAVA
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/syndicate_drop_pod/initialize(list/objects)
	..(objects)
	var/obj/item/weapon/storage/secure/briefcase/syndicate_drop_pod/case = locate() in objects
	if(!case)
		return
	// Whatever the loot spawners left next to the case goes inside it.
	for(var/obj/item/I in get_turf(case))
		if(I != case)
			I.forceMove(case)
	var/obj/item/weapon/card/id/syndicate_drop_pod/id_card = locate() in objects
	if(id_card)
		id_card.desc = "[initial(id_card.desc)] Five digits have been scratched into the back with a knife: <b>[case.l_code]</b>."

/obj/item/weapon/storage/secure/briefcase/syndicate_drop_pod
	name = "operative's case"
	desc = "A blood-red secure case with a five-digit lock. Whoever carried it never let go of it."
	items_to_spawn = list(/obj/item/weapon/spacecash/c100 = 2)

/obj/item/weapon/storage/secure/briefcase/syndicate_drop_pod/initialize(mapload)
	. = ..()
	l_code = "[rand(10000, 99999)]"
	l_set = 1

/obj/item/weapon/card/id/syndicate_drop_pod
	name = "Kestrel's ID Card (Operative)"
	desc = "A syndicate operative's ID card, scorched around the edges."
	icon_state = "syndie"
	registered_name = "Kestrel"
	assignment = "Operative"
	virtual_wallet = 0

// Ordinary landmines, half-buried in the ash so they are hard to spot from a distance.
/obj/effect/mine/syndicate_drop_pod
	name = "landmine"
	desc = "A landmine, half-buried in the ash and armed by hand. Don't step on it."
	alpha = 110

/obj/effect/decal/syndicate_drop_pod_bootprints
	name = "bootprints"
	desc = "The same pair of boots, back and forth, over and over. They never leave this line."
	icon = 'icons/effects/fluidtracks.dmi'
	icon_state = "boots2"
	color = "#8a8a8a"
	gender = PLURAL

/obj/machinery/podcomputer/syndicate_drop_pod
	name = "drop pod console"
	desc = "The target coordinates on the screen are for a station several systems away. The error light has been blinking ever since the pod landed."
	icon_state = "podcomputer_error"
	emagged = TRUE

/obj/item/syndicate_drop_pod_beacon
	name = "extraction beacon"
	desc = "A syndicate extraction beacon. It is still blinking, on a frequency nobody is listening to."
	icon = 'icons/obj/radio.dmi'
	icon_state = "beacon"
	item_state = "signaler"
	w_class = W_CLASS_SMALL

/obj/structure/closet/syndicate/syndicate_drop_pod
	name = "gear locker"
	desc = "The landing buckled the frame, and the heat of re-entry welded the door shut."
	welded = 1

/obj/structure/closet/syndicate/syndicate_drop_pod/initialize(mapload)
	. = ..()
	update_icon()

/obj/effect/narration/ruin/syndicate_drop_pod_minefield
	shared = TRUE
	msg = "<span class='warning'>The ash ahead has been raked flat in a neat circle around the pod. Somebody wanted to hide something in it.</span>"

/obj/effect/narration/ruin/syndicate_drop_pod
	msg = "<span class='notice'>He scratched a mark into the hull for every day he waited. He ran out of hull.</span>"

/obj/abstract/spawn_all/syndicate_drop_pod_rig
	to_spawn = list(
		/obj/item/clothing/suit/space/rig/syndi, // The helmet is built into the suit.
		/obj/item/clothing/shoes/magboots/syndie,
		/obj/item/clothing/mask/gas/syndicate,
		/obj/item/weapon/tank/emergency_oxygen/double,
	)

/obj/abstract/map/spawner/ruin/common/syndicate_drop_pod
	amount = 2
	to_spawn = list(
		/obj/item/weapon/storage/fancy/cigarettes/redsuits,
		/obj/item/clothing/mask/balaclava,
		/obj/item/weapon/reagent_containers/food/snacks/donkpocket/self_heating,
		/obj/item/weapon/reagent_containers/food/snacks/syndicake,
	)

/obj/abstract/map/spawner/ruin/uncommon/syndicate_drop_pod
	to_spawn = list(
		/obj/item/weapon/gun/projectile/pistol,
		/obj/item/ammo_storage/magazine/mc9mm,
	)

/obj/abstract/map/spawner/ruin/rare/syndicate_drop_pod
	to_spawn = list(
		/obj/abstract/spawn_all/syndicate_drop_pod_rig,
	)

/obj/abstract/map/spawner/ruin/very_rare/syndicate_drop_pod
	to_spawn = list(
		/obj/item/weapon/melee/energy/sword,
	)
