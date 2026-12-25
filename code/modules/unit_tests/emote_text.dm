// Every mob shares the emote datums, so what a hurt or mouthless person's scream says must not stay on for everyone after them.
/datum/unit_test/emote_text/start()
	var/mob/living/carbon/human/emote_listener/listener = allocate(/mob/living/carbon/human/emote_listener)
	var/mob/living/carbon/human/person = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/mouthless = allocate(/mob/living/carbon/human)
	mouthless.set_species("Mushroom")

	expect(listener, person, "scream", FALSE, "screams!")
	expect(listener, person, "scream", TRUE, "screams in agony!")
	expect(listener, person, "scream", TRUE, "screams in agony!") // Without the sound, as it's too soon
	expect(listener, person, "scream", FALSE, "screams!")
	for(var/list/emote in list(list("scream", "screams!"), list("cough", "coughs!")))
		expect(listener, mouthless, emote[1], FALSE, "makes a very loud noise.")
		expect(listener, person, emote[1], FALSE, emote[2])

/datum/unit_test/emote_text/proc/expect(mob/living/carbon/human/emote_listener/listener, mob/living/carbon/human/person, emote, forced, text)
	listener.heard = null
	person.emote(emote, TRUE, forced) // With a type given, it doesn't need a player to hear it
	TEST_ASSERT_EQUAL(listener.heard, "<b>[person]</b> [text]", "a [forced ? "forced" : "typed"] [emote] has the wrong text")

/mob/living/carbon/human/emote_listener
	var/heard

/mob/living/carbon/human/emote_listener/show_message(msg, type, alt, alt_type, mob/speaker, atom/source)
	heard = msg
	return ..()
