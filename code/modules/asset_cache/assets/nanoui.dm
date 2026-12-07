// NanoUI assets are served through the tg asset cache instead of being pushed
// to every client on login.
//
// The plain filenames are part of NanoUI's contract: templates, scripts and
// stylesheets reference each other by bare filename, so every asset has to
// reach the client under its original name (keep_local_name).
//
// Two groups:
//  * common    - the JS/CSS bundle and shared images. Every UI needs these.
//  * templates - the .tmpl files. A window only receives the templates its
//                /datum/nanoui actually references.
// Minimaps are a third, separately gated group: they are large (~1.5 MB for
// Box) and only map windows can display them, so they go out with the first
// window that has the map enabled, not with every UI.
/datum/tg_asset/nanoui
	var/list/common = list()
	var/list/templates = list()
	var/list/minimaps = list()
	// Minimaps that did not exist when register() ran. Minimap generation is a
	// separate (optional) startup step, so re-check these whenever a UI opens.
	var/list/pending_minimaps = list()

	var/list/common_dirs = list(
		"nano/css/",
		"nano/images/",
		"nano/js/",
	)
	var/template_dir = "nano/templates/"

	// Only browser-loadable files are sent. The nano directories also contain
	// source art (.xcf/.fla), which no UI has ever referenced.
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
	var/list/found_templates = list()
	register_dirs(list(template_dir), found_templates, ".tmpl")
	templates = found_templates
	register_minimaps()

/// Crawl one level of each directory. This mirrors the old nanomanager scan,
/// which deliberately skipped subdirectories (nano/js/libraries/ holds
/// unminified reference copies that are never served).
/datum/tg_asset/nanoui/proc/register_dirs(list/dirs, list/into, extension_filter = null)
	for (var/path in dirs)
		var/list/filenames = flist(path)
		if (!filenames)
			continue
		for (var/filename in filenames)
			if (copytext(filename, length(filename)) == "/") // directories end with a slash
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

/// Register one file under its plain name. Returns the cache item, or null if
/// the file does not exist (or is not usable as an asset).
/datum/tg_asset/nanoui/proc/register_file(asset_name, file_path)
	if (!fexists(file_path))
		return null

	var/datum/asset_cache_item/ACI = SSassets.transport.register_asset(asset_name, fcopy_rsc(file_path))
	if (!ACI)
		return null

	// NanoUI resolves assets by filename, never by the hashed tg name. `legacy`
	// keeps them on the browse_rsc transport even when a CDN/webroot transport
	// is configured, because the generated HTML has no way to learn the URL.
	ACI.legacy = TRUE
	ACI.keep_local_name = TRUE
	return ACI

/// Path of a NanoUI minimap. Mirrors getMinimapFile(z) in the (currently not
/// compiled) interactive_map.dm, which is the generator of these files; keep
/// this as the single place the asset side spells the path.
/datum/tg_asset/nanoui/proc/minimap_file_path(z)
	return "data/minimaps/map_[map.nameShort][z].png"

/// Register the minimaps the UI map may display. Minimap generation lives
/// outside the asset subsystem and is often disabled, so a missing file is not
/// an error - it is retried from ensure_ready() when a UI opens.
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

/// Pick up minimaps generated after SSassets initialised, and z levels that
/// only became valid map levels later (get_nanoui_map_zlevels() follows
/// world.maxz). register_minimaps() skips the ones already registered.
/datum/tg_asset/nanoui/ensure_ready()
	register_minimaps()
	return src

/// Send the common files plus the minimaps (the base /datum/tg_asset/send()
/// contract: everything that is not tied to one window).
/datum/tg_asset/nanoui/send(client)
	. = SSassets.transport.send_assets(client, minimaps)
	. = SSassets.transport.send_assets(client, common) || .

/// Send every registered asset, even the ones the client already has. Used by
/// the "Resend Resources" fallback verb, whose whole purpose is to repair a
/// client that is missing files the server believes it sent.
/datum/tg_asset/nanoui/proc/send_all(client)
	forget_sent(client)
	. = SSassets.transport.send_assets(client, templates)
	. = SSassets.transport.send_assets(client, minimaps) || .
	. = SSassets.transport.send_assets(client, common) || .

/// Drop this datum's assets from the client's sent_assets record.
/datum/tg_asset/nanoui/proc/forget_sent(client)
	SSassets.transport.forget_sent_assets(client, templates)
	SSassets.transport.forget_sent_assets(client, minimaps)
	SSassets.transport.forget_sent_assets(client, common)

/// Send the templates a window references plus the common set it needs to
/// render them, and the minimaps when the window can display the map.
///
/// Called from /datum/nanoui/open() before browse(). vg's tg transport does not
/// preload asset datums on connect, so the common set has to arrive together
/// with the first template or the window loads JS/CSS it never received.
/datum/tg_asset/nanoui/proc/send_templates(client/client, list/template_names, send_map = FALSE)
	if (!client)
		return FALSE
	if (!islist(template_names))
		template_names = list(template_names)

	var/list/to_send = list()
	// template_names is a /datum/nanoui templates list: key -> filename.
	for (var/key in template_names)
		var/template_name = template_names[key]
		if (!istext(template_name))
			template_name = key
		var/datum/asset_cache_item/ACI = templates[template_name]
		if (!ACI)
			log_debug("NanoUI: template `[template_name]` is not registered as an asset")
			continue
		to_send[template_name] = ACI

	// Silent: the first window sends ~30 files, which would otherwise print
	// "Sending Resources..." in the middle of play. The old login push was silent.
	. = SSassets.transport.send_assets(client, to_send, TRUE)
	if (send_map)
		. = SSassets.transport.send_assets(client, minimaps, TRUE) || .
	. = SSassets.transport.send_assets(client, common, TRUE) || .

/// Send some of the common files by name, for non-NanoUI windows that load
/// them (see /datum/html_interface/nanotrasen/sendAssets()). Those used to
/// rely on every nano file being pushed at login.
/datum/tg_asset/nanoui/proc/send_common_files(client/client, list/asset_names)
	var/list/to_send = list()
	for (var/asset_name in asset_names)
		var/datum/asset_cache_item/ACI = common[asset_name]
		if (!ACI)
			log_debug("NanoUI: `[asset_name]` is not a registered common asset")
			continue
		to_send[asset_name] = ACI
	return SSassets.transport.send_assets(client, to_send, TRUE)

/datum/tg_asset/nanoui/get_url_mappings()
	. = list()
	for (var/asset_name in common)
		.[asset_name] = SSassets.transport.get_asset_url(asset_name, common[asset_name])
	for (var/asset_name in templates)
		.[asset_name] = SSassets.transport.get_asset_url(asset_name, templates[asset_name])
	for (var/asset_name in minimaps)
		.[asset_name] = SSassets.transport.get_asset_url(asset_name, minimaps[asset_name])

/datum/tg_asset/nanoui/unregister()
	for (var/asset_name in common)
		SSassets.transport.unregister_asset(asset_name)
	for (var/asset_name in templates)
		SSassets.transport.unregister_asset(asset_name)
	for (var/asset_name in minimaps)
		SSassets.transport.unregister_asset(asset_name)
