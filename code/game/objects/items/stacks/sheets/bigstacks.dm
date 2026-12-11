/obj/item/stack/sheet/metal/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/metal(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/glass/glass/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/glass/glass(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/glass/plasmaglass/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/glass/plasmaglass(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/plasteel/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/plasteel(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/wood/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wood(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/wood/biggerstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wood(loc, 50)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/tile/carpet/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/tile/carpet(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/tile/arcade/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/tile/arcade(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/mineral/plastic/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/mineral/plastic(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/brass/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/brass(loc, 50)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/ralloy/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/ralloy(loc, 50)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/mineral/brick/bigstack
	name = "stack of bricks"
/obj/item/stack/sheet/mineral/brick/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/mineral/brick(loc,20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/cloth/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/cloth(loc, 20)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/cloth/biggerstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/cloth(loc, 50)
	return INITIALIZE_HINT_QDEL

/obj/item/stack/sheet/wax/times_two/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wax(get_turf(src), 2, color)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/wax/times_three/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wax(get_turf(src), 3, color)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/wax/times_four/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wax(get_turf(src), 4, color)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/wax/times_ten/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wax(get_turf(src), 10, color)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/wax/bigstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wax(get_turf(src), 20, color)
	return INITIALIZE_HINT_QDEL
/obj/item/stack/sheet/wax/biggerstack/initialize(mapload)
	. = ..()
	new /obj/item/stack/sheet/wax(get_turf(src), 50, color)
	return INITIALIZE_HINT_QDEL
