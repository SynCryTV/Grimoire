"""Import Forever dungeon sets, upgrade stages, raid tokens and crafted variants.

Run with Python 3, requests and beautifulsoup4. Game data only, no retail fallback.
An incomplete import never replaces the packaged Lua table.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from html import unescape
import json
from pathlib import Path
import re

from bs4 import BeautifulSoup

if __package__:
    from .fetch import TOOLTIPS, download, page, save
else:
    from fetch import TOOLTIPS, download, page, save

OUTPUT = Path(__file__).resolve().parents[1] / "Forever" / "Data" / "Sets.lua"
DUNGEON = "https://www.method.gg/wow-forever/dungeon-tier-sets-and-full-tier-dungeon-set-quest-chain-guide-in-wow-forever"
RAID = "https://www.method.gg/wow-forever/all-wow-forever-tier-one-raid-sets-sources-and-quests"
BOSSES = "https://www.wowhead.com/forever/news/everything-about-tier-1-tokens-in-wow-forever-boss-drops-and-required-dungeons-384297"

SLOTS = {
    "t0": "waist wrist hands feet shoulder head chest legs".split(),
    "t05": "wrist waist hands feet legs shoulder head chest".split(),
    "t1": "head shoulder chest hands legs feet".split(),
}
STEPS = dict(zip(SLOTS["t05"], (1, 2, 2, 3, 3, 3, 4, 4)))
SLOT_LABELS = dict(zip(SLOTS["t05"], "Wrists Waist Gloves Boots Legs Shoulders Helm Chest".split()))
GERMAN = {
    "Upper Blackrock Spire": "Obere Schwarzfelsspitze",
    "Lower Blackrock Spire": "Untere Schwarzfelsspitze",
    "Blackrock Spire": "Schwarzfelsspitze",
    "Stratholme (Main/Living)": "Stratholme (Lebende)",
    "Stratholme (Service/Undead)": "Stratholme (Untote)",
    "Dire Maul: West": "Düsterbruch West", "Dire Maul Tribute": "Düsterbruch Tribut",
    "Shaper's Terrace": "Terrasse des Formers", "Trash": "Gegner",
    "Hyjal Summit": "Hyjalgipfel", "Barrow Deeps": "Tiefengrabhügel",
}
ROLES = {
    "HOLY & DISC": "holy-discipline", "SHADOW": "shadow", "BALANCE": "balance",
    "FERAL (DPS)": "feral-dps", "FERAL (TANK)": "feral-tank", "RESTORATION": "restoration",
    "ARMS & FURY": "arms-fury", "PROTECTION": "protection", "RETRIBUTION": "retribution",
    "HOLY": "holy", "ELEMENTAL": "elemental", "ENHANCEMENT": "enhancement",
}
SET_ROLES = {
    "DRUID": {"balance", "feral-dps", "feral-tank", "restoration"},
    "PALADIN": {"holy", "protection", "retribution"},
    "PRIEST": {"holy-discipline", "shadow"},
    "SHAMAN": {"elemental", "enhancement", "restoration"},
    "WARRIOR": {"arms-fury", "protection"},
}
# Forever hand-in quests differ by faction AND class. Verify every ID against
# the quest's required item names, as several share the same localized title.
UPGRADES = {
    "DRUID":   ((8905, 8926, 8951, 8999), (8913, 8927, 9016, 9007)),
    "HUNTER":  ((8906, 8931, 8952, 9000), (8914, 8938, 9017, 9008)),
    "MAGE":    ((8907, 8932, 8953, 9001), (8915, 8939, 9018, 9014)),
    "PALADIN": ((8908, 8933, 8954, 9002), ()),
    "PRIEST":  ((8909, 8934, 8955, 9003), (8916, 8940, 9019, 9009)),
    "ROGUE":   ((8910, 8935, 8956, 9004), (8917, 8941, 9020, 9010)),
    "SHAMAN":  ((), (8918, 8942, 8957, 9011)),
    "WARLOCK": ((8911, 8936, 8958, 9005), (8919, 8943, 9021, 9012)),
    "WARRIOR": ((8912, 8937, 8959, 9006), (8920, 8944, 9022, 9013)),
}
# Raid quests require a specific token. A single quest ID per slot would
# silently fail for two of the three class groups.
TOKEN_QUEST = {
    279031: 98970, 279032: 98974, 279033: 98969,
    279028: 99004, 279029: 98979, 279030: 98981,
    279024: 99020, 279025: 99025, 279026: 99019,
    279034: 99008, 279035: 99010, 279036: 99015,
    279037: 99033, 279038: 99030, 279039: 99027,
    279040: 99042, 279041: 99039, 279042: 99036,
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def text(node):
    return " ".join(node.stripped_strings).replace("\u00a0", " ").strip()


def localize(entry):
    for field in ("source", "dungeon"):
        value = entry.get(field, "")
        for en, de in GERMAN.items():
            value = value.replace(en, de)
        if value and value != entry[field]:
            entry[field + "DE"] = value


def item(node):
    link = node.select_one("a[href*='/forever/item=']")
    require(link, f"Missing Forever item: {text(node)}")
    return int(re.search(r"/forever/item=(\d+)", link["href"])[1]), text(link).replace(" Of ", " of ").replace(" The ", " the ")


def tables(url):
    return page(url).select("table")


def read_table(table):
    tabs = [text(table.find_previous("a", href="#" + section["id"]))
            for section in table.find_parents(attrs={"role": "tabpanel"})]
    cls = tabs[-1]
    require(cls in UPGRADES, f"Unknown class: {cls}")
    role = ROLES[tabs[0]] if len(tabs) == 2 else "all"
    rows = [r.select("td") for r in table.select("tr")[1:]]
    return cls, role, rows


def tooltip(job):
    kind, ident = job
    result = json.loads(download(f"{TOOLTIPS}{kind}/{ident}"))
    require(result.get("name") and result.get("tooltip"), f"Missing Forever tooltip: {kind} {ident}")
    return job, result["tooltip"]


def raid_routes():
    expected = ("Helm", "Shoulders", "Chest", "Gloves", "Legs", "Boots")
    rows = tables(BOSSES)[0].select("tr")[1:]
    require(len(rows) == 6, "Missing raid routes")
    result = {}
    for slot, title, row in zip(SLOTS["t1"], expected, rows):
        name, boss, quest, dungeon = map(text, row.select("td"))
        require(name == title and boss and quest and dungeon, f"Raid route changed: {slot}")
        # Confirmed in https://www.method.gg/wow-forever/raids/hyjal-summit/tracker-stillwind
        boss = boss.replace("Tracker Chillwind", "Tracker Stillwind").replace(" ,", ",")
        result[slot] = dict(source=boss, dungeon=dungeon, questName=quest)
    return result


def metadata(html, tier, item_ids):
    set_id, name = re.search(r'/item-set=(\d+)[^>]+>([^<]+)<', html).groups()
    # Tooltip groups equivalent item IDs in each slot. For T1 the second
    # ID is the crafted item (not its recipe). T0.5 groups different roles.
    related = re.findall(r'<!--si([\d:]+)--><a[^>]+>(.*?)</a>', html)
    groups = [list(map(int, fragment.split(":"))) for fragment, _ in related]
    require(len(groups) == len(item_ids) == len(set(item_ids)), f"Invalid piece count: {name}")
    matched = [set(row).intersection(item_ids) for row in groups]
    require(all(len(row) == 1 for row in matched) and set.union(*matched) == set(item_ids),
            f"Invalid piece IDs: {name}")
    craft = {}
    if tier == "t05":
        labels = {item_id: title for group, (_, title) in zip(groups, related) for item_id in group}
        for slot, item_id in zip(SLOTS[tier], item_ids):
            require(SLOT_LABELS[slot] in labels[item_id].split(), f"Wrong T0.5 slot: {name} {item_id}")
    if tier == "t1":
        require(all(row[0] in item_ids and len(row) <= 2 for row in groups), f"Invalid raid IDs: {name}")
        craft = {row[0]: row[1] for row in groups if len(row) == 2}
        require(len(craft) == 4, f"Expected four craftable slots: {name}")
    bonuses = [{"count": int(count), "spell": int(spell)}
               for count, spell in re.findall(r'\((\d+)\) Set : <a href="/forever/spell=(\d+)', html)]
    require({b["count"] for b in bonuses} == set(range(2, 6 if tier == "t1" else 7)), f"Missing bonuses: {name}")
    return dict(setID=int(set_id), label=unescape(name), bonuses=bonuses), craft


def import_sets():
    groups = {}
    for tier, url in (("t0", DUNGEON), ("t1", RAID)):
        for t in tables(url):
            if len(t.select("tr")) != len(SLOTS[tier]) + 1 or t.parent.get("role") != "tabpanel":
                continue
            cls, role, rows = read_table(t)
            kind = "t05" if tier == "t0" and "Part 1" in text(rows[0][1]) else tier
            groups.setdefault((cls, kind), []).append((role, rows))
    require(len(groups) == 27 and sum(map(len, groups.values())) == 45, "Incomplete Forever set tables")
    paths = raid_routes()
    quests = set(TOKEN_QUEST.values()) | {q for pair in UPGRADES.values() for faction in pair for q in faction}
    seeds = {item(rows[0][0])[0] for group in groups.values() for _, rows in group}
    jobs = [("item", key) for key in sorted(seeds)] + [("quest", key) for key in sorted(quests)]
    with ThreadPoolExecutor(max_workers=4) as pool:
        tips = dict(pool.map(tooltip, jobs))
    requirements = {q: text(BeautifulSoup(tips["quest", q], "html.parser")).lower() for q in quests}
    output, ids, crafts, tokens = {}, set(), set(), set()
    for cls in UPGRADES:
        roles = [role for role, _ in groups[cls, "t05"]]
        require([role for role, _ in groups[cls, "t0"]] == ["all"]
                and set(roles) == SET_ROLES.get(cls, {"all"}), f"Unexpected set roles: {cls}")
        require(roles == [role for role, _ in groups[cls, "t1"]] and len(roles) == len(set(roles)), f"Mismatched variants: {cls}")
        output[cls] = {}
        bases = {}
        for tier, slots in SLOTS.items():
            output[cls][tier] = []
            for role, rows in groups[cls, tier]:
                pieces = [item(row[0]) for row in rows]
                info, craft = metadata(tips["item", pieces[0][0]], tier, [x[0] for x in pieces])
                info.update(role=role, items=[])
                for slot, row, (ident, name) in zip(slots, rows, pieces):
                    entry = dict(slot=slot, id=ident, name=name)
                    ids.add(ident)
                    if tier == "t0":
                        dungeon = " / ".join(row[1].stripped_strings).replace("Unded", "Undead")
                        boss = text(row[2]).replace("Trash Mobs", "Trash")
                        require(dungeon and boss, f"Missing T0 source: {name}")
                        entry.update(source=f"{boss} · {dungeon}", dungeon=dungeon, step=STEPS[slot])
                        bases[slot] = (ident, name)
                    elif tier == "t05":
                        base, base_name = bases[slot]
                        step = STEPS[slot]
                        require(text(row[1]).startswith(f"Part {step}:"), f"Wrong step: {name}")
                        givers = []
                        for handins, key, npc in zip(UPGRADES[cls], ("questA", "questH"), ("Deliana", "Mokvar")):
                            if handins:
                                quest = handins[step - 1]
                                require(base_name.lower() in requirements[quest] and npc.lower() in requirements[quest],
                                        f"Wrong T0.5 quest {quest}: {base_name}")
                                entry[key] = quest
                                givers.append(npc)
                        entry.update(base=base, step=step, source=" / ".join(givers))
                    else:
                        token, token_name = item(row[1])
                        tokens.add(token)
                        quest = TOKEN_QUEST[token]
                        route = paths[slot]
                        require(token_name.lower() in requirements[quest] and route["questName"].lower() in requirements[quest],
                                f"Wrong T1 quest {quest}: {token_name}")
                        entry.update(token=token, quest=quest, **route)
                        if ident in craft:
                            require(slot in ("shoulder", "hands", "legs", "feet"), f"Invalid crafted slot: {slot}")
                            entry["craft"] = craft[ident]
                            crafts.add(craft[ident])
                    localize(entry)
                    info["items"].append(entry)
                if tier == "t0":
                    info["items"].sort(key=lambda entry: SLOTS["t05"].index(entry["slot"]))
                output[cls][tier].append(info)
    require(len(ids) == 324 and len(crafts) == 72 and tokens == set(TOKEN_QUEST), "Incomplete or duplicate items")
    return output


def lua(value, depth=0):
    if isinstance(value, dict):
        fields = [f"{k}={lua(v, depth+1)}" for k, v in value.items()]
    elif isinstance(value, list):
        fields = [lua(v, depth+1) for v in value]
    else:
        return json.dumps(value, ensure_ascii=False)
    if depth >= 5:
        return "{" + ", ".join(fields) + "}"
    indent = "    " * depth
    return "{\n" + "".join(indent + "    " + v + ",\n" for v in fields) + indent + "}"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="Compare live sources to packaged data without writing.")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    options = parser.parse_args()
    data = import_sets()
    content = "-- Generated by tools/sets.py from Method and Wowhead Forever.\nlocal _, G = ...\nG.FSets = " + lua(data) + "\n"
    save(options.output, content, options.check)
    print("Validated 9 classes, 45 set profiles, 324 pieces, 72 crafted variants, 18 token quests, 64 dungeon turn-ins.")


if __name__ == "__main__":
    main()
