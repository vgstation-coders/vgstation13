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
		@'[{"title":"C","track":"3"},{"title":"B","track":"2"},{"title":"D"},{"title":"A","track":"1"}]' = "A,B,C,D",
	)
	// Silent on OpenDream, so it's left out there
	var/with_m4a = @'[{"title":"A","track":"1","url":"https://a/1.m4a"},{"title":"C","track":"3","url":"https://a/3.mp3"},{"title":"B","track":"2","url":"https://a/2.ogg"}]'
	#ifdef OPENDREAM
	playlists[with_m4a] = "B,C"
	#else
	playlists[with_m4a] = "A,B,C"
	#endif
	for(var/json in playlists)
		var/list/titles = list()
		for(var/datum/song_info/song in parse_playlist(json))
			titles += song.title
		if(jointext(titles, ",") != playlists[json])
			TEST_FAIL("[json] gave the songs \"[jointext(titles, ",")]\", expected \"[playlists[json]]\"")
