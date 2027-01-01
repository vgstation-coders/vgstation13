/datum/biogen_recipe
	var/id=""
	var/cost=0
	var/category=""
	var/name=""
	var/amount_per_unit=1
	var/list/other_amounts=list()
	var/reagent=null
	var/result=null
	var/uses_cbiomass=FALSE

/datum/biogen_recipe/proc/Render(var/context)
	var/html = "<li><a href='?src=\ref[context];action=create;item=[id];num=1'>[name][(amount_per_unit > 1) ? " [amount_per_unit] units" : ""]</a> <FONT COLOR=blue>([cost])</FONT>"
	if(other_amounts.len)
		var/first=1
		html += " ("
		for(var/amount in other_amounts)
			if(!first)
				html +=" "
			html +="<A href='?src=\ref[context];action=create;item=[id];num=[amount]'>[(amount_per_unit > 1) ? "[amount*amount_per_unit] units" : "x[amount*amount_per_unit]"]</A>"
			first=0
		html += ")"
	html += "</li>"
	return html

/datum/biogen_recipe/food
	category="Food"

/datum/biogen_recipe/food/milk
	id=MILK
	name=MILK
	reagent=MILK
	cost=20
	amount_per_unit=10
	other_amounts=list(5)

/datum/biogen_recipe/food/cheese
	id="cheese"
	name="Cheese Wheel"
	cost=100 //Making milk and reacting it with enzyme costs 80, so this is 25% more expensive
	other_amounts=list(5)
	result=/obj/item/weapon/reagent_containers/food/snacks/sliceable/cheesewheel

/datum/biogen_recipe/food/butter
	id="butter"
	name="Butter"
	cost=150 //The 40u milk for 20u cream costs 80, so this is about 87% more expensive
	other_amounts=list(5)
	result=/obj/item/weapon/reagent_containers/food/snacks/butter

/datum/biogen_recipe/food/meat
	id="meat"
	name="Slab of meat"
	cost=50
	other_amounts=list(5)
	result=/obj/item/weapon/reagent_containers/food/snacks/meat/syntiflesh

/datum/biogen_recipe/food/monkeycube
	id="monkeycube"
	name="Monkey cube"
	cost=250
	other_amounts=list(5)
	result=/obj/item/weapon/reagent_containers/food/snacks/monkeycube

/datum/biogen_recipe/nutrient
	category="Nutrients"

/datum/biogen_recipe/nutrient/ez
	id="ez"
	name="E-Z-Nutrient"
	reagent=EZNUTRIENT
	cost=10
	amount_per_unit=10
	other_amounts=list(5)

/datum/biogen_recipe/nutrient/l4z
	id="l4z"
	name="Left 4 Zed"
	reagent=LEFT4ZED
	cost=20
	amount_per_unit=10
	other_amounts=list(5)

/datum/biogen_recipe/nutrient/rh
	id="rh"
	name="Robust Harvest"
	reagent=ROBUSTHARVEST
	cost=25
	amount_per_unit=10
	other_amounts=list(5)

/datum/biogen_recipe/nutrient/beez
	cost=40
	id="beez"
	name="Bottle of BeezEez"
	other_amounts=list(5)
	result=/obj/item/weapon/reagent_containers/food/snacks/beezeez

/datum/biogen_recipe/leather
	category="Leather"

/datum/biogen_recipe/leather/bee_net
	cost = 100
	id="bee_net"
	name = "Bee Net"
	result=/obj/item/weapon/bee_net

/datum/biogen_recipe/leather/wallet
	cost=100
	id="wallet"
	name="Wallet"
	result=/obj/item/weapon/storage/wallet

/datum/biogen_recipe/leather/gloves
	cost=250
	id="gloves"
	name="Botanical Gloves"
	result=/obj/item/clothing/gloves/botanic_leather

/datum/biogen_recipe/leather/knifeholster
	cost=250
	id="knifeholster"
	name="Boot Knife Holster"
	result=/obj/item/clothing/accessory/holster/knife/boot

/datum/biogen_recipe/leather/ammo_pouch
	cost = 250
	id="ammopouch"
	name = "Ammo Pouch"
	result=/obj/item/weapon/storage/bag/ammo_pouch

/datum/biogen_recipe/leather/moneybag
	cost=300
	id="moneybag"
	name="Money Bag"
	result=/obj/item/weapon/storage/bag/money

/datum/biogen_recipe/leather/belt/slim
	cost=300
	id="slim-belt"
	name="Slim Belt"
	result=/obj/item/weapon/storage/belt/slim

/datum/biogen_recipe/leather/belt
	cost=300
	id="belt"
	name="Tool-belt"
	result=/obj/item/weapon/storage/belt/utility

/datum/biogen_recipe/leather/bandolier
	cost = 300
	id="bandolier"
	name = "Bandolier"
	result=/obj/item/clothing/accessory/storage/bandolier

/datum/biogen_recipe/leather/handgunholster
	cost=350
	id="handgunholster"
	name="Handgun Holster"
	result=/obj/item/clothing/accessory/holster/handgun/biogenerator

/datum/biogen_recipe/leather/fannypack
	cost=100
	id="fannypack"
	name="Fanny Pack"
	result=/obj/item/clothing/accessory/storage/fannypack

/datum/biogen_recipe/leather/ore
	cost=350
	id="ore"
	name="Mining Satchel"
	result=/obj/item/weapon/storage/bag/ore

/datum/biogen_recipe/leather/gadget
	cost=350
	id="gadget"
	name="Gadget Bag"
	result=/obj/item/weapon/storage/bag/gadgets

/datum/biogen_recipe/leather/slime
	cost=350
	id="slime"
	name="Slime Bag"
	result=/obj/item/weapon/storage/bag/xenobio

/datum/biogen_recipe/leather/plants
	cost=350
	id="plants"
	name="Plant Bag"
	result=/obj/item/weapon/storage/bag/plants

/datum/biogen_recipe/leather/materials
	cost=500
	id="materials"
	name="Materials Bag"
	result=/obj/item/weapon/storage/bag/materials

/datum/biogen_recipe/leather/secbelt
	cost=400
	id="secbelt"
	name="Security Belt"
	result=/obj/item/weapon/storage/belt/security

/datum/biogen_recipe/leather/minebelt
	cost=350
	id="minebelt"
	name="Mining Gear Belt"
	result=/obj/item/weapon/storage/belt/mining

/datum/biogen_recipe/leather/janibelt
	cost=350
	id="janibelt"
	name="Janibelt"
	result=/obj/item/weapon/storage/belt/janitor

/datum/biogen_recipe/leather/hydrobelt
	cost=350
	id="hydrobelt"
	name="Botany Gear Belt"
	result=/obj/item/weapon/storage/belt/botanist

/datum/biogen_recipe/leather/briefcase
	cost=400
	id="briefcase"
	name="Leather Briefcase"
	result=/obj/item/weapon/storage/briefcase/biogen

/datum/biogen_recipe/leather/satchel
	cost=400
	id="satchel"
	name="Leather Satchel"
	result=/obj/item/weapon/storage/backpack/satchel

/datum/biogen_recipe/paper
	category="Paper"

/datum/biogen_recipe/paper/papersheet
	cost=15
	id="papersheet"
	name="Paper Sheet"
	other_amounts=list(5,10)
	result=/obj/item/weapon/paper

/datum/biogen_recipe/paper/cardboard
	cost=25
	id="cardboard"
	name="Cardboard Sheet"
	other_amounts=list(5,10,50)
	result=/obj/item/stack/sheet/cardboard

/datum/biogen_recipe/paper/giftwrap
	cost=25
	id="giftwrap"
	name="Gift Wrap"
	amount_per_unit = 24
	result=/obj/item/stack/package_wrap/gift

/datum/biogen_recipe/paper/packagewrap
	cost=30
	id="packagewrap"
	name="Package Wrap"
	amount_per_unit = 24
	result=/obj/item/stack/package_wrap

/datum/biogen_recipe/paper/clipboard
	cost=75
	id="clipboard"
	name="Clipboard"
	result=/obj/item/weapon/storage/bag/clipboard

/datum/biogen_recipe/paper/paperbin
	cost=475 //25 from the cardboard, 30*15=450 from the paper
	id="paperbin"
	name="Paper Bin (30 sheets)"
	result=/obj/item/weapon/paper_bin

/datum/biogen_recipe/misc
	category="Misc."

/datum/biogen_recipe/misc/bucket
	cost=75
	id="bucket"
	name="Plastic Bucket"
	result=/obj/item/weapon/reagent_containers/glass/bucket

/datum/biogen_recipe/misc/insecticide
	id = "insecticide"
	name = "Insecticide"
	cost=35
	reagent=INSECTICIDE
	amount_per_unit=10
	other_amounts=list(5)

/datum/biogen_recipe/misc/plantbgone
	id="plantbgone"
	name="Plant-B-Gone"
	reagent=PLANTBGONE
	cost=35
	amount_per_unit=10
	other_amounts=list(5)

/datum/biogen_recipe/misc/candle
	cost=50
	id="candle"
	name="Red Candle"
	other_amounts=list(5)
	result=/obj/item/candle

/datum/biogen_recipe/misc/charcoal
	cost=100
	id="charcoal"
	name="Charcoal Sheet"
	other_amounts=list(5,10)
	result=/obj/item/stack/sheet/charcoal

/datum/biogen_recipe/misc/soap
	cost=250
	id="soap"
	name="Bar of Soap"
	result=/obj/item/weapon/soap/nanotrasen

/datum/biogen_recipe/misc/crayons
	cost=400
	id="crayons"
	name="Box of Crayons"
	result=/obj/item/weapon/storage/fancy/crayons

/datum/biogen_recipe/misc/rice_hat
	name = "Rice Hat"
	id = "rice_hat"
	cost = 300
	result = /obj/item/clothing/head/rice_hat

/datum/biogen_recipe/misc/roningasa
	name = "Wickerwork Hat"
	id = "wickerwork_hat"
	cost = 300
	result = /obj/item/clothing/head/rice_hat/ronin

/datum/biogen_recipe/misc/mino
	name = "Grass Coat"
	id = "grass_coat"
	cost = 500
	result = /obj/item/clothing/suit/mino

/datum/biogen_recipe/misc/rvest
	name = "Reticulated Vest"
	id = "rvest"
	cost = 500
	result = /obj/item/clothing/suit/reticulatedvest

/datum/biogen_recipe/flooring
	category="Flooring"

/datum/biogen_recipe/flooring/carpet
	cost=10
	id="carpet"
	name="Piece of Carpet"
	other_amounts=list(5,10,20)
	result=/obj/item/stack/tile/carpet

/datum/biogen_recipe/flooring/arcade
	cost=10
	id="arcadecarpet"
	name="Piece of Arcade Carpet"
	other_amounts=list(5,10,20)
	result=/obj/item/stack/tile/arcade

/datum/biogen_recipe/chitinous
	category="Chitinous"

/datum/biogen_recipe/chitinous/apitoxin
	id="apitoxin"
	name="Apitoxin"
	cost=BIOGEN_APITOXIN_CBIOMASS_COST
	reagent=APITOXIN
	amount_per_unit=BIOGEN_APITOXIN_AMOUNT
	other_amounts=list(5)
	uses_cbiomass=TRUE

/datum/biogen_recipe/chitinous/chitosan
	id="chitosan"
	name="Chitosan"
	cost=BIOGEN_CHITOSAN_CBIOMASS_COST
	reagent=CHITOSAN
	amount_per_unit=BIOGEN_CHITOSAN_AMOUNT
	other_amounts=list(5)
	uses_cbiomass=TRUE

/datum/biogen_recipe/chitinous/bee_net
	id="bee_net_cbiomass"
	name="Bee Net"
	cost=BIOGEN_BEE_NET_CBIOMASS_COST
	result=/obj/item/weapon/bee_net
	uses_cbiomass=TRUE

/datum/biogen_recipe/chitinous/bee_smoker
	id="bee_smoker"
	name="Bee Smoker"
	cost=BIOGEN_BEE_SMOKER_CBIOMASS_COST
	result=/obj/item/weapon/bee_smoker
	uses_cbiomass=TRUE

/obj/machinery/biogenerator
	name = "Biogenerator"
	desc = ""
	icon = 'icons/obj/biogenerator.dmi'
	icon_state = "biogen-stand"
	density = 1
	anchored = 1
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 40
	var/speed_coefficient = 15
	var/biomass_coefficient = 9
	var/tmp/processing = 0
	var/obj/item/weapon/reagent_containers/glass/beaker = null
	var/points = 0
	var/cpoints = 0
	var/menustat = "menu"
	var/tmp/list/recipes[0]
	var/tmp/list/recipe_categories[0]

	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | FIXED2WORK | EJECTNOTDEL

	light_color = LIGHT_COLOR_CYAN
	light_range_on = 2
	light_power_on = 2
	use_auto_lights = 1

/obj/machinery/biogenerator/on_reagent_change()			//When the reagents change, change the icon as well.
	update_icon()

/obj/machinery/biogenerator/power_change()
	..()
	update_icon()

/obj/machinery/biogenerator/update_icon()
	if(stat & (FORCEDISABLE|NOPOWER))
		kill_moody_light()
		if(beaker)
			icon_state = "biogen-off"
		else
			icon_state = "biogen-offempty"
	else if(!beaker)
		icon_state = "biogen-empty"
		update_moody_light('icons/lighting/moody_lights.dmi', "overlay_biogen_empty")
	else if(!processing)
		icon_state = "biogen-stand"
		update_moody_light('icons/lighting/moody_lights.dmi', "overlay_biogen")
	else
		icon_state = "biogen-work"
		update_moody_light('icons/lighting/moody_lights.dmi', "overlay_biogen_work")

/obj/machinery/biogenerator/New()
	. = ..()
	create_reagents(1000)
	beaker = new /obj/item/weapon/reagent_containers/glass/beaker/large(src)

	component_parts = newlist(
		/obj/item/weapon/circuitboard/biogenerator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/console_screen,
		/obj/item/weapon/stock_parts/console_screen
	)

	RefreshParts()

	for(var/biotype in typesof(/datum/biogen_recipe))
		var/datum/biogen_recipe/recipe = new biotype
		if(recipe.id=="")
			continue
		if(!(recipe.category in recipe_categories))
			recipe_categories[recipe.category]=list()
		recipe_categories[recipe.category] += recipe.id
		recipes[recipe.id]=recipe
	update_icon()

/obj/machinery/biogenerator/RefreshParts()
	var/manipcount = 0
	var/lasercount = 0
	for(var/obj/item/weapon/stock_parts/SP in component_parts)
		if(istype(SP, /obj/item/weapon/stock_parts/manipulator))
			manipcount += SP.rating
		if(istype(SP, /obj/item/weapon/stock_parts/micro_laser))
			lasercount += SP.rating
	speed_coefficient = 2/manipcount
	biomass_coefficient = 3*lasercount

/obj/machinery/biogenerator/AltClick(mob/user)
	if(!user.incapacitated() && Adjacent(user) && user.dexterity_check())
		eject_produce()
		return
	return ..()

/obj/machinery/biogenerator/CtrlClick(mob/user)
	if(!user.incapacitated() && Adjacent(user) && beaker && user.dexterity_check() && anchored)
		activate() //This proc already internally checks if the machine is in use, broken, out of power
		return
	return ..()

/obj/machinery/biogenerator/conveyor_act(var/atom/movable/AM, var/obj/machinery/conveyor/CB)
	if(istype(AM, /obj/item/weapon/reagent_containers/glass))
		var/obj/item/weapon/reagent_containers/glass/G = AM
		if(beaker|| panel_open || G.w_class > W_CLASS_SMALL)
			return FALSE
		else
			G.forceMove(src)
			beaker = G
			updateUsrDialog()
	else if(processing)
		return FALSE
	else if(istype(AM, /obj/item/weapon/storage/bag/plants))
		var/i = 0
		for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in contents)
			i++
		if(i >= 20)
			return FALSE
		else
			var/obj/item/weapon/storage/bag/B = AM
			for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in AM.contents)
				B.remove_from_storage(G,src)
				i++
				if(i >= 20)
					break

	else if(istype(AM, /obj/item/weapon/reagent_containers/food/snacks/grown))
		var/i = 0
		for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in contents)
			i++
		if(i >= 20)
			return FALSE
		else
			AM.forceMove(src)
	else
		return FALSE
	update_icon()
	return TRUE

/obj/machinery/biogenerator/attackby(var/obj/item/O as obj, var/mob/user as mob)
	if(..())
		return 1
	else if(istype(O, /obj/item/weapon/reagent_containers/glass))
		if(beaker)
			to_chat(user, "<span class='warning'>The biogenerator is already occupied.</span>")
		else if(panel_open)
			to_chat(user, "<span class='rose'>The biogenerator's maintenance panel must be closed first.</span>")
		else if(O.w_class > W_CLASS_SMALL)
			to_chat(user, "<span class='warning'>\The [O] is too big to fit.</span>")
		else
			if(user.drop_item(O, src))
				beaker = O
				updateUsrDialog()
	else if(processing)
		to_chat(user, "<span class='warning'>The biogenerator is currently processing.</span>")
	else if(istype(O, /obj/item/weapon/storage/bag/plants))
		var/i = 0
		for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in contents)
			i++
		if(i >= 20)
			to_chat(user, "<span class='warning'>The biogenerator is already full! Activate it.</span>")
		else
			var/obj/item/weapon/storage/bag/B = O
			for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in O.contents)
				B.remove_from_storage(G,src)
				i++
				if(i >= 20)
					to_chat(user, "<span class='notice'>You fill the biogenerator to its capacity.</span>")
					break
			if(i<20)
				to_chat(user, "<span class='notice'>You empty the plant bag into the biogenerator.</span>")

	else if(istype(O, /obj/item/weapon/bee_net))
		var/obj/item/weapon/bee_net/N = O
		if(!N.caught_bees.len)
			to_chat(user, "<span class='warning'>There are no bees in \the [O] to render down.</span>")
		else
			var/gained = 0
			for(var/datum/bee/B in N.caught_bees)
				gained += B.cbiomass
				qdel(B)
			N.caught_bees.Cut()
			N.current_species = null
			cpoints += gained
			to_chat(user, "<span class='notice'>You empty \the [O] into \the [src]; the bees are rendered down into chitinous biomass.</span>")
		return TRUE

	else if(!istype(O, /obj/item/weapon/reagent_containers/food/snacks/grown))
		to_chat(user, "<span class='warning'>You cannot put this in [src.name]</span>")
	else
		var/i = 0
		for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in contents)
			i++
		if(i >= 20)
			to_chat(user, "<span class='warning'>The biogenerator is full! Activate it.</span>")
		else
			if(user.drop_item(O, src))
				to_chat(user, "<span class='notice'>You put [O.name] in [src.name]</span>")
	update_icon()
	return

/obj/machinery/biogenerator/crowbarDestroy(mob/user, obj/item/tool/crowbar/I)
	if(beaker)
		to_chat(user, "<span class='warning'>A beaker is loaded, you cannot deconstruct \the [src].</span>")
		return FALSE
	return ..()

/obj/machinery/biogenerator/togglePanelOpen(var/obj/toggleitem, mob/user)
	if(beaker)
		to_chat(user, "<span class='rose'>You can't open \the [src]'s maintenance panel while a beaker is loaded.</span>")
		return
	if(..())
		if(panel_open)
			overlays += image(icon = icon, icon_state = "biogen-open")
		else
			overlays -= image(icon = icon, icon_state = "biogen-open")
		update_icon()
		return 1
	return

/obj/machinery/biogenerator/interact(mob/user as mob)
	if(stat & BROKEN)
		return
	user.set_machine(src)
	var/dat = "<TITLE>Biogenerator</TITLE>Biogenerator:<BR>"
	if (processing)
		dat += "<FONT COLOR=red>Biogenerator is processing! Please wait...</FONT>"
	else
		dat += "Biomass: [points] points.<BR>"
		dat += "Chitinous biomass: [cpoints] points.<HR>"
		switch(menustat)
			if("menu")
				if (beaker)

					dat += {"<A href='?src=\ref[src];action=activate'>Activate Biogenerator!</A><BR>
						<A href='?src=\ref[src];action=detach'>Detach Container</A><BR>"}
					dat += "<A href='?src=\ref[src];action=to_cbiomass'>Convert [CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO] biomass into [CBIOMASS_EXCHANGE_CHUNK] chitinous biomass</A><BR>"
					dat += "<A href='?src=\ref[src];action=to_biomass'>Convert [CBIOMASS_EXCHANGE_CHUNK] chitinous biomass into [CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO] biomass</A><BR>"

					if(has_produce_loaded())
						dat += "<A href='?src=\ref[src];action=eject'>Eject Produce</A><BR>"
					dat += "<BR>"

					for(var/cat in recipe_categories)
						dat += "<h2>[cat]</h2><ul>"
						for(var/rid in recipe_categories[cat])
							var/datum/biogen_recipe/recipe = recipes[rid]
							dat += recipe.Render(src)
						dat += "</ul>"

				else
					dat += "<BR><FONT COLOR=red>No beaker inside. Please insert a beaker.</FONT><BR>"
			if("nopoints")

				dat += {"You do not have biomass to create products.<BR>Please, put growns into reactor and activate it.<BR>
					<A href='?src=\ref[src];action=menu'>Return to menu</A>"}
			if("nocpoints")

				dat += {"You do not have chitinous biomass to create products.<BR>Please, render down bees or chitinous produce in the reactor and activate it.<BR>
					<A href='?src=\ref[src];action=menu'>Return to menu</A>"}
			if("complete")

				dat += {"Operation complete.<BR>
					<A href='?src=\ref[src];action=menu'>Return to menu</A>"}
			if("void")

				dat += {"<FONT COLOR=red>Error: No growns inside.</FONT><BR>Please, put growns into reactor.<BR>
					<A href='?src=\ref[src];action=menu'>Return to menu</A>"}
	user << browse(HTML_SKELETON(dat), "window=biogenerator")
	onclose(user, "biogenerator")
	return

/obj/machinery/biogenerator/attack_hand(mob/user as mob)
	interact(user)

/obj/machinery/biogenerator/proc/activate()
	if (usr.stat != 0)
		return
	if (src.stat != 0) //NOPOWER etc
		return
	if(src.processing)
		to_chat(usr, "<span class='warning'>The biogenerator is in the process of working.</span>")
		return
	var/S = 0
	for(var/obj/item/weapon/reagent_containers/food/snacks/grown/I in contents)
		S += 5
		var/amount
		if(I.reagents.get_reagent_amount(NUTRIMENT) < 0.1)
			amount = 1
		else
			amount = I.reagents.get_reagent_amount(NUTRIMENT)*biomass_coefficient
		if(I.seed && I.seed.chitinous)
			cpoints += amount
		else
			points += amount
		qdel(I)
	if(S)
		processing = 1
		update_icon()
		updateUsrDialog()
		playsound(src, 'sound/machines/blender.ogg', 50, 1)
		use_power(S*30)
		sleep(speed_coefficient*(S+15))
		processing = 0
		update_icon()
	else
		menustat = "void"

/obj/machinery/biogenerator/proc/check_cost(var/cost, var/uses_cbiomass = FALSE)
	var/available = uses_cbiomass ? cpoints : points
	if (cost > available)
		menustat = uses_cbiomass ? "nocpoints" : "nopoints"
		return 1
	if (uses_cbiomass)
		cpoints -= cost
	else
		points -= cost
	processing = 1
	update_icon()
	updateUsrDialog()
	sleep(30)

/obj/machinery/biogenerator/proc/create_product(var/item, var/num)
	var/datum/biogen_recipe/recipe=recipes[item]
	if(!recipe)
		return 0

	if(!(num in (recipe.other_amounts + 1)))
		return 0

	if(check_cost(recipe.cost*num, recipe.uses_cbiomass))
		return 0

	if(recipe.reagent)
		beaker.reagents.add_reagent(recipe.reagent,recipe.amount_per_unit*num)
	else
		if(ispath(recipe.result,/obj/item/stack))
			drop_stack(recipe.result, src.loc, num*recipe.amount_per_unit, 1, null)
		else
			for(var/i=0;i<num;i++)
				new recipe.result(src.loc)
	processing = 0
	menustat = "complete"
	update_icon()
	return 1

/obj/machinery/biogenerator/proc/exchange_biomass(var/to_chitinous)
	if(processing)
		return FALSE
	if(to_chitinous)
		if(points < CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO)
			menustat = "nopoints"
			return FALSE
		points -= CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO
		cpoints += CBIOMASS_EXCHANGE_CHUNK
	else
		if(cpoints < CBIOMASS_EXCHANGE_CHUNK)
			menustat = "nocpoints"
			return FALSE
		cpoints -= CBIOMASS_EXCHANGE_CHUNK
		points += CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO
	menustat = "menu"
	return TRUE

/obj/machinery/biogenerator/proc/has_produce_loaded()
	return locate(/obj/item/weapon/reagent_containers/food/snacks/grown/) in contents

/obj/machinery/biogenerator/proc/eject_produce()
	for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in contents)
		G.forceMove(get_turf(src))

/obj/machinery/biogenerator/Topic(href, href_list)

	if(..())
		return 1

	usr.set_machine(src)

	//testing(href)

	switch(href_list["action"])
		if("activate")
			activate()
		if("detach")
			if(beaker)
				beaker.forceMove(src.loc)
				beaker = null
				update_icon()
		if("eject")
			eject_produce()
		if("to_cbiomass")
			exchange_biomass(TRUE)
		if("to_biomass")
			exchange_biomass(FALSE)
		if("create")
			create_product(href_list["item"],text2num(href_list["num"]))
		if("menu")
			menustat = "menu"
	updateUsrDialog()

/obj/machinery/biogenerator/npc_tamper_act(mob/living/L)
	//Start making random item
	var/item_to_make = pick(recipes)
	log_game("[key_name(L)] is trying to make a [item_to_make] in \the [src]")
	create_product(item_to_make)
