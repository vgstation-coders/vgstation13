/mob/living/silicon/pai/say_quote(var/text)
	var/ending = copytext(text, length(text))

	if (ending == "?")
		return "[src.speakQuery], [text]";
	else if (ending == "!")
		return "[src.speakExclamation], [text]";

	return "[src.speakStatement], [text]";

/mob/living/silicon/pai/say(var/msg)
	if(silence_time)
		to_chat(src, "<font color=green>Communication circuits remain unitialized.</font>")
	else
		..(msg)

// The universal translator lets the pAI understand every language and speak
// ordinary ones, but RESTRICTED languages (Cult, Xenomorph, Grue, Deathsquad,
// Martian) are only speakable if the pAI was actually given them. Galactic
// Common is RESTRICTED too and stays speakable because it is in the synthesizer.
/mob/living/silicon/pai/can_speak_lang(datum/language/speaking)
	if(speaking && (speaking.flags & RESTRICTED) && !(speaking in speech_synthesizer_langs))
		return FALSE
	return ..()

// Likewise, the Known Languages page must not advertise RESTRICTED languages
// the pAI only understands through its universal translator.
/mob/living/silicon/pai/get_known_languages()
	var/list/known = ..()
	if(!(universal_speak || universal_understand))
		return known
	var/list/known_languages = list()
	for(var/datum/language/L in known)
		if((L.flags & RESTRICTED) && !(L in languages) && !(L in speech_synthesizer_langs))
			continue
		known_languages.Add(L)
	return known_languages

/mob/living/silicon/pai/binarycheck()
	return 0