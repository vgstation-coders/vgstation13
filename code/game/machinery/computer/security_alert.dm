var/list/security_alerts_computers = list()

/****************
Security Alerts Computer
This computer is supposed to be the comprehensive list
of automated alarms that security should be made aware of.
This includes SPS alarms, lockbox cracking alarms, camera alarms,
door alarms, crate cracking alarms, turret engagement warnings,
encoded proximity alarms, you name it.
Alerts are listed as TYPE - TIME - AREA + CO,OR,DINATES.
TODO: literally every alarm but SPS alarms.
***************/

/obj/machinery/computer/security_alerts //copied mostly from the bhangometer, see it for comments
	name = "Security Alerts Computer"
	desc = "Lists security alerts from various sensors."
	circuit = "/obj/item/weapon/circuitboard/security_alerts"
	icon_state = "secalert"
	var/list/saved_security_alerts = list()
	var/last_alert_time = 0
	var/muted = FALSE

	hack_abilities = list(
		/datum/malfhack_ability/trigger_sps,
		/datum/malfhack_ability/toggle/mute_sps,
		/datum/malfhack_ability/oneuse/overload_quiet,
		/datum/malfhack_ability/toggle/disable
	)

	light_color = LIGHT_COLOR_RED

/obj/machinery/computer/security_alerts/initialize(mapload)
	. = ..()
	security_alerts_computers += src

/obj/machinery/computer/security_alerts/Destroy()
	security_alerts_computers -= src
	..()

/obj/machinery/computer/security_alerts/process()
	return PROCESS_KILL

/obj/machinery/computer/security_alerts/attack_paw(mob/user as mob)
	return attack_hand(user)

/obj/machinery/computer/security_alerts/attack_ghost(mob/user as mob)
	tgui_interact(user)

/obj/machinery/computer/security_alerts/attack_hand(mob/user as mob)
	add_fingerprint(user)
	tgui_interact(user)
	update_icon(showalert = FALSE)

/obj/machinery/computer/security_alerts/update_icon(var/showalert = FALSE)
	..()
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		overlays.Cut()
		return
	else
		icon_state = "secalert"
	if(showalert)
		overlays += image(icon = icon, icon_state = "secalert-newalerts")
	else
		overlays.Cut()
	update_moody_light('icons/lighting/moody_lights.dmi', moody_state)


/obj/machinery/computer/security_alerts/tgui_interact(mob/user, datum/tgui/ui)
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "SecurityAlert", name)
		ui.open()
		ui.set_autoupdate(TRUE)

/obj/machinery/computer/security_alerts/ui_data(mob/user)
	return list("alerts" = saved_security_alerts)

/obj/machinery/computer/security_alerts/interact(mob/user as mob)
	var/listing = {"
<html>
	<head>
		<title>Nanotrasen Security Alerts Computer</title>
	</head>
	<body>
		<h1>Recent Alerts</h1>
		<table>
			<tr>
				<th>Type</th>
				<th>Time</th>
				<th>Location</th>
			</tr>
"}
	for(var/item in saved_security_alerts)
		listing += item
	listing += {"
		</table>
	</body>
</html>"}
	user << browse(listing, "window=security_alert")
	onclose(user, "security_alert")

/obj/machinery/computer/security_alerts/proc/receive_alert(var/alerttype, var/newdata, var/verbose = 1)
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		return
	if(muted)
		return
	if(saved_security_alerts.Find(newdata)) //no need for duplicate entries
		return
	saved_security_alerts.Insert(1,newdata)
	if(saved_security_alerts.len >= 50) //no need for infinite logs
		pop(saved_security_alerts)
	var/message = "Alert. [alerttype]"
	if(verbose)
		say(message)
	playsound(src,'sound/machines/radioboop.ogg',40,1)
	flick("secalert-update", src)
	SStgui.update_uis(src)
	update_icon(showalert = TRUE)

/obj/machinery/computer/security_alerts/say_quote(text)
	return "reports, [text]."
