#!/usr/bin/env python3
"""Tests of check_security.py and list_links.py: python tools/ci/check_security_test.py"""
import unittest
from collections import Counter

from check_security import find, fixed_hits, new_hits
from list_links import links


def rules(code):
    return [rule for rule, _ in find(code)]


class CheckSecurityTest(unittest.TestCase):
    def test_sql(self):
        for query in (
            '"SELECT id FROM [sqlfdbkdb].erro_ban WHERE ckey = :ckey", list("ckey" = ckey)',
            '"SELECT id FROM polls WHERE [(isadmin ? "" : "adminonly = false AND")] hidden IS NULL"',
            '"SELECT id\\n" + "FROM polls"',
            "",
        ):
            self.assertEqual(rules(f"\tvar/q = SSdbcore.NewQuery({query})\n"), [], query)
        for query in ('"SELECT id FROM erro_ban WHERE ckey = \'[ckey]\'"', '"SELECT id FROM " + table', "sql"):
            self.assertEqual(rules(f"\tvar/q = SSdbcore.NewQuery({query})\n"), ["sql-text"], query)
        self.assertEqual(rules("/datum/subsystem/dbcore/proc/NewQuery(sql_query, arguments)\n"), [])

    def test_sqlite(self):
        for start in ("q.Add(", "var/database/query/q = new(", "return new /database/query("):
            self.assertEqual(rules(f"\t{start}\"SELECT * FROM client WHERE ckey = ?\", ckey)\n"), [], start)
            self.assertEqual(rules(f"\t{start}\"SELECT * FROM client WHERE ckey = '[ckey]'\")\n"), ["sql-text"], start)
        self.assertEqual(rules('\tnames.Add("[ckey]")\n\tvar/database/query/q = new()\n'), [])

    def test_locate(self):
        self.assertEqual(rules('\tvar/x = locate(href_list["x"])\n'), ["locate-link"])
        self.assertEqual(rules('\tvar/x = locate(params["x"])\n'), ["locate-link"])
        self.assertEqual(rules('\tvar/x = locate(href_list["x"]) in contents\n'), [])
        self.assertEqual(rules('\tvar/x = locate(href_list["x"]) in world\n'), ["locate-link"])
        self.assertEqual(rules('\t// locate(href_list["x"])\n'), [])
        self.assertEqual(rules('\tto_chat(user, "https://ss13.moe [locate(href_list["x"])]")\n'), ["locate-link"])

    def test_topic(self):
        own = "/obj/item/test/Topic(href, href_list)\n"
        self.assertEqual(rules(own + "\tpress()\n"), ["topic-parent"])
        self.assertEqual(rules(own + "\t// if(..())\n\tpress()\n"), ["topic-parent"])
        self.assertEqual(rules(own + "\tif(..())\n\t\treturn\n\tpress()\n"), [])

    def test_topic_without_checked_parent(self):
        for owner in ("/obj/structure/test", "/obj/effect/test", "/obj/itemlike"):
            own = f"{owner}/Topic(href, href_list)\n"
            self.assertEqual(rules(own + "\tif(..())\n\t\treturn\n\tpress()\n"), ["topic-range"], owner)
            self.assertEqual(rules(own + "\tif(!in_range(src, usr))\n\t\treturn\n\tpress()\n"), [], owner)
        self.assertEqual(rules("/obj/mecha/test/Topic(href, href_list)\n\tif(usr != src.occupant)\n\t\treturn\n"), [])

    def test_only_new_ones(self):
        known = {("rule", "a.dm"): Counter(["old1", "old2"])}
        self.assertEqual(list(new_hits({("rule", "a.dm"): [(9, "old2"), (5, "old1")]}, known)), [])
        self.assertEqual(list(new_hits({("rule", "a.dm"): [(9, "old2"), (5, "edited")]}, known)), [])
        self.assertEqual(list(new_hits({("rule", "a.dm"): [(9, "old2"), (5, "old1"), (7, "more")]}, known)),
                         [("rule", "a.dm", 7)])
        self.assertEqual(list(new_hits({("rule", "b.dm"): [(1, "old1")]}, known)), [("rule", "b.dm", 1)])

    def test_fixed_ones(self):
        known = {("rule", "a.dm"): Counter(["old1", "old2"]), ("rule", "deleted.dm"): Counter(["old1"])}
        self.assertEqual(list(fixed_hits({("rule", "a.dm"): [(9, "old2")]}, known)),
                         [("rule", "a.dm", 1), ("rule", "deleted.dm", 1)])
        self.assertEqual(list(fixed_hits({("rule", "a.dm"): [(9, "old2"), (5, "edited")]}, {("rule", "a.dm"):
                         known["rule", "a.dm"]})), [])

    def test_links(self):
        body = ('\tif(href_list["power"])\n\t\ton = !on\n\tif(href_list["page"] == "main")\n\t\treturn\n'
                '\tswitch(href_list["choice"])\n\t\tif("Log In", "Log Out")\n\t\t\treturn\n\t\tif("Back")\n\t\t\treturn\n')
        self.assertEqual(links(body), {"power=1", "page=1", "page=main", "choice=1", "choice=Log In", "choice=Log Out",
                                       "choice=Back"})


if __name__ == "__main__":
    unittest.main()
