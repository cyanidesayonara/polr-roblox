#!/usr/bin/env python3
"""Writes tests/lib/roblox_api.luau: what Roblox's classes and enums really have.

The fake Roblox (tests/lib/fake_roblox.luau) checks every property, method,
event and enum item the scripts use against it, so a typo or a wrong type
fails a test instead of showing in Studio. Only the classes and enums that
src/ and the fake name are kept, with their ancestors.

Source: the public typings package @rbxts/types (MIT), generated from
Roblox's own API dump. To refresh, or after using a new class:

    npm pack @rbxts/types && tar xzf rbxts-types-*.tgz
    python3 tools/roblox_api.py package/include/generated package/package.json
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "tests/lib/roblox_api.luau"
SOURCES = [
    *sorted((ROOT / "src").rglob("*.luau")),
    *sorted((ROOT / "tests/lib").glob("fake_roblox*.luau")),
]

# Members of DataModel and Instance the typings leave to their own globals.
EXTRA = {
    "DataModel": {"methods": ["GetService", "FindService", "BindToClose"]},
    "Instance": {
        "props": {"Parent": "Instance?", "Name": "string", "Archivable": "boolean"},
        "ro": {"ClassName": "string"},
    },
}


def classes(text):
    out = {}
    for m in re.finditer(r"^interface (\w+)(?:<.*?>)?(?: extends (\w+)[^\n]*?)? \{\n(.*?)^\}", text, re.M | re.S):
        name, base, body = m.groups()
        if name in ("Services", "Instances", "CreatableInstances"):
            continue
        c = {"base": base, "props": {}, "ro": {}, "methods": set(), "events": set(), "old": set()}
        doc = ""
        for line in body.split("\n"):
            s = line.strip()
            if s.startswith(("/**", "*")):
                doc = s if s.startswith("/**") else doc + s
                continue
            hit = re.match(r"^    (readonly )?(\w+)(<[^(]*>)?(\(|\??:)\s*(.*?);?$", line)
            if hit and not hit[2].startswith("_nominal"):
                ro, member, _, kind, kind_type = hit.groups()
                if kind == "(":
                    c["methods"].add(member)
                elif "RBXScriptSignal" in kind_type or member == "Changed":
                    c["events"].add(member)
                elif re.match(r"^\(", kind_type) and "=>" in kind_type:
                    c["methods"].add(member)
                else:
                    c["ro" if ro else "props"][member] = kind_type
                if "@deprecated" in doc:
                    c["old"].add(member)
            doc = ""
        out[name] = c
    return out


def enums(text):
    out = {}
    for m in re.finditer(r"^    export namespace (\w+) \{\n(.*?)^    \}", text, re.M | re.S):
        out[m[1]] = {
            i[1]: int(i[2])
            for i in re.finditer(r'Name: "(\w+)";\s*Value: (-?\d+);', m[2])
        }
    return out


def luau_type(t, known):
    """A typings type as the fake's checker reads it: "any" when unsure."""
    t = t.strip()
    opt = "undefined" in t
    t = re.sub(r"\s*\|\s*undefined", "", t).strip()
    if m := re.fullmatch(r"(?:Enum\.)(\w+)", t):
        return "Enum." + m[1]
    t = {"Vector3": "Vector3", "CastsToEnum": "any"}.get(t, t)
    if t.endswith("?"):
        return t
    simple = {
        "number", "string", "boolean", "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2",
        "Rect", "NumberRange", "NumberSequence", "ColorSequence", "Font", "BrickColor",
    }
    if t in simple:
        return t
    if t in known:
        return t + ("?" if opt else "")
    return "any"


def main():
    folder, package = Path(sys.argv[1]), json.loads(Path(sys.argv[2]).read_text())
    none = (folder / "None.d.ts").read_text()
    known = classes(none)
    creatable = re.search(r"^interface CreatableInstances \{\n(.*?)^\}", none, re.M | re.S)
    creatable = set(re.findall(r"^    (\w+): ", creatable[1], re.M)) if creatable else set()
    every_enum = enums((folder / "enums.d.ts").read_text())
    source = "\n".join(p.read_text() for p in SOURCES)
    words = set(re.findall(r"\b[A-Z]\w+\b", source))
    keep = set()
    for name in words & known.keys():
        while name in known and name not in keep:
            keep.add(name)
            name = known[name]["base"]
    lines = [
        "--!strict",
        "-- Written by tools/roblox_api.py: do not edit by hand. What Roblox's own",
        f"-- classes and enums have, from @rbxts/types {package['version']} (MIT). props can be set,",
        "-- ro can only be read, old is deprecated, new is what Instance.new takes;",
        '-- a type is an Enum, a value type, a class ("?" when it may be nil) or any.',
        "local Api = { classes = {} :: { [string]: any }, enums = {} :: { [string]: any } }",
        "",
    ]

    def words_list(values):
        return '"' + " ".join(sorted(values)) + '"'

    needed = set()
    for name in sorted(keep):
        c = known[name]
        extra = EXTRA.get(name, {})
        c["props"].update(extra.get("props", {}))
        c["ro"].update(extra.get("ro", {}))
        for k in extra.get("props", {}):
            c["ro"].pop(k, None)
        c["methods"].update(extra.get("methods", []))
        lines.append(f"Api.classes.{name} = {{")
        if c["base"]:
            lines.append(f'\tbase = "{c["base"]}",')
        if name in creatable:
            lines.append("\tnew = true,")
        for kind in ("props", "ro"):
            pairs = {k: luau_type(t, known) for k, t in c[kind].items()}
            if pairs:
                needed |= {t[5:] for t in pairs.values() if t.startswith("Enum.")}
                lines.append(f"\t{kind} = {words_list(f'{k}:{t}' for k, t in pairs.items())},")
        for kind in ("methods", "events", "old"):
            if c[kind]:
                lines.append(f"\t{kind} = {words_list(c[kind])},")
        lines.append("}")
    used = {w for w in re.findall(r"Enum\.(\w+)", source)} & every_enum.keys()
    lines.append("")
    for name in sorted(used | (needed & words)):
        items = sorted(every_enum[name].items(), key=lambda kv: kv[1])
        lines.append(f'Api.enums.{name} = "{" ".join(f"{k}={v}" for k, v in items)}"')
    lines += ["", "return Api", ""]
    OUT.write_text("\n".join(lines))
    print(f"wrote {OUT.relative_to(ROOT)}: {len(keep)} classes, {len(used)} enums")


if __name__ == "__main__":
    main()
