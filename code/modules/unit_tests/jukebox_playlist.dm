// What a media server can answer, and the songs a jukebox makes of it
/datum/unit_test/jukebox_playlist/start()
	var/list/not_playlists = list("", "Need key.", "<error />", "{", "5", "null")
	for(var/text in not_playlists)
		if(!isnull(parse_playlist(text)))
			TEST_FAIL("\"[text]\" was taken for a playlist")

	var/list/playlists = list( // JSON = titles in the order they should play
		"\[\]" = "",
		@'[{"title":"A","length":"100"},{"title":"B","length":"200"}]' = "A,B",
		@'[{"title":"A","track":"1"},{"title":"C","track":"3"},{"title":"B","track":"2"}]' = "A,B,C",
	)
	for(var/json in playlists)
		var/list/titles = list()
		for(var/datum/song_info/song in parse_playlist(json))
			titles += song.title
		if(jointext(titles, ",") != playlists[json])
			TEST_FAIL("[json] gave the songs \"[jointext(titles, ",")]\", expected \"[playlists[json]]\"")
