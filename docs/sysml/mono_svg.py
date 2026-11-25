#!/usr/bin/env python3
"""Recolor SVG diagrams exported by the VS Code SysML v2 extension to black and white (for print).

    ./mono_svg.py in.svg [in2.svg ...] -o out_dir     # writes out_dir/<same name>
    ./mono_svg.py in.svg --inplace

Rules: text and lines black; block bodies, headers and gradients white; small filled shapes
(arrowheads, diamonds, initial-state dots, accent bars) black; shadows removed. Dashes are kept,
because they carry meaning (e.g. part def vs part). Export from a light theme.

Labels the extension cut ("PrzyjmijZapro...", "s:ProofreadS...") get their full name back when exactly
one name in src/model starts with them; the ones that stay cut are listed on stderr.
"""
import argparse
import glob
import os
import re
import sys
import xml.etree.ElementTree as ET

SVG = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")

BLACK, WHITE, GREY = "#000000", "#ffffff", "#555555"
EMOJI = re.compile("[\U0001F300-\U0001FAFF☀-⛿✀-➿️]\\s?")


CUT = re.compile(r"^(\W* ?)((?:: )?)((?:\w:)?)(\w+)\.{2,3}$")


def model_names():
    here = os.path.dirname(os.path.abspath(__file__))
    names = set()
    for path in glob.glob(os.path.join(here, "src/model/*.sysml")):
        with open(path, encoding="utf-8") as f:
            names.update(re.findall(r"\w+", re.sub(r"/\*.*?\*/|//[^\n]*", "", f.read(), flags=re.S)))
    return names


def full_name(text, names):
    """`text` with the cut name completed, or None if it is cut and not unique."""
    m = CUT.match(text.strip())
    if not m:
        return text
    found = [n for n in names if n.startswith(m.group(4))]
    return m.group(1) + m.group(2) + m.group(3) + found[0] if len(found) == 1 else None


def rgb(value):
    v = value.strip().lower()
    if v.startswith("#"):
        h = v[1:]
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (1.0,)
    m = re.match(r"rgba?\(([^)]*)\)", v)
    if m:
        p = [x.strip() for x in m.group(1).split(",")]
        return tuple(int(float(x)) for x in p[:3]) + ((float(p[3]) if len(p) > 3 else 1.0),)
    named = {"white": (255, 255, 255, 1.0), "black": (0, 0, 0, 1.0)}
    return named.get(v)


def light(c):
    return c is not None and (0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]) / 255 > 0.8


def small(el):
    try:
        return min(float(el.get("width", 99)), float(el.get("height", 99))) <= 8
    except ValueError:
        return False


def recolor(tag, prop, value, el):
    v = value.strip()
    if v in ("none", "transparent", "currentColor", "inherit") or not v:
        return v
    if v.startswith("url("):
        return WHITE if prop == "fill" else BLACK
    c = rgb(v)
    if c is None:
        return v
    if prop in ("stop-color", "flood-color"):
        return WHITE
    if prop == "stroke":
        return BLACK
    # fill
    if tag in ("text", "tspan"):
        return GREY if c[3] < 1 else BLACK
    if tag == "rect":
        return BLACK if small(el) and not light(c) else WHITE
    return WHITE if light(c) else BLACK


def process(path_in, path_out, names):
    tree = ET.parse(path_in)
    root = tree.getroot()
    for el in root.iter():
        tag = el.tag.split("}")[-1]
        for prop in ("fill", "stroke", "stop-color"):
            if el.get(prop):
                el.set(prop, recolor(tag, prop, el.get(prop), el))
        style = el.get("style")
        if style:
            parts = []
            for decl in style.split(";"):
                if ":" not in decl:
                    continue
                k, v = (s.strip() for s in decl.split(":", 1))
                if k == "filter":
                    continue  # drop shadows
                if k in ("fill", "stroke", "stop-color", "flood-color", "color"):
                    v = recolor(tag, "fill" if k == "color" else k, v, el)
                parts.append(f"{k}: {v}")
            el.set("style", "; ".join(parts))
        for attr in ("filter", "data-original-stroke", "data-original-width"):
            el.attrib.pop(attr, None)
        if tag == "rect" and small(el) and el.get("style", "").find("fill: #ffffff") >= 0 \
                and "stroke:" not in el.get("style", ""):
            el.set("style", el.get("style") + "; stroke: #000000; stroke-width: 1px")  # ports
        if tag in ("text", "tspan") and el.text:
            el.text = EMOJI.sub("", el.text)  # 📄 etc. print as empty boxes
            el.text = el.text.replace("State Machine: ", "")  # fixed English title of the State view
            full = full_name(el.text, names)
            if full is None:
                print(f"{path_in}: cut label left: {el.text}", file=sys.stderr)
            else:
                el.text = full
    tree.write(path_out, encoding="utf-8", xml_declaration=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+")
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("-o", "--out-dir")
    g.add_argument("--inplace", action="store_true")
    a = ap.parse_args()
    if a.out_dir:
        os.makedirs(a.out_dir, exist_ok=True)
    names = model_names()
    for f in a.files:
        out = f if a.inplace else os.path.join(a.out_dir, os.path.basename(f))
        process(f, out, names)
        print(out, file=sys.stderr)


if __name__ == "__main__":
    main()
