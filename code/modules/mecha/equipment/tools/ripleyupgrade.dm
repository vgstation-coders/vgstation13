// Mecha equipment: ripley MK-II conversion kit (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade
	name = "Ripley MK-II Conversion Kit"
	desc = "A pressurized canopy attachment kit for an Autonomous Power Loader Unit \"Ripley\" MK-I mecha, to convert it to the slower, but space-worthy MK-II design. Requires access to the internal compartments, and that the mech has a power source, is unoccupied and the cargo compartment is empty."
	icon_state = "ripleyupgrade"

/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade/can_attach(obj/mecha/working/ripley/M)
	if(M.enclosed) // i'm dumb and missed why istype wasn't working :c
		return 0
	if(M.cargo.len)
		return 0
	if(!M.mech_maints_ready) //non-removable upgrade, so lets make sure the pilot or owner has their say.
		return 0
	if(M.occupant) //We're actualy making a new mech and swapping things over, it might get weird if players are involved
		return 0
	if(!M.cell) //Turns out things break if the cell is missing
		return 0
	return 1

/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade/attach(obj/mecha/markone)
	var/obj/mecha/working/ripley/mk2/marktwo = new (get_turf(markone),1)
	if(!marktwo)
		return
	qdel(marktwo.cell)
	marktwo.cell = null
	if (markone.cell)
		marktwo.cell = markone.cell
		markone.cell.forceMove(marktwo)
		markone.cell = null
	qdel(marktwo.tracking)
	marktwo.tracking = null
	if (markone.tracking)
		marktwo.tracking = markone.tracking
		markone.tracking.forceMove(marktwo)
		markone.tracking = null
	for(var/obj/item/mecha_parts/mecha_equipment/equipment in markone.equipment) //Move the equipment over...
		equipment.detach(marktwo)
		equipment.attach(marktwo)
	marktwo.dna = markone.dna
	if(markone.get_health() < 100)
		marktwo.health = markone.health
	marktwo.health = marktwo.health
	if(markone.name != initial(markone.name))
		marktwo.name = markone.name
	markone.wreckage = FALSE
	qdel(markone)
	qdel(src)
	playsound(get_turf(marktwo),'sound/items/ratchet.ogg',50,TRUE)
