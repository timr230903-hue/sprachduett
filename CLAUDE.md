# CLAUDE.md – Projektregeln Sprachduett

Architektur, Datenmodell und Meilensteine: `PLAN.md`. Setup und manuelle Schritte: `README.md`.

## Regeln

- Swift 6 Sprachmodus, iOS 17, nur iPhone. Keine Drittanbieter-Abhängigkeiten in der App.
- Fachlogik gehört in `SprachduettKit` (plattformneutral, ohne SwiftUI/CloudKit/SwiftData) und wird dort mit Swift Testing getestet.
- ViewModels: `@MainActor @Observable final class`. Views bleiben klein (Typchecker).
- Frameworks ohne vollständige Sendable-Annotationen mit `@preconcurrency import` einbinden. Closures, die auf fremden Threads laufen (Audio-Tap, Speech-Callbacks, Delegates), in `nonisolated` Funktionen erzeugen und per `Task { @MainActor in … }` zurückspringen.
- UI-Texte auf Deutsch über String Catalogs (`Localizable.xcstrings`); in Views `Text("…")`, außerhalb `String(localized:)`.
- Lerninhalte nur in `Content/<lang>/*.json`, nie im Code. Neue Inhalte mit `"reviewed": false`.
- Nach Content-Änderungen: `python3 tools/validate_content.py`.
- CloudKit: jede Person schreibt nur eigene Records (siehe PLAN.md). Neue Record-Typen in PLAN.md dokumentieren.
- Debug-Partner: `SimulatedCoupleSync`, in Einstellungen → Entwickler oder per Startargument `-simulatedPartner`.
- Keine Secrets ins Repo (`*.p8`, `*.p12`, Profile). Sie liegen als GitHub-Secrets.

## Befehle

```bash
# Projekt erzeugen (macOS, brew install xcodegen)
xcodegen generate                       # mit Widget (braucht App Group im Profil für Release)
xcodegen generate --spec project-base.yml   # ohne Widget

# Content
python3 tools/build_th_content.py       # erzeugt Content/th/*.json aus tools/th/*.py
python3 tools/validate_content.py       # prüft alle Packs

# Fachkern-Tests
swift test --package-path SprachduettKit

# App bauen + Unit- und UI-Tests im Simulator
xcodebuild test -project Sprachduett.xcodeproj -scheme Sprachduett \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO

# fastlane
bundle exec fastlane test
bundle exec fastlane beta               # braucht ASC_KEY_* (siehe README)

# Icon neu erzeugen
python3 tools/make_icon.py
```

## CI

- `.github/workflows/ci.yml`: jeder Push/PR → Content-Validierung, `swift test`, App-Build, Unit- + UI-Tests (Simulator, unsigniert).
- `.github/workflows/testflight.yml`: Push auf `main` oder manuell → fastlane `beta` (manuelle Signierung mit den Repo-Secrets) → TestFlight.

Die Entwicklungsumgebung von Claude Code ist Linux ohne Xcode; Kompilieren und Testen läuft über CI (`gh api repos/timr230903-hue/sprachduett/actions/runs`).
