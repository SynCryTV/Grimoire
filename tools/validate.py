"""Check a freshly generated Forever/Data directory offline, independently of the importers."""
import argparse
from pathlib import Path

from lupa.lua51 import LuaError, LuaRuntime, lua_type

CLASSES = {
    "DRUID": "balance feral-dps feral-tank restoration",
    "HUNTER": "beast-mastery marksmanship survival",
    "MAGE": "arcane fire frost",
    "PALADIN": "holy protection retribution",
    "PRIEST": "discipline holy shadow",
    "ROGUE": "assassination combat subtlety",
    "SHAMAN": "elemental enhancement restoration",
    "WARLOCK": "affliction demonology destruction",
    "WARRIOR": "arms fury protection",
}
ROLES = {f"{spec}-{cls.lower()}" for cls, specs in CLASSES.items() for spec in specs.split()}
VARIANTS = {"feral-tank-druid": {"threat"}, "protection-warrior": {"mitigation", "threat"},
            "retribution-paladin": {"shockadin"}}
SLOTS = set("head neck shoulder back chest wrist hands waist legs feet ring1 ring2 mainhand ranged trinket1 trinket2".split())
STATS = set("Hit|Spell Power|Critical Strike|Haste|Intellect|Spirit|MP5|Weapon DPS|Expertise|Strength|Agility|"
            "Weapon Damage|Attack Power|Healing Power|Armor|Defense|Stamina|Dodge|Avoidance|Spell Pierce|Weapon Skill".split("|"))
STEPS = dict(zip("wrist waist hands feet legs shoulder head chest".split(), (1, 2, 2, 3, 3, 3, 4, 4)))
CRAFT = {"shoulder", "hands", "legs", "feet"}
URLS = ("https://www.icy-veins.com/wow-forever/", "https://www.method.gg/wow-forever/")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def parse(source):
    # Guide.lua uses a local helper to inherit variant recommendations. Give each
    # source chunk only a fresh Lua table, no globals, Python objects or libraries.
    require(0 < len(source) < 2_000_000 and not source.startswith(b"\x1b"), "Expected Lua source")
    vm = LuaRuntime(register_eval=False, register_builtins=False, max_memory=16_000_000)
    load = vm.eval("""function(src)
        local chunk = assert(loadstring(src, "@data"))
        local data = {}
        setfenv(chunk, {})
        debug.sethook(function() error("data instruction limit") end, "", 500000)
        chunk(nil, data)
        debug.sethook()
        return data
    end""")
    # Reject cycles, functions, sparse arrays and excessive alias expansion.
    budget = 100000

    def plain(t, depth=0):
        nonlocal budget
        budget -= 1
        require(depth < 12 and budget >= 0, "Invalid data size or nesting")
        if lua_type(t) != "table":
            require(type(t) in (str, int, float), "Expected text or number")
            return t
        out = {k: plain(v, depth + 1) for k, v in t.items()}
        if all(type(k) is str for k in out):
            return out
        require(all(type(k) is int for k in out) and set(out) == set(range(1, len(out) + 1)), "Sparse list")
        return [out[i] for i in range(1, len(out) + 1)]

    return plain(load(source))


def ident(n):
    return type(n) is int and 0 < n < 2**31


def fields(row, *names):
    return all(isinstance(row.get(k), str) and row[k].strip() for k in names)


def profiles(data, name, modes):
    main, variants = data[name], data[name + "Variants"]
    require(main.keys() == ROLES, f"{name}: expected 28 roles, difference {main.keys() ^ ROLES}")
    require({k: set(v) for k, v in variants.items()} == modes, f"{name}: incomplete or unknown variants")
    yield from main.items()
    for role, choices in variants.items():
        for key, entry in choices.items():
            yield f"{role}/{key}", entry


def check_gear(data):
    urls = data["FGearUrls"]
    require(urls.keys() == ROLES and all(v.startswith(URLS) for v in urls.values()), "Missing Forever gear URLs")
    total, ids = 0, set()
    for key, phases in profiles(data, "FGear", {**VARIANTS, "survival-hunter": {"melee"}}):
        require(phases.keys() == {"budget", "pre", "raid"}, f"{key}: incomplete phases")
        for stage, items in phases.items():
            where = f"{key}/{stage}"
            slots = {e["slot"] for e in items}
            require(len(items) == len(slots) and slots - {"offhand"} == SLOTS, f"{where}: wrong gear slots")
            for e in items:
                require(ident(e["id"]) and fields(e, "name", "source") and ident(e.get("bonus", 1)),
                        f"{where}: invalid item in {e['slot']}")
                ids.add(e["id"])
            total += len(items)
    require(len(ids) >= 300, "Suspiciously few distinct gear IDs")
    return total, len(ids)


def check_guides(data):
    armor = set("Head Neck Back Chest Wrist Hands Legs Feet".split())
    weapons = {"Weapon", "1H Weapon", "2H Weapon", "Main Hand"}
    food = {"Food", "Flask", "Potion", "Elixir"}
    for key, g in profiles(data, "FGuide", VARIANTS):
        stats = set(g["stats"])
        require(len(g["stats"]) == len(stats) >= 4 and stats <= STATS, f"{key}: invalid priority")
        require(g["url"].startswith(URLS) and g["upgradesUrl"].startswith(URLS), f"{key}: missing Forever link")
        require(("Hit" in stats) == ("hitCap" in g) == ("hitType" in g), f"{key}: incomplete hit target")
        require(g.get("hitType", "spell") in {"spell", "melee", "ranged"}, f"{key}: invalid hit type")
        for cap, stat, limit in (("hitCap", "Hit", 100), ("expertiseCap", "Expertise", 100), ("defenseCap", "Defense", 600)):
            if cap in g:
                require(stat in stats and 0 < g[cap] <= limit, f"{key}: invalid {cap}")
        enchants, consumables = g["enchants"], g["consumables"]
        for e in enchants + consumables:
            require(ident(e["id"]) and fields(e, "name") and e["kind"] in {"spell", "item"}, f"{key}: bad upgrade")
        slots = {e["slot"] for e in enchants}
        require(len(slots) == len(enchants) and armor <= slots and slots & weapons and
                slots <= armor | weapons | {"Shield", "Off Hand", "Shoulders", "Other"}, f"{key}: incomplete enchants")
        require(food <= {e["slot"] for e in consumables} <= food | {"Weapon Buff", "Other"} and
                all(e["kind"] == "item" for e in consumables) and
                len({e["id"] for e in consumables}) == len(consumables), f"{key}: invalid consumables")


def check_sets(data):
    sets = data["FSets"]
    require(sets.keys() == CLASSES.keys(), "Expected the nine Forever classes")
    shared = {"HUNTER", "MAGE", "ROGUE", "WARLOCK"}
    groups = {"PRIEST": "holy-discipline shadow", "WARRIOR": "arms-fury protection"}
    ids, crafts, handins, tokens = set(), set(), {}, {}
    count = 0
    for cls, tiers in sets.items():
        roles = {"all"} if cls in shared else set(groups.get(cls, CLASSES[cls]).split())
        require(tiers.keys() == {"t0", "t05", "t1"}, f"{cls}: missing set tier")
        bases = {}
        for tier in ("t0", "t05", "t1"):
            expected = {"all"} if tier == "t0" else roles
            entries = tiers[tier]
            require(len(entries) == len(expected) and {s["role"] for s in entries} == expected,
                    f"{cls}/{tier}: incorrect set roles")
            slots = CRAFT | {"head", "chest"} if tier == "t1" else set(STEPS)
            for s in entries:
                count += 1
                where = f"{cls}/{tier}/{s['role']}"
                items, bonuses = s["items"], s["bonuses"]
                require(ident(s["setID"]) and fields(s, "label"), f"{where}: missing set info")
                require(len(items) == len(slots) and {e["slot"] for e in items} == slots, f"{where}: missing pieces")
                require(len({b["spell"] for b in bonuses}) == len(bonuses) and
                        {2, 3, 4, 5} <= {b["count"] for b in bonuses} and
                        all(ident(b["spell"]) and 2 <= b["count"] <= len(items) for b in bonuses),
                        f"{where}: incomplete bonuses")
                for e in items:
                    slot, item = e["slot"], e["id"]
                    label = f"{where}/{slot}"
                    require(ident(item) and item not in ids and fields(e, "name", "source"), f"{label}: invalid item")
                    ids.add(item)
                    if tier != "t1":
                        require(e["step"] == STEPS[slot], f"{label}: wrong upgrade step")
                    if tier == "t0":
                        require(fields(e, "dungeon"), f"{label}: missing dungeon")
                        bases[slot] = item
                    elif tier == "t05":
                        require(e["base"] == bases[slot], f"{label}: wrong T0 item")
                        for faction, excluded in (("questA", "SHAMAN"), ("questH", "PALADIN")):
                            q = e.get(faction)
                            if cls == excluded:
                                require(q is None, f"{label}: invalid faction")
                            else:
                                link = (cls, faction, e["step"])
                                require(ident(q) and handins.setdefault(link, q) == q, f"{label}: wrong {faction}")
                    else:
                        token, q = e["token"], e["quest"]
                        require(ident(token) and ident(q) and fields(e, "questName", "dungeon") and
                                tokens.setdefault(token, (slot, q)) == (slot, q), f"{label}: wrong raid link")
                        require(("craft" in e) == (slot in CRAFT), f"{label}: invalid crafted slot")
                        if slot in CRAFT:
                            require(ident(e["craft"]), f"{label}: invalid craft ID")
                            crafts.add(e["craft"])
    require(count == 45 and len(ids) == 324 and len(crafts - ids) == 72, "Incomplete Forever sets or crafted pieces")
    require(len(set(handins.values())) == 64, "Overlapping upgrade quests")
    require(len(tokens) == len({q for _, q in tokens.values()}) == 18, "Invalid token/quest coverage")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="directory containing Gear.lua, Guide.lua and Sets.lua")
    folder = parser.parse_args().folder
    try:
        for name, check in (("Gear", check_gear), ("Guide", check_guides), ("Sets", check_sets)):
            path = folder / (name + ".lua")
            result = check(parse(path.read_bytes()))
            if name == "Gear":
                print(f"{result[0]} gear entries, {result[1]} distinct item IDs")
    except (OSError, LuaError, ValueError, TypeError, KeyError, AttributeError) as exc:
        raise SystemExit(f"{path}: validation failed: {exc}") from exc
    print("Forever OK: 9 classes, 28 roles, 5 gear and 4 guide variants, 99 lists, 45 sets")


if __name__ == "__main__":
    main()
