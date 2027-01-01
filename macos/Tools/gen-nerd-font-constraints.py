#!/usr/bin/env python3
"""Generate Sources/Gui/Terminal/NerdFontConstraintTable.swift from Ghostty's
src/font/nerd_font_tables.zig (3-level codepoint LUT of Nerd Font constraints)."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SRC = Path("/Users/shizeng/dev/ghostty/src/font/nerd_font_tables.zig")
DEFAULT_OUT = ROOT / "Sources/Gui/Terminal/NerdFontConstraintTable.swift"

ALIGN = {"start": ".start", "end": ".end", "center": ".center", "center1": ".center1"}
SIZE = {"none": ".none", "fit": ".fit", "cover": ".cover", "fit_cover1": ".fitCover1", "stretch": ".stretch"}
HEIGHT = {"cell": ".cell", "icon": ".icon"}
FIELDS = {
    "align_horizontal": "alignHorizontal",
    "align_vertical": "alignVertical",
    "height": "height",
    "size": "size",
}


def parse_uint_block(src, name):
    m = re.search(rf"pub const {name}: \[(\d+)\]u16 = \.{{([^}}]*)}};", src, re.S)
    if not m:
        raise SystemExit(f"missing {name}")
    values = [int(v) for v in m.group(2).replace("\n", " ").split(",") if v.strip()]
    if len(values) != int(m.group(1)):
        raise SystemExit(f"{name}: parsed {len(values)} of {m.group(1)}")
    return values


def parse_stage3(src):
    m = re.search(r"pub const stage3: \[(\d+)\]Elem = \.\{\n(.*)\n        \};", src, re.S)
    if not m:
        raise SystemExit("missing stage3")
    entries = []
    current = None
    for raw in m.group(2).splitlines():
        line = raw.strip()
        if current is None:
            if line == "null,":
                entries.append(None)
            elif line in (".{", ".{,"):
                current = []
            elif line == "":
                continue
            else:
                raise SystemExit(f"unexpected stage3 line: {line!r}")
        else:
            if line == "},":
                entries.append(current)
                current = None
                continue
            mm = re.match(r"\.(\w+) = (.*),$", line)
            if not mm:
                raise SystemExit(f"bad constraint field: {line!r}")
            current.append((mm.group(1), mm.group(2)))
    if len(entries) != int(m.group(1)):
        raise SystemExit(f"stage3: parsed {len(entries)} of {m.group(1)}")
    if entries[0] is not None:
        raise SystemExit("stage3[0] must be null")
    return entries


def swift_constraint(fields):
    args = {}
    for key, value in fields:
        if key in ("size", "height", "align_horizontal", "align_vertical"):
            enum_value = value.lstrip(".")
            args[FIELDS[key]] = (SIZE if key == "size" else HEIGHT if key == "height" else ALIGN)[enum_value]
        else:
            parts = key.split("_")
            name = parts[0] + "".join(part.capitalize() for part in parts[1:])
            if key == "max_xy_ratio":
                args["maxXYRatio"] = f"{float(value):.17g}"
            elif key == "max_constraint_width":
                args[name] = value
            else:
                args[name] = f"{float(value):.17g}"
    order = [
        "size", "alignVertical", "alignHorizontal", "padTop", "padLeft", "padRight", "padBottom",
        "relativeWidth", "relativeHeight", "relativeX", "relativeY", "maxXYRatio",
        "maxConstraintWidth", "height",
    ]
    parts = [f"{k}: {args[k]}" for k in order if k in args]
    return "NerdFontConstraint(" + ", ".join(parts) + ")"


def format_array(values, indent, per_line=16):
    lines = []
    for i in range(0, len(values), per_line):
        lines.append(indent + ", ".join(str(v) for v in values[i:i + per_line]) + ",")
    return "\n".join(lines)


def main():
    src_path = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_SRC
    out_path = Path(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_OUT
    src = src_path.read_text()
    stage1 = parse_uint_block(src, "stage1")
    stage2 = parse_uint_block(src, "stage2")
    stage3 = parse_stage3(src)

    constraint_lines = ["NerdFontConstraint(),"]
    for entry in stage3[1:]:
        constraint_lines.append(swift_constraint(entry) + ",")

    out = f"""// Generated from Ghostty src/font/nerd_font_tables.zig by
// Tools/gen-nerd-font-constraints.py. DO NOT EDIT BY HAND.

enum NerdFontConstraintTable {{
    static let stage1: [UInt16] = [
{format_array(stage1, "        ")}
    ]

    static let stage2: [UInt16] = [
{format_array(stage2, "        ")}
    ]

    static let stage3: [NerdFontConstraint] = [
{chr(10).join("        " + line for line in constraint_lines)}
    ]
}}
"""
    out_path.write_text(out, encoding="utf-8", newline="\n")
    print(f"wrote {out_path}: stage1={len(stage1)} stage2={len(stage2)} stage3={len(stage3)}")


if __name__ == "__main__":
    main()
