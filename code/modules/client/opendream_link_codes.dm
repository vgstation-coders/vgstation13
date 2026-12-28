// Codes that prove a player's BYOND key to the OpenDream server, where they redeem one with Link-BYOND-Key to play under
// that key (opendream_accounts.dm). This is for while both servers run: once the game is only on OpenDream, the link
// world (tools/byond_link_world) gives the codes.
// Players have the verb only when config/byond_link_secret.txt is there, with the secret the OpenDream server has.
#ifndef OPENDREAM

#define BYOND_LINK_SECRET_FILE "config/byond_link_secret.txt"
#define LINK_CODE_MINUTES 15

/client/New()
	. = ..()
	if(src && fexists(BYOND_LINK_SECRET_FILE))
		verbs += /client/proc/opendream_link_code

/client/proc/opendream_link_code()
	set name = "OpenDream-Link-Code"
	set category = "OOC"
	set desc = "Get a code that lets you play under your BYOND key on the OpenDream server"
	if(IsGuestKey(key))
		to_chat(src, "<span class='warning'>Log in to BYOND and rejoin to get a code. Guests have no key to link.</span>")
		return
	// Read each time and not kept in a variable, so View Variables doesn't show it: with it, anyone can link any key
	var/secret = fexists(BYOND_LINK_SECRET_FILE) ? file2text(BYOND_LINK_SECRET_FILE) : ""
	secret = replacetext(replacetext(secret, "\n", ""), ascii2text(13), "")
	if(length(secret) < 16)
		to_chat(src, "<span class='warning'>Link codes aren't set up on this server.</span>")
		return
	var/code = byond_link_code(key, round(world.realtime / 600) + LINK_CODE_MINUTES, secret)
	src << browse({"<html><head><title>OpenDream link code</title></head>
<body style="font-family: Verdana, sans-serif; font-size: 13px;">
<p>To play as <b>[html_encode(key)]</b> on our OpenDream server, find <b>/vg/station13</b> in the Space Station 14 launcher, then use <b>OOC &gt; Link-BYOND-Key</b> in game and enter:</p>
<p style="font-family: monospace; font-size: 15px; user-select: all;">[code]</p>
<p>It works once, for [LINK_CODE_MINUTES] minutes. Don't share it: whoever enters it gets your key there.</p>
</body></html>"}, "window=opendream_link_code;size=460x260;can_resize=0")

// The code for the key: <key, URL-encoded>.<minute>.<signature>. minute is the last one it works, counted as
// round(world.realtime / 600). Must match link_code() in tools/byond_link_world/byond_link_world.dm, and what
// /datum/opendream_accounts/proc/link_account() checks.
/proc/byond_link_code(key, minute, secret)
	minute = num2text(minute, 10) // A plain "[minute]" prints 1.41865e+007
	var/signature = copytext(md5("[secret]|[key]|[minute]|[secret]"), 1, 13)
	// url_encode() leaves periods in, and they separate the parts
	return "[replacetext(url_encode(key), ".", "%2E")].[minute].[signature]"

#undef BYOND_LINK_SECRET_FILE
#undef LINK_CODE_MINUTES

#endif
