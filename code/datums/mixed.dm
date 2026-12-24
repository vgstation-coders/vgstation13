/datum/data
	var/name = "data"
	var/size = 1.0


/datum/data/function
	name = "function"
	size = 2.0


/datum/data/function/data_control
	name = "data control"


/datum/data/function/id_changer
	name = "id changer"


/datum/data/record
	name = "record"
	size = 5.0
	var/list/fields = list(  )

/datum/data/record/proc/add_comment(var/comment)
	var/counter = 1
	while(fields["com_[counter]"])
		counter++
	fields["com_[counter]"] = "Made by [usr.identification_string()] on [time2text(world.realtime, "DDD MMM DD")] [worldtime2text(give_seconds = TRUE)], [game_year]<br>[comment]"

// Same comment format/counter logic as add_comment(), but attributed to an explicit name and
// rank/assignment instead of usr - used by the security records console's own "Add Entry" handler
// and by anything else (e.g. citations) that logs a comment on behalf of a specific person rather
// than whoever's currently driving the UI.
/datum/data/record/proc/add_named_comment(var/made_by, var/rank_text, var/comment)
	var/counter = 1
	while(fields["com_[counter]"])
		counter++
	fields["com_[counter]"] = text("Made by [] ([]) on [], []<BR>[]", made_by, rank_text, "[time2text(world.realtime, "DDD MMM DD")] [worldtime2text(give_seconds = TRUE)]", game_year, comment)

/datum/data/text
	name = "text"
	var/data = null


/datum/debug
	var/list/debuglist
