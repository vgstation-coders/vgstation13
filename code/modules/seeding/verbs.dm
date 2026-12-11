/client/verb/overtime_credits()
	set name = "Overtime Credits"
	set category = "OOC"
	set desc = "See what you've earned by playing while the server is low on players."

	if(!config.seeding_incentives || !SSseeding)
		to_chat(src, "<span class='notice'>Overtime Credits are turned off on this server.</span>")
		return
	SSseeding.tgui_interact(mob)
