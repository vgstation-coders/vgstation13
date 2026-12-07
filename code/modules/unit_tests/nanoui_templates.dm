// Makes sure every NanoUI template is something the running server can
// actually load, and that every template referenced from code exists on disk.
//
// The static checks are deliberately disk-based: NanoUI serves templates as
// resources discovered by /datum/tg_asset/nanoui/proc/register_dirs() using flist() + fexists(),
// so a template can exist in git yet never reach the client. Unit tests run
// from a source checkout, which lets us mirror that exact discovery path.

/datum/unit_test/nanoui_templates
	var/const/template_dir = "nano/templates/"
	var/const/template_ext = ".tmpl"
	var/const/code_dir = "code/"
	var/const/code_ext = ".dm"
	// Loaded by every UI as its layout (see add_template("layout", ...) in nanoui.dm).
	var/const/layout_template = "nano/templates/layout_default.tmpl"
	// This file sits deep enough in code/ to prove the recursive scan works.
	var/const/scan_probe_file = "code/modules/nano/nanoui.dm"

/datum/unit_test/nanoui_templates/start()
	var/list/discovered = discover_templates()

	if (!length(discovered))
		fail("Could not read [template_dir]; unit tests must run from a source checkout.")
		return

	var/list/templates = list()
	collect_files(template_dir, template_ext, templates)

	if (!length(templates))
		fail("No [template_ext] files found in [template_dir].")
		return

	if (!(layout_template in templates))
		fail("[layout_template] is missing; every UI loads it as its layout.")

	for (var/path in templates)
		if (!list_has_exact_name(discovered, path) || !template_token_exists(path))
			fail("[path] exists but is not discoverable by the nanomanager (flist + fexists).")

		var/text = file2text(path)
		if (!text || !length(text))
			fail("[path] is empty.")
			continue

		check_template_includes(path, text)

	scan_code_references()

// Mirrors the nano/templates/ scan of /datum/tg_asset/nanoui/proc/register_dirs().
/datum/unit_test/nanoui_templates/proc/discover_templates()
	var/list/found = list()
	var/list/filenames = flist(template_dir)

	if (!filenames)
		return found

	for (var/filename in filenames)
		if (copytext(filename, -1) == "/") // directories end with a slash
			continue
		if (fexists(template_dir + filename))
			found += template_dir + filename

	return found

// Recursively collect files with the given extension below dir.
/datum/unit_test/nanoui_templates/proc/collect_files(var/dir, var/ext, var/list/out)
	var/list/entries = flist(dir)

	if (!entries)
		return

	for (var/entry in entries)
		if (copytext(entry, -1) == "/")
			collect_files(dir + entry, ext, out)
		else if (copytext(entry, -length(ext)) == ext)
			if (fexists(dir + entry))
				out += dir + entry

// Template includes, if they are ever introduced, must point at real files.
/datum/unit_test/nanoui_templates/proc/check_template_includes(var/path, var/text)
	var/index = findtext(text, template_ext)

	while (index)
		var/token = read_quoted_token(text, index)
		if (token && length(token) > length(template_ext) && !findtext(token, "\[") && !findtext(token, "]"))
			if (!template_token_exists(token))
				fail("[path] includes [token] but no template with exactly that name exists.")
		index = findtext(text, template_ext, index + length(template_ext))

// Any template filename used by DM code that is not a dynamic string must
// resolve to a real file. Comment lines and the extension-only literal are
// ignored so documentation examples don't produce false failures.
/datum/unit_test/nanoui_templates/proc/scan_code_references()
	var/list/files = list()
	collect_files(code_dir, code_ext, files)

	if (!length(files))
		fail("Could not read any [code_ext] files under [code_dir]; unit tests must run from a source checkout.")
		return

	if (!(scan_probe_file in files))
		fail("Recursive scan did not reach [scan_probe_file]; the code-reference check is incomplete.")
		return

	var/references_checked = 0

	for (var/path in files)
		var/text = file2text(path)
		if (!text || !findtext(text, template_ext))
			continue

		var/index = findtext(text, template_ext)
		while (index)
			if (!is_in_comment(text, index))
				var/token = read_quoted_token(text, index)
				if (token && length(token) > length(template_ext) && !findtext(token, "\[") && !findtext(token, "]"))
					references_checked++
					if (!template_token_exists(token))
						fail("[path] references [token] but no template with exactly that name exists.")
			index = findtext(text, template_ext, index + length(template_ext))

	if (!references_checked)
		fail("Found no template references in [code_dir]; the reference scan is not working.")

// Walk left from the extension to the opening quote, but only across filename
// characters. Anything else means this is not a plain string literal.
/datum/unit_test/nanoui_templates/proc/read_quoted_token(var/text, var/index)
	var/start = index

	while (start > 1)
		var/ch = copytext(text, start - 1, start)
		if (ch == "\"")
			break
		if (ch == " " || ch == "\t" || ch == "\n" || ch == "=" || ch == "(" || ch == "," || ch == ";")
			return null
		start--

	if (start <= 1 || copytext(text, start - 1, start) != "\"")
		return null

	var/close = findtext(text, "\"", index)
	if (!close || close <= start)
		return null

	return copytext(text, start, close)

/datum/unit_test/nanoui_templates/proc/is_in_comment(var/text, var/index)
	var/line_start = index
	while (line_start > 1)
		if (copytext(text, line_start - 1, line_start) == "\n")
			break
		line_start--

	var/prefix = copytext(text, line_start, index)

	if (findtext(prefix, "//"))
		return TRUE

	var/trimmed = trim(prefix)
	if (copytext(trimmed, 1, 3) == "//")
		return TRUE
	if (copytext(trimmed, 1, 2) == "*")
		return TRUE
	if (copytext(trimmed, 1, 3) == "/*")
		return TRUE

	return FALSE

// fexists() is case-insensitive on Windows, but the asset cache and the client
// look templates up by their exact filename. Compare case-sensitively against
// flist() so a "APC.tmpl" reference fails here instead of 404ing at runtime.
/datum/unit_test/nanoui_templates/proc/template_token_exists(var/token)
	var/ref_path = findtext(token, "/") ? token : template_dir + token
	var/slash = findlasttext(ref_path, "/")
	if (!slash)
		return FALSE

	var/dir = copytext(ref_path, 1, slash + 1)
	var/base = copytext(ref_path, slash + 1)
	var/list/entries = flist(dir)
	if (!entries)
		return FALSE

	for (var/entry in entries)
		if (cmptextEx(entry, base))
			return fexists(dir + entry)

	return FALSE

/datum/unit_test/nanoui_templates/proc/list_has_exact_name(var/list/haystack, var/needle)
	for (var/item in haystack)
		if (cmptextEx(item, needle))
			return TRUE
	return FALSE
