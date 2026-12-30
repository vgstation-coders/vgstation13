/datum/map_element/ruin/digsite_ruin
	name="Abandoned Digsite"
	file_path = "maps/ruins/generic/abandoned_digsite_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/amelab
	file_path = "maps/ruins/generic/amelab_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

// Too big for default 99x99 planets.
// /datum/map_element/ruin/assistantslair
// 	file_path = "maps/ruins/generic/assistantslair_ruin.dmm"
// 	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
//  cost = RUIN_COST_HEAVY

/datum/map_element/ruin/asteroid_temple
	file_path = "maps/ruins/generic/asteroid_temple_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/asteroid_temple/initialize(list/objects)
	..(objects)

	var/list/all_spawns = list()
	for(var/obj/effect/landmark/catechizer_spawn/S in objects)
		all_spawns.Add(S)

	var/obj/effect/true_spawn = pick(all_spawns)
	all_spawns.Remove(true_spawn)

	var/obj/item/weapon/melee/morningstar/catechizer/original = new(get_turf(true_spawn))
	qdel(true_spawn)
	for(var/obj/effect/S in all_spawns)
		new /mob/living/simple_animal/hostile/mimic/crate/item(get_turf(S), original) //Make copies
		qdel(S)

/datum/map_element/ruin/mine_bar_ruin
	name = "The Buried Bar"
	desc = "A miner walks into a bar, Dusky says \"Sorry, you're too young to be served\"."
	file_path = "maps/ruins/generic/bar2.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/crash
	file_path = "maps/ruins/generic/crash.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_SNOW|RUIN_TYPE_URBAN|RUIN_TYPE_XENO
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/crashed_pod_ruin
	name="Crashed Pod"
	file_path = "maps/ruins/generic/crashed_pod_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN|RUIN_TYPE_XENO
	cost = RUIN_COST_LIGHT

/datum/map_element/ruin/crashed_tradeship_ruin
	name="Crashed Tradeship"
	file_path = "maps/ruins/generic/crashed_tradeship_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN|RUIN_TYPE_XENO
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/cultbase_ruin
	name = "Cult Base"
	desc = "An evil lurks within these walls."
	file_path = "maps/ruins/generic/cultbase_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/dance_revolution
	name = "Dance Dance Revolution"
	file_path = "maps/ruins/generic/dance_revolution_ruin.dmm"
	var/obj/structure/dance_dance_revolution/machine
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/dance_revolution/initialize(list/objects)
	.=..()
	machine = track_atom(locate(/obj/structure/dance_dance_revolution) in objects)

/datum/map_element/ruin/dance_revolution/process_scoreboard()
	var/list/L = list()

	if(!machine)
		L += "The game has been destroyed!"
	else if(machine.wins || machine.attempts)
		L += "[machine.attempts] attempts have been made in total."
		L += "Of them, [machine.wins] were successful."
		if(machine.winner)
			L += "The first dancer to successfully finish the game was [machine.winner]."
		else
			L += "Nobody was good enough to finish the game."

	return L

/datum/map_element/ruin/fastfoodjoint
	name = "Fast food joint"
	file_path = "maps/ruins/generic/fastfoodjoint_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/fastfoodjoint/initialize(list/objects)
	..(objects)
	for(var/mob/living/simple_animal/hostile/retaliate/cookbot/C in objects)
		C.set_restaurant(objects)

/datum/map_element/ruin/geode_ruin
	name="Geode"
	file_path = "maps/ruins/generic/geode_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/zathura
	file_path = "maps/ruins/generic/house_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/kennel
	file_path = "maps/ruins/generic/kennel.dmm"
	ruin_type = RUIN_TYPE_SNOW|RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/laundromat
	file_path = "maps/ruins/generic/Laundromat_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/laundromat/pre_load()
	load_dungeon(/datum/map_element/dungeon/laundromat_drug_lab,rotation, TRUE)

/datum/map_element/ruin/podstation
	file_path = "maps/ruins/generic/podstation_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/pretty_rad_clubhouse
	file_path = "maps/ruins/generic/pretty_rad_clubhouse_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/prison
	file_path = "maps/ruins/generic/prison_ship_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/prison/pre_load()
	load_dungeon(/datum/map_element/dungeon/prison,rotation, TRUE)

/datum/map_element/ruin/soulblade_sanctum
	file_path = "maps/ruins/generic/soulblade_sanctum_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/spacegym
	file_path = "maps/ruins/generic/spacegym_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN
	cost = RUIN_COST_MEDIUM

/datum/map_element/ruin/spacepond
	file_path = "maps/ruins/generic/spacepond_ruin.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_TROPICAL|RUIN_TYPE_WET
	cost = RUIN_COST_HEAVY

/datum/map_element/ruin/spacepond/pre_load()
	load_dungeon(/datum/map_element/dungeon/wine_cellar,rotation, TRUE)

// ABANDONED SURVEY CAMP
// The survey team brought a warm egg back to their tent. It hatched. The tent is torn open from the
// inside, and the missing surveyor is hanging in a web at the edge of camp with all of his gear.
/datum/map_element/ruin/survey_camp
	name = "Abandoned Survey Camp"
	desc = "A survey team brought a strange egg back to their tent. The tent did not survive it, and neither did they."
	file_path = "maps/ruins/generic/survey_camp.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_JUNGLE
	cost = RUIN_COST_LIGHT

/obj/item/weapon/paper/ruin/survey_report
	name = "survey report (draft)"
	info = {"<b>SITE 4 SURVEY REPORT (DRAFT)</b><br><br>
Soil cores nominal. Atmosphere breathable. Local fauna shy, keeps to the treeline. Recommend outpost placement here.<br><br>
Found a clutch of eggs by the north stake, big as a fist and warm to the touch. Brought one back for the specimen crate. Moller says we shouldn't keep it next to the heater. Moller worries too much.<br><br>
ADDENDUM: The specimen crate is open. From the inside. Moller went out to check the north stake an hour ago, and his radio just sounds like"}

// Corpse landmarks build their body before map var edits apply, so the name has to live on a subtype.
/obj/effect/landmark/corpse/xenoarchaeologist/moller
	name = "Moller"

/obj/abstract/map/spawner/ruin/common/survey_camp
	amount = 2
	to_spawn = list(
		/obj/item/device/camera,
		/obj/item/device/flashlight/lantern,
		/obj/item/weapon/storage/firstaid/regular,
		/obj/item/weapon/pickaxe/shovel,
	)

/obj/abstract/map/spawner/ruin/uncommon/survey_camp
	to_spawn = list(
		/obj/item/device/depth_scanner,
		/obj/item/weapon/pickaxe/excavationdrill,
		/obj/item/clothing/glasses/scanner/meson,
	)

/obj/abstract/map/spawner/ruin/rare/survey_camp
	to_spawn = list(
		/obj/item/clothing/glasses/scanner/night,
		/obj/item/weapon/gun/projectile/shotgun/pump,
	)

/obj/abstract/map/spawner/ruin/very_rare/survey_camp
	to_spawn = list(
		/obj/item/weapon/gun/energy/laser/rifle,
	)

// THE APPRENTICE'S TOWER
// The wizard left his apprentice a list of chores. The apprentice borrowed the master's spellbook to get the sweeping
// done, and the furniture joined in. The master came home and raised a finger to start the lecture; the apprentice
// panicked and turned him to stone, but the master's own spell landed in the same instant. The apprentice is a frog now.
/datum/map_element/ruin/apprentice_tower
	name = "The Apprentice's Tower"
	desc = "A wizard's tower where the chores got out of hand. The brooms are still sweeping, and the master is in no position to stop them."
	file_path = "maps/ruins/generic/apprentice_tower.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_SNOW
	cost = RUIN_COST_HEAVY
	// Mapped objects of these types come alive when the ruin loads.
	var/list/animated_types = list(
		/obj/item/weapon/staff/broom/apprentice_tower,
		/obj/item/weapon/mop/apprentice_tower,
		/obj/structure/bed/chair/wood/normal/apprentice_tower,
		/obj/structure/bed/chair/comfy/brown/apprentice_tower,
		/obj/structure/bookcase/apprentice_tower,
	)

/datum/map_element/ruin/apprentice_tower/initialize(list/objects)
	..(objects)
	// The enchantment still answers to the apprentice, so the furniture leaves the frog alone.
	var/mob/living/simple_animal/complex/frog/apprentice_tower/apprentice = locate() in objects
	for(var/obj/O in objects)
		if(!is_type_in_list(O, animated_types) || !isturf(O.loc))
			continue
		new /mob/living/simple_animal/hostile/mimic/copy/apprentice_tower(O.loc, O, apprentice)

// The animated chores. They stay at their posts instead of wandering off across the planet.
/mob/living/simple_animal/hostile/mimic/copy/apprentice_tower
	wander = 0

/obj/item/weapon/staff/broom/apprentice_tower
	name = "enchanted broom"
	desc = "It has been sweeping the same patch of floor for a very long time, and it does not like being interrupted."

/obj/item/weapon/mop/apprentice_tower
	name = "enchanted mop"
	desc = "Still damp. Still mopping. Nobody ever told it to stop."

/obj/structure/bed/chair/wood/normal/apprentice_tower
	name = "restless chair"
	desc = "Its legs keep shuffling, as if it is waiting for someone to sit down so it can pull itself out from under them."

/obj/structure/bed/chair/comfy/brown/apprentice_tower
	name = "master's armchair"
	desc = "The master's favourite reading chair. It does not like anyone else sitting in it."

/obj/structure/bookcase/apprentice_tower
	name = "bad-tempered bookcase"
	desc = "The books inside are rattling."
	starting_books = list(/obj/item/weapon/book, /obj/item/weapon/book, /obj/item/weapon/book)

// The master's other shelves, which have kept still so far.
/obj/structure/bookcase/apprentice_tower_shelf
	starting_books = list(/obj/item/weapon/book, /obj/item/weapon/book, /obj/item/weapon/book, /obj/item/weapon/book)

// The apprentice, after the master's last spell. Harmless, and very sorry.
/mob/living/simple_animal/complex/frog/apprentice_tower
	name = "\proper the apprentice"
	desc = "A small, damp frog with the guilty look of someone who was only supposed to sweep the floor. It will not meet the statue's eyes."
	melee_damage_lower = 0
	melee_damage_upper = 0
	min_oxy = 0
	max_oxy = 0
	min_tox = 0
	max_tox = 0
	min_co2 = 0
	max_co2 = 0
	min_n2 = 0
	max_n2 = 0
	minbodytemp = 0

// The master, turned to stone at the door by the stonefier mapped under him. The statue keeps his name and desc.
/mob/living/simple_animal/hostile/humanoid/wizard/apprentice_tower
	desc = "Frozen mid-gesture, one finger raised, mouth open on the first word of what was clearly going to be a very long lecture."
	speak_when_spawned = FALSE

/mob/living/simple_animal/hostile/humanoid/wizard/apprentice_tower/initialize(mapload)
	. = ..()
	name = "Master Ambrosius"

// A podium draws above mobs, which would hide the book on it.
/obj/structure/altar/podium/apprentice_tower
	name = "lectern"
	desc = "A reading stand with a pair of guttering candles. The book on it is open to a chapter on animating household objects."
	plane = OBJ_PLANE
	layer = TABLE_LAYER

/obj/item/weapon/spellbook/apprentice_tower
	name = "Master Ambrosius' spellbook"
	desc = "The master's spellbook, left open on the lectern. Every last page has been spent, mostly on brooms."
	uses = 0
	max_uses = 0

/obj/item/weapon/paper/ruin/apprentice_chores
	name = "chore list"
	info = {"<b>CHORES</b> (back by sundown)<br><br>
1. Sweep the tower. <i>delegated!</i><br>
2. Mop the floors. <i>delegated!!</i><br>
3. Dust the bookcase. <i>it's dusting itself now??</i><br>
4. Do NOT touch my spellbook. <i>borrowed. not touched. technically</i><br>
5. Do NOT animate anything.<br>
6. Have the tea ready for when I get home.<br><br>
- Master Ambrosius<br><br>
<i>how do you make them STOP</i>"}

// Old practice scrolls from the master's shelves. None of them ever worked.
/obj/item/apprentice_tower_scroll
	name = "spell scroll"
	desc = "A rolled-up spell scroll in the master's spidery handwriting."
	icon = 'icons/obj/wizard.dmi'
	icon_state = "scroll"
	w_class = W_CLASS_TINY

/obj/item/apprentice_tower_scroll/initialize(mapload)
	. = ..()
	name = "scroll of [pick("Mild Levitation", "Self-Folding Laundry", "Lukewarm Tea", "Finding Socks", "Polite Silence", "Minor Warmth")]"

/obj/item/apprentice_tower_scroll/attack_self(mob/user)
	to_chat(user, "<span class='notice'>You read \the [src] aloud. Nothing happens. You feel a little silly.</span>")

/obj/effect/narration/ruin/apprentice_tower
	msg = "<span class='notice'>A stone wizard stands just inside the door, one finger raised at a frog. Around them, the brooms are still sweeping.</span>"

/obj/abstract/spawn_all/apprentice_tower_robes
	to_spawn = list(
		/obj/item/clothing/suit/wizrobe,
		/obj/item/clothing/head/wizard,
		/obj/item/clothing/shoes/sandal,
	)

/obj/abstract/spawn_all/apprentice_tower_red_robes
	to_spawn = list(
		/obj/item/clothing/suit/wizrobe/red,
		/obj/item/clothing/head/wizard/red,
		/obj/item/clothing/shoes/sandal,
	)

/obj/abstract/map/spawner/ruin/common/apprentice_tower
	amount = 2
	to_spawn = list(
		/obj/abstract/spawn_all/apprentice_tower_robes,
		/obj/abstract/spawn_all/apprentice_tower_red_robes,
		/obj/item/weapon/storage/fancy/candle_box,
		/obj/item/apprentice_tower_scroll,
	)

/obj/abstract/map/spawner/ruin/uncommon/apprentice_tower
	to_spawn = list(
		/obj/item/potion/random,
		/obj/item/potion/healing,
		/obj/item/potion/speed,
		/obj/item/potion/invisibility,
		/obj/item/weapon/teleportation_scroll/apprentice,
	)

/obj/abstract/map/spawner/ruin/rare/apprentice_tower
	to_spawn = list(
		/obj/item/weapon/spellbook/oneuse/fireball,
		/obj/item/weapon/spellbook/oneuse/magicmissle,
		/obj/item/weapon/spellbook/oneuse/forcewall,
		/obj/item/weapon/spellbook/oneuse/knock,
		/obj/item/weapon/spellbook/oneuse/smoke,
		/obj/item/weapon/spellbook/oneuse/blind,
		/obj/item/weapon/spellbook/oneuse/teleport,
	)

/obj/abstract/map/spawner/ruin/very_rare/apprentice_tower
	to_spawn = list(
		/obj/item/weapon/gun/energy/staff/animate,
		/obj/item/weapon/gun/energy/staff/polymorph,
	)

// COLD FEET
// The groom made it as far as the altar, took one look at the back door and ran for it with a packed suitcase.
// He did not get far. The bride is still waiting at the altar, the guests never left their pews, and when
// somebody finally walks up the aisle, they all stand up.
/datum/map_element/ruin/cold_feet_chapel
	name = "Cold Feet"
	desc = "A little chapel where a wedding never finished. The bride is still waiting at the altar, and so are the guests."
	file_path = "maps/ruins/generic/cold_feet_chapel.dmm"
	ruin_type = RUIN_TYPE_GENERIC|RUIN_TYPE_URBAN|RUIN_TYPE_SNOW
	cost = RUIN_COST_MEDIUM

/obj/effect/narration/ruin/cold_feet_chapel
	shared = TRUE
	msg = "<span class='notice'>The guests are still in their pews, every one of them facing the altar, where the bride waits in her dress. The spot beside her is empty.</span>"

/obj/effect/narration/ruin/cold_feet_chapel_groom
	shared = TRUE
	msg = "<span class='notice'>A top hat, then a tie, dropped on the way out of the back door. Somebody left this wedding in a hurry, and with a suitcase. He did not get far.</span>"

// Walking up to the altar wakes the congregation: every dead guest sitting in a pew stands up as a skeleton.
// The bride and groom are not in pews, so they stay where they are.
/obj/effect/trap/cold_feet_chapel
	name = "all rise trigger"

/obj/effect/trap/cold_feet_chapel/activate(atom/movable/AM)
	var/turf/T = get_turf(src)
	// The whole row of triggers only fires once.
	for(var/obj/effect/trap/cold_feet_chapel/other in ruin_find_in_range(/obj/effect/trap/cold_feet_chapel, 8, T))
		if(other != src)
			other.activated = 1
			qdel(other)
	for(var/mob/M in hearers(7, T))
		to_chat(M, "<span class='sinister'>Somewhere behind the altar, a dry voice says, \"All rise.\"</span>")
	var/list/guests = list()
	for(var/obj/structure/bed/chair/wood/pew/P in range(7, T))
		for(var/mob/living/carbon/human/H in P.loc)
			if(H.iscorpse)
				guests |= H
	if(!guests.len)
		return
	for(var/mob/living/carbon/human/guest in guests)
		var/mob/living/simple_animal/hostile/humanoid/skellington/cold_feet_chapel/risen = new(guest.loc)
		risen.name = guest.real_name
		guest.drop_all()
		qdel(guest)
	T.visible_message("<span class='danger'>All along the pews, the wedding guests get to their feet. Their best clothes slide off their bones.</span>")

/mob/living/simple_animal/hostile/humanoid/skellington/cold_feet_chapel
	name = "wedding guest"
	desc = "A skeleton that dressed up for a wedding, once. It would very much like you to take your seat."
	corpse = null
	items_to_drop = list(/obj/effect/decal/remains/human)

// Corpse landmarks build their body before map var edits apply, so every guest's name lives on a subtype.
// corpsegender: 0 is male, 1 is female (corpse.dm undefines its G_MALE/G_FEMALE macros).
/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest
	name = "wedding guest"
	corpsegender = 0
	corpseuniform = list(/obj/item/clothing/under/suit_jacket, /obj/item/clothing/under/suit_jacket/red, /obj/item/clothing/under/lawyer/black, /obj/item/clothing/under/sl_suit)
	corpseshoes = /obj/item/clothing/shoes/laceup
	corpsehelmet = list(/obj/item/clothing/head/bowlerhat, /obj/item/clothing/head/fedora, /obj/item/clothing/head/flatcap)

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/lady
	corpsegender = 1
	corpseuniform = list(/obj/item/clothing/under/dress/dress_green, /obj/item/clothing/under/dress/dress_pink, /obj/item/clothing/under/dress/dress_yellow, /obj/item/clothing/under/sundress)
	corpseshoes = /obj/item/clothing/shoes/white
	corpsehelmet = /obj/item/clothing/head/hairflower

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/lady/pam
	name = "Aunt Pam"

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/lady/rose
	name = "Grandma Rose"
	corpseuniform = list(/obj/item/clothing/under/dress/plaid_purple, /obj/item/clothing/under/dress/plaid_red)

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/lady/henderson
	name = "Mrs. Henderson"

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/henderson
	name = "Mr. Henderson"

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/gary
	name = "Uncle Gary"
	corpseuniform = /obj/item/clothing/under/lawyer/oldman

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/dale
	name = "Cousin Dale"
	corpseuniform = /obj/item/clothing/under/casualhoodie
	corpseshoes = /obj/item/clothing/shoes/black
	corpsehelmet = null

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_guest/rick
	name = "Rick"
	corpseuniform = /obj/item/clothing/under/suit_jacket/really_black
	corpsesuit = /obj/item/clothing/suit/wcoat
	corpsehelmet = null

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_bride
	name = "The Bride"
	corpsegender = 1
	corpseuniform = /obj/item/clothing/under/wedding/bride_white
	corpseshoes = /obj/item/clothing/shoes/white
	corpsehelmet = /obj/item/clothing/head/hairflower

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_groom
	name = "The Groom"
	corpsegender = 0
	corpseuniform = /obj/item/clothing/under/suit_jacket/really_black
	corpseshoes = /obj/item/clothing/shoes/laceup

/obj/effect/landmark/corpse/skellington/cold_feet_chapel_groom/equipCorpse(mob/living/carbon/human/M)
	..()
	// The ring is still in his pocket. Usually he went for the cheap one; the real one has very rare spawner odds.
	if(prob(3))
		M.equip_to_slot_or_del(new /obj/item/cold_feet_chapel_ring(M), slot_l_store)
	else
		M.equip_to_slot_or_del(new /obj/item/cold_feet_chapel_ring/fake(M), slot_l_store)

/obj/item/cold_feet_chapel_ring
	name = "diamond ring"
	desc = "A gold band set with a real diamond. Somebody saved up for a very long time for this."
	icon = 'icons/obj/coins.dmi'
	icon_state = "coin_diamond"
	w_class = W_CLASS_TINY
	w_type = RECYK_METAL
	starting_materials = list(MAT_GOLD = CC_PER_SHEET_GOLD, MAT_DIAMOND = CC_PER_SHEET_DIAMOND)

/obj/item/cold_feet_chapel_ring/fake
	desc = "A gold band set with a diamond. The gold is flaking off, and the diamond is a little too sparkly to be real."
	starting_materials = list(MAT_IRON = 100, MAT_GLASS = 100)

/obj/item/weapon/storage/briefcase/cold_feet_chapel
	name = "packed suitcase"
	desc = "Packed in a hurry, with the honeymoon tags still on the handle. Packed for one."
	items_to_spawn = list(
		/obj/item/clothing/under/shorts/blue,
		/obj/item/clothing/under/casualwear,
		/obj/item/clothing/glasses/sunglasses,
		/obj/item/weapon/spacecash/c10,
	)

/obj/item/weapon/reagent_containers/food/snacks/grown/rose/cold_feet_chapel
	name = "wilted bouquet"
	desc = "The bride's bouquet. The roses dried out a long time ago, but she never put it down."

/obj/structure/popout_cake/cold_feet_chapel
	name = "wedding cake"
	desc = "Five tiers of white icing, gone grey and fuzzy. The little bride on top is still standing. The little groom has fallen off."

/obj/structure/popout_cake/cold_feet_chapel/drop_slice()
	var/obj/item/weapon/reagent_containers/food/snacks/slice = ..()
	slice.name = "slice of wedding cake"
	slice.desc = "It has gone furry, and it smells like a cellar."
	slice.reagents.add_reagent(TOXIN, 5)
	return slice

// The wedding gifts, still wrapped. The tag says who it's from; only opening it says what it is.
/obj/abstract/map/spawner/ruin/common/cold_feet_chapel
	wrap_name = "gift (To the happy couple, from Aunt Pam)"
	wrap_desc = "Wrapped in white paper with a silver bow, under a thick layer of dust."
	to_spawn = list(
		/obj/item/weapon/storage/box/drinkingglasses,
		/obj/item/weapon/storage/box/mugs,
		/obj/item/weapon/bedsheet/plaid,
		/obj/item/weapon/storage/fancy/candle_box,
	)

/obj/abstract/map/spawner/ruin/common/cold_feet_chapel/gary
	wrap_name = "gift (Congratulations! Love, Uncle Gary)"
	to_spawn = list(
		/obj/item/weapon/reagent_containers/food/drinks/bottle/wine,
		/obj/item/weapon/reagent_containers/food/drinks/bottle/champagne,
		/obj/item/weapon/reagent_containers/food/drinks/bottle/cognac,
		/obj/item/weapon/reagent_containers/food/drinks/bottle/whiskey,
	)

/obj/abstract/map/spawner/ruin/common/cold_feet_chapel/hendersons
	wrap_name = "gift (Best wishes, the Hendersons)"
	to_spawn = list(
		/obj/item/device/flashlight/lamp,
		/obj/item/weapon/kitchen/rollingpin,
		/obj/item/weapon/reagent_containers/pan,
		/obj/item/weapon/storage/photo_album,
	)

// Dale's gift is always a dud.
/obj/abstract/map/spawner/ruin/common/cold_feet_chapel/dale
	wrap_name = "gift (from Dale)"
	to_spawn = list(
		/obj/item/clothing/shoes/kneesocks,
		/obj/item/weapon/bikehorn/rubberducky,
		/obj/item/weapon/reagent_containers/food/snacks/sliceable/fruitcake,
		/obj/item/weapon/soap,
	)

/obj/abstract/map/spawner/ruin/uncommon/cold_feet_chapel
	wrap_name = "gift (For the bride, with love from Grandma Rose)"
	wrap_desc = "Wrapped in white paper with a silver bow, under a thick layer of dust."
	to_spawn = list(
		/obj/item/weapon/spacecash/c100,
		/obj/item/device/camera/sepia,
		/obj/item/device/instrument/violin,
		/obj/item/weapon/lighter/zippo,
	)

/obj/abstract/map/spawner/ruin/rare/cold_feet_chapel
	wrap_name = "gift (Sorry about the speech. Rick, your best man)"
	wrap_desc = "Wrapped in white paper with a silver bow, under a thick layer of dust."
	to_spawn = list(
		/obj/item/weapon/spacecash/c1000,
		/obj/item/weapon/gun/projectile/detective,
	)
