// The OpenDream Help window: what's new on OpenDream, and its keys. Only on OpenDream servers.
// It opens by itself the first time a player reaches the lobby, and again for everyone whenever OPENDREAM_HELP_VERSION
// goes up. The OOC verb "OpenDream Help" opens it any time.
#ifdef OPENDREAM

#define OPENDREAM_HELP_VERSION 2

// Which version of the window each ckey has been shown
var/savefile/opendream_help_seen

/client/verb/opendream_help()
	set name = "OpenDream Help"
	set category = "OOC"
	set desc = "What's new on OpenDream, and its keys"
	opendream_help_show(src)

// Called from /mob/new_player/Login()
/proc/opendream_help_on_login(client/C)
	if(!C || !C.ckey)
		return
	if(!opendream_help_seen)
		opendream_help_seen = new /savefile("data/opendream_help.sav")
	var/seen
	opendream_help_seen[C.ckey] >> seen
	if(seen == OPENDREAM_HELP_VERSION)
		return
	opendream_help_seen[C.ckey] << OPENDREAM_HELP_VERSION
	opendream_help_show(C)

/proc/opendream_help_show(client/C)
	if(C)
		C << browse(opendream_help_html(C), "window=opendream_help;size=420x530")

/proc/opendream_help_html(client/C)
	// The new skin's bug button is under Adminhelp, in a panel players can move anywhere
	var/bug_button = (C && C.uses_od_skin()) ? "<b>Report bug</b> button under Adminhelp" : "<b>BugReport</b> button at the top of the right panel"
	// [, ] and \ are written as &#91; &#93; &#92; because DM strings give them meanings of their own.
	return {"<!DOCTYPE html>
<html><head><meta charset='utf-8'><title>OpenDream Help</title>
<style>
body { font-family: Verdana, Arial, sans-serif; font-size: 12px; background: #1d1f24; color: #dcdcdc; margin: 12px 16px; line-height: 1.45; }
h1 { font-size: 16px; margin: 0 0 8px 0; color: #ffffff; }
h2 { font-size: 13px; font-weight: bold; margin: 12px 0 4px 0; color: #9cc3ff; }
.bug { margin-top: 12px; }
p { margin: 6px 0; }
kbd { display: inline-block; min-width: 10px; text-align: center; background: #30333b; border: 1px solid #6a6f7a; border-bottom-width: 2px; border-radius: 3px; padding: 0 5px; font-family: Consolas, monospace; color: #ffffff; }
table { border-collapse: collapse; margin: 4px 0; }
td { padding: 3px 8px 3px 0; }
.note { color: #a0a4ad; }
a.b { display: inline-block; background: #30333b; border: 1px solid #6a6f7a; border-radius: 3px; padding: 4px 12px; color: #ffffff; text-decoration: none; }
a.b:hover { border-color: #9cc3ff; }
</style></head><body>
<h1>Welcome to OpenDream</h1>
<p>This server runs /vg/station13 on OpenDream. It plays like BYOND, with two new features.</p>
<p><a class='b' href='byond://?_src_=theme;open=1' title='The skin, its colors and fonts, and the chat&#39;s colors'>Theme</a></p>
<h2>Improved Lighting</h2>
<p>Lights cast soft, real shadows and spill through doorways. This builds on /vg/'s earlier Europa Lights attempts, which BYOND couldn't draw without lag. OpenDream draws the lights itself, which is what makes them possible now.</p>
<h2>2.5D View</h2>
<table>
<tr><td><kbd>&#92;</kbd></td><td>2.5D view on/off</td></tr>
<tr><td><kbd>&#91;</kbd> <kbd>&#93;</kbd></td><td>Turn the 2.5D camera</td></tr>
</table>
<p class='note'>These keys work in hotkey mode (<kbd>Tab</kbd>) or after clicking the map.</p>
<h2>BYOND Key</h2>
<p>Played /vg/station on BYOND? Join it there for a code (OOC &gt; OpenDream-Link-Code), then use OOC &gt; Link-BYOND-Key here to keep your characters and ranks.</p>
<p class='bug'>Found a bug? Report it with the [bug_button].</p>
<p class='note'>Reopen this window with OOC &gt; OpenDream Help.</p>
</body></html>"}

#endif
