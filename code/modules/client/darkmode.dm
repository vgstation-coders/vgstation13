// Darkmode based off of Kmc2000's PR here: https://github.com/tgstation/tgstation/pull/43072

//There's no way round it. We're essentially changing the skin by hand. It's painful but it works, and is the way Lummox suggested.

/client/proc/white_theme()
	if(uses_od_skin())
		return // OpenDream's skin has a dark theme of its own, and none of the controls this colors
	//Main windows
	winset(src, "mainwindow", 		"background-color = [COLOR_WHITEMODE_BACKGROUND]")
	winset(src, "outputwindow", 	"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "browseroutput", 	"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "mainvsplit", 		"background-color = [COLOR_WHITEMODE_BACKGROUND]")

	//Buttons
	winset(src, "textb", 					"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "infob", 					"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "wikib", 					"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "forumb", 				"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "rulesb", 				"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "changelog", 			"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "mapb", 					"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "github",		 			"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "special_button", "background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	//Status and verb tabs
	winset(src, "info", 					"background-color = [COLOR_WHITEMODE_INFOBACKGROUND];tab-background-color = [COLOR_WHITEMODE_BACKGROUND];\
		text-color = [COLOR_WHITEMODE_TEXT];tab-text-color = [COLOR_WHITEMODE_TEXT];prefix-color = [COLOR_WHITEMODE_TEXT];suffix-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "infowindow", 		"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "rpane", 					"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "rpanewindow", 		"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	//Say, OOC, me Buttons etc.
	winset(src, "oocbutton", 			"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "mebutton", 			"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "saybutton", 			"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")
	winset(src, "hotkey_toggle", 	"background-color = [COLOR_WHITEMODE_BACKGROUND];text-color = [COLOR_WHITEMODE_TEXT]")

/client/proc/dark_theme()
	if(uses_od_skin())
		return
	//Main windows
	winset(src, "mainwindow", 		"background-color = [COLOR_DARKMODE_BACKGROUND]")
	winset(src, "outputwindow", 	"background-color = [COLOR_DARKMODE_BACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "browseroutput", 	"background-color = [COLOR_DARKMODE_BACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "mainvsplit", 		"background-color = [COLOR_DARKMODE_BACKGROUND]")

	//Buttons
	winset(src, "textb", 					"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "infob", 					"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "wikib", 					"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "forumb", 				"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "rulesb", 				"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "changelog", 			"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "mapb", 					"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "github", 				"background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "special_button", "background-color = [COLOR_DARKMODE_BUTTONBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	//Status and verb tabs
	winset(src, "info", 					"background-color = [COLOR_DARKMODE_DARKBACKGROUND];tab-background-color = [COLOR_DARKMODE_BACKGROUND];\
		text-color = [COLOR_DARKMODE_TEXT];tab-text-color = [COLOR_DARKMODE_TEXT];prefix-color = [COLOR_DARKMODE_TEXT];suffix-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "infowindow", 		"background-color = [COLOR_DARKMODE_DARKBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "rpane", 					"background-color = [COLOR_DARKMODE_DARKBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "rpanewindow", 		"background-color = [COLOR_DARKMODE_DARKBACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	//Say, OOC, me Buttons etc.
	winset(src, "oocbutton", 			"background-color = [COLOR_DARKMODE_BACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "mebutton", 			"background-color = [COLOR_DARKMODE_BACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "saybutton", 			"background-color = [COLOR_DARKMODE_BACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")
	winset(src, "hotkey_toggle", 	"background-color = [COLOR_DARKMODE_BACKGROUND];text-color = [COLOR_DARKMODE_TEXT]")

// The Theme window: the skin OpenDream shows, that skin's colors, and the chat's colors.
// OpenDream's skin opens it with its Theme button, the classic skin from Settings > Theme.

#define OD_SKIN_PATH "interface/opendream/skin.dmf"
#define CLASSIC_SKIN_PATH "interface/skin.dmf"

/client/var/od_skin = null // Whether the client shows OpenDream's own skin rather than the classic one. Null until asked.

/client/proc/uses_od_skin()
#ifdef OPENDREAM
	if(isnull(od_skin))
		od_skin = (winget(src, "mainwindow", "theme") == "nanotrasen")
	return od_skin
#else
	return FALSE
#endif

// The colors of OpenDream's skin a player can change: the attribute, its name, and Space Station 14's color it starts as
var/list/od_skin_colors = list(
	list("theme-button-color", "Buttons", "#424665"),
	list("theme-checked-color", "Checked", "#136128"),
	list("theme-background-color", "Background", "#2b2c3b")
)

var/list/chat_color_presets = list("normal" = "Light", "dark" = "Dark", "colorblindv1" = "Colorblind")

// The Special tab's colors on OpenDream's dark skin, over the stylesheet's, which are for a light background.
// They're the chat's dark colors (goon/browserassets/css/browserOutput_dark.css).
var/od_special_style = {"
h1, h2, h3, h4, h5, h6, h1.alert, h2.alert {color: #a4bad6;}
a {color: #397ea5;}
.motd, .motd h1, .motd h2, .motd h3, .motd h4, .motd h5, .motd h6, .motd a {color: #98971a;}
.ooc {color: #cca300;}
.looc {color: #FFC700;}
.adminmod {color: #8f5e2e;}
.modooc {color: #ffffff;}
.deadsay {color: #e2c1ff;}
.alert, .danger, .userdanger, .warning {color: #d82020;}
.info, .notice, .bnotice {color: #6685f5;}
.interface {color: #8d6ad6;}
"}

// Styles the Special tab (window1.msay_output) with the stylesheet, made readable on OpenDream's dark skin
/client/proc/set_special_tab_style(style)
	set waitfor = FALSE // Asking which skin waits on the client
	if(uses_od_skin()) // The stylesheet is in quotes, which it may leave open, and the dark colors go inside them
		if(copytext(style, -1) == "\"")
			style = copytext(style, 1, -1)
		style += od_special_style + "\""
	winset(src, null, "window1.msay_output.style=[style];")

/client/verb/theme()
	set name = "Theme"
	set desc = "Pick how the game window and the chat look."
	set hidden = 1
	show_theme_window()

/client/proc/show_theme_window()
	var/list/dat = list({"<html><head><title>Theme</title><style>
body {background: #252632; color: #fff; font-family: 'Noto Sans', Verdana, sans-serif; font-size: 13px; margin: 0; padding: 4px 12px 12px;}
h2 {color: #a88b5e; font-size: 14px; margin: 12px 0 6px; padding-bottom: 4px; border-bottom: 2px solid #444551;}
a.b {display: inline-block; background: #424665; color: #fff; text-decoration: none; padding: 5px 12px; margin: 0 2px 4px 0;
	clip-path: polygon(0 0, calc(100% - 6px) 0, 100% 6px, 100% 100%, 6px 100%, 0 calc(100% - 6px));}
a.b:hover {background: #4f5376;}
a.b.on {background: #136128;}
.swatch {display: inline-block; width: 12px; height: 12px; margin-right: 6px; border: 1px solid #a9a9a9; vertical-align: -1px;}
.note {color: #a9a9a9; font-size: 11px;}
</style></head><body>"})

	var/od_skin = uses_od_skin()
#ifdef OPENDREAM
	dat += "<h2>Skin</h2>"
	dat += "<a class='b[od_skin ? " on" : ""]' href='byond://?_src_=theme;skin=od'>Space Station 14</a>"
	dat += "<a class='b[od_skin ? "" : " on"]' href='byond://?_src_=theme;skin=classic'>Classic</a>"
	dat += "<div class='note'>Changing it reconnects you.</div>"
#endif

	if(od_skin)
		dat += "<h2>Colors</h2>"
		var/list/current = params2list(winget(src, "mainwindow", "theme-button-color;theme-checked-color;theme-background-color"))
		for(var/list/color in od_skin_colors)
			var/value = current[color[1]]
			if(!findtext(value, "#"))
				value = color[3]
			dat += "<a class='b' href='byond://?_src_=theme;color=[color[1]]'><span class='swatch' style='background: [value]'></span>[color[2]]</a>"
		dat += "<a class='b' href='byond://?_src_=theme;color=reset'>Reset</a>"

	dat += "<h2>Chat</h2>"
	for(var/preset in chat_color_presets)
		dat += "<a class='b[chatOutput?.color_preset == preset ? " on" : ""]' href='byond://?_src_=theme;chat=[preset]'>[chat_color_presets[preset]]</a>"

	dat += "</body></html>"
	src << browse(dat.Join(), "window=theme;size=380x[od_skin ? 300 : 220];can_resize=0")

/client/proc/theme_topic(list/href_list)
	if(href_list["skin"])
#ifdef OPENDREAM
		var/skin = (href_list["skin"] == "classic") ? CLASSIC_SKIN_PATH : OD_SKIN_PATH
		src << browse(null, "window=theme")
		winset(src, null, "command=\".skin [skin]\"") // OpenDream remembers it for this server, and reconnects to show it
#endif
		return

	if(href_list["color"])
		if(!uses_od_skin())
			return
		if(href_list["color"] == "reset")
			winset(src, "mainwindow", "theme-button-color=none;theme-checked-color=none;theme-background-color=none")
		else
			for(var/list/color in od_skin_colors)
				if(color[1] != href_list["color"])
					continue
				var/current = winget(src, "mainwindow", color[1])
				var/picked = input(src, "Pick a color for [lowertext(color[2])].", "Theme", findtext(current, "#") ? current : color[3]) as color|null
				if(picked)
					winset(src, "mainwindow", "[color[1]]=[picked]")
				break
		show_theme_window()
		return

	if(href_list["chat"])
		var/preset = href_list["chat"]
		if(!(preset in chat_color_presets) || !chatOutput)
			return
		chatOutput.color_preset = preset
		chatOutput.ehjax_send(data = list("colorPreset" = preset))
		show_theme_window()

#undef OD_SKIN_PATH
#undef CLASSIC_SKIN_PATH
