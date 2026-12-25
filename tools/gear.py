"""Import verified WoW Forever PvE gear IDs and short source labels.

Run with Python 3, requests and beautifulsoup4: python tools/gear.py
Use --offline DIR with previously fetched <guide-key>.html for regression tests.
No Retail fallback. Publish only after all profiles and all three lists pass.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import NamedTemporaryFile
import json
import re

import requests
from bs4 import BeautifulSoup


TARGET = Path(__file__).resolve().parents[1] / "Forever" / "Data" / "Gear.lua"
GUIDE = "https://www.icy-veins.com/wow-forever/{}-{}-pve-gear-best-in-slot"
ROLES = {
    "ranged-dps": "affliction-warlock arcane-mage balance-druid beast-mastery-hunter "
                  "demonology-warlock destruction-warlock elemental-shaman fire-mage "
                  "frost-mage marksmanship-hunter shadow-priest",
    "melee-dps": "arms-warrior assassination-rogue combat-rogue enhancement-shaman "
                 "fury-warrior retribution-paladin subtlety-rogue survival-hunter",
    "tank": "protection-paladin protection-warrior",
    "healer": "discipline-priest holy-paladin holy-priest restoration-druid restoration-shaman",
    "melee-dps-and-tank": "feral-druid",
}
URLS = {key: GUIDE.format(key, role) for role, keys in ROLES.items() for key in keys.split()}

# Match the explicit role toggles and list labels. Their order differs between pages.
MODES = {
    "feral-druid": {
        "cat": ("feral-dps-druid", None),
        "mitigation": ("feral-tank-druid", None),
        "threat": ("feral-tank-druid", "threat"),
    },
    "protection-warrior": {
        "balanced": ("protection-warrior", None),
        "mitigation": ("protection-warrior", "mitigation"),
        "threat": ("protection-warrior", "threat"),
    },
    "survival-hunter": {
        "weaving": ("survival-hunter", None),
        "melee": ("survival-hunter", "melee"),
    },
    "retribution-paladin": {
        "unseal": ("retribution-paladin", None),
        "shockadin": ("retribution-paladin", "shockadin"),
    },
}
LISTS = {"Affordable Pre-Raid Best in Slot": "budget",
         "Complete Pre-Raid Best in Slot": "pre", "Full Raid Best in Slot": "raid"}
SLOTS = {
    "Helm": "head", "Neck": "neck", "Shoulders": "shoulder", "Cloak": "back", "Chest": "chest",
    "Bracers": "wrist", "Hands": "hands", "Waist": "waist", "Legs": "legs", "Feet": "feet",
    "Main Hand": "mainhand", "Off Hand": "offhand", "Ranged": "ranged", "Relic": "ranged",
    "Libram": "ranged", "Ring": "ring", "Trinket": "trinket",
}
ORDER = ("head neck shoulder back chest wrist hands waist legs feet ring1 ring2 "
         "mainhand offhand ranged trinket1 trinket2").split()
# The source is in the slot details rather than the summary grid for these quests.
QUESTS = {
    15411: "In Dreams", 18421: "The Treasure of the Shen'dralar",
    22150: "Falrin's Vendetta", 279910: "Mapping the Way Forward",
}

# Retain names for bosses/quests. Supply translated locations and crafting labels
# independently so search and grouping can still use the stable English key.
GERMAN = {
    "Stratholme - Living": "Stratholme (Lebende)", "Stratholme - Undead": "Stratholme (Untote)",
    "Dire Maul North": "Düsterbruch Nord", "Dire Maul East": "Düsterbruch Ost",
    "Dire Maul West": "Düsterbruch West", "Dire Maul": "Düsterbruch",
    "Blackrock Depths": "Schwarzfelstiefen", "Upper Blackrock Spire": "Obere Schwarzfelsspitze",
    "Blackmaw Hold": "Schwarzschlundfeste", "Alcaz Prison": "Alcaz-Gefängnis",
    "Sunken Temple": "Versunkener Tempel", "Shaper's Terrace": "Terrasse des Formers",
    "Hyjal Summit": "Hyjalgipfel", "Barrow Deeps": "Tiefengrabhügel",
    "Onyxia's Lair": "Onyxias Hort", "T0.5 Upgrade": "T0,5-Aufwertung",
    "T0.5 quests": "T0,5-Questreihe", "T0.5": "T0,5",
    "Blacksmithing": "Schmiedekunst", "Leatherworking": "Lederverarbeitung",
    "Enchanting": "Verzauberkunst", "Tailoring": "Schneiderei", "Auction House": "Auktionshaus",
    "World drop": "Weltbeute", "BoE Drop": "BoE-Beute", "Trash Drop": "Gegner",
    "Last three bosses": "Letzte drei Bosse", "multiple bosses": "mehrere Bosse",
    "Quest chain": "Questreihe", "Questline": "Questreihe", "Tarnished Undermine Real": "Reals",
    "Alterac Valley": "Alteractal", "Arathi Basin": "Arathibecken", "Warsong Gulch": "Kriegshymnenschlucht",
    "Revered": "Respektvoll", "Honored": "Wohlwollend", "Exalted": "Ehrfürchtig",
    "Vendor": "Händler", "Legendary": "Legendär", " or ": " oder ", " and ": " und ",
}


def text(tag):
    return " ".join(tag.stripped_strings).strip() if tag else ""


def location(node, item_id):
    label = text(node)
    if not label and item_id in QUESTS:
        return "Quest · " + QUESTS[item_id]
    if "Pix Xizzix" in label:
        count = re.search(r"\b(\d+)x?\b", label)
        return "Pix Xizzix · " + (f"{count[1]} " if count else "") + "Reals"
    if re.fullmatch(r"(?:Reward from the )?T(?:ier )?0\.5 Quest(?:line| Chain|s)|Dungeon Set 2", label):
        return "T0.5 quests"
    if "Valdrus Blackthorne" in label or label == "The Wild King":
        return "Hyjal Summit · The Wild King"
    if label == "DM North Tribute":
        return "Dire Maul North · Tribute"
    label = re.sub(r"^Crafted (by|with|through) ", "", label)
    label = label.replace("Sold by ", "Vendor · ").replace("World Drop", "World drop")
    label = label.replace("Final three bosses", "Last three bosses")
    if " in " in label and not label.startswith("Turn in "):
        boss, place = label.rsplit(" in ", 1)
        return f"{place} · {boss}"
    return label


def extract(group):
    items = {}
    for entry in group.select(".bis_items_grid > .bis_item"):
        # The same grid also embeds enchant items, currency IDs and NPCs.
        # Only the immediate child link names the actual piece of gear.
        slot = text(entry.select_one(".bis_item_slot"))
        link = entry.find("a", recursive=False)
        if not link and slot in ("Shirt", "Tabard", "Off Hand"):
            continue
        key = SLOTS[slot]
        if key in ("ring", "trinket"):
            key += "2" if key + "1" in items else "1"
        match = re.fullmatch(r"wowf/item/([1-9]\d*)(?:\?bonus=(\d+))?",
                             link.get("data-iv-tooltip", "") if link else "")
        if not match or key in items or not text(link):
            raise ValueError(f"Bad or duplicate Forever gear entry: {slot}")
        item_id = int(match[1])
        source = location(entry.select_one(".bis_item_drop"), item_id)
        if not source:
            raise ValueError(f"Missing source for item {item_id}")
        row = dict(slot=key, id=item_id, name=text(link), source=source)
        if match[2]:
            row["bonus"] = int(match[2])
        de = source
        for english, translation in GERMAN.items():
            de = de.replace(english, translation)
        if de != source:
            row["sourceDE"] = de
        items[key] = row
    missing = set(ORDER) - {"offhand"} - items.keys()
    if missing:
        raise ValueError(f"Missing slots: {sorted(missing)}")
    return [items[key] for key in ORDER if key in items]


def parse(key, html):
    doc = BeautifulSoup(html, "html.parser")
    result = {}
    modes = MODES.get(key, {None: (key, None)})
    for group in doc.select('.image_block_content[id^="bis_"]'):
        if not group.select_one(".bis_items_grid"):
            continue
        heading = text(group.find(["h3", "h4"]))
        stage = LISTS[heading]
        wrap = group.find_parent(class_=re.compile(r"^rotation_line_\w+_on$"))
        mode = next((name for name in modes if wrap and f"rotation_line_{name}_on" in wrap["class"]), None)
        target = result.setdefault(modes[mode], {})
        if stage in target:
            raise ValueError(f"Unexpected duplicate stage: {heading}")
        target[stage] = extract(group)
    if set(result) != set(modes.values()) or any(set(rows) != set(LISTS.values()) for rows in result.values()):
        raise ValueError(f"Incomplete lists or missing modes for {key}")
    return result


def lua(value, indent=0):
    if isinstance(value, dict):
        pairs = ((f"[{lua(k)}]" if "-" in k else k, v) for k, v in value.items())
        if "id" in value:
            return "{" + ", ".join(f"{k}={lua(v)}" for k, v in pairs) + "}"
        lines = [f"{k} = {lua(v, indent + 1)}," for k, v in pairs]
    elif isinstance(value, list):
        lines = [lua(v, indent + 1) + "," for v in value]
    else:
        return json.dumps(value, ensure_ascii=False)
    pad = "  " * indent
    return "{\n" + "\n".join(pad + "  " + line for line in lines) + "\n" + pad + "}"


def generate(offline=None):
    def fetch(key):
        if offline:
            return (offline / f"{key}.html").read_bytes()
        page = requests.get(URLS[key], headers={"User-Agent": "Grimoire-Scraper/4"}, timeout=20)
        page.raise_for_status()
        if page.url.rstrip("/") != URLS[key]:
            raise ValueError(f"{key}: unexpected redirect to {page.url}")
        return page.content

    defaults, variants, urls = {}, {}, {}
    with ThreadPoolExecutor(max_workers=3) as pool:
        for key, html in zip(URLS, pool.map(fetch, URLS)):
            try:
                tables = parse(key, html)
            except Exception as error:
                raise ValueError(f"{key}: {error}") from error
            for (profile, mode), stages in tables.items():
                urls[profile] = URLS[key]
                if mode:
                    variants.setdefault(profile, {})[mode] = stages
                else:
                    defaults[profile] = stages
    if len(defaults) != 28 or not variants.keys() <= defaults.keys():
        raise ValueError("Incomplete Forever profile coverage")
    return ("-- Generated by tools/gear.py from Icy Veins WoW Forever PvE guides.\n"
            "local _, G = ...\n"
            f"G.FGearUrls = {lua(urls)}\n"
            f"G.FGear = {lua(defaults)}\n"
            f"G.FGearVariants = {lua(variants)}\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", type=Path)
    parser.add_argument("--check", action="store_true", help="Validate against the committed data without writing.")
    args = parser.parse_args()
    output = generate(args.offline)
    if args.check:
        if TARGET.read_text(encoding="utf-8") != output:
            raise SystemExit("Forever recommendations have changed")
    else:
        with NamedTemporaryFile(dir=TARGET.parent, delete=False) as handle:
            path = Path(handle.name)
            handle.write(output.encode("utf-8"))
        try:
            path.replace(TARGET)
        finally:
            path.unlink(missing_ok=True)
    print(f"WoW Forever: 28 roles, 5 alternate builds, {output.count('{slot=')} recommendations")
