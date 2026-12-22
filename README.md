# BlueBird Warble 0.4

BlueBird Warble transkribiert Diktate, Besprechungen und Audiodateien lokal auf dem Mac. Die Menüleisten-App gehört zur BlueBird Tool Suite und unterstützt die fünf Farbschemata der Suite.

## Installation

[DMG für Apple Silicon herunterladen](https://github.com/MCVnet/BlueBird-Warble/releases/download/v0.4/BlueBird-Warble-0.4-macos-arm64.dmg), öffnen und BlueBird Warble nach Programme ziehen. Dieser Build setzt macOS 27.2 oder neuer voraus. Er ist ad hoc signiert und nicht von Apple notarisiert. macOS kann den Start blockieren. Die SHA-256-Prüfsumme steht im Release.

Für Diktate wird das Mikrofon benötigt, für das Einfügen in andere Apps die Bedienungshilfen. Besprechungen mit Systemton benötigen zusätzlich die Audiofreigabe. Die Tastenkürzel sind in der App einstellbar.

Whisper Base ist enthalten. Weitere Modelle können separat geladen werden. Die Textüberarbeitung mit Apple Intelligence setzt dessen Verfügbarkeit voraus.

## BlueBird Launcher

Der [Launcher](https://github.com/MCVnet/BlueBird-Launcher) verwendet die öffentliche Release-Quelle `MCVnet/BlueBird-Warble`. Bei älteren Versionen kann sie in den App-Details eingetragen werden.

## Lokaler Build

Die Swift-Quellen und die verwendeten Suite-Komponenten sind im Repository enthalten. Zum Bauen auf Apple Silicon werden die macOS Command Line Tools und die Laufzeitdateien aus dem veröffentlichten DMG benötigt. Bei eingehängtem Image im Projektordner ausführen:

```bash
./build.sh "/Volumes/BlueBird Warble 0.4/BlueBird Warble.app/Contents"
```

Der Build übernimmt die Ressourcen und die drei ausführbaren Helfer aus dem angegebenen Ordner. Alternativ können diese unter Runtime/Resources und Runtime/MacOS bereitgestellt werden. Das Ergebnis liegt unter dist. Tools/package.sh nimmt denselben Parameter entgegen und erzeugt das DMG samt Prüfsumme.

Die Lizenzen für Whisper, whisper.cpp, llama.cpp und FluidAudio liegen in Contents/Resources der App.
