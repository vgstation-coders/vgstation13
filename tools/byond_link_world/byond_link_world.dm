// The world the BYOND server runs once /vg/station plays on OpenDream. See README.md.
// It tells everyone who joins where the game went. If config/byond_link_secret.txt is set, a player
// logged in to BYOND also gets a code that proves their key, which they redeem on the OpenDream server.
//
// A code is <key>.<minute>.<signature>:
// - key: url_encode(key), with its periods as %2E.
// - minute: the last minute it works, counted as round(world.realtime / 600) and written with
//   num2text(minute, 10), since a plain "[minute]" prints 1.41864e+007.
// - signature: the first 12 characters of md5("<secret>|<key>|<minute>|<secret>").
// The OpenDream server checks it with the same secret, so the two servers never need to talk.
// Until the game moves, vgstation13 gives the same codes itself: code/modules/client/opendream_link_codes.dm.

#define LINK_CODE_MINUTES 15
#define LINK_SECRET_FILE "config/byond_link_secret.txt"
#define LINK_GAME_STATE_PREGAME 1 // GAME_STATE_PREGAME in vgstation13's __DEFINES/ticker.dm

/world
	name = "/vg/station"
	// Listed where /vg/station always was. The password is the public one code/hub.dm uses.
	hub = "Exadv1.spacestation13"
	hub_password = "kMZy3U5jJHSiBQjr"
	status = "<b>/vg/station</b> has moved to OpenDream: find it in the Space Station 14 launcher"
	mob = /mob/link_player
	view = 0

var/global/link_secret // null when there's no secret: then players are only told where the game went

/world/New()
	..()
	if(fexists(LINK_SECRET_FILE))
		var/secret = replacetext(replacetext(file2text(LINK_SECRET_FILE), ascii2text(13), ""), "\n", "")
		if(length(secret) >= 16)
			link_secret = secret
	if(!link_secret)
		world.log << "No secret of 16 or more characters in [LINK_SECRET_FILE], so no link codes are given."

// Answers ping, players and status as vgstation13 does, so the tools that watch the server work unchanged.
/world/Topic(T, addr, master, key)
	// Whoever sends the topic is a client too, with the connection "world". ping counts it, as
	// vgstation13 does; players and status count only players.
	var/clients = 0
	var/players = 0
	for(var/client/C)
		clients++
		if(C.connection != "world")
			players++

	switch(T)
		if("ping")
			return clients + 1
		if("players")
			return players
		if("status")
			var/list/s = list()
			s["version"] = "/vg/station link world"
			s["mode"] = "link"
			s["respawn"] = 0
			s["enter"] = 0
			s["ai"] = 0
			s["host"] = null
			s["players"] = 0
			s["map_name"] = "None"
			s["station_time"] = "00:00"
			s["gamestate"] = LINK_GAME_STATE_PREGAME
			s["active_players"] = players
			s["revision"] = "Unable to load revision info from HEAD"
			var/n = 0
			for(var/client/C)
				if(C.connection != "world")
					s["player[n]"] = C.key
					n++
			s["players"] = n
			s["admins"] = 0
			s["afk_admins"] = 0
			return list2params(s)

/proc/link_signature(key, minute)
	return copytext(md5("[link_secret]|[key]|[num2text(minute, 10)]|[link_secret]"), 1, 13)

/proc/link_code(key)
	if(!link_secret || findtext(key, "Guest-") == 1)
		return null
	var/minute = round(world.realtime / 600) + LINK_CODE_MINUTES
	return "[replacetext(url_encode(key), ".", "%2E")].[num2text(minute, 10)].[link_signature(key, minute)]"

/mob/link_player/Login()
	..()
	var/page = {"<html><head><title>/vg/station has moved</title></head>
<body style="font-family: Verdana, sans-serif; font-size: 13px;">
<p><b>/vg/station now runs on OpenDream.</b> Get the Space Station 14 launcher from spacestation14.com and find <b>/vg/station13</b> in its server list.</p>"}
	var/code = link_code(key)
	if(code)
		page += {"<p>To keep your BYOND key there, use <b>OOC &gt; Link-BYOND-Key</b> in game and enter:</p>
<p style="font-family: monospace; font-size: 15px; user-select: all;">[code]</p>
<p>It works once, for [LINK_CODE_MINUTES] minutes.</p>"}
	else if(link_secret)
		page += "<p>Log in to BYOND and rejoin to get a code that keeps your key.</p>"
	src << browse(page + "</body></html>", "window=link;size=460x260;can_resize=0")

#undef LINK_CODE_MINUTES
#undef LINK_SECRET_FILE
#undef LINK_GAME_STATE_PREGAME
