// One speech datum is handed to every listener in turn, so rendering it for one
// listener must not change what the next one gets.

/datum/unit_test/radio_speech
	abstract_type = /datum/unit_test/radio_speech

/datum/unit_test/radio_speech/proc/new_radio_speech(var/atom/movable/speaker)
	var/datum/speech/speech = allocate(/datum/speech)
	speech.speaker = speaker
	speech.name = "[speaker]"
	speech.message = "radio check"
	speech.frequency = COMMON_FREQ
	return speech

// Rendering radio speech gives the line its channel's class, but leaves the shared
// speech as it was: rendering it again gives the same line, with the class once.
/datum/unit_test/radio_speech/render_leaves_shared_speech_alone/start()
	var/mob/living/carbon/human/speaker = EASY_ALLOCATE()
	var/mob/living/carbon/human/listener = EASY_ALLOCATE()
	var/datum/speech/speech = new_radio_speech(speaker)
	var/classes_before = speech.render_wrapper_classes()
	var/radio_span = get_radio_span(COMMON_FREQ)

	var/first = listener.render_speech(speech)
	var/second = listener.render_speech(speech)

	TEST_ASSERT_EQUAL(speech.render_wrapper_classes(), classes_before, "Rendering the speech for a listener changed its classes.")
	TEST_ASSERT_EQUAL(second, first, "Rendering the same speech twice gave different lines.")
	TEST_ASSERT(findtext(first, "[classes_before] [radio_span]'"), "the rendered line does not carry the channel's class: [first]")
	TEST_ASSERT(!findtext(first, "[radio_span] [radio_span]"), "the rendered line carries the channel's class twice: [first]")

// Broadcast speech is marked as heard through a radio, which keeps it out of
// runechat, even when it was built by hand rather than from a signal.
/datum/unit_test/radio_speech/broadcast_marks_speech_as_radio/start()
	var/obj/item/device/assembly/speaker = EASY_ALLOCATE()
	var/datum/speech/speech = new_radio_speech(speaker)
	TEST_ASSERT(!speech.wrapper_classes.Find("radio"), "hand-built speech is already marked as radio speech")

	Broadcast_Message(speech, 0, 0, 0, list(run_loc_bottom_left.z))
	TEST_ASSERT(speech.wrapper_classes.Find("radio"), "broadcast speech was not marked as radio speech")

	// Speech from a signal already carries the class; it is not added twice.
	Broadcast_Message(speech, 0, 0, 0, list(run_loc_bottom_left.z))
	var/count = 0
	for(var/wrapper_class in speech.wrapper_classes)
		if(wrapper_class == "radio")
			count++
	TEST_ASSERT_EQUAL(count, 1, "Broadcasting speech that was already marked as radio speech marked it again.")
