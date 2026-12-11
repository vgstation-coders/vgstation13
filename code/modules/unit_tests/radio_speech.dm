// One speech datum is handed to every listener in turn, so rendering it for one
// listener must not change what the next one gets.

/datum/unit_test/radio_speech/start()

/datum/unit_test/radio_speech/proc/new_radio_speech(var/atom/movable/speaker)
	var/datum/speech/speech = new /datum/speech
	speech.speaker = speaker
	speech.name = "[speaker]"
	speech.message = "radio check"
	speech.frequency = COMMON_FREQ
	return speech

// Rendering radio speech gives the line its channel's class, but leaves the shared
// speech as it was: rendering it again gives the same line, with the class once.
/datum/unit_test/radio_speech/render_leaves_shared_speech_alone/start()
	var/mob/living/carbon/human/speaker = new(run_loc_bottom_left)
	var/mob/living/carbon/human/listener = new(run_loc_bottom_left)
	var/datum/speech/speech = new_radio_speech(speaker)
	var/classes_before = speech.render_wrapper_classes()
	var/radio_span = get_radio_span(COMMON_FREQ)

	var/first = listener.render_speech(speech)
	var/second = listener.render_speech(speech)

	assert_eq(speech.render_wrapper_classes(), classes_before)
	assert_eq(second, first)
	assert_eq(findtext(first, "[classes_before] [radio_span]'") > 0, TRUE)
	assert_eq(findtext(first, "[radio_span] [radio_span]"), 0)

	qdel(speech)
	qdel(listener)
	qdel(speaker)

// Broadcast speech is marked as heard through a radio, which keeps it out of
// runechat, even when it was built by hand rather than from a signal.
/datum/unit_test/radio_speech/broadcast_marks_speech_as_radio/start()
	var/obj/item/device/assembly/speaker = new(run_loc_bottom_left)
	var/datum/speech/speech = new_radio_speech(speaker)
	assert_eq(speech.wrapper_classes.Find("radio"), 0)

	Broadcast_Message(speech, 0, 0, 0, list(run_loc_bottom_left.z))
	assert_eq(speech.wrapper_classes.Find("radio") > 0, TRUE)

	// Speech from a signal already carries the class; it is not added twice.
	Broadcast_Message(speech, 0, 0, 0, list(run_loc_bottom_left.z))
	var/count = 0
	for(var/wrapper_class in speech.wrapper_classes)
		if(wrapper_class == "radio")
			count++
	assert_eq(count, 1)

	qdel(speech)
	qdel(speaker)
