var/list/restricted_roulette_projectiles = list(
	/obj/item/projectile,
	/obj/item/projectile/energy,
	/obj/item/projectile/bullet/blastwave,
	/obj/item/projectile/beam/lightning,
	/obj/item/projectile/beam/procjectile,
	/obj/item/projectile/beam/lightning/spell,
	/obj/item/projectile/rocket/nikita,
	/obj/item/projectile/test,
	/obj/item/projectile/beam/emitter,
	/obj/item/projectile/spell_projectile,
	/obj/item/projectile/stickybomb,
	/obj/item/projectile/beam/lightlaser,
	/obj/item/projectile/portalgun,
	/obj/item/projectile/friendlyCheck,
	)

var/list/restrict_with_subtypes = list(
		/obj/item/projectile/hookshot,
		/obj/item/projectile/meteor/blob, //includes the nodes
	)
/obj/item/weapon/gun/projectile/roulette_revolver
	name = "\improper Roulette Revolver"
	desc = "A strange-looking revolver. Its construction appears somewhat slapdash."
	icon_state = "roulette_revolver"
	item_state = "gun"
	origin_tech = Tc_COMBAT + "=4;" + Tc_MATERIALS + "=4"
	w_class = W_CLASS_SMALL
	starting_materials = list(MAT_IRON = 1000)
	w_type = RECYK_METAL
	flags = FPRINT
	siemens_coefficient = 1
	ejectshell = 0
	caliber = null
	ammo_type = null
	fire_sound = null
	recoil = 1
	conventional_firearm = 0
	var/shots_left = 6
	var/infinite = 0
	var/time_since_last_recharge = 0
	var/list/available_projectiles = list()
	var/chambered_projectile_name //Name of the projectile process_chambered() loaded, for the firing message once Fire() has used it up.

/obj/item/weapon/gun/projectile/roulette_revolver/initialize(mapload)
	. = ..()
	available_projectiles = existing_typesof(/obj/item/projectile)
	processing_objects.Add(src)

/obj/item/weapon/gun/projectile/roulette_revolver/Destroy()
	processing_objects.Remove(src)
	..()

/obj/item/weapon/gun/projectile/roulette_revolver/process()
	if(time_since_last_recharge >= 8)
		if(shots_left < 6)
			shots_left++
		time_since_last_recharge = 0
	time_since_last_recharge++

/obj/item/weapon/gun/projectile/roulette_revolver/examine(mob/user)
	..()
	var/shots = shots_left
	if(in_chamber && !infinite)
		shots++ //process_chambered() already took the chambered shot out of shots_left.
	if(shots < 1)
		to_chat(user, "<span class='info'>\The [src] is empty.</span>")
	else
		to_chat(user, "<span class='info'>\The [src] has [shots] shots left.</span>")

/obj/item/weapon/gun/projectile/roulette_revolver/proc/choose_projectile()
	if(bullet_type_override)
		in_chamber = new bullet_type_override
		return
	var/chosen_projectile = pick(available_projectiles)
	for(var/I in restricted_roulette_projectiles)
		if(chosen_projectile == I)
			choose_projectile()
			return
	for(var/I in restrict_with_subtypes)
		if(ispath(chosen_projectile, I))
			choose_projectile()
			return
	var/P = new chosen_projectile()
	in_chamber = P
	if(!in_chamber)
		choose_projectile()
		return

/obj/item/weapon/gun/projectile/roulette_revolver/process_chambered()
	if(!in_chamber)
		if(!infinite && shots_left < 1)
			return FALSE
		choose_projectile()
		if(!in_chamber)
			return FALSE
		if(!infinite)
			shots_left-- //The shot is spent here, so it counts however the chamber gets used up: fired, point blank or in the mouth.
	recoil = istype(in_chamber, /obj/item/projectile/bullet) ? TRUE : FALSE
	chambered_projectile_name = in_chamber.name
	return TRUE

//Without this, gun/attack() pistol-whips an adjacent mob instead of shooting it: there are no casings for the parent to find.
/obj/item/weapon/gun/projectile/roulette_revolver/can_discharge()
	if(in_chamber || infinite || shots_left > 0)
		return TRUE
	return FALSE

/obj/item/weapon/gun/projectile/roulette_revolver/Fire(atom/target, mob/living/user, params, reflex = 0, struggle = 0, var/use_shooter_turf = FALSE)
	. = ..()
	if(.)
		user.visible_message("<span class='danger'>[user] fires \a [chambered_projectile_name] from \his [src.name]!</span>","<span class='danger'>You fire \a [chambered_projectile_name] from your [src.name]!</span>")
	return .

/obj/item/weapon/gun/projectile/roulette_revolver/infinite
	infinite = 1
