/**********************Light************************/

//this item is intended to give the effect of entering the mine, so that light gradually fades
/obj/effect/light_emitter
	name = "Light-emtter"
	anchored = 1
	light_range = 8

/**********************Miner Lockers**************************/

/obj/structure/closet/secure_closet/miner
	name = "miner's equipment"
	icon_state = "miningsec1"
	icon_closed = "miningsec"
	icon_locked = "miningsec1"
	icon_opened = "miningsecopen"
	icon_broken = "miningsecbroken"
	icon_off = "miningsecoff"
	req_access = list(access_mining)

/obj/structure/closet/secure_closet/miner/atoms_to_spawn()
	return list(
		pick(
			/obj/item/weapon/storage/backpack/industrial,
			/obj/item/weapon/storage/backpack/satchel_eng,
		),
		/obj/item/device/radio/headset/headset_mining,
		/obj/item/clothing/under/rank/miner,
		/obj/item/clothing/gloves/black,
		/obj/item/clothing/shoes/black,
		/obj/item/device/mining_scanner,
		/obj/item/weapon/storage/bag/ore,
		/obj/item/device/flashlight/lantern,
		/obj/item/weapon/pickaxe/shovel,
		/obj/item/weapon/pickaxe,
		/obj/item/clothing/glasses/scanner/meson,
		/obj/item/device/gps/mining,
		/obj/item/weapon/storage/belt/mining,
	)

/******************************Lantern*******************************/

/obj/item/device/flashlight/lantern
	name = "lantern"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/flashlights_n_lamps.dmi', "right_hand" = 'icons/mob/in-hand/right/flashlights_n_lamps.dmi')
	icon_state = "lantern"
	item_state = "lantern"
	desc = "A mining lantern."
	brightness_on = 1
	range_on = 6
	light_color = LIGHT_COLOR_TUNGSTEN

//Explicit
/obj/item/device/flashlight/lantern/on
	on = 1

/obj/item/device/flashlight/lantern/on/dim
	name = "dim lantern"
	brightness_on = 0.6
	range_on = 5

/*****************************Pickaxe********************************/

//Dig constants defined in setup.dm

/obj/item/weapon/pickaxe
	name = "pickaxe"
	icon = 'icons/obj/items.dmi'
	icon_state = "pickaxe"
	flags = FPRINT
	siemens_coefficient = 1
	slot_flags = SLOT_BELT
	force = 15.0
	throwforce = 4.0
	item_state = "pickaxe"
	w_class = W_CLASS_LARGE
	sharpness = 0.6
	sharpness_flags = SHARP_TIP
	starting_materials = list(MAT_IRON = CC_PER_SHEET_METAL * 4, MAT_WOOD = CC_PER_SHEET_WOOD * 0.5) // Blacksmithing recipe
	w_type = RECYK_METAL
	toolspeed = 0.4 //moving the delay to an item var so R&D can make improved picks. --NEO
	origin_tech = Tc_MATERIALS + "=1;" + Tc_ENGINEERING + "=1"
	attack_verb = list("hits", "pierces", "slices", "attacks")
	toolsounds = list('sound/weapons/Genhit.ogg')
	slimeadd_message = "You mold the slime extract around the tip of SRCTAG"
	hitsound = "sound/weapons/bloodyslice.ogg"
	slimes_accepted = SLIME_OIL|SLIME_PYRITE
	var/drill_verb = "picking"
	var/diggables = DIG_ROCKS
	var/excavation_amount = 100

/obj/item/weapon/pickaxe/slime_act(primarytype, mob/user)
	switch(primarytype)
		if(SLIME_OIL)
			slimeadd_success_message = "It now has a strangely dense gravitational aura to it"
		if(SLIME_PYRITE)
			slimeadd_success_message = "It shines spectacularly"
	. = ..()

/obj/item/weapon/pickaxe/hammer
	name = "sledgehammer"
	//icon_state = "sledgehammer" Waiting on sprite
	desc = "A mining hammer made of reinforced metal. You feel like smashing your boss in the face with this."
	drill_verb = "hammering"
	hitsound = "sound/weapons/toolbox.ogg"

/obj/item/weapon/pickaxe/silver
	name = "silver pickaxe"
	icon_state = "spickaxe"
	item_state = "spickaxe"
	toolspeed = 0.3
	origin_tech = Tc_MATERIALS + "=3"
	desc = "This makes no metallurgic sense."
	starting_materials = list(MAT_SILVER = CC_PER_SHEET_SILVER * 4, MAT_WOOD = CC_PER_SHEET_WOOD * 0.5)

/obj/item/weapon/pickaxe/jackhammer
	name = "sonic jackhammer"
	icon_state = "jackhammer"
	item_state = "jackhammer"
	toolspeed = 0.2 //faster than drill, but cannot dig
	origin_tech = Tc_MATERIALS + "=3;" + Tc_POWERSTORAGE + "=2;" + Tc_ENGINEERING + "=2"
	desc = "Cracks rocks with sonic blasts, perfect for killing cave lizards."
	drill_verb = "hammering"

/obj/item/weapon/pickaxe/jackhammer/combat
	name = "impact hammer"
	hitsound = "sound/weapons/tablehitslow.ogg"
	force = 30.0
	sharpness = 0
	sharpness_flags = null
	toolspeed = 0.4 //not really for digging
	desc = "Re-purposed mining equipment, built to kill."
	attack_verb = list("hits", "hammers", "impacts", "attacks")

/obj/item/weapon/pickaxe/jackhammer/combat/afterattack(atom/A as mob|obj|turf|area, mob/user as mob, proximity)
	user.delayNextAttack(25)

/obj/item/weapon/pickaxe/gold
	name = "golden pickaxe"
	icon_state = "gpickaxe"
	item_state = "gpickaxe"
	toolspeed = 0.2
	origin_tech = Tc_MATERIALS + "=4"
	desc = "This makes no metallurgic sense."
	starting_materials = list(MAT_GOLD = CC_PER_SHEET_GOLD * 4, MAT_WOOD = CC_PER_SHEET_WOOD * 0.5)

/obj/item/weapon/pickaxe/plasmacutter
	name = "plasma cutter"
	icon_state = "plasmacutter"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/guns.dmi', "right_hand" = 'icons/mob/in-hand/right/guns.dmi')
	item_state = "plasmacutter"
	w_class = W_CLASS_MEDIUM //it is smaller than the pickaxe
	damtype = "fire"
	heat_production = 27000
	source_temperature = TEMPERATURE_PLASMA
	toolspeed = 0.15 //Can slice though normal walls, all girders, or be used in reinforced wall deconstruction/ light thermite on fire
	sharpness = 1.0
	sharpness_flags = SHARP_BLADE | HOT_EDGE | INSULATED_EDGE
	origin_tech = Tc_MATERIALS + "=4;" + Tc_PLASMATECH + "=3;" + Tc_ENGINEERING + "=3"
	desc = "A rock cutter that uses bursts of hot plasma."
	diggables = DIG_ROCKS | DIG_WALLS
	drill_verb = "cutting"
	toolsounds = list('sound/items/Welder.ogg')
	hitsound = "sound/weapons/welderattack.ogg"

/obj/item/weapon/pickaxe/plasmacutter/accelerator
	name = "advanced plasma cutter"
	icon_state = "advplasmacutter"
	item_state = "advplasmacutter"
	desc = "A rock cutter that's powerful enough to cut through rocks and xenos with ease. Ingeniously, it's powered by putting solid plasma directly into it - even plasma ore, for those miners on the go."
	toolspeed = 0.05
	diggables = DIG_ROCKS | DIG_SOIL | DIG_WALLS | DIG_RWALLS
	var/safety = FALSE // sometimes you just wanna hit rocks, not shoot them
	var/max_ammo = 15
	var/current_ammo = 15

/obj/item/weapon/pickaxe/plasmacutter/accelerator/attack_self(mob/user)
	safety = !safety
	to_chat(user, "<span class ='notice'>You toggle \the [src]'s safety [safety ? "on" : "off"].</span>")

/obj/item/weapon/pickaxe/plasmacutter/accelerator/afterattack(var/atom/A, var/mob/living/user, var/proximity_flag, var/click_parameters)
	if (!user.dexterity_check() || isMoMMI(user) || istype(user, /mob/living/carbon/monkey/diona))
		to_chat(user, "<span class='warning'>You don't have the dexterity to do this!</span>")
		return
	if(proximity_flag)
		return
	if(user.is_pacified(VIOLENCE_SILENT,A,src))
		return
	if(safety)
		to_chat(user, "<span class='warning'>The safety's on!</span>")
		playsound(src, 'sound/weapons/empty.ogg', 100, 1)
		return
	if(current_ammo >0)
		current_ammo--
		generic_projectile_fire(A, src, /obj/item/projectile/kinetic/cutter, 'sound/weapons/Taser.ogg', user)
		user.delayNextAttack(4)
		update_icon()
	else
		src.visible_message("*click click*")
		playsound(src, 'sound/weapons/empty.ogg', 100, 1)

/obj/item/weapon/pickaxe/plasmacutter/accelerator/attackby(atom/target, mob/user, proximity_flag)
	if(proximity_flag && istype(target, /obj/item/stack/ore/plasma))
		var/obj/item/stack/ore/plasma/A = target
		if(!(current_ammo < max_ammo))
			to_chat(user, "<span class='notice'>\The [src] is already loaded.</span>")
			return
		to_chat(user, "<span class='notice'>You start smelting \the [target] with \the [src]'s built in energy converter.</span>")
		while(current_ammo < max_ammo)
			if(!A || A.amount == 0)
				break
			if(do_after(user, src, 5, 5))
				if(!(current_ammo < max_ammo))
					return
				if(!A || !A.use(1))
					break
				current_ammo += 1
				playsound(usr, 'sound/items/lighter1.ogg', 100, 1)
				update_icon()
			else
				to_chat(user, "<span class='notice'>You stop loading \the [src].</span>")
				return
		to_chat(user, "<span class='notice'>You finish loading \the [src].</span>")

	if(proximity_flag && istype(target, /obj/item/stack/sheet/mineral/plasma))
		var/obj/item/stack/sheet/mineral/plasma/A = target
		if(current_ammo < max_ammo)
			var/loading_ammo = min(max_ammo - current_ammo, A.amount)
			A.use(loading_ammo)
			current_ammo += loading_ammo
			to_chat(user, "<span class='notice'>You load \the [src].</span>")
			playsound(usr, 'sound/items/lighter1.ogg', 100, 1)
			update_icon()
			return
		else
			to_chat(user, "<span class='notice'>\The [src] is already loaded.</span>")
			return
	..()

/obj/item/weapon/pickaxe/plasmacutter/accelerator/examine(mob/user)
	..()
	to_chat(user, "<span class='info'>It has [current_ammo] round\s remaining. The safety is [safety ? "on" : "off"].</span>")

/obj/item/weapon/pickaxe/plasmacutter/accelerator/update_icon()
	..()
	switch(15 * current_ammo / max_ammo) //magic to convert arbitary amounts of max ammo into the 15 scale!
		if(0)
			icon_state = initial(icon_state) + "0"
		if(1 to 3)
			icon_state = initial(icon_state) + "20"
		if(4 to 6)
			icon_state = initial(icon_state) + "40"
		if(7 to 9)
			icon_state = initial(icon_state) + "60"
		if(10 to 12)
			icon_state = initial(icon_state) + "80"
		if(13 to 15)
			icon_state = initial(icon_state)

/obj/item/weapon/pickaxe/diamond
	name = "diamond pickaxe"
	icon_state = "dpickaxe"
	item_state = "dpickaxe"
	toolspeed = 0.1
	sharpness = 1.2
	origin_tech = Tc_MATERIALS + "=6;" + Tc_ENGINEERING + "=4"
	desc = "A pickaxe with a diamond coated pick head, this is just like minecraft."
	starting_materials = list(MAT_IRON = CC_PER_SHEET_METAL * 3.9, MAT_DIAMOND = CC_PER_SHEET_DIAMOND * 0.1, MAT_WOOD = CC_PER_SHEET_WOOD * 0.5) // Letting miners recycle their diamond pickaxes into 4 diamond sheets would be a tad bit much, so let's make it mostly iron with diamond bits

/obj/item/weapon/pickaxe/drill
	name = "mining drill" // Can dig sand as well!
	icon_state = "handdrill"
	item_state = "jackhammer"
	toolspeed = 0.3
	origin_tech = Tc_MATERIALS + "=2;" + Tc_POWERSTORAGE + "=3;" + Tc_ENGINEERING + "=2"
	desc = "Yours is the drill that will pierce through the rock walls."
	starting_materials = list(MAT_IRON = 6000, MAT_GLASS = 1000)
	drill_verb = "drilling"
	hitsound = 'sound/weapons/circsawhit.ogg'
	diggables = DIG_ROCKS | DIG_SOIL //drills are multipurpose

/obj/item/weapon/pickaxe/drill/diamond //When people ask about the badass leader of the mining tools, they are talking about ME!
	name = "diamond mining drill"
	icon_state = "diamonddrill"
	item_state = "jackhammer"
	toolspeed = 0.05 //Digs through walls, girders, and can dig up sand
	origin_tech = Tc_MATERIALS + "=6;" + Tc_POWERSTORAGE + "=4;" + Tc_ENGINEERING + "=5"
	desc = "Yours is the drill that will pierce the heavens!"

	diggables = DIG_ROCKS | DIG_SOIL | DIG_WALLS | DIG_RWALLS

/obj/item/weapon/pickaxe/drill/borg
	name = "cyborg mining drill"
	icon_state = "diamonddrill"
	item_state = "jackhammer"
	toolspeed = 0.15
	desc = ""

/*****************************Shovel********************************/

/obj/item/weapon/pickaxe/shovel
	name = "shovel"
	desc = "A large tool for digging and moving dirt."
	icon_state = "shovel"
	force = 8.0
	throwforce = 4.0
	item_state = "shovel"
	w_class = W_CLASS_MEDIUM
	sharpness = 0.5
	sharpness_flags = SHARP_BLADE
	w_type = RECYK_MISC
	origin_tech = Tc_MATERIALS + "=1;" + Tc_ENGINEERING + "=1"
	attack_verb = list("bashes", "bludgeons", "thrashes", "whacks")
	hitsound = "trayhit"
	toolspeed = 0.4
	diggables = DIG_SOIL //soil only

/obj/item/weapon/pickaxe/shovel/attack(var/mob/living/M, var/mob/user)
	var/obj/item/I
	if(user.zone_sel.selecting == "l_hand")
		I = M.get_held_item_by_index(GRASP_LEFT_HAND)
	else if(user.zone_sel.selecting == "r_hand")
		I = M.get_held_item_by_index(GRASP_RIGHT_HAND)
	if(I && istype(I,src.type) && user.a_intent == I_HELP)
		playsound(get_turf(user), "trayhit", 50, 1)
		visible_message("<span class='notice'>[user] high shovels [M].</span>", "<span class='notice'>You high shovel [M].</span>")
	else
		..()

/obj/item/weapon/pickaxe/shovel/spade
	name = "spade"
	desc = "A small tool for digging and moving dirt."
	icon_state = "spade"
	item_state = "spade"
	force = 5.0
	sharpness = 0.8
	throwforce = 7.0
	w_class = W_CLASS_SMALL
	starting_materials = list(MAT_IRON = 65)
	toolspeed = 0.6 //slower than the large shovel


/**********************Mining car (Crate like thing, not the rail car)**************************/

/obj/structure/closet/crate/miningcar
	desc = "A mining car. This one doesn't work on rails, but has to be dragged."
	name = "Mining car (not for rails)"
	icon = 'icons/obj/storage/storage.dmi'
	icon_state = "miningcar"
	density = 1
	icon_opened = "miningcaropen"
	icon_closed = "miningcar"

/**********************Jaunter**********************/

/obj/item/device/wormhole_jaunter
	name = "wormhole jaunter"
	desc = "A single use device harnessing outdated wormhole technology, Nanotrasen has since turned its eyes to blue space for more accurate teleportation. The wormholes it creates are unpleasant to travel through, to say the least."
	icon = 'icons/obj/items.dmi'
	icon_state = "Jaunter"
	item_state = "electronic"
	throwforce = 0
	w_class = W_CLASS_SMALL
	throw_speed = 3
	throw_range = 5
	origin_tech = Tc_BLUESPACE + "=2"

/obj/item/device/wormhole_jaunter/attack_self(mob/user as mob)
	var/turf/device_turf = get_turf(user)
	if(!device_turf || device_turf.z == map.zCentcomm || device_turf.z > map.zLevels.len)
		to_chat(user, "<span class='notice'>You're having difficulties getting [src] to work.</span>")
		return
	else
		user.visible_message("<span class='notice'>[user] activates [src]!</span>")
		var/list/L = new()

		for(var/obj/item/beacon/B in beacons)
			var/turf/T = get_turf(B)

			if (!isnull(T))
				if (T.z == map.zMainStation)
					L.Add(B)

		if(!L.len)
			to_chat(user, "<span class='notice'>[src] failed to create a wormhole.</span>")
			return
		var/chosen_beacon = pick(L)
		var/obj/effect/portal/jaunt_tunnel/J = new /obj/effect/portal/jaunt_tunnel(get_turf(src))
		J.target = chosen_beacon
		try_move_adjacent(J)
		playsound(src,'sound/effects/sparks4.ogg', 50, 1)
		qdel(src) //Single-use

/obj/effect/portal/jaunt_tunnel
	name = "jaunt tunnel"
	icon = 'icons/effects/effects.dmi'
	icon_state = "bhole3"
	desc = "A stable hole in the universe made by a wormhole jaunter. Turbulent doesn't even begin to describe how rough passage through one of these is, but at least it will always get you somewhere near a beacon."

/*/obj/effect/portal/wormhole/jaunt_tunnel/teleport(atom/movable/M)
	if(istype(M, /obj/effect))
		return
	if(istype(M, /atom/movable))
		do_teleport(M, target, 6) */

/obj/effect/portal/jaunt_tunnel/teleport(atom/movable/M as mob|obj)
	if(istype(M, /obj/effect))
		return
	if(!(istype(M, /atom/movable)))
		return
	if(!(target))
		qdel(src)

	//For safety. May be unnecessary.
	var/T = target
	if(!(isturf(T)))
		T = get_turf(target)

	if(prob(1)) //Honk
		T = (locate(rand(5, world.maxx - 10), rand(5, world.maxy - 10),3))

	do_teleport(M, T, 6)

	if(isliving(M))
		var/mob/living/L = M
		L.Knockdown(3)
		L.Stun(3)
		if(ishuman(L))
			shake_camera(L, 20, 1)
			spawn(20)
				if(L)
					L.visible_message("<span class='danger'>[L] vomits from travelling through \the [src]!</span>")
					L.nutrition = max(L.nutrition-20,0)
					L.adjustToxLoss(-3)
					var/turf/V = get_turf(L) //V for Vomit
					V.add_vomit_floor(L)
					playsound(V, 'sound/effects/splat.ogg', 50, 1)
					return
	return

/**********************Resonator**********************/

/obj/item/weapon/resonator
	name = "resonator"
	icon = 'icons/obj/items.dmi'
	icon_state = "resonator"
	item_state = "resonator"
	desc = "A handheld device that creates small fields of energy that resonate until they detonate, crushing rock. It can also be activated without a target to create a field at the user's location, to act as a delayed time trap. It's more effective in a vaccuum."
	w_class = W_CLASS_MEDIUM
	force = 10
	throwforce = 10
	var/cooldown = 0

/obj/item/weapon/resonator/proc/CreateResonance(var/target, var/creator)
	if(cooldown <= 0)
		playsound(src,'sound/effects/stealthoff.ogg',50,1)
		var/obj/effect/resonance/R = new /obj/effect/resonance(get_turf(target))
		R.creator = creator
		cooldown = 1
		spawn(20)
			cooldown = 0

/obj/item/weapon/resonator/attack_self(mob/user as mob)
	CreateResonance(src, user)
	..()

/obj/item/weapon/resonator/afterattack(atom/target, mob/user, proximity_flag)
	if(target in user.contents)
		return
	if(proximity_flag)
		CreateResonance(target, user)

/obj/effect/resonance
	name = "resonance field"
	desc = "A resonating field that significantly damages anything inside of it when the field eventually ruptures."
	icon_state = "shield1"
	plane = ABOVE_HUMAN_PLANE
	mouse_opacity = 1
	var/resonance_damage = 30
	var/creator = null

/obj/effect/resonance/New()
	..()
	var/turf/proj_turf = get_turf(src)
	if(!istype(proj_turf))
		return
	if(istype(proj_turf, /turf/unsimulated/mineral))
		var/turf/unsimulated/mineral/M = proj_turf
		playsound(src, 'sound/effects/sparks4.ogg',50,1)
		if(M.mining_difficulty < MINE_DIFFICULTY_DENSE)
			M.GetDrilled()
		spawn(5)
			qdel(src)
	else
		var/datum/gas_mixture/environment = proj_turf.return_air()
		var/pressure = environment.return_pressure()
		if(pressure < 50)
			name = "strong resonance field"
			resonance_damage = 60
		spawn(50)
			playsound(src,'sound/effects/sparks4.ogg',50,1)
			if(creator)
				for(var/mob/living/L in src.loc)
					add_logs(creator, L, "used a resonator field on", object = "resonator")
					to_chat(L, "<span class='danger'>\The [src] ruptured with you in it!</span>")
					L.adjustBruteLoss(resonance_damage)
			else
				for(var/mob/living/L in src.loc)
					to_chat(L, "<span class='danger'>\The [src] ruptured with you in it!</span>")
					L.adjustBruteLoss(resonance_damage)
			qdel(src)

/**********************Facehugger toy**********************/

/obj/item/clothing/mask/facehugger/toy
	desc = "A toy often used to play pranks on other miners by putting it in their beds. It takes a bit to recharge after latching onto something."
	throwforce = 0
	sterile = 1
	//tint = 3 //Makes it feel more authentic when it latches on
	real = FALSE

/**********************Mining drone cube**********************/

/obj/item/weapon/mining_drone_cube
	name = "mining drone cube"
	desc = "Compressed mining drone, ready for deployment. Just unwrap the cube!"
	icon = 'icons/obj/aibots.dmi'
	icon_state = "minedronecube"

/obj/item/weapon/mining_drone_cube/attack_self(mob/user)

	user.visible_message("<span class='warning'>\The [src] suddenly expands into a fully functional mining drone!</span>", \
	"<span class='warning'>You carefully unwrap \the [src] and it suddenly expands into a fully functional mining drone!</span>")
	new /mob/living/simple_animal/hostile/mining_drone(get_turf(src))
	qdel(src)

/**********************Mining drone**********************/

/mob/living/simple_animal/hostile/mining_drone
	name = "nanotrasen minebot"
	desc = "A small robot used to support miners, can be set to search and collect loose ore, or to help fend off wildlife."
	icon = 'icons/obj/aibots.dmi'
	icon_state = "mining_drone"
	icon_living = "mining_drone"
	status_flags = CANSTUN|CANKNOCKDOWN|CANPUSH
	mouse_opacity = 1
	faction = "neutral"
	a_intent = I_HURT
	min_oxy = 0
	max_oxy = 0
	min_tox = 0
	max_tox = 0
	min_co2 = 0
	max_co2 = 0
	min_n2 = 0
	max_n2 = 0
	minbodytemp = 0
	wander = 0
	idle_vision_range = 5
	move_to_delay = 10
	retreat_distance = 1
	minimum_distance = 2
	health = 100
	maxHealth = 100
	melee_damage_lower = 15
	melee_damage_upper = 15
	environment_smash_flags = 0
	attacktext = "drills"
	attack_sound = 'sound/weapons/circsawhit.ogg'
	ranged = TRUE
	ranged_message = "shoots"
	ranged_cooldown_cap = 3
	projectiletype = /obj/item/projectile/beam
	projectilesound = 'sound/weapons/Laser.ogg'
	wanted_objects = list(/obj/item/stack/ore)
	meat_type = null
	mob_property_flags = MOB_ROBOTIC
	can_take_pai = TRUE
	pAImovement_delay = 2
	var/list/datum/action/pai_shell/pai_actions
	var/image/eye_overlay

/mob/living/simple_animal/hostile/mining_drone/attackby(obj/item/I as obj, mob/user as mob)
	if(iswelder(I))
		var/obj/item/tool/weldingtool/W = I
		if(W.welding && !stat)
			if(is_legacy_engaged())
				to_chat(user, "<span class='warning'>\The [src] is moving around too much to repair!</span>")
				return
			if(maxHealth == health)
				to_chat(user, "<span class='notice'>\The [src] is at full integrity.</span>")
			else
				health += 10
				user.visible_message("<span class='notice'>[user] repairs some of the armor on \the [src].</span>", \
				"<span class='notice'>You repair some of the armor on \the [src].</span>")
			return
	if(istype(I, /obj/item/device/mining_scanner))
		to_chat(user, "<span class='notice'>You instruct \the [src] to drop any collected ore.</span>")
		DropOre()
		return

	..()

/mob/living/simple_animal/hostile/mining_drone/death(var/gibbed = FALSE)
	if(integratedpai)
		eject_integratedpai_if_present()
	..(TRUE)
	visible_message("<span class='danger'>\The [src] blows apart!</span>")
	new /obj/effect/decal/remains/robot(src.loc)
	DropOre()
	qdel(src)

/mob/living/simple_animal/hostile/mining_drone/Destroy()
	if(integratedpai)
		var/obj/item/device/paicard/P = integratedpai
		if(!eject_integratedpai_if_present())
			// No turf to eject to (host destroyed in nullspace). Delete the card
			// and clean the slot so the dying host leaves no dangling reference.
			clear_pai_slot()
			qdel(P)
	return ..()

/mob/living/simple_animal/hostile/mining_drone/proc/clear_pai_slot()
	clear_pai_actions()
	integratedpai = null
	verbs -= /atom/movable/proc/remove_pai
	QDEL_NULL(pAImove_delayer)
	projectiletype = /obj/item/projectile/beam
	target = null
	walk(src, 0)
	resume_ai_after_pai()
	update_eye_overlay()

/// A slotted pAI drives the drone, so its behavior tree stays off until the
/// pAI leaves.
/mob/living/simple_animal/hostile/mining_drone/ai_is_parked()
	return integratedpai || ..()

/// Hands the drone back to its behavior tree once the pAI is gone.
/mob/living/simple_animal/hostile/mining_drone/proc/resume_ai_after_pai()
	if(ai_controller && !client)
		ai_controller.resume_ai()

/mob/living/simple_animal/hostile/mining_drone/New()
	..()
	SetCollectBehavior()

/mob/living/simple_animal/hostile/mining_drone/get_pai_insert_delay()
	return 3 SECONDS

/mob/living/simple_animal/hostile/mining_drone/can_insert_pai(obj/item/device/paicard/P, mob/user)
	if(client || ckey || mind)
		to_chat(user, "<span class='notice'>\The [src] is already being controlled by someone else.</span>")
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/mining_drone/install_pai(obj/item/device/paicard/P)
	. = ..()
	walk(src, 0)
	stop_chase()
	target = null
	// The pAI drives the drone from here on: park the behavior tree, which
	// also stops its walker and drops its target.
	if(integratedpai && ai_controller)
		ai_controller.set_ai_status(AI_STATUS_OFF)
	// The old mind-transfer possession swapped the laser for the mining
	// kinetic projectile. Keep that ability in the slotted-pAI control model.
	projectiletype = /obj/item/projectile/kinetic
	clear_pai_actions()
	if(P?.pai)
		pai_actions = list(
			new /datum/action/pai_shell/toggle_mode(null, src),
			new /datum/action/pai_shell/unload(null, src),
			new /datum/action/pai_shell/disconnect(null, src),
		)
		for(var/datum/action/A in pai_actions)
			A.Grant(P.pai)
	update_eye_overlay()

/mob/living/simple_animal/hostile/mining_drone/proc/update_eye_overlay()
	var/state
	if(integratedpai)
		state = "mining_drone_eye_pai"
	else if(search_objects == MINING_DRONE_MODE_COLLECT)
		state = "mining_drone_eye"
	else
		state = "mining_drone_offense_eye"
	if(eye_overlay && eye_overlay.icon_state == state && eye_overlay.dir == dir)
		return
	if(eye_overlay)
		overlays -= eye_overlay
		eye_overlay = null
	eye_overlay = image('icons/obj/aibots.dmi', state, MOB_LAYER + 0.1)
	eye_overlay.dir = dir
	overlays += eye_overlay

/mob/living/simple_animal/hostile/mining_drone/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	. = ..()
	if(eye_overlay && eye_overlay.dir != dir)
		// Overlay appearances are snapshotted when added; re-add the eye so the
		// rendered pupil turns with the chassis instead of keeping its old dir.
		overlays -= eye_overlay
		eye_overlay.dir = dir
		overlays += eye_overlay

/mob/living/simple_animal/hostile/mining_drone/proc/clear_pai_actions()
	if(!pai_actions)
		return
	for(var/datum/action/pai_shell/A in pai_actions)
		if(A.owner)
			A.Remove(A.owner)
		qdel(A)
	pai_actions = null

/mob/living/simple_animal/hostile/mining_drone/eject_integratedpai_if_present()
	var/obj/item/device/paicard/P = ..()
	if(P)
		clear_pai_actions()
		projectiletype = /obj/item/projectile/beam
		target = null
		walk(src, 0)
		resume_ai_after_pai()
	update_eye_overlay()
	return P

/mob/living/simple_animal/hostile/mining_drone/on_pai_card_destroyed(obj/item/device/paicard/P)
	clear_pai_actions()
	. = ..()
	update_eye_overlay()
	projectiletype = /obj/item/projectile/beam
	target = null
	walk(src, 0)
	resume_ai_after_pai()

/mob/living/simple_animal/hostile/mining_drone/on_pai_death(obj/item/device/paicard/P)
	if(integratedpai != P)
		return
	if(!eject_integratedpai_if_present())
		clear_pai_slot()
		P.pai = null
		qdel(P)

/mob/living/simple_animal/hostile/mining_drone/state_controls_pai(obj/item/device/paicard/P)
	..()
	if(P.pai)
		to_chat(P.pai, "<span class='notice'><b>Remote link established with \the [src].</b> Movement keys drive the minebot. The minebot controls can switch between ore collection and combat, unload stored ore, or disconnect; clicking the minebot toggles its mode and clicking ore collects it.</span>")

/mob/living/simple_animal/hostile/mining_drone/attack_integrated_pai(mob/living/silicon/pai/user)
	ToggleModes(user)

/mob/living/simple_animal/hostile/mining_drone/on_integrated_pai_click(mob/living/silicon/pai/user, var/atom/A)
	if(istype(A, /obj/item/stack/ore) && A.Adjacent(src))
		CollectOre()
		return
	if(ismob(A) && A != src)
		if(src.attack_delayer.blocked())
			return
		if(!src.CanAttack(A))
			return
		if(src.Adjacent(A))
			// Same path a client-driven drone used: UnarmedAttack applies the
			// normal click delay and calls attack_animal.
			src.UnarmedAttack(A, TRUE)
			add_attacklogs(user, A, "melee attacked")
		else if(src.ranged && src.ranged_cooldown <= 0)
			// The slotted pAI can use the old possessed-drone capability: fire
			// the mining kinetic projectile at a distant target. Keep the target
			// only around the call: the AI is paused while linked, so a stale
			// target would block welder repairs and pin a deleted mob.
			src.delayNextAttack(1 SECONDS)
			src.target = A
			add_attacklogs(user, A, "shot")
			src.OpenFire(A)
			src.target = null
		return
	if(istype(A, /turf/unsimulated/mineral) && src.ranged && src.ranged_cooldown <= 0)
		// Rock walls are mined by the kinetic projectile. OpenFire() runs the
		// hostile friendly-fire check, which refuses turfs, so fire directly.
		add_attacklogs(user, A, "shot at")
		generic_projectile_fire(A, src, projectiletype, projectilesound, src)
		src.ranged_cooldown = src.ranged_cooldown_cap
		return
	..()

/mob/living/simple_animal/hostile/mining_drone/pAImove(mob/living/user, dir)
	if(stat)
		return FALSE
	if(!..())
		return FALSE
	if(!isturf(loc))
		return FALSE
	// Mirror the player-mob gates in /client/Move (mob_movement.dm): a drone
	// that cannot move, is grabbed/locked, or has nothing to push off in zero-g
	// must not step under pAI input either.
	if(!canmove)
		return FALSE
	if(locked_to || pulledby)
		return FALSE
	if(grabbed_by && grabbed_by.len)
		return FALSE
	var/turf/T = loc
	if(istype(T) && !T.has_gravity(src) && !Process_Spacemove(0))
		return FALSE
	return step(src, dir)

/mob/living/simple_animal/hostile/mining_drone/attack_hand(mob/living/carbon/human/M)
	if(M.a_intent == I_HELP)
		ToggleModes(M)
		return
	..()

/mob/living/simple_animal/hostile/mining_drone/proc/ToggleModes(mob/user)
	switch(search_objects)
		if(MINING_DRONE_MODE_OFFENSE)
			SetCollectBehavior()
			if(user != src)
				to_chat(user, "<span class='info'>\The [src] will now search and store loose ore.</span>")
		if(MINING_DRONE_MODE_COLLECT)
			SetOffenseBehavior()
			if(user != src)
				to_chat(user, "<span class='info'>\The [src] will now attack hostile wildlife.</span>")

/mob/living/simple_animal/hostile/mining_drone/proc/SetCollectBehavior()
	stop_automated_movement_when_pulled = TRUE
	idle_vision_range = 9
	search_objects = MINING_DRONE_MODE_COLLECT
	wander = TRUE
	ranged = FALSE
	minimum_distance = 1
	retreat_distance = null
	icon_state = "mining_drone"
	reset_mode_target()
	if(client)
		to_chat(src, "<span class='info' style=\"font-family:Courier\">Ore collection mode active.</span>")
	update_eye_overlay()

/mob/living/simple_animal/hostile/mining_drone/proc/SetOffenseBehavior()
	stop_automated_movement_when_pulled = FALSE
	idle_vision_range = 5
	search_objects = MINING_DRONE_MODE_OFFENSE
	wander = FALSE
	ranged = TRUE
	retreat_distance = 1
	minimum_distance = 2
	icon_state = "mining_drone_offense"
	reset_mode_target()
	if(client)
		to_chat(src, "<span class='info' style=\"font-family:Courier\">Combat mode active.</span>")
	update_eye_overlay()

/// Drop the blackboard target when the mode changes so a drone does not keep
/// chasing an ore pile after switching to combat (or a mob after switching to
/// ore collection).
/mob/living/simple_animal/hostile/mining_drone/proc/reset_mode_target()
	if(ai_controller)
		ai_controller.clear_blackboard_key(BB_TARGET)
		ai_controller.cancel_current_plan()

/mob/living/simple_animal/hostile/mining_drone/proc/is_collecting()
	return search_objects >= 2

/mob/living/simple_animal/hostile/mining_drone/AttackingTarget()
	if(istype(target, /obj/item/stack/ore))
		CollectOre()
		// The ore is now inside the drone; drop the stale blackboard target so
		// the tree looks for the next pile instead of re-attacking this one.
		if(ai_controller)
			ai_controller.clear_blackboard_key(BB_TARGET)
		return
	..()

/mob/living/simple_animal/hostile/mining_drone/proc/CollectOre()
	var/obj/item/stack/ore/O
	for(O in src.loc)
		O.forceMove(src)
	for(var/dir in alldirs)
		var/turf/T = get_step(src,dir)
		for(O in T)
			O.forceMove(src)
	return

/mob/living/simple_animal/hostile/mining_drone/proc/DropOre()
	if(!contents.len)
		return
	for(var/obj/item/stack/ore/O in contents)
		contents -= O
		O.forceMove(src.loc)
	if(client)
		to_chat(src, "<span class='info' style=\"font-family:Courier\">Unloading collected ore.</span>")
	return

/mob/living/simple_animal/hostile/mining_drone/adjustBruteLoss()
	var/restore_mode = search_objects
	if(search_objects)
		SetOffenseBehavior()
	..()
	// The hostile damage path looks for a target, but the AI is parked while a
	// pAI is slotted; leaving that target behind blocks welder repairs and pins
	// a deleted attacker. Keep the drone idle and put its mode back.
	if(integratedpai)
		search_objects = restore_mode
		target = null
		if(ai_controller)
			ai_controller.clear_blackboard_key(BB_TARGET)

/mob/living/simple_animal/hostile/mining_drone/LoseAggro()
	stop_automated_movement = 0
	vision_range = idle_vision_range

/mob/living/simple_animal/hostile/mining_drone/Login()
	..()
	to_chat(src, "<b>You are a minebot. Click on yourself to toggle between modes.</b>")

/mob/living/simple_animal/hostile/mining_drone/attack_animal(mob/living/simple_animal/M)
	if(client && M == src)
		ToggleModes(M)
	else
		return ..()

/mob/living/simple_animal/hostile/mining_drone/UnarmedAttack(atom/A)
	. = ..()
	if(client && search_objects == MINING_DRONE_MODE_COLLECT && (istype(A, /obj/item/stack/ore) || isturf(A)) && !attack_delayer.blocked())
		delayNextAttack(8)
		CollectOre()

/mob/living/simple_animal/hostile/mining_drone/verb/UnloadOre()
	set category = "Minebot"
	set name = "Unload Ore"

	DropOre()

/mob/living/simple_animal/hostile/mining_drone/use_hostile_tree()
	return ..(bt_mining_drone_tree())

/// Mode-specific gate: the drone's search_objects/ranged flags are toggled at
/// runtime, so the tree picks the collect or the combat branch on every tick.
/datum/bt_node/decorator/mining_drone_collect
/datum/bt_node/decorator/mining_drone_collect/check_condition(datum/ai_controller/controller)
	var/mob/living/simple_animal/hostile/mining_drone/drone = controller.pawn
	return istype(drone, /mob/living/simple_animal/hostile/mining_drone) && drone.is_collecting()

/proc/bt_mining_drone_tree()
	return bt_with_target_finder(
		list(
			// Collect mode: scoop up loose ore, wander when there is none nearby.
			list(
				BT_DESC_TYPE = /datum/bt_node/decorator/mining_drone_collect,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/composite/selector,
						BT_DESC_CHILDREN = list(
							bt_hostile_combat_branch(),
							bt_idle_tree(),
						),
					),
				),
			),
			// Combat mode: keep the laser/melee behavior.
			bt_ranged_combat_branch(retreat_distance = 1),
		),
		// One finder for both modes: the drone's search_objects decides whether
		// the enemies source looks for ore or for mobs.
		bt_target_finder(),
	)

/**********************Lazarus Injector**********************/

/obj/item/weapon/lazarus_injector
	name = "lazarus injector"
	desc = "An injector containing a cocktail of rejuvenating chemicals, this device can seemingly raise animals from the dead and make them friendly to the user (but retains previous nature aside from that). Unfortunately, the process is useless on higher lifeforms and incredibly costly, so these were stored away until an executive thought they'd be great motivation for some of their employees."
	icon = 'icons/obj/syringe.dmi'
	icon_state = "lazarus_hypo"
	item_state = "hypo"
	throwforce = 0
	w_class = W_CLASS_SMALL
	throw_speed = 3
	throw_range = 5
	starting_materials = list(MAT_IRON = 200)
	w_type = RECYK_ELECTRONIC
	var/loaded = 1
	var/refreshes_drops = FALSE

/obj/item/weapon/lazarus_injector/update_icon()
	..()
	icon_state = loaded ? "lazarus_hypo" : "lazarus_empty"
	w_type = loaded ? RECYK_ELECTRONIC : RECYK_METAL

/obj/item/weapon/lazarus_injector/afterattack(atom/target, mob/user, proximity_flag)
	if(!loaded || !proximity_flag)
		return
	var/mob/living/L
	if(isliving(target))
		L = target
	else if(istype(target,/obj/item/weapon/holder))
		var/obj/item/weapon/holder/hol = target
		L = hol.stored_mob
	else
		to_chat(user, "<span class='warning'>\The [src] is only effective on living things.</span>")
		return
	if(istype(L, /mob/living/simple_animal))
		var/mob/living/simple_animal/M = L
		if(M.mob_property_flags & MOB_NO_LAZ)
			to_chat(user, "<span class='warning'>\The [src] is incapable of reviving \the [M].</span>")
			return
		if(M.stat == DEAD)

			M.faction = "lazarus \ref[user]"
			M.revive(refreshbutcher = refreshes_drops)
			if(istype(M, /mob/living/simple_animal/hostile))
				var/mob/living/simple_animal/hostile/H = M
				H.friends += makeweakref(user)

				log_attack("[key_name(user)] has revived hostile mob [H] with a lazarus injector.")
				H.attack_log += "\[[time_stamp()]\] Revived by <b>[key_name(user)]</b> with a lazarus injector."
				user.attack_log += "\[[time_stamp()]\] Revived hostile mob <b>[H]</b> with a lazarus injector."
				msg_admin_attack("[key_name(user)] has revived hostile mob [H] with a lazarus injector. (<A HREF='?_src_=holder;adminplayerobservecoodjump=1;X=[user.x];Y=[user.y];Z=[user.z]'>JMP</a>)")

			loaded = 0
			user.visible_message("<span class='warning'>[user] injects [M] with \the [src], reviving it.</span>", \
			"<span class='notice'>You inject [M] with \the [src], reviving it.</span>")
			playsound(src,'sound/effects/refill.ogg',50,1)
			update_icon()
		else
			to_chat(user, "<span class='warning'>\The [src] is only effective on the dead.</span>")
	else
		to_chat(user, "<span class='warning'>\The [src] is only effective on lesser beings.</span>")

/obj/item/weapon/lazarus_injector/examine(mob/user)
	..()
	if(!loaded)
		to_chat(user, "<span class='info'>\The [src] is empty.</span>")

/obj/item/weapon/lazarus_injector/advanced
	name = "advanced lazarus injector"
	desc = "A lazarus injector further enhanced with a nanomachine solution. Allows for the complete regeneration of lesser beings."
	icon_state = "adv_lazarus_hypo"
	refreshes_drops = TRUE

/obj/item/weapon/lazarus_injector/advanced/update_icon()
	..()
	if(loaded)
		icon_state = "adv_lazarus_hypo"
	else
		icon_state = "adv_lazarus_empty"

/*********************Mob Capsule*************************/

/obj/item/device/mobcapsule
	name = "lazarus capsule"
	desc = "It allows you to store and deploy lazarus-injected creatures easier."
	icon = 'icons/obj/mobcap.dmi'
	icon_state = "mobcap0"
	item_state = "capsule"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/newsprites_lefthand.dmi', "right_hand" = 'icons/mob/in-hand/right/newsprites_righthand.dmi')
	throwforce = 00
	throw_speed = 4
	throw_range = 20
	force = 0
	var/storage_capacity = 1
	var/mob/living/capsuleowner = null
	var/tripped = 0
	var/colorindex = 0
	var/mob/contained_mob

/obj/item/device/mobcapsule/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/weapon/pen))
		if(user != capsuleowner)
			to_chat(user, "<span class='warning'>\The [src] briefly flashes an error.</span>")
			return 0
		spawn()
			var/mname = sanitize(input("Choose a name for your friend.", "Name your friend", contained_mob.name) as text|null)
			if(mname)
				contained_mob.name = mname
				to_chat(user, "<span class='notice'>Renaming successful, say hello to [contained_mob]!</span>")
				name = "lazarus capsule - [mname]"
	..()

/obj/item/device/mobcapsule/throw_impact(atom/A, speed, mob/user)
	if(!..() && !tripped)
		if(contained_mob)
			dump_contents(user)
			tripped = 1
		else
			take_contents(user)
			tripped = 1

/obj/item/device/mobcapsule/proc/insert(var/atom/movable/AM, mob/user)
	if(contained_mob)
		return -1

	if(istype(AM, /mob/living))
		var/mob/living/L = AM
		if(L.locked_to)
			return 0
		if(L.client)
			L.client.perspective = EYE_PERSPECTIVE
			L.client.eye = src
	else if(!istype(AM, /obj/item) && !istype(AM, /obj/effect/dummy/chameleon))
		return 0
	else if(AM.density || AM.anchored)
		return 0
	// A caged controller mob must not keep planning: the movement ticker would
	// otherwise step it out of the capsule. Park every tree pawn, not only
	// hostiles (farm animals and complex animals use the same adapters).
	if(istype(AM, /mob/living))
		var/mob/living/captured = AM
		if(istype(captured, /mob/living/simple_animal/hostile))
			var/mob/living/simple_animal/hostile/hostile_captured = captured
			hostile_captured.LoseTarget()
		if(captured.ai_controller)
			captured.ai_controller.set_ai_status(AI_STATUS_OFF)
	AM.forceMove(src)
	contained_mob = AM
	name = "lazarus capsule - [AM.name]"
	return 1

/obj/item/device/mobcapsule/pickup(mob/user)
	tripped = 0
	capsuleowner = user

/obj/item/device/mobcapsule/proc/dump_contents(mob/user)
	/*
	//Cham Projector Exception
	for(var/obj/effect/dummy/chameleon/AD in src)
		AD.forceMove(src.loc)

	for(var/obj/O in src)
		O.forceMove(src.loc)

	for(var/mob/M in src)
		M.forceMove(src.loc)
		if(M.client)
			M.client.eye = M.client.mob
			M.client.perspective = MOB_PERSPECTIVE
*/
	if(contained_mob)
		contained_mob.forceMove(src.loc)
		if(istype(contained_mob, /mob/living))
			var/mob/living/released = contained_mob
			// resume_ai() keeps dead pawns and ones parked for another reason off.
			if(released.ai_controller && !released.client)
				released.ai_controller.resume_ai()

		var/turf/turf = get_turf(src)
		log_attack("[key_name(user)] has released hostile mob [contained_mob] with a capsule in area [turf.loc] ([x],[y],[z]).")
		contained_mob.attack_log += "\[[time_stamp()]\] Released by <b>[key_name(user)]</b> in area [turf.loc] ([x],[y],[z])."
		user.attack_log += "\[[time_stamp()]\] Released hostile mob <b>[contained_mob]</b> in area [turf.loc] ([x],[y],[z])."
		msg_admin_attack("[key_name(user)] has released hostile mob [contained_mob] with a capsule in area [turf.loc] ([x],[y],[z]) (<A HREF='?_src_=holder;adminplayerobservecoodjump=1;X=[x];Y=[y];Z=[z]'>JMP</A>).")

		if(contained_mob.client)
			contained_mob.client.eye = contained_mob.client.mob
			contained_mob.client.perspective = MOB_PERSPECTIVE
		contained_mob = null
		name = "lazarus capsule"

/obj/item/device/mobcapsule/attack_self(mob/user)
	colorindex += 1
	if(colorindex >= 6)
		colorindex = 0
	icon_state = "mobcap[colorindex]"
	update_icon()

/obj/item/device/mobcapsule/proc/take_contents(mob/user)
	for(var/mob/living/simple_animal/hostile/AM in loc)
		for(var/datum/weakref/things in AM.friends)
			var/mob/M = things.get()
			if(capsuleowner == M)
				if(insert(AM, user) == -1) //Limit reached
					break

/**********************Mining Scanner**********************/

/obj/item/device/mining_scanner
	desc = "A scanner that checks surrounding rock for useful minerals, it can also be used to stop gibtonite detonations. Requires you to wear mesons to use optimally."
	name = "mining scanner"
	icon_state = "mining"
	item_state = "analyzer"
	w_class = W_CLASS_SMALL
	flags = 0
	siemens_coefficient = 1
	slot_flags = SLOT_BELT
	var/cooldown = 0

/obj/item/device/mining_scanner/attack_self(mob/user)
	scan(user)

/obj/item/device/mining_scanner/AltClick(mob/user)
	scan(user)

/obj/item/device/mining_scanner/proc/scan(mob/user)
	if(!user.client)
		return
	if(!cooldown)
		cooldown = 1
		spawn(40)
			cooldown = 0
		var/client/C = user.client
		var/list/L = list()
		var/turf/unsimulated/mineral/M
		for(M in range(7, user))
			if(M.GetScanState())
				L += M
		if(!L.len)
			to_chat(user, "<span class='notice'>\The [src] reports that nothing was detected nearby.</span>")
			return
		else
			for(M in L)
				var/turf/T = get_turf(M)
				var/image/I = image('icons/turf/mine_overlays.dmi', loc = T, icon_state = M.GetScanState(), layer = UNDER_HUD_LAYER)
				I.plane = HUD_PLANE
				C.images += I
				spawn(30)
					if(C)
						C.images -= I

/**********************Xeno Warning Sign**********************/

/obj/structure/sign/xeno_warning_mining
	name = "DANGEROUS ALIEN LIFE"
	desc = "A sign that warns would-be space travellers of hostile alien life in the vicinity."
	icon = 'icons/obj/mining.dmi'
	icon_state = "xeno_warning"
