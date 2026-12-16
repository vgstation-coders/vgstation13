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

/mob/living/silicon/pai/binarycheck()
	return 0