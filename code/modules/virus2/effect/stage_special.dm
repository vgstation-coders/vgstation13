////////////////////////SPECIAL/////////////////////////////////

//Vampire Diseased Touch
/datum/disease2/effect/organs/vampire
	stage = 1
	restricted = 2//symptoms won't randomly mutate into this one & won't appear in the symptom encyclopedia

/datum/disease2/effect/wizarditis/single
	stage = 1
	restricted = 2//symptoms won't randomly mutate into this one & won't appear in the symptom encyclopedia

/datum/disease2/effect/magnitis/single
	stage = 1
	restricted = 2//symptoms won't randomly mutate into this one & won't appear in the symptom encyclopedia


/datum/disease2/effect/blob_spores
	name = "Blob Spores"
	desc = "They seem inert for the most part, but appear to randomly pulsate once in a while."
	encyclopedia = "They will cause their carrier to spawn blob upon their death, potentially more the longer the pathogen matured in the host's body. Some additional blob spores may even emanate from their body."
	stage = 1
	badness = EFFECT_DANGER_HINDRANCE
	restricted = 1//symptoms won't randomly mutate into this one
	chance = 100
	max_chance = 100
	var/looks = "new"


/datum/disease2/effect/blob_spores/on_death(var/mob/living/carbon/mob)
	//first of all is there a blob on top of us
	var/turf/T = get_turf(mob)
	var/obj/effect/blob/B = locate() in T

	if (!B)//if not, let's just spawn one.
		B = new /obj/effect/blob/normal(T,looks,1)

	if (B)//then let's just pulse him as many times as we activated on a row (up to 10 times)
		spawn()
			for(var/j = 1 to min(30,round(count/10)))//max number of pulses reached after about 10 minutes (300 activations, 1 every 2 second in BYOND time)
				if ((j%5) == 0)//up to 6 spores spawned
					var/mob/living/simple_animal/hostile/blobspore/S = new (T)
					S.blob_looks(looks)
				for(var/i = 1; i < 8; i += i)
					B.Pulse(0, i, null)
				sleep(2)

	virus.cure(mob)//finally let's remove the spores now that they've matured


/datum/disease2/effect/blob_spores/getcopy(var/datum/disease2/disease/disease)
	var/datum/disease2/effect/blob_spores/new_e = ..(disease)
	new_e.looks = looks
	return new_e


////////////////////////////////////////////////////////////////
// Space Toxoplasmosis - the obligatory catgirl plague.        //
// Four staged symptoms that end in a permanent species change.//
////////////////////////////////////////////////////////////////

/datum/disease2/effect/toxo_rhinitis
	name = "Toxoplasmic Rhinitis"
	desc = "A deep, persistent itch in the infected's sinuses, accompanied by fits of sneezing."
	stage = 1
	badness = EFFECT_DANGER_ANNOYING
	restricted = 2
	var/list/host_messages = list(
		"Your nose itches terribly.",
		"The inside of your sinuses tickles.",
		"You feel a sneeze coming on...",
		"You catch a whiff of something that smells faintly of warm fur.",
		"An odd little urge to rub your face against something soft passes over you."
	)

/datum/disease2/effect/toxo_rhinitis/activate(var/mob/living/mob)
	to_chat(mob, "<span class='warning'>[pick(host_messages)]</span>")
	if(prob(50))
		mob.emote("me", EMOTE_AUDIBLE, "sneezes.")

/datum/disease2/effect/toxo_affinity
	name = "Feline Affinity"
	desc = "Rewrites the infected's behavioral drives, filling them with an inexplicable fondness for cats."
	stage = 2
	badness = EFFECT_DANGER_ANNOYING
	restricted = 2
	affect_voice = TRUE
	var/list/host_messages = list(
		"You feel a sudden urge to find a cat.",
		"Something in the back of your mind wants to purr.",
		"The nearest cat seems very important right now.",
		"You catch yourself thinking about curled-up naps in patches of sunlight.",
		"You feel an inexplicable fondness for small, furry things."
	)

/datum/disease2/effect/toxo_affinity/activate(var/mob/living/mob)
	affect_voice_active = TRUE
	switch(rand(1,3))
		if(1)
			to_chat(mob, "<span class='warning'>[pick(host_messages)]</span>")
		if(2)
			mob.emote("me", EMOTE_AUDIBLE, "purrs.")
		else
			mob.emote("me", EMOTE_AUDIBLE, "rubs against the nearest surface, purring.")

/datum/disease2/effect/toxo_affinity/affect_mob_voice(var/datum/speech/speech)
	if(prob(10))
		speech.message += pick(" ...nya?", " nya~")

/datum/disease2/effect/toxo_affinity/deactivate(var/mob/living/mob)
	affect_voice_active = FALSE
	..()

/datum/disease2/effect/toxo_ears
	name = "Auricular Felinization"
	desc = "Reshapes the infected's scalp, making a pair of cat ears push their way out."
	stage = 3
	badness = EFFECT_DANGER_ANNOYING
	restricted = 2
	max_count = 1

/datum/disease2/effect/toxo_ears/activate(var/mob/living/mob)
	//Don't touch h_style here: the victim is still Human, and the hair renderer enforces
	//species_allowed, so writing "Tajaran Ears" now would just leave them bald until stage 4.
	to_chat(mob, "<span class='warning'>Your ears twitch strangely, and your scalp itches like something is pushing its way out.</span>")

/datum/disease2/effect/toxo_felinid
	name = "Complete Felinization"
	desc = "Completes the transformation, permanently rewriting the infected baseline human into a Felinid."
	stage = 4
	badness = EFFECT_DANGER_HINDRANCE
	restricted = 2
	max_count = 1

/datum/disease2/effect/toxo_felinid/activate(var/mob/living/mob)
	if(!ishuman(mob))
		return
	var/mob/living/carbon/human/H = mob
	if(iscatbeast(H))
		to_chat(H, "<span class='notice'>You feel right at home.</span>")
		return
	if(isfelinid(H))
		to_chat(H, "<span class='notice'>You feel right at home... more than you already do.</span>")
		return
	if(isbasichuman(H))
		//force_organs rebuilds the body so the tail cosmetic organ is created for the new species.
		H.set_species("Felinid", TRUE, null, TRUE)
		H.regenerate_icons()
		playsound(get_turf(H), 'sound/effects/meow1.ogg', 50, TRUE)
		to_chat(H, "<span class='danger'>Your body twists and reshapes itself. Somewhere, whoever ported this race deeply regrets everything.</span>")
	else
		to_chat(H, "<span class='warning'>The disease reaches your brain, takes one long look at your body, and gives up.</span>")

//Deliberately no deactivate() on the last two symptoms: curing Space Toxoplasmosis
//removes the disease, but the ears and the species are permanent. The biggest mistake of my life.
