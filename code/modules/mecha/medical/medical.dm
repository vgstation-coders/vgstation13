/obj/mecha/medical
	hardpoints = list(MECH_HARDPOINT_MEDICAL, MECH_HARDPOINT_ARMOUR, MECH_HARDPOINT_THRUSTER)

/obj/mecha/medical/mechturn(direction)
	dir = direction
	playsound(src,'sound/mecha/mechmove01.ogg',40,1)
	return 1

/obj/mecha/medical/mechstep(direction)
	var/result = step(src,direction)
	if(result)
		playsound(src,'sound/mecha/mechstep.ogg',25,1)
	return result

/obj/mecha/medical/mechsteprand()
	var/result = step_rand(src)
	if(result)
		playsound(src,'sound/mecha/mechstep.ogg',25,1)
	return result
