/*Typing indicators, when a mob uses the F3/F4 keys to bring the say/emote input boxes up this little buddy is
made and follows them around until they are done (or something bad happens), helps tell nearby people that 'hey!
I IS TYPIN'!'
*/

// Ported from Baystation12 : https://github.com/Baystation12/Baystation12

#define TYPING_INDICATOR_DEFAULT "talking"
#define TYPING_INDICATOR_SILICON "hR0"

var/atom/movable/typing_indicator/typing_indicator
var/list/typing_indicators = list() // Non-default indicators, keyed by icon_state.

/atom/movable/typing_indicator
	icon = 'icons/mob/talk.dmi'
	icon_state = TYPING_INDICATOR_DEFAULT
	vis_flags = VIS_INHERIT_ID

/atom/movable/typing_indicator/Destroy()
	stack_trace("Something deleted the global typing indicator. Probably not intended.")
	return ..()

/mob
	var/atom/movable/typing_indicator/typing_indicator_active = null

/mob/proc/get_typing_indicator_state()
	return TYPING_INDICATOR_DEFAULT

/mob/proc/create_typing_indicator()
	if(client && !stat && client.prefs.get_pref(/datum/preference_setting/toggle/typing_indicator) && src.is_visible() && isturf(src.loc))
		remove_typing_indicator()
		var/state = get_typing_indicator_state()
		var/atom/movable/typing_indicator/indicator
		if(state == TYPING_INDICATOR_DEFAULT)
			indicator = typing_indicator
		else
			indicator = typing_indicators[state]
			if(!indicator)
				indicator = new
				indicator.icon_state = state
				typing_indicators[state] = indicator
		typing_indicator_active = indicator
		vis_contents |= indicator

/mob/proc/remove_typing_indicator()
	if(typing_indicator_active)
		vis_contents -= typing_indicator_active
		typing_indicator_active = null

/mob/Logout()
	remove_typing_indicator()
	. = ..()

/mob/verb/say_wrapper()
	set name = ".Say"
	set hidden = 1
	create_typing_indicator()
	spawn(1 MINUTES)
		remove_typing_indicator()

/mob/verb/me_wrapper()
	set name = ".Me"
	set hidden = 1
	create_typing_indicator()
	spawn(1 MINUTES)
		remove_typing_indicator()
