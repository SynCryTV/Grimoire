# Grimoire

Ein WoW-Addon, das dir pro Spezialisierung zeigt, worauf's ankommt: Best-in-
Slot-Gear, Wertepriorität, die richtigen Omnium-Folio-Runen und was du dir
an Verzauberungen, Edelsteinen und Verbrauchsmaterial besorgen solltest –
alles an einer Stelle, ohne zehn Browser-Tabs offen haben zu müssen.

Grimoire verwendet auf deutschen WoW-Clients Deutsch und auf allen anderen
Clients Englisch. Blizzard liefert Gegenstands- und Zaubernamen in der jeweiligen Spielsprache.

## Was das Addon zeigt

- **Best-in-Slot-Gear** von Wowhead, Icy-Veins, Murlok (Mythic+) und
  KeystoneLoot (je nach Spec Overall, Mythic+ und Raid). Die Dropwarnung
  bleibt beim Durchstöbern anderer Specs auf deiner aktiven Spezialisierung.
- **Werteziele** vergleichen deine Werte mit Murlok für Mythic+ und
  parses.gg für den Raid. Ein Ausrufezeichen kennzeichnet Raid-Ziele aus
  heroischen Warcraft Logs, wenn verlässliche Mythic-Daten fehlen.
- **Wertepriorität** zeigt an, wenn beide Heldentalente dieselbe Empfehlung haben.
- **Omnium Folio** zeigt die Runen in Reihenfolge, mit Alternativen direkt
  unter der zugehörigen Rune und Blizzard-Tooltips auf der ganzen Zeile.
- **Verzauberungen, Edelsteine und Verbrauchsmaterial** im Guide und im
  Auktionshaus verwenden dieselben Daten. Fehlen in der gewählten
  KeystoneLoot-Liste Edelsteine, zeigt Grimoire die Wowhead-Empfehlungen.
  Auctionator-Einkaufslisten sind nach Klasse, Spec und Kategorie getrennt.
- Direktlinks zu Raidbots/SimulationCraft für genauere, individuelle Werte

## Was bewusst fehlt (und warum)

- **Talente & Rotation** – bewusst nicht enthalten, um den Traffic der
  Guide-Autoren nicht zu untergraben. Das Addon verlinkt stattdessen direkt
  zu Wowhead, Icy-Veins und Murlok.
- **Crafting & Embellishments** – nicht enthalten.
- **PvP** – nicht enthalten, reiner PvE-Fokus.

## Daten aktuell halten

Die Daten werden über ein separates, lokales Scraper-Tool aktuell gehalten,
das nicht Teil dieses Repos ist. Updates landen als Commit/Release hier.

## Freiwillig unterstützen

Grimoire ist inzwischen ein Projekt mit aktuell **19.432 Lua-Zeilen** und
fortlaufender Arbeit an Daten, Scraper, Tests und neuen Funktionen. Wenn dir
das Addon hilft und du die weitere Entwicklung auf "Buy me a coffee"-Basis
unterstützen möchtest, freue ich mich über einen Kaffee auf
[Ko-fi](https://ko-fi.com/syncrytv). Natürlich bleibt Grimoire kostenlos.
Im Spiel selbst wird es keine Werbung und keine Spendenlinks geben – wir
halten das Addon bewusst clean und halten uns an Blizzards Addon-Richtlinien.

## Installation

Über [WowUp](https://wowup.io/) durch Hinzufügen dieses Repos als Quelle,
oder manuell: neuestes Release herunterladen, entpacken, in den
`Interface/AddOns`-Ordner legen.

## Lizenz

Eigenständiges Projekt.
