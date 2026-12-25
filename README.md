# MoneyInc

2.5D-Incremental in Godot 4.8: Schrott sammeln, pressen, verkaufen, aufrüsten.

**Starten:** `spielen.bat` doppelklicken, oder `project.godot` in Godot öffnen und F5 drücken.

**Steuerung:** WASD/Pfeiltasten oder linke Maustaste halten. Leertaste = Turbo, E oder rechte Maustaste = Magnetpuls (nicht im Kreis der Presse). Upgrades per Klick oder Ziffer. Esc = Pause, F11 = Vollbild.

**Titel und Speicherslots:** Drei Slots, `save.json`, `save_2.json`, `save_3.json` in `%APPDATA%\Godot\app_userdata\MoneyInc`. Gelöschte Stände bleiben als `*_geloescht.json` liegen. Titelbild: `dev/keyart.tscn` rendern, als `ui/titel.jpg` ablegen.

**Controller:** linker Stick = Fahren, A = Turbo, B = Magnetpuls, Steuerkreuz = Upgrade wählen, X = kaufen (halten kauft weiter), Y = Firmenbüro, Start = Pause. In Menüs A = bestätigen, B = zurück. Logik in `scripts/pad.gd`.

**Koop (nur PC):** Auf dem Titelbildschirm „Modus“ auf „Zu zweit an diesem PC“ stellen. Beide arbeiten für dieselbe Firma mit gemeinsamem Geld und gemeinsamen Upgrades, jeder hat seine eigene Ladung; Fahrzeuge kosten doppelt, weil gleich zwei gekauft werden. Die Spielstände gelten für beide Modi. Ohne Controller: Spieler 1 WASD, Leertaste, E; Spieler 2 Pfeiltasten, Enter, Strg rechts. Ein Controller steigt per Knopfdruck ein, zuerst als Spieler 2; wer schon den Titel mit dem Controller bedient, ist damit Spieler 1. Tauschen im Pausenmenü. Bildteilung in `scripts/split_view.gd`, Sitzplätze der Geräte in `scripts/pad.gd`, Anzeige in `scripts/hud_coop.gd`.

**Ablauf:** Schrott sammeln und Wracks rammen, in der Presse zu sortenreinen Würfeln machen (je vier gleiche Teile, jeder Goldfund wird ein eigener Gold-Würfel), verkaufen, aufrüsten. Aufträge geben dauerhaft mehr Geld, Tore öffnen neue Gebiete, Drohnen und Förderband arbeiten mit. Ab 5 Mio. € lässt sich die Firma für bleibende Anteile verkaufen.

**Anfang:** zu Fuß, dann Schubkarre, Gabelstapler (hebt Wracks in die Presse) und Magnetfahrzeug, gekauft im Fuhrpark im Hof. Beim Firmenverkauf sind alle Fahrzeuge weg. Werte in `VEHICLES` in `scripts/game.gd`.

**Spätspiel:** Anteile kaufen im Firmenbüro (F) dauerhafte Fähigkeiten. Raumhafen und Geheimlabor brauchen 15 und 150 Anteile. Im Raumhafen entsteht die Mondrakete, deren Bauteile über Neustarts erhalten bleiben. Meilensteine geben je +3 % Einkommen.

**Ruf:** Jeder Auftrag gibt +5 %, dazu kommt bei 10, 25, 45, 70, 100 ... Aufträgen ein Rang mit je x1,5. **Überladen** geht mit dem Magnetpuls bis zum Doppelten und hält 12 Sekunden, dann fällt der Überschuss herunter. **Lieferserie:** Wer mit dem Magnetfahrzeug alle 60 Sekunden eine mindestens halbvolle Fuhre zur Presse bringt, bekommt je Fuhre +10 % auf die Ladung, höchstens +100 %.

**Handyversion:** <https://krix.github.io/MoneyInc/>, läuft auf iPhone und Android im Browser und lässt sich über den Knopf „App installieren“ als App ablegen (auf dem iPhone von Hand: Safari > Teilen > Zum Home-Bildschirm, Android: Chrome > Menü > App installieren). Danach startet sie auch ohne Internet. Der Daumen lenkt überall auf dem Hof, Turbo, Puls und Upgrades haben eigene Knöpfe. Die Spielstände liegen auf dem Handy, getrennt vom PC. Für starke Geräte gibt es auf der Startseite und im Pausenmenü „Grafik: Hoch“ (volle Auflösung, Relief, weiche Schatten, Licht wie am PC); „Automatisch“ passt sich dem Gerät an.

## Aufbau
- `scripts/game.gd`: Spielstand und alle Balance-Werte
- `scripts/main.gd`: Spielablauf (Nachschub, Magnet, Presse, Verkauf, Kamera)
- `art/build_models.py`: baut alle Modelle in Blender und exportiert sie nach `models/`
- `art/moneyinc_modelle.blend`: alle Modelle zum Ansehen, entsteht beim Lauf des Skripts und liegt nicht im Repository. Eigene Änderungen unter anderem Namen speichern
- `scripts/shapes.gd`: lädt die Modelle und gibt ihnen verschlissene Materialien
- `art/build_textures.py`: berechnet die Texturen nach `textures/` (ebenfalls in Blender starten)
- `shaders/`: Boden sowie Lack, Rost und Kratzer der Modelle
- `scripts/wreck.gd`, `drone.gd`, `belt.gd`, `gate.gd`: Wracks, Drohnen, Förderband, Tore
- `scripts/office.gd`, `moon_rocket.gd`: Firmenbüro und Mondrakete
- `scripts/player.gd`, `press.gd`, `shop.gd`, `yard.gd`, `hud.gd`, `sfx.gd`: Fahrzeug, Stationen, Kulisse, Oberfläche, Sound

- `scripts/mobile.gd`, `hud_mobile.gd`, `touch_button.gd`, `item_batch.gd`: alles, was nur die Handyversion betrifft (`Mobile.on`). Auf dem PC mit `-- --test --mobile` ausprobieren
- `textures_handy/`: verkleinerte Texturen fürs Handy

## Handyversion bauen
- `python art/build_web.py` schreibt die fertige App nach `build/web/` (braucht die Web-Exportvorlagen von Godot 4.8 und Pillow). Der Inhalt liegt im Zweig `gh-pages`.
- `web/shell.html` ist die Seite um das Spiel, `web/sw.js` der Offline-Speicher. Eine neue Version lädt im Hintergrund und gilt ab dem nächsten Start.

## Eigenständige Version und Steam
- Der Pfad zu Godot (Konsolenversion) steht in `art/godot_pfad.txt` oder in der Umgebungsvariable `GODOT`.
- `python art/build_exe.py` baut `build/MoneyInc/` (Exe und `.pck` gehören zusammen). Der Spielstand ist derselbe wie bei `spielen.bat`.
- In Steam: Spiele > Steam-fremdes Spiel hinzufügen > Durchsuchen > `MoneyInc.exe`. Danach in der Bibliothek per Rechtsklick eigene Bilder setzen, sie liegen in `steam/`.
- Bilder neu erzeugen: `dev/keyart.tscn` (Szenen), `art/build_logo.py` (Schriftzug, in Blender), `art/build_steam.py` (Zusammensetzen, braucht Pillow).

## Tests (eigener Spielstand, der echte bleibt unberührt)
```
godot --headless --path . --fixed-fps 60 -- --test --bot --seconds=300
godot --headless --path . --fixed-fps 60 res://dev/check_input.tscn -- --test
godot --headless --path . res://dev/check_save.tscn -- --test
godot --headless --path . --fixed-fps 60 res://dev/check_sale.tscn -- --test
godot --headless --path . --fixed-fps 60 res://dev/check_vehicles.tscn -- --test
godot --headless --path . --fixed-fps 60 res://dev/check_yard.tscn -- --test
godot --headless --path . --fixed-fps 60 res://dev/check_pad.tscn -- --test
godot --headless --path . --fixed-fps 60 res://dev/check_title.tscn -- --test
godot --headless --path . --fixed-fps 60 res://dev/check_coop.tscn -- --test
godot --path . --rendering-method gl_compatibility res://dev/check_touch.tscn -- --test --mobile
node dev/check_web.mjs https://krix.github.io/MoneyInc/ <Bilderordner>
node dev/check_web.mjs <Adresse> <Bilderordner> --iphone                             # wie im iPhone, mit Installationsanleitung
node dev/check_web.mjs <Adresse> <Bilderordner> --hoch --stand=dev/spaet.json        # hohe Grafikstufe, großer Bildschirm
node dev/check_web.mjs <Adresse> <Bilderordner> --drossel=4 --stand=dev/spaet.json   # spätes Spiel auf schwachem Handy
godot --path . res://dev/tour.tscn -- --test --shots=<Ordner>
```
Mit `--coop` fahren zwei Testfahrer. Der Testfahrer nimmt auch `--shares=200` und `--parts=2`, um im Spätspiel zu beginnen.

Gebaut mit der [Godot Engine](https://godotengine.org/license) (MIT-Lizenz).
