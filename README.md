# Sprachduett 💞

Spielerische Sprachlern-App für Paare. Zwei iPhones, zwei Apple-IDs, ein gemeinsamer Lernstand – mal im freundlichen Wettkampf, mal gemütlich zusammen. Sprachen: 🇹🇭 Thailändisch, 🇷🇺 Russisch, 🇬🇧 Englisch, 🇨🇳 Chinesisch (Ausgangssprache Deutsch).

Jede Sprache hat ihren eigenen Fortschritt: XP, Level, Serien, Paar-Serie, Karten, Erfolge, Pokale, Duelle und Story beginnen pro Sprache bei 0. Name, Figur und Erinnerung gelten für alle Sprachen. Umschalten über die Flagge im Lernpfad oder im Profil.

- Swift 6, SwiftUI, iOS 17+, nur iPhone, Hochformat, Light/Dark
- MVVM + Observation, Fachkern als Swift Package (`SprachduettKit`)
- SwiftData lokal, CloudKit (Custom Zone + CKShare) für das Paar – kein eigener Server
- Projekt per XcodeGen, Tests mit Swift Testing und XCUITest, Release per fastlane

Architektur, Datenmodell (inkl. CloudKit-Records) und Meilensteine: [`PLAN.md`](PLAN.md). Projektregeln und Befehle: [`CLAUDE.md`](CLAUDE.md).

## Funktionen

| Bereich | Inhalt |
|---|---|
| Onboarding & Paarung | Name, Figur, Höflichkeitspartikel, Tagesziel, Erinnerung, Einladung per CKShare-Link |
| Lernpfad | 15 Einheiten, 79 Lektionen à 3–5 Minuten, linear freigeschaltet |
| Übungen | Vokabelkarte, Multiple Choice, Hören & Wählen, Satzbau, Schrift erkennen, Töne unterscheiden (mit Tonkurve), Lückentext, Nachsprechen (th-TH, sonst übersprungen) |
| Wiederholung | SM-2-Variante, tägliche „Auffrischen“-Session |
| Wettkampf | Eigene Serie, Paar-Serie, XP/Level, Wochen-Duell mit Handicap-Option, Siegesanimation, Pokal-Schrank, Duell-Challenge (10 identische Fragen, asynchron), Anstupsen |
| Gemütlich | Story-Modus (6 Kapitel, Szenen abwechselnd, Entscheidungen mit Folgen), Couch-Modus, gemeinsames Wochenziel schaltet Bonus-Kapitel frei |
| Motivation | Erinnerung zur Wunschzeit, Widget (beide Serien, wer heute gelernt hat), 22 Erfolge, Haptik und dezente Sounds |
| Debug | Simulierter Partner „Mali“ (Profil → 5× auf „Version“ tippen → Entwickler) |

## Inhalte

| Pack | Inhalt |
|---|---|
| `Content/th/` | 571 Wörter, 139 Sätze, 15 Einheiten/79 Lektionen, 6 Story-Kapitel, Töne, Thai-Schrift |
| `Content/ru/` | 202 Wörter, 45 Sätze, 10 Einheiten/50 Lektionen, 4 Story-Kapitel (Moskau → Sankt Petersburg → Baikalsee), Kyrillisch |
| `Content/en/` | 202 Wörter, 45 Sätze, 10 Einheiten/50 Lektionen, 4 Story-Kapitel (London → Edinburgh → Cornwall) |
| `Content/zh/` | 202 Wörter, 45 Sätze, 10 Einheiten/50 Lektionen, 4 Story-Kapitel (Peking → Shanghai → Hangzhou), Pinyin, 4 Töne + neutral, Hanzi |

Russisch, Englisch und Chinesisch entstehen aus einer gemeinsamen Begriffsliste (`tools/multi_data.py`, `python3 tools/build_multi_content.py`).

Details zum Thai-Pack `Content/th/` (Schema 1):

- 571 Wörter/Phrasen und 139 Sätze, je mit Thai-Schrift, Paiboon-Umschrift, Tönen und deutscher Bedeutung
- 6 Story-Kapitel (Bangkok → Chiang Mai → Ko Lanta), 5 Töne mit Tonkurven, 7 Minimalpaar-Gruppen, 38 Schriftzeichen
- Alles ist mit `"reviewed": false` markiert, damit ein Muttersprachler es prüfen kann.

```bash
python3 tools/build_th_content.py   # Pack aus tools/th_data.py, tools/th_story.py, tools/legacy/ neu erzeugen
python3 tools/validate_content.py   # Schema, doppelte IDs, fehlende Felder, Verweise, Töne prüfen
```

Neue Sprache = neuer Ordner `Content/<code>/` mit `manifest.json` und Eintrag in `Content/index.json`. Ton- und Schriftübungen erscheinen nur, wenn das Manifest `hasTones`/`hasScript` setzt. Eigene Aufnahmen: `Content/<code>/audio/<wort-id>.m4a` (oder Feld `audio`) ersetzt automatisch die Sprachsynthese.

## Setup (macOS)

```bash
xcode-select --install                 # falls nötig; Xcode 26 aus dem App Store
brew install xcodegen
gem install bundler && bundle install  # fastlane
pip3 install jsonschema                # Content-Validator

xcodegen generate                      # erzeugt Sprachduett.xcodeproj (App + Widget)
open Sprachduett.xcodeproj
```

Bauen und testen über die Kommandozeile:

```bash
swift test --package-path SprachduettKit
xcodebuild test -project Sprachduett.xcodeproj -scheme Sprachduett \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO SPRACHDUETT_CLOUDKIT=NO
bundle exec fastlane test
```

Ohne zweites Gerät: In der App unter Profil fünfmal auf „Version“ tippen → Entwickler → „Simulierter Partner“. Oder mit Startargument `-simulatedPartner` starten.

## Release (TestFlight)

- **CI**: `.github/workflows/testflight.yml` läuft bei Push auf `main` oder manuell. Es installiert Zertifikat und Profil aus den Repo-Secrets und ruft `fastlane beta` auf.
- **Lokal**: `ASC_KEY_ID=… ASC_ISSUER_ID=… ASC_KEY_PATH=~/AuthKey_….p8 bundle exec fastlane beta`. Das nutzt automatische Signierung.
- **Ohne Widget bauen**: `WITH_WIDGET=0 bundle exec fastlane beta`, solange die App Group noch nicht im Profil ist.
- **Jeder Push**: `.github/workflows/ci.yml` validiert den Content, testet den Fachkern und baut die App. Unit- und UI-Tests laufen im Simulator.

## ✅ Checkliste: manuelle Schritte

Bereits vorhanden: Team-ID `3YVJ6AK57U`, App-ID `de.timroot.sprachduett`, App-Record `6836831879`, CloudKit-Container `iCloud.de.timroot.sprachduett`. Außerdem die Repo-Secrets `ASC_KEY_P8`, `DIST_CERT_P12`, `DIST_CERT_PASSWORD` und `PROFILE` aus Version 1.

**GitHub**
- [ ] Claude-GitHub-App für `timr230903-hue/sprachduett` installieren: https://github.com/apps/claude/installations/select_target. Ohne sie kann Claude nicht pushen.
- [ ] Optional: Repo auf privat stellen (Settings → General → Danger Zone → Change visibility). Achtung: macOS-Runner kosten bei privaten Repos Actions-Minuten (Faktor 10).

**Xcode (lokal, einmalig)**
- [ ] Xcode → Settings → Accounts: Apple-ID mit Team `3YVJ6AK57U` anmelden.
- [ ] Projekt öffnen, Target *Sprachduett* → Signing & Capabilities: Team prüfen. Die Capabilities stehen in `Config/*.entitlements` (iCloud/CloudKit, Push, App Group).

**Apple Developer Portal** (https://developer.apple.com/account/resources)
- [ ] Identifiers → `de.timroot.sprachduett`: *iCloud (CloudKit)* mit Container `iCloud.de.timroot.sprachduett`, *Push Notifications* und neu *App Groups* mit `group.de.timroot.sprachduett` aktivieren.
- [ ] Identifiers → **+** → App IDs → `de.timroot.sprachduett.widget` (Beschreibung „Sprachduett Widget“) anlegen, *App Groups* → `group.de.timroot.sprachduett`.
- [ ] Identifiers → **+** → App Groups → `group.de.timroot.sprachduett`, falls noch nicht vorhanden.
- [ ] Profiles: App-Store-Profil der App neu erzeugen (damit es die App Group enthält). Dann ein App-Store-Profil für `de.timroot.sprachduett.widget` anlegen.
- [ ] Repo-Secrets aktualisieren (GitHub → Settings → Secrets and variables → Actions):
  - `PROFILE` = base64 des neuen App-Profils (`base64 -i App.mobileprovision | pbcopy`)
  - `WIDGET_PROFILE` = base64 des Widget-Profils
  - Ohne `WIDGET_PROFILE` baut CI automatisch ohne Widget.

**CloudKit Console** (https://icloud.developer.apple.com)
- [ ] Container `iCloud.de.timroot.sprachduett` → Development: Nach dem ersten Paaren existieren die Record-Typen `Member`, `Duel`, `DuelResult`, `StoryTurn` und `Nudge`.
- [ ] Vor einem App-Store-Release: Schema → *Deploy Schema Changes* nach Production. TestFlight nutzt bewusst Development (`icloud-container-environment`).

**App Store Connect** (https://appstoreconnect.apple.com)
- [ ] App „Sprachduett“ (6836831879) → TestFlight → Interne Tests: Gruppe anlegen, dich und deine Freundin (Apple-ID-E-Mail) einladen.
- [ ] Für externe Tester: Testinformationen ausfüllen und Beta-Review einreichen.
- [ ] Exportkonformität ist im Build hinterlegt (`ITSAppUsesNonExemptEncryption = NO`).

**Inhalte**
- [ ] Muttersprachler prüft `Content/th/*.json`. Geprüfte Einträge auf `"reviewed": true` setzen (in `tools/th_data.py`/`tools/th_story.py`, dann neu erzeugen).

## Paarung – so funktioniert's

1. Person A tippt im Duett-Tab auf „Einladung erstellen“ und schickt den Link per Nachricht.
2. Person B öffnet den Link auf ihrem iPhone, die App startet und nimmt die Freigabe an.
3. Sobald B beigetreten ist, sperrt die App den Link, damit niemand Drittes beitreten kann.

Datenschutz: Lernstand und Paar-Daten liegen im iCloud-Speicher von Person A, geteilt nur mit Person B. Es gibt kein Tracking und keinen eigenen Server.
