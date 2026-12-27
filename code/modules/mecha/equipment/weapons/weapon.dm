// Mecha equipment: weapon base type (split out of weapons.dm).

/obj/item/mecha_parts/mecha_equipment/weapon
	required_hardpoints = list(MECH_HARDPOINT_WEAPON)
	name = "mecha weapon"
	range = RANGED
	equipment_slot = MECHA_SLOT_WEAPON
	origin_tech = Tc_MATERIALS + "=3;" + Tc_COMBAT + "=3"
	var/projectile
	var/fire_sound

