/datum/map_element/ruin/aliens_ruin
	name="Alien Hive"
	file_path = "maps/ruins/xeno/huggernest_ruin.dmm"
	can_rotate = TRUE
	ruin_type = RUIN_TYPE_URBAN|RUIN_TYPE_XENO
	cost = RUIN_COST_HEAVY

// GREY FIELD LABORATORY
// A mothership team studying reanimation on abducted humans. It worked. The staff are now part of
// the study, the surgeon has locked herself in with her work, and the vault is still full of grey tech.
/datum/map_element/ruin/grey_field_lab
	name = "Grey Field Laboratory"
	desc = "A mothership lab that tried to bring dead humans back to life. It worked, and the staff have joined the experiment."
	file_path = "maps/ruins/xeno/grey_field_lab.dmm"
	ruin_type = RUIN_TYPE_XENO
	cost = RUIN_COST_HEAVY

/obj/item/weapon/paper/ruin/grey_lab_log
	name = "research log (auto-translated)"
	info = {"<b>MOTHERSHIP FIELD LABORATORY 9 - REANIMATION STUDY</b><br>
<i>Auto-translated. Accuracy 61%.</i><br><br>
CYCLE 12: Three specimens acquired from nearby human outpost. Specimens complain loudly. Probing commences.<br>
CYCLE 19: Compound GX-4 applied to deceased specimen 3. Specimen 3 is no longer deceased. Specimen 3 is not pleased.<br>
CYCLE 20: Specimen 3 has bitten Laborer Zyx. Laborer Zyx reports he feels "fine".<br>
CYCLE 21: Laborer Zyx does not feel fine.<br>
CYCLE 22: Soldier Qwex reports the sentry is "acting strange". Soldier Qwex is the sentry.<br>
CYCLE 23: Surgeon Vlorp insists the study continues and has sealed herself in the operating room. Vault remains locked. Glory to the Mothership.<br>
CYCLE 24: I am writing this from inside a specimen cage, which I have locked from the inside, which in hindsight"}

/obj/abstract/map/spawner/ruin/common/grey_field_lab
	amount = 2
	to_spawn = list(
		/obj/item/clothing/under/grey/grey_worker,
		/obj/item/clothing/under/grey/grey_scout,
		/obj/item/dictionary/martian,
		/obj/item/weapon/storage/firstaid/regular,
	)

/obj/abstract/map/spawner/ruin/uncommon/grey_field_lab
	to_spawn = list(
		/obj/item/weapon/gun/energy/smalldisintegrator,
		/obj/abstract/spawn_all/ruin_grey_spacesuit,
	)

/obj/abstract/map/spawner/ruin/rare/grey_field_lab
	to_spawn = list(
		/obj/item/weapon/gun/energy/heavydisintegrator,
		/obj/item/clothing/suit/space/rig/grey/researcher,
	)

/obj/abstract/map/spawner/ruin/very_rare/grey_field_lab
	to_spawn = list(
		/obj/item/weapon/gun/energy/advdisintegrator,
		/obj/item/weapon/dnascrambler,
	)

// HUMMING STONES
// Everyone who walked up to the thing in the middle of the ring is still standing there.
// A grey scout, a vox trader and a Soviet cosmonaut, from three different centuries, all facing inwards.
/datum/map_element/ruin/humming_stones
	name = "Humming Stones"
	desc = "A ring of alien pylons around a warm artifact. Visitors from three different centuries are still standing there, turned to stone."
	file_path = "maps/ruins/xeno/humming_stones.dmm"
	ruin_type = RUIN_TYPE_XENO
	cost = RUIN_COST_MEDIUM

/obj/effect/narration/ruin/humming_stones
	shared = TRUE
	msg ="<span class='notice'>The humming climbs to a pitch you feel in your teeth. Every statue in the ring is facing the middle.</span>"

/obj/abstract/map/spawner/ruin/common/humming_stones
	amount = 2
	to_spawn = list(
		/obj/item/device/ano_scanner,
		/obj/item/device/depth_scanner,
		/obj/item/weapon/strangerock,
		/obj/item/weapon/fossil/egg,
	)

/obj/abstract/map/spawner/ruin/uncommon/humming_stones
	to_spawn = list(
		/obj/item/weapon/anobattery,
		/obj/item/weapon/glow_orb,
		/obj/item/weapon/reagent_containers/glass/replenishing/ruin_bowl,
	)

/obj/abstract/map/spawner/ruin/rare/humming_stones
	to_spawn = list(
		/obj/item/weapon/anodevice,
		/obj/item/weapon/robot_spawner/strange/egg,
	)

/obj/abstract/map/spawner/ruin/very_rare/humming_stones
	to_spawn = list(
		/obj/item/clothing/gloves/warping_claws,
	)

// SLIME RANCH
// A xenobiologist ranched slimes for their cores. The red pen's door gave out, the loose slimes got the rancher,
// and nobody has fed the others since. Those pens are still holding. The best cores are still in the freezer out back.
/datum/map_element/ruin/slime_ranch
	name = "Slime Ranch"
	desc = "A ranch that bred slimes for their cores. One pen gave out and its slimes ate the rancher. The rest are still penned, and very hungry."
	file_path = "maps/ruins/xeno/slime_ranch.dmm"
	ruin_type = RUIN_TYPE_XENO|RUIN_TYPE_GENERIC
	cost = RUIN_COST_MEDIUM

/obj/effect/narration/ruin/slime_ranch_entry
	shared = TRUE
	msg = "<span class='notice'>The air in here is warm and smells of sugar and ozone. Somewhere ahead, something wet is throwing itself at the glass.</span>"

/obj/effect/narration/ruin/slime_ranch_remains
	shared = TRUE
	msg = "<span class='warning'>Slimes don't chew. They just hold on until there is nothing left to hold on to.</span>"

/obj/structure/sign/biohazard/slime_ranch
	name = "SLIME RANCH"
	desc = "A hand-painted sign: SLIME RANCH - CORES BOUGHT AND SOLD. Underneath, in a hurry: DO NOT TAP ON THE GLASS."

// The ones that got out. They already know what people taste like.
/mob/living/simple_animal/hostile/slime/slime_ranch_loose
	name = "loose red slime"
	desc = "It got out of its pen, and then it got the rancher. It still looks hungry."
	icon_state = "red baby slime eat"
	icon_living = "red baby slime eat"
	icon_dead = "red baby slime dead"
	colour = "red"

// Still behind the glass. Starving and furious, but they can't break out on their own.
/mob/living/simple_animal/hostile/slime/slime_ranch_penned
	name = "starving slime"
	desc = "Nobody has fed it since the rancher died. It is pressed flat against the glass, watching you."
	environment_smash_flags = 0

/mob/living/simple_animal/hostile/slime/slime_ranch_penned/blue
	icon_state = "blue baby slime eat"
	icon_living = "blue baby slime eat"
	icon_dead = "blue baby slime dead"
	colour = "blue"

/mob/living/simple_animal/hostile/slime/adult/slime_ranch_penned
	name = "starving adult slime"
	desc = "Nobody has fed it since the rancher died. It is big enough to fill the window, and it is watching you."
	environment_smash_flags = 0

/mob/living/simple_animal/hostile/slime/adult/slime_ranch_penned/purple
	icon_state = "purple adult slime eat"
	icon_living = "purple adult slime eat"
	icon_dead = "purple baby slime dead"
	colour = "purple"

/mob/living/simple_animal/hostile/slime/adult/slime_ranch_penned/gold
	name = "starving gold slime"
	desc = "The rancher's prize breeder, alone in the best pen. It has not been fed in a very long time and it knows exactly where the door is."
	icon_state = "gold adult slime eat"
	icon_living = "gold adult slime eat"
	icon_dead = "gold baby slime dead"
	colour = "gold"

// The pens only open for ranch staff.
/obj/machinery/door/window/brigdoor/slime_ranch
	name = "pen door"
	desc = "A heavy sliding pen door. It only opens for ranch staff, and ranch staff are in short supply."
	req_access = list(access_xenobiology)

/obj/structure/windoor_assembly/slime_ranch_broken
	name = "wrecked pen door"
	desc = "All that is left of the red pen's door. The glass is on the floor, and the lock has been dissolved from the inside."
	anchored = TRUE

/obj/effect/decal/remains/human/slime_ranch
	desc = "What the slimes left of the rancher. The bones are clean and faintly sticky."

/obj/effect/decal/remains/slime_ranch_husk
	name = "harvested slime"
	desc = "A slime with its core cut out. It went flat and stayed that way."
	gender = NEUTER
	icon = 'icons/mob/slimes.dmi'
	icon_state = "grey baby slime dead-nocore"

/obj/item/weapon/storage/box/monkeycubes/slime_ranch
	name = "slime feed bag"
	desc = "A sack of monkey cubes, the ranch's slime feed. It is torn open and nearly empty."
	icon = 'icons/obj/food_condiment.dmi'
	icon_state = "flour"
	foldable = null
	items_to_spawn = list(/obj/item/weapon/reagent_containers/food/snacks/monkeycube/wrapped = 2)

// The rancher kept the best cores in here. Anything the map puts on its tile gets loaded into it.
/obj/machinery/smartfridge/extract/slime_ranch
	name = "extract freezer"
	desc = "The ranch's core freezer. Still humming, still keeping the rancher's best extracts cold for nobody."

/obj/machinery/smartfridge/extract/slime_ranch/initialize(mapload)
	. = ..()
	if(mapload) // Once the loot spawners on its tile have spawned theirs
		return INITIALIZE_HINT_LATELOAD

/obj/machinery/smartfridge/extract/slime_ranch/LateInitialize()
	for(var/obj/item/I in loc)
		if(!accept_check(I))
			continue
		I.forceMove(src)
		insert_item(I)
		cached_total += I.w_class
	piles = sortList(piles)

/obj/abstract/spawn_all/slime_ranch_sepia
	to_spawn = list(
		/obj/item/slime_extract/sepia,
		/obj/item/weapon/slimesteroid2,
	)

/obj/abstract/spawn_all/slime_ranch_black
	to_spawn = list(
		/obj/item/slime_extract/black,
		/obj/item/weapon/slimesteroid2,
	)

// A gold extract and the serum to bring it back to life: the rancher's breeding stock, in a jar.
/obj/abstract/spawn_all/slime_ranch_breeder
	to_spawn = list(
		/obj/item/slime_extract/gold,
		/obj/item/weapon/slimeres,
	)

/obj/abstract/map/spawner/ruin/common/slime_ranch
	amount = 2
	to_spawn = list(
		/obj/item/slime_extract/grey,
		/obj/item/slime_extract/grey,
		/obj/item/weapon/storage/box/monkeycubes,
		/obj/item/weapon/slimenutrient,
		/obj/item/weapon/storage/bag/xenobio,
		/obj/item/weapon/slimeparapotion,
	)

// Uncommon and up are mapped onto the extract freezer, which loads them.
/obj/abstract/map/spawner/ruin/uncommon/slime_ranch
	amount = 2
	to_spawn = list(
		/obj/item/slime_extract/orange,
		/obj/item/slime_extract/purple,
		/obj/item/slime_extract/blue,
		/obj/item/slime_extract/metal,
		/obj/item/slime_extract/yellow,
		/obj/item/slime_extract/darkpurple,
		/obj/item/slime_extract/darkblue,
		/obj/item/slime_extract/silver,
		/obj/item/slime_extract/pink,
		/obj/item/slime_extract/green,
		/obj/item/slime_extract/red,
	)

/obj/abstract/map/spawner/ruin/rare/slime_ranch
	to_spawn = list(
		/obj/item/slime_extract/gold,
		/obj/item/slime_extract/bluespace,
		/obj/item/slime_extract/adamantine,
		/obj/item/slime_extract/cerulean,
		/obj/item/slime_extract/pyrite,
		/obj/item/slime_extract/oil,
	)

/obj/abstract/map/spawner/ruin/very_rare/slime_ranch
	to_spawn = list(
		/obj/abstract/spawn_all/slime_ranch_sepia,
		/obj/abstract/spawn_all/slime_ranch_black,
		/obj/abstract/spawn_all/slime_ranch_breeder,
	)

// HIVEBOT ASSEMBLY LINE
// Somebody ordered twelve hivebots. The line built them, then kept going, because nobody ever signed for the delivery.
// The owner welded himself into the control room to wait it out and is still in there. The shipping beacon out back
// has started sending the surplus back to whoever is standing nearby.
/datum/map_element/ruin/hivebot_assembly
	name = "Hivebot Assembly Line"
	desc = "An automated factory still filling an order for twelve hivebots, several thousand units later."
	file_path = "maps/ruins/xeno/hivebot_assembly.dmm"
	ruin_type = RUIN_TYPE_XENO|RUIN_TYPE_LAVA
	cost = RUIN_COST_MEDIUM

/obj/structure/sign/securearea/hivebot_assembly
	name = "FULLY AUTOMATED FACILITY"
	desc = "A sign reading: FULLY AUTOMATED FACILITY. NO STAFF REQUIRED. Someone has scratched out REQUIRED and written PERMITTED."

// The counter above the line. It ticks up whenever the line delivers more units.
/obj/machinery/status_display/hivebot_assembly
	name = "production counter"
	desc = "A status display wired into the line controller. A label is taped under it: ORDER #0001, QTY 12."
	mode = 2
	var/units_ordered = 12
	var/units_produced = 4211

/obj/machinery/status_display/hivebot_assembly/initialize(mapload)
	. = ..()
	update_count()

/obj/machinery/status_display/hivebot_assembly/proc/produced_text()
	if(units_produced < 1000)
		return "[units_produced]"
	return "[round(units_produced / 1000)],[add_zero("[units_produced % 1000]", 3)]"

/obj/machinery/status_display/hivebot_assembly/proc/update_count()
	set_message("UNITS ORDERED: [units_ordered]", "UNITS PRODUCED: [produced_text()]")

// It only listens to the line controller, not to whatever the station is broadcasting.
/obj/machinery/status_display/hivebot_assembly/receive_signal(datum/signal/signal)
	return

/obj/structure/hivebot_assembly
	name = "assembly machinery"
	icon = 'icons/mob/hivebot.dmi'
	anchored = 1
	density = 1

/obj/structure/hivebot_assembly/fabricator
	name = "hivebot fabricator"
	desc = "It bolts hivebots together out of whatever its hopper is fed. It ran out of feedstock a long time ago and started on the warehouse."
	icon_state = "fab_robot"

/obj/structure/hivebot_assembly/controller
	name = "line controller"
	desc = "The brain of the line. Its display reads: ORDER #0001 - AWAITING CUSTOMER SIGNATURE. CONTINUING PRODUCTION. The STOP key has been pressed so many times it has worn through."
	icon_state = "hive_main"

/obj/structure/hivebot_assembly/generator
	name = "factory generator"
	desc = "Still humming along. Whoever built this place built it to outlast them."
	icon_state = "pow_gen"

/obj/structure/hivebot_assembly/uplink
	name = "order uplink"
	desc = "The dish the factory takes its orders through. It has been waiting a long time for someone to cancel one."
	icon_state = "commdish"

// Units that failed quality control. The bin overflowed a long time ago.
/obj/effect/decal/remains/hivebot_assembly_reject
	name = "rejected hivebot"
	desc = "A hivebot chassis with a red tag wired to it: QC FAIL."
	gender = NEUTER
	icon = 'icons/mob/hivebot.dmi'
	icon_state = "basic"
	color = "#8c8c8c"

/obj/effect/decal/remains/hivebot_assembly_reject/initialize(mapload)
	. = ..()
	var/matrix/M = matrix()
	M.Turn(pick(90, 180, 270))
	transform = M

/obj/effect/decal/remains/human/hivebot_assembly
	desc = "The factory's owner, slumped in front of the line controller. One finger bone is still resting on the STOP key."

/obj/structure/closet/crate/bin/hivebot_assembly
	name = "reject bin"
	desc = "QC REJECTS - DO NOT SHIP. It overflowed a long time ago."

/obj/structure/closet/crate/hivebot_assembly_outbound
	name = "outbound crate"
	desc = "Stencilled: ORDER #0001. SPARES FOR UNITS 1-12. It never shipped."

/obj/structure/closet/hivebot_assembly_owner
	name = "owner's locker"
	desc = "Stencilled on the door: MANAGEMENT ONLY."

// Where finished units roll off the line. Anchored so the belt can't carry it off.
/obj/effect/hivebot_assembly_outlet
	name = "line outlet"
	icon = 'icons/mob/screen1.dmi'
	icon_state = "x2"
	invisibility = 101
	anchored = 1

// Walk up to the end of the line and it delivers the next batch onto the outlets. One trigger fires the whole group.
/obj/effect/trap/ruin_ambush/hivebot_assembly
	mob_type = /mob/living/simple_animal/hostile/hivebot
	amount = 3
	msg = "<span class='userdanger'>The line lurches and dings. Three freshly assembled hivebots roll off the end of the belt, still warm from the welder, and turn to face you.</span>"

/obj/effect/trap/ruin_ambush/hivebot_assembly/activate(atom/movable/AM)
	for(var/obj/effect/trap/ruin_ambush/hivebot_assembly/other in ruin_find_in_range(/obj/effect/trap/ruin_ambush/hivebot_assembly, 8, src))
		if(other != src)
			other.activated = 1
			qdel(other)
	var/list/outlets = list()
	for(var/obj/effect/hivebot_assembly_outlet/O in ruin_find_in_range(/obj/effect/hivebot_assembly_outlet, 8, src))
		outlets += get_turf(O)
	if(!outlets.len)
		return ..()
	if(msg)
		to_chat(AM, msg)
	playsound(src, 'sound/machines/ding.ogg', 50, 1)
	var/obj/machinery/status_display/hivebot_assembly/counter = locate() in range(12, src)
	for(var/i = 1 to amount)
		if(!outlets.len)
			break
		var/mob/living/simple_animal/hostile/hivebot/H = new mob_type(pick_n_take(outlets))
		if(counter)
			counter.units_produced++
			H.name = "Unit #[counter.produced_text()]"
	if(counter)
		counter.update_count()

// The outbound shipping beacon. It is supposed to send finished units to the customer.
// The customer stopped accepting them long ago, so now it sends them back to whoever comes close.
// Built on the plain hivebot rather than the event beacon, so it doesn't smoke and announce itself at map load,
// and it only delivers once, when a human walks up to it.
/mob/living/simple_animal/hostile/hivebot/hivebot_assembly_beacon
	name = "outbound shipping beacon"
	desc = "A hivebot teleport beacon labelled OUTBOUND - ORDER #0001. A newer label underneath reads RETURN TO SENDER."
	icon_state = "def_radar-off"
	icon_living = "def_radar-off"
	icon_dead = "def_radar-off"
	health = 200
	maxHealth = 200
	status_flags = UNPACIFIABLE
	anchored = 1
	stop_automated_movement = 1
	var/bot_type = /mob/living/simple_animal/hostile/hivebot/range
	var/bot_amt = 2
	var/delivered = FALSE

// Bolted to the pad. It never chases anyone.
/mob/living/simple_animal/hostile/hivebot/hivebot_assembly_beacon/Goto(var/target, var/delay, var/minimum_distance)
	return

/mob/living/simple_animal/hostile/hivebot/hivebot_assembly_beacon/Life()
	..()
	if(!delivered && stat == CONSCIOUS)
		deliver()

/mob/living/simple_animal/hostile/hivebot/hivebot_assembly_beacon/proc/deliver()
	if(delivered || stat != CONSCIOUS)
		return
	var/customer_found = FALSE
	for(var/mob/living/carbon/human/H in view(4, src))
		if(!H.isDead())
			customer_found = TRUE
			break
	if(!customer_found)
		return
	delivered = TRUE
	icon_state = "def_radar"
	visible_message("<span class='danger'>\The [src] spins up and chimes: RETURNED UNITS INBOUND.</span>")
	playsound(src, 'sound/effects/EMPulse.ogg', 25, 1)
	var/list/spots = list()
	for(var/turf/T in orange(1, src))
		if(T.density)
			continue
		var/blocked = FALSE
		for(var/atom/movable/A in T)
			if(A.density)
				blocked = TRUE
				break
		if(!blocked)
			spots += T
	for(var/i = 1 to bot_amt)
		new bot_type(spots.len ? pick_n_take(spots) : get_turf(src))
	spawn(100)
		if(!gcDestroyed && stat == CONSCIOUS)
			visible_message("<span class='notice'>\The [src] folds itself up and blinks out. Delivery complete.</span>")
			qdel(src)

/obj/abstract/map/spawner/ruin/common/hivebot_assembly
	amount = 2
	to_spawn = list(
		/obj/item/robot_parts/l_arm,
		/obj/item/robot_parts/r_arm,
		/obj/item/robot_parts/l_leg,
		/obj/item/robot_parts/r_leg,
		/obj/item/robot_parts/head,
		/obj/item/weapon/cell/high,
		/obj/item/device/multitool,
		/obj/item/weapon/storage/toolbox/mechanical,
		/obj/item/device/robotanalyzer,
	)

/obj/abstract/map/spawner/ruin/uncommon/hivebot_assembly
	to_spawn = list(
		/obj/item/weapon/cell/super,
		/obj/item/weapon/cell/hyper,
		/obj/item/tool/weldingtool/hugetank,
		/obj/item/weapon/storage/belt/utility/full,
		/obj/item/weapon/stock_parts/manipulator/nano/pico,
		/obj/item/weapon/stock_parts/micro_laser/high/ultra,
	)

/obj/abstract/map/spawner/ruin/rare/hivebot_assembly
	to_spawn = list(
		/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill,
		/obj/item/mecha_parts/mecha_equipment/weapon/energy/laser,
		/obj/item/mecha_parts/mecha_equipment/repair_droid,
		/obj/item/weapon/cell/ultra,
	)

/obj/abstract/map/spawner/ruin/very_rare/hivebot_assembly
	to_spawn = list(
		/obj/item/weapon/aiModule/freeform/core,
		/obj/item/mecha_parts/mecha_equipment/weapon/energy/laser/heavy,
		/obj/item/mecha_parts/mecha_equipment/teleporter,
	)
