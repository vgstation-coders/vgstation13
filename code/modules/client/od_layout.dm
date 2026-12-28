// Where the panels of OpenDream's skin go. The skin has two columns of panels and the map, and a player picks which
// side of the panels the map is on and which panels each column holds, in which order. A column with no panels
// hides, and the map takes its place. The player's client keeps the layout, in the text of a hidden label
// (mainwindow.layout_store), and it's put back each time they connect.

#define OD_LAYOUT_COLUMN_WIDTH 380
// The columns start this far down, so every panel can end with the same gap
#define OD_LAYOUT_COLUMN_TOP 10

// The panels, by their pane's id in interface/opendream/skin.dmf
var/list/od_layout_panels = list(
	"navpane" = "Title and menu",
	"qspane" = "Quick settings",
	"statpane" = "Status tabs",
	"rpane" = "Help and links",
	"verbpane" = "Verbs",
	"chatpane" = "Chat")

var/list/od_layout_default_left = list("navpane", "qspane", "statpane", "rpane")
var/list/od_layout_default_right = list("verbpane", "chatpane")

// The stretching panels' stack-weight in the skin, which dragging between them changes
var/list/od_layout_default_weights = list("statpane" = 100, "verbpane" = 45, "chatpane" = 55)

var/list/od_layout_map_places = list("left" = "Left", "centre" = "Centre", "right" = "Right")

// The layout the client has: list("map" = "left", "centre" or "right", "left" = panel ids, "right" = panel ids).
// The "left" panels are the column further left, whichever side the map is on.
/client/var/list/od_layout

// A layout with every panel in it once: the ones it doesn't have go back to their usual column
/proc/od_layout_clean(map, list/left, list/right)
	if(!(map in od_layout_map_places))
		map = "centre"
	var/list/seen = list()
	var/list/clean_left = list()
	var/list/clean_right = list()
	for(var/id in left)
		if((id in od_layout_panels) && !(id in seen))
			clean_left += id
			seen += id
	for(var/id in right)
		if((id in od_layout_panels) && !(id in seen))
			clean_right += id
			seen += id
	for(var/id in od_layout_default_left)
		if(!(id in seen))
			clean_left += id
	for(var/id in od_layout_default_right)
		if(!(id in seen))
			clean_right += id
	return list("map" = map, "left" = clean_left, "right" = clean_right)

// As the client keeps it: "map|left panels|right panels", the panels separated by commas
/proc/od_layout_text(list/layout)
	return "[layout["map"]]|[jointext(layout["left"], ",")]|[jointext(layout["right"], ",")]"

/proc/od_layout_from_text(text)
	var/list/parts = splittext(replacetext(text, "\"", ""), "|")
	if(parts.len != 3)
		return od_layout_clean()
	return od_layout_clean(parts[1], splittext(parts[2], ","), splittext(parts[3], ","))

// Puts the panels where the layout says, or where the client kept them if none is given
/client/proc/apply_od_layout(list/layout)
	set waitfor = FALSE // Asking the client waits on it
	if(!uses_od_skin())
		return
	if(!layout)
		layout = od_layout_from_text(winget(src, "layout_store", "text"))
		// The client keeps whether quick settings is collapsed, but not the size its button (qs_toggle) gave it
		winset(src, null, "command=\".winset qs_toggle.is-checked=true?qspane.size=380x46\"")
	od_layout = layout

	// The window can change size before the panels are placed in it, such as when a player maximizes it as they join.
	// They'd keep the wrong distance from its edges from then on, so they're placed again until it had the size they
	// were placed for.
	var/size = winget(src, "mainwindow", "inner-size")
	while(size && od_layout == layout) // Or the player has picked another layout by now
		place_od_layout(layout, size)
		var/placed_size = winget(src, "layout_size", "text")
		if(placed_size == size)
			break
		size = placed_size

// Puts the panels where the layout says in a window of this size ("1600x900"), which the anchors then keep as it resizes.
// The client notes the size the window really had in another hidden label, mainwindow.layout_size.
/client/proc/place_od_layout(list/layout, window_size)
	var/list/size = splittext(window_size, "x")
	if(size.len != 2)
		return
	var/width = text2num(size[1])
	var/height = text2num(size[2])
	var/list/left = layout["left"]
	var/list/right = layout["right"]
	var/left_width = left.len ? OD_LAYOUT_COLUMN_WIDTH : 0
	var/right_width = right.len ? OD_LAYOUT_COLUMN_WIDTH : 0
	// Below 0 in a window too narrow for the columns, so the anchors give the map the right width once it's wider.
	// Never 0, which would mean the rest of the window.
	var/map_width = (width - left_width - right_width) || 1

	// The x of each, and whether it keeps its distance from the left edge of the window or the right one
	var/map_x
	var/left_x
	var/right_x
	var/columns_follow_right
	switch(layout["map"])
		if("left")
			map_x = 0
			left_x = map_width
			right_x = map_width + left_width
			columns_follow_right = list(TRUE, TRUE)
		if("right")
			left_x = 0
			right_x = left_width
			map_x = left_width + right_width
			columns_follow_right = list(FALSE, FALSE)
		else
			left_x = 0
			map_x = left_width
			right_x = width - right_width
			columns_follow_right = list(FALSE, TRUE)

	var/list/params = list()
	params += od_layout_column("leftchild", left, left_x, columns_follow_right[1], height)
	params += od_layout_column("rightchild", right, right_x, columns_follow_right[2], height)
	// Anchors before pos and size, which lay it out by them
	params += "mapchild.anchor1=0,0;mapchild.anchor2=100,100;mapchild.pos=[map_x],0;mapchild.size=[map_width]x[height]"
	// In the same winset, so the window can't change size in between
	params += "command=\".winset layout_size.text=\[\[mainwindow.inner-size]]\""
	winset(src, null, jointext(params, ";"))
	winset(src, "layout_store", "text=\"[od_layout_text(layout)]\"")

// The winset for one column of panels
/client/proc/od_layout_column(id, list/panels, x, follows_right, height)
	if(!panels.len)
		return "[id].is-visible=false;[id].panes=\"\""
	var/anchor = follows_right ? 100 : 0
	return jointext(list(
		"[id].is-visible=true",
		"[id].anchor1=[anchor],0",
		"[id].anchor2=[anchor],100",
		"[id].pos=[x],[OD_LAYOUT_COLUMN_TOP]",
		"[id].size=[OD_LAYOUT_COLUMN_WIDTH]x[height - OD_LAYOUT_COLUMN_TOP]",
		"[id].panes=\"[jointext(panels, ",")]\""), ";")

/client/proc/show_layout_window(list/layout)
	if(!layout)
		layout = od_layout || od_layout_from_text(winget(src, "layout_store", "text"))
	var/list/dat = list(theme_page_head("Layout", {"
.columns {display: flex; gap: 8px;}
.column {flex: 1; min-height: 200px; padding: 6px; border: 1px solid #808080;}
.column.map {display: flex; align-items: center; justify-content: center; background: #000; color: #fff; border-color: #000;}
.panel {display: flex; align-items: center; justify-content: space-between; gap: 4px; margin-bottom: 4px; padding: 4px 6px; border: 1px solid #808080;}
.moves {flex: none; white-space: nowrap;}
.moves a {text-decoration: none; padding: 0 2px; color: inherit;}
.moves span {padding: 0 2px; opacity: 0.25;}
.empty {opacity: 0.6; font-style: italic;}
"}))

	dat += "<h2>Map</h2>"
	for(var/place in od_layout_map_places)
		dat += "<a class='b[layout["map"] == place ? " on" : ""]' href='byond://?_src_=theme;layout=map;to=[place]'>[od_layout_map_places[place]]</a>"

	// The three columns as the screen has them
	dat += "<h2>Panels</h2><div class='columns'>"
	var/list/order
	switch(layout["map"])
		if("left")
			order = list("map", "left", "right")
		if("right")
			order = list("left", "right", "map")
		else
			order = list("left", "map", "right")
	for(var/column in order)
		if(column == "map")
			dat += "<div class='column map'>Map</div>"
			continue
		var/list/panels = layout[column]
		dat += "<div class='column'>"
		if(!panels.len)
			dat += "<div class='empty'>Empty</div>"
		for(var/i = 1 to panels.len)
			var/id = panels[i]
			dat += "<div class='panel'><span>[od_layout_panels[id]]</span><span class='moves'>"
			dat += od_layout_move_link(id, "up", "&#9650;", i > 1)
			dat += od_layout_move_link(id, "down", "&#9660;", i < panels.len)
			dat += od_layout_move_link(id, "across", (column == "left") ? "&#9654;" : "&#9664;", TRUE)
			dat += "</span></div>"
		dat += "</div>"
	dat += "</div>"

	dat += "<p><a class='b' href='byond://?_src_=theme;layout=reset'>Reset</a></p>"
	dat += "<div class='note'>Status tabs, Verbs and Chat stretch. Drag the gap between two of them to resize them.</div>"
	dat += "</body></html>"
	src << browse(dat.Join(), "window=layout;size=600x460;can_resize=0")

/client/proc/od_layout_move_link(id, move, arrow, can_move)
	if(!can_move)
		return "<span>[arrow]</span>"
	return "<a href='byond://?_src_=theme;layout=move;panel=[id];to=[move]'>[arrow]</a>"

/client/proc/layout_topic(list/href_list)
	if(!uses_od_skin())
		return
	var/list/layout = od_layout || od_layout_from_text(winget(src, "layout_store", "text"))
	layout = od_layout_clean(layout["map"], layout["left"], layout["right"]) // A copy to change

	switch(href_list["layout"])
		if("reset")
			layout = od_layout_clean()
			var/list/weights = list()
			for(var/id in od_layout_default_weights)
				weights += "[id].stack-weight=[od_layout_default_weights[id]]"
			winset(src, null, jointext(weights, ";"))
		if("map")
			if(href_list["to"] in od_layout_map_places)
				layout["map"] = href_list["to"]
		if("move")
			var/id = href_list["panel"]
			var/list/column = (id in layout["left"]) ? layout["left"] : layout["right"]
			var/list/other = (column == layout["left"]) ? layout["right"] : layout["left"]
			var/index = column.Find(id)
			if(!index)
				return
			switch(href_list["to"])
				if("up")
					if(index > 1)
						column.Swap(index, index - 1)
				if("down")
					if(index < column.len)
						column.Swap(index, index + 1)
				if("across")
					column -= id
					other += id

	if(href_list["layout"] != "open")
		apply_od_layout(layout)
	show_layout_window(layout)

#undef OD_LAYOUT_COLUMN_WIDTH
#undef OD_LAYOUT_COLUMN_TOP
