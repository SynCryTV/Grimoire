# Grimoire V6

Grimoire zeigt dir in WoW Retail, welche Ausrüstung du für Mythic+ und Raids
suchst, wie nah du deinen Wertezielen bist und was du schon in der Tasche hast.
Mit V6 sind auch die Alarme für Kampfrausch und Seele der Macht direkt im Buch.

[English overview](https://github.com/SynCryTV/Grimoire/blob/main/.github/CURSEFORGE.md) · [Changelog](CHANGELOG.md)

Grimoire verwendet auf deutschen WoW-Clients Deutsch und auf allen anderen
Clients Englisch. Blizzard liefert Gegenstands- und Zaubernamen in der jeweiligen Spielsprache.

## Design und Größe

Öffne Grimoire mit `/grim` und wähle unter dem Titelbild den Reiter **Optionen**.
Standardmäßig richtet sich das Design nach der Fraktion des aktuellen
Charakters. Du kannst auch dauerhaft Neutral, Horde oder Allianz wählen.
Mit dem Regler änderst du die Größe in 5-Prozent-Schritten von 75 bis
140 Prozent. „Zurücksetzen“ stellt die Größe wieder auf 100 Prozent.
Bei wenig Platz passt Grimoire das Fenster vorübergehend an. Deine gewählte Größe
bleibt gespeichert. Mit dem Mausrad oder dem goldenen Schieber scrollst du durch
lange Seiten. Der Ratgeber merkt sich eingeklappte Abschnitte.

Mit **Transparenz** stellst du Buch und Auktionshausfenster gemeinsam von 0 bis 75 Prozent ein.
**Taschenbestand anzeigen** zeigt bei Verzauberungen, Edelsteinen und Verbrauchsgütern
die mitgeführte Menge des empfohlenen Rangs in beiden Fenstern. Bankbestände zählen nicht mit.

Grimoire verwendet eigene Schriften für Überschriften und Listen. Die Lizenzen
von [Alegreya SC](Core/UI/alegreyasc-OFL.txt) und [Lato](Core/UI/lato-OFL.txt)
liegen den Schriftdateien bei.

## Kampfrausch und Seele der Macht

Öffne mit `/grim` den Reiter **Alarme**. Die Anzeige für Kampfrausch und Heldentum ist anfangs aktiv.
Für Seele der Macht (PI) setzt du dort den Haken bei **Aktiv**. Grimoire funktioniert
eigenständig. Wenn du noch GrimoirePulse nutzt, deaktiviere es in WoW und lade die
Oberfläche mit `/reload` neu. Solange Pulse denselben Alarm übernimmt, bleibt nur die Vorschau aktiv.

- Klicke außerhalb des Kampfes auf **Test** und ziehe die Anzeige an die gewünschte Stelle.
  **Stopp** beendet auch die Tonvorschau. Beide Anzeigen speichern Größe und Transparenz separat.
- Wähle **Motiv** und **Klang** unabhängig von deiner Fraktion. Für den kompletten
  Horde-Alarm auf Allianz wählst du bei beiden **Horde**. Unter **Klang** schaltet **Aus**
  nur den Ton ab. Das Fragezeichen daneben erklärt den Wechsel.
- Für einen eigenen Ton wähle **Eigene Datei** und trage zum Beispiel
  `Interface\AddOns\MySounds\PI.ogg` ein. Mit **Übernehmen** oder Enter speichern.
  Unterstützt werden OGG und MP3. Der PI-Test spielt den ganzen Ausschnitt.
  Im Kampf begrenzt WoW den PI-Ton auf fünf Sekunden. Für die mitgelieferten Rufe
  verwendet Grimoire dafür eigene Kurzfassungen.

## Was das Addon zeigt

- **Best-in-Slot-Gear** von Wowhead, Icy-Veins, Murlok (Mythic+) und
  KeystoneLoot (je nach Spec Overall, Mythic+ und Raid). Die Dropwarnung
  bleibt beim Durchstöbern anderer Specs auf deiner aktiven Spezialisierung.
  Ein Häkchen zeigt angelegte Empfehlungen an. Beim Darüberfahren siehst
  du dein Exemplar mit seiner aktuellen Gegenstandsstufe und Verzauberung.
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
- **Schmuckstücke** kannst du nach Namen oder Gegenstands-ID suchen, nach Rang
  filtern und als persönliche S+-Favoriten in den Tooltips markieren.

## Was bewusst fehlt (und warum)

- **Talente & Rotation** – bewusst nicht enthalten, um den Traffic der
  Guide-Autoren nicht zu untergraben. Das Addon verlinkt stattdessen direkt
  zu Wowhead, Icy-Veins und Murlok.
- **Crafting & Embellishments** – nicht enthalten.
- **PvP** – nicht enthalten, reiner PvE-Fokus.

## Daten aktuell halten

Ein separater Scraper prüft die Quellen täglich. Bei Änderungen werden die
geprüften Daten mit einem Addon-Update ausgeliefert.

## Freiwillig unterstützen

Grimoire bleibt kostenlos und im Spiel werbefrei. Wenn dir das Addon hilft,
kannst du die Weiterentwicklung auf [Ko-fi](https://ko-fi.com/syncrytv) unterstützen.

## Installation

Über [WowUp](https://wowup.io/) durch Hinzufügen dieses Repos als Quelle,
oder manuell: neuestes Release herunterladen, entpacken, in den
`Interface/AddOns`-Ordner legen.

## Lizenz

Class Codex hat die Ausrichtung und Bedienung inspiriert. Grimoire ist ein
eigenständiges Projekt und verwendet keinen Code aus Class Codex.
