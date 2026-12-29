var/global/list/npc_program_dir_map_cache = null
var/global/list/npc_program_tool_map_cache = null
var/global/list/npc_program_valid_cmps_cache = null
var/global/list/npc_program_valid_conds_cache = null
var/global/list/npc_program_unsafe_ops_cache = null

/proc/npc_program_dir_map()
	if(!npc_program_dir_map_cache)
		npc_program_dir_map_cache = list(
			"here" = 0,
			"north" = NORTH,
			"south" = SOUTH,
			"east" = EAST,
			"west" = WEST,
			"northeast" = NORTHEAST,
			"northwest" = NORTHWEST,
			"southeast" = SOUTHEAST,
			"southwest" = SOUTHWEST,
		)
	return npc_program_dir_map_cache

/proc/npc_program_tool_map()
	if(!npc_program_tool_map_cache)
		npc_program_tool_map_cache = list(
			"empty" = null,
			"welder" = /obj/item/tool/weldingtool,
			"screwdriver" = /obj/item/tool/screwdriver,
			"wrench" = /obj/item/tool/wrench,
			"crowbar" = /obj/item/tool/crowbar,
			"wirecutters" = /obj/item/tool/wirecutters,
			"multitool" = /obj/item/device/multitool,
			"analyzer" = /obj/item/device/analyzer,
			"cable" = /obj/item/stack/cable_coil,
		)
	return npc_program_tool_map_cache

/proc/npc_program_valid_cmps()
	if(!npc_program_valid_cmps_cache)
		npc_program_valid_cmps_cache = list("==", "!=", "<", "<=", ">", ">=")
	return npc_program_valid_cmps_cache

/proc/npc_program_valid_conds()
	if(!npc_program_valid_conds_cache)
		npc_program_valid_conds_cache = list("holding_any", "holding_match", "item_in_dir", "obj_in_dir", "mob_in_dir", "var_cmp", "cell_above", "is_unsafe")
	return npc_program_valid_conds_cache

/proc/npc_program_unsafe_ops()
	if(!npc_program_unsafe_ops_cache)
		npc_program_unsafe_ops_cache = list("use_on_mob", "interact_mob")
	return npc_program_unsafe_ops_cache

/proc/npc_program_clean_str(var/raw, var/max_len = NPC_PROGRAM_MAX_STR)
	if(!istext(raw))
		return ""
	return copytext(strip_html_simple(trim(raw)), 1, max_len + 1)

/proc/npc_program_clone_blocks(var/list/src_blocks)
	var/list/out = list()
	if(!islist(src_blocks))
		return out
	for(var/list/blk in src_blocks)
		if(!islist(blk))
			continue
		var/list/copy = blk.Copy()
		if(islist(blk["params"]))
			copy["params"] = blk["params"].Copy()
		if(islist(blk["cond"]))
			copy["cond"] = blk["cond"].Copy()
		if(islist(blk["children"]))
			copy["children"] = npc_program_clone_blocks(blk["children"])
		if(islist(blk["else_children"]))
			copy["else_children"] = npc_program_clone_blocks(blk["else_children"])
		out.Add(list(copy))
	return out

/datum/npc_program
	var/name = "Untitled Program"
	var/list/blocks = list()
	var/loop_program = TRUE
	var/author = null
	var/rev = 0

/datum/npc_program/proc/clone()
	var/datum/npc_program/P = new /datum/npc_program()
	P.name = name
	P.loop_program = loop_program
	P.author = author
	P.blocks = npc_program_clone_blocks(blocks)
	return P

/datum/npc_program/proc/validate_cond(var/list/raw_cond)
	var/list/dirs = npc_program_dir_map()
	var/list/cmps = npc_program_valid_cmps()
	var/list/conds = npc_program_valid_conds()
	var/ctype = islist(raw_cond) ? raw_cond["type"] : "holding_any"
	if(!(ctype in conds))
		ctype = "holding_any"
	var/list/clean = list("type" = ctype)
	switch(ctype)
		if("holding_match")
			clean["match"] = npc_program_clean_str(raw_cond["match"])
		if("item_in_dir", "obj_in_dir", "mob_in_dir")
			var/dkey = raw_cond["dir"]
			clean["dir"] = (dkey in dirs) ? dkey : "north"
			clean["match"] = npc_program_clean_str(raw_cond["match"])
		if("var_cmp")
			clean["var"] = npc_program_clean_str(raw_cond["var"], NPC_PROGRAM_MAX_NAME)
			clean["cmp"] = (raw_cond["cmp"] in cmps) ? raw_cond["cmp"] : "=="
			clean["value"] = npc_program_clean_str(raw_cond["value"])
		if("cell_above")
			var/pct = isnum(raw_cond["value"]) ? raw_cond["value"] : text2num("[raw_cond["value"]]")
			if(isnull(pct))
				pct = NPC_PERCENT / 2
			clean["value"] = clamp(round(pct), 0, NPC_PERCENT)
	return clean

/datum/npc_program/proc/validate_params(var/op, var/list/raw_params)
	var/list/dirs = npc_program_dir_map()
	var/list/tools = npc_program_tool_map()
	var/list/clean = list()
	var/list/src_p = islist(raw_params) ? raw_params : list()
	switch(op)
		if("wait")
			var/t = isnum(src_p["ticks"]) ? src_p["ticks"] : text2num("[src_p["ticks"]]")
			clean["ticks"] = clamp(round(isnull(t) ? 1 : t), 1, NPC_PROGRAM_MAX_WAIT)
		if("repeat")
			var/c = isnum(src_p["count"]) ? src_p["count"] : text2num("[src_p["count"]]")
			clean["count"] = clamp(round(isnull(c) ? 1 : c), 1, NPC_PROGRAM_MAX_REPEAT)
		if("face", "drop", "use_on_turf")
			var/dkey = src_p["dir"]
			clean["dir"] = (dkey in dirs) ? dkey : "north"
		if("equip_tool")
			var/tkey = src_p["tool"]
			clean["tool"] = (tkey in tools) ? tkey : "empty"
		if("pickup", "pull", "use_on_obj", "interact_obj", "use_on_mob", "interact_mob")
			var/dkey = src_p["dir"]
			clean["dir"] = (dkey in dirs) ? dkey : "north"
			clean["match"] = npc_program_clean_str(src_p["match"])
		if("set_var", "change_var")
			clean["var"] = npc_program_clean_str(src_p["var"], NPC_PROGRAM_MAX_NAME)
			clean["value"] = npc_program_clean_str(src_p["value"])
		if("count_items")
			var/dkey = src_p["dir"]
			clean["dir"] = (dkey in dirs) ? dkey : "north"
			clean["match"] = npc_program_clean_str(src_p["match"])
			clean["var"] = npc_program_clean_str(src_p["var"], NPC_PROGRAM_MAX_NAME)
		if("say", "log")
			clean["text"] = npc_program_clean_str(src_p["text"])
	return clean

/datum/npc_program/proc/validate_blocks(var/list/raw_blocks, var/depth = 1, var/list/state = null)
	if(!state)
		state = list("count" = 0, "has_unsafe" = FALSE)
	if(depth > NPC_PROGRAM_MAX_DEPTH)
		return list("ok" = FALSE, "error" = "Routine exceeds maximum nesting depth ([NPC_PROGRAM_MAX_DEPTH]).")
	if(!islist(raw_blocks))
		return list("ok" = FALSE, "error" = "Block list is invalid.")
	var/list/ops = list(
		"wait", "if", "if_else", "repeat", "while", "stop", "restart",
		"face", "equip_tool", "pickup", "drop", "pull", "release",
		"use_on_obj", "use_on_turf", "interact_obj", "use_in_hand",
		"use_on_mob", "interact_mob",
		"set_var", "change_var", "count_items",
		"say", "log",
	)
	var/list/unsafe_ops = npc_program_unsafe_ops()
	var/list/clean_list = list()
	for(var/list/raw in raw_blocks)
		if(!islist(raw))
			return list("ok" = FALSE, "error" = "Malformed block entry.")
		var/op = raw["op"]
		if(!(op in ops))
			return list("ok" = FALSE, "error" = "Unknown block type: [npc_program_clean_str(op, NPC_PROGRAM_MAX_NAME)].")
		state["count"]++
		if(state["count"] > NPC_PROGRAM_MAX_BLOCKS)
			return list("ok" = FALSE, "error" = "Routine exceeds memory capacity ([NPC_PROGRAM_MAX_BLOCKS] steps).")
		if(op in unsafe_ops)
			state["has_unsafe"] = TRUE
		var/list/entry = list(
			"id" = "b[state["count"]]",
			"op" = op,
			"params" = validate_params(op, raw["params"]),
		)
		if(op in list("if", "if_else", "while"))
			entry["cond"] = validate_cond(raw["cond"])
		if(op in list("if", "if_else", "repeat", "while"))
			var/list/sub = validate_blocks(islist(raw["children"]) ? raw["children"] : list(), depth + 1, state)
			if(!sub["ok"])
				return sub
			entry["children"] = sub["blocks"]
		if(op == "if_else")
			var/list/sub_else = validate_blocks(islist(raw["else_children"]) ? raw["else_children"] : list(), depth + 1, state)
			if(!sub_else["ok"])
				return sub_else
			entry["else_children"] = sub_else["blocks"]
		clean_list.Add(list(entry))
	return list("ok" = TRUE, "blocks" = clean_list, "has_unsafe" = state["has_unsafe"], "count" = state["count"])

/datum/npc_program/proc/apply_validated(var/new_name, var/new_loop, var/list/raw_blocks, var/new_author = null)
	var/list/res = validate_blocks(raw_blocks)
	if(!res["ok"])
		return res
	var/clean_name = npc_program_clean_str(new_name, NPC_PROGRAM_MAX_NAME)
	name = length(clean_name) ? clean_name : "Untitled Program"
	loop_program = new_loop ? TRUE : FALSE
	blocks = res["blocks"]
	rev++
	if(!isnull(new_author))
		author = new_author
	return res

/datum/npc_program/proc/to_blueprint()
	var/list/payload = list(
		"v" = NPC_PROGRAM_BLUEPRINT_VERSION,
		"name" = name,
		"loop" = loop_program ? TRUE : FALSE,
		"blocks" = blocks,
	)
	var/encoded = "[NPC_PROGRAM_BLUEPRINT_PREFIX][json_encode(payload)]"
	if(length(encoded) > NPC_PROGRAM_BLUEPRINT_MAX)
		return null
	return encoded

/datum/npc_program/proc/from_blueprint(var/text, var/new_author = null)
	if(!istext(text))
		return list("ok" = FALSE, "error" = "Program code is empty.")
	var/trimmed = trim(text)
	if(length(trimmed) > NPC_PROGRAM_BLUEPRINT_MAX)
		return list("ok" = FALSE, "error" = "Program code exceeds memory limit.")
	var/prefix_len = length(NPC_PROGRAM_BLUEPRINT_PREFIX)
	if(copytext(trimmed, 1, prefix_len + 1) != NPC_PROGRAM_BLUEPRINT_PREFIX)
		return list("ok" = FALSE, "error" = "Program code must start with [NPC_PROGRAM_BLUEPRINT_PREFIX]")
	var/body = copytext(trimmed, prefix_len + 1)
	var/list/decoded = null
	try
		decoded = json_decode(body)
	catch()
		return list("ok" = FALSE, "error" = "Program transfer code is corrupted.")
	if(!islist(decoded) || decoded["v"] != NPC_PROGRAM_BLUEPRINT_VERSION || !islist(decoded["blocks"]))
		return list("ok" = FALSE, "error" = "Unsupported or corrupted program code.")
	return apply_validated(decoded["name"], decoded["loop"], decoded["blocks"], new_author)

/proc/npc_program_starter_presets()
	return list(
		list(
			"id" = "conveyor_sorter",
			"name" = "Conveyor Sorter",
			"desc" = "Moves matching items from West to East.",
			"loop" = TRUE,
			"blocks" = list(
				list(
					"op" = "if_else",
					"cond" = list("type" = "item_in_dir", "dir" = "west", "match" = ""),
					"children" = list(
						list("op" = "pickup", "params" = list("dir" = "west", "match" = "")),
						list("op" = "drop", "params" = list("dir" = "east")),
						list("op" = "change_var", "params" = list("var" = "moved", "value" = "1")),
						list("op" = "log", "params" = list("text" = "Moved item #{moved}")),
					),
					"else_children" = list(
						list("op" = "wait", "params" = list("ticks" = 2)),
					),
				),
			),
		),
		list(
			"id" = "machine_toggle",
			"name" = "Machine Pulse",
			"desc" = "Interacts with an object to the North on a timer.",
			"loop" = TRUE,
			"blocks" = list(
				list("op" = "interact_obj", "params" = list("dir" = "north", "match" = "")),
				list("op" = "wait", "params" = list("ticks" = 4)),
			),
		),
		list(
			"id" = "tool_bench",
			"name" = "Tool Bench",
			"desc" = "Applies wrench to a North object when an item sits on West.",
			"loop" = TRUE,
			"blocks" = list(
				list(
					"op" = "if",
					"cond" = list("type" = "item_in_dir", "dir" = "west", "match" = ""),
					"children" = list(
						list("op" = "equip_tool", "params" = list("tool" = "wrench")),
						list("op" = "use_on_obj", "params" = list("dir" = "north", "match" = "")),
						list("op" = "equip_tool", "params" = list("tool" = "empty")),
						list("op" = "wait", "params" = list("ticks" = 3)),
					),
				),
				list("op" = "wait", "params" = list("ticks" = 1)),
			),
		),
		list(
			"id" = "hallway_greeter",
			"name" = "Hallway Greeter",
			"desc" = "Greets anyone stepping to the South and counts visits.",
			"loop" = TRUE,
			"blocks" = list(
				list(
					"op" = "if",
					"cond" = list("type" = "mob_in_dir", "dir" = "south", "match" = ""),
					"children" = list(
						list("op" = "face", "params" = list("dir" = "south")),
						list("op" = "change_var", "params" = list("var" = "visits", "value" = "1")),
						list("op" = "say", "params" = list("text" = "Hello! Visitor #{visits}.")),
						list("op" = "wait", "params" = list("ticks" = 8)),
					),
				),
				list("op" = "wait", "params" = list("ticks" = 2)),
			),
		),
	)
