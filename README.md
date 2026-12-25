# Grimoire Forever

The **forever** branch builds the WoW Forever 1.60.1 edition. The [Retail project](https://github.com/SynCryTV/Grimoire/tree/main) and its automatic releases stay on main.

## Get started

On [CurseForge](https://www.curseforge.com/wow/addons/grimoire/files), choose WoW Forever and allow Beta files. For manual installation, extract the package into `_forever_/Interface/AddOns`. Check for `GrimoireForever/GrimoireForever.toc`. The branch also contains unreferenced files from Retail, so use the packaged ZIP.

Type **/grimforever** or **/grim** to open the book, then choose a role. Your character saves a role for each talent group. The German or English interface follows your client.

- The **Guide** displays stat priorities, level 60 targets where documented, and gear progress.
- **BiS** and **Trinkets** offer budget, pre-raid and raid recommendations. Click a trinket to set a personal S+ mark.
- **Sets** tracks T0 drops, faction turn-ins for the four T0.5 stages, T1 tokens, quests, crafted variants and set bonuses. Click a piece for details.
- **Prep** shows enchants, consumables and carried quantities. Open the Auction House and click a suggested item to search.
- **Raids** links the three current raids to your gear. Use the dungeon planner for missing pieces and active token objectives.
- **Options** includes themes, scale, transparency and loot messages.

[Beta notes](Forever/CHANGELOG.md) cover the current scope and limitations. The addon requires no libraries or external addons.

## Data and verification

Run the following commands at the repository root with Python 3.11+ and the development tools `requests`, `beautifulsoup4` and `lupa==2.8`. Network access is only needed during source refresh.

```sh
python tools/gear.py --check
python tools/guide.py --check
python tools/sets.py --check
python tools/smoke.py --strict
python tools/beta.py
```

The first three checks validate the packaged data against [Icy Veins](https://www.icy-veins.com/wow-forever/), [Method](https://www.method.gg/wow-forever/class-guides) and [Wowhead](https://www.wowhead.com/forever). Omit `--check` to refresh a table. Review changed sources together before tagging. Smoke tests run the addon in Lua 5.1 using mocked WoW APIs. In-game verification still matters for frame behaviour, loot, quests and locale-specific item names.

The build script includes only the Forever manifest, its Lua modules, artwork, fonts, font licences and beta notes. A matching `forever-vX.Y.Z-beta.N` tag runs package tests and submits a beta exclusively to the Forever branch on CurseForge. No stable GitHub release or Retail upload is created.
