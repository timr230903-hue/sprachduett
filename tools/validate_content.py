#!/usr/bin/env python3
"""Prüft alle Content-Packs unter Content/.

- JSON-Schema jeder Datei (Content/schema/*.schema.json, fehlende/falsche Felder)
- doppelte IDs (Wörter, Sätze, Einheiten, Lektionen, Kapitel, Szenen, Entscheidungen, …)
- Verweise (Lektion → Wort/Satz, Satz → Wort, Kapitel → Kapitel, Ton-Beispiele)
- Anzahl Töne = Anzahl Silben der Umschrift, Tonzeichen passen zum Ton
- Satz = Verkettung der Tokens
- Story: Rollen wechseln A/B, jede Aufgabe hat eine richtige Antwort, Varianten-Flags existieren
- "reviewed" ist überall gesetzt (Zählung ungeprüfter Einträge)

Aufruf:  python3 tools/validate_content.py [--write-schemas] [--strict]
Exit-Code 1 bei Fehlern (mit --strict auch bei Warnungen).
"""
import argparse
import json
import pathlib
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[1]
CONTENT = ROOT / "Content"
SCHEMA_DIR = CONTENT / "schema"
TONES = ["mid", "low", "falling", "high", "rising", "level", "dipping", "neutral"]
MANDARIN = {"\u0304": "level", "\u0301": "rising", "\u030c": "dipping", "\u0300": "falling"}
KINDS = ["flashcard", "multipleChoice", "listenSelect", "wordOrder", "scriptRecognition",
         "toneDiscrimination", "cloze", "speakRepeat", "typeAnswer", "dictation", "translate", "dialogue",
         "letterSound", "trace"]
LEVELS = ["A0", "A1", "A2", "B1", "B2", "C1"]
MARKS = {"̀": "low", "̂": "falling", "́": "high", "̌": "rising"}

ID = {"type": "string", "pattern": r"^[A-Za-z0-9][A-Za-z0-9_.\-]*$"}
TEXT = {"type": "string", "minLength": 1}
OPT_TEXT = {"type": ["string", "null"]}


def obj(props, required=None):
    return {"type": "object", "additionalProperties": False, "properties": props,
            "required": required if required is not None else list(props)}


def wrap(key, item):
    return obj({"schemaVersion": {"type": "integer", "minimum": 1}, key: {"type": "array", "items": item}})


SCHEMAS = {
    "index": obj({
        "schemaVersion": {"type": "integer"}, "defaultPack": ID,
        "packs": {"type": "array", "minItems": 1, "items": obj({"id": ID, "path": TEXT, "title": TEXT, "flag": TEXT})},
    }),
    "manifest": obj({
        "id": ID, "schemaVersion": {"type": "integer", "minimum": 1},
        "version": {"type": "string", "pattern": r"^\d+\.\d+\.\d+$"},
        "language": TEXT, "languageName": TEXT, "locale": TEXT, "sourceLanguage": TEXT, "romanization": TEXT,
        "toneSystem": {"enum": ["thai", "mandarin", None]}, "hasTones": {"type": "boolean"}, "hasScript": {"type": "boolean"}, "scriptName": OPT_TEXT,
        "files": obj({"words": TEXT, "sentences": TEXT, "units": TEXT, "story": TEXT,
                      "tones": OPT_TEXT, "script": OPT_TEXT, "writing": OPT_TEXT}, ["words", "sentences", "units", "story"]),
        "reviewed": {"type": "boolean"},
    }, ["id", "schemaVersion", "version", "language", "languageName", "locale", "sourceLanguage", "romanization",
        "hasTones", "hasScript", "files", "reviewed"]),
    "words": wrap("words", obj({
        "id": ID, "script": TEXT, "romanization": TEXT,
        "tones": {"type": "array", "items": {"enum": TONES}},
        "meaning": TEXT, "category": TEXT, "note": OPT_TEXT, "audio": OPT_TEXT, "reviewed": {"type": "boolean"},
    })),
    "sentences": wrap("sentences", obj({
        "id": ID, "script": TEXT, "romanization": TEXT, "meaning": TEXT,
        "tokens": {"type": "array", "minItems": 1, "items": obj({"script": TEXT, "romanization": TEXT})},
        "wordIDs": {"type": "array", "items": ID}, "note": OPT_TEXT, "audio": OPT_TEXT, "reviewed": {"type": "boolean"},
    })),
    "units": wrap("units", obj({
        "id": ID, "order": {"type": "integer"}, "title": TEXT, "subtitle": TEXT, "icon": TEXT, "color": TEXT,
        "level": {"enum": LEVELS}, "goal": OPT_TEXT,
        "tip": {"oneOf": [{"type": "null"}, obj({"title": TEXT, "body": TEXT, "examples": {"type": "array", "items": obj({
            "script": TEXT, "romanization": TEXT, "meaning": TEXT})}})]},
        "dialogue": {"oneOf": [{"type": "null"}, obj({"title": TEXT, "setting": TEXT, "lines": {
            "type": "array", "minItems": 2, "items": obj({"role": {"enum": ["A", "B"]}, "script": TEXT,
                                                         "romanization": TEXT, "meaning": TEXT})}})]},
        "lessons": {"type": "array", "minItems": 1, "items": obj({
            "id": ID, "title": TEXT, "minutes": {"type": "integer", "minimum": 1, "maximum": 10},
            "wordIDs": {"type": "array", "items": ID},
            "sentenceIDs": {"type": "array", "items": ID},
            "exerciseTypes": {"type": "array", "minItems": 1, "items": {"enum": KINDS}},
            "characterIDs": {"type": "array", "items": ID},
        }, ["id", "title", "minutes", "wordIDs", "sentenceIDs", "exerciseTypes"])},
    }, ["id", "order", "title", "subtitle", "icon", "color", "lessons"])),
    "writing": wrap("prompts", obj({"id": ID, "level": {"enum": LEVELS}, "title": TEXT, "prompt": TEXT,
                                     "hints": {"type": "array", "items": TEXT}})),
    "tones": obj({
        "schemaVersion": {"type": "integer"},
        "tones": {"type": "array", "items": obj({
            "id": {"enum": TONES}, "name": TEXT, "nativeName": TEXT, "mark": TEXT, "description": TEXT,
            "contour": {"type": "array", "minItems": 3, "items": {"type": "number", "minimum": 0, "maximum": 1}},
            "exampleWordIDs": {"type": "array", "items": ID},
        })},
        "minimalPairs": {"type": "array", "items": obj({
            "id": ID, "items": {"type": "array", "minItems": 2, "items": obj({
                "script": TEXT, "romanization": TEXT, "tone": {"enum": TONES}, "meaning": TEXT})},
        })},
    }),
    "script": wrap("characters", obj({
        "id": ID, "character": TEXT, "name": TEXT, "kind": {"enum": ["consonant", "vowel", "toneMark", "letter", "character"]},
        "consonantClass": {"enum": ["low", "middle", "high", None]}, "sound": TEXT, "hint": TEXT,
    })),
    "story": wrap("chapters", obj({
        "id": ID, "order": {"type": "integer"}, "title": TEXT, "location": TEXT, "emoji": TEXT, "intro": TEXT,
        "unlock": obj({"type": {"enum": ["start", "afterChapter", "weeklyGoal"]}, "chapterID": {"type": ["string", "null"]}}),
        "reviewed": {"type": "boolean"},
        "scenes": {"type": "array", "minItems": 2, "items": obj({
            "id": ID, "role": {"enum": ["A", "B"]}, "title": TEXT, "narration": TEXT,
            "variants": {"type": "array", "items": obj({"flag": TEXT, "narration": TEXT})},
            "task": obj({"prompt": TEXT, "options": {"type": "array", "minItems": 2, "items": obj({
                "script": TEXT, "romanization": TEXT, "meaning": TEXT, "correct": {"type": "boolean"}})}}),
            "choices": {"type": "array", "items": obj({"id": ID, "text": TEXT, "flag": TEXT})},
            "outro": OPT_TEXT,
        })},
    })),
}


class Report:
    def __init__(self):
        self.errors, self.warnings = [], []

    def error(self, where, msg):
        self.errors.append(f"✗ {where}: {msg}")

    def warn(self, where, msg):
        self.warnings.append(f"⚠ {where}: {msg}")


def load(path, rep):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        rep.error(path.relative_to(ROOT), "Datei fehlt")
    except json.JSONDecodeError as e:
        rep.error(path.relative_to(ROOT), f"kein gültiges JSON ({e})")
    return None


def check_schema(name, data, where, rep):
    try:
        import jsonschema
    except ImportError:
        rep.warn(where, "jsonschema nicht installiert (pip install jsonschema) – nur Strukturprüfung")
        return
    validator = jsonschema.Draft202012Validator(SCHEMAS[name])
    for err in sorted(validator.iter_errors(data), key=lambda e: list(e.path)):
        path = "/".join(str(p) for p in err.path) or "(Wurzel)"
        rep.error(where, f"Schema {name} bei {path}: {err.message}")


def dupes(ids, kind, where, rep):
    seen = set()
    for i in ids:
        if i in seen:
            rep.error(where, f"doppelte {kind}-ID: {i}")
        seen.add(i)
    return seen


def syllable_tones(roman, system=None):
    marks = MANDARIN if system == "mandarin" else MARKS
    default = "neutral" if system == "mandarin" else "mid"
    out = []
    for part in roman.replace("-", " ").split():
        part = part.strip("?!.,…")
        if not any(c.isalpha() for c in part):
            continue
        tone = default
        for ch in unicodedata.normalize("NFD", part):
            if ch in marks:
                tone = marks[ch]
                break
        out.append(tone)
    return out


def validate_pack(entry, rep):
    folder = CONTENT / entry["path"]
    where = f"Content/{entry['path']}"
    manifest = load(folder / "manifest.json", rep)
    if manifest is None:
        return {}
    check_schema("manifest", manifest, f"{where}/manifest.json", rep)
    if manifest.get("id") != entry["id"]:
        rep.error(where, f"Manifest-ID {manifest.get('id')} ≠ Index-ID {entry['id']}")
    files = manifest.get("files", {})
    data = {}
    for key in ["words", "sentences", "units", "story", "tones", "script", "writing"]:
        name = files.get(key)
        if not name:
            continue
        d = load(folder / name, rep)
        if d is not None:
            check_schema(key, d, f"{where}/{name}", rep)
            data[key] = d
    words = data.get("words", {}).get("words", [])
    sentences = data.get("sentences", {}).get("sentences", [])
    units = data.get("units", {}).get("units", [])
    chapters = data.get("story", {}).get("chapters", [])

    word_ids = dupes([w.get("id") for w in words], "Wort", where, rep)
    sentence_ids = dupes([s.get("id") for s in sentences], "Satz", where, rep)
    dupes([u.get("id") for u in units], "Einheit", where, rep)
    dupes([l.get("id") for u in units for l in u.get("lessons", [])], "Lektion", where, rep)
    chapter_ids = dupes([c.get("id") for c in chapters], "Kapitel", where, rep)
    dupes([s.get("id") for c in chapters for s in c.get("scenes", [])], "Szene", where, rep)
    dupes([ch.get("id") for c in chapters for s in c.get("scenes", []) for ch in s.get("choices", [])], "Entscheidung", where, rep)
    if "script" in data:
        dupes([c.get("id") for c in data["script"].get("characters", [])], "Schriftzeichen", where, rep)
    if "tones" in data:
        dupes([p.get("id") for p in data["tones"].get("minimalPairs", [])], "Minimalpaar", where, rep)
    clash = word_ids & sentence_ids
    for i in sorted(clash):
        rep.error(where, f"ID {i} ist zugleich Wort und Satz")

    scripts = {}
    for w in words:
        wid = w.get("id")
        expected = syllable_tones(w.get("romanization", ""), manifest.get("toneSystem"))
        if not manifest.get("hasTones") and w.get("tones"):
            rep.error(f"{where}/words {wid}", "Töne angegeben, obwohl das Pack keine Töne hat")
        if manifest.get("hasTones") and expected != w.get("tones"):
            rep.error(f"{where}/words {wid}", f"Töne {w.get('tones')} passen nicht zur Umschrift „{w.get('romanization')}“ ({expected})")
        key = (w.get("script"), w.get("meaning"))
        if key in scripts:
            rep.warn(f"{where}/words {wid}", f"gleiche Schrift und Bedeutung wie {scripts[key]}")
        scripts[key] = wid

    for s in sentences:
        sid = s.get("id")
        tokens = s.get("tokens", [])
        joined = [sep.join(t.get("script", "") for t in tokens) for sep in ("", " ")]
        if s.get("script") not in joined:
            rep.error(f"{where}/sentences {sid}", "Schrift ≠ Verkettung der Tokens")
        if " ".join(t.get("romanization", "") for t in tokens) != s.get("romanization"):
            rep.error(f"{where}/sentences {sid}", "Umschrift ≠ Tokens mit Leerzeichen")
        for ref in s.get("wordIDs", []):
            if ref not in word_ids:
                rep.error(f"{where}/sentences {sid}", f"unbekannte Wort-ID {ref}")

    in_lessons = set()
    for u in units:
        for l in u.get("lessons", []):
            for ref in l.get("wordIDs", []):
                if ref not in word_ids:
                    rep.error(f"{where}/units {l.get('id')}", f"unbekannte Wort-ID {ref}")
                in_lessons.add(ref)
            for ref in l.get("sentenceIDs", []):
                if ref not in sentence_ids:
                    rep.error(f"{where}/units {l.get('id')}", f"unbekannte Satz-ID {ref}")
            if not l.get("wordIDs") and not l.get("characterIDs"):
                rep.error(f"{where}/units {l.get('id')}", "Lektion ohne Wörter und ohne Schriftzeichen")
            char_ids = {c.get("id") for c in data.get("script", {}).get("characters", [])}
            for ref in l.get("characterIDs", []) or []:
                if ref not in char_ids:
                    rep.error(f"{where}/units {l.get('id')}", f"unbekanntes Schriftzeichen {ref}")
            if not l.get("sentenceIDs") and not l.get("characterIDs"):
                rep.warn(f"{where}/units {l.get('id')}", "Lektion ohne Sätze (kein Satzbau/Lückentext)")
    missing = len(word_ids - in_lessons)
    if missing:
        rep.warn(where, f"{missing} Wörter kommen in keiner Lektion vor")

    if "tones" in data:
        for t in data["tones"].get("tones", []):
            for ref in t.get("exampleWordIDs", []):
                if ref not in word_ids:
                    rep.error(f"{where}/tones {t.get('id')}", f"unbekannte Wort-ID {ref}")
        for p in data["tones"].get("minimalPairs", []):
            for item in p.get("items", []):
                if syllable_tones(item.get("romanization", ""), manifest.get("toneSystem")) != [item.get("tone")]:
                    rep.error(f"{where}/tones {p.get('id')}", f"Ton von {item.get('romanization')} ≠ {item.get('tone')}")

    flags_so_far = set()
    for c in sorted(chapters, key=lambda c: c.get("order", 0)):
        cid = c.get("id")
        unlock = c.get("unlock", {})
        if unlock.get("type") in ("afterChapter", "weeklyGoal") and unlock.get("chapterID") not in chapter_ids:
            rep.error(f"{where}/story {cid}", f"Freischaltung verweist auf unbekanntes Kapitel {unlock.get('chapterID')}")
        previous = None
        for s in c.get("scenes", []):
            sid = s.get("id")
            if previous and s.get("role") == previous:
                rep.error(f"{where}/story {sid}", "Rolle wechselt nicht (A/B abwechselnd)")
            previous = s.get("role")
            if not any(o.get("correct") for o in s.get("task", {}).get("options", [])):
                rep.error(f"{where}/story {sid}", "Aufgabe ohne richtige Antwort")
            for v in s.get("variants", []):
                if v.get("flag") not in flags_so_far:
                    rep.error(f"{where}/story {sid}", f"Variante nutzt Flag {v.get('flag')}, das vorher nicht gesetzt wird")
            for ch in s.get("choices", []):
                flags_so_far.add(ch.get("flag"))
            if s.get("choices") and len(s["choices"]) < 2:
                rep.warn(f"{where}/story {sid}", "Entscheidung mit nur einer Option")

    unreviewed = sum(1 for x in words + sentences + chapters if x.get("reviewed") is False)
    return {"words": len(words), "sentences": len(sentences), "units": len(units),
            "lessons": sum(len(u.get("lessons", [])) for u in units), "chapters": len(chapters),
            "unreviewed": unreviewed}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--write-schemas", action="store_true", help="Schemas nach Content/schema schreiben")
    parser.add_argument("--strict", action="store_true", help="Warnungen als Fehler werten")
    args = parser.parse_args()
    if args.write_schemas:
        SCHEMA_DIR.mkdir(parents=True, exist_ok=True)
        for name, schema in SCHEMAS.items():
            doc = {"$schema": "https://json-schema.org/draft/2020-12/schema", "title": f"Sprachduett {name}", **schema}
            (SCHEMA_DIR / f"{name}.schema.json").write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n")
        print(f"Schemas geschrieben: {SCHEMA_DIR.relative_to(ROOT)}")

    rep = Report()
    index = load(CONTENT / "index.json", rep)
    if index is not None:
        check_schema("index", index, "Content/index.json", rep)
        ids = dupes([p.get("id") for p in index.get("packs", [])], "Pack", "Content/index.json", rep)
        if index.get("defaultPack") not in ids:
            rep.error("Content/index.json", "defaultPack ist kein bekanntes Pack")
        for entry in index.get("packs", []):
            stats = validate_pack(entry, rep)
            if stats:
                print(f"{entry['id']}: {stats['words']} Wörter, {stats['sentences']} Sätze, {stats['units']} Einheiten, "
                      f"{stats['lessons']} Lektionen, {stats['chapters']} Story-Kapitel – {stats['unreviewed']} ungeprüft")
    for w in rep.warnings:
        print(w)
    for e in rep.errors:
        print(e)
    failed = rep.errors or (args.strict and rep.warnings)
    print(f"\n{len(rep.errors)} Fehler, {len(rep.warnings)} Warnungen")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
