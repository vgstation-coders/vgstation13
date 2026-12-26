///////////////////////////////////////////////////////////////
//SS13 Optimized Map loader
//////////////////////////////////////////////////////////////
// DMM and TGM share a parser, but have separate loading and model-cache paths.
// TGM stores one column per grid set; standard DMM stores rows of keys in each
// grid set. A file's models may be written either way, whatever its grid sets are.
// Parsed maps and their model caches are reused by subsequent loads.
#define MAP_DMM "dmm"
#define MAP_TGM "tgm"

#define MAP_MINX 1
#define MAP_MINY 2
#define MAP_MINZ 3
#define MAP_MAXX 4
#define MAP_MAXY 5
#define MAP_MAXZ 6

/// Counts map loads, to tell their SSatoms batches apart.
var/global/load_batch_count = 0

/// CHECK_TICK for map loads: atoms the rest of the game creates while the load yields initialize as usual.
#define LOADER_CHECK_TICK(batch) (TICK_CHECK ? map_loader_yield(batch) : 0)
#define LOADER_SLEEP(batch) map_loader_yield(batch, TRUE)

/proc/map_loader_yield(batch, minimal = FALSE)
	SSatoms?.map_loader_pause(batch)
	if(minimal)
		sleep(-1)
	else
		stoplag()
	SSatoms?.map_loader_resume(batch)

/// Cached parses of .dmm files, keyed by the hash of their text: a file can change during the round.
var/global/list/cached_parsed_maps = list()

/datum/grid_set
	var/xcrd
	var/ycrd
	var/zcrd
	var/list/gridLines

/datum/parsed_map
	var/original_path
	var/map_format = MAP_DMM
	/// The length of a key in this file. The DMM specification promises this is static.
	var/key_len = 0
	/// The longest row encountered. In TGM, that is a single key.
	var/line_len = 0
	/// Maps model keys to their unparsed definitions.
	var/list/grid_models = list()
	/// Maps model keys to list(members, member_attributes).
	var/list/model_cache
	var/list/gridSets = list()
	/// Unoffset bounds. Null on parse failure.
	var/list/parsed_bounds
	var/list/bounds

	var/static/regex/dmm_regex = new(@'"([a-zA-Z]+)" = (?:\(\n|\()((?:.|\n)*?)\)\n(?!\t)|\((\d+),(\d+),(\d+)\) = \{"([a-zA-Z\n]*)"\}', "g")

/datum/parsed_map/New(var/tfile)
	if(isfile(tfile))
		original_path = "[tfile]"
		tfile = file2text(tfile)
	else if(isnull(tfile))
		return

	bounds = list(INFINITY, INFINITY, INFINITY, -INFINITY, -INFINITY, -INFINITY)

	var/list/local_bounds = bounds
	var/list/local_grid_models = grid_models
	var/local_key_len = key_len
	var/local_line_len = line_len
	var/stored_index = 1
	var/list/regex_output

	while(dmm_regex.Find(tfile, stored_index))
		stored_index = dmm_regex.next
		regex_output = dmm_regex.group

		if(regex_output[1])
			var/model_key = regex_output[1]
			if(local_grid_models[model_key])
				continue
			if(local_key_len != length(model_key))
				if(!local_key_len)
					local_key_len = length(model_key)
				else
					CRASH("Inconsistent key length in DMM")
			local_grid_models[model_key] = regex_output[2]

		else if(regex_output[3])
			if(!local_key_len)
				CRASH("Coords before model definition in DMM")

			var/datum/grid_set/grid_set = new
			grid_set.xcrd = text2num(regex_output[3])
			grid_set.ycrd = text2num(regex_output[4])
			grid_set.zcrd = text2num(regex_output[5])

			var/list/grid_lines = splittext(regex_output[6], "\n")
			var/leading_blanks = 0
			while(leading_blanks < length(grid_lines) && grid_lines[++leading_blanks] == "")
			if(leading_blanks > 1)
				grid_lines.Cut(1, leading_blanks)
			if(length(grid_lines) && grid_lines[length(grid_lines)] == "")
				grid_lines.Cut(length(grid_lines))
			if(!length(grid_lines))
				continue

			grid_set.gridLines = grid_lines
			gridSets += grid_set

			local_bounds[MAP_MINX] = min(local_bounds[MAP_MINX], grid_set.xcrd)
			local_bounds[MAP_MINY] = min(local_bounds[MAP_MINY], grid_set.ycrd)
			local_bounds[MAP_MINZ] = min(local_bounds[MAP_MINZ], grid_set.zcrd)
			local_bounds[MAP_MAXY] = max(local_bounds[MAP_MAXY], grid_set.ycrd + length(grid_lines) - 1)
			local_bounds[MAP_MAXZ] = max(local_bounds[MAP_MAXZ], grid_set.zcrd)

			var/grid_line_len = 0
			for(var/grid_line in grid_lines)
				grid_line_len = max(grid_line_len, length(grid_line))
			local_line_len = max(local_line_len, grid_line_len)
			local_bounds[MAP_MAXX] = max(local_bounds[MAP_MAXX], grid_set.xcrd + grid_line_len / local_key_len - 1)
		CHECK_TICK

	if(local_bounds[MAP_MINX] == INFINITY)
		bounds = null
		parsed_bounds = null
	else
		parsed_bounds = bounds.Copy()

	key_len = local_key_len
	line_len = local_line_len
	map_format = line_len == key_len ? MAP_TGM : MAP_DMM
	if(bounds)
		build_cache()

/datum/parsed_map/proc/build_cache()
	if(model_cache)
		return model_cache
	model_cache = list()
	for(var/model_key in grid_models)
		var/model = grid_models[model_key]
		model_cache[model_key] = findtext(model, "\n") ? parse_tgm_model(model, model_key) : parse_dmm_model(model, model_key)
	return model_cache

/// Parses a model written as TGM does, which permits us to parse one meaningful statement per line.
/datum/parsed_map/proc/parse_tgm_model(model, model_key)
	var/list/members = list()
	var/list/members_attributes = list()
	var/list/current_attributes
	var/editing = FALSE

	for(var/model_line in splittext(model, "\n"))
		var/line = trim(model_line)
		if(!length(line))
			continue

		if(editing)
			if(copytext(line, 1, 2) == "}")
				editing = FALSE
				continue

			if(copytext(line, length(line), 0) == ";")
				line = copytext(line, 1, length(line))
			var/equal_position = findtext(line, "=")
			if(!equal_position)
				continue
			var/attribute_name = trim(copytext(line, 1, equal_position))
			current_attributes[attribute_name] = read_map_value(trim(copytext(line, equal_position + 1)))
			continue

		var/last_character = copytext(line, length(line), 0)
		if(last_character == "}" || (last_character == "," && copytext(line, length(line) - 1, length(line)) == "}"))
			return parse_dmm_model(model, model_key) // Var edits on the same line as their path

		var/path_text = line
		current_attributes = list()
		if(last_character == "{")
			path_text = copytext(line, 1, length(line))
			editing = TRUE
		else if(last_character == ",")
			path_text = copytext(line, 1, length(line))

		var/atom_path = text2path(path_text)
		if(!ispath(atom_path, /atom))
			WARNING("Invalid atom path [path_text] in map model [model_key].")
			continue
		members += atom_path
		members_attributes += list(current_attributes)
		CHECK_TICK

	return list(members, members_attributes)

/// Parses a model written as standard DMM does: compact, with several paths on one line.
/datum/parsed_map/proc/parse_dmm_model(model, model_key)
	var/list/members = list()
	var/list/members_attributes = list()
	model = replacetext(replacetext(model, "\n", ""), "\t", "")

	var/list/delimiters = find_delimiter_positions(model, ",", "{", "}")
	var/member_start = 1
	for(var/index in 1 to delimiters.len + 1)
		var/member_end = index <= delimiters.len ? delimiters[index] : length(model) + 1
		var/member_string = trim(copytext(model, member_start, member_end))
		member_start = member_end + 1
		if(!member_string)
			continue

		var/variables_start = findtext(member_string, "{")
		var/path_text = trim(copytext(member_string, 1, variables_start))
		var/atom_path = text2path(path_text)
		if(!ispath(atom_path, /atom))
			WARNING("Invalid atom path [path_text] in map model [model_key].")
			continue

		members += atom_path
		members_attributes += list(variables_start ? readlist(copytext(member_string, variables_start + 1, length(member_string)), ";") : list())
		CHECK_TICK

	return list(members, members_attributes)

/proc/get_parsed_map(var/dmm_file as file)
	var/map_text = file2text(dmm_file)
	var/hash = md5(map_text)
	if(!cached_parsed_maps[hash])
		var/datum/parsed_map/parsed = new(map_text)
		parsed.original_path = "[dmm_file]"
		cached_parsed_maps[hash] = parsed
	return cached_parsed_maps[hash]

/** Returns list(width, height). */
/dmm_suite/get_map_dimensions(var/dmm_file as file)
	var/datum/parsed_map/parsed = get_parsed_map(dmm_file)
	if(!parsed || !parsed.bounds)
		return list(0, 0)
	return list(
		parsed.bounds[MAP_MAXX] - parsed.bounds[MAP_MINX] + 1,
		parsed.bounds[MAP_MAXY] - parsed.bounds[MAP_MINY] + 1,
	)

/// The key loaded_areas keeps an area under: its path, plus its var edits if it has any.
/dmm_suite/proc/area_cache_key(area_path, list/attributes)
	if(!length(attributes))
		return area_path
	var/list/parts = list("[area_path]")
	for(var/attribute in attributes)
		parts += "[attribute]=[attributes[attribute]]"
	return jointext(parts, ";")

/**
 * Returns the area that tiles of this path and var edits go into, making it if there is none yet.
 *
 * An area with var edits is its own area, as in a compiled map. One without is the area of exactly that type, unless
 * the map element has areas of its own (see own_areas).
 */
/dmm_suite/proc/get_map_area(area_path, list/attributes, datum/map_element/map_element)
	var/own_area = map_element?.own_areas && area_path != /area
	var/list/known_areas = own_area ? map_element.own_area_instances : loaded_areas
	var/area_key = area_cache_key(area_path, attributes)
	var/area/map_area = known_areas[area_key]
	if(map_area && !map_area.gcDestroyed)
		return map_area

	if(!own_area && area_key == area_path)
		map_area = get_area_of_type(area_path)
	else
		_preloader.setup(attributes, area_path)
		map_area = new area_path(null)
		if(use_preloader)
			_preloader.load(map_area)
		if(!own_area)
			var_edited_areas += map_area
	areas |= map_area
	known_areas[area_key] = map_area
	return map_area

/dmm_suite/proc/preload_map_areas(var/list/model_cache, var/list/base_area_models, var/datum/map_element/map_element)
	empty_model_key = null
	for(var/model_key in model_cache)
		var/list/parsed_model = model_cache[model_key]
		var/list/members = parsed_model[1]
		var/list/members_attributes = parsed_model[2]
		if(!members.len)
			continue

		var/area_index = members.len
		var/area_path = members[area_index]
		var/is_base_area_model = members.len == 2 && members[1] == world.turf && !length(members_attributes[1]) && !length(members_attributes[2])
		if(!empty_model_key && is_base_area_model && area_path == world.area)
			empty_model_key = model_key

		var/area/resolved_area
		if(ispath(area_path, /area) && area_path != /area/template_noop)
			resolved_area = get_map_area(area_path, members_attributes[area_index], map_element)

		if(is_base_area_model && isarea(resolved_area) && !isspace(resolved_area))
			if(!resolved_area.alert_holder)
				resolved_area.alert_holder = new(null)
				resolved_area.alert_holder.parent_area = resolved_area
			base_area_models[model_key] = resolved_area
		CHECK_TICK

/**
 * Loads a map while preserving dmm_suite's rotation, overwrite, clipping and
 * spawned-atom collection API. Coordinates in clip arguments are map-relative.
 */
/dmm_suite/load_map(var/dmm_file as file, var/z_offset as num, var/x_offset as num, var/y_offset as num, var/datum/map_element/map_element as null, var/rotate as num, var/overwrite as num, var/clipmin_x as num, var/clipmax_x as num, var/clipmin_y as num, var/clipmax_y as num, var/clipmin_z as num, var/clipmax_z as num, var/collect_atoms = TRUE)
	clipmin_x = max(clipmin_x, 1)
	clipmin_y = max(clipmin_y, 1)
	clipmin_z = max(clipmin_z, 1)
	rotate = ((round(rotate / 90) * 90) % 360 + 360) % 360
	if(!z_offset)
		z_offset = world.maxz + 1

	var/datum/parsed_map/parsed = get_parsed_map(dmm_file)
	if(!parsed || !parsed.bounds)
		CRASH("Map file [dmm_file] failed to parse.")

	var/map_width = parsed.bounds[MAP_MAXX] - parsed.bounds[MAP_MINX] + 1
	var/map_height = parsed.bounds[MAP_MAXY] - parsed.bounds[MAP_MINY] + 1
	var/map_depth = parsed.bounds[MAP_MAXZ] - parsed.bounds[MAP_MINZ] + 1
	clipmax_x = min(clipmax_x, map_width)
	clipmax_y = min(clipmax_y, map_height)
	clipmax_z = min(clipmax_z, map_depth)
	if(clipmin_x > clipmax_x || clipmin_y > clipmax_y || clipmin_z > clipmax_z)
		return list()

	var/rotated_width = (rotate == 90 || rotate == 270) ? map_height : map_width
	var/rotated_height = (rotate == 90 || rotate == 270) ? map_width : map_height
	var/x_check = x_offset + rotated_width
	var/y_check = y_offset + rotated_height
	if((world.maxx < x_check || world.maxy < y_check) && !map.can_enlarge)
		WARNING("Cancelled load of [map_element] due to map bounds.")
		return list()

	var/first_target_z = z_offset + clipmin_z - 1
	var/target_max_z = z_offset + clipmax_z - 1
	while(world.maxz < target_max_z)
		world.maxz++
		map.addZLevel(new /datum/zLevel/away, world.maxz)

	if(world.maxx < x_check)
		var/old_max_x = world.maxx + 1
		world.maxx = x_check
		if(get_base_turf(first_target_z) != /turf/space)
			WARNING("Base turf in map enlargement is not /turf/space. New base turf = [get_base_turf(first_target_z)]")
			for(var/turf/new_x_turf in block(locate(old_max_x, 1, first_target_z), locate(world.maxx, world.maxy, first_target_z)))
				new_x_turf.ChangeTurf(get_base_turf(first_target_z))
		WARNING("Loading [map_element] enlarged the map. New max x = [world.maxx]")
	if(world.maxy < y_check)
		var/old_max_y = world.maxy + 1
		world.maxy = y_check
		if(get_base_turf(first_target_z) != /turf/space)
			WARNING("Base turf in map enlargement is not /turf/space. New base turf = [get_base_turf(first_target_z)]")
			for(var/turf/new_y_turf in block(locate(1, old_max_y, first_target_z), locate(world.maxx, world.maxy, first_target_z)))
				new_y_turf.ChangeTurf(get_base_turf(first_target_z))
		WARNING("Loading [map_element] enlarged the map. New max y = [world.maxy]")

	if(map_element)
		map_element.width = map_width
		map_element.height = map_height
		if(!map_element.location)
			map_element.location = locate(x_offset + 1, y_offset + 1, z_offset)

	var/remove_lag = FALSE
	if(!map_element?.load_at_once && ticker && ticker.current_state > GAME_STATE_PREGAME)
		remove_lag = TRUE

	var/list/base_area_models = list()
	preload_map_areas(parsed.model_cache, base_area_models, map_element)

	// Atoms created by the load are initialized together once it ends, so each initialize() sees the whole map.
	var/batch = "maploader-[++load_batch_count]"
	if(SSatoms && !SSatoms.map_loader_begin(batch))
		return // Map loads don't nest
	if(parsed.map_format == MAP_TGM)
		. = load_tgm(parsed, z_offset, x_offset, y_offset, rotate, overwrite, clipmin_x, clipmax_x, clipmin_y, clipmax_y, clipmin_z, clipmax_z, collect_atoms, remove_lag, base_area_models, batch, map_element)
	else
		. = load_dmm(parsed, z_offset, x_offset, y_offset, rotate, overwrite, clipmin_x, clipmax_x, clipmin_y, clipmax_y, clipmin_z, clipmax_z, collect_atoms, remove_lag, base_area_models, batch, map_element)
	setup_loaded_atmos(SSatoms?.map_loader_stop(batch))

/// Loads TGM directly by columns instead of rebuilding complete rows.
/dmm_suite/proc/load_tgm(var/datum/parsed_map/parsed, var/z_offset, var/x_offset, var/y_offset, var/rotate, var/overwrite, var/clipmin_x, var/clipmax_x, var/clipmin_y, var/clipmax_y, var/clipmin_z, var/clipmax_z, var/collect_atoms, var/remove_lag, var/list/base_area_models, var/batch, var/datum/map_element/map_element)
	var/list/spawned_atoms = list()
	// Objects are placed once every area and turf of the load is down, as in maps compiled into the world.
	var/list/deferred_objects = list()
	var/map_width = parsed.bounds[MAP_MAXX] - parsed.bounds[MAP_MINX] + 1
	var/map_height = parsed.bounds[MAP_MAXY] - parsed.bounds[MAP_MINY] + 1
	var/work_since_yield = 0

	for(var/datum/grid_set/grid_set in parsed.gridSets)
		var/relative_x = grid_set.xcrd - parsed.bounds[MAP_MINX] + 1
		var/relative_z = grid_set.zcrd - parsed.bounds[MAP_MINZ] + 1
		if(relative_x < clipmin_x || relative_x > clipmax_x || relative_z < clipmin_z || relative_z > clipmax_z)
			continue

		var/line_count = length(grid_set.gridLines)
		var/line_index = 1
		while(line_index <= line_count)
			var/relative_y = grid_set.ycrd + line_count - line_index - parsed.bounds[MAP_MINY] + 1
			if(relative_y < clipmin_y || relative_y > clipmax_y)
				line_index++
				continue

			var/model_key = grid_set.gridLines[line_index]
			var/list/parsed_model = parsed.model_cache[model_key]
			if(!parsed_model)
				CRASH("Undefined model key in TGM: [model_key]")

			// Startup loading can assign a vertical run of unchanged default turfs to one area at once.
			if(!collect_atoms && !overwrite && rotate == 0)
				var/area/base_area = base_area_models[model_key]
				if(base_area)
					var/run_end = line_index
					while(run_end < line_count && grid_set.gridLines[run_end + 1] == model_key)
						var/next_relative_y = grid_set.ycrd + line_count - (run_end + 1) - parsed.bounds[MAP_MINY] + 1
						if(next_relative_y < clipmin_y || next_relative_y > clipmax_y)
							break
						run_end++
					var/run_low_y = grid_set.ycrd + line_count - run_end - parsed.bounds[MAP_MINY] + 1
					base_area.contents.Add(block(
						locate(x_offset + relative_x, y_offset + run_low_y, z_offset + relative_z - 1),
						locate(x_offset + relative_x, y_offset + relative_y, z_offset + relative_z - 1),
					))
					work_since_yield += run_end - line_index + 1
					line_index = run_end + 1
					if(work_since_yield >= 500)
						LOADER_CHECK_TICK(batch)
						work_since_yield = 0
					continue
				if(model_key == empty_model_key)
					line_index++
					if(++work_since_yield >= 500)
						LOADER_CHECK_TICK(batch)
						work_since_yield = 0
					continue

			var/target_x
			var/target_y
			switch(rotate)
				if(0)
					target_x = x_offset + relative_x
					target_y = y_offset + relative_y
				if(90)
					target_x = x_offset + relative_y
					target_y = y_offset + map_width - relative_x + 1
				if(180)
					target_x = x_offset + map_width - relative_x + 1
					target_y = y_offset + map_height - relative_y + 1
				if(270)
					target_x = x_offset + map_height - relative_y + 1
					target_y = y_offset + relative_x

			var/list/new_atoms = parse_grid(parsed_model, target_x, target_y, z_offset + relative_z - 1, rotate, overwrite, collect_atoms, deferred_objects, map_element)
			if(collect_atoms)
				spawned_atoms |= new_atoms
			line_index++
			if(remove_lag)
				LOADER_CHECK_TICK(batch)
			else if(!collect_atoms && ++work_since_yield >= 100)
				LOADER_CHECK_TICK(batch)
				work_since_yield = 0

		if(collect_atoms && !remove_lag)
			LOADER_SLEEP(batch)
	load_deferred_objects(deferred_objects, rotate, overwrite, collect_atoms ? spawned_atoms : null, remove_lag, batch)
	return spawned_atoms

/// Loads standard DMM grid sets using each block's embedded coordinates.
/dmm_suite/proc/load_dmm(var/datum/parsed_map/parsed, var/z_offset, var/x_offset, var/y_offset, var/rotate, var/overwrite, var/clipmin_x, var/clipmax_x, var/clipmin_y, var/clipmax_y, var/clipmin_z, var/clipmax_z, var/collect_atoms, var/remove_lag, var/list/base_area_models, var/batch, var/datum/map_element/map_element)
	var/list/spawned_atoms = list()
	// Objects are placed once every area and turf of the load is down, as in maps compiled into the world.
	var/list/deferred_objects = list()
	var/map_width = parsed.bounds[MAP_MAXX] - parsed.bounds[MAP_MINX] + 1
	var/map_height = parsed.bounds[MAP_MAXY] - parsed.bounds[MAP_MINY] + 1
	var/key_len = parsed.key_len
	var/work_since_yield = 0

	for(var/datum/grid_set/grid_set in parsed.gridSets)
		var/relative_z = grid_set.zcrd - parsed.bounds[MAP_MINZ] + 1
		if(relative_z < clipmin_z || relative_z > clipmax_z)
			continue

		var/line_count = length(grid_set.gridLines)
		for(var/line_index in 1 to line_count)
			var/relative_y = grid_set.ycrd + line_count - line_index - parsed.bounds[MAP_MINY] + 1
			if(relative_y < clipmin_y || relative_y > clipmax_y)
				continue

			var/grid_line = grid_set.gridLines[line_index]
			var/tile_count = length(grid_line) / key_len
			var/tile_index = 1
			while(tile_index <= tile_count)
				var/relative_x = grid_set.xcrd + tile_index - 1 - parsed.bounds[MAP_MINX] + 1
				if(relative_x < clipmin_x || relative_x > clipmax_x)
					tile_index++
					continue

				var/model_position = 1 + (tile_index - 1) * key_len
				var/model_key = copytext(grid_line, model_position, model_position + key_len)
				var/list/parsed_model = parsed.model_cache[model_key]
				if(!parsed_model)
					CRASH("Undefined model key in DMM: [model_key]")

				// Standard DMM rows make horizontal base-area runs cheap to assign in bulk.
				if(!collect_atoms && !overwrite && rotate == 0)
					var/area/base_area = base_area_models[model_key]
					if(base_area)
						var/run_end = tile_index
						while(run_end < tile_count)
							var/next_relative_x = grid_set.xcrd + run_end - parsed.bounds[MAP_MINX] + 1
							if(next_relative_x < clipmin_x || next_relative_x > clipmax_x)
								break
							var/next_position = 1 + run_end * key_len
							if(copytext(grid_line, next_position, next_position + key_len) != model_key)
								break
							run_end++
						var/run_high_x = grid_set.xcrd + run_end - 1 - parsed.bounds[MAP_MINX] + 1
						base_area.load_runtime_map_block(x_offset + relative_x, x_offset + run_high_x, y_offset + relative_y, z_offset + relative_z - 1)
						work_since_yield += run_end - tile_index + 1
						tile_index = run_end + 1
						if(work_since_yield >= 500)
							LOADER_CHECK_TICK(batch)
							work_since_yield = 0
						continue
					if(model_key == empty_model_key)
						tile_index++
						if(++work_since_yield >= 500)
							LOADER_CHECK_TICK(batch)
							work_since_yield = 0
						continue

				var/target_x
				var/target_y
				switch(rotate)
					if(0)
						target_x = x_offset + relative_x
						target_y = y_offset + relative_y
					if(90)
						target_x = x_offset + relative_y
						target_y = y_offset + map_width - relative_x + 1
					if(180)
						target_x = x_offset + map_width - relative_x + 1
						target_y = y_offset + map_height - relative_y + 1
					if(270)
						target_x = x_offset + map_height - relative_y + 1
						target_y = y_offset + relative_x

				var/list/new_atoms = parse_grid(parsed_model, target_x, target_y, z_offset + relative_z - 1, rotate, overwrite, collect_atoms, deferred_objects, map_element)
				if(collect_atoms)
					spawned_atoms |= new_atoms
				tile_index++
				if(remove_lag)
					LOADER_CHECK_TICK(batch)
				else if(!collect_atoms && ++work_since_yield >= 100)
					LOADER_CHECK_TICK(batch)
					work_since_yield = 0

			if(collect_atoms && !remove_lag)
				LOADER_SLEEP(batch)
	load_deferred_objects(deferred_objects, rotate, overwrite, collect_atoms ? spawned_atoms : null, remove_lag, batch)
	return spawned_atoms

/** Instantiates one parsed map model at a coordinate. Given deferred_objects, it places only the area and turf, and queues the model's objects for load_deferred_objects(). */
/dmm_suite/proc/parse_grid(var/list/parsed_model, var/xcrd as num, var/ycrd as num, var/zcrd as num, var/rotate as num, var/overwrite as num, var/collect_atoms = TRUE, var/list/deferred_objects, var/datum/map_element/map_element)
	var/list/members = parsed_model[1]
	var/list/members_attributes = parsed_model[2]
	var/list/spawned_atoms = collect_atoms ? list() : null
	if(!members.len)
		return spawned_atoms

	var/area_index = members.len
	var/atom/instance
	var/area_passthrough = members[area_index] == /area/template_noop
	if(area_passthrough)
		instance = get_area(locate(xcrd, ycrd, zcrd))
	else if(ispath(members[area_index], /area))
		instance = get_map_area(members[area_index], members_attributes[area_index], map_element)
	if(!isarea(instance))
		WARNING("Instance at [members[area_index]] is not an area!")
		return spawned_atoms

	if(!isspace(instance))
		var/area/loaded_area = instance
		if(!loaded_area.alert_holder)
			loaded_area.alert_holder = new(null)
			loaded_area.alert_holder.parent_area = loaded_area
		instance.contents.Add(locate(xcrd, ycrd, zcrd))
		if(collect_atoms)
			spawned_atoms.Add(instance)

	var/first_turf_index = 1
	while(first_turf_index < area_index && !ispath(members[first_turf_index], /turf))
		first_turf_index++
	if(first_turf_index >= area_index)
		WARNING("Map model has no turf at [xcrd], [ycrd], [zcrd].")
		return spawned_atoms

	var/last_turf_index = first_turf_index
	while(last_turf_index + 1 < area_index && ispath(members[last_turf_index + 1], /turf))
		last_turf_index++

	//A tile that passes both its turf and its area through is left as it is, so overwriting doesn't clear what's already on it (e.g. a planet's flora around a ruin)
	var/full_passthrough = area_passthrough && members[last_turf_index] == /turf/template_noop

	if(overwrite && !full_passthrough) //make this come first so lighting overlays don't die
		var/turf/old_turf = locate(xcrd, ycrd, zcrd)
		var/static/list/blacklisted_types = list(/mob/dead/observer, /mob/dview, /atom/movable/lighting_overlay, /atom/movable/border_dummy)
		for(var/atom/thing as anything in old_turf.contents)
			if(!is_type_in_list(thing.type, blacklisted_types))
				qdel(thing)

	var/turf/loaded_turf = instance_atom(members[last_turf_index], members_attributes[last_turf_index], xcrd, ycrd, zcrd, rotate, overwrite, !collect_atoms)
	if(first_turf_index != last_turf_index)
		var/turf_index = first_turf_index
		while(turf_index < last_turf_index)
			var/turf/underlying_turf = members[turf_index]
			var/image/new_underlay = image(icon = null)
			new_underlay.appearance = initial(underlying_turf.appearance)
			loaded_turf.underlays.Add(new_underlay)
			turf_index++

	if(collect_atoms)
		spawned_atoms.Add(loaded_turf)

	if(first_turf_index > 1)
		if(deferred_objects)
			var/position = deferred_objects.len
			deferred_objects.len += 4
			deferred_objects[position + 1] = parsed_model
			deferred_objects[position + 2] = xcrd
			deferred_objects[position + 3] = ycrd
			deferred_objects[position + 4] = zcrd
		else
			parse_objects(parsed_model, xcrd, ycrd, zcrd, rotate, overwrite, spawned_atoms)

	if(collect_atoms && !spawned_atoms.len)
		WARNING("No atoms spawned in grid parse!")
	return spawned_atoms

/** Instantiates the objects of one parsed map model at a coordinate, adding them to spawned_atoms if given. */
/dmm_suite/proc/parse_objects(var/list/parsed_model, var/xcrd, var/ycrd, var/zcrd, var/rotate, var/overwrite, var/list/spawned_atoms)
	var/list/members = parsed_model[1]
	var/list/members_attributes = parsed_model[2]
	for(var/index = 1, index <= members.len && !ispath(members[index], /turf) && !ispath(members[index], /area), index++)
		var/atom/new_atom = instance_atom(members[index], members_attributes[index], xcrd, ycrd, zcrd, rotate, overwrite)
		if(spawned_atoms && new_atom && !new_atom.gcDestroyed)
			spawned_atoms.Add(new_atom)

/** Places the objects parse_grid() queued, in the order it queued them. */
/dmm_suite/proc/load_deferred_objects(var/list/deferred_objects, var/rotate, var/overwrite, var/list/spawned_atoms, var/remove_lag, var/batch)
	var/work_since_yield = 0
	for(var/position = 1, position < deferred_objects.len, position += 4)
		parse_objects(deferred_objects[position], deferred_objects[position + 1], deferred_objects[position + 2], deferred_objects[position + 3], rotate, overwrite, spawned_atoms)
		if(remove_lag)
			LOADER_CHECK_TICK(batch)
		else if(++work_since_yield >= 100)
			LOADER_CHECK_TICK(batch)
			work_since_yield = 0

/dmm_suite/proc/instance_atom(var/path, var/list/attributes, var/x, var/y, var/z, var/rotate, var/overwrite, var/direct_turf_load = FALSE)
	if(!path)
		return
	// A loaded tile of the base turf keeps what is already there, unless this is the main map loading into an empty world.
	if(!overwrite && !direct_turf_load && path == get_base_turf(z))
		return locate(x, y, z)
	var/timestart = world.timeofday
	var/atom/instance
	_preloader.setup(attributes, path)

	var/turf/target_turf = locate(x, y, z)
	if(!target_turf)
		WARNING("Turf at [x], [y], [z] not found!")
		return
	if(ispath(path, /turf))
		instance = target_turf
		if(path != target_turf.type && path != /turf/template_noop)
			if(direct_turf_load)
				instance = new path(target_turf)
			else
				instance = target_turf.ChangeTurf(path, allow = 1)
			target_turf = instance
	else
		instance = new path(target_turf)

	if(rotate && instance)
		instance.map_element_rotate(rotate)
	if(use_preloader && instance)
		_preloader.load(instance)

	var/time_to_instance = world.timeofday - timestart
	if(time_to_instance > 1)
		log_debug("Slow atom instance. [instance] ([instance.type]) at [target_turf?.x],[target_turf?.y],[target_turf?.z] took [time_to_instance / 10] seconds to instance.")
	return instance

//text trimming (both directions) helper proc
/proc/trim_text(var/what as text)
	while(length(what) && (findtext(what," ",1,2)))
		what=copytext(what,2,0)
	while(length(what) && (findtext(what," ",length(what),0)))
		what=copytext(what,1,length(what))
	return what

//find the positions of the delimiters, skipping whatever is in a string, or between opening_escape and closing_escape
//an opening_escape that never closes is just part of the text
/proc/find_delimiter_positions(var/text as text,var/delimiter=",",var/opening_escape="(",var/closing_escape=")")
	var/list/positions = list()
	if(!findtext(text,delimiter))
		return positions

	var/special_characters = quote + delimiter + opening_escape + closing_escape
	var/list/found_before = list()//for each opening_escape that is still open, how many delimiters came before it
	var/position = 1 + nonspantext(text,special_characters)
	while(position <= length(text))
		var/character = copytext(text,position,position + 1)
		if(character == quote)
			position = find_closing_quote(text,position + 1)
			if(!position)//never closed
				break
		else if(character == delimiter)
			positions += position
		else if(character == opening_escape)
			found_before += positions.len
		else if(found_before.len)//the delimiters since its opening_escape don't count
			positions.len = found_before[found_before.len]
			found_before.len--
		position += 1 + nonspantext(text,special_characters,position + 1)
	return positions

//find the quote that ends the string that position is in, skipping the ones that are part of it (\")
/proc/find_closing_quote(var/text as text,var/position as num)
	. = findtext(text,quote,position)
	var/backslash = findtext(text,"\\",position,.)
	while(. && backslash)
		position = backslash + 2//past the backslash and the character it escapes
		. = findtext(text,quote,position)
		backslash = findtext(text,"\\",position,.)

//turn a string from a map file, with its quotes, into the text that it is in a compiled map
/proc/read_quoted_text(var/text as text)
	text = copytext(text,2,find_closing_quote(text,2))
	. = ""
	var/position = 1
	var/backslash = findtext(text,"\\")
	while(backslash)
		. += copytext(text,position,backslash)
		position = backslash + 1
		if(copytext(text,position,position + 9) == "improper ")//the space belongs to the macro
			. += "\improper"
			position += 9
		else if(copytext(text,position,position + 7) == "proper ")
			. += "\proper"
			position += 7
		else
			var/escaped = copytext(text,position,position + 1)
			switch(escaped)
				if("n")
					. += "\n"
					position++
				if("t")
					. += "\t"
					position++
				if("\"","\\","\[","]")
					. += escaped
					position++
				else//any other macro (\red, \the...) stays as it's written
					. += "\\"
		backslash = findtext(text,"\\",position)
	. += copytext(text,position)

//turn a value from a map file into what it is in a compiled map
/proc/read_map_value(var/text as text)
	if(findtext(text,quote,1,2))
		return read_quoted_text(text)

	var/number = text2num(text)
	if(isnum(number))
		return number

	if(text == "null")
		return null

	if(copytext(text,1,6) == "list(")
		return readlist(copytext(text,6,length(text)))

	if(findtext(text,"'",1,2))
		return file(copytext(text,2,length(text)))

	if(findtext(text,"/",1,2))
		return text2path(text) || text

	return text

//build a list from variables in text form (e.g {var1="derp"; var2; var3=7} => list(var1="derp", var2, var3=7))
//return the filled list
/proc/readlist(var/text as text,var/delimiter=",")


	var/list/to_return = list()
	var/in_list = (delimiter == ",")//these are the entries of a list, and not the variables of an object

	var/position
	var/old_position = 1
	var/index = 1
	var/list/delimiters = find_delimiter_positions(text,delimiter)

	do
		//find next delimiter that is not within  "..." or (...)
		position = index <= delimiters.len ? delimiters[index] : 0
		index++

		//check if this is a simple variable (as in list(var1, var2)) or an associative one (as in list(var1="foo",var2=7))
		var/equal_position = findtext(text,"=",old_position, position)
		if(equal_position && in_list)//one in a string or in another list doesn't count
			var/list/equals = find_delimiter_positions(copytext(text,old_position,position),"=")
			equal_position = equals.len ? equals[1] + old_position - 1 : 0

		var/trim_left = trim_text(copytext(text,old_position,(equal_position ? equal_position : position)))//the name of the variable
		old_position = position + 1

		if(trim_left == "")//nothing in here, as in list()
			continue

		if(in_list)
			trim_left = read_map_value(trim_left)

		if(equal_position)//associative var, so do the association
			to_return[trim_left] = read_map_value(trim_text(copytext(text,equal_position + 1,position)))//the content of the variable

		else//simple var
			to_return.len++
			to_return[to_return.len] = trim_left

	while(position != 0)

	return to_return

// Simulates DM's multiple-turfs-on-one-tile underlay behavior.
/dmm_suite/proc/add_underlying_turf(var/turf/placed, var/turf/underturf, var/list/turfs_underlays)
	if(underturf.density)
		placed.setDensity(TRUE)
	if(underturf.opacity)
		placed.opacity = 1
	placed.underlays += turfs_underlays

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

#undef MAP_DMM
#undef MAP_TGM
#undef MAP_MINX
#undef MAP_MINY
#undef MAP_MINZ
#undef MAP_MAXX
#undef MAP_MAXY
#undef MAP_MAXZ

#undef LOADER_CHECK_TICK
#undef LOADER_SLEEP
