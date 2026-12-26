#define INSTRUMENT_MAX_LINE_NUMBER	300
#define INSTRUMENT_MAX_LINE_LENGTH	50

/datum/song
	var/name = "Untitled"
	var/list/lines = new()
	var/tempo = 5			// delay between notes

	var/playing = 0			// if we're playing
	var/repeat = 0			// number of times remaining to repeat
	var/max_repeats = 10	// maximum times we can repeat

	var/instrumentDir = "piano"		// the folder with the sounds
	var/instrumentExt = "ogg"		// the file extension
	var/obj/instrumentObj = null	// the associated obj playing the sound

	var/show_edithelp = TRUE		// show help for editing
	var/show_playhelp = FALSE		// show help for keyboard playback
	var/live_octave_base = 5		// the base octave of playing live with keyboard
	var/recording = FALSE			// if recording keyboard notes to play back
	var/recorded_line = ""			// if recording, put this into the last line at the end
	var/time_since_last_note = 0	// for chords
	var/datum/ui_state/instrument/instrument_state = null	// cached ui_state, see ui_state()

/datum/song/New(dir, obj)
	tempo = sanitize_tempo(tempo)
	instrumentDir = dir
	instrumentObj = obj

/datum/song/Destroy()
	instrumentObj = null
	if(instrument_state)
		QDEL_NULL(instrument_state)
	..()

// note is a number from 1-7 for A-G
// acc is either "b", "n", or "#"
// oct is 1-8 (or 9 for C)
/datum/song/proc/playnote(note, acc as text, oct, mob/user, live = FALSE)
	// handle accidental -> B<>C of E<>F
	if(acc == "b" && (note == 3 || note == 6)) // C or F
		if(note == 3)
			oct--
		note--
		acc = "n"
	else if(acc == "#" && (note == 2 || note == 5)) // B or E
		if(note == 2)
			oct++
		note++
		acc = "n"
	else if(acc == "#" && (note == 7)) //G#
		note = 1
		acc = "b"
	else if(acc == "#") // mass convert all sharps to flats, octave jump already handled
		acc = "b"
		note++

	// check octave, C is allowed to go to 9
	if(oct < 1 || (note == 3 ? oct > 9 : oct > 8))
		return

	// now generate name
	var/soundfile = "sound/instruments/[instrumentDir]/[ascii2text(note+64)][acc][oct].[instrumentExt]"
	soundfile = file(soundfile)
	// make sure the note exists
	if(!fexists(soundfile))
		return
	// and play
	var/turf/source = get_turf(instrumentObj)
	for(var/mob/M in get_hearers_in_view(15, source))
		if(!M.client)
			continue
		if(M.is_deaf())
			continue
		if(istype(instrumentObj,/obj/item/device/instrument))
			var/obj/item/device/instrument/INS = instrumentObj
			INS.OnPlayed(user,M)
		if(!M.client.prefs.get_pref(/datum/preference_setting/toggle/hear_instruments))
			continue
		M.playsound_local(source, soundfile, 100, falloff = 5, source = instrumentObj)
	if(recording && live)
		if(world.time - time_since_last_note <= 0 && recorded_line != "")
			recorded_line += "-"
		else if(recorded_line != "")
			recorded_line += ","
			if(world.time - time_since_last_note > 5)
				var/intervals = round((world.time - time_since_last_note)/5) - 1
				if(intervals)
					for(var/i in 1 to intervals)
						recorded_line += ","
		recorded_line += "[ascii2text(note+64)][acc][oct]"
		if(world.time - time_since_last_note <= 3)
			recorded_line += "/2"
		else if(world.time - time_since_last_note == 1)
			recorded_line += "/4"
		time_since_last_note = world.time

/datum/song/proc/shouldStopPlaying(mob/user)
	if(instrumentObj)
		if(!instrumentObj.Adjacent(user) || user.stat)
			return 1
		else if(istype(instrumentObj,/obj/structure/piano))
			var/obj/structure/piano/P = instrumentObj
			if(P.broken)
				return 1
		return !instrumentObj.anchored		// add special cases to stop in subclasses
	else
		return 1

/datum/song/proc/playsong(mob/user)
	while(repeat >= 0)
		var/cur_oct[7]
		var/cur_acc[7]
		for(var/i = 1 to 7)
			cur_oct[i] = 3
			cur_acc[i] = "n"

		var/line_count = 1
		for(var/line in lines)
			//to_chat(world, "line: [line]")
			var/chord_count = 1
			for(var/beat in splittext(lowertext(line), ","))
				//to_chat(world, "beat: [beat] / beat length: [length(beat)]")
				if(!length(beat)) //This occurs when a comma is at the end of a line
					beat = " " //It's intended to be a space so here we make it a space

				var/list/notes = splittext(beat, "/")
				var/delta = length(notes)==2 && text2num(notes[2]) ? text2num(notes[2]) : 1
				var/note_str = splittext(notes[1], "-")

				var/duration = sanitize_tempo(src.tempo/delta)
				for(var/note in note_str)
					//to_chat(world, "note: [note]")
					if(!playing || shouldStopPlaying(user))//If the instrument is playing, or special case
						playing = 0
						return
					if(length(note) == 0)
						continue
					//world << "Parse: [copytext(note,1,2)]"
					var/cur_note = text2ascii(note) - 96
					if(cur_note < 1 || cur_note > 7)
						continue
					for(var/i=2 to length(note))
						var/ni = copytext(note,i,i+1)
						if(!text2num(ni))
							if(ni == "#" || ni == "b" || ni == "n")
								cur_acc[cur_note] = ni
							else if(ni == "s")
								cur_acc[cur_note] = "#" // so shift is never required
						else
							cur_oct[cur_note] = text2num(ni)
					playnote(cur_note, cur_acc[cur_note], cur_oct[cur_note],user)
				// Highlight the chord that is currently playing, like the NanoUI window did.
				var/datum/tgui/ui = SStgui.get_open_ui(user, src)
				if(ui && ui.window)
					ui.window.send_message("activeChord", list("line" = line_count, "chord" = chord_count))
				chord_count++
				/*if(notes.len >= 2 && text2num(notes[2]))
					sleep(sanitize_tempo(tempo / text2num(notes[2])))
				else
					sleep(tempo)*/
				sleep(duration)
			line_count++

		repeat--
	playing = 0
	repeat = 0
	tgui_interact(user)

/datum/song/ui_state(mob/user)
	if(!instrument_state)
		instrument_state = new /datum/ui_state/instrument(src)
	return instrument_state

/**
 * # ui_state/instrument
 *
 * Reproduces the status proc the NanoUI instrument used
 * (nanoui_instrument_status_proc): telekinetic users, silicons, AIs and
 * writing ghosts reach the instrument from anywhere, while ordinary users
 * need to be next to it, cannot be dead and are only read-only once they are
 * restrained or lying down. Distances follow the old table: 1 tile
 * interactive, 2 tiles read-only (update), 3-4 tiles disabled, beyond that
 * the window closes.
 */
/datum/ui_state/instrument
	/// The song whose instrument this state guards.
	var/datum/song/song

/datum/ui_state/instrument/New(datum/song/song)
	src.song = song

/datum/ui_state/instrument/can_use_topic(datum/song/src_object, mob/user)
	if(!istype(src_object) || src_object != song)
		return UI_CLOSE
	if(!user)
		return UI_CLOSE
	var/obj/instrumentObj = song.instrumentObj
	if(!istype(instrumentObj))
		return UI_CLOSE

	var/mob/living/living_user = user
	if(istype(living_user) && living_user.mutations && (M_TK in living_user.mutations))
		return UI_INTERACTIVE
	if(isrobot(user) && (instrumentObj in view(7, user)))
		return UI_INTERACTIVE
	if(isAI(user) || isAdminGhost(user))
		return UI_INTERACTIVE
	if(isobserver(user))
		var/atom/instrument_atom = instrumentObj
		var/ghost_flags = 0
		if(instrument_atom.ghost_write)
			ghost_flags |= PERMIT_ALL
		if(canGhostWrite(user, instrument_atom, "", ghost_flags))
			return UI_INTERACTIVE
		if(canGhostRead(user, instrument_atom, ghost_flags))
			return UI_UPDATE
		return UI_CLOSE

	if(get_dist(instrumentObj, user) > 4)
		return UI_CLOSE
	if(user.stat > 1)
		return UI_DISABLED
	if(user.stat || user.restrained() || user.lying)
		return UI_UPDATE
	if(!(instrumentObj in view(4, user)))
		return UI_DISABLED
	var/dist = get_dist(instrumentObj, user)
	if(dist <= 1)
		return UI_INTERACTIVE
	if(dist <= 2)
		return UI_UPDATE
	return UI_DISABLED

/datum/song/tgui_interact(mob/user, datum/tgui/ui)
	if(!user || !instrumentObj) // Either can be gone once a prompt closes or the last note ends
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if (!ui)
		ui = new(user, src, "Instrument", instrumentObj.name)
		ui.open()

/datum/song/ui_data(mob/user)
	var/list/data = list(
		"repeat" = repeat,
		"ticklag" = world.tick_lag,
		"bpm" = round(600 / tempo),
		"lines" = lines,
		"src" = "\ref[src]",
		"octave" = live_octave_base,
		"show_playhelp" = show_playhelp,
		"show_edithelp" = show_edithelp,
		"recording" = recording
	)
	return data

/// Whether the window would still accept a click from [user]. Checked again after every prompt: the
/// instrument can be destroyed, or its user killed or dragged off, while one is open.
/datum/song/proc/can_edit(mob/user)
	if(!user || user.stat || !instrumentObj)
		return FALSE
	var/datum/ui_state/state = ui_state(user)
	return state.can_use_topic(src, user) == UI_INTERACTIVE

/datum/song/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	// Distance, restraint and distance-band refusals are handled by
	// /datum/ui_state/instrument; the old Topic additionally closed the window
	// for any dead or unconscious user (ghosts included).
	if(usr.stat)
		SStgui.close_user_uis(usr, src)
		return TRUE
	instrumentObj.add_fingerprint(usr)
	switch(action)
		if("newsong")
			lines = list()
			tempo = sanitize_tempo(5)
			name = ""
		if("import")
			var/t = ""
			do
				var/pasted = tgui_input_text(usr, "Please paste the entire song, formatted:", text("[]", name), t, multiline = TRUE, encode = FALSE)
				if(!pasted || !can_edit(usr))
					return TRUE
				t = html_encode(pasted)
				if(length(t) >= INSTRUMENT_MAX_LINE_LENGTH*INSTRUMENT_MAX_LINE_NUMBER)
					var/cont = tgui_alert(usr, "Your message is too long! Would you like to continue editing it?", "", list("yes", "no"))
					if(cont == "no")
						break
			while(length(t) > INSTRUMENT_MAX_LINE_LENGTH*INSTRUMENT_MAX_LINE_NUMBER)
			spawn()
				lines = splittext(t, "\n")
				if(lines.len == 0)
					tgui_alert(usr, "You can't import an empty song!", "Import Song")
					return
				if(copytext(lines[1],1,6) == "BPM: ")
					tempo = sanitize_tempo(600 / text2num(copytext(lines[1],6)))
					lines.Cut(1,2)
				else
					tempo = sanitize_tempo(5)
				if(lines.len > INSTRUMENT_MAX_LINE_NUMBER)
					tgui_alert(usr, "Too many lines! Cutting down...", "Import Song")
					lines.Cut(INSTRUMENT_MAX_LINE_NUMBER+1)
				var/linenum = 1
				for(var/l in lines)
					if(length(l) > INSTRUMENT_MAX_LINE_LENGTH)
						tgui_alert(usr, "Line [linenum] too long! Removing...", "Import Song")
						lines.Remove(l)
					else
						linenum++
				tgui_interact(usr)
		if("repeat")
			if(playing)
				return TRUE
			repeat += round(text2num(params["repeat"]))
			if(repeat < 0)
				repeat = 0
			if(repeat > max_repeats)
				repeat = max_repeats
		if("tempo")
			tempo = sanitize_tempo(tempo + text2num(params["tempo"]))
		if("play")
			if(playing)
				return TRUE
			playing = 1
			spawn()
				playsong(usr)
			return TRUE
		if("play_note")
			if(params["play_sharp"] == "s")
				params["play_sharp"] = "#"
			playnote(text2num(params["play_note"]), params["play_sharp"], text2num(params["play_oct"]), usr, TRUE)
			return TRUE
		if("increase_octave")
			if(live_octave_base < 8)
				live_octave_base++
		if("decrease_octave")
			if(live_octave_base > 1)
				live_octave_base--
		if("toggle_playhelp")
			show_playhelp = !show_playhelp
		if("toggle_edithelp")
			show_edithelp = !show_edithelp
		if("toggle_recording")
			recording = !recording
			if(!recording && lines.len <= INSTRUMENT_MAX_LINE_NUMBER)
				if(length(recorded_line) > INSTRUMENT_MAX_LINE_LENGTH)
					recorded_line = html_encode(copytext(recorded_line, 1, INSTRUMENT_MAX_LINE_LENGTH))
				lines.Add(recorded_line)
			else if(recording)
				recorded_line = ""
				time_since_last_note = world.time
		if("newline")
			var/newline = tgui_input_text(usr, "Enter your line:", instrumentObj.name)
			if(!newline || !can_edit(usr))
				return TRUE
			if(lines.len > INSTRUMENT_MAX_LINE_NUMBER)
				return TRUE
			if(length(newline) > INSTRUMENT_MAX_LINE_LENGTH)
				newline = html_encode(copytext(newline, 1, INSTRUMENT_MAX_LINE_LENGTH))
			lines.Add(newline)
		if("deleteline")
			if(tgui_alert(usr, "Are you sure you want to delete Line [params["deleteline"]]?", "Delete Line", list("Yes", "No")) != "Yes" || !can_edit(usr))
				return TRUE
			var/num = round(text2num(params["deleteline"]))
			if(num > lines.len || num < 1)
				return TRUE
			lines.Cut(num, num+1)
		if("modifyline")
			var/num = round(text2num(params["modifyline"]),1)
			var/content = tgui_input_text(usr, "Enter your line:", instrumentObj.name, lines[num])
			if(!content || !can_edit(usr))
				return TRUE
			if(length(content) > INSTRUMENT_MAX_LINE_LENGTH)
				content = html_encode(copytext(content, 1, INSTRUMENT_MAX_LINE_LENGTH))
			if(num > lines.len || num < 1)
				return TRUE
			lines[num] = content
		if("stop")
			playing = 0
		if("moveline")
			var/index = params["moveline"]
			if(!isnum(index))
				index = text2num(index)
				if(!isnum(index))
					message_admins("index [index] isn't a number")
					return TRUE
			var/dir = params["dir"]
			if(!isnum(dir))
				dir = text2num(dir)
				if(!isnum(dir))
					message_admins("dir [dir] isn't a number")
					return TRUE

			if(index > lines.len)
				return TRUE

			lines.Swap(index, index+dir)
	tgui_interact(usr)
	return TRUE

/datum/song/proc/sanitize_tempo(new_tempo)
	new_tempo = abs(new_tempo)
	return max(round(new_tempo, world.tick_lag), world.tick_lag)
// subclass for handheld instruments, like violin
/datum/song/handheld
/datum/song/handheld/shouldStopPlaying()
	if(instrumentObj)
		return !isliving(instrumentObj.loc)
	else
		return 1
//////////////////////////////////////////////////////////////////////////
/obj/structure/piano
	name = "space piano"
	desc = "This is a space piano; just like a regular piano, but always in tune! Even if the musician isn't."
	icon = 'icons/obj/musician.dmi'
	icon_state = "piano"
	anchored = 1
	density = 1
	var/song_id = "piano" // Instrument the song plays.
	var/song_ext // Sound file extension for that instrument, if not the song's default.
	var/broken = 0
	var/datum/song/song

/obj/structure/piano/minimoog
	name = "space minimoog"
	icon_state = "minimoog"
	desc = "This is a minimoog; just like a space piano, but more spacey!"


/obj/structure/piano/random/initialize(mapload)
	. = ..()
	if(prob(50))
		name = "space minimoog"
		desc = "This is a minimoog; just like a space piano, but more spacey!"
		icon_state = "minimoog"

/obj/structure/piano/Destroy()
	QDEL_NULL(song)
	..()

/obj/structure/piano/initialize(mapload)
	. = ..()
	if (isobj(loc))//we probably spawned inside a supply crate
		anchored = FALSE
	song = new(song_id, src)
	if(song_ext)
		song.instrumentExt = song_ext
	song.tempo = song.sanitize_tempo(song.tempo) // tick_lag isn't set when the map is loaded

/obj/structure/piano/attack_hand(mob/user)
	if(!user.dexterity_check())
		to_chat(user, "<span class='warning'>You don't have the dexterity to do this!</span>")
		return 1
	if(broken)
		to_chat(user, "<span class='warning'>\The [src] is broken for good.</span>")
		return 1
	tgui_interact(user)

/obj/structure/piano/tgui_interact(mob/user, datum/tgui/ui)
	if(!user || !anchored)
		return
	user.set_machine(src)
	song.tgui_interact(user, ui)

/obj/structure/piano/attack_paw(mob/user)
	return src.attack_hand(user)

/obj/structure/piano/attackby(obj/item/O, mob/user, params)
	if (O.is_wrench(user))
		if (!anchored && !istype(get_turf(src),/turf/space))
			O.playtoolsound(src, 50)
			user << "<span class='notice'> You begin to tighten \the [src] to the floor...</span>"
			if (do_after(user, 20, target = src))
				user.visible_message( \
					"[user] tightens \the [src]'s casters.", \
					"<span class='notice'>You tighten \the [src]'s casters. Now it can be played again.</span>", \
					"<span class='italics'>You hear a ratchet.</span>")
				anchored = 1
		else if(anchored)
			O.playtoolsound(src, 50)
			user << "<span class='notice'> You begin to loosen \the [src]'s casters...</span>"
			if (do_after(user, 40, target = src))
				user.visible_message( \
					"[user] loosens \the [src]'s casters.", \
					"<span class='notice'>You loosen \the [src]. Now it can be pulled somewhere else.</span>", \
					"<span class='italics'>You hear a ratchet.</span>")
				anchored = 0
	else
		..()

/obj/structure/piano/ex_act(severity)
	switch(severity)
		if(1.0)
			qdel(src)
		if(2.0)
			if(broken)
				qdel(src)
			else
				broken = 1
				icon_state += "-broken"
		if(3.0)
			if(!broken && prob(33))
				broken = 1
				icon_state += "-broken"

/obj/structure/piano/bullet_act(var/obj/item/projectile/Proj)
	if(Proj.destroy)
		src.ex_act(2)
	else if(!istype(Proj ,/obj/item/projectile/beam/lasertag) && !istype(Proj ,/obj/item/projectile/beam/practice) )
		if(prob(Proj.damage))
			src.ex_act(2)
	return ..()

/obj/structure/piano/xylophone
	name = "xylophone"
	desc = "Is this even a real instrument?"
	icon_state = "xylophone"
	song_id = "xylophone"
	song_ext = "mid"
