// Mecha equipment: ripley MK-II conversion kit (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade
	required_hardpoints = list(MECH_HARDPOINT_LOADER)
	name = "Ripley MK-II Conversion Kit"
	desc = "A pressurized canopy attachment kit for an Autonomous Power Loader Unit \"Ripley\" MK-I mecha, to convert it to the slower, but space-worthy MK-II design. Requires access to the internal compartments, and that the mech has a power source, is unoccupied and the cargo compartment is empty."
	icon_state = "ripleyupgrade"

/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade/can_attach(obj/mecha/working/ripley/M, mob/user)
	if(!..())
		return FALSE
	var/refusal
	if(M.enclosed)
		refusal = "\The [M] already has a pressurised canopy."
	else if(M.cargo.len)
		refusal = "\The [M]'s cargo compartment must be empty."
	else if(!M.mech_maints_ready) //non-removable upgrade, so lets make sure the pilot or owner has their say.
		refusal = "\The [M]'s maintenance protocols must be enabled first."
	else if(M.occupant) //We're actualy making a new mech and swapping things over, it might get weird if players are involved
		refusal = "\The [M] must be unoccupied."
	else if(!M.cell) //Turns out things break if the cell is missing
		refusal = "\The [M] needs a power cell."
	if(refusal)
		if(user)
			user.show_message("<span class='warning'>[refusal]</span>")
		return FALSE
	return TRUE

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
