"""Fill executable fields in data/core/monsters/srd_monsters.json from SRD 5.2.1 text.

Usage:
  pdftotext -enc UTF-8 .artifacts/rules-authority/SRD_CC_v5.2.1.pdf <srd.txt>
  python scripts/sync_srd_monsters.py <srd.txt> [--write]

Without --write it only prints the report. Matching is by creature name, then
attack name. It sets: creature_type, proficiency_bonus, attack id/attack_bonus/
range/damage, multiattack (attack-only parts), pack_tactics, and spellcasting
(spells, per-day pools, save DC). Anything it can't map is listed, not guessed.
Existing extra_effects and authored actions are left alone.
"""
import json
import re
import sys
from collections import Counter

sys.path.insert(0, "scripts")
from srd_statblocks import blocks, parse, section, entries  # noqa: E402

PATH = "data/core/monsters/srd_monsters.json"
NUM = {"one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6}


def norm(s):
    s = s.lower().replace("’", "'").replace("–", "-")
    s = re.sub(r"\s*\([^)]*\)", "", s)
    s = re.sub(r" (throw|ranged|melee)$", "", s).strip()
    return re.sub(r"s$", "", s)


def slug(s):
    return re.sub(r"[^a-z0-9]+", "_", norm(s)).strip("_")


def spell_ids():
    import glob
    ids = set()
    for f in glob.glob("data/core/spells/*.json"):
        for s in json.load(open(f, encoding="utf-8")):
            if isinstance(s, dict) and "id" in s:
                ids.add(s["id"])
    return ids


def sync_attacks(m, srd, report):
    by = {norm(a["name"]): a for a in srd["attacks"]}
    used = set()
    for a in m["attacks"]:
        src = by.get(norm(a["name"]))
        if not src:
            report["attack_unmatched"].append(f'{m["id"]}:{a["name"]}')
            continue
        ranged_entry = a["name"].lower().endswith((" throw", " ranged")) or (src["kind"] == "Ranged")
        base = slug(src["name"])
        a["id"] = base + ("_ranged" if ranged_entry and src["kind"] == "Melee or Ranged" else "")
        a["attack_bonus"] = src["to_hit"]
        feet = src["range_ft"] if ranged_entry else src["reach_ft"]
        if feet:
            a["range"] = max(1, feet // 5)
        a["damage"] = src["damage"]
        a["damage_type"] = src["type"]
        used.add(norm(src["name"]))
    ids = set()
    for a in m["attacks"]:
        if "id" not in a:
            a["id"] = slug(a["name"])
        while a["id"] in ids:
            a["id"] += "_2"
        ids.add(a["id"])


def attack_options(m, name):
    n = norm(name)
    return [a["id"] for a in m["attacks"] if norm(a["name"]) == n]


def sync_multiattack(m, srd, report):
    text = srd["multiattack"]
    if not text or m.get("multiattack"):
        return
    first = re.split(r"(?<=\.)\s", text)[0]
    first = re.split(r",? or (?:it )?(?:makes|uses) ", first)[0]
    # Drop any "and uses X" tail: only the attack portion is executable here.
    first = re.split(r",? (?:and (?:it )?(?:can )?uses?|, and it can use) ", first)[0].rstrip(".")
    members = []
    m1 = re.match(r"^.*? makes (\w+) attacks, using (.+?)(?: in any combination)?$", first)
    if m1 and m1.group(1) in NUM:
        names = [n for n in re.split(r", or |, | or | and ", m1.group(2)) if n]
        opts = [o for n in names for o in attack_options(m, n)]
        if opts and all(attack_options(m, n) for n in names):
            members = [opts] * NUM[m1.group(1)]
    else:
        body = re.sub(r"^.*? makes ", "", first)
        for part in re.split(r", and |, | and ", body):
            p = re.match(r"^(\w+) (.+?) attacks?$", part.strip())
            if not p or p.group(1) not in NUM:
                members = []
                break
            names = re.split(r" or ", p.group(2))
            opts = [o for n in names for o in attack_options(m, n)]
            if not opts or not all(attack_options(m, n) for n in names):
                members = []
                break
            members += [opts if len(opts) > 1 else opts[0]] * NUM[p.group(1)]
    if 2 <= len(members) <= 20:
        m["multiattack"] = {"members": members}
        report["multiattack_set"] += 1
    else:
        report["multiattack_skipped"].append(f'{m["id"]}: {text[:90]}')


SPELL_SPLIT = re.compile(r"(At Will|\d+/Day(?: Each)?):")


def spell_entry(m, name, known, pools, uses, report, pool_key=None):
    if "included in AC" in name:
        return None
    nm = re.sub(r"\s*\((?:level (\d+) version|[^)]*)\)", "", name).strip()
    lvl = re.search(r"level (\d+) version", name)
    sid = re.sub(r"[^a-z0-9]+", "_", nm.lower().replace("’", "'")).strip("_")
    if sid not in known:
        prefixes = [k for k in known if sid.startswith(k + "_")]
        sid = max(prefixes, key=len) if prefixes else sid
    if sid not in known:
        report["spell_unknown"][sid] += 1
        return None
    e = {"id": sid}
    if uses is None:
        e["at_will"] = True
    else:
        pid = f'{m["id"]}:{pool_key or sid}_uses'
        if pid not in pools:
            pools[pid] = uses
        e["resource_pool_id"] = pid
    if lvl:
        e["slot_level"] = int(lvl.group(1))
    return e


def sync_spells(m, srd, block, known, report):
    text = srd["spellcasting"]
    extra = []
    for sec in ("Bonus Actions", "Reactions"):
        for name, body in entries(section(block, sec)):
            u = re.search(r"\((\d+)/Day\)", name)
            c = re.search(r"casts (.+?)(?:,? using| in response|\.)", body)
            if c and "Spellcasting" in body:
                names = [x.strip() for x in re.split(r",? or |, ", c.group(1)) if x.strip()]
                extra.append((slug(name), int(u.group(1)) if u else None, names))
    if not text and not extra:
        return
    if m.get("spells"):
        report["spells_kept_existing"].append(m["id"])
        return
    pools = {}
    spells = []
    if text:
        dc = re.search(r"spell save DC (\d+)", text)
        hit = re.search(r"([+\-]\d+) to hit with spell attacks", text)
        abil = re.search(r"using (\w+) as the spellcasting ability", text)
        if dc:
            m["spell_save_dc"] = int(dc.group(1))
        if hit:
            m["spell_attack_bonus"] = int(hit.group(1))
        if abil:
            m["spellcasting_ability"] = abil.group(1)[:3].upper()
        parts = SPELL_SPLIT.split(text)
        for i in range(1, len(parts) - 1, 2):
            tag, lst = parts[i], parts[i + 1]
            uses = None if tag == "At Will" else int(tag.split("/")[0])
            for name in re.split(r",\s*(?![^()]*\))", lst):
                name = name.strip().rstrip(".")
                if name:
                    e = spell_entry(m, name, known, pools, uses, report)
                    if e:
                        spells.append(e)
    for key, uses, names in extra:
        for name in names:
            e = spell_entry(m, name, known, pools, uses, report, pool_key=key)
            if e and not any(s["id"] == e["id"] for s in spells):
                spells.append(e)
    if spells:
        m["spells"] = spells
        res = m.setdefault("action_resources", [])
        for pid, cap in pools.items():
            fid = pid.replace("_uses", "")
            if not any(r.get("id") == fid for r in res):
                res.append({"id": fid, "name": fid.split(":")[1].replace("_", " ").title(), "resource_pool": {"id": pid, "capacity_formula": cap, "initial_quantity": cap, "recovery": {"long_rest_completed": {"mode": "restore_to_capacity"}}}})
        if not res:
            del m["action_resources"]
        report["spellcasters_set"] += 1


def main():
    text = open(sys.argv[1], encoding="utf-8").read()
    bl = {k.lower().replace("’", "'"): v for k, v in blocks(text).items()}
    data = json.load(open(PATH, encoding="utf-8"))
    known = spell_ids()
    report = {"matched": 0, "unmatched": [], "attack_unmatched": [], "multiattack_set": 0, "multiattack_skipped": [], "spellcasters_set": 0, "spells_kept_existing": [], "spell_unknown": Counter(), "pack_tactics": 0, "saves_unparsed": [], "save_profs": 0, "bonus_ordinary": 0, "skills": 0, "redirects": 0}
    for m in data:
        if not isinstance(m, dict):
            continue
        block = bl.get(m["name"].lower().replace("’", "'"))
        if not block:
            report["unmatched"].append(m["id"])
            continue
        srd = parse(m["name"], block)
        report["matched"] += 1
        if srd["creature_type"]:
            m["creature_type"] = srd["creature_type"]
        if srd["pb"]:
            m["proficiency_bonus"] = srd["pb"]
        sync_attacks(m, srd, report)
        sync_multiattack(m, srd, report)
        if any(norm(t) == "pack tactic" for t in srd["traits"]):
            m["pack_tactics"] = True
            report["pack_tactics"] += 1
        sync_spells(m, srd, block, known, report)
        if srd["saves"] is None:
            report["saves_unparsed"].append(m["id"])
        else:
            prof = {ab: save for ab, (mod, save) in srd["saves"].items() if save != mod}
            if prof:
                m["saving_throw_bonuses"] = prof
                report["save_profs"] += 1
            else:
                m.pop("saving_throw_bonuses", None)
        if srd["skills"]:
            m["skills"] = srd["skills"]
            report["skills"] += 1
        if srd["redirects"]:
            m["reactions"] = [{"id": slug(r["name"]), "name": r["name"], "redirect_attack": {"ally_sizes": r["ally_sizes"], "range_feet": r["range_feet"]}} for r in srd["redirects"]]
            report["redirects"] += 1
        if srd["bonus_ordinary"]:
            m["bonus_actions"] = [{"id": slug(b["name"]), "name": b["name"], "ordinary": b["ordinary"]} for b in srd["bonus_ordinary"]]
            report["bonus_ordinary"] += 1
    report["spell_unknown"] = dict(report["spell_unknown"])
    print(json.dumps(report, indent=1, ensure_ascii=False))
    if "--write" in sys.argv:
        with open(PATH, "w", encoding="utf-8", newline="\n") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
            f.write("\n")


if __name__ == "__main__":
    main()
