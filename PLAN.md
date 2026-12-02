# Sprachduett – Plan

Spielerische Sprachlern-App für Paare. Zwei iPhones, zwei Apple-IDs, ein gemeinsamer Lernstand. Erste Sprache Thai (Ausgangssprache Deutsch). Weitere Sprachen kommen als Content-Pack dazu.

Version 2 ist ein Neubau nach der Spezifikation vom 02.12.2026. Bundle-ID, Team, CloudKit-Container und App-Store-Eintrag der ersten Version bleiben erhalten. Die alte Codebasis liegt in der Git-Historie (bis `e0f02d4`), ihr kuratierter Thai-Wortschatz wurde ins neue Pack übernommen.

## Eckdaten

| Thema | Entscheidung |
|---|---|
| Sprache, UI | Swift 6 (Sprachmodus 6), SwiftUI, iOS 17+, nur iPhone, Hochformat, Light + Dark |
| Architektur | MVVM mit `@Observable`. ViewModels sind `@MainActor`, Fachlogik sind reine Werttypen im Paket `SprachduettKit` |
| Lokal | SwiftData (Profil, Kartenstand, Tage, Lektionen, Erfolge, Pokale) |
| Paar-Sync | CloudKit, Custom Zone + zonenweiter `CKShare`, `CKDatabaseSubscription` (stille Pushes) |
| Aussprache | `AVSpeechSynthesizer` th-TH; `AudioProvider` bevorzugt gebündelte Dateien `Content/<lang>/audio/<id>.m4a` |
| Spracherkennung | `SFSpeechRecognizer` th-TH; nicht verfügbar oder nicht erlaubt → Übung wird übersprungen |
| SRS | SM-2-Variante mit vier Bewertungen (Nochmal/Schwer/Gut/Leicht) |
| Projekt | XcodeGen (`project.yml`), lokales Swift Package `SprachduettKit` |
| Tests | Swift Testing (Paket + App-Unit-Tests), XCUITest-Smoke-Tests |
| CI/Release | GitHub Actions (macOS), fastlane `beta` mit App-Store-Connect-API-Key → TestFlight |
| IDs | Team `3YVJ6AK57U`, Bundle `de.timroot.sprachduett`, Container `iCloud.de.timroot.sprachduett`, App-ID `6836831879` |

## Module

```
SprachduettKit/                     Swift Package, plattformneutral, voll getestet
  Sources/DuettContent/             Content-Schema (Codable), Loader, Ton-Logik, Übungsgenerator
  Sources/DuettCore/                SRS, XP/Level, Streaks, Wochen-Duell, Handicap, Duell-Challenge,
                                    Story-Engine, Erfolge, Paar-Snapshot (Sync-Werttypen), Widget-Snapshot
Sprachduett/                        App-Target
  App/                              Einstieg, AppDelegate (Push, Share-Annahme), Abhängigkeiten
  Persistence/                      SwiftData-Modelle + Repository (Mapping auf Kit-Werttypen)
  Sync/                             CoupleSyncing-Protokoll, CloudKit-Implementierung, Simulierter Partner
  Services/                         Sprache (TTS, Audio, Erkennung), Notifications, Haptik/Sound, Widget-Brücke
  DesignSystem/                     Farben, Typo, Karten, Buttons, Avatare (Vektor), Animationen
  Features/                         Onboarding, Pfad, Lektion/Übungen, Auffrischen, Duett, Duell,
                                    Story, Couch, Pokale/Erfolge, Einstellungen, Debug
SprachduettWidget/                  WidgetKit-Extension (liest Snapshot aus App Group)
Content/<lang>/                     Versionierte JSON-Content-Packs
Content/schema/                     JSON-Schemas
tools/                              Content-Generator, Validator, Icon-Generator
fastlane/                           Fastfile, Appfile
```

Abhängigkeitsrichtung: Features → Services/Sync/Persistence → DuettCore → DuettContent. Kit kennt weder SwiftUI noch CloudKit.

## Content-Pack (`Content/th/`)

| Datei | Inhalt |
|---|---|
| `manifest.json` | `id`, `version`, `schemaVersion`, Sprache (`th-TH`), Quellsprache (`de`), Umschrift-System, Ton-System, Dateiliste |
| `words.json` | Wörter/Phrasen: `id`, `script`, `romanization`, `tones[]` (je Silbe), `meaning`, `category`, `notes?`, `audio?`, `reviewed` |
| `sentences.json` | Sätze: `id`, `script`, `romanization`, `meaning`, `tokens[]` (für Satzbau), `wordIDs[]`, `reviewed` |
| `units.json` | Einheiten → Lektionen: `id`, `title`, `icon`, `lessons[]` mit `wordIDs`, `sentenceIDs`, `exerciseTypes`, `minutes` |
| `story.json` | Kapitel → Szenen (abwechselnd Rolle A/B), Aufgaben, Entscheidungen mit Flags, Freischaltregeln |
| `tones.json` | Die fünf Töne mit Tonkurve (normierte Punkte) und Beispielwörtern |
| `script.json` | Thai-Schriftzeichen für „Schrift erkennen“ |

Neue Sprache = neuer Ordner `Content/<code>/` mit eigenem Manifest. Die App liest `Content/index.json` und lädt das aktive Pack. Ton- und Schriftübungen erscheinen nur, wenn das Manifest sie anbietet. `tools/validate_content.py` prüft Schema, doppelte IDs, fehlende Felder, Verweise und Ton-/Silbenzahl.

## Lokales Datenmodell (SwiftData)

| Modell | Felder |
|---|---|
| `LearnerProfile` | id, name, avatar, dailyGoalMinutes, reminderHour/Minute, particleStyle, showRomanization, handicapEnabled, memberID, createdAt |
| `CardProgress` | itemID, ease, intervalDays, repetitions, lapses, dueDate, lastReviewed |
| `LessonRecord` | lessonID, completedAt, bestScore, timesCompleted |
| `DayRecord` | dayKey (yyyy-MM-dd), xp, seconds, lessons, reviews |
| `AchievementRecord` | achievementID, earnedAt |
| `TrophyRecord` | id, kind, weekKey/duelID, title, earnedAt |

Der Paarstand (Partner, Duelle, Story-Züge, Stupser) wird als `CoupleSnapshot` (Codable) in Application Support zwischengespeichert, weil er aus CloudKit stammt.

## CloudKit-Datenmodell

Container `iCloud.de.timroot.sprachduett`. Der einladende Partner (Rolle A) legt in seiner **privaten** Datenbank die Zone `Couple-<UUID>` an und teilt sie zonenweit per `CKShare(recordZoneID:)` (Rechte: lesen + schreiben). Partner B nimmt den Link an; die Zone erscheint in seiner **geteilten** Datenbank. Jede Person schreibt nur ihre eigenen Records (bzw. reine Anhänge-Records), daher gibt es keine Schreibkonflikte.

| Record-Typ | recordName | Felder | Schreiber |
|---|---|---|---|
| `cloudkit.share` | (systemseitig) | Titel „Sprachduett“ | A |
| `Member` | `member-<memberID>[-<packID>]` | memberID, role (A/B), displayName, avatar, dailyGoalMinutes, totalXP, weekKey, weekXP, streak, lastActiveDay, activeDays (String-Liste, 60 Tage), unitsCompleted, handicapEnabled, updatedAt | jeweils selbst |
| `Duel` | `duel-<UUID>` | duelID, createdBy, seed, packVersion, lessonIDs (Liste), createdAt | Herausforderer |
| `DuelResult` | `duelresult-<duelID>-<memberID>` | duelID, memberID, correct, total, durationMs, answers (Int-Liste), finishedAt | jeweils selbst |
| `StoryTurn` | `story-<chapterID>-<sceneID>` | chapterID, sceneID, memberID, choiceID?, completedAt | wer am Zug ist |
| `Nudge` | `nudge-<UUID>` | fromMemberID, toMemberID, kind, message, createdAt | Absender |

Mehrsprachigkeit: `Member`, `Duel` und `StoryTurn` tragen ein Feld `packID` (Thai ohne Suffix im recordName, z. B. `member-<id>-ru-de`, `story-zh-de-<kapitel>-<szene>`). Lokal hat jede Sprache einen eigenen SwiftData-Speicher (`Progress-<packID>.store`, Thai: Standardspeicher); Name, Figur und Erinnerung werden als `SharedProfile` in UserDefaults gespiegelt.

Abgeleitete Werte (nie gespeichert, aus Records berechnet): Paar-Streak, Wochen-Duell-Sieger, gemeinsames Wochenziel, Story-Stand.

Benachrichtigungen: A abonniert seine private, B seine geteilte Datenbank mit je einer `CKDatabaseSubscription` (`shouldSendContentAvailable`). Der stille Push weckt die App, sie holt mit `databaseChanges`/`recordZoneChanges` (Change-Tokens) die Änderungen und zeigt bei neuen `Nudge`/`Duel`/`StoryTurn` eine lokale Benachrichtigung. (`CKQuerySubscription` gibt es in der geteilten Datenbank nicht.)

Debug: `SimulatedCoupleSync` implementiert dasselbe Protokoll und spielt einen Partner („Mali“), der lernt, Duelle annimmt, Story-Szenen löst und zurückstupst.

## Spielmechanik

- **XP**: richtige Antwort 10, Lektion fertig +20, fehlerfrei +10, Auffrischen 5 je Karte, Duell 2 je richtige Antwort, Story-Szene 25.
- **Level**: Level n braucht insgesamt `50·n·(n+1)` XP.
- **Streak**: Tag zählt, wenn mindestens eine Lektion oder fünf Wiederholungen. Paar-Streak zählt nur Tage, an denen beide gelernt haben; der heutige Tag bricht nichts ab, solange er läuft.
- **Wochen-Duell**: ISO-Woche (Mo–So). Handicap (optional): wer zurückliegt (Gesamt-XP), bekommt einen Bonus-Faktor auf die Wochen-XP (bis +50 %, abhängig vom Abstand). Sieg → Pokal.
- **Duell-Challenge**: identische 10 Fragen aus Seed + Lektionen, die beide freigeschaltet haben. Ergebnis wird verglichen, sobald beide gespielt haben.
- **Gemeinsames Wochenziel**: Summe der Wochen-XP ≥ Ziel (aus den Tageszielen beider) → Bonus-Kapitel in der Story wird freigeschaltet.
- **Story-Koop**: Kapitel-Szenen abwechselnd A/B. Entscheidungen setzen Flags; spätere Szenen können Varianten je Flag haben.
- **Couch-Modus**: ein Gerät, zwei Namen, abwechselnd Fragen, keine Wertung.

## Meilensteine

1. Projektgerüst + Build läuft (XcodeGen, Paket, CI auf macOS)
2. Content-Schema + Thai-Content + Validator
3. Lektionen & Übungen (8 Übungstypen, Pfad)
4. SRS + Streaks/XP lokal
5. CloudKit-Paarung & Sync (+ Simulierter Partner)
6. Duell, Story-Koop, Anstupsen
7. Widget & Notifications
8. Polishing, Icon, Tests
9. fastlane + TestFlight

Nach jedem Meilenstein: CI (Paket-Tests, App-Build, UI-Smoke-Tests) grün, dann Commit + Push.
