// Mecha equipment: teleporter and wormhole generator (split out of tools.dm).

// Deciseconds a wormhole stays open on top of the generator's cooldown.
#define WORMHOLE_LIFETIME_MIN 150
#define WORMHOLE_LIFETIME_MAX 300

/obj/item/mecha_parts/mecha_equipment/teleporter
	name = "\improper Exosuit-Mounted Teleporter"
	desc = "An exosuit module that allows exosuits to teleport to any position in view."
	icon_state = "mecha_teleport"
	origin_tech = Tc_BLUESPACE + "=10"
	equip_cooldown = 150
	energy_drain = 1000
	range = RANGED
	equipment_slot = MECHA_SLOT_SPECIAL

/obj/item/mecha_parts/mecha_equipment/teleporter/action(atom/target)
	if(!action_checks(target) || src.loc.z == map.zCentcomm)
		return
	var/turf/T = get_turf(target)
	if(T)
		set_ready_state(0)
		chassis.use_power(energy_drain)
		do_teleport(chassis, T)
		start_cooldown()
	return

/obj/item/mecha_parts/mecha_equipment/wormhole_generator
	name = "\improper Wormhole Generator"
	desc = "An exosuit module that allows generating of small quasi-stable wormholes."
	icon_state = "mecha_wholegen"
	origin_tech = Tc_BLUESPACE + "=3"
	equip_cooldown = 50
	energy_drain = 300
	range = RANGED
	equipment_slot = MECHA_SLOT_SPECIAL

/obj/item/mecha_parts/mecha_equipment/wormhole_generator/action(atom/target)
	if(!action_checks(target) || src.loc.z == map.zCentcomm)
		return
	var/list/theareas = list()
	for(var/area/AR in orange(100, chassis))
		if(AR in theareas)
			continue
		theareas += AR
	if(!theareas.len)
		return
	var/area/thearea = pick(theareas)
	var/list/L = list()
	var/turf/pos = get_turf(src)
	for(var/turf/T in get_area_turfs(thearea.type))
		if(!T.density && pos.z == T.z)
			var/clear = 1
			for(var/obj/O in T)
				if(O.density)
					clear = 0
					break
			if(clear)
				L+=T
	if(!L.len)
		return
	var/turf/target_turf = pick(L)
	if(!target_turf)
		return
	chassis.use_power(energy_drain)
	set_ready_state(0)
	var/obj/effect/portal/P = new /obj/effect/portal(get_turf(target))
	P.target = target_turf
	P.icon = 'icons/obj/objects.dmi'
	P.icon_state = "anom"
	P.name = "wormhole"
	start_cooldown()
	var/lifetime = get_wormhole_lifetime()
	src = null
	spawn(lifetime)
		qdel(P)

//The portal's delete timer used to start after the equip_cooldown sleep, so the cooldown counts towards its lifetime.
/obj/item/mecha_parts/mecha_equipment/wormhole_generator/proc/get_wormhole_lifetime()
	return equip_cooldown + rand(WORMHOLE_LIFETIME_MIN, WORMHOLE_LIFETIME_MAX)
