/*Typing indicators, when a mob uses the F3/F4 keys to bring the say/emote input boxes up this little buddy is
made and follows them around until they are done (or something bad happens), helps tell nearby people that 'hey!
I IS TYPIN'!'
*/

// Ported from Baystation12 : https://github.com/Baystation12/Baystation12

var/list/typing_indicators = list() // Every shared indicator, keyed by icon_state. Filled by init_typing_indicators().

/atom/movable/typing_indicator
	icon = 'icons/mob/talk.dmi'
	icon_state = TYPING_INDICATOR_DEFAULT
	vis_flags = VIS_INHERIT_ID

/atom/movable/typing_indicator/Destroy()
	stack_trace("Something deleted a shared typing indicator. Probably not intended.")
	return ..()

/proc/init_typing_indicators()
	for(var/state in list(TYPING_INDICATOR_DEFAULT, TYPING_INDICATOR_SILICON))
		var/atom/movable/typing_indicator/indicator = new
		indicator.icon_state = state
		typing_indicators[state] = indicator

/mob
	var/atom/movable/typing_indicator/typing_indicator_active = null
	var/typing_indicator_token = 0 // Bumped on every create, so a stale removal timer can tell it was superseded.

/mob/proc/get_typing_indicator_state()
	return TYPING_INDICATOR_DEFAULT

/mob/proc/create_typing_indicator()
	typing_indicator_token++
	if(client && !stat && client.prefs.get_pref(/datum/preference_setting/toggle/typing_indicator) && src.is_visible() && isturf(src.loc))
		remove_typing_indicator()
		var/atom/movable/typing_indicator/indicator = typing_indicators[get_typing_indicator_state()] || typing_indicators[TYPING_INDICATOR_DEFAULT]
		typing_indicator_active = indicator
		vis_contents |= indicator

/mob/proc/remove_typing_indicator()
	if(typing_indicator_active)
		vis_contents -= typing_indicator_active
		typing_indicator_active = null

// Shows the indicator, then hides it after duration unless it was shown again in the meantime.
/mob/proc/show_typing_indicator_for(duration)
	create_typing_indicator()
	var/token = typing_indicator_token
	spawn(duration)
		if(typing_indicator_token == token)
			remove_typing_indicator()

/mob/Logout()
	remove_typing_indicator()
	. = ..()

/mob/verb/say_wrapper()
	set name = ".Say"
	set hidden = 1
	show_typing_indicator_for(1 MINUTES)

/mob/verb/me_wrapper()
	set name = ".Me"
	set hidden = 1
	show_typing_indicator_for(1 MINUTES)
