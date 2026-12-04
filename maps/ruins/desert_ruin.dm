// TOMB OF THE SACRED CAT
// A pharaoh built this tomb for his cat. The priests are still on duty. A grave robber found the
// hidden treasury and died with his pickaxe against its false wall, one swing short.
/datum/map_element/ruin/sandstone_tomb
	name = "Tomb of the Sacred Cat"
	desc = "A buried tomb raised for a pharaoh's beloved cat. Its priests never stopped guarding it, and one grave robber got very, very close."
	file_path = "maps/ruins/desert/sandstone_tomb.dmm"
	ruin_type = RUIN_TYPE_TROPICAL
	cost = RUIN_COST_HEAVY

/obj/effect/narration/ruin/sandstone_tomb
	msg = "<span class='notice'>Every carving on these walls shows a cat. In every single one of them, the humans are kneeling.</span>"

/obj/effect/trap/ruin_ambush/sandstone_tomb
	mob_type = /mob/living/simple_animal/hostile/humanoid/jackal
	amount = 2
	msg = "<span class='userdanger'>Sand pours from cracks in the ceiling, and something with the head of a jackal claws its way out!</span>"

/obj/structure/sarcophagus/cat
	name = "tiny sarcophagus"
	desc = "A sarcophagus barely two feet long, carved with a sleeping cat. A saucer was left in front of it, a very long time ago."

/mob/living/simple_animal/cat/tomb
	name = "Bastet"
	desc = "A very old, very smug cat. It looks like it has been waiting for you, and it does not approve of how long you took."

/obj/abstract/map/spawner/ruin/common/sandstone_tomb
	amount = 3
	to_spawn = list(
		/obj/item/weapon/coin/gold,
		/obj/item/stack/sheet/mineral/gold,
		/obj/item/weapon/reagent_containers/food/drinks/golden_cup,
	)

/obj/abstract/map/spawner/ruin/uncommon/sandstone_tomb
	to_spawn = list(
		/obj/item/clothing/head/pharaoh,
		/obj/item/weapon/bikehorn/ankhhorn,
		/obj/item/weapon/coin/diamond,
	)

/obj/abstract/map/spawner/ruin/rare/sandstone_tomb
	to_spawn = list(
		/obj/abstract/spawn_all/ruin_pharaoh,
		/obj/item/weapon/rsscimmy,
	)

/obj/abstract/map/spawner/ruin/very_rare/sandstone_tomb
	to_spawn = list(
		/mob/living/simple_animal/cat/tomb,
		/obj/item/clothing/head/kitty/anime/cursed,
	)

// STRANDED CARAVAN
// A "fruit trader" whose tractor broke down in the dunes. The oranges were never the cargo.
// The driver is long dead. His goat is not, and it has eaten most of his paperwork.
/datum/map_element/ruin/stranded_caravan
	name = "Stranded Caravan"
	desc = "A broken-down tractor hauling a suspiciously heavy crate of oranges. The driver did not make it. His goat did."
	file_path = "maps/ruins/desert/stranded_caravan.dmm"
	ruin_type = RUIN_TYPE_TROPICAL
	cost = RUIN_COST_LIGHT

/obj/structure/closet/crate/ruin_oranges
	name = "crate of oranges"
	desc = "Stencilled: ORANGES - PRODUCE OF THE OUTER COLONIES. It is very heavy for a crate of oranges."

/mob/living/simple_animal/hostile/retaliate/goat/caravan
	name = "caravan goat"
	desc = "It has eaten most of a ledger and is looking at you as if you are next."

/obj/abstract/map/spawner/ruin/common/stranded_caravan
	amount = 3
	to_spawn = list(
		/obj/item/weapon/reagent_containers/food/snacks/grown/orange,
	)

/obj/abstract/map/spawner/ruin/uncommon/stranded_caravan
	to_spawn = list(
		/obj/item/weapon/spacecash/c100,
		/obj/item/weapon/storage/fancy/cigarettes,
		/obj/item/weapon/coin/gold,
	)

/obj/abstract/map/spawner/ruin/rare/stranded_caravan
	to_spawn = list(
		/obj/item/weapon/gun/projectile/pistol,
		/obj/item/weapon/gun/projectile/shotgun/doublebarrel/sawnoff,
	)

/obj/abstract/map/spawner/ruin/very_rare/stranded_caravan
	to_spawn = list(
		/obj/item/bluespace_crystal,
		/obj/item/weapon/gun/projectile/deagle/gold,
	)
