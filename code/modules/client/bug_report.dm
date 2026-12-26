// The site that files in-game bug reports as GitHub issues
#define ISSUE_REPORTER_URL "http://ss13.moe/issues/"

#ifdef OPENDREAM

// The longest report GitHub takes is 65536 characters
#define BUG_REPORT_MAX_LENGTH 20000

// The bug report form of OpenDream servers: the skin's "bugreport" window. The report is only sent through a web page,
// in the same way as the site's own form, which /client/verb/issue_report() shows on BYOND.
/client/proc/open_bug_report()
	winset(src, "bugreport", "is-visible=true")
	winset(src, "bugreport_title", "focus=true")

// The Clear button. Sending leaves the text in the window, as the game can't tell whether the site took the report.
/client/verb/clear_bug_report()
	set name = "Clear Bug Report"
	set hidden = TRUE
	for(var/field in list("bugreport_title", "bugreport_details", "bugreport_steps"))
		winset(src, field, "text=")
	winset(src, "bugreport_title", "focus=true")

// The Send button
/client/verb/send_bug_report()
	set name = "Send Bug Report"
	set hidden = TRUE
	var/title = trim(winget(src, "bugreport_title", "text"))
	var/details = trim(winget(src, "bugreport_details", "text"))
	var/steps = trim(winget(src, "bugreport_steps", "text"))
	if(!title || !details)
		alert(src, "Please fill in the title and what happened.", "Bug Report", "Ok")
		return
	src << browse(bug_report_page(ckey, title, bug_report_body("[byond_version].[byond_build]", details, steps)), "window=github;size=480x480")
	winset(src, "bugreport", "is-visible=false")

/// The issue's text. .github/workflows/label_opendream_reports.yml looks for the engine.
/proc/bug_report_body(client_version, details, steps)
	return copytext({"# Revision
[return_revision()]

# Byond Version
[client_version]

# Engine
OpenDream

# Description
[details]

# Steps to Reproduce
[steps]"}, 1, BUG_REPORT_MAX_LENGTH)

/// A page that sends the report as soon as it opens, and then shows the site's answer
/proc/bug_report_page(ckey, title, body)
	return HTML_SKELETON_TITLE("Bug Report", {"Sending your report...
<form id="report" method="post" action="[ISSUE_REPORTER_URL]index.php" style="display:none">
<input type="hidden" name="ckey" value="[ckey]">
<input type="hidden" name="address" value="[world.internet_address]:[world.port]">
<input type="hidden" name="issue" value="[html_encode(copytext(title, 1, 200))]">
<textarea name="description">[html_encode(body)]</textarea>
<input type="hidden" name="submit" value="Submit">
</form>
<script>HTMLFormElement.prototype.submit.call(document.getElementById("report"));</script>"})

#undef BUG_REPORT_MAX_LENGTH

#endif
