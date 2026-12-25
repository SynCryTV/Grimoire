"""Import verified Forever stats and upgrades. Requires requests and beautifulsoup4."""
import argparse
import json
import re
import time
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

if __package__:
    from .fetch import download, page, save
else:
    from fetch import download, page, save

PROFILES = """
affliction-warlock arcane-mage arms-warrior assassination-rogue balance-druid
beast-mastery-hunter combat-rogue demonology-warlock destruction-warlock
discipline-priest elemental-shaman enhancement-shaman feral-dps-druid
feral-tank-druid fire-mage frost-mage fury-warrior holy-paladin holy-priest
marksmanship-hunter protection-paladin protection-warrior restoration-druid
restoration-shaman retribution-paladin shadow-priest subtlety-rogue survival-hunter
""".split()
IV = "https://www.icy-veins.com/wow-forever/"
METHOD = "https://www.method.gg/wow-forever/class-guides/"
OUT = Path(__file__).resolve().parents[1] / "Forever/Data/Guide.lua"
STAT_NAMES = {
    "Hit Chance": "Hit", "Weapon Dps": "Weapon DPS", "Critical Strike Chance": "Critical Strike",
    "Mp5": "MP5",
}
VALID_STATS = {"Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Spirit",
               "MP5", "Weapon DPS", "Expertise", "Strength", "Agility", "Weapon Damage",
               "Attack Power", "Healing Power", "Armor", "Defense", "Stamina", "Dodge",
               "Avoidance", "Spell Pierce", "Weapon Skill"}
# Method sometimes links a recipe. Resolve it to the Forever spell, or to the
# finished armor kit. Never send a formula to the shopping list.
FORMULAS = {
    274394: 1219580, 274401: 1220624, 249504: 1249059, 11206: 13882, 249514: 1248500,
    274398: 1248640, 16245: 20023, 16252: 20034, 249505: 1249060, 16224: 20015,
    249539: 1248665, 11168: 13689, 11039: 13419, 249502: 1249057,
}
SLOTS = {
    "2H Weapon": "2H Weapon", "1H Weapon": "1H Weapon", "Weapon": "Weapon",
    "Main Hand": "Main Hand", "Off Hand": "Off Hand", "Shield": "Shield",
    "Back": "Back", "Cloak": "Back", "Head": "Head", "Helm": "Head",
    "Chest": "Chest", "Legs": "Legs", "Gloves": "Hands", "Hands": "Hands",
    "Feet": "Feet", "Boots": "Feet", "Wrist": "Wrist", "Wrists": "Wrist",
    "Bracers": "Wrist", "Necklace": "Neck", "Neck": "Neck", "Shoulders": "Shoulders",
    "Other": "Other",
}
LINK = re.compile(r'^https://www\.wowhead\.com/forever/(item|spell)=(\d+)/([^?#/]+)')


def iv_path(p):
    if p.startswith('feral-'):
        return 'feral-druid-melee-dps-and-tank-pve-stat-priority'
    kind = 'ranged-dps'
    if p.startswith(('restoration-', 'holy-', 'discipline-')):
        kind = 'healer'
    elif p.startswith('protection-'):
        kind = 'tank'
    elif p.endswith(('rogue', 'warrior')) or p.startswith(('enhancement-', 'survival-', 'retribution-')):
        kind = 'melee-dps'
    return f'{p}-{kind}-pve-stat-priority'


def fetch(url, cache, offline):
    key = url.removeprefix(IV).removeprefix(METHOD).replace('/', '_') + ".html"
    if offline:
        return page(url, (offline / key).read_bytes())
    time.sleep(.4)
    content = download(url)
    doc = page(url, content)
    if cache:
        cache.mkdir(exist_ok=True, parents=True)
        (cache / key).write_bytes(content)
    return doc


def compact(el):
    return " ".join(el.get_text(" ", strip=True).split())


def priorities(profile, doc, variant=None):
    widgets = doc.select('.stat-priority-widget')
    expected = {"feral-tank-druid": "Mitigation", "feral-dps-druid": "Threat",
                "protection-warrior": "Defensive", "retribution-paladin": "Unsealed Wrath"}
    if profile in expected:
        title = {"threat": "Threat" if profile == "feral-tank-druid" else "Offensive",
                 "shockadin": "Holy Shock"}.get(variant, expected[profile])
        widgets = [w for w in widgets if title in compact(w.find_previous(["h2", "h3"]))]
    if len(widgets) != 1:
        raise ValueError(f"{profile}: review stat variants")
    result = {"stats": []}
    for node in widgets[0].select(".stat-name"):
        label = compact(node)
        stat = label.split("(")[0].strip()
        key = STAT_NAMES.get(stat, stat)
        if key not in VALID_STATS:
            raise ValueError(f"{profile}: unknown stat {key}")
        result["stats"].append(key)
        nums = re.findall(r"\d+(?:\.\d+)?", label)
        if key == "Hit":
            cap = int(nums[0]) if nums else None
            if not cap:
                # A few priority widgets only specify their raid target in prose.
                for paragraph in doc.select("p"):
                    text = compact(paragraph).lower()
                    if "hit" in text and ("boss" in text or profile == "enhancement-shaman"):
                        m = re.search(r"\b(17|8)%(?: total)? hit|hit exactly (8)%", text)
                        if m:
                            cap = int(m[1] or m[2])
                            break
            if cap not in (8, 17):
                raise ValueError(f"{profile}: verify target for raid abilities")
            ranged = profile in ("beast-mastery-hunter", "marksmanship-hunter")
            result.update(hitCap=cap, hitType="spell" if cap == 17 else "ranged" if ranged else "melee")
        elif key in ("Defense", "Expertise") and len(nums) == 1:
            result[key.lower() + "Cap"] = float(nums[0])
    if len(result["stats"]) < 4 or len(set(result["stats"])) != len(result["stats"]):
        raise ValueError(profile + ": incomplete or duplicate stat priority")
    return result


def consumable_type(slug):
    for category in ("Flask", "Elixir", "Potion"):
        if category.lower() in slug:
            return category
    if re.search(r"oil|poison|sharpening|weightstone|imbue", slug):
        return "Weapon Buff"
    if re.search(r"salmon|linguine|tea|chili|feast|rumsey|steak|smoothie|soup|stew|sausage|lobster|hachee|scorpok|omelette|chowder|pamplona|squid|bruscitti", slug):
        return "Food"
    return "Other"


def enchant(slot, link):
    kind, number, slug = link.groups()
    number = int(number)
    if slug.startswith("formula-"):
        kind, number = "spell", FORMULAS[number]
        slug = slug.removeprefix("formula-")
    if slug.startswith("pattern-"):
        if number != 252942:
            raise ValueError("Unresolved armor kit pattern")
        kind, number = "item", 252488
        slug = slug.removeprefix("pattern-")
    # Some tables shift by one slot. Use the actual target of a spell.
    for prefix, target in (("cloak", "Back"), ("gloves", "Hands"), ("chest", "Chest"),
                           ("bracer", "Wrist"), ("necklace", "Neck"), ("boots", "Feet"),
                           ("shield", "Shield"), ("2h-weapon", "2H Weapon")):
        if slug.startswith("enchant-" + prefix + "-"):
            slot = target
    if slug.startswith('arcanum-') and slot not in ("Head", "Legs"):
        slot = "Legs" if slot == "Hands" and number == 18329 else None
    if not slot:
        raise ValueError("Invalid enchant slot " + slug)
    return {"slot": slot, "id": number, "name": fallback(slug), "kind": kind}


def fallback(slug):
    return re.sub(r"\s+", " ", slug.replace("offhand", "off-hand").replace("-", " ")).strip().title()


def upgrades(doc, variant=None):
    enchants, consumables, seen = [], [], set()
    for table in doc.select("table"):
        if compact(table.find_previous("h2")) != "Enchants":
            continue
        for row in table.select("tr")[1:]:
            cells = row.select("td")
            if len(cells) < 2:
                continue
            slot = SLOTS[compact(cells[0]).replace("-", " ").title()]
            for a in cells[2 if variant == "shockadin" else 1].select("a[href]"):
                link = LINK.match(a["href"])
                if link:
                    record = enchant(slot, link)
                    # Method's beta warlock tables still reference ZG and Naxx.
                    # Use the Phase 1 helm enchant confirmed by Icy Veins' three
                    # /wow-forever/*-warlock-ranged-dps-pve-gear-best-in-slot guides.
                    if record["id"] == 23545:
                        continue
                    if record["id"] == 19788:
                        record = dict(id=18330, slot="Head", name="Arcanum of Focus", kind="item")
                    if record not in enchants:
                        enchants.append(record)
                    break
    for a in doc.select('a[href*="/forever/item="]'):
        h = a.find_previous("h2")
        if not h or compact(h) != "Consumables":
            continue
        cell = a.find_parent("td")
        if cell and cell.find_previous_sibling("td") and cell.find_previous_sibling("td").find_previous_sibling("td"):
            continue
        link = LINK.match(a["href"])
        if not link:
            continue
        _, number, slug = link.groups()
        if number in seen or slug.startswith(("recipe-", "formula-", "manual-crowd-pummeler")):
            continue
        seen.add(number)
        consumables.append({"slot": consumable_type(slug), "id": int(number),
                            "name": fallback(slug), "kind": "item"})
    slots = {e["slot"] for e in enchants}
    if len(slots) != len(enchants):
        raise ValueError(f"Ambiguous enchant slot in {doc.title.text}")
    armor = {"Head", "Neck", "Back", "Chest", "Wrist", "Hands", "Legs", "Feet"}
    weapons = {"Weapon", "1H Weapon", "2H Weapon", "Main Hand"}
    supplies = {"Flask", "Elixir", "Food", "Potion"}
    if not armor <= slots or not weapons & slots or not supplies.issubset(c["slot"] for c in consumables):
        raise ValueError(f"Incomplete upgrades in {doc.title.text}: {len(enchants)}, {len(consumables)}")
    return enchants, consumables


def lua(x):
    if isinstance(x, list):
        return "{" + ", ".join(map(lua, x)) + "}"
    if isinstance(x, dict):
        return "{" + ", ".join(k + " = " + lua(v) for k, v in x.items()) + "}"
    return json.dumps(x, ensure_ascii=False)


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--cache", type=Path, help="Save a fresh HTML snapshot for regression tests")
    mode.add_argument("--offline", type=Path, help="Read a complete snapshot without network access")
    parser.add_argument("--output", type=Path, default=OUT)
    parser.add_argument("--check", action="store_true")
    options = parser.parse_args()
    pages = {p: (IV + iv_path(p), METHOD + p + "/enchants-and-consumables") for p in PROFILES}
    if len(pages) != 28:
        raise ValueError("Incomplete Forever profile coverage")
    balanced = METHOD + "protection-warrior/bis-gear-and-stats"
    urls = sorted({url for pair in pages.values() for url in pair} | {balanced})
    with ThreadPoolExecutor(4) as pool:
        docs = dict(zip(urls, pool.map(lambda url: fetch(url, options.cache, options.offline), urls)))
    lines = ["-- Generated by tools/guide.py from Icy Veins and Method Forever guides.",
             "local _, G = ...", "G.FGuide = {"]
    variants = {"feral-tank-druid": ("threat",), "protection-warrior": ("threat", "mitigation"),
                "retribution-paladin": ("shockadin",)}
    overrides = []
    for profile, (stats, upgrade) in pages.items():
        data = priorities(profile, docs[stats])
        if profile == "protection-warrior":
            # The Icy Veins warrior stat page splits offense and mitigation.
            # For balanced gear use Method's balanced profile instead.
            ordered = [compact(v) for v in docs[balanced].select("ol li")][:5]
            if [x.split()[0] for x in ordered] != ["Stamina", "Reduced", "Hit", "Defense", "Armor"]:
                raise ValueError("Check Method's balanced Protection Warrior priority")
            data.update(stats=["Stamina", "Expertise", "Hit", "Defense", "Armor"],
                        expertiseCap=6.5, defenseCap=440, hitCap=8, hitType="melee")
            if not all(x in line for x, line in zip(["6.5%", "8%", "440"], ordered[1:4])):
                raise ValueError("Revalidate Protection Warrior targets")
            stats = balanced
        data["enchants"], data["consumables"] = upgrades(docs[upgrade])
        data.update(url=stats, upgradesUrl=upgrade)
        lines.append('    ["' + profile + '"] = {')
        for k, v in data.items():
            lines.append("        " + k + " = " + lua(v) + ",")
        lines.append("    },")
        print(profile, len(data["stats"]), len(data["enchants"]), len(data["consumables"]))
        for variant in variants.get(profile, ()):
            path = pages[profile][0]
            override = priorities(profile, docs[path], variant)
            override["url"] = path
            if variant == "shockadin":
                override["enchants"] = upgrades(docs[upgrade], variant)[0]
            overrides.append(f'variant("{profile}", "{variant}", {lua(override)})')
    lines.append("}")
    lines.extend(["G.FGuideVariants = {}", "local function variant(key, name, data)",
                  "    local base = G.FGuide[key]",
                  "    data.upgradesUrl = base.upgradesUrl",
                  "    data.consumables = base.consumables",
                  "    data.enchants = data.enchants or base.enchants",
                  "    G.FGuideVariants[key] = G.FGuideVariants[key] or {}",
                  "    G.FGuideVariants[key][name] = data", "end", *overrides])
    output = "\n".join(lines) + "\n"
    save(options.output, output, options.check)


if __name__ == "__main__":
    main()
