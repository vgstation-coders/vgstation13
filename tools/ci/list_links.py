#!/usr/bin/env python3
"""Writes data/links.lk: the links every /obj type's Topic() reads. The forged_links unit test sends them.

    python tools/ci/list_links.py

{"/obj/machinery/example": ["power=1", "choice=Log In"]}: each href_list["power"] becomes power=1, and each case of a
switch(href_list["choice"]) or value it is compared with becomes a link of its own.
"""
import json
import re

from check_security import FOLDERS, ROOT, TOPIC, without_comments

KEY = re.compile(r'href_list\["(\w+)"\]')
COMPARED = re.compile(r'href_list\["(\w+)"\]\s*==\s*"([^"\[]*)"')
SWITCH = re.compile(r'^(\t+)switch\(\s*href_list\["(\w+)"\]\s*\)[^\n]*\n((?:\1\t.*\n|\s*\n)*)', re.M)


def links(body):
    found = {f"{key}=1" for key in KEY.findall(body)}
    found.update(f"{key}={value}" for key, value in COMPARED.findall(body))
    for indent, key, cases in SWITCH.findall(body):
        for case in re.findall(rf"^{indent}\tif\s*\((.*)\)", cases, re.M):
            found.update(f"{key}={value}" for value in re.findall(r'"([^"\[]*)"', case))
    return found


def main():
    table = {}
    for path in sorted(path for folder in FOLDERS for path in (ROOT / folder).rglob("*.dm")):
        text = path.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
        if "/Topic(" in text and "unit_tests" not in path.parts:
            for owner, body in TOPIC.findall(without_comments(text)):
                table.setdefault(owner, set()).update(links(body))
    table = {owner: sorted(found) for owner, found in table.items() if found}
    (ROOT / "data").mkdir(exist_ok=True)
    (ROOT / "data" / "links.lk").write_text(json.dumps(table, indent=1), encoding="utf-8")
    print(f"{sum(map(len, table.values()))} links of {len(table)} types.")


if __name__ == "__main__":
    main()
