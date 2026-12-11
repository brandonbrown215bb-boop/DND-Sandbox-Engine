"""Split the pinned SRD 5.2.1 PDF text into creature stat blocks.

Usage: python scripts/srd_statblocks.py <pdftotext output> [name]
Run `pdftotext .artifacts/rules-authority/SRD_CC_v5.2.1.pdf out.txt` first
(no -layout). Prints a name -> parsed-fields summary, or one block's text.
The output is a reading aid for data authoring, not loaded by the game.
"""
import json
import re
import sys

SIZES = r"(Tiny|Small|Medium|Large|Huge|Gargantuan)"
TYPE_LINE = re.compile(rf"^{SIZES}( or {SIZES})?( Swarm of Tiny)? (\w+)( \(([^)]*)\))?, ")
CREATURE_TYPES = {"aberration", "beast", "celestial", "construct", "dragon", "elemental", "fey", "fiend", "giant", "humanoid", "monstrosity", "ooze", "plant", "undead", "beasts", "fiends", "undeads"}


FOOTER = re.compile(r"^(\d+\s+)?System Reference Document 5\.2\.1(\s+\d+)?$")


def blocks(text):
    text = re.sub(r"(\w)-\n(\w)", r"\1\2", text)
    lines = [l for l in text.splitlines() if not FOOTER.match(l.strip())]
    starts = []
    for i in range(1, len(lines)):
        m = TYPE_LINE.match(lines[i].strip())
        if m and lines[i - 1].strip() and m.group(5).lower() in CREATURE_TYPES:
            starts.append(i - 1)
    out = {}
    for n, s in enumerate(starts):
        end = starts[n + 1] if n + 1 < len(starts) else len(lines)
        name = lines[s].strip()
        out.setdefault(name, "\n".join(lines[s:end]))
    return out


SECTIONS = ("Traits", "Actions", "Bonus Actions", "Reactions", "Legendary Actions")
ENTRY = re.compile(r"^([A-Z][A-Za-z'’ \-]*(?: \([^)]*\))?)\. (.*)$")


def section(block, name):
    lines = block.splitlines()
    out, on = [], False
    for line in lines:
        t = line.strip()
        if t == name:
            on = True
            continue
        if on and t in SECTIONS:
            break
        if on and t:
            out.append(t)
    return out


def entries(lines):
    """('Name', text) entries; lines that don't open a new entry continue the last one."""
    out = []
    for t in lines:
        m = ENTRY.match(t)
        if m and len(m.group(1)) <= 60:
            out.append([m.group(1).strip(), m.group(2)])
        elif out:
            out[-1][1] += " " + t
    return [tuple(e) for e in out]


ATTACK = re.compile(r"(Melee or Ranged|Melee|Ranged) Attack Roll: ([+\-−]\d+)(?: \([^)]*\))?,? ?(?:reach (\d+) ft\.)?(?: or )?(?:range (\d+)(?:/(\d+))? ft\.)?.*?Hit: (\d+)(?: \(([^)]+)\))? (\w+) damage")


def parse(name, block):
    head = block.splitlines()[1].strip()
    m = TYPE_LINE.match(head)
    pb = re.search(r"PB \+(\d+)", block)
    cr = re.search(r"CR ([\d/]+)", block)
    actions = entries(section(block, "Actions"))
    attacks = []
    multi = ""
    spellcasting = ""
    for ename, etext in actions:
        a = ATTACK.search(etext)
        if ename == "Multiattack":
            multi = etext
        elif ename.startswith("Spellcasting"):
            spellcasting = etext
        elif a:
            attacks.append({"name": ename, "kind": a.group(1), "to_hit": int(a.group(2).replace("−", "-")), "reach_ft": int(a.group(3)) if a.group(3) else None, "range_ft": int(a.group(4)) if a.group(4) else None, "long_ft": int(a.group(5)) if a.group(5) else None, "damage": (a.group(7) or a.group(6)).replace(" ", "").replace("−", "-"), "type": a.group(8).lower(), "text": etext})
    traits = [t for t, _ in entries(section(block, "Traits"))]
    bonus = []
    for bname, btext in entries(section(block, "Bonus Actions")):
        o = re.search(r"takes the ((?:Dash|Disengage|Hide|Dodge|Search)(?:(?:,| or|, or) (?:Dash|Disengage|Hide|Dodge|Search))*) action", btext)
        if o:
            bonus.append({"name": bname, "ordinary": [x.lower() for x in re.findall(r"Dash|Disengage|Hide|Dodge|Search", o.group(1))]})
    redirects = []
    for rname, rtext in entries(section(block, "Reactions")):
        if re.search(r"swap places, and the ally becomes the target", rtext):
            sizes = re.search(r"chooses an? ((?:\w+ or )?\w+) ally within (\d+) feet", rtext)
            redirects.append({"name": rname, "ally_sizes": [s.lower() for s in sizes.group(1).split(" or ")] if sizes else ["small", "medium"], "range_feet": int(sizes.group(2)) if sizes else 5})
    return {"redirects": redirects, "name": name, "creature_type": m.group(5).lower().rstrip("s") if m else "", "tags": m.group(7) if m else "", "pb": int(pb.group(1)) if pb else None, "cr": cr.group(1) if cr else None, "attacks": attacks, "multiattack": multi, "spellcasting": spellcasting, "traits": traits, "saves": saves(block), "skills": skills(block), "bonus_ordinary": bonus}



def skills(block):
    """Printed skill totals, e.g. {"Stealth": 6, "Sleight of Hand": 4}."""
    line = re.search(r"Skills (.+?)(?= (?:Gear|Senses|Resistances|Immunities|Vulnerabilities|Languages) )", block.replace("\n", " "))
    if not line:
        return {}
    return {name: int(value.replace("−", "-")) for name, value in re.findall(r"([A-Z][a-z]+(?: of)?(?: [A-Z][a-z]+)?) ([+\-−]\d+)", line.group(1))}


def saves(block):
    """Printed save totals by ability, or None when the scrambled table doesn't add up."""
    start = block.find("MOD SAVE")
    end = re.search(r"\n(?:Skills|Senses|Resistances|Immunities|Vulnerabilities|Gear|Languages|CR )", block[start:])
    if start < 0 or not end:
        return None
    table = re.sub(r"Initiative [+\-−]\d+ \(\d+\)", "", block[start:start + end.start()])
    abilities = re.findall(r"\b(Str|Dex|Con|Int|Wis|Cha) ?(\d+)", table)
    nums = [int(n.replace("−", "-")) for n in re.findall(r"[+\-−]\d+", table)]
    if len(abilities) != 6 or len(nums) != 12:
        return None
    scores = {ab: int(s) for ab, s in abilities}
    seen = [ab for ab, _ in abilities]
    # pdftotext prints the numbers either in the order the abilities appear or
    # with Con and Cha trailing. Accept only an order where every printed
    # modifier matches its score, and only if that answer is unambiguous.
    results = []
    for order in (seen, ["Str", "Dex", "Int", "Wis", "Con", "Cha"]):
        if sorted(order) != sorted(scores):
            continue
        out = {}
        for i, ab in enumerate(order):
            mod, save = nums[i * 2], nums[i * 2 + 1]
            if mod != (scores[ab] - 10) // 2:
                break
            out[ab.upper()] = (mod, save)
        else:
            if out not in results:
                results.append(out)
    return results[0] if len(results) == 1 else None


if __name__ == "__main__":
    text = open(sys.argv[1], encoding="utf-8").read()
    bl = blocks(text)
    if len(sys.argv) > 2:
        print(bl.get(sys.argv[2], "not found"))
    else:
        print(json.dumps({n: parse(n, b) for n, b in bl.items()}, indent=1))
