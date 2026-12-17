#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The texts of the graphical installer (TEXT in ng/install-gui.py) as a template, ng/translations/installer/installer.pot.
Each has its key as context. Called by update.sh."""
import ast
import os
import re
import sys

here = os.path.dirname(os.path.abspath(__file__))
source = open(os.path.join(here, "..", "install-gui.py"), encoding="utf-8").read()
text = next(ast.literal_eval(node.value) for node in ast.parse(source).body
            if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") == "TEXT")


def quoted(one):
    return '"' + one.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t") + '"'


def each(one):
    if isinstance(one, tuple):
        for part in one:
            yield from each(part)
    elif re.search(r"[A-Za-z]", one) and not re.fullmatch(r"[\w-]+\.jpg", one):
        yield one


out = ['msgid ""\nmsgstr ""\n"Project-Id-Version: ng-installer\\n"\n'
       '"Report-Msgid-Bugs-To: https://github.com/Morzilla/breeze-ng/issues\\n"\n'
       '"MIME-Version: 1.0\\n"\n"Content-Type: text/plain; charset=UTF-8\\n"\n"Content-Transfer-Encoding: 8bit\\n"\n']
for key, (english, italian) in text.items():
    theirs = list(each(italian))
    ours = list(each(english))
    if len(ours) != len(theirs):
        sys.exit(f"{key}: {len(ours)} texts in English, {len(theirs)} in Italian")
    for one in dict.fromkeys(ours):
        out.append(f"#: ng/install-gui.py\nmsgctxt {quoted(key)}\nmsgid {quoted(one)}\nmsgstr \"\"\n")
os.makedirs(os.path.join(here, "installer"), exist_ok=True)
with open(os.path.join(here, "installer", "installer.pot"), "w", encoding="utf-8") as pot:
    pot.write("\n".join(out))
