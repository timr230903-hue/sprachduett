#!/usr/bin/env python3
"""Erzeugt das Thai-Content-Pack `Content/th/` (Ausgangssprache Deutsch).

Quellen:
  tools/legacy/thai_v1.json   kuratierter Wortschatz der ersten App-Version (Paiboon)
  tools/th_data.py            neue Wörter, Sätze, Einheiten, Töne, Schrift
  tools/th_story.py           Story-Kapitel

Alle erzeugten Einträge tragen "reviewed": false, bis ein Muttersprachler sie geprüft hat.
Danach: python3 tools/validate_content.py
"""
import json
import pathlib
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import th_data  # noqa: E402
import th_story  # noqa: E402

OUT = ROOT / "Content" / "th"
LEGACY = ROOT / "tools" / "legacy" / "thai_v1.json"
PACK_VERSION = "1.0.0"
SCHEMA_VERSION = 1

MARKS = {"̀": "low", "̂": "falling", "́": "high", "̌": "rising"}


def syllables(roman: str):
    out = []
    for part in roman.replace("-", " ").split():
        part = part.strip("?!.,…")
        if any(ch.isalpha() for ch in part):
            out.append(part)
    return out


def tones(roman: str):
    result = []
    for syl in syllables(roman):
        tone = "mid"
        for ch in unicodedata.normalize("NFD", syl):
            if ch in MARKS:
                tone = MARKS[ch]
                break
        result.append(tone)
    return result


def nfc(s: str) -> str:
    return unicodedata.normalize("NFC", s)


def build_words():
    legacy = json.loads(LEGACY.read_text())
    words = []
    by_script = {}
    topic_items = {}
    for topic in legacy["topics"]:
        ids = []
        for item in topic["items"]:
            script = item["thai"]
            meaning = th_data.MEANING_FIX.get(script, item["german"])
            roman = nfc(th_data.ROMAN_FIX.get(script, item["roman"]))
            key = script
            if script in by_script:
                if script in th_data.KEEP_SECOND_MEANING and topic["id"] in th_data.KEEP_SECOND_MEANING[script]:
                    key = f"{script}#{topic['id']}"
                    meaning = th_data.KEEP_SECOND_MEANING[script][topic["id"]]
                else:
                    ids.append(by_script[script])
                    continue
            wid = "w-" + item["id"]
            word = {
                "id": wid,
                "script": script,
                "romanization": roman,
                "tones": tones(roman),
                "meaning": meaning,
                "category": topic["id"],
                "note": th_data.NOTES.get(script),
                "audio": None,
                "reviewed": False,
            }
            words.append(word)
            by_script[key] = wid
            if key == script:
                by_script[script] = wid
            ids.append(wid)
        topic_items[topic["id"]] = ids
    for cat, rows in th_data.NEW_WORDS.items():
        ids = []
        for n, (script, roman, meaning, *rest) in enumerate(rows, 1):
            if script in by_script:
                ids.append(by_script[script])
                continue
            roman = nfc(roman)
            wid = f"w-{cat}-{n:02d}"
            words.append({
                "id": wid,
                "script": script,
                "romanization": roman,
                "tones": tones(roman),
                "meaning": meaning,
                "category": cat,
                "note": rest[0] if rest else th_data.NOTES.get(script),
                "audio": None,
                "reviewed": False,
            })
            by_script[script] = wid
            ids.append(wid)
        topic_items[cat] = topic_items.get(cat, []) + [i for i in ids if i not in topic_items.get(cat, [])]
    return words, topic_items, by_script


def build_sentences(by_script):
    sentences = []
    per_unit = {}
    for unit_id, rows in th_data.SENTENCES.items():
        ids = []
        for n, (thai, roman, meaning) in enumerate(rows, 1):
            parts = thai.split("|")
            romans = nfc(roman).split()
            if len(parts) != len(romans):
                raise SystemExit(f"Token-Anzahl passt nicht: {thai} / {roman}")
            tokens = [{"script": s, "romanization": r} for s, r in zip(parts, romans)]
            word_ids = []
            for s in parts:
                if s in by_script and by_script[s] not in word_ids:
                    word_ids.append(by_script[s])
            sid = f"s-{unit_id}-{n:02d}"
            sentences.append({
                "id": sid,
                "script": "".join(parts),
                "romanization": " ".join(romans),
                "meaning": meaning,
                "tokens": tokens,
                "wordIDs": word_ids,
                "note": None,
                "audio": None,
                "reviewed": False,
            })
            ids.append((sid, word_ids))
        per_unit[unit_id] = ids
    return sentences, per_unit


def chunk(items, n):
    size, rest = divmod(len(items), n)
    out, start = [], 0
    for i in range(n):
        end = start + size + (1 if i < rest else 0)
        out.append(items[start:end])
        start = end
    return out


def build_units(topic_items, sentence_ids):
    assigned = set()
    units = []
    for order, spec in enumerate(th_data.UNITS, 1):
        pool = []
        for topic in spec["topics"]:
            for wid in topic_items[topic]:
                if wid not in assigned and wid not in pool:
                    pool.append(wid)
        assigned.update(pool)
        titles = spec["lessons"]
        groups = chunk(pool, len(titles))
        lessons = []
        for i, (title, group) in enumerate(zip(titles, groups), 1):
            kinds = ["flashcard", "multipleChoice", "listenSelect", "scriptRecognition"]
            if spec.get("tones") or i % 2 == 0:
                kinds.append("toneDiscrimination")
            kinds += ["wordOrder", "cloze", "speakRepeat"]
            lessons.append({
                "id": f"{spec['id']}-l{i}",
                "title": title,
                "minutes": 3 if len(group) <= 6 else 4 if len(group) <= 9 else 5,
                "wordIDs": group,
                "sentenceIDs": [],
                "exerciseTypes": kinds,
            })
        # Sätze der Einheit der Lektion mit der größten Wortüberschneidung zuordnen (bei Gleichstand die spätere).
        for sid, wids in sentence_ids.get(spec["id"], []):
            best, best_score = len(lessons) - 1, -1
            for li, lesson in enumerate(lessons):
                score = len(set(wids) & set(lesson["wordIDs"]))
                if score >= best_score:
                    best, best_score = li, score
            lessons[best]["sentenceIDs"].append(sid)
        # Jede Lektion bekommt mindestens einen Satz.
        for lesson in lessons:
            if not lesson["sentenceIDs"]:
                donor = max(lessons, key=lambda l: len(l["sentenceIDs"]))
                if len(donor["sentenceIDs"]) > 1:
                    lesson["sentenceIDs"].append(donor["sentenceIDs"].pop())
        units.append({
            "id": spec["id"],
            "order": order,
            "title": spec["title"],
            "subtitle": spec["subtitle"],
            "icon": spec["icon"],
            "color": spec["color"],
            "lessons": lessons,
        })
    return units


def write(name, payload):
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / name).write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n")


def main():
    words, topic_items, by_script = build_words()
    sentences, sentence_ids = build_sentences(by_script)
    units = build_units(topic_items, sentence_ids)
    write("manifest.json", {
        "id": "th-de",
        "schemaVersion": SCHEMA_VERSION,
        "version": PACK_VERSION,
        "language": "th",
        "languageName": "Thailändisch",
        "locale": "th-TH",
        "sourceLanguage": "de",
        "romanization": "Paiboon",
        "hasTones": True,
        "hasScript": True,
        "scriptName": "Thai-Schrift",
        "files": {
            "words": "words.json",
            "sentences": "sentences.json",
            "units": "units.json",
            "story": "story.json",
            "tones": "tones.json",
            "script": "script.json",
        },
        "reviewed": False,
    })
    write("words.json", {"schemaVersion": SCHEMA_VERSION, "words": words})
    write("sentences.json", {"schemaVersion": SCHEMA_VERSION, "sentences": sentences})
    write("units.json", {"schemaVersion": SCHEMA_VERSION, "units": units})
    write("tones.json", {"schemaVersion": SCHEMA_VERSION, **th_data.tones_payload(by_script)})
    write("script.json", {"schemaVersion": SCHEMA_VERSION, "characters": th_data.SCRIPT})
    write("story.json", {"schemaVersion": SCHEMA_VERSION, "chapters": th_story.chapters()})
    index_path = ROOT / "Content" / "index.json"
    index_path.write_text(json.dumps({
        "schemaVersion": SCHEMA_VERSION,
        "defaultPack": "th-de",
        "packs": [{"id": "th-de", "path": "th", "title": "Thailändisch", "flag": "🇹🇭"}],
    }, ensure_ascii=False, indent=2) + "\n")
    used = {w for u in units for l in u["lessons"] for w in l["wordIDs"]}
    print(f"Wörter: {len(words)} (in Lektionen: {len(used)}), Sätze: {len(sentences)}, "
          f"Einheiten: {len(units)}, Lektionen: {sum(len(u['lessons']) for u in units)}, "
          f"Kapitel: {len(th_story.chapters())}")


if __name__ == "__main__":
    main()
