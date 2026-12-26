<img src="docs/images/logo.png" width="104" alt="BlueBird-Warble-Logo">

# BlueBird Warble

BlueBird Warble transkribiert Sprache lokal auf dem Mac. Die Menüleisten-App unterstützt Diktate, Besprechungen und vorhandene Audiodateien.

**macOS 27.2 oder neuer · Apple Silicon**

[Aktuelle Version herunterladen](https://github.com/MCVnet/BlueBird-Warble/releases/latest) · [Änderungsindex](CHANGELOG.md) · [Probleme melden](https://github.com/MCVnet/BlueBird-Warble/issues)

## Wichtigste Funktionen

### Diktieren und Text einfügen

Starte und stoppe ein Diktat per globalem Kurzbefehl. Mit freigegebenen Bedienungshilfen kannst du den fertigen Text in der aktiven App einfügen. Sprache, Modell und Kurzbefehle lassen sich festlegen.

### Besprechungen aufnehmen und transkribieren

Zeichne mit Freigabe Mikrofon und optional Systemton auf. Öffne das Transkript im Verlauf, um zum Text und zu Zeitmarken zurückzukehren. Abhängig vom Modell und der Aufnahme stehen Sprecherinformationen zur Verfügung.

### Audiodateien in Text umwandeln

Öffne Audio aus einer vorhandenen Datei und starte die lokale Transkription. Für Dateien kannst du ein eigenes Modell auswählen.

### Modelle, Verlauf und Kurzbefehle

Whisper Base ist enthalten. Weitere Modelle lassen sich getrennt herunterladen. Der Verlauf sammelt gespeicherte Ergebnisse. Die optionale Textüberarbeitung hängt von der Verfügbarkeit von Apple Intelligence ab.

## Installation und erste Schritte

1. Wähle bei **BlueBird Warble** im [BlueBird Launcher](https://github.com/MCVnet/BlueBird-Launcher) **Installieren**. Alternativ lade das arm64-DMG in den [GitHub Releases](https://github.com/MCVnet/BlueBird-Warble/releases/latest) und ziehe die App nach **Programme**.
2. Öffne Warble in der Menüleiste und lege den Diktat-Kurzbefehl fest. Gib bei der ersten Nutzung das Mikrofon frei.
3. Aktiviere Bedienungshilfen nur, wenn Warble Text in andere Apps einsetzen soll. Systemton benötigt eine separate macOS-Freigabe.

Warble arbeitet bei der Transkription mit lokalen Modellen. Das Downloads-Repo enthält die App und Release-Hinweise. Die Build-Anleitung und die Lizenzen der eingebundenen Komponenten findest du weiter unten beziehungsweise in den Ressourcen des App-Bundles.

## Screenshots

![Warble-Diktat mit einem Beispieltext](docs/images/dictation.png)

![Warble-Besprechungen und gespeichertes Transkript](docs/images/meetings.png)

![Warble-Transkription für Audiodateien](docs/images/files.png)

## BlueBird Suite

[BlueBird Launcher](https://github.com/MCVnet/BlueBird-Launcher) · [BlueBird Folder](https://github.com/MCVnet/BlueBird-Folder) · [BlueBird Sync](https://github.com/MCVnet/BlueBird-Sync)

## Lokal bauen

Die Swift-Quellen und die gemeinsamen Suite-Komponenten sind im Repository enthalten. Der Build benötigt die macOS Command Line Tools und die Laufzeitressourcen des ausgelieferten App-Bundles.

```bash
./build.sh "/Pfad/zu/BlueBird Warble.app/Contents"
```

Alternativ können die Laufzeitdateien unter `Runtime/Resources` und `Runtime/MacOS` bereitgestellt werden. Das Ergebnis liegt unter `dist/`. Der Build prüft die signierte Mikrofonberechtigung der Haupt-App und schließt sie für die drei Hilfsprogramme aus. Für eine zusätzliche Prüfung der App im eingehängten DMG verwende `./Tools/check-audio.sh "/Volumes/BlueBird Warble/BlueBird Warble.app"`.
