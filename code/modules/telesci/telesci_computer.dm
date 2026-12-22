#define MAX_POFFSET 10

#define MAX_X (world.maxx + 50)
#define MIN_X -49

#define MAX_Y (world.maxy + 50)
#define MIN_Y -49

#define DIRECTION_SEND    0
#define DIRECTION_RECEIVE 1

/obj/machinery/computer/telescience
	name = "telepad control console"
	desc = "Used to teleport objects to and from the telescience telepad."
	icon_state = "teleport"
	circuit = "/obj/item/weapon/circuitboard/telesci_computer"
	var/obj/machinery/telepad/telepad = null

	// VARIABLES //
	var/x_off            // X offset
	var/y_off            // Y offset
	var/x_player_off = 0 // x offset set by player
	var/y_player_off = 0 // y offset set by player
	var/x_co = 1         // X coordinate
	var/y_co = 1         // Y coordinate
	var/z_co = 1         // Z coordinate

	var/ignores_jamming = FALSE

	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 10
	active_power_usage = 300
	power_channel = EQUIP
	var/obj/item/weapon/cell/cell
	var/teleport_cell_usage=1000 // 100% of a standard cell
	processing=1
	mech_flags = MECH_SCAN_FAIL
	id_tag = "teleconsole"

	light_color = LIGHT_COLOR_BLUE

/obj/machinery/computer/telescience/broken
	icon_state = "teleportb"
	stat = BROKEN

/obj/machinery/computer/telescience/get_cell()
	return cell

/obj/machinery/computer/telescience/New()
	..()
	x_off = rand(-10,10)
	y_off = rand(-10,10)
	x_player_off = 0
	y_player_off = 0

/obj/machinery/computer/telescience/initialize()
	..()
	if(ticker && ticker.current_state < GAME_STATE_PLAYING)
		cell = new/obj/item/weapon/cell(src) // Stops cell duping, provides one 1000 cell at roundstart
	for(var/obj/machinery/telepad/possible_telepad in range(src, 7))
		if(telepad)
			return //Stop checking if we are linked
		if (!possible_telepad.linked) //Check if the telepad is linked to something else
			telepad = possible_telepad
			telepad.linked = src

/obj/machinery/computer/telescience/Destroy()
	if (telepad)
		telepad.linked = null
		telepad = null

	..()


//Plagiarized cloning console multi-tool code
/obj/machinery/computer/telescience/multitool_menu(var/mob/user, var/obj/item/device/multitool/P)
	return ""

/obj/machinery/computer/telescience/canLink(var/obj/T)
	return (istype(T,/obj/machinery/telepad) && get_dist(src,T) < 7)

/obj/machinery/computer/telescience/isLinkedWith(var/obj/T)
	return (telepad == T)

/obj/machinery/computer/telescience/linkWith(var/mob/user, var/obj/T, var/list/context)
	if(istype(T, /obj/machinery/telepad))
		telepad = T
		telepad.linked = src
		return 1

/obj/machinery/computer/telescience/unlinkFrom(mob/user, obj/buffer)
	if(telepad.linked)
		telepad.linked = null
	if(telepad)
		telepad = null
	return 1

//Plagiarized conveyor belt multi-tool code
/obj/machinery/computer/telescience/canClone(var/obj/machinery/T)
	return (istype(T, /obj/machinery/telepad) && get_dist(src, T) < 7)

/obj/machinery/computer/telescience/clone(var/obj/machinery/T)
	if(istype(T, /obj/machinery/telepad))
		telepad = T
		telepad.linked = src
		return 1

/obj/machinery/computer/telescience/process()
	if(!cell || (stat & (BROKEN|NOPOWER|FORCEDISABLE)) || !anchored)
		return

	var/used = cell.give(100)
	if (used)
		use_power(used * 2) // This used to use CELLRATE, but CELLRATE is fucking awful. feel free to fix this properly!
		SStgui.update_uis(src)

/obj/machinery/computer/telescience/attackby(obj/item/weapon/W, mob/user)
	if(..())
		return TRUE

	if(stat & BROKEN || !ispowercell(W) || !anchored)
		return FALSE

	if(cell)
		to_chat(user, "<span class='warning'>There is already a cell in \the [name].</span>")
		return TRUE

	if(user.drop_item(W, src, failmsg = TRUE))
		cell = W
		user.visible_message("[user] inserts a cell into \the [src].", "You insert a cell into \the [src].")
		SStgui.update_uis(src)

/obj/machinery/computer/telescience/tgui_interact(mob/user, datum/tgui/ui)
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		return
	if(!isAdminGhost(user) && (user.stat || user.restrained()))
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if (!ui)
		ui = new(user, src, "TelescienceConsole", name)
		ui.open()
	// Like the NanoUI window: no periodic refresh. process() pushes an update when the cell charges,
	// and every act or attackby updates it.
	ui.set_autoupdate(FALSE)

/obj/machinery/computer/telescience/ui_data(mob/user)
	var/list/data = list()
	var/requires_recalibration = null
	if(telepad)
		if(!telepad.teles_left && !telepad.infinite_teles)
			requires_recalibration = "REQUIRED"
		else if(telepad.teles_left && !telepad.infinite_teles)
			requires_recalibration = "NOT REQUIRED"
		else
			requires_recalibration = "NEVER REQUIRED"
	else
		requires_recalibration = "ERROR - TELEPAD NOT FOUND"

	var/list/cell_data = null
	if(cell)
		cell_data = list(
			"charge" = cell.charge,
			"maxcharge" = cell.maxcharge
		)
	data["pOffsetX"] = x_player_off
	data["pOffsetY"] = y_player_off
	data["coordx"] = x_co
	data["coordy"] = y_co
	data["coordz"] = z_co
	data["cell"] = cell_data
	data["recalibration_status"] = requires_recalibration
	return data

/obj/machinery/computer/telescience/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return

	if(action == "setPOffsetX")
		var/new_x = tgui_input_number(usr, "Please input desired X offset.", name, x_player_off, MAX_POFFSET, -MAX_POFFSET)
		if(isnull(new_x))
			return TRUE
		if(new_x < -MAX_POFFSET || new_x > MAX_POFFSET)
			to_chat(usr, "<span class='caution'>Error: Invalid X offset (-10 to 10)</span>")
		else
			x_player_off = new_x
		return TRUE

	if(action == "setPOffsetY")
		var/new_y = tgui_input_number(usr, "Please input desired Y offset.", name, y_player_off, MAX_POFFSET, -MAX_POFFSET)
		if(isnull(new_y))
			return TRUE
		if(new_y < -MAX_POFFSET || new_y > MAX_POFFSET)
			to_chat(usr, "<span class='caution'>Error: Invalid Y offset (-10 to 10)</span>")
		else
			y_player_off = new_y
		return TRUE

	if(action == "setx")
		var/new_x = tgui_input_number(usr, "Please input desired X coordinate.", name, x_co, MAX_X, MIN_X)
		if(isnull(new_x))
			return TRUE
		var/x_validate = new_x + x_off
		if(x_validate < MIN_X || x_validate > MAX_X)
			to_chat(usr, "<span class='caution'>Error: Invalid X coordinate.</span>")
		else
			x_co = new_x
		return TRUE

	if(action == "sety")
		var/new_y = tgui_input_number(usr, "Please input desired Y coordinate.", name, y_co, MAX_Y, MIN_Y)
		if(isnull(new_y))
			return TRUE
		var/y_validate = new_y + y_off
		if(y_validate < MIN_Y || y_validate > MAX_Y)
			to_chat(usr, "<span class='caution'>Error: Invalid Y coordinate.</span>")
		else
			y_co = new_y
		return TRUE

	if(action == "setz")
		var/highest_z = 1
		for(var/datum/virtual_z/vz in map.vLevels)
			highest_z = max(highest_z, vz.id)
		var/new_z = tgui_input_number(usr, "Please input desired Z coordinate.", name, z_co, highest_z, 1)
		if(isnull(new_z))
			return TRUE
		if(!can_target_vlevel(new_z))
			to_chat(usr, "<span class='caution'>Error: Invalid Z coordinate.</span>")
		else
			z_co = new_z
		return TRUE

	if(action == "send")
		if(cell && cell.charge>=teleport_cell_usage)
			teleport(usr, DIRECTION_SEND)
		return TRUE

	if(action == "receive")
		if(cell && cell.charge>=teleport_cell_usage)
			teleport(usr, DIRECTION_RECEIVE)
		return TRUE

	if(action == "eject_cell")
		if(cell)
			if (usr.put_in_hands(cell))
				usr.visible_message("<span class='notice'>[usr] removes the cell from \the [src].</span>", "<span class='notice'>You remove the cell from \the [src].</span>")
			else
				visible_message("<span class='notice'>\The [src] beeps as its cell is removed.</span>")
				cell.forceMove(get_turf(src))
			cell.add_fingerprint(usr)
			cell.updateicon()
			src.cell = null
			update_icon()
		return TRUE

	if(action == "recal")
		if(!telepad)
			to_chat(usr, "<span class='warning'>Error: No telepad linked.</span>")
			return TRUE
		telepad.RefreshParts()
		x_off = rand(-10,10)
		y_off = rand(-10,10)
		spark(telepad)
		to_chat(usr, "<span class='caution'>Calibration successful.</span>")
		return TRUE

	return FALSE

/// Whether the telepad may be aimed at the vLevel with this id: any but the system ones, the likes of CentCom, and those that forbid teleporting, such as hyperspace
/obj/machinery/computer/telescience/proc/can_target_vlevel(vlevel_id)
	for(var/datum/virtual_z/vz in map.vLevels)
		if(vz.id == vlevel_id)
			return vz.level_type != VZ_PROTECTED && (ignores_jamming || vz.teleJammed != VZ_TELEPORTATION_FORBIDDEN)
	return FALSE

/obj/machinery/computer/telescience/attack_paw(mob/user)
	to_chat(user, "You are too primitive to use this computer.")

/obj/machinery/computer/telescience/attack_hand(mob/user)
	tgui_interact(user)

/obj/machinery/computer/telescience/proc/fizzle()
	if (!telepad)
		return

	spark(telepad)
	visible_message("\The [telepad] weakly fizzles.", "you hear a weak fizzle", "\The [telepad] catches on fire!!!")

/obj/machinery/computer/telescience/proc/telefail()
	if(prob(95))
		fizzle()
		return

	if(prob(5))
		// Irradiate everyone in telescience!
		for(var/obj/machinery/telepad/E in machines)
			var/L = get_turf(E)
			spark(L)
			for(var/mob/living/carbon/human/M in viewers(L, null))
				M.apply_radiation(rand(10, 20), RAD_INTERNAL)
				to_chat(M, "<span class='warning'>You feel strange.</span>")
		return

	/* Lets not, for now.  - N3X
	if(prob(1))
		// AI CALL SHUTTLE I SAW RUNE, SUPER LOW CHANCE, CAN HARDLY HAPPEN
		for(var/mob/living/carbon/O in viewers(src, null))
			var/datum/game_mode/cult/temp = new
			O.show_message("<span class='warning'>The telepad flashes with a strange light, and you have a sudden surge of allegiance toward the true dark one!</span>", 2)
			O.mind.make_Cultist()
			temp.grant_runeword(O)
			sparks()
		return
	if(prob(1))
		// VIVA LA FUCKING REVOLUTION BITCHES, SUPER LOW CHANCE, CAN HARDLY HAPPEN
		for(var/mob/living/carbon/O in viewers(src, null))
			O.show_message("<span class='warning'>The telepad flashes with a strange light, and you see all kind of images flash through your mind, of murderous things Nanotrasen has done, and you decide to rebel!</span>", 2)
			O.mind.make_Rev()
			sparks()
		return
	*/

	if(prob(1))
		// The OH SHIT FUCK GOD DAMN IT LYNCH THE SCIENTISTS event.
		visible_message("<span class='warning'>The telepad changes colors rapidly, and opens a portal, and you see what your mind seems to think is the very threads that hold the pattern of the universe together, and an eerie sense of paranoia creeps into you.</span>")
		for(var/mob/living/carbon/O in viewers(src, null)) //I-IT'S A FEEEEATUUUUUUUREEEEE
			spacevine_infestation()
		spark(telepad)
		return

	if(prob(5))
		// HOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOONK
		for(var/mob/living/carbon/M in hearers(src, null))
			M << sound('sound/items/AirHorn.ogg')
			if(ishuman(M))
				var/mob/living/carbon/human/H = M
				if(H.earprot())
					continue
			to_chat(M, "<font color='red' size='7'>HONK</font>")
			M.sleeping = 0
			M.stuttering += 20
			M.ear_deaf += 30
			M.Knockdown(3)
			if(prob(30))
				M.Stun(10)
				M.Paralyse(4)
			else
				M.Jitter(500)
			spark(M)
		return

	if(prob(1))
		// They did the mash! (They did the monster mash!) The monster mash! (It was a graveyard smash!)
		spark(telepad)
		for(var/obj/machinery/telepad/E in machines)
			var/L = get_turf(E)
			var/static/list/blocked = list(
				/mob/living/simple_animal/hostile,
				/mob/living/simple_animal/hostile/alien/queen/large,
				/mob/living/simple_animal/hostile/retaliate,
				/mob/living/simple_animal/hostile/retaliate/clown,
				/mob/living/simple_animal/hostile/giant_spider/nurse
			)
			var/list/hostiles = existing_typesof(/mob/living/simple_animal/hostile) - blocked
			playsound(L, 'sound/effects/phasein.ogg', 100, 1, extrarange = 3, falloff = 5)
			for(var/mob/living/carbon/human/M in viewers(L, null))
				M.flash_eyes(visual = 1)
			var/chosen = pick(hostiles)
			var/mob/living/simple_animal/hostile/H = new chosen
			H.forceMove(L)
		return

	// If nothing got chosen after all still fizzle,
	// feedback is good.
	fizzle()

var/list/telesci_warnings = list(
	/obj/machinery/power/supermatter,
	/obj/machinery/the_singularitygen,
	/obj/item/weapon/grenade,
	/obj/item/device/transfer_valve,
	/obj/item/cannonball/fuse_bomb,
	/obj/item/device/onetankbomb,
	/obj/machinery/portable_atmospherics/canister
)

/obj/machinery/computer/telescience/proc/doteleport(mob/user, var/direction)
	if (!telepad)
		return
	if(!map.getVLevel(z_co)) // Deleted since it was entered
		visible_message("<span class='warning'>[bicon(src)] \The [src] buzzes: there is nothing at that Z coordinate.</span>")
		return

	var/trueX = x_co + x_off - x_player_off + get_world_x_offset(z_co)
	var/trueY = y_co + y_off - y_player_off + get_world_y_offset(z_co)
	var/datum/virtual_z/vz = map.getVLevel(z_co)
	trueX = clamp(vz.x(trueX), vz.x_min, vz.x_max)
	trueY = clamp(vz.y(trueY), vz.y_min, vz.y_max)

	var/turf/target = locate(trueX, trueY, vz.z())
	var/area/A=target.loc
	if(ignores_jamming ? A.jammed : teleport_jam_level(target))
		if(!telepad.amplifier || A.jammed==SUPER_JAMMED || vz.teleJammed==VZ_TELEPORTATION_FORBIDDEN)
			src.visible_message("<span class='warning'>[bicon(src)] \The [src] turns on and the lights dim. You can see a faint shape, but it loses focus and the telepad shuts off with a buzz.  Perhaps you need more signal strength?", "<span class='warning'>You hear something buzz.</span></span>")
			return

		if(prob(25))
			QDEL_NULL(telepad.amplifier)
			src.visible_message("[bicon(src)]<span class='notice'>You hear something shatter.</span>","[bicon(src)]<span class='notice'>You hear something shatter.</span>")
	spark(telepad, 5)
	flick("pad-beam", telepad)
	to_chat(user, "<span class='caution'>Teleport successful.</span>")
	spark(target, 5)
	var/turf/source = target
	var/turf/dest = get_turf(telepad)
	var/datum/virtual_z/vz_source = source.get_virtual_z()
	if(direction == DIRECTION_SEND)
		source = dest
		dest = target

	var/things = 0
	var/breadtype
	for(var/i in rand(1,3))
		if(telepad.arcanetampered) // i have done nothing but arcane tamper telepads for 3 days!
			breadtype = pick(typesof(/obj/item/weapon/reagent_containers/food/snacks/sliceable/bread))
			new breadtype(dest)
		if(arcanetampered)
			breadtype = pick(typesof(/obj/item/weapon/reagent_containers/food/snacks/sliceable/bread))
			new breadtype(dest)
	for(var/atom/movable/ROI in source)
		if(ROI.anchored)
			continue

		var/log = "[key_name(user)] teleported a [ROI] to [formatJumpTo(dest)] from [formatJumpTo(source)]"
		if(is_type_in_list(ROI,telesci_warnings))
			message_admins(log)

		log_admin(log)
		do_teleport(ROI, dest, 0, aijamming=ignores_jamming)
		if(vz.teleJammed==VZ_TELEPORTATION_EXPENSIVE || vz_source.teleJammed==VZ_TELEPORTATION_EXPENSIVE) //Ouch!
			if(isliving(user))
				var/mob/living/L = user
				if(prob(50))
					L.adjustCloneLoss(rand(5, 15))
					to_chat(L, "<span class='warning'>You feel your cells tearing apart as the telepad struggles to reconstruct you!</span>")
				if(prob(40))
					L.dizziness += rand(10, 30)
				if(prob(30) && ishuman(L))
					var/mob/living/carbon/human/H = L
					H.vomit()
		if(telepad.arcanetampered) // i have done nothing but arcane tamper telepads for 3 days!
			breadtype = pick(typesof(/obj/item/weapon/reagent_containers/food/snacks/sliceable/bread))
			new breadtype(dest)
		if(arcanetampered)
			breadtype = pick(typesof(/obj/item/weapon/reagent_containers/food/snacks/sliceable/bread))
			new breadtype(dest)
		if (++things > 10)
			break


/obj/machinery/computer/telescience/proc/teleport(mob/user, var/direction)
	if(x_co == null || y_co == null || z_co == null)
		to_chat(user, "<span class='caution'>Error: coordinates not set.</span>")
		telefail()
		return

	if (!cell)
		to_chat(user, "<span class='caution'>Error: no cell inserted.</span>")
		return

	if(cell.charge < teleport_cell_usage)
		to_chat(user, "<span class='caution'>Error: not enough buffer energy.</span>")
		return

	if(telepad?.linked != src)
		to_chat(user, "<span class='caution'>Error: No telepad linked.</span>")
		return

	cell.use(teleport_cell_usage)
	if(telepad.teles_left > 0)
		if(!telepad.infinite_teles)
			telepad.teles_left -= 1
		doteleport(user, direction)
	else
		telefail()

/obj/machinery/computer/telescience/npc_tamper_act(mob/living/L)
	x_player_off = rand(-MAX_POFFSET, MAX_POFFSET)
	y_player_off = rand(-MAX_POFFSET, MAX_POFFSET)

	x_co = rand(MIN_X, MAX_X)
	y_co = rand(MIN_Y, MAX_Y)
	var/datum/virtual_z/new_vz = pick(map.vLevels)
	if(new_vz && can_target_vlevel(new_vz.id))
		z_co = new_vz.id

	if (cell && cell.charge < teleport_cell_usage)
		var/direction = pick(DIRECTION_RECEIVE, DIRECTION_SEND)
		teleport(L, direction)

	SStgui.update_uis(src)

/obj/machinery/computer/telescience/centcomm
	ignores_jamming = TRUE

#undef DIRECTION_SEND
#undef DIRECTION_RECEIVE
