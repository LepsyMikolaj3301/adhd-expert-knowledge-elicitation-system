#!/usr/bin/env python3
"""Build the single-file models that eksport-diagramow.md points at (VS Code SysML v2 extension).

    ./build_export.py        # src/model/*.sysml -> build/*.sysml

The extension renders one file per diagram, so the model is concatenated (like push.sh). Its State
view also ignores `expose` and draws every state machine in the file, so the state diagram gets a
copy of the model with the other machine removed.
"""
import glob
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = {  # file -> state machines removed from it
    "model.sysml": [],
    "stany-przydzialu.sysml": [],  # machines are usages now, `expose` scopes the State view
}


def block_end(text, start):
    """Index just past the `}` closing the first `{` at or after start (skips comments and strings)."""
    depth, i = 0, text.index("{", start)
    while i < len(text):
        if text.startswith("/*", i):
            i = text.index("*/", i) + 2
            continue
        if text.startswith("//", i):
            i = text.index("\n", i)
            continue
        c = text[i]
        if c in "'\"":
            i = text.index(c, i + 1) + 1
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    raise ValueError("unbalanced braces")


def drop_state_def(text, name):
    start = text.index(f"state def {name} ")
    text = text[:start] + f"// {name}: removed for this export\n" + text[block_end(text, start):]
    # its `exhibit state x : Name;` usages would show up as empty machines
    return re.sub(rf"^\s*exhibit state \w+\s*:\s*{name}\s*;\s*$\n", "", text, flags=re.M)


def main():
    model = "".join(open(f, encoding="utf-8").read() for f in sorted(glob.glob(os.path.join(HERE, "src/model/*.sysml"))))
    os.makedirs(os.path.join(HERE, "build"), exist_ok=True)
    for name, drop in OUT.items():
        text = model
        for machine in drop:
            text = drop_state_def(text, machine)
        with open(os.path.join(HERE, "build", name), "w", encoding="utf-8") as f:
            f.write(text)
        print("build/" + name)


if __name__ == "__main__":
    main()
