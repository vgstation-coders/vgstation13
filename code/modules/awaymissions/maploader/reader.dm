///////////////////////////////////////////////////////////////
//SS13 Optimized Map loader
//////////////////////////////////////////////////////////////

/**
 * Returns a list with two numbers. First number is the map's width. Second number is the map's height.
 */
var/list/map_dimension_cache = list()

/dmm_suite/get_map_dimensions(var/dmm_file as file, var/batch_yields = FALSE)
	var/quote = ascii2text(34)
	var/tfile = file2text(dmm_file)
	var/hash = md5(tfile)

	if(map_dimension_cache.Find(hash))
		return map_dimension_cache[hash]

	var/tfile_len = length(tfile)
	var/lpos = 1 // the models definition index
	var/work_since_yield = 0

	var/quote_index = findtext(tfile, quote)
	//the length of the model key (e.g "aa" or "aba")
	var/key_len = length(copytext(tfile, quote_index, findtext(tfile, quote, quote_index + 1, 0))) - 1
	if(!key_len)
		key_len = 1

	//proceed line by line to find the map layout
	//Another way to do this would be to search for this string: (1,1,1) = {" , but if some joker varedited that into the map it would break bigly
	for(lpos=1; lpos<tfile_len; lpos=findtext(tfile,"\n",lpos,0)+1)
		var/tline = copytext(tfile,lpos,findtext(tfile,"\n",lpos,0))
		if(tline == "")//we reached the map "layout"
			break
		if(batch_yields && ++work_since_yield >= 500)
			CHECK_TICK
			work_since_yield = 0

	var/zpos = findtext(tfile, "\n(1,1,", lpos, 0)
	var/list/xy_grids = list()
	for(var/xpos=zpos; xpos != findtext(tfile,"\n(1,1,",zpos+1,0); xpos = findtext(tfile,"\n(",xpos+1,0))
		var/i = 1
		for(var/ypos=findtext(tfile,quote+"\n",xpos,0)+2; ypos != findtext(tfile,"\n"+quote,xpos,0)+1; ypos = findtext(tfile,"\n",ypos+1,0)+1)
			if(i > xy_grids.len)
				xy_grids += copytext(tfile,ypos,findtext(tfile,"\n",ypos,0))
			else
				xy_grids[i] += copytext(tfile,ypos,findtext(tfile,"\n",ypos,0))
			if(batch_yields && ++work_since_yield >= 10)
				CHECK_TICK
				work_since_yield = 0
			i++

	var/return_list = list((length(xy_grids[1]) / key_len), xy_grids.len) //Width and height
	map_dimension_cache[hash] = return_list

	return return_list

/dmm_suite/proc/parse_grid_model(var/model as text)
	var/list/members = list()
	var/list/members_attributes = list()
	var/old_position = 1
	var/dpos

	do
		dpos = find_next_delimiter_position(model, old_position, ",", "{", "}")
		var/full_def = copytext(model, old_position, dpos)
		var/variables_start = findtext(full_def, "{")
		members += text2path(copytext(full_def, 1, variables_start))
		old_position = dpos + 1

		var/list/fields = list()
		if(variables_start)
			fields = readlist(copytext(full_def, variables_start + 1, length(full_def)), ";")
			for(var/field in fields)
				if(istext(fields[field]))
					fields[field] = format_text(fields[field])
		members_attributes += list(fields)
	while(dpos)

	return list(members, members_attributes)

/dmm_suite/proc/preload_map_areas(var/list/grid_models, var/list/parsed_grid_models, var/list/base_area_models, var/list/repeated_base_models, var/batch_yields = FALSE)
	var/models_since_yield = 0
	empty_model_key = null
	for(var/model_key in grid_models)
		var/list/parsed_model = parse_grid_model(grid_models[model_key])
		parsed_grid_models[model_key] = parsed_model
		var/list/members = parsed_model[1]
		var/list/members_attributes = parsed_model[2]
		var/area_index = members.len
		var/area_path = members[area_index]
		var/is_base_area_model = members.len == 2 && members[1] == world.turf && !length(members_attributes[1]) && !length(members_attributes[2])
		if(is_base_area_model)
			var/repeated_model_key = ""
			for(var/i in 1 to 32)
				repeated_model_key += model_key
			repeated_base_models[model_key] = list(repeated_model_key, copytext(repeated_model_key, 1, length(model_key) * 4 + 1))
		if(!empty_model_key && is_base_area_model && members[2] == world.area)
			empty_model_key = model_key

		var/area/resolved_area = loaded_areas[area_path]
		if(ispath(area_path, /area) && area_path != /area/template_noop && !resolved_area)
			resolved_area = locate(area_path) in areas
			if(!resolved_area)
				_preloader.setup(members_attributes[area_index], area_path)
				resolved_area = new area_path(null)
				if(use_preloader)
					_preloader.load(resolved_area)
				areas |= resolved_area
			loaded_areas[area_path] = resolved_area

		if(base_area_models && is_base_area_model && isarea(resolved_area) && !isspace(resolved_area))
			if(!resolved_area.alert_holder)
				resolved_area.alert_holder = new(null)
				resolved_area.alert_holder.parent_area = resolved_area
			base_area_models[model_key] = resolved_area

		if(batch_yields && ++models_since_yield >= 500)
			CHECK_TICK
			models_since_yield = 0


/**
 * Construct the model map and control the loading process
 *
 * WORKING :
 *
 * 1) Makes an associative mapping of model_keys with model
 *		e.g aa = /turf/unsimulated/wall{icon_state = "rock"}
 * 2) Read the map line by line, parsing the result (using parse_grid)
 *
 * RETURNS :
 *
 * A list of all atoms created
 *
 */
/dmm_suite/load_map(var/dmm_file as file, var/z_offset as num, var/x_offset as num, var/y_offset as num, var/datum/map_element/map_element as null, var/rotate as num, var/overwrite as num, var/clipmin_x as num, var/clipmax_x as num, var/clipmin_y as num, var/clipmax_y as num, var/clipmin_z as num, var/clipmax_z as num, var/collect_atoms = TRUE)

	clipmin_x = max(clipmin_x,1)
	clipmin_y = max(clipmin_y,1)
	clipmin_z = max(clipmin_z,1)

	if((rotate % 90) != 0) //If not divisible by 90, make it
		rotate += (rotate % 90)

	if(!z_offset)//what z_level we are creating the map on
		z_offset = world.maxz+1

	//If this is true, the lag is reduced at the cost of slower loading speed, and tiny atmos leaks during loading
	var/remove_lag
	if(map_element?.load_at_once)
		remove_lag = FALSE
	else if(ticker && ticker.current_state > GAME_STATE_PREGAME)
		//Lag doesn't matter before the game
		remove_lag = TRUE

	var/list/spawned_atoms = list()

	var/quote = ascii2text(34)
	var/tfile = file2text(dmm_file)//the map file we're creating
	var/tfile_len = length(tfile)
	var/lpos = 1 // the models definition index

	///////////////////////////////////////////////////////////////////////////////////////
	//first let's map model keys (e.g "aa") to their contents (e.g /turf/space{variables})
	///////////////////////////////////////////////////////////////////////////////////////
	var/list/grid_models = list()
	var/list/parsed_grid_models = list()
	var/list/base_area_models = list()
	var/list/repeated_base_models = list()
	var/quote_index = findtext(tfile, quote)
	//the length of the model key (e.g "aa" or "aba")
	var/key_len = length(copytext(tfile, quote_index, findtext(tfile, quote, quote_index + 1, 0))) - 1
	if(!key_len)
		key_len = 1

	var/model_contents = ""
	var/model_key = ""
	var/model_lines_since_yield = 0
	//proceed line by line
	for(lpos=1; lpos<tfile_len; lpos=findtext(tfile,"\n",lpos,0)+1)
		var/tline = copytext(tfile,lpos,findtext(tfile,"\n",lpos,0))
		if(copytext(tline,1,3) == "//")//ignore comments
			continue
		if(tline == "")//we reached the map "layout"
			if(model_key != "")
				grid_models[model_key] = model_contents
			break
		if(copytext(tline,1,2) == quote)
			if(model_key != "")
				grid_models[model_key] = model_contents
			model_key = copytext(tline,2,2+key_len)
			model_contents = ""
		var/model_line = replacetext(tline,"\"[model_key]\" = (","")
		model_line = replacetext(model_line,")","")
		model_line = replacetext(model_line,"\t","")
		model_contents += model_line
		if(remove_lag)
			CHECK_TICK
		else if(collect_atoms)
			sleep(-1)
		else if(++model_lines_since_yield >= 500)
			CHECK_TICK
			model_lines_since_yield = 0

	preload_map_areas(grid_models, parsed_grid_models, base_area_models, repeated_base_models, !collect_atoms)

	///////////////////////////////////////////////////////////////////////////////////////
	//now let's fill the map with turf and objects using the constructed model map
	///////////////////////////////////////////////////////////////////////////////////////

	//position of the currently processed square
	var/zcrd=-1
	var/ycrd=x_offset
	var/xcrd=y_offset
	var/ycrd_rotate=x_offset
	var/xcrd_rotate=y_offset
	var/ycrd_flip=x_offset
	var/xcrd_flip=y_offset
	var/ycrd_flip_rotate=y_offset
	var/xcrd_flip_rotate=x_offset
	var/rows_since_yield = 0
	var/startup_tiles_loaded = 0
	var/startup_total_tiles = collect_atoms ? 0 : world.maxx * world.maxy * max(map.zLevels.len, 1)
	var/startup_next_progress = 10

	for(var/zpos=findtext(tfile,"\n(1,1,",lpos,0);zpos!=0;zpos=findtext(tfile,"\n(1,1,",zpos+1,0))	//in case there's several maps to load
		zcrd++
		if((zcrd+1) < clipmin_z)
			continue
		if((zcrd+1) > clipmax_z)
			break
		if(zcrd+z_offset > world.maxz)
			world.maxz = zcrd+z_offset
			map.addZLevel(new /datum/zLevel/away, world.maxz) //create a new z_level if needed

		var/list/xy_grids = list()
		var/next_zpos = findtext(tfile, "\n(1,1,", zpos + 1, 0)
		for(var/xpos = zpos; xpos != next_zpos; xpos = findtext(tfile, "\n(", xpos + 1, 0))
			var/i = 1
			var/grid_end = findtext(tfile, "\n" + quote, xpos, 0) + 1
			for(var/ypos = findtext(tfile, quote + "\n", xpos, 0) + 2; ypos != grid_end)
				var/line_end = findtext(tfile, "\n", ypos, 0)
				var/list/row_parts
				if(i > xy_grids.len)
					row_parts = list()
					xy_grids += list(row_parts)
				else
					row_parts = xy_grids[i]
				row_parts += copytext(tfile, ypos, line_end)
				i++
				ypos = line_end + 1

		for(var/i in 1 to xy_grids.len)
			xy_grids[i] = jointext(xy_grids[i], "")

		//if exceeding the world max x or y, increase it
		var/x_depth = length(xy_grids[1])
		var/map_height = xy_grids.len
		var/map_width = x_depth / key_len //To get the map's width, divide the length of the line by the length of the key

		clipmax_x = min(clipmax_x,map_width)
		clipmax_y = min(clipmax_y,map_height)

		var/x_check = rotate == 0 || rotate == 180 ? map_width + x_offset : max(map_width, map_height) + x_offset
		var/y_check = rotate == 0 || rotate == 180 ? map_height + y_offset : map_width + y_offset
		if(world.maxx < x_check)
			var/old_max_x = world.maxx + 1
			if(!map.can_enlarge)
				WARNING("Cancelled load of [map_element] due to map bounds.")
				return list()
			world.maxx = x_check
			if(get_base_turf(zcrd+z_offset) != /turf/space)
				WARNING("Base turf in map enlargement is not /turf/space. New base turf = [get_base_turf(zcrd+z_offset)]")
				for(var/turf/T in block(locate(old_max_x,1,zcrd+z_offset),locate(world.maxx,world.maxy,zcrd+z_offset)))
					T.ChangeTurf(get_base_turf(zcrd+z_offset))
			WARNING("Loading [map_element] enlarged the map. New max x = [world.maxx]")

		if(world.maxy < y_check)
			var/old_max_y = world.maxy + 1
			if(!map.can_enlarge)
				WARNING("Cancelled load of [map_element] due to map bounds.")
				return list()
			world.maxy = y_check
			if(get_base_turf(zcrd+z_offset) != /turf/space)
				WARNING("Base turf in map enlargement is not /turf/space. New base turf = [get_base_turf(zcrd+z_offset)]")
				for(var/turf/T in block(locate(1,old_max_y,zcrd+z_offset),locate(world.maxx,world.maxy,zcrd+z_offset)))
					T.ChangeTurf(get_base_turf(zcrd+z_offset))
			WARNING("Loading [map_element] enlarged the map. New max y = [world.maxy]")

		//then proceed it line by line, starting from top
		ycrd = (y_offset + map_height + 1) - (map_height - clipmax_y)
		ycrd_rotate = (x_offset + map_width + 1) - (map_height - clipmax_y)
		ycrd_flip = y_offset + (map_height - clipmax_y)
		ycrd_flip_rotate = x_offset + (map_height - clipmax_y)

		var/grid_line
		for(var/i in (map_height - (clipmax_y - 1)) to (map_height - (clipmin_y - 1)))
			grid_line = xy_grids[i]
			ycrd--
			ycrd_rotate--
			ycrd_flip++
			ycrd_flip_rotate++
			//fill the current square using the model map
			xcrd=x_offset + (clipmin_x - 1)
			xcrd_rotate=y_offset + (clipmin_x - 1)
			xcrd_flip=x_offset + map_width + (clipmin_x)
			xcrd_flip_rotate=y_offset + map_width + (clipmin_x)
			var/area/bulk_area
			var/bulk_area_start_x

			for(var/mpos=1+(key_len*(clipmin_x-1));mpos<=x_depth-((map_width-clipmax_x)*key_len);mpos+=key_len)
				xcrd++
				xcrd_rotate++
				xcrd_flip--
				xcrd_flip_rotate--
				var/current_xcrd = xcrd
				var/parse_key = copytext(grid_line,mpos,mpos+key_len)
				if(!collect_atoms && !overwrite && rotate == 0)
					var/list/repeated_model_keys = repeated_base_models[parse_key]
					if(repeated_model_keys)
						var/repeated_model_key = repeated_model_keys[1]
						var/short_repeated_model_key = repeated_model_keys[2]
						var/repeated_model_length = length(repeated_model_key)
						var/short_repeated_model_length = length(short_repeated_model_key)
						var/run_position = mpos
						var/run_tiles = 0
						var/row_end = x_depth - ((map_width - clipmax_x) * key_len) + key_len
						while(run_position + repeated_model_length <= row_end && findtext(grid_line, repeated_model_key, run_position, run_position + repeated_model_length) == run_position)
							run_tiles += 32
							run_position += repeated_model_length
						while(run_position + short_repeated_model_length <= row_end && findtext(grid_line, short_repeated_model_key, run_position, run_position + short_repeated_model_length) == run_position)
							run_tiles += 4
							run_position += short_repeated_model_length
						while(run_position + key_len <= row_end && findtext(grid_line, parse_key, run_position, run_position + key_len) == run_position)
							run_tiles++
							run_position += key_len

						if(run_tiles > 1)
							var/extra_run_tiles = run_tiles - 1
							mpos += extra_run_tiles * key_len
							xcrd += extra_run_tiles
							xcrd_rotate += extra_run_tiles
							xcrd_flip -= extra_run_tiles
							xcrd_flip_rotate -= extra_run_tiles

					var/area/simple_area = base_area_models[parse_key]
					if(simple_area)
						if(simple_area != bulk_area)
							if(bulk_area)
								bulk_area.load_runtime_map_block(bulk_area_start_x, current_xcrd - 1, ycrd, zcrd + z_offset)
							bulk_area = simple_area
							bulk_area_start_x = current_xcrd
						continue
					if(bulk_area)
						bulk_area.load_runtime_map_block(bulk_area_start_x, current_xcrd - 1, ycrd, zcrd + z_offset)
						bulk_area = null
				if(!collect_atoms && parse_key == empty_model_key)
					continue
				switch(rotate)
					if(0)
						var/list/new_atoms = parse_grid(grid_models[parse_key],parsed_grid_models[parse_key],xcrd,ycrd,zcrd+z_offset,rotate,overwrite,collect_atoms)
						if(collect_atoms)
							spawned_atoms |= new_atoms
					if(90)
						var/list/new_atoms = parse_grid(grid_models[parse_key],parsed_grid_models[parse_key],ycrd_rotate,xcrd_flip_rotate,zcrd+z_offset,rotate,overwrite,collect_atoms)
						if(collect_atoms)
							spawned_atoms |= new_atoms
					if(180)
						var/list/new_atoms = parse_grid(grid_models[parse_key],parsed_grid_models[parse_key],xcrd_flip,ycrd_flip,zcrd+z_offset,rotate,overwrite,collect_atoms)
						if(collect_atoms)
							spawned_atoms |= new_atoms
					if(270)
						var/list/new_atoms = parse_grid(grid_models[parse_key],parsed_grid_models[parse_key],ycrd_flip_rotate,xcrd_rotate,zcrd+z_offset,rotate,overwrite,collect_atoms)
						if(collect_atoms)
							spawned_atoms |= new_atoms
				if (remove_lag)
					CHECK_TICK
			if(bulk_area)
				bulk_area.load_runtime_map_block(bulk_area_start_x, xcrd, ycrd, zcrd + z_offset)
			if(map_element)
				map_element.width = xcrd - x_offset

			if(startup_total_tiles)
				startup_tiles_loaded += clipmax_x - clipmin_x + 1
				if(startup_tiles_loaded * 100 / startup_total_tiles >= startup_next_progress)
					log_startup_progress("Runtime map load [startup_next_progress]% complete.")
					log_debug("Runtime map load [startup_next_progress]% complete.")
					startup_next_progress += 10

			if(remove_lag)
				CHECK_TICK
			else if(collect_atoms)
				sleep(-1)
			else if(++rows_since_yield >= 10)
				CHECK_TICK
				rows_since_yield = 0

		if(map_element)
			map_element.height = map_height

			if(!map_element.location)
				//Set location to the lower left corner, if it hasn't already been set
				map_element.location = locate(x_offset + 1, y_offset + 1, z_offset)

		//reached End Of File
		if(findtext(tfile,quote+"}",zpos,0)+2==tfile_len)
			break
		sleep(-1)

	return spawned_atoms

/**
 * Fill a given tile with its area/turf/objects/mobs
 * Variable model is one full map line (e.g /turf/unsimulated/wall{icon_state = "rock"},/area/mine/explored)
 *
 * WORKING :
 *
 * 1) Read the model string, member by member (delimiter is ',')
 *
 * 2) Get the path of the atom and store it into a list
 *
 * 3) a) Check if the member has variables (text within '{' and '}')
 *
 * 3) b) Construct an associative list with found variables, if any (the atom index in members is the same as its variables in members_attributes)
 *
 * 4) Instanciates the atom with its variables
 *
 * RETURNS :
 *
 * A list with all spawned atoms
 *
 */
/dmm_suite/proc/parse_grid(var/model as text,var/list/parsed_model,var/xcrd as num,var/ycrd as num,var/zcrd as num,var/rotate as num,var/overwrite as num,var/collect_atoms = TRUE)
	/*Method parse_grid()
	- Accepts a parsed model and instantiates it at the supplied coordinates.
	*/

	var/list/members = parsed_model[1]
	var/list/members_attributes = parsed_model[2]
	var/list/spawned_atoms = collect_atoms ? list() : null
	var/index


	////////////////
	//Instanciation
	////////////////
	var/area_index = members.len
	var/atom/instance

	if(members[area_index] == /area/template_noop)
		instance = get_area(locate(xcrd,ycrd,zcrd))
	else
		instance = loaded_areas[members[area_index]]
		if(!isarea(instance) && ispath(members[area_index], /area))
			var/area_path = members[area_index]
			_preloader.setup(members_attributes[area_index], area_path)
			instance = new area_path(null)
			if(use_preloader)
				_preloader.load(instance)
			areas |= instance
			loaded_areas[members[area_index]] = instance
		if(!isarea(instance))
			WARNING("Instance at [members[area_index]] is not an area!")

	if(!isspace(instance)) //Space is the default area and contains every loaded turf by default
		var/area/loaded_area = instance
		if(!loaded_area.alert_holder)
			loaded_area.alert_holder = new(null)
			loaded_area.alert_holder.parent_area = loaded_area
		instance.contents.Add(locate(xcrd,ycrd,zcrd))
		if(collect_atoms)
			spawned_atoms.Add(instance)



	if(overwrite) //make this come first so lighting overlays don't die
		var/turf/T_old = locate(xcrd,ycrd,zcrd)
		var/static/list/blacklisted_types = list(/mob/dead/observer, /mob/dview, /atom/movable/lighting_overlay, /atom/movable/border_dummy)
		for(var/atom/thing as anything in T_old.contents)
			if(!is_type_in_list(thing.type,blacklisted_types))
				qdel(thing)

	//then instance the /turf and, if multiple tiles are presents, simulates the DMM underlays piling effect (only the last turf is spawned, other ones are drawn as underlays)
	var/first_turf_index = 1
	while(!ispath(members[first_turf_index],/turf)) //find first /turf object in members
		first_turf_index++

	var/last_turf_index = first_turf_index
	while(last_turf_index+1 < area_index && ispath(members[last_turf_index + 1], /turf))
		last_turf_index++

	//instanciate the last /turf
	var/turf/T = instance_atom(members[last_turf_index],members_attributes[last_turf_index],xcrd,ycrd,zcrd,rotate,overwrite,!collect_atoms)

	if(first_turf_index != last_turf_index) //More than one turf is present - go from the lowest turf to the turf before the last one
		var/turf_index = first_turf_index
		while(turf_index < last_turf_index)
			var/turf/underlying_turf = members[turf_index]
			var/image/new_underlay = image(icon = null) //Because just image() doesn't work, and neither does image(appearance=...)

			new_underlay.appearance = initial(underlying_turf.appearance)
			T.underlays.Add(new_underlay)
			turf_index++

	if(collect_atoms)
		spawned_atoms.Add(T)

	//finally instance all remainings objects/mobs
	for(index=1,index < first_turf_index,index++)
		var/atom/new_atom = instance_atom(members[index],members_attributes[index],xcrd,ycrd,zcrd,rotate,overwrite)
		if(!collect_atoms)
			continue
		// dont keep refs to things that qdel themselves in New()
		if(new_atom && new_atom.gcDestroyed)
			continue
		spawned_atoms.Add(new_atom)

	if(collect_atoms && !spawned_atoms.len)
		WARNING("No atoms spawned in grid parse! (Model key: [model])")
	return spawned_atoms

////////////////
//Helpers procs
////////////////

//Instance an atom at (x,y,z) and gives it the variables in attributes
/dmm_suite/proc/instance_atom(var/path,var/list/attributes, var/x, var/y, var/z, var/rotate, var/overwrite, var/direct_turf_load = FALSE)
	if(!path)
		return
	if(!overwrite && path == get_base_turf(z))
		return locate(x, y, z)
	var/timestart = world.timeofday
	var/atom/instance
	_preloader.setup(attributes, path)

	var/turf/T = locate(x,y,z)
	if(!T)
		WARNING("Turf at [x], [y], [z] not found!")
		return
	if(ispath(path, /turf))
		instance = T
		if(path != T.type && path != /turf/template_noop)
			if(direct_turf_load)
				instance = new path(T)
			else
				instance = T.ChangeTurf(path, allow = 1)
			T = instance
	else
		instance = new path (T)//first preloader pass

	// Stolen from shuttlecode but very good to reuse here
	if(rotate && instance)
		instance.map_element_rotate(rotate)

	if(use_preloader && instance)//second preloader pass, for those atoms that don't ..() in New()
		_preloader.load(instance)

	var/timetook2instance = world.timeofday - timestart
	if(timetook2instance > 1)
		log_debug("Slow atom instance. [instance] ([instance.type]) at [T?.x],[T?.y],[T?.z] took [timetook2instance/10] seconds to instance.")
	//if(!instance)
		//WARNING("No instance created or found at [T?.x],[T?.y],[T?.z]!")
	return instance


//text trimming (both directions) helper proc
//optionally removes quotes before and after the text (for variable name)
/proc/trim_text(var/what as text,var/trim_quotes=0)
	while(length(what) && (findtext(what," ",1,2)))
		what=copytext(what,2,0)
	while(length(what) && (findtext(what," ",length(what),0)))
		what=copytext(what,1,length(what))
	if(trim_quotes)
		while(length(what) && (findtext(what,quote,1,2)))
			what=copytext(what,2,0)
		while(length(what) && (findtext(what,quote,length(what),0)))
			what=copytext(what,1,length(what))
	return what

//find the position of the next delimiter,skipping whatever is comprised between opening_escape and closing_escape
//returns 0 if reached the last delimiter
/proc/find_next_delimiter_position(var/text as text,var/initial_position as num, var/delimiter=",",var/opening_escape=quote,var/closing_escape=quote)
	var/position = initial_position
	var/next_delimiter = findtext(text,delimiter,position,0)
	var/next_opening = findtext(text,opening_escape,position,0)

	while((next_opening != 0) && (next_opening < next_delimiter))
		position = findtext(text,closing_escape,next_opening + 1,0)+1
		next_delimiter = findtext(text,delimiter,position,0)
		next_opening = findtext(text,opening_escape,position,0)

	return next_delimiter


//build a list from variables in text form (e.g {var1="derp"; var2; var3=7} => list(var1="derp", var2, var3=7))
//return the filled list
/proc/readlist(var/text as text,var/delimiter=",")


	var/list/to_return = list()

	var/position
	var/old_position = 1

	do
		//find next delimiter that is not within  "..."
		position = find_next_delimiter_position(text,old_position,delimiter)

		//check if this is a simple variable (as in list(var1, var2)) or an associative one (as in list(var1="foo",var2=7))
		var/equal_position = findtext(text,"=",old_position, position)

		var/trim_left = trim_text(copytext(text,old_position,(equal_position ? equal_position : position)),1)//the name of the variable, must trim quotes to build a BYOND compliant associatives list
		old_position = position + 1

		if(equal_position)//associative var, so do the association
			var/trim_right = trim_text(copytext(text,equal_position+1,position))//the content of the variable

			//Check for string
			if(findtext(trim_right,quote,1,2))
				trim_right = copytext(trim_right,2,findtext(trim_right,quote,3,0))

			//Check for number
			else if(isnum(text2num(trim_right)))
				trim_right = text2num(trim_right)

			//Check for null
			else if(trim_right == "null")
				trim_right = null

			//Check for list
			else if(copytext(trim_right,1,5) == "list")
				trim_right = readlist(copytext(trim_right,6,length(trim_right)))

			//Check for file
			else if(copytext(trim_right,1,2) == "'")
				trim_right = file(copytext(trim_right,2,length(trim_right)))

			to_return[trim_left] = trim_right

		else//simple var
			to_return[trim_left] = null

	while(position != 0)

	return to_return

//simulates the DM multiple turfs on one tile underlaying
/dmm_suite/proc/add_underlying_turf(var/turf/placed,var/turf/underturf, var/list/turfs_underlays)
	if(underturf.density)
		placed.setDensity(TRUE)
	if(underturf.opacity)
		placed.opacity = 1
	placed.underlays += turfs_underlays

//////////////////
//Preloader datum
//////////////////

//global datum that will preload variables on atoms instanciation
var/global/dmm_suite/preloader/_preloader = new
var/use_preloader = FALSE

/dmm_suite/preloader
	parent_type = /datum
	var/list/attributes
	var/target_path

/dmm_suite/preloader/proc/setup(list/the_attributes, path)
	if(!the_attributes.len)
		return
	use_preloader = TRUE
	attributes = the_attributes
	target_path = path

/dmm_suite/preloader/proc/load(atom/what)
	use_preloader = FALSE
	var/list/local_attributes = attributes
	var/list/what_vars = what.vars
	for(var/attribute in local_attributes)
		what_vars[attribute] = local_attributes[attribute]

/turf/template_noop
	name = "Template Passthrough"
	icon_state = "noop"

/area/template_noop
	name = "Template Passthrough"
	icon_state = "noop"
