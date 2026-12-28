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
#ifdef OPENDREAM_SKINS_EXIST
	if(isnull(od_skin))
		od_skin = (winget(src, "mainwindow", "theme") == "nanotrasen")
	return od_skin
#else
	return FALSE
#endif

// OpenDream's skin's looks, which the Theme window offers: colors, corners, fonts, and the chat's colors to go with them.
// Fonts are ones installed on the player's computer, or Space Station 14's for "". The first look is the skin's own.
var/list/od_skin_looks = list(
	// 4chan's dark theme
	"tomorrow" = list(
		"theme-background-color" = "#1d1f21",
		"theme-panel-color" = "#282a2e",
		"theme-border-color" = "#373b41",
		"theme-text-color" = "#c5c8c6",
		"theme-link-color" = "#81a2be",
		"theme-title-color" = "#c5c8c6",
		"theme-heading-color" = "#b294bb",
		"theme-button-color" = "#81a2be",
		"theme-checked-color" = "#81a2be",
		"theme-corners" = "square",
		"theme-font" = "Arial",
		"theme-title-font" = "Tahoma",
		"chat" = "tomorrow"),
	// 4chan's blue theme, of /vg/'s own board
	"yotsubab" = list(
		"theme-background-color" = "#eef2ff",
		"theme-panel-color" = "#d6daf0",
		"theme-border-color" = "#b7c5d9",
		"theme-text-color" = "#000000",
		"theme-link-color" = "#34345c",
		"theme-title-color" = "#af0a0f",
		"theme-heading-color" = "#0f0c5d",
		"theme-button-color" = "#34345c",
		"theme-checked-color" = "#34345c",
		"theme-corners" = "square",
		"theme-font" = "Arial",
		"theme-title-font" = "Tahoma",
		"chat" = "yotsubab"),
	// 4chan's red theme
	"yotsuba" = list(
		"theme-background-color" = "#ffffee",
		"theme-panel-color" = "#f0e0d6",
		"theme-border-color" = "#d9bfb7",
		"theme-text-color" = "#800000",
		"theme-link-color" = "#800000",
		"theme-title-color" = "#af0a0f",
		"theme-heading-color" = "#cc1105",
		"theme-button-color" = "#800000",
		"theme-checked-color" = "#800000",
		"theme-corners" = "square",
		"theme-font" = "Arial",
		"theme-title-font" = "Tahoma",
		"chat" = "yotsuba"),
	// Space Station 14's
	"ss14" = list(
		"theme-background-color" = "#1f2029",
		"theme-panel-color" = "#2b2c3b",
		"theme-border-color" = "#3d4059",
		"theme-text-color" = "#ffffff",
		"theme-link-color" = "#c9cde6",
		"theme-title-color" = "#c9a96e",
		"theme-heading-color" = "#c9a96e",
		"theme-button-color" = "#4f5376",
		"theme-checked-color" = "#4f5376",
		"theme-corners" = "cut",
		"theme-font" = "",
		"theme-title-font" = "",
		"chat" = "dark")
)

var/list/od_skin_look_names = list("tomorrow" = "Tomorrow", "yotsubab" = "Yotsuba B", "yotsuba" = "Yotsuba", "ss14" = "SS14")

// The fonts a player can pick apart from the look
var/list/od_skin_fonts = list(
	"4chan" = list("theme-font" = "Arial", "theme-title-font" = "Tahoma"),
	"ss14" = list("theme-font" = "", "theme-title-font" = "")
)

var/list/od_skin_font_names = list("4chan" = "4chan", "ss14" = "SS14")

// The colors a player can change one by one: the attribute, its name, and Space Station 14's color, which "none" is
var/list/od_skin_colors = list(
	list("theme-background-color", "Background", "#1f2029"),
	list("theme-panel-color", "Panels", "#2b2c3b"),
	list("theme-border-color", "Borders", "#3d4059"),
	list("theme-text-color", "Text", "#ffffff"),
	list("theme-link-color", "Links", "#c9cde6"),
	list("theme-title-color", "Title", "#c9a96e"),
	list("theme-heading-color", "Headings", "#c9a96e"),
	list("theme-button-color", "Buttons", "#4f5376"),
	list("theme-checked-color", "Checked", "#4f5376")
)

var/list/chat_color_presets = list("normal" = "Light", "dark" = "Dark", "colorblindv1" = "Colorblind", "tomorrow" = "Tomorrow", "yotsubab" = "Yotsuba B", "yotsuba" = "Yotsuba")

/proc/od_color_is_light(color)
	var/list/rgb = rgb2num(color)
	return (rgb[1] * 0.299 + rgb[2] * 0.587 + rgb[3] * 0.114) > 150

// OpenDream's skin's colors, corners and fonts as they show: Space Station 14's color in place of "none"
/client/proc/od_skin_theme()
	var/list/attributes = list("theme-corners", "theme-font", "theme-title-font")
	for(var/list/color in od_skin_colors)
		attributes += color[1]
	var/list/current = params2list(winget(src, "mainwindow", jointext(attributes, ";")))
	. = list()
	for(var/attribute in attributes)
		.[attribute] = replacetext(current[attribute], "\"", "")
	for(var/list/color in od_skin_colors)
		if(!findtext(.[color[1]], "#"))
			.[color[1]] = color[3]

// Which of these looks (od_skin_looks or od_skin_fonts) the skin has now, if any
/client/proc/od_skin_look(list/theme, list/looks = od_skin_looks)
	for(var/id in looks)
		var/list/look = looks[id]
		var/matches = TRUE
		for(var/attribute in look)
			if(attribute != "chat" && lowertext(look[attribute]) != lowertext(theme[attribute]))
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
		if(findtext(attribute, "color"))
			params += "[attribute]=[look[attribute]]"
		else
			params += "[attribute]=\"[look[attribute]]\""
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
	var/list/theme = uses_od_skin() ? od_skin_theme() : od_skin_looks["ss14"]
	var/checked = theme["theme-checked-color"]
	var/font = theme["theme-font"] ? "'[theme["theme-font"]]', " : ""
	var/title_font = theme["theme-title-font"] ? "font-family: '[theme["theme-title-font"]]', sans-serif;" : ""
	return {"<html><head><title>[page_title]</title><style>
body {background: [theme["theme-background-color"]]; color: [theme["theme-text-color"]]; font-family: [font]'Noto Sans', Verdana, sans-serif; font-size: 13px; margin: 0; padding: 2px 12px 12px;}
h2 {color: [theme["theme-heading-color"]]; [title_font] font-size: 14px; margin: 12px 0 6px; padding-bottom: 4px; border-bottom: 1px solid [theme["theme-border-color"]];}
a.b {display: inline-block; box-sizing: border-box; background: [theme["theme-panel-color"]]; color: [theme["theme-link-color"]]; border: 1px solid [theme["theme-border-color"]]; text-decoration: none; padding: 4px 12px; margin: 0 4px 4px 0;}
a.b:hover {border-color: [theme["theme-link-color"]];}
a.b.on {background: [checked]; border-color: [checked]; color: [od_color_is_light(checked) ? "#000" : "#fff"];}
.colors a.b {width: 31.5%; padding: 4px 8px;}
.swatch {display: inline-block; width: 12px; height: 12px; margin-right: 6px; border: 1px solid #808080; vertical-align: -2px;}
.note {opacity: 0.7; font-size: 11px;}
[extra_style]
</style></head><body>"}

/client/proc/show_theme_window()
	var/od_skin = uses_od_skin()
	var/list/theme = od_skin ? od_skin_theme() : null
	var/list/dat = list(theme_page_head("Theme"))

#ifdef OPENDREAM_SKINS_EXIST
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

		dat += "<h2>Colors</h2><div class='colors'>"
		for(var/list/color in od_skin_colors)
			dat += "<a class='b' href='byond://?_src_=theme;color=[color[1]]'><span class='swatch' style='background: [theme[color[1]]]'></span>[color[2]]</a>"
		dat += "</div>"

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
	src << browse(dat.Join(), "window=theme;size=400x[od_skin ? 600 : 230];can_resize=0")

/client/proc/theme_topic(list/href_list)
	if(href_list["open"])
		show_theme_window()
		return

	if(href_list["layout"])
		layout_topic(href_list)
		return

	if(href_list["skin"])
#ifdef OPENDREAM_SKINS_EXIST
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
