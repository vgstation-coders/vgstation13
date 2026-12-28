// Who hears a jukebox, and what makes it stop or start over. No client is connected, so these check what the area, the
// jukebox and the transmitter hold, not what a player hears.
/datum/unit_test/jukebox
	abstract_type = /datum/unit_test/jukebox

// A jukebox ten seconds into a song. A song that starts over has a new media_start_time.
/datum/unit_test/jukebox/proc/playing_jukebox(var/turf/T, var/url = "https://a/1.mp3")
	var/obj/machinery/media/jukebox/juke = allocate(/obj/machinery/media/jukebox, T)
	play_song(juke, url)
	return juke

/datum/unit_test/jukebox/proc/play_song(var/obj/machinery/media/jukebox/juke, var/url = "https://a/1.mp3")
	juke.playlists = list("a" = "A", "b" = "B")
	juke.playlist_id = "a"
	juke.playlist = list(new /datum/song_info(list("title" = "A", "url" = url, "length" = "1800")))
	juke.current_song = 1
	juke.playing = 1
	juke.update_music()
	juke.media_start_time -= 10 SECONDS

/datum/unit_test/jukebox/proc/check_playing(var/obj/machinery/media/jukebox/juke, var/start_time, var/when)
	var/area/A = get_area(juke)
	TEST_ASSERT(juke.playing && juke.media_url, "The jukebox stopped [when]")
	TEST_ASSERT_EQUAL(juke.media_start_time, start_time, "The song started over [when]")
	TEST_ASSERT_EQUAL(A.media_source, juke, "The jukebox isn't heard in its area [when]")

/datum/unit_test/jukebox/move/start()
	var/turf/here = get_test_turf(0, 0)
	var/turf/elsewhere = get_test_turf(5, 0)
	elsewhere.set_area(new /area/station/custom)
	var/area/first_area = get_area(here)

	var/obj/machinery/media/jukebox/juke = playing_jukebox(here)
	var/start_time = juke.media_start_time
	juke.forceMove(get_test_turf(1, 0))
	check_playing(juke, start_time, "when it moved within an area")
	juke.forceMove(elsewhere)
	check_playing(juke, start_time, "when it moved to another area")
	TEST_ASSERT_NULL(first_area.media_source, "The area the jukebox left still plays it")

	juke.forceMove(null)
	var/area/second_area = get_area(elsewhere)
	TEST_ASSERT_NULL(second_area.media_source, "The area still plays a jukebox that's nowhere")

// Another machine in the area moves along with a jukebox on a shuttle, and must not take over from it
/datum/unit_test/jukebox/move_together/start()
	var/obj/machinery/media/receiver/boombox/wallmount/speaker = allocate(/obj/machinery/media/receiver/boombox/wallmount, get_test_turf(0, 1))
	var/obj/machinery/media/jukebox/juke = playing_jukebox(get_test_turf(0, 0))
	var/start_time = juke.media_start_time
	juke.forceMove(get_test_turf(1, 0))
	speaker.forceMove(get_test_turf(1, 1))
	check_playing(juke, start_time, "when it moved along with a sound system")

/datum/unit_test/jukebox/cargo_cart/start()
	var/obj/machinery/cart/cargo/cart = allocate(/obj/machinery/cart/cargo, get_test_turf(0, 0))
	cart.internal_battery = allocate(/obj/item/weapon/cell, cart)
	var/obj/machinery/media/jukebox/juke = allocate(/obj/machinery/media/jukebox, get_test_turf(0, 1))
	juke.anchored = 0
	TEST_ASSERT(cart.load(juke), "The jukebox couldn't be loaded onto the cart")
	play_song(juke)
	var/start_time = juke.media_start_time
	var/turf/elsewhere = get_test_turf(2, 0)
	elsewhere.set_area(new /area/station/custom)
	for(var/dx in 1 to 3)
		cart.forceMove(get_test_turf(dx, 0))
		TEST_ASSERT_EQUAL(get_turf(juke), get_turf(cart), "The jukebox fell off the cart")
		check_playing(juke, start_time, "after [dx] step\s on a cart")

/datum/unit_test/jukebox/blueprints/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/media/jukebox/juke = playing_jukebox(T)
	var/start_time = juke.media_start_time
	var/area/old_area = get_area(T)
	T.set_area(new /area/station/custom)
	check_playing(juke, start_time, "when its area changed")
	TEST_ASSERT_NULL(old_area.media_source, "The old area still plays the jukebox")

/datum/unit_test/jukebox/eject/start()
	var/obj/machinery/media/jukebox/juke = playing_jukebox(get_test_turf(0, 0))
	juke.eject("b")
	TEST_ASSERT(juke.playing && juke.media_url, "Ejecting another vinyl stopped the music")

	juke.playlists["b"] = "B"
	juke.eject("a")
	TEST_ASSERT(!juke.playing && !juke.media_url, "Ejecting the vinyl that's playing didn't stop the music")
	TEST_ASSERT_EQUAL(juke.playlist_id, "b", "The jukebox didn't go to the vinyl it has left")
	TEST_ASSERT(!length(juke.playlist), "The jukebox kept the songs of the ejected vinyl")

	juke.eject("b")
	TEST_ASSERT(!juke.playlists.len && !juke.playlist_id, "The last vinyl couldn't be ejected")

/datum/unit_test/jukebox/transmitter/start()
	var/obj/machinery/media/transmitter/broadcast/transmitter = allocate(/obj/machinery/media/transmitter/broadcast, get_test_turf(4, 4))
	var/obj/machinery/media/receiver/receiver = allocate(/obj/machinery/media/receiver, get_test_turf(6, 6))
	var/obj/machinery/media/jukebox/first = playing_jukebox(get_test_turf(0, 0))
	var/obj/machinery/media/jukebox/second = playing_jukebox(get_test_turf(0, 2), "https://a/2.mp3")
	var/start_time = first.media_start_time

	// Linked first, then turned on, as a player does it
	transmitter.linkWith(null, second)
	transmitter.linkWith(null, first)
	transmitter.on = 1
	transmitter.update_on()
	TEST_ASSERT_EQUAL(receiver.media_url, first.media_url, "The receiver doesn't play the linked jukebox")
	TEST_ASSERT_EQUAL(first.media_start_time, start_time, "The song started over when the jukebox was linked")

	TEST_ASSERT_EQUAL(transmitter.getLink(2), first, "The menu's link number doesn't find the jukebox")
	TEST_ASSERT(transmitter.unlinkFrom(null, transmitter.getLink(2)), "The jukebox couldn't be unlinked")
	TEST_ASSERT(!transmitter.isLinkedWith(first), "The jukebox is still linked")
	TEST_ASSERT(!first.hooked.len && !first.exclusive_hook, "The unlinked jukebox still sends to the transmitter")
	check_playing(first, start_time, "when it was unlinked")
	TEST_ASSERT_EQUAL(receiver.media_url, second.media_url, "The receiver doesn't play the jukebox that's still linked")

	qdel(transmitter)
	TEST_ASSERT(!second.hooked.len && !second.exclusive_hook, "A jukebox still sends to a destroyed transmitter")
	TEST_ASSERT(!receiver.media_url, "The receiver still plays a destroyed transmitter")

/datum/unit_test/jukebox/transmitter_destroyed_source/start()
	var/obj/machinery/media/transmitter/broadcast/transmitter = allocate(/obj/machinery/media/transmitter/broadcast, get_test_turf(4, 4))
	var/obj/machinery/media/receiver/receiver = allocate(/obj/machinery/media/receiver, get_test_turf(6, 6))
	var/obj/machinery/media/jukebox/juke = playing_jukebox(get_test_turf(0, 0))
	transmitter.on = 1
	transmitter.update_on()
	transmitter.linkWith(null, juke)
	TEST_ASSERT(receiver.media_url, "The receiver doesn't play the linked jukebox")
	qdel(juke)
	TEST_ASSERT(!transmitter.sources.len, "A destroyed jukebox is still linked")
	TEST_ASSERT(!receiver.media_url, "The receiver still plays a destroyed jukebox")

	// Off the air, a transmitter keeps its links but isn't sent the music
	juke = playing_jukebox(get_test_turf(0, 2))
	transmitter.linkWith(null, juke)
	transmitter.on = 0
	transmitter.update_on()
	qdel(juke)
	TEST_ASSERT(!transmitter.sources.len, "A jukebox destroyed while the transmitter was off is still linked")

/datum/unit_test/jukebox/shared_frequency/start()
	var/obj/machinery/media/transmitter/broadcast/transmitter = allocate(/obj/machinery/media/transmitter/broadcast, get_test_turf(4, 4))
	var/obj/machinery/media/transmitter/broadcast/spare = allocate(/obj/machinery/media/transmitter/broadcast, get_test_turf(4, 0))
	var/obj/machinery/media/receiver/receiver = allocate(/obj/machinery/media/receiver, get_test_turf(6, 6))
	var/obj/machinery/media/jukebox/juke = playing_jukebox(get_test_turf(0, 0))
	transmitter.on = 1
	transmitter.update_on()
	transmitter.linkWith(null, juke)
	qdel(spare)
	TEST_ASSERT_EQUAL(receiver.media_url, juke.media_url, "Destroying one transmitter silenced another on its frequency")

/datum/unit_test/jukebox/destroyed_radios/start()
	var/obj/machinery/media/transmitter/broadcast/dj/transmitter = allocate(/obj/machinery/media/transmitter/broadcast/dj)
	var/obj/machinery/media/receiver/boombox/wallmount/muzak/receiver = allocate(/obj/machinery/media/receiver/boombox/wallmount/muzak)
	transmitter.initialize()
	receiver.initialize()
	qdel(transmitter)
	qdel(receiver)
	for(var/freq in media_transmitters)
		TEST_ASSERT(!(transmitter in media_transmitters[freq]), "A destroyed transmitter is still on frequency [freq]")
	for(var/freq in media_receivers)
		TEST_ASSERT(!(receiver in media_receivers[freq]), "A destroyed receiver is still on frequency [freq]")
	allocate(/obj/machinery/media/receiver/boombox/wallmount/muzak) // Tuning in to a frequency nobody sends on any more

/datum/unit_test/jukebox/kick/start()
	var/obj/machinery/media/jukebox/juke = playing_jukebox(get_test_turf(0, 0))
	var/mob/living/carbon/human/kicker = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/construct/armoured/construct = allocate(/mob/living/simple_animal/construct/armoured, get_test_turf(0, 1))
	juke.kick_act(kicker)
	TEST_ASSERT(!juke.playing, "Kicking a jukebox didn't turn it off")
	juke.attack_construct(construct)
	TEST_ASSERT(juke.playing, "Smashing a jukebox didn't turn it back on")

	juke.emagged = 1
	juke.kick_act(kicker)
	TEST_ASSERT(juke.playing, "A kick turned off an emagged jukebox")
	juke.attack_construct(construct)
	TEST_ASSERT(juke.playing, "A construct turned off an emagged jukebox")
