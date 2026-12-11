// Mirrors show a live reflection of the mobs standing on their turf.
//
// The reflection is a KEEP_TOGETHER holder in the mirror's vis_contents, cut down to the glass by an alpha
// mask filter. A KEEP_TOGETHER group only takes in children on its own plane: BYOND draws a child on any
// other plane separately, outside the group and outside its filters. Mobs sit on HUMAN_PLANE, MOB_PLANE and
// the like, so putting the mob itself in vis_contents draws it whole and unmasked over the wall.
//
// Each reflected atom gets a proxy instead, carrying a copy of its appearance with the copy and every overlay
// moved onto the holder's plane. The copy can also be turned and flipped the way a mirror shows you, which a
// vis_contents link can't do. Copies don't follow changes on their own, so the mirror rebuilds them when the
// mob turns, and polls for other changes while any living mob stands in front of it.

var/list/mirror_mask_states

/obj/abstract/mirror_reflection
	name = ""
	plane = FLOAT_PLANE
	layer = FLOAT_LAYER
	appearance_flags = KEEP_TOGETHER|PIXEL_SCALE
	vis_flags = VIS_INHERIT_ID
	mouse_opacity = 0

/obj/abstract/mirror_reflection/proxy
	appearance_flags = PIXEL_SCALE

/obj/structure/mirror
	/// Opacity of the reflection over the glass. Below 255 so the glass sheen shows through.
	var/reflection_alpha = 210
	/// Shifts reflected sprites down so the glass frames a head and shoulders.
	var/reflection_offset_y = -5
	var/obj/abstract/mirror_reflection/reflection
	/// Reflected atom => its proxy in the reflection
	var/list/reflected
	/// Reflected atom => the appearance its proxy was last built from
	var/list/reflected_appearances
	var/turf/watched_turf

/obj/structure/mirror/initialize(mapload)
	. = ..()
	reflection = new
	reflection.alpha = reflection_alpha
	register_event(/event/moved, src, nameof(src::on_mirror_moved()))
	watch_turf(loc)

/obj/structure/mirror/Destroy()
	unregister_event(/event/moved, src, nameof(src::on_mirror_moved()))
	watch_turf(null)
	QDEL_NULL(reflection)
	..()

/obj/structure/mirror/proc/watch_turf(turf/T)
	if(!isturf(T))
		T = null
	if(watched_turf != T)
		if(watched_turf)
			watched_turf.unregister_event(/event/entered, src, nameof(src::on_turf_entered()))
			watched_turf.unregister_event(/event/exited, src, nameof(src::on_turf_exited()))
		watched_turf = T
		if(watched_turf)
			watched_turf.register_event(/event/entered, src, nameof(src::on_turf_entered()))
			watched_turf.register_event(/event/exited, src, nameof(src::on_turf_exited()))
	update_reflection()

/// Rebuilds the whole reflection. Call after anything that changes what the mirror can show.
/obj/structure/mirror/proc/update_reflection()
	for(var/atom/movable/AM in reflected)
		stop_reflecting(AM)
	var/mask_state = get_mask_state()
	if(watched_turf && reflection && mask_state)
		reflection.filters = filter(type = "alpha", icon = icon('icons/obj/mirror_masks.dmi', mask_state))
		for(var/atom/movable/AM in watched_turf)
			if(can_reflect(AM))
				start_reflecting(AM)
	update_processing()

/// Polls while a living mob stands in front of the glass: one that isn't reflected yet may become
/// reflectable (a vampire maturing) or may have arrived without the turf's entered event (a raw loc change).
/obj/structure/mirror/proc/update_processing()
	if(length(reflected) || (watched_turf && reflection && get_mask_state() && (locate(/mob/living) in watched_turf)))
		fast_objects |= src
	else
		fast_objects -= src

/// The mask for the glass in our current sprite, or null if there's no glass to reflect in.
/obj/structure/mirror/proc/get_mask_state()
	if(shattered)
		return null
	if(!mirror_mask_states)
		mirror_mask_states = icon_states('icons/obj/mirror_masks.dmi')
	if(icon_state in mirror_mask_states)
		return icon_state
	return null

/obj/structure/mirror/proc/can_reflect(atom/movable/AM)
	if(!isliving(AM))
		return FALSE
	if(!reflection || !get_mask_state())
		return FALSE
	return casts_reflection(AM)

/// Vampires who haven't matured have no reflection.
/obj/structure/mirror/proc/casts_reflection(mob/living/L)
	var/datum/role/vampire/V = isvampire(L)
	if(V && !(locate(/datum/power/vampire/mature) in V.current_powers))
		return FALSE
	return TRUE

/obj/structure/mirror/proc/start_reflecting(atom/movable/AM)
	if(!reflected)
		reflected = list()
		reflected_appearances = list()
	if(AM in reflected)
		return
	var/obj/abstract/mirror_reflection/proxy/proxy = new
	reflected[AM] = proxy
	reflection.vis_contents += proxy
	refresh_reflection_of(AM)
	AM.register_event(/event/face, src, nameof(src::on_reflected_turned()))
	AM.register_event(/event/destroyed, src, nameof(src::on_reflected_destroyed()))
	if(reflected.len == 1)
		vis_contents += reflection

/obj/structure/mirror/proc/stop_reflecting(atom/movable/AM)
	if(!(AM in reflected))
		return
	var/obj/abstract/mirror_reflection/proxy/proxy = reflected[AM]
	AM.unregister_event(/event/face, src, nameof(src::on_reflected_turned()))
	AM.unregister_event(/event/destroyed, src, nameof(src::on_reflected_destroyed()))
	reflected -= AM
	reflected_appearances -= AM
	reflection.vis_contents -= proxy
	qdel(proxy)
	if(!reflected.len)
		vis_contents -= reflection

/obj/structure/mirror/proc/refresh_reflection_of(atom/movable/AM)
	var/obj/abstract/mirror_reflection/proxy/proxy = reflected[AM]
	proxy.appearance = reflect_appearance(AM)
	proxy.vis_flags = VIS_INHERIT_ID
	reflected_appearances[AM] = AM.appearance

/obj/structure/mirror/proc/reflect_appearance(atom/movable/AM)
	var/mutable_appearance/MA = new(AM)
	MA.plane = FLOAT_PLANE
	MA.dir = reflected_dir(AM.dir)
	MA.transform = MA.transform * matrix(-1, 0, 0, 0, 1, 0)
	// The flip turns the sprite around the middle of its icon, which is the middle of the tile only for
	// icons one tile wide or centred with pixel_x. Shift it so it mirrors around the middle of the tile.
	MA.pixel_x = WORLD_ICON_SIZE - mirror_icon_width(AM.icon) - MA.pixel_x
	MA.pixel_y += reflection_offset_y
	MA.appearance_flags = (MA.appearance_flags & ~KEEP_APART) | PIXEL_SCALE
	MA.mouse_opacity = 0
	MA.render_target = null
	MA.overlays = mirror_flatten_planes(MA.overlays)
	MA.underlays = mirror_flatten_planes(MA.underlays)
	return MA

/// Which way a reflection faces. A mirror on a north wall faces the viewer, so it shows the side of
/// you that faces the wall. Mirrors on the other walls are seen edge-on and keep your facing.
/obj/structure/mirror/proc/reflected_dir(dir)
	if(pixel_y > abs(pixel_x))
		return turn(dir, 180)
	return dir

/// The width of an icon in pixels.
/proc/mirror_icon_width(icon/I)
	if(!I)
		return WORLD_ICON_SIZE
	var/icon/sizer = icon(I)
	return sizer.Width()

/// Copies of these appearances moved onto their parent's plane, so nothing escapes the masked group.
/proc/mirror_flatten_planes(list/children)
	. = list()
	for(var/child in children)
		var/mutable_appearance/MA = new(child)
		MA.plane = FLOAT_PLANE
		MA.appearance_flags &= ~KEEP_APART
		if(length(MA.overlays))
			MA.overlays = mirror_flatten_planes(MA.overlays)
		if(length(MA.underlays))
			MA.underlays = mirror_flatten_planes(MA.underlays)
		. += MA

// Turning, moving and dying update the reflection at once; this catches every other change
// (clothes, hair, held items, lying down, a vampire maturing) within half a second.
/obj/structure/mirror/process()
	for(var/atom/movable/AM in reflected)
		if(AM.loc != watched_turf || !can_reflect(AM))
			stop_reflecting(AM)
		else if(AM.appearance != reflected_appearances[AM])
			refresh_reflection_of(AM)
	for(var/mob/living/L in watched_turf)
		if(!(L in reflected) && can_reflect(L))
			start_reflecting(L)
	update_processing()

/obj/structure/mirror/proc/on_turf_entered(atom/movable/mover, location, oldloc)
	if(can_reflect(mover))
		start_reflecting(mover)
	update_processing()

/obj/structure/mirror/proc/on_turf_exited(atom/movable/mover, location, newloc)
	stop_reflecting(mover)
	update_processing()

/// /event/face fires on every click, turned or not, and doesn't say who turned.
/obj/structure/mirror/proc/on_reflected_turned()
	for(var/atom/movable/AM in reflected)
		if(AM.appearance != reflected_appearances[AM])
			refresh_reflection_of(AM)

/obj/structure/mirror/proc/on_reflected_destroyed(datum/thing)
	stop_reflecting(thing)

/obj/structure/mirror/proc/on_mirror_moved(atom/movable/mover)
	watch_turf(loc)
