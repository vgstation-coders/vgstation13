/client/proc/view_behavior_tree()
	set name = "View Behavior Tree"
	set category = "Debug"
	set desc = "Renders a mob's behavior tree with live node status."

	if(!check_rights(R_ADMIN))
		return

	// A ghost has no ai_controller var, and admins mostly use this while observing.
	var/mob/living/target = src.mob
	if(!istype(target) || !target.ai_controller)
		var/list/controlled = list()
		for(var/mob/living/candidate in view(src.mob))
			if(candidate.ai_controller)
				controlled += candidate
		target = input(src.mob, "Choose a mob with an AI controller", "View Behavior Tree") as null|anything in controlled
	if(!istype(target) || !target.ai_controller)
		to_chat(src, "<span class='warning'>That mob has no behavior tree controller.</span>")
		return

	var/datum/bt_viewer/viewer = new(target.ai_controller)
	var/html = viewer.get_html()
	qdel(viewer)
	usr << browse(HTML_SKELETON(html), "window=bt_viewer;size=900x600")
