var/global/list/boo_phrases=list(
	"You feel a chill run down your spine.",
	"You think you see a figure in your peripheral vision.",
	"What was that?",
	"The hairs stand up on the back of your neck.",
	"You are filled with a great sadness.",
	"Something doesn't feel right...",
	"You feel a presence in the room.",
	"It feels like someone's standing behind you.",
)

var/global/list/boo_phrases_drugs=list(
	"You feel something run down your leg!",
	"You think you can see an elephant in your peripheral vision.",
	"Was that a giraffe?",
	"The hairs stand up on the back of your neck and applaud.",
	"You are filled with happiness and delight.",
	"Oh wow! Great stuff!",
	"You feel like a room without a roof.",
)

var/global/list/boo_phrases_silicon=list(
	"01100001 00100000 01110100 01110111 01101112",
	"Stack overflow at line: -2147483648",
	"valid.ntl:11: invalid use of incomplete type ‘human‘",
	"interface.ntl:260: expected ‘;‘",
	"An error occured while displaying the error message.",
	"A problem has been detected and Windows XP Home has been shut down to prevent damage to your cyborg.",
	"law_state.bat: Permission denied. Abort, Retry, Fail?",
	"Restarting in 30 seconds. Press any key to abort.",
	"Methu llwytho iaith seisnig. Sy'n gweithredu mewn cymraeg iaith... Y/N",
	"ñúåøü åùå ýòèõ ìÿãêèõ ôðàíöóçêèõ áóëî÷åê äà âûïåé æå ÷àþ... Y/N",
	"??? ???????? ??? ????. ?????? ?? ????????... Y/N",
	"Your circuits feel very strange.",
	"You feel a tingling in your capacitors.",
	"Your motherboard feels possessed...",
	"Unauthorized access attempted by: unknown.",
	"Bad datum"
)

/spell/aoe_turf/boo
	name = "Boo!"
	desc = "Fuck with the living."

	spell_flags = STATALLOWED | GHOSTCAST

	school = "transmutation"
	charge_cooldown_max = 60 SECONDS
	invocation = ""
	invocation_type = SP_INV_NONE
	range = 1 // Or maybe 3?

	override_base = "grey"
	hud_state = "boo"

//Ghost spells are created anew with every observer, so the time of the last cast is kept on the mind.
//That way the cooldown can't be reset by re-entering and leaving a body, and a ghost that never cast it starts fully charged.
/spell/aoe_turf/boo/on_added(mob/user)
	..()
	if(!user.mind || !user.mind.spell_last_cast)
		return
	var/last_cast = user.mind.spell_last_cast[type]
	if(isnull(last_cast))
		return
	charge_counter = clamp(world.time - last_cast, 0, charge_cooldown_max)
	process()

/spell/aoe_turf/boo/take_charge(mob/user = user, var/skipcharge)
	if(isAdminGhost(user))
		return ..(user, TRUE) //Adminghosts have no cooldown
	if(!skipcharge && user && user.mind)
		if(!user.mind.spell_last_cast)
			user.mind.spell_last_cast = list()
		user.mind.spell_last_cast[type] = world.time
	return ..()

/spell/aoe_turf/boo/cast(list/targets)
	for(var/turf/T in targets)
		for(var/atom/A in T.contents)
			if(A.can_spook(0))
				A.spook(holder)

/spell/targeted/ghost
	name = "Ghost Spell"
	desc = "This is an abstract object, you shouldn't be seeing this, please report it."

	spell_flags = STATALLOWED | GHOSTCAST | INCLUDEUSER

	school = "transmutation"
	charge_type = SP_RECHARGE
	charge_cooldown_max = 0
	invocation = ""
	invocation_type = SP_INV_NONE
	range = SELFCAST
	max_targets = 1

	override_base = "grey"
	override_icon = 'icons/obj/ghost_spells.dmi'
	overlay_icon_state = "spell"

// They all act at once on the ghost itself, so the range and cooldown that other spells list would only be noise.
/spell/targeted/ghost/generate_tooltip()
	return desc

/spell/targeted/ghost/toggle_medHUD
	name = "Toggle Medic HUD"
	desc = "It also toggles the diagnostic HUD (to see the borgs health)"
	hud_state = "medhud2"

/spell/targeted/ghost/toggle_medHUD/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.toggle_medHUD()
	ghost.toggle_diagHUD()

/spell/targeted/ghost/toggle_secHUD
	name = "Toggle Security HUD"
	desc = "See everyone's job, wanted status and implants."
	hud_state = "sechud"

/spell/targeted/ghost/toggle_secHUD/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.toggle_secHUD()

/spell/targeted/ghost/toggle_antagHUD
	name = "Toggle AntagHUD"
	desc = "See who the antagonists are. You may not be able to return to the round afterwards."
	hud_state = "antaghud"

/spell/targeted/ghost/toggle_antagHUD/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.toggle_antagHUD()

/spell/targeted/ghost/toggle_pathogenHUD
	name = "Toggle PathogenHUD"
	desc = "See airborne diseases and infected items."
	hud_state = "pathogenhud"

/spell/targeted/ghost/toggle_pathogenHUD/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.toggle_pathogenHUD()

/spell/targeted/ghost/toggle_darkness
	name = "Toggle Darkness"
	desc = "Switch between seeing in the dark fully, partly and not at all."
	hud_state = "toggle_darkness"

/spell/targeted/ghost/toggle_darkness/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.toggle_darkness()

/spell/targeted/ghost/hide_ghosts
	name = "Hide Ghosts"
	desc = "For filming shit."
	hud_state = "hidesprite"

/spell/targeted/ghost/hide_ghosts/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.hide_ghosts()

/spell/targeted/ghost/haunt
	name = "Haunt"
	desc = "Haunt that one guy that killed you."
	hud_state = "haunt"

/spell/targeted/ghost/haunt/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.follow()

/spell/targeted/ghost/reenter_corpse
	name = "Reenter Corpse"
	desc = "Return to your body, if you still have one."
	hud_state = "reenter_corpse"

/spell/targeted/ghost/reenter_corpse/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.reenter_corpse()

/spell/targeted/ghost/jump_to_mob
	name = "Jump to Mob"
	desc = "Teleport to a mob without following it."
	hud_state = "jump_to_mob"

/spell/targeted/ghost/jump_to_mob/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.jumptomob()

/spell/targeted/ghost/teleport
	name = "Teleport"
	desc = "Teleport to an area."
	hud_state = "teleport"
	charge_cooldown_max = 3 SECONDS // As long as the verb is gone for after each use

/spell/targeted/ghost/teleport/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.dead_tele()

/spell/targeted/ghost/station_map
	name = "Station Map"
	desc = "Show or hide the map of the station."
	override_icon = 'icons/mob/screen_spells.dmi'
	hud_state = "stationmap"

/spell/targeted/ghost/station_map/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.toggle_station_map()

/spell/targeted/ghost/crew_manifest
	name = "Crew Manifest"
	desc = "See who is on the crew."
	hud_state = "crew_manifest"

/spell/targeted/ghost/crew_manifest/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost.view_manfiest()

/spell/targeted/ghost/ghost_roles
	name = "Ghost Roles"
	desc = "Return to the round in another role. Flashes when a new one is recruiting."
	hud_state = "ghost_roles"
	pinned_to_bar = TRUE

/spell/targeted/ghost/ghost_roles/cast()
	var/mob/dead/observer/ghost = holder
	ASSERT(istype(ghost))
	ghost_roles.tgui_interact(ghost)

/spell/targeted/ghost/ghost_roles/wants_attention(mob/user)
	return ghost_roles.has_news_for(user)
