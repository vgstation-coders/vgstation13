// Mecha equipment: weapon base type (split out of weapons.dm).

/obj/item/mecha_parts/mecha_equipment/weapon
	name = "mecha weapon"
	range = RANGED
	equipment_slot = MECHA_SLOT_WEAPON
	origin_tech = Tc_MATERIALS + "=3;" + Tc_COMBAT + "=3"
	var/projectile
	var/fire_sound

/obj/item/mecha_parts/mecha_equipment/weapon/can_attach(var/obj/mecha/combat/M as obj, var/override = FALSE)
	if(..())
		if(istype(M) || override)
			return 1
	return 0
