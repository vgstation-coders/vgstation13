/proc/get_nanoui_map_zlevels()
	var/static/list/cached_levels
	var/static/cached_maxz
	if (isnull(cached_levels) || cached_maxz != world.maxz)
		var/list/levels = list()
		for (var/z in list(map.zMainStation, map.zTCommSat, map.zDerelict, map.zAsteroid, map.zDeepSpace))
			if (!isnum(z) || z < 1 || z > world.maxz)
				continue
			if (z in levels)
				continue
			levels += z
		cached_levels = levels
		cached_maxz = world.maxz
	return cached_levels

/// The z level a tracker map shows until the user picks another one.
/proc/get_nanoui_default_map_z()
	if (map && isnum(map.zMainStation) && map.zMainStation >= 1 && map.zMainStation <= world.maxz)
		return map.zMainStation
	return 1

/// The four NanoUI-era files that still reach a browser, served through the tg asset cache under their plain names.
/datum/tg_asset/nanoui
	var/list/common = list()
	var/list/minimaps = list()
	/// Minimaps that did not exist when register() ran; re-checked whenever a UI opens.
	var/list/pending_minimaps = list()

	var/list/common_dirs = list(
		"nano/css/",
		"nano/images/",
	)

	var/list/asset_extensions = list(
		"css",
		"js",
		"png",
		"jpg",
		"jpeg",
		"gif",
		"svg",
		"ico",
		"woff",
		"woff2",
		"ttf",
		"eot",
		"htm",
		"html",
	)

/datum/tg_asset/nanoui/register()
	register_dirs(common_dirs, common)
	register_minimaps()

/// Crawls one level of each directory, skipping source art (.xcf/.fla) no window references.
/datum/tg_asset/nanoui/proc/register_dirs(list/dirs, list/into, extension_filter = null)
	for (var/path in dirs)
		var/list/filenames = flist(path)
		if (!filenames)
			continue
		for (var/filename in filenames)
			if (copytext(filename, length(filename)) == "/")
				continue
			if (extension_filter)
				if (copytext(filename, -length(extension_filter)) != extension_filter)
					continue
			else if (!is_browser_asset(filename))
				continue

			var/datum/asset_cache_item/ACI = register_file(filename, path + filename)
			if (ACI)
				into[filename] = ACI

/datum/tg_asset/nanoui/proc/is_browser_asset(filename)
	var/dot = findlasttext(filename, ".")
	if (!dot)
		return FALSE
	var/ext = lowertext(copytext(filename, dot + 1))
	return (ext in asset_extensions)

/// Registers one file under its plain name; returns the cache item, or null if it is unusable.
/datum/tg_asset/nanoui/proc/register_file(asset_name, file_path)
	if (!fexists(file_path))
		return null

	var/datum/asset_cache_item/ACI = SSassets.transport.register_asset(asset_name, fcopy_rsc(file_path))
	if (!ACI)
		return null

	// The generated HTML resolves these by filename, never by the hashed tg
	// name, so they must stay on the browse_rsc transport even when a
	// CDN/webroot transport is configured.
	ACI.legacy = TRUE
	ACI.keep_local_name = TRUE
	return ACI

/// Path of a pre-rendered tracker map image; the single place the asset side spells it.
/datum/tg_asset/nanoui/proc/minimap_file_path(z)
	return "data/minimaps/map_[map.nameShort][z].png"

/// Registers the minimaps the tracker map may display; missing ones are retried from ensure_ready().
/datum/tg_asset/nanoui/proc/register_minimaps()
	for (var/z in get_nanoui_map_zlevels())
		var/asset_name = "[map.nameShort][z].png"
		if (minimaps[asset_name])
			continue

		var/file_path = minimap_file_path(z)
		if (!fexists(file_path))
			pending_minimaps[asset_name] = file_path
			continue

		var/datum/asset_cache_item/ACI = register_file(asset_name, file_path)
		if (ACI)
			minimaps[asset_name] = ACI
			pending_minimaps -= asset_name

/// Picks up minimaps and z levels that appeared after SSassets initialised.
/datum/tg_asset/nanoui/ensure_ready()
	register_minimaps()
	return src

/// Sends the common files plus the minimaps.
/datum/tg_asset/nanoui/send(client)
	. = SSassets.transport.send_assets(client, minimaps)
	. = SSassets.transport.send_assets(client, common) || .

/// Sends every registered asset even if the client has it, for the "Resend Resources" fallback.
/datum/tg_asset/nanoui/proc/send_all(client)
	forget_sent(client)
	. = SSassets.transport.send_assets(client, minimaps)
	. = SSassets.transport.send_assets(client, common) || .

/// Drop this datum's assets from the client's sent_assets record.
/datum/tg_asset/nanoui/proc/forget_sent(client)
	SSassets.transport.forget_sent_assets(client, minimaps)
	SSassets.transport.forget_sent_assets(client, common)

/// Sends some of the common files by name for non-NanoUI windows that load them.
/datum/tg_asset/nanoui/proc/send_common_files(client/client, list/asset_names)
	var/list/to_send = list()
	for (var/asset_name in asset_names)
		var/datum/asset_cache_item/ACI = common[asset_name]
		if (!ACI)
			log_debug("tg assets: `[asset_name]` is not a registered common asset")
			continue
		to_send[asset_name] = ACI
	return SSassets.transport.send_assets(client, to_send, TRUE)

/datum/tg_asset/nanoui/get_url_mappings()
	. = list()
	for (var/asset_name in common)
		.[asset_name] = SSassets.transport.get_asset_url(asset_name, common[asset_name])
	for (var/asset_name in minimaps)
		.[asset_name] = SSassets.transport.get_asset_url(asset_name, minimaps[asset_name])

/datum/tg_asset/nanoui/unregister()
	for (var/asset_name in common)
		SSassets.transport.unregister_asset(asset_name)
	for (var/asset_name in minimaps)
		SSassets.transport.unregister_asset(asset_name)
