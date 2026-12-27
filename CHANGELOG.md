# Änderungsverlauf

## 6.0.2

- Updated Mythic+ gear.
- Updated Mythic+ stat targets.
- Updated Omnium Folio.
- Updated raid stat targets.

## 6.0.1

- Updated Mythic+ gear.
- Updated Mythic+ stat targets.
- Updated raid stat targets.

## 6.0.0

### Grimoire V6

Open `/grim` to explore the redesigned book. Your gear lists, stat targets, shopping tools and combat alerts now share one interface.

### Combat alerts

- Track Bloodlust, Heroism and similar haste buffs on your character. Bloodlust alerts start enabled. Turn on Power Infusion separately in **Alerts**.
- Click **Test** outside combat and drag the preview to position it. **Stop** ends the preview and its sound.
- Show a draining crest, countdown, progress bar or a combination. Adjust effects, size (60–180%) and transparency (0–90%) separately for each alert.
- Mix Horde and Alliance artwork and calls on either faction. Choose an audio channel, use a custom OGG or MP3, or mute either alert. The help icon explains how to change sounds.
- The Power Infusion preview plays the full call. In combat, the built-in calls use a shorter version lasting up to five seconds.

**Moving from GrimoirePulse?** Disable GrimoirePulse in the AddOns menu and type `/reload`. While Pulse handles an alert, Grimoire only offers its preview.

### Gear and trinkets

- Equipped recommendations now show a check mark and the tooltip for your actual item, including upgrades, sockets and enchants. This also covers returning Mythic+ items whose base version has a much lower item level.
- Grimoire checks both ring and trinket slots, handles swapped weapons and refreshes the tooltip when you change equipment.
- Compare gear alternatives on separate rows. Expand alert options or trinket filters only when you need them, and find trinkets by name or item ID.

### Upgrades and the Auction House

- See how many recommended enchants, gems and consumables you have in your bags at the listed rank. Bank items are excluded. Toggle **Show bag counts** in **Settings** to change both windows.
- The book and Auction House now share favorite indicators and report when only some items could be added.
- Auction House search notices appear below the panel so the last recommendation stays visible.

### Appearance and navigation

- Grimoire follows your character's faction by default. Click a preview in **Settings** to use Horde, Alliance or Neutral across characters.
- Adjust window size (75–140%) and transparency (0–75%) independently of alerts. The book fits smaller screens without changing your preferred zoom.
- Navigate with labeled tabs, clearer fonts and matching artwork across the book, Auction House and group reminders.
- Scroll smoothly with the mouse wheel or drag the gold slider. Tabs and class selectors stay in view. The Guide remembers collapsed sections.
- Stat targets now show your current rating, the target and the exact difference side by side.

## 5.5.5

### Gear and stat targets

- Refreshed Mythic+ gear recommendations and stat targets for Mythic+ and raids.
- Omnium Folio now shows all seven runes for every spec. Frost Death Knights can see the alternative directly below rune 4. Hover anywhere on a row for details.
- BiS drop alerts follow your active spec while you browse other specs. Fixed weapon placements for Frost Death Knights and Fury Warriors and added the missing one-handed weapon for Brewmaster Monks.
- Grimoire now detects your active Hero Talent more reliably and shows when both trees share a stat priority.

### Auction House and interface

- The Guide and Auction House now use the same enchant, gem and consumable recommendations. When KeystoneLoot has no gems listed, both views show Wowhead's picks.
- Auctionator shopping lists are now separate for each class, spec and category.
- Fixed English stat ranks in item tooltips, improved Group Finder translations and fixed minimap button dragging.
- Improved handling of restricted combat values and cooldowns in WoW Retail 12.1.7.

## 5.4.6

- Lua-Fehler in der KeystoneLoot-BiS-Ansicht behoben: Die Slot-Erkennung verwendet jetzt C_Item.GetItemInfoInstant statt der entfernten globalen Funktion.

## 5.4.1

- Fehler beim Öffnen von Werteziele in Mythic+- und anderen geschützten Kampfkontexten behoben. Geschützte WoW-Kampfwerte werden jetzt sicher erkannt; statt eines Lua-Fehlers erscheint ein Hinweis, bis die Live-Werte wieder lesbar sind.

## 5.3.7

- Im Handelsfenster zeigt KeystoneLoot nun sowohl das Datum des letzten Grimoire-Imports als auch den Zeitstempel der KeystoneLoot-API an. Damit ist klar erkennbar, dass tägliche Scraper-Läufe die AH-Daten aktualisieren, auch wenn die Quelle selbst keine neueren Empfehlungen veröffentlicht hat.

## 5.3.6

- Die Handelsfenster-Ansicht übernimmt beim Öffnen jetzt ebenfalls die Klasse und aktive Spezialisierung des eingeloggten Charakters. So bleiben mehrere parallel laufende WoW-Clients auch dort unabhängig und der Hero-Talent-Abgleich wird aktualisiert.

## 5.3.4

- Beim Öffnen übernimmt Grimoire jetzt stets die Klasse und aktive Spezialisierung des aktuell eingeloggten Charakters. Dadurch bleiben parallele WoW-Clients voneinander unabhängig und die aktive Hero-Spezialisierung wird korrekt gewählt.

## 5.3.1

- Klassischen, frei verschiebbaren Minimap-Button zum Öffnen und Schließen von Grimoire ergänzt. Er ist standardmäßig aktiv und kann in den Einstellungen deaktiviert werden.
- Werteprioritäten und Raid-Werteziele mit dem aktuellen Scraper-Lauf für alle unterstützten Klassen und Spezialisierungen aktualisiert.

## 5.2.55

- Werteziele mit Zielwert 0 werden bei einem eigenen Wert über 0 nun einheitlich blau als überschritten markiert.

## 5.2.53

- Klickbereich des Grimoire-Icons im Charakterfenster durch eine separate, 44×44 große Klickfläche über dem Blizzard-Header ersetzt. Das gesamte Icon inklusive Schimmer reagiert nun zuverlässig.

## 5.2.52

- Bei Werteziele mit Zielwert 0 zeigt der Balken jetzt weiterhin den eigenen aktuellen Wert; die 0-Zielmarke bleibt links sichtbar.

## 5.2.51

- Klickfläche des Grimoire-Buttons im Charakterfenster gezielt nach oben vergrößert, damit auch der zuvor schwer erreichbare obere Iconbereich reagiert.

## 5.2.50

- Erweiterte Klickfläche auf den Grimoire-Button im Charakterfenster begrenzt; der bereits funktionierende Auktionshaus-Button behält seine normale Klickfläche.

## 5.2.49

- Klickfläche der Grimoire-Icons auf die gesamte sichtbare Schimmer-Umrandung erweitert. Die Buttons lassen sich dadurch im Charakter- und Handelsfenster zuverlässiger treffen.

## 5.2.48

- Werteziele mit einem expliziten Zielwert von 0 (z. B. Vielseitigkeit) werden nun inklusive leerem Balken und 0-Zielmarke angezeigt, statt ausgeblendet zu werden.

## 5.2.47

- Die Grimoire-Icon-Hervorhebung wurde zu einem zweistufigen arkaneffekt ausgebaut: langsamer cyanfarbener Außenpuls plus schnellerer goldener Schimmer.

## 5.2.46

- Neue, standardmäßig aktive Hervorhebung für Grimoire-Icons: pulsierende Leuchtumrandung im Charakter- und Auktionshausfenster.
- Die Hervorhebung kann im Einstellungen-Tab jederzeit ein- oder ausgeschaltet werden.

## 5.2.45

- Grimoire-Buttons auf die hohe UI-Ebene gesetzt, damit sie über den Blizzard-Fenster-Headern liegen.

## 5.2.44

- Grimoire-Buttons zurück auf die ursprüngliche Standardposition oben rechts innerhalb ihrer jeweiligen Blizzard-Fenster gesetzt.

## 5.2.43

- Verschieben und Positionsspeicherung der Grimoire-Buttons entfernt. Die Icons sind wieder fest an Charakter- bzw. Auktionshausfenster gebunden und werden mit hoher UI-Ebene zuverlässig im Vordergrund angezeigt.

## 5.2.42

- Hotfix für verschiebbare Buttons: Positionen werden jetzt direkt mit WoWs originalen Frame-Ankerdaten gespeichert. Das verhindert Skalierungs-Snaps beim Loslassen und nach Reload.

## 5.2.41

- Grimoire- und Auktionshaus-Button sind nicht mehr an das Blizzard-Fenster gebunden. Dadurch lassen sie sich frei ziehen, ohne dass sie an die Fensterposition zurückspringen.

## 5.2.40

- Verschiebbare Buttons werden nun relativ zum Bildschirmzentrum gespeichert, statt relativ zu Blizzard-Fenstern. Dadurch bleiben sie nach Reloads und UI-Neulayouts exakt an ihrer gewählten Position.
- Alte, fehlerhafte relative Button-Positionen werden einmalig auf die Standardposition zurückgesetzt.

## 5.2.39

- Gespeicherte Positionen der verschiebbaren Grimoire-Buttons sind jetzt UI-skalierungsfest. Bereits gespeicherte Button-Positionen werden einmalig automatisch migriert.

## 5.2.38

- Auktionshaus-/Handelsfenster-Umschaltbutton verwendet jetzt ebenfalls das Grimoire-Symbol, sitzt weiter unten an der rechten Fensterkante und unterstützt gespeicherte Positionen sowie Rechtsklick-Sperre.

## 5.2.37

- Der Grimoire-Umschaltbutton ist standardmäßig festgestellt. Rechtsklick sperrt bzw. löst die Position; nur im gelösten Zustand lässt er sich verschieben.

## 5.2.36

- Grimoire-Umschaltbutton kann jetzt mit gedrückter linker Maustaste frei verschoben werden; die Position wird pro Charakter gespeichert.

## 5.2.35

- Grimoire-Umschaltbutton auf Höhe des Gegenstandsstufen-/GS-Bereichs weiter nach unten versetzt.

## 5.2.34

- Grimoire-Umschaltbutton weiter nach links auf die Charakterfensterkante sowie weiter nach unten verschoben.

## 5.2.33

- Umschaltbutton verwendet jetzt das Grimoire-Symbol statt eines Text-„G“ und sitzt ohne Abstand direkt an der rechten Charakterfensterkante.

## 5.2.32

- Grimoire-Umschaltbutton nach außen rechts neben das Charakterfenster und weiter nach unten verschoben, damit er im WoW-Standard-UI nicht mehr verdeckt wird.

## 5.2.30

- „Empfohlen“-Hinweis im Heldentalent-Dropdown auf Englisch lokalisiert.

## 5.2.29

- Tooltip des Grimoire-Umschaltbuttons auf Englisch lokalisiert.

## 5.2.28

- Englische Lokalisierung für Soundauswahl, BiS-Datenquellen und Trinket-Kontextfilter vervollständigt.
- Dropdown-Menüs verwenden nun dieselben übersetzten Beschriftungen wie die aktive Auswahl.

## 5.2.27

- Sprache folgt wieder automatisch der WoW-Clientsprache: Deutsch auf deDE, Englisch als Fallback für enUS und alle weiteren Clientsprachen.
- Manuelle Sprachwahl entfernt; dadurch kann kein gemischtes Deutsch/Englisch auf einem anderssprachigen WoW-Client entstehen.
- Wertepriorität und Heldentalente verwenden bei englischem Client wieder die englischen Quelldaten statt deutscher Blizzard-Namen.

## 5.2.26

- Locale-Hotfix: Repariert beschädigte Hilfsfunktionen, durch die Werteziele, Wertepriorität, Omnium Folio, BiS und Enhancements leer bleiben konnten.

## 5.2.25

- Sprachwahl im Einstellungen-Tab sichtbar gemacht; der Tab bietet nun ausreichend Platz für Dropdown und Menü.

## 5.2.24

- Vollständige Sprachinfrastruktur ergänzt: Beim ersten Start übernimmt Grimoire die Client-Sprache; Deutsch und English lassen sich danach dauerhaft in den Einstellungen wählen.
- Alle sichtbaren UI-, Tooltip-, Hinweis-, Chat- und Fehlermeldungen laufen über die zentrale Locale-Schicht. Neue Übersetzungen nutzen Schlüssel und lassen sich künftig ohne doppelte UI-Logik ergänzen.
- Raid-Werteziele zeigen ein gelbes Ausrufezeichen mit Hover-Erklärung, wenn für die aktive Spec noch nicht genügend Mythic-Parses vorliegen und deshalb der heroische Endboss-Fallback verwendet wird.

## 5.2.23

- Klassendaten für BiS-Listen, Mythisch+-Werteziele und Raid-Werteziele aktualisiert.
- TOC-Metadaten und Versionshinweis auf den aktuellen Stand gebracht.

## 5.2.22

- Der Gruppensucher-Reminder bietet für bekannte Mythisch+-Dungeons einen direkten Keystone-Hero-Teleport. Nicht erlernte Zauber werden ausgegraut angezeigt und erklären sich beim Überfahren.

## 5.2.21

- Der Gruppensucher-Reminder schreibt die angenommene Aktivität samt Schwierigkeitsgrad zusätzlich in den Chat, damit sie nach dem Wegklicken nachlesbar bleibt.

## 5.2.20

- Den überflüssigen globalen Tooltip-Schalter aus den Einstellungen entfernt; die Tierfilter werden direkt und unabhängig in der Schmuckstückliste verwaltet.

## 5.2.19

- Bei bekannten Fundorten zeigt die BiS-Liste nur noch Dungeon, Boss oder Herstellung an. Murlok beziehungsweise KeystoneLoot erscheinen nur noch als Fallback.

## 5.2.18

- Murlok- und KeystoneLoot-Einträge zeigen nun zusätzlich ihren Fundort aus den bereits vorhandenen Guide-Daten an, zum Beispiel `KeystoneLoot • Ula'tek`.
- Fehlt für eine Item-ID noch ein Datenabgleich, bleibt die Herkunft transparent als Murlok beziehungsweise KeystoneLoot sichtbar.

## 5.2.17

- BiS-Itemnamen ohne Alternativen nutzen wieder die volle Zeilenbreite. Die Anzeige wechselt zwischen zwei fest verankerten Textfeldern und verändert beim Rendern keine Anker.

## 5.2.16

- BiS-Zeilendarstellung vollständig auf den Stand vor den Quellen- und Namensanzeige-Experimenten zurückgesetzt.

## 5.2.15

- Fensteranker auf den bewährten Stand aus 5.2.9 zurückgestellt.
- Automatische Abenteuerführer-Abfragen beim Aufbau der BiS-Liste entfernt; sie konnten die Blizzard-Fensterverwaltung stören.
- BiS-Itemnamen ohne Alternativen behalten die volle Zeilenbreite.

## 5.2.11

- Grimoire-Fenster ist vom geschützten CharacterFrame-Ankersystem entkoppelt; das Öffnen erzeugt keinen „anchor family connection“-Lua-Fehler mehr.

## 5.2.10

- BiS-Listen ohne Alternativen nutzen die volle Zeilenbreite für Itemnamen.
- Murlok- und KeystoneLoot-Einträge ergänzen nach dem Laden die echte Boss-/Instanzquelle aus dem Abenteuerführer.

## 5.2.9

- Wertepriorität: Heldentalent- und Kontext-Dropdown haben nun einen festen sichtbaren Abstand und überlappen nicht mehr.

## 5.2.8

- Trinket-Tooltips: Persönliche S+-Markierungen stehen immer ganz oben als auffällige lila Zeile mit Spec-Icon und bleiben auch bei ausgeblendeten normalen Tiers sichtbar.
- Danach folgen zuerst die aktuell eingeloggte Klasse, dann weitere Klassen; innerhalb jeder Gruppe S bis D.

## 5.2.7

- Trinket-Tooltip verwendet wieder die ursprüngliche Klassen- und Spec-Reihenfolge statt einer Tier-Sortierung.

## 5.2.6

- Trinket-Tooltip wieder global nach S, A, B, C und D sortiert; bei gleichem Tier wird die eingeloggte Klasse bevorzugt.

## 5.2.5

- In Trinket-Tooltips stehen alle Einträge der aktuell eingeloggten Klasse grundsätzlich vor anderen Klassen; innerhalb jeder Gruppe bleibt die Reihenfolge S bis D erhalten.

## 5.2.4

- Trinket-Tierhinweise im Item-Tooltip werden nun immer nach S, A, B, C und D sortiert. Bei gleichem Tier erscheint die eigene Klasse vor anderen Klassen.

## 5.2.3

- Item-Tooltips verwenden nun die vollständige Trinket-Tierliste statt nur der beiden Overall-BiS-Slots. Alle eingeblendeten S- bis D-Tiers erscheinen dadurch zuverlässig, ebenso persönlich markierte S+-Trinkets.
- Heldentalent-Empfehlungen werden für beide Hero-Bäume pro Spec korrekt zugeordnet; der Kontext-Dropdown bleibt innerhalb der Guide-Ansicht.

## 5.2.2

- Bestehende Profile werden auf die getrennten Trinket-Tooltipfilter migriert: Normale Tierhinweise bleiben neben persönlichen S+-Markierungen sichtbar.
- Der Einstellungs-Schalter für normale Trinket-Tierhinweise schaltet nun die Tierfilter S bis D gemeinsam; die persönliche S+-Anzeige bleibt unabhängig.

## 5.2.0

- Wertepriorität verwendet nun KeystoneLoot statt Wowhead, einschließlich der Item-Tooltip-Ränge.
- Der Heldentalent-Dropdown markiert die von KeystoneLoot aktuell empfohlene Auswahl.
- Der Standardlauf des Scrapers aktualisiert Wertepriorität und Heldentalent-Empfehlung gemeinsam mit den KeystoneLoot-BiS-Daten; der frühere Wowhead-Prioritätslauf entfällt.
- Auktionshaus-Ansicht scrollt per Mausrad nun weich und trägheitsbasiert.

## 5.1.6

- Trinket-Tab: Separate Tooltip-Tierauswahl für S, A, B, C und D. Sie beeinflusst die Item-Tooltips, ohne die sichtbare Trinketliste zu verändern.

## 5.1.5

- KeystoneLoot-Daten werden beim Addon-Start im Hintergrund geladen, verbreitern das Grimoire-Fenster aber erst, wenn der BiS-Tab aktiv geöffnet ist und Alternativen vorliegen.

## 5.1.4

- Persönliche S+-Trinketmarkierungen, die S+-Kategorie und ihre Tooltip-Hinweise verwenden nun Lila statt Artefaktorange.

## 5.1.3

- KeystoneLoot-BiS prüft beim Zurückwechseln in den Tab erneut auf Alternativen und verbreitert die Ansicht dann zuverlässig.
- Das BiS-Fenster animiert beim Verbreitern und beim Zurückkehren zur normalen Breite weich.

## 5.1.2

- Trinketliste: Persönlich markierte Items erscheinen automatisch ganz oben in „S+-Tier (Markiert)“ in Artefaktfarbe.
- Neuer S+-Schalter direkt oben in der Trinketansicht, um nur persönliche S+-Marker in Item-Tooltips ein- oder auszublenden.

## 5.1.1

- Normale Trinket-Tierwertungen bleiben sichtbar; die persönliche Empfehlung steht separat als S+ in Artefaktfarbe daneben.
- Die BiS-Ansicht wird nur bei KeystoneLoot mit vorhandenen Slot-Alternativen verbreitert; sonst nutzt Grimoire wieder die normale Fensterbreite.

## 5.1.0

- Trinkets lassen sich rechts in der Liste als persönliche S-Tier-Empfehlung markieren; aktive Marker erscheinen in Artefaktfarbe.
- Neue Einstellung für die normalen Trinket-Tierhinweise im Tooltip. Wenn sie deaktiviert ist, zeigt der Tooltip ausschließlich persönliche S-Tier-Markierungen.

## 5.0.0

- Liquid-Armory-Trinket-Integration wieder entfernt.
- Versionsnummer für WowUp-Update erhöht.

## 4.1.10

- KeystoneLoot-Slotzuordnung korrigiert: Die zweite Waffe wird zuverlässig als Nebenhand angezeigt, auch wenn WoW beide Einhandwaffen technisch als Mainhand meldet.

## 4.1.9

- KeystoneLoot-Alternativen in der BiS-Liste erhalten Item-Icons und vollständige Tooltips beim Darüberfahren.

## 4.1.8

- Gewählte Quelle und Kontext werden für BiS-Gear, Enhancements und den Auktionshaus-Tab dauerhaft gespeichert.
- Der Auktionshaus-Tab merkt sich zusätzlich Klasse und Spezialisierung.

## 4.1.7

- Quellenübersicht in den Einstellungen optisch vereinfacht.

## 4.1.6

- KeystoneLoot-BiS breiter und kompakter: Hauptempfehlung links, alle Alternativen desselben Slots rechts daneben.

## 4.1.5

- Einstellungen um „Info & Quellen“ erweitert: Links zu allen verwendeten Datenquellen lassen sich direkt kopieren.

## 4.1.4

- Auktionshaus-Tab um die Wowhead-/KeystoneLoot-Quellenwahl ergänzt.
- KeystoneLoot-Edelsteine inklusive aller Alternativen können nun direkt gesucht, favorisiert oder an Auctionator übergeben werden.
- Der KeystoneLoot-API-Zeitstempel wird im Auktionshaus-Tab angezeigt; der Scraper aktualisiert diese Daten bei jedem normalen Komplettlauf.

## 4.1.3

- KeystoneLoot-BiS zeigt nun alle API-Empfehlungen: Slot-Alternativen und Einträge mit unbekanntem Slot werden nicht länger ausgeblendet.

## 4.1.2

- Eigenen KeystoneLoot-Tab entfernt: Die Quelle ist ausschließlich in der vorhandenen BiS-Gear-Auswahl integriert.
- KeystoneLoot-Edelsteine zeigen nun sämtliche API-Alternativen der gewählten Overall-, Mythic+- oder Raid-Liste.

## 4.1.1

- KeystoneLoot-Dual-Wield korrigiert: Mainhand und Nebenhand werden getrennt angezeigt, unter anderem für Dämonenjäger.
- Fernkampfwaffen werden bei KeystoneLoot ebenfalls als Waffe erkannt.

## 4.1.0

- KeystoneLoot als neue, umschaltbare BiS-Quelle ergänzt: Overall, Mythic+ und Raid für alle Specs.
- KeystoneLoot-BiS-Items inklusive gemeldeter Sockel und VZ-Hinweise ergänzt.
- Im Tab „Verzauberungen & Verbrauchsgüter“ ist KeystoneLoot als Quelle auswählbar; die Edelsteine folgen dem gewählten KeystoneLoot-Kontext.
- Fläschchen, Essen, Tränke und kaufbare Verzauberungs-Items bleiben bei Wowhead, da KeystoneLoot diese Daten nicht per API bereitstellt. Damit bleiben Auctionator-Einkaufslisten vollständig nutzbar.

## 4.0.3

- Archon als Datenquelle entfernt.
- Murlok ergänzt: aktuelle Mythic+-BiS-Listen und sekundäre Werteziele für alle Specs.
- Murlok-BiS vollständig: alle 16 Ausrüstungsslots einschließlich Hände und Beine.
- Raid-Werteziele: Median aus etwa 1.000 Mythic-Rankings pro Spec, gleichmäßig über alle Bosse der aktuellen Raidzone verteilt.
- Die Raid-Daten stammen von Warcraft Logs; M+-Werteziele und BiS stammen von Murlok.
- Itemwerte werden lokal gecacht, damit spätere Aktualisierungen deutlich schneller laufen.
