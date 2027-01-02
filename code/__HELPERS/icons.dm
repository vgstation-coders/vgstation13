/proc/getIconMask(atom/A)//By yours truly. Creates a dynamic mask for a mob/whatever. /N
	var/icon/alpha_mask = new(A.icon,A.icon_state)//So we want the default icon and icon state of A.
	for(var/I in A.overlays)//For every image in overlays. var/image/I will not work, don't try it.
		if(I:layer>A.layer)
			continue//If layer is greater than what we need, skip it.
		var/icon/image_overlay = new(I:icon,I:icon_state)//Blend only works with icon objects.
		//Also, icons cannot directly set icon_state. Slower than changing variables but whatever.
		alpha_mask.Blend(image_overlay,ICON_OR)//OR so they are lumped together in a nice overlay.
	return alpha_mask//And now return the mask.

/mob/proc/AddCamoOverlay(atom/A)//A is the atom which we are using as the overlay.
	var/icon/opacity_icon = new(A.icon, A.icon_state)//Don't really care for overlays/underlays.
	//Now we need to culculate overlays+underlays and add them together to form an image for a mask.
	//var/icon/alpha_mask = getFlatIcon(src)//Accurate but SLOW. Not designed for running each tick. Could have other uses I guess.
	var/icon/alpha_mask = getIconMask(src)//Which is why I created that proc. Also a little slow since it's blending a bunch of icons together but good enough.
	opacity_icon.AddAlphaMask(alpha_mask)//Likely the main source of lag for this proc. Probably not designed to run each tick.
	opacity_icon.ChangeOpacity(0.4)//Front end for MapColors so it's fast. 0.5 means half opacity and looks the best in my opinion.
	for(var/i=0,i<5,i++)//And now we add it as overlays. It's faster than creating an icon and then merging it.
		var/image/I = image("icon" = opacity_icon, "icon_state" = A.icon_state, "layer" = layer+0.8)//So it's above other stuff but below weapons and the like.
		switch(i)//Now to determine offset so the result is somewhat blurred.
			if(1)
				I.pixel_x--
			if(2)
				I.pixel_x++
			if(3)
				I.pixel_y--
			if(4)
				I.pixel_y++
		overlays += I//And finally add the overlay.

/proc/getHologramIcon(icon/A, safety=1)//If safety is on, a new icon is not created.
	var/icon/flat_icon = safety ? A : new(A)//Has to be a new icon to not constantly change the same icon.
	flat_icon.ColorTone(rgb(125,180,225))//Let's make it bluish.
	flat_icon.ChangeOpacity(0.5)//Make it half transparent.
	var/icon/alpha_mask = new('icons/effects/effects.dmi', "scanline")//Scanline effect.
	flat_icon.AddAlphaMask(alpha_mask)//Finally, let's mix in a distortion effect.
	return flat_icon

/proc/getStaticIcon(icon/A, safety=1)
	var/icon/flat_icon = safety ? A : new(A)
	flat_icon.Blend(rgb(255, 255, 255))
	flat_icon.BecomeAlphaMask()
	var/icon/static_icon = new/icon('icons/effects/effects.dmi', "static_base")
	static_icon.AddAlphaMask(flat_icon)
	return static_icon

/proc/getBlankIcon(icon/A, safety=1)
	var/icon/flat_icon = safety ? A : new(A)
	flat_icon.Blend(rgb(255, 255, 255))
	flat_icon.BecomeAlphaMask()
	var/icon/blank_icon = new/icon('icons/effects/effects.dmi', "blank_base")
	blank_icon.AddAlphaMask(flat_icon)
	return blank_icon

/proc/getLetterImage(atom/A, letter = "", uppercase = 0)
	if(!A)
		return

	var/icon/atom_icon = new(A.icon, A.icon_state)

	if(!letter)
		letter = copytext(A.name, 1, 2)
		if(uppercase == 1)
			letter = uppertext(letter)
		else if(uppercase == -1)
			letter = lowertext(letter)

	var/image/text_image = new(loc = A)
	text_image.maptext = "<font size = 8><b>[letter]</b></font>"
	text_image.color = AverageColor(atom_icon)
	text_image.pixel_x = 6*PIXEL_MULTIPLIER
	text_image.pixel_y = 5*PIXEL_MULTIPLIER
	del(atom_icon)
	return text_image

//For photo camera.
/proc/build_composite_icon(atom/A)
	var/icon/composite = icon(A.icon, A.icon_state, A.dir, 1)
	for(var/O in A.overlays)
		var/image/I = O
		var/icon/C = icon(I.icon, I.icon_state, I.dir, 1)
		C.Blend(I.color, ICON_MULTIPLY)
		composite.Blend(C, ICON_OVERLAY)
	return composite

/proc/adjust_brightness(var/color, var/value)
	if (!color)
		return "#FFFFFF"
	if (!value)
		return color

	var/list/RGB = ReadRGB(color)
	RGB[1] = clamp(RGB[1]+value,0,255)
	RGB[2] = clamp(RGB[2]+value,0,255)
	RGB[3] = clamp(RGB[3]+value,0,255)
	return rgb(RGB[1],RGB[2],RGB[3])

/proc/adjust_RGB(var/color, var/red, var/green, var/blue)
	if (!color)
		return "#FFFFFF"
	if (!red && !green && !blue)
		return color

	var/list/RGB = ReadRGB(color)
	RGB[1] = clamp(RGB[1]+red,0,255)
	RGB[2] = clamp(RGB[2]+green,0,255)
	RGB[3] = clamp(RGB[3]+blue,0,255)
	return rgb(RGB[1],RGB[2],RGB[3])

/proc/ListColors(var/icon/I, var/ignoreGreyscale = 0)
	var/list/colors = list()
	for(var/x_pixel = 1 to I.Width())
		for(var/y_pixel = 1 to I.Height())
			var/this_color = I.GetPixel(x_pixel, y_pixel)
			if(this_color)
				if (ignoreGreyscale && ReadHSV(RGBtoHSV(this_color))[2] == 0) //If saturation is 0, must be greyscale
					continue
				colors.Add(this_color)
	return colors

/proc/AverageColor(var/icon/I, var/accurate = 0, var/ignoreGreyscale = 0)
//Accurate: Use more accurate color averaging, usually has better results and prevents muddied or overly dark colors. Mad thanks to wwjnc.
//ignoreGreyscale: Excempts greyscale colors from the color list, useful for filtering outlines or plate overlays.
	var/list/colors = ListColors(I, ignoreGreyscale)
	if(!colors.len)
		return null

	var/list/colorsum = list(0, 0, 0) //Holds the sum of the RGB values to calculate the average
	var/list/RGB = list(0, 0, 0) //Temp list for each color
	var/total = colors.len

	var/final_average
	if (accurate) //keeping it legible
		for(var/i = 1 to total)
			RGB = ReadRGB(colors[i])
			colorsum[1] += RGB[1]*RGB[1]
			colorsum[2] += RGB[2]*RGB[2]
			colorsum[3] += RGB[3]*RGB[3]
		final_average = rgb(sqrt(colorsum[1]/total), sqrt(colorsum[2]/total), sqrt(colorsum[3]/total))
	else
		for(var/i = 1 to total)
			RGB = ReadRGB(colors[i])
			colorsum[1] += RGB[1]
			colorsum[2] += RGB[2]
			colorsum[3] += RGB[3]
		final_average = rgb(colorsum[1]/total, colorsum[2]/total, colorsum[3]/total)
	return final_average

/proc/empty_Y_space(var/icon/I) //Returns the amount of lines containing only transparent pixels in an icon, starting from the bottom
	for(var/y_pixel = 1 to I.Height())
		for(var/x_pixel = 1 to I.Width())
			if (I.GetPixel(x_pixel, y_pixel))
				return y_pixel - 1
	return null

/proc/has_icon(var/icon/I, var/wanted_state = null)
	if(!I)
		return FALSE

	var/found = FALSE

	for(var/found_state in icon_states(I,1))
		if(found_state == wanted_state)
			found = TRUE
			break

	if(found)
		return TRUE
	else
		return FALSE

///Checks if the given iconstate exists in the given file, caching the result. Setting scream to TRUE will print a stack trace ONCE.
/proc/icon_exists(file, state, scream)
	var/static/list/icon_states_cache = list()
	if(icon_states_cache[file]?[state])
		return TRUE
	if(icon_states_cache[file]?[state] == FALSE)
		return FALSE
	var/list/states = icon_states(file)
	if(!icon_states_cache[file])
		icon_states_cache[file] = list()
	if(state in states)
		icon_states_cache[file][state] = TRUE
		return TRUE
	else
		icon_states_cache[file][state] = FALSE
		if(scream)
			stack_trace("Icon Lookup for state: [state] in file [file] failed.")
		return FALSE

// BYOND wraps frame numbers above 127, so 127 is the last frame that can read as past the end.
#define ICON_DIR_PROBE_FRAME 127
// Returns 1, 4 or 8 for a state's direction count, or 0 when it cannot tell (missing or empty state).
// Pulls one frame per direction so frame count cannot be mistaken for direction count.
// A direction whose frame 1 is fully transparent reads as missing.
/proc/get_icon_dir_count(icon, icon_state)
	var/static/list/icon_dir_count_cache = list()
	var/icon_path = get_icon_dmi_path(icon)
	var/cache_key = icon_path ? "[icon_path]|[icon_state]" : null
	if(cache_key && !isnull(icon_dir_count_cache[cache_key]))
		return icon_dir_count_cache[cache_key]
	if(icon_path && !icon_exists(icon_path, icon_state))
		icon_dir_count_cache[cache_key] = 0
		return 0
	var/list/state_candidates = icon_path ? list(icon_state) : list(icon_state, null)
	for(var/state in state_candidates)
		var/list/frames = list(
			"south" = icon(icon, state, SOUTH, 1),
			"north" = icon(icon, state, NORTH, 1),
			"east" = icon(icon, state, EAST, 1),
			"west" = icon(icon, state, WEST, 1),
			"northeast" = icon(icon, state, NORTHEAST, 1),
			"blank" = icon(icon, state, SOUTH, ICON_DIR_PROBE_FRAME)
		)
		var/list/texts = list()
		for(var/frame_name in frames)
			iconCache["misc"] = frames[frame_name]
			texts[frame_name] = "[iconCache.ExportText("misc")]"
		if(texts["south"] == texts["blank"])
			continue
		var/count
		if(texts["north"] == texts["blank"] && texts["east"] == texts["blank"] && texts["west"] == texts["blank"])
			count = 1
		else if(texts["northeast"] == texts["blank"])
			count = 4
		else
			count = 8
		if(cache_key)
			icon_dir_count_cache[cache_key] = count
		return count
	if(cache_key)
		icon_dir_count_cache[cache_key] = 0
	return 0
#undef ICON_DIR_PROBE_FRAME

// First frame of a state facing dir, a blank tile when the state has no pixels. Compile-time icons are cached.
// A generated icon (a human's) keeps its facings in the unnamed state; its named one always faces south.
/proc/get_icon_frame(icon, icon_state, dir)
	var/static/list/frame_cache = list()
	var/icon_path = isfile(icon) ? "[icon]" : null // a generated icon is a file with no path
	var/cache_key = icon_path ? "[icon_path]|[icon_state]|[dir]" : null
	var/icon/frame = cache_key ? frame_cache[cache_key] : null
	if(frame)
		return frame
	if(icon)
		for(var/state in cache_key ? list(icon_state) : list(null, icon_state))
			frame = icon(icon, state, dir, 1)
			if(frame.Width() && frame.Height())
				break
	if(!frame || !frame.Width() || !frame.Height())
		frame = icon()
	if(cache_key)
		frame_cache[cache_key] = frame
	return frame

// Returns list(first, last, width) for a frame's row (1 is the bottom): the outermost opaque columns, both 0 when the row is empty.
/proc/get_icon_row_extent(icon/frame, row)
	var/width = frame.Width()
	var/first = 0
	var/last = 0
	if(row >= 1 && row <= frame.Height())
		for(var/x in 1 to width)
			if(frame.GetPixel(x, row))
				first = x
				break
		if(first)
			for(var/x in width to first step -1)
				if(frame.GetPixel(x, row))
					last = x
					break
	return list(first, last, width)
//clamps the HSV brightness of an RGB color to [lower, upper]
/proc/ColorVClamp(var/rgb, var/lower = 0, var/upper = 255)
	var/list/hsv_list = ReadHSV(RGBtoHSV(rgb))
	hsv_list[3] = clamp(hsv_list[3], lower, upper)
	if (hsv_list.len == 4)
		return HSVtoRGB(hsv(hsv_list[1], hsv_list[2], hsv_list[3], hsv_list[4]))
	return HSVtoRGB(hsv(hsv_list[1], hsv_list[2], hsv_list[3]))

/// given an icon object, dmi file path, or atom/image/mutable_appearance, attempts to find and return an associated dmi file path.
/// a weird quirk about dm is that /icon objects represent both compile-time or dynamic icons in the rsc,
/// but stringifying rsc references returns a dmi file path
/// ONLY if that icon represents a completely unchanged dmi file from when the game was compiled.
/// so if the given object is associated with an icon that was in the rsc when the game was compiled, this returns a path. otherwise it returns ""
/proc/get_icon_dmi_path(icon/icon)
	/// the dmi file path we attempt to return if the given object argument is associated with a stringifiable icon
	/// if successful, this looks like "icons/path/to/dmi_file.dmi"
	var/icon_path = ""

	if(isatom(icon) || istype(icon, /image) || istype(icon, /mutable_appearance))
		var/atom/atom_icon = icon
		icon = atom_icon.icon
		//atom icons compiled in from 'icons/path/to/dmi_file.dmi' are weird and not really icon objects that you generate with icon().
		//if they're unchanged dmi's then they're stringifiable to "icons/path/to/dmi_file.dmi"

	if(isicon(icon) && isfile(icon))
		//icons compiled in from 'icons/path/to/dmi_file.dmi' at compile time are weird and aren't really /icon objects,
		///but they pass both isicon() and isfile() checks. they're the easiest case since stringifying them gives us the path we want
		var/icon_ref = ref(icon)
		var/locate_icon_string = "[locate(icon_ref)]"

		icon_path = locate_icon_string

	else if(isicon(icon) && "[icon]" == "/icon")
		// icon objects generated from icon() at runtime are icons, but they AREN'T files themselves, they represent icon files.
		// if the files they represent are compile time dmi files in the rsc, then
		// the rsc reference returned by fcopy_rsc() will be stringifiable to "icons/path/to/dmi_file.dmi"
		var/rsc_ref = fcopy_rsc(icon)

		var/icon_ref = ref(rsc_ref)

		var/icon_path_string = "[locate(icon_ref)]"

		icon_path = icon_path_string

	else if(istext(icon))
		var/rsc_ref = fcopy_rsc(icon)
		//if its the text path of an existing dmi file, the rsc reference returned by fcopy_rsc() will be stringifiable to a dmi path

		var/rsc_ref_ref = ref(rsc_ref)
		var/rsc_ref_string = "[locate(rsc_ref_ref)]"

		icon_path = rsc_ref_string

	if(is_valid_dmi_file(icon_path))
		return icon_path

	return FALSE

///given a text string, returns whether it is a valid dmi icons folder path
/proc/is_valid_dmi_file(icon_path)
	if(!istext(icon_path) || !length(icon_path))
		return FALSE

	var/is_in_icon_folder = findtextEx(icon_path, "icons/")
	var/is_dmi_file = findtextEx(icon_path, ".dmi")

	if(is_in_icon_folder && is_dmi_file)
		return TRUE
	return FALSE