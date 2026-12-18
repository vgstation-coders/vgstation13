#ifdef OPENDREAM

/// The bug report form of OpenDream servers sends what was typed, line breaks and all, to the site that files the issue.
/datum/unit_test/bug_report/start()
	var/body = bug_report_body("516.1", "First line\nSecond </textarea><b>line</b>", "1. Honk")
	// .github/workflows/label_opendream_reports.yml gives the issue its label from this
	TEST_ASSERT(findtext(body, "# Engine\nOpenDream\n"), "No engine section in [body]")
	TEST_ASSERT(findtext(body, "# Description\nFirst line\nSecond "), "The description lost its line break: [body]")
	TEST_ASSERT(findtext(body, "# Steps to Reproduce\n1. Honk"), "No steps in [body]")

	var/page = bug_report_page("tester", "Doors eat \"clowns\"", body)
	TEST_ASSERT(findtext(page, "First line\nSecond &lt;/textarea&gt;&lt;b&gt;line&lt;/b&gt;"), "The description isn't escaped: [page]")
	TEST_ASSERT(!findtext(page, "\"clowns\""), "The title isn't escaped: [page]")

#endif
