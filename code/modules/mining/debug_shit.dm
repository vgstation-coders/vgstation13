// 20 of every ore.
/obj/structure/ore_box/hax/initialize(mapload)
	. = ..()
	for(var/ore_id in materials.storage)
		materials.addAmount(ore_id, 20)

/obj/item/stack/ore/slag/hax/initialize(mapload)
	. = ..()
	for(var/ore_id in mats.storage)
		mats.addAmount(ore_id, 20)
