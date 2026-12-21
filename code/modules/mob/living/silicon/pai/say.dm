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

/// RESTRICTED languages are only speakable if the pAI was given them; Galactic Common stays speakable because the synthesizer has it.
/mob/living/silicon/pai/can_speak_lang(datum/language/speaking)
	if(speaking && (speaking.flags & RESTRICTED) && !(speaking in speech_synthesizer_langs))
		return FALSE
	return ..()

/mob/living/silicon/pai/binarycheck()
	return 0