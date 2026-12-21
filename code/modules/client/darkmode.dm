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

// OpenDream's skin's looks, which the Theme window offers: colors, fonts, and the chat's colors to go with them.
// A color of "none" or a font of "" is Space Station 14's. Fonts are ones installed on the player's computer.
var/list/od_skin_looks = list(
	// 4chan's blue theme, of /vg/'s own board
	"yotsubab" = list(
		"theme-button-color" = "#34345c",
		"theme-checked-color" = "#117743",
		"theme-background-color" = "#d6daf0",
		"theme-text-color" = "#000000",
		"theme-title-color" = "#af0a0f",
		"theme-font" = "Arial",
		"theme-title-font" = "Tahoma",
		"chat" = "yotsubab"),
	// 4chan's red theme
	"yotsuba" = list(
		"theme-button-color" = "#800000",
		"theme-checked-color" = "#117743",
		"theme-background-color" = "#f0e0d6",
		"theme-text-color" = "#800000",
		"theme-title-color" = "#800000",
		"theme-font" = "Arial",
		"theme-title-font" = "Tahoma",
		"chat" = "yotsuba"),
	"ss14" = list(
		"theme-button-color" = "none",
		"theme-checked-color" = "none",
		"theme-background-color" = "none",
		"theme-text-color" = "none",
		"theme-title-color" = "none",
		"theme-font" = "",
		"theme-title-font" = "",
		"chat" = "dark")
)

var/list/od_skin_look_names = list("yotsubab" = "Yotsuba B", "yotsuba" = "Yotsuba", "ss14" = "SS14")

// The fonts a player can pick apart from the look
var/list/od_skin_fonts = list(
	"4chan" = list("theme-font" = "Arial", "theme-title-font" = "Tahoma"),
	"ss14" = list("theme-font" = "", "theme-title-font" = "")
)

var/list/od_skin_font_names = list("4chan" = "4chan", "ss14" = "SS14")

// The colors a player can change one by one: the attribute, its name, and Space Station 14's color, which "none" is
var/list/od_skin_colors = list(
	list("theme-button-color", "Buttons", "#424665"),
	list("theme-checked-color", "Checked", "#136128"),
	list("theme-background-color", "Background", "#2b2c3b"),
	list("theme-text-color", "Text", "#ffffff"),
	list("theme-title-color", "Titles", "#a88b5e")
)

var/list/chat_color_presets = list("normal" = "Light", "dark" = "Dark", "colorblindv1" = "Colorblind", "yotsubab" = "Yotsuba B", "yotsuba" = "Yotsuba")

/proc/od_color_is_light(color)
	var/list/rgb = rgb2num(color)
	return (rgb[1] * 0.299 + rgb[2] * 0.587 + rgb[3] * 0.114) > 150

// OpenDream's skin's colors and fonts as they show: Space Station 14's color in place of "none"
/client/proc/od_skin_theme()
	var/list/current = params2list(winget(src, "mainwindow", "theme-button-color;theme-checked-color;theme-background-color;theme-text-color;theme-title-color;theme-font;theme-title-font"))
	. = list()
	for(var/list/color in od_skin_colors)
		var/value = current[color[1]]
		.[color[1]] = lowertext(findtext(value, "#") ? value : color[3])
	for(var/font in list("theme-font", "theme-title-font"))
		.[font] = replacetext(current[font], "\"", "")

// Which of these looks (od_skin_looks or od_skin_fonts) the skin has now, if any
/client/proc/od_skin_look(list/theme, list/looks = od_skin_looks)
	for(var/id in looks)
		var/list/look = looks[id]
		var/matches = TRUE
		for(var/attribute in look)
			if(attribute == "chat")
				continue
			var/value = look[attribute]
			if(value == "none")
				for(var/list/color in od_skin_colors)
					if(color[1] == attribute)
						value = color[3]
			if(lowertext(value) != lowertext(theme[attribute]))
				matches = FALSE
				break
		if(matches)
			return id

// Puts on one of od_skin_looks or od_skin_fonts, and the look's chat colors
/client/proc/set_od_skin_look(list/look)
	if(!look)
		return
	var/list/params = list()
	for(var/attribute in look)
		if(attribute == "chat")
			continue
		if(findtext(attribute, "font"))
			params += "[attribute]=\"[look[attribute]]\""
		else
			params += "[attribute]=[look[attribute]]"
	winset(src, "mainwindow", jointext(params, ";"))
	if(look["chat"])
		set_chat_preset(look["chat"])

/client/proc/set_chat_preset(preset)
	if(!(preset in chat_color_presets) || !chatOutput)
		return
	chatOutput.color_preset = preset
	chatOutput.ehjax_send(data = list("colorPreset" = preset))

// The Special tab's colors on OpenDream's skin in dark colors, over the stylesheet's, which are for a light background.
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

// Styles the Special tab (window1.msay_output) with the stylesheet, made readable on OpenDream's skin in dark colors,
// whose background the tab takes
/client/proc/set_special_tab_style(style)
	set waitfor = FALSE // Asking which skin waits on the client
	if(uses_od_skin() && !od_color_is_light(od_skin_theme()["theme-background-color"]))
		// The stylesheet is in quotes, which it may leave open, and the dark colors go inside them
		if(copytext(style, -1) == "\"")
			style = copytext(style, 1, -1)
		style += od_special_style + "\""
	winset(src, null, "window1.msay_output.style=[style];")

/client/verb/theme()
	set name = "Theme"
	set desc = "Pick how the game window and the chat look."
	set hidden = 1
	show_theme_window()

// The start of a page for the Theme and Layout windows, in the skin's colors and fonts, or in Space Station 14's on
// the classic skin, up to and including <body>. extra_style is CSS of the page's own.
/client/proc/theme_page_head(page_title, extra_style = "")
	var/list/theme = uses_od_skin() ? od_skin_theme() : null
	var/background = theme ? theme["theme-background-color"] : "#252632"
	var/text = theme ? theme["theme-text-color"] : "#ffffff"
	var/title = theme ? theme["theme-title-color"] : "#a88b5e"
	var/button = theme ? theme["theme-button-color"] : "#424665"
	var/checked = theme ? theme["theme-checked-color"] : "#136128"
	var/font = (theme && theme["theme-font"]) ? "'[theme["theme-font"]]', " : ""
	var/title_font = (theme && theme["theme-title-font"]) ? "font-family: '[theme["theme-title-font"]]', sans-serif; font-weight: bold;" : ""
	return {"<html><head><title>[page_title]</title><style>
body {background: [background]; color: [text]; font-family: [font]'Noto Sans', Verdana, sans-serif; font-size: 13px; margin: 0; padding: 4px 12px 12px;}
h2 {color: [title]; [title_font] font-size: 14px; margin: 12px 0 6px; padding-bottom: 4px; border-bottom: 2px solid [title];}
a.b {display: inline-block; background: [button]; color: [od_color_is_light(button) ? "#000" : "#fff"]; text-decoration: none; padding: 5px 12px; margin: 0 2px 4px 0;
	clip-path: polygon(0 0, calc(100% - 6px) 0, 100% 6px, 100% 100%, 6px 100%, 0 calc(100% - 6px));}
a.b:hover {filter: brightness(1.15);}
a.b.on {background: [checked]; color: [od_color_is_light(checked) ? "#000" : "#fff"];}
.swatch {display: inline-block; width: 12px; height: 12px; margin-right: 6px; border: 1px solid #a9a9a9; vertical-align: -1px;}
.note {opacity: 0.7; font-size: 11px;}
[extra_style]
</style></head><body>"}

/client/proc/show_theme_window()
	var/od_skin = uses_od_skin()
	var/list/theme = od_skin ? od_skin_theme() : null
	var/list/dat = list(theme_page_head("Theme"))

#ifdef OPENDREAM
	dat += "<h2>Skin</h2>"
	dat += "<a class='b[od_skin ? " on" : ""]' href='byond://?_src_=theme;skin=od'>New</a>"
	dat += "<a class='b[od_skin ? "" : " on"]' href='byond://?_src_=theme;skin=classic'>Classic</a>"
	dat += "<div class='note'>Changing it reconnects you.</div>"
#endif

	if(od_skin)
		var/look = od_skin_look(theme)
		dat += "<h2>Look</h2>"
		for(var/id in od_skin_looks)
			dat += "<a class='b[look == id ? " on" : ""]' href='byond://?_src_=theme;look=[id]'>[od_skin_look_names[id]]</a>"

		dat += "<h2>Colors</h2>"
		for(var/list/color in od_skin_colors)
			dat += "<a class='b' href='byond://?_src_=theme;color=[color[1]]'><span class='swatch' style='background: [theme[color[1]]]'></span>[color[2]]</a>"

		var/fonts = od_skin_look(theme, od_skin_fonts)
		dat += "<h2>Fonts</h2>"
		for(var/id in od_skin_fonts)
			dat += "<a class='b[fonts == id ? " on" : ""]' href='byond://?_src_=theme;font=[id]'>[od_skin_font_names[id]]</a>"

		dat += "<h2>Layout</h2>"
		dat += "<a class='b' href='byond://?_src_=theme;layout=open'>Arrange panels</a>"

	dat += "<h2>Chat</h2>"
	for(var/preset in chat_color_presets)
		dat += "<a class='b[chatOutput?.color_preset == preset ? " on" : ""]' href='byond://?_src_=theme;chat=[preset]'>[chat_color_presets[preset]]</a>"

	dat += "</body></html>"
	src << browse(dat.Join(), "window=theme;size=400x[od_skin ? 500 : 220];can_resize=0")

/client/proc/theme_topic(list/href_list)
	if(href_list["layout"])
		layout_topic(href_list)
		return

	if(href_list["skin"])
#ifdef OPENDREAM
		var/skin = (href_list["skin"] == "classic") ? CLASSIC_SKIN_PATH : OD_SKIN_PATH
		src << browse(null, "window=theme")
		winset(src, null, "command=\".skin [skin]\"") // OpenDream remembers it for this server, and reconnects to show it
#endif
		return

	if(href_list["look"] || href_list["font"] || href_list["color"])
		if(!uses_od_skin())
			return
		if(href_list["look"])
			set_od_skin_look(od_skin_looks[href_list["look"]])
		else if(href_list["font"])
			set_od_skin_look(od_skin_fonts[href_list["font"]])
		else
			for(var/list/color in od_skin_colors)
				if(color[1] != href_list["color"])
					continue
				var/current = winget(src, "mainwindow", color[1])
				var/picked = input(src, "Pick a color for [lowertext(color[2])].", "Theme", findtext(current, "#") ? current : color[3]) as color|null
				if(picked)
					winset(src, "mainwindow", "[color[1]]=[picked]")
				break
		set_special_tab_style(config.world_style_config)
		show_theme_window()
		return

	if(href_list["chat"])
		set_chat_preset(href_list["chat"])
		show_theme_window()

#undef OD_SKIN_PATH
#undef CLASSIC_SKIN_PATH
