#define STICKER_ART_HALFSIZE 7

#define STICKER_MAX_PER_HOST 8

// Keeps a sticker sitting on the silhouette visible.
#define STICKER_SIDE_DEPTH_EPSILON 0.000001
// A body seen side-on is about half as wide as seen from the front.
#define STICKER_BODY_DEPTH_RATIO 0.5
// A sticker is never exactly on the flank, so turning the host around always hides it.
#define STICKER_MAX_WRAP_ANGLE 80
// A click lands on the middle of a pixel, half a pixel short of the edge where the art is drawn.
#define STICKER_CLICK_BIAS 0.5
// The bias leaves the attach offset on a .5 tie, which float noise would round either way.
#define STICKER_TIE_NUDGE 0.001

/atom/var/list/stuck_stickers

// Lets heat sources skip walking turf contents when nothing anywhere is stuck.
var/global/stuck_sticker_count = 0

// Shared by stickers and glued paperwork. Not on /obj/item, where stickybomb has its own stuck_to.
/obj/item/weapon/var/atom/stuck_to
// FALSE for paperwork: acetone should free it rather than destroy it.
/obj/item/weapon/var/unstick_destroys = TRUE
/obj/item/weapon/var/stick_art_halfsize = STICKER_ART_HALFSIZE
/obj/item/weapon/var/stuck_scale = 1
/obj/item/weapon/var/stuck_px = 0
/obj/item/weapon/var/stuck_py = 0
/obj/item/weapon/var/stuck_body_angle
/obj/item/weapon/var/stuck_face_dir
/obj/item/weapon/var/stuck_dir
/obj/item/weapon/var/stuck_follows_facing = FALSE
// Host body on the sticker's row, measured from its sprite.
/obj/item/weapon/var/stuck_icon_center = 0
/obj/item/weapon/var/stuck_front_center = 0
/obj/item/weapon/var/stuck_half_width = 0
/obj/item/weapon/var/stuck_side_center = 0
/obj/item/weapon/var/stuck_half_depth = 0
/obj/item/weapon/var/stuck_sprite_icon
/obj/item/weapon/var/stuck_sprite_state

/obj/item/weapon/Destroy()
	detach_from_host()
	return ..()

/obj/item/weapon/proc/stuck_is_clickable()
	return FALSE

// A stuck item is in nullspace, so range checks have to use its host instead.
/obj/item/weapon/Adjacent(atom/neighbor, recurse = 1)
	if(stuck_to)
		return stuck_to.Adjacent(neighbor)
	return ..()

/obj/item/weapon/get_examine_spot()
	return stuck_to || src

// Nothing can be thrown or fired at nullspace, so those clicks go to the host. Shift-click still examines the stuck item.
/obj/item/weapon/Click(location, control, params)
	if(stuck_to && (usr.in_throw_mode || !Adjacent(usr)))
		var/list/modifiers = params2list(params)
		if(!modifiers["shift"])
			return stuck_to.Click(location, control, params)
	return ..()

// The school glue timer must not drop a stuck item off on its own.
/obj/item/weapon/unglue()
	if(stuck_to)
		return 0
	return ..()

/obj/item/weapon/proc/on_stuck(mob/user)
	return

/obj/item/weapon/proc/on_unstuck(atom/host)
	return

// Nullspace, not the host's contents: containers dump contents when opened, and storage would count this as an item.
/obj/item/weapon/proc/detach_from_host()
	if(!stuck_to)
		return
	var/atom/host = stuck_to
	stuck_to = null
	host.sticker_vis_remove(src)
	LAZYREMOVE(host.stuck_stickers, src)
	host.unregister_event(/event/destroyed, src, nameof(src::on_host_destroyed()))
	host.unregister_event(/event/after_move, src, nameof(src::update_stuck_facing()))
	stuck_sticker_count--
	pixel_x = initial(pixel_x)
	pixel_y = initial(pixel_y)
	layer = initial(layer)
	vis_flags = initial(vis_flags)
	mouse_opacity = initial(mouse_opacity)
	invisibility = initial(invisibility)
	transform = null
	stuck_px = initial(stuck_px)
	stuck_py = initial(stuck_py)
	stuck_body_angle = initial(stuck_body_angle)
	stuck_face_dir = initial(stuck_face_dir)
	stuck_dir = initial(stuck_dir)
	stuck_follows_facing = initial(stuck_follows_facing)
	stuck_icon_center = initial(stuck_icon_center)
	stuck_front_center = initial(stuck_front_center)
	stuck_half_width = initial(stuck_half_width)
	stuck_side_center = initial(stuck_side_center)
	stuck_half_depth = initial(stuck_half_depth)
	stuck_sprite_icon = null
	stuck_sprite_state = null
	on_unstuck(host)

/obj/item/weapon/proc/on_host_destroyed(atom/thing)
	if(!unstick_destroys)
		dissolve_while_stuck()
		return
	qdel(src)

/obj/item/weapon/proc/unstick(mob/user)
	if(!stuck_to)
		return
	detach_from_host()
	user.put_in_hands(src)

/obj/item/weapon/proc/try_peel_glued(mob/user)
	if(!stuck_to)
		return FALSE
	var/atom/host = stuck_to
	detach_from_host()
	unglue()
	user.put_in_hands(src)
	to_chat(user, "<span class='notice'>You peel \the [src] off \the [host].</span>")
	add_fingerprint(user)
	return TRUE

/obj/item/weapon/proc/attempt_glue_stick(atom/target, mob/user, click_parameters)
	if(current_glue_state == GLUE_STATE_NONE || stuck_to)
		return FALSE
	var/refusal = get_stick_refusal(target, user)
	if(refusal)
		if(user)
			to_chat(user, "<span class='warning'>\The [src] can't stick to [refusal]!</span>")
		return TRUE
	if(!user || !user.Adjacent(target))
		return TRUE
	stick_to(target, user, click_parameters)
	return TRUE

// Pulled crates and one-direction sprites change dir without turning their art.
/atom/proc/stuck_items_follow_facing()
	return FALSE

/mob/stuck_items_follow_facing()
	return get_icon_dir_count(icon, icon_state) > 1

/atom/proc/sticker_vis_add(obj/item/S)
	if(ismovable(src))
		var/atom/movable/AM = src
		AM.vis_contents += S
	else if(isturf(src))
		var/turf/T = src
		T.vis_contents += S

/atom/proc/sticker_vis_remove(obj/item/S)
	if(ismovable(src))
		var/atom/movable/AM = src
		AM.vis_contents -= S
	else if(isturf(src))
		var/turf/T = src
		T.vis_contents -= S

/obj/item/weapon/sticker
	name = "sticker"
	desc = "A small adhesive sticker."
	icon = 'goon/icons/obj/stickers.dmi'
	icon_state = "gold_star"
	w_class = W_CLASS_TINY
	throwforce = 0
	throw_speed = 3
	throw_range = 7
	starting_materials = list(MAT_CARDBOARD = 2)
	w_type = RECYK_WOOD
	attack_verb = list("flicks")
	var/stick_chance_on_throw = 50

/obj/item/weapon/sticker/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(istype(target, /obj/item/weapon/storage/fancy/sticker_dispenser))
		var/obj/item/weapon/storage/fancy/sticker_dispenser/D = target
		if(D.can_be_inserted(src, 1))
			return 0
		D.can_be_inserted(src, 0) // show the dispenser's own refusal (full, wrong type, ...) instead of a sticking one
		return 1
	afterattack(target, user, proximity_flag, click_parameters)
	return 1

/obj/item/weapon/sticker/afterattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!proximity_flag || stuck_to)
		return
	var/refusal = get_stick_refusal(target, user)
	if(refusal)
		to_chat(user, "<span class='warning'>You can't stick \the [src] onto [refusal]!</span>")
		return
	if(!user.Adjacent(target))
		return
	stick_to(target, user, click_parameters)

/obj/item/weapon/proc/get_stick_refusal(atom/target, mob/user)
	if(!target || isarea(target))
		return "that"
	if(istype(target, /obj/abstract))
		return "that"
	if(target == src)
		return "itself"
	if(istype(target, /obj/item/weapon/sticker))
		return "a sticker"
	if(istype(target, /obj/item/weapon/storage/fancy/sticker_dispenser))
		return "the dispenser"
	if(istype(target, /obj/item/weapon))
		var/obj/item/weapon/W = target
		if(W.stuck_to)
			return "something already stuck down"
	if(length(target.stuck_stickers) >= STICKER_MAX_PER_HOST)
		return "anything else"
	return null

/obj/item/weapon/proc/stick_to(atom/target, mob/user, click_parameters)
	var/px = 0
	var/py = 0
	if(click_parameters)
		var/list/pl = params2list(click_parameters)
		if(pl["icon-x"] && pl["icon-y"])
			// Offsets are from the sticker's own centre, and the clamp keeps its art inside the host's icon, which can be bigger than a tile.
			var/icon/host_frame = get_icon_frame(target.icon, target.icon_state, SOUTH)
			var/half = WORLD_ICON_SIZE/2
			px = clamp(text2num(pl["icon-x"]) - half, stick_art_halfsize - half, host_frame.Width() - stick_art_halfsize - half)
			py = clamp(text2num(pl["icon-y"]) - half, stick_art_halfsize - half, host_frame.Height() - stick_art_halfsize - half)
	if(user && loc == user)
		var/prior_cant_drop = cant_drop
		cant_drop = FALSE // glued paperwork can't otherwise leave the hand
		if(!user.drop_item(src, null, force_drop = FALSE, failmsg = TRUE))
			cant_drop = prior_cant_drop
			return
	forceMove(null)
	attach_to_host(target, px, py)
	if(user)
		add_fingerprint(user)
	playsound(target, 'sound/items/poster_being_created.ogg', 25, 1)
	announce_stick(target, user)
	log_stick(target, user)
	on_stuck(user)

// vis_contents rather than overlays, since many update_icon() procs wipe overlays.
// FLOAT_LAYER keeps it above the host even when the host's layer changes.
/obj/item/weapon/proc/attach_to_host(atom/target, px, py)
	stuck_to = target
	stuck_px = px
	stuck_py = py
	stuck_face_dir = null
	stuck_dir = target.dir
	LAZYADD(target.stuck_stickers, src)
	target.register_event(/event/destroyed, src, nameof(src::on_host_destroyed()))
	target.register_event(/event/after_move, src, nameof(src::update_stuck_facing()))
	measure_stuck_body()
	stuck_sticker_count++
	if(stuck_scale != 1)
		transform = matrix(stuck_scale, 0, 0, 0, stuck_scale, 0)
	vis_flags |= VIS_INHERIT_PLANE
	layer = FLOAT_LAYER
	update_stuck_facing()
	stuck_to.sticker_vis_add(src)

// The row the sticker is on sets the width, so a head sticker wraps around the head rather than the shoulders.
/obj/item/weapon/proc/measure_stuck_body()
	var/atom/host = stuck_to
	stuck_sprite_icon = host.icon
	stuck_sprite_state = host.icon_state
	stuck_follows_facing = host.stuck_items_follow_facing()
	if(!stuck_follows_facing)
		return
	var/row = stuck_py + WORLD_ICON_SIZE/2
	var/list/extents = list()
	for(var/view_dir in list(SOUTH, EAST))
		var/icon/frame = get_icon_frame(host.icon, host.icon_state, view_dir)
		var/first = 0
		var/last = 0
		// A row the sprite doesn't reach in this view is swapped for the nearest one the sticker's art covers.
		for(var/probe in 0 to stick_art_halfsize * 2)
			var/distance = round((probe + 1) / 2)
			var/probe_row = row + (probe % 2 ? distance : -distance)
			if(probe_row < 1 || probe_row > frame.Height())
				continue
			for(var/x in 1 to frame.Width())
				if(frame.GetPixel(x, probe_row))
					if(!first)
						first = x
					last = x
			if(first)
				break
		extents += list(list(first, last, frame.Width()))
	var/list/front = extents[1]
	var/list/side = extents[2]
	stuck_icon_center = (front[3] - WORLD_ICON_SIZE) / 2
	if(front[1] && side[1])
		stuck_front_center = (front[1] - 1 + front[2] - front[3]) / 2
		stuck_half_width = (front[2] - front[1] + 1) / 2
		stuck_side_center = (side[1] - 1 + side[2] - side[3]) / 2
		stuck_half_depth = (side[2] - side[1] + 1) / 2
	else
		// Off the silhouette in some view: wrap around a body as wide as the sticker can sit, in the middle of the icon.
		stuck_front_center = 0
		stuck_side_center = 0
		stuck_half_width = WORLD_ICON_SIZE/2 - stick_art_halfsize
		stuck_half_depth = stuck_half_width * STICKER_BODY_DEPTH_RATIO
	// The click was made on the facing the sticker was stuck in, so a later re-measure keeps the same spot on the body.
	var/turn = dir2angle(SOUTH) - dir2angle(stuck_dir)
	var/center = stuck_icon_center + stuck_front_center * cos(turn) + stuck_side_center * sin(turn)
	var/axial = stuck_half_width * cos(turn)
	var/lateral = stuck_half_depth * sin(turn)
	var/projection = sqrt(axial * axial + lateral * lateral)
	stuck_body_angle = clamp(arcsin(clamp((stuck_px - STICKER_CLICK_BIAS - center) / projection, -1, 1)), -STICKER_MAX_WRAP_ANGLE, STICKER_MAX_WRAP_ANGLE) - Atan2(axial, lateral)

/obj/item/weapon/proc/update_stuck_facing()
	if(!stuck_to)
		return
	var/atom/host = stuck_to
	var/sprite_changed = host.icon != stuck_sprite_icon || host.icon_state != stuck_sprite_state
	if(!sprite_changed && stuck_face_dir && host.dir == stuck_face_dir)
		return
	if(sprite_changed)
		measure_stuck_body()
	stuck_face_dir = host.dir
	var/visible = TRUE
	if(stuck_follows_facing)
		var/turn = dir2angle(SOUTH) - dir2angle(host.dir)
		var/offset = stuck_icon_center + stuck_front_center * cos(turn) + stuck_side_center * sin(turn) + stuck_half_width * sin(stuck_body_angle) * cos(turn) + stuck_half_depth * cos(stuck_body_angle) * sin(turn)
		pixel_x = round(offset + STICKER_TIE_NUDGE, 1)
		var/normal = cos(stuck_body_angle) * cos(turn) / stuck_half_depth - sin(stuck_body_angle) * sin(turn) / stuck_half_width
		visible = normal >= -STICKER_SIDE_DEPTH_EPSILON
	else
		pixel_x = stuck_px
	pixel_y = stuck_py
	invisibility = visible ? initial(invisibility) : INVISIBILITY_MAXIMUM
	mouse_opacity = visible && stuck_is_clickable() ? initial(mouse_opacity) : 0

// For sprite or facing changes that don't raise after_move.
/atom/proc/update_stuck_items()
	for(var/obj/item/weapon/S in stuck_stickers)
		S.update_stuck_facing()

/obj/item/weapon/proc/announce_stick(atom/target, mob/user)
	if(!user)
		return
	if(ismob(target))
		var/mob/M = target
		M.visible_message("<span class='notice'>[user] sticks \a [src] onto [M].</span>", "<span class='notice'>[user] sticks \a [src] onto you!</span>")
		if(M != user)
			to_chat(user, "<span class='notice'>You stick \the [src] onto [M].</span>")
	else
		user.visible_message("<span class='notice'>[user] sticks \a [src] onto [target].</span>", "<span class='notice'>You stick \the [src] onto [target].</span>")

/obj/item/weapon/proc/log_stick(atom/target, mob/user)
	if(!user || !ismob(target))
		return
	add_logs(user, target, "stuck [src] onto")

// throw_impact can run more than once per throw; stuck_to guards against sticking twice.
/obj/item/weapon/sticker/throw_impact(atom/hit_atom, speed, mob/user)
	. = ..()
	if(QDELETED(src) || stuck_to)
		return
	if(get_stick_refusal(hit_atom, user))
		return
	if(!prob(stick_chance_on_throw))
		return
	stick_to(hit_atom, user)

/obj/item/weapon/proc/destroy_while_stuck()
	if(!stuck_to)
		return
	qdel(src)

// Sets the glue state directly because unglue() only clears school glue, and acetone strips superglue too.
/obj/item/weapon/proc/dissolve_while_stuck()
	if(unstick_destroys)
		destroy_while_stuck()
		return
	var/atom/host = stuck_to
	if(!host)
		return
	detach_from_host()
	forceMove(get_turf(host))
	current_glue_state = GLUE_STATE_NONE
	cant_drop = FALSE
	if("glue" in blood_DNA)
		clean_blood()

/mob/living/proc/clear_stuck_stickers()
	if(!stuck_stickers)
		return
	for(var/obj/item/weapon/S in stuck_stickers.Copy())
		S.destroy_while_stuck()

/mob/living/proc/dissolve_stuck_stickers()
	if(!stuck_stickers)
		return
	for(var/obj/item/weapon/S in stuck_stickers.Copy())
		S.dissolve_while_stuck()

// Runs every fire tick, so it bails out early when nothing anywhere is stuck.
/turf/proc/destroy_heat_stuck_stickers(temperature)
	if(!stuck_sticker_count || temperature <= T0C + 120)
		return
	if(length(stuck_stickers))
		for(var/obj/item/weapon/S in stuck_stickers.Copy())
			S.destroy_while_stuck()
	for(var/atom/movable/AM in src)
		if(length(AM.stuck_stickers))
			for(var/obj/item/weapon/S in AM.stuck_stickers.Copy())
				S.destroy_while_stuck()

/obj/item/weapon/storage/fancy/sticker_dispenser
	name = "sticker dispenser"
	icon = 'icons/obj/stickers.dmi'
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/stickers.dmi', "right_hand" = 'icons/mob/in-hand/right/stickers.dmi')
	w_type = RECYK_MISC
	starting_materials = list(MAT_CARDBOARD = 50)
	var/full_icon_state = "postit_pad"
	var/empty_icon_state = "postit_pad_empty"

// Dispensers only hold tiny items, so the weight cap just matches the slot count.
/obj/item/weapon/storage/fancy/sticker_dispenser/New()
	..()
	max_combined_w_class = storage_slots

/obj/item/weapon/storage/fancy/sticker_dispenser/update_icon()
	icon_state = contents.len ? full_icon_state : empty_icon_state

/obj/item/weapon/storage/fancy/sticker_dispenser/attack_self(mob/user)
	take_one(user)

/obj/item/weapon/storage/fancy/sticker_dispenser/attack_hand(mob/user)
	if(user.get_inactive_hand() == src)
		take_one(user)
		return
	..()

/obj/item/weapon/storage/fancy/sticker_dispenser/proc/take_one(mob/user)
	var/obj/item/weapon/sticker/S = locate() in contents
	if(!S)
		to_chat(user, "<span class='notice'>\The [src] is empty.</span>")
		return
	remove_from_storage(S, null)
	if(user.put_in_hands(S))
		to_chat(user, "<span class='notice'>You take \a [S] from \the [src].</span>")
	else
		to_chat(user, "<span class='notice'>\The [S] falls out of \the [src] since your hands are full.</span>")

/obj/item/weapon/sticker/decorative
	name = "gold star sticker"
	desc = "A shiny gold star. Nice work!"
	icon_state = "gold_star"

/obj/item/weapon/sticker/decorative/heart
	name = "heart sticker"
	desc = "A little red heart sticker."
	icon_state = "rheart"

/obj/item/weapon/sticker/decorative/heart_pink
	name = "pink heart sticker"
	desc = "A little pink heart sticker."
	icon_state = "heart"

/obj/item/weapon/sticker/decorative/heart_purple
	name = "purple heart sticker"
	desc = "A little purple heart sticker."
	icon_state = "pheart"

/obj/item/weapon/sticker/decorative/heart_black
	name = "black heart sticker"
	desc = "A little black heart sticker."
	icon_state = "bheart"

/obj/item/weapon/sticker/decorative/heart_white
	name = "white heart sticker"
	desc = "A little white heart sticker."
	icon_state = "wheart"

/obj/item/weapon/sticker/decorative/smile
	name = "smiley sticker"
	desc = "A cheerful smiling face."
	icon_state = "smile"

/obj/item/weapon/sticker/decorative/smile/grin
	desc = "A face with a big toothy grin."
	icon_state = "smile2"

/obj/item/weapon/sticker/decorative/frown
	name = "frowny sticker"
	desc = "A disappointed little face."
	icon_state = "frown"

/obj/item/weapon/sticker/decorative/frown/grimace
	desc = "A face gritting its teeth."
	icon_state = "frown2"

/obj/item/weapon/sticker/decorative/cool
	name = "cool sticker"
	desc = "A smiley face in sunglasses."
	icon_state = "cool"

/obj/item/weapon/sticker/decorative/skull
	name = "skull sticker"
	desc = "A grinning skull. Spooky."
	icon_state = "skull"

/obj/item/weapon/sticker/decorative/no
	name = "no sticker"
	desc = "A red circle with a slash through it. Means no."
	icon_state = "no"

/obj/item/weapon/sticker/decorative/arrow_left
	name = "left arrow sticker"
	desc = "A green arrow, pointing left."
	icon_state = "Larrow"

/obj/item/weapon/sticker/decorative/arrow_right
	name = "right arrow sticker"
	desc = "A green arrow, pointing right."
	icon_state = "Rarrow"

/obj/item/weapon/sticker/decorative/moon
	name = "moon sticker"
	desc = "A pale blue crescent moon."
	icon_state = "moon"

/obj/item/weapon/sticker/decorative/sun
	name = "sun sticker"
	desc = "A bright little sun."
	icon_state = "sun"

/obj/item/weapon/sticker/decorative/cloud
	name = "cloud sticker"
	desc = "A soft fluffy cloud."
	icon_state = "cloud"

/obj/item/weapon/sticker/decorative/lightning
	name = "lightning bolt sticker"
	desc = "A jagged bolt of lightning."
	icon_state = "lightning"

/obj/item/weapon/sticker/decorative/rainbow
	name = "rainbow sticker"
	desc = "A cheerful little rainbow."
	icon_state = "rainbow"

/obj/item/weapon/sticker/decorative/snowflake
	name = "snowflake sticker"
	desc = "No two are alike."
	icon_state = "snowflake"

/obj/item/weapon/sticker/decorative/umbrella
	name = "umbrella sticker"
	desc = "A red and white umbrella."
	icon_state = "umbrella"

/obj/item/weapon/sticker/decorative/balloon
	name = "balloon sticker"
	desc = "A red balloon on a string."
	icon_state = "balloon"

/obj/item/weapon/sticker/decorative/banana
	name = "banana sticker"
	desc = "A curved yellow banana."
	icon_state = "banana"

/obj/item/weapon/sticker/decorative/strawberry
	name = "strawberry sticker"
	desc = "A ripe red strawberry."
	icon_state = "strawberry"

/obj/item/weapon/sticker/decorative/melon
	name = "melon sticker"
	desc = "A juicy slice of watermelon."
	icon_state = "melon"

/obj/item/weapon/sticker/decorative/clover
	name = "clover sticker"
	desc = "A four-leaf clover, for luck."
	icon_state = "clover"

/obj/item/weapon/sticker/decorative/horseshoe
	name = "horseshoe sticker"
	desc = "A lucky horseshoe."
	icon_state = "horseshoe"

/obj/item/weapon/sticker/decorative/bee
	name = "bee sticker"
	desc = "A fuzzy little bee."
	icon_state = "bee"

/obj/item/weapon/sticker/decorative/butterfly
	name = "butterfly sticker"
	desc = "A butterfly with pale blue wings."
	icon_state = "butterfly"

/obj/item/weapon/sticker/decorative/fish
	name = "fish sticker"
	desc = "A little blue fish."
	icon_state = "fish"

/obj/item/weapon/sticker/decorative/flower
	name = "flower sticker"
	desc = "A small white flower."
	icon_state = "flower"

/obj/item/weapon/sticker/decorative/flame
	name = "flame sticker"
	desc = "A flickering little flame."
	icon_state = "flame"

/obj/item/weapon/sticker/decorative/rocket
	name = "rocket sticker"
	desc = "A rocket, blasting off."
	icon_state = "rocket"

/obj/item/weapon/sticker/decorative/music
	name = "music note sticker"
	desc = "A single musical note."
	icon_state = "music"

/obj/item/weapon/sticker/decorative/peace
	name = "peace sticker"
	desc = "A rainbow peace sign."
	icon_state = "peace"

/obj/item/weapon/sticker/decorative/bow
	name = "bow sticker"
	desc = "A little pink bow."
	icon_state = "bow"

/obj/item/weapon/sticker/decorative/gem
	name = "gem sticker"
	desc = "A sparkling blue gem. Sadly, just a sticker."
	icon_state = "gem"

/obj/item/weapon/sticker/decorative/nt
	name = "NT logo sticker"
	desc = "A small Nanotrasen logo sticker."
	icon_state = "nt"

/obj/item/weapon/sticker/decorative/googly
	name = "googly eye sticker"
	desc = "A single googly eye. Put it on everything."
	icon_state = "googly1"

/obj/item/weapon/sticker/decorative/googly_angry
	name = "angry googly eye sticker"
	desc = "A googly eye under a furious eyebrow."
	icon_state = "googly_angerL"

/obj/item/weapon/sticker/decorative/sparkle
	name = "sparkle sticker"
	desc = "A small glittering sparkle."
	icon_state = "shine1"

#undef STICKER_ART_HALFSIZE
#undef STICKER_MAX_PER_HOST
#undef STICKER_SIDE_DEPTH_EPSILON
#undef STICKER_BODY_DEPTH_RATIO
#undef STICKER_MAX_WRAP_ANGLE
#undef STICKER_CLICK_BIAS
