#!/usr/bin/env python3
"""Erzeugt die Content-Packs Russisch (ru), Englisch (en) und Chinesisch (zh) aus tools/multi_data.py
und aktualisiert Content/index.json (alle Packs unter Content/*/manifest.json).

Danach: python3 tools/validate_content.py
"""
import json
import pathlib
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import multi_course as K  # noqa: E402
import multi_data as D  # noqa: E402
import writing_prompts  # noqa: E402

ALL_UNITS = D.UNITS + K.NEW_UNITS
ALL_SENTENCES = {**D.SENTENCES, **K.NEW_SENTENCES}

CONTENT = ROOT / "Content"
SCHEMA_VERSION = 1
PACK_VERSION = "1.0.0"
MANDARIN = {"̄": "level", "́": "rising", "̌": "dipping", "̀": "falling"}
FLAG_ORDER = ["th-de", "ru-de", "en-de", "zh-de"]


def nfc(s):
    return unicodedata.normalize("NFC", s)


def pinyin_tones(roman):
    out = []
    for part in roman.replace("-", " ").split():
        part = part.strip("?!.,…'")
        if not any(c.isalpha() for c in part):
            continue
        tone = "neutral"
        for ch in unicodedata.normalize("NFD", part):
            if ch in MANDARIN:
                tone = MANDARIN[ch]
                break
        out.append(tone)
    return out


def entry(lang, concept):
    key, de, ru, en, zh = concept
    if lang == "ru":
        return ru[0], ru[1]
    if lang == "en":
        return en, en
    return zh[0], nfc(zh[1])


def place(text, lang):
    for k, v in D.STORY_PLACES[lang].items():
        if isinstance(v, str):
            text = text.replace("{%s}" % k, v)
    return text


def build(lang):
    meta = D.LANGS[lang]
    out = CONTENT / lang
    out.mkdir(parents=True, exist_ok=True)
    words, by_script, units = [], {}, []
    for order, (uid, title, subtitle, icon, color, lesson_titles, concepts) in enumerate(ALL_UNITS, 1):
        ids = []
        for concept in concepts:
            script, roman = entry(lang, concept)
            wid = f"w-{lang}-{concept[0]}"
            words.append({
                "id": wid, "script": script, "romanization": roman,
                "tones": pinyin_tones(roman) if lang == "zh" else [],
                "meaning": concept[1], "category": uid, "note": None, "audio": None, "reviewed": False,
            })
            by_script.setdefault(script, wid)
            ids.append(wid)
        n = len(lesson_titles)
        size, rest = divmod(len(ids), n)
        groups, start = [], 0
        for i in range(n):
            end = start + size + (1 if i < rest else 0)
            groups.append(ids[start:end])
            start = end
        level = K.LEVELS[uid]
        advanced = level != "A1"
        dlg = K.DIALOGUES.get(uid)
        lessons = []
        for i, (lt, group) in enumerate(zip(lesson_titles, groups), 1):
            kinds = ["flashcard", "multipleChoice", "listenSelect"]
            if meta["hasScript"]:
                kinds.append("scriptRecognition")
            if meta["hasTones"] and i % 2 == 1:
                kinds.append("toneDiscrimination")
            kinds += ["typeAnswer", "wordOrder", "cloze"]
            if advanced:
                kinds += ["dictation", "translate"]
            if dlg and i == len(lesson_titles):
                kinds.append("dialogue")
            kinds.append("speakRepeat")
            lessons.append({"id": f"{lang}-{uid}-l{i}", "title": lt, "minutes": 3 if len(group) <= 4 else 4,
                            "wordIDs": group, "sentenceIDs": [], "exerciseTypes": kinds})
        tip = K.TIPS[lang].get(uid)
        dialogue = None
        if dlg:
            dlines = []
            for role, de, ru, en, zh in dlg[2]:
                s_, r_ = (ru if lang == "ru" else (en, en) if lang == "en" else (zh[0], nfc(zh[1])))
                dlines.append({"role": role, "script": s_, "romanization": r_, "meaning": de})
            dialogue = {"title": dlg[0], "setting": dlg[1], "lines": dlines}
        units.append({"id": f"{lang}-{uid}", "order": order, "title": title, "subtitle": subtitle,
                      "icon": icon, "color": color, "lessons": lessons, "level": level, "goal": K.GOALS[uid],
                      "tip": {"title": tip[0], "body": tip[1],
                              "examples": [{**e, "romanization": nfc(e["romanization"])} for e in tip[2]]} if tip else None,
                      "dialogue": dialogue})

    sentences = []
    for uid, rows in ALL_SENTENCES.items():
        unit = next(u for u in units if u["id"] == f"{lang}-{uid}")
        for n, (de, ru_t, ru_r, en_t, zh_t, zh_p) in enumerate(rows, 1):
            if lang == "ru":
                parts, romans = ru_t.split("|"), ru_r.split()
            elif lang == "en":
                parts = en_t.split("|")
                romans = list(parts)
            else:
                parts, romans = zh_t.split("|"), nfc(zh_p).split()
            if len(parts) != len(romans):
                raise SystemExit(f"[{lang}] Token-Anzahl passt nicht: {parts} / {romans}")
            joiner = "" if lang == "zh" else " "
            wids = []
            for p in parts:
                key = p.strip("?!.,;:？！。，")
                if key in by_script and by_script[key] not in wids:
                    wids.append(by_script[key])
            sid = f"s-{lang}-{uid}-{n:02d}"
            sentences.append({
                "id": sid, "script": joiner.join(parts), "romanization": " ".join(romans), "meaning": de,
                "tokens": [{"script": s, "romanization": r} for s, r in zip(parts, romans)],
                "wordIDs": wids, "note": None, "audio": None, "reviewed": False,
            })
            # auf die Lektionen der Einheit reihum verteilen
            lesson = unit["lessons"][(n - 1) % len(unit["lessons"])]
            lesson["sentenceIDs"].append(sid)

    for unit in units:
        pool = [sid for l in unit["lessons"] for sid in l["sentenceIDs"]]
        for i, lesson in enumerate(unit["lessons"]):
            if not lesson["sentenceIDs"] and pool:
                lesson["sentenceIDs"].append(pool[i % len(pool)])

    chapters = []
    places = D.STORY_PLACES[lang]
    for ci, (title, _loc, intro, unlock, scenes) in enumerate(D.STORY, 1):
        cid = f"{lang}-ch{ci}"
        kind, after = unlock
        chapter_scenes = []
        for si, (role, stitle, narration, prompt, options, choices, variants, outro) in enumerate(scenes, 1):
            opts = []
            for de, correct, tr in options:
                if lang == "ru":
                    s, r = tr["ru"]
                elif lang == "en":
                    s = r = tr["en"]
                else:
                    s, r = tr["zh"][0], nfc(tr["zh"][1])
                opts.append({"script": s, "romanization": r, "meaning": de, "correct": correct})
            chapter_scenes.append({
                "id": f"{cid}-s{si}", "role": role, "title": place(stitle, lang), "narration": place(narration, lang),
                "variants": [{"flag": f, "narration": place(t, lang)} for f, t in variants],
                "task": {"prompt": place(prompt, lang), "options": opts},
                "choices": [{"id": f"{cid}-s{si}-c{i}", "text": place(t, lang), "flag": f} for i, (t, f) in enumerate(choices, 1)],
                "outro": place(outro, lang) if outro else None,
            })
        chapters.append({
            "id": cid, "order": ci, "title": place(title, lang), "location": places[_loc], "emoji": places["E"][ci - 1],
            "intro": place(intro, lang),
            "unlock": {"type": kind, "chapterID": f"{lang}-ch{after}" if after else None},
            "scenes": chapter_scenes, "reviewed": False,
        })

    # Schrift-Kurs (A0)
    if lang in K.SCRIPT_LESSONS:
        a0_tip = K.TIPS[lang]["a0"]
        units.insert(0, {
            "id": f"{lang}-a0", "order": 0, "title": "Kyrillisch" if lang == "ru" else "Erste Schriftzeichen",
            "subtitle": "Buchstaben und Laute" if lang == "ru" else "Hanzi Schritt für Schritt",
            "icon": "character.book.closed.fill", "color": "deepblue", "level": "A0",
            "goal": "Ich kann die Schrift lesen und die Laute zuordnen.",
            "tip": {"title": a0_tip[0], "body": a0_tip[1],
                    "examples": [{**e, "romanization": nfc(e["romanization"])} for e in a0_tip[2]]},
            "dialogue": None,
            "lessons": [{"id": f"{lang}-{lid}", "title": t, "minutes": 4, "wordIDs": [], "sentenceIDs": [],
                         "exerciseTypes": ["trace", "letterSound"], "characterIDs": [f"ch-{lang}-{c}" for c in chars]}
                        for lid, t, chars in K.SCRIPT_LESSONS[lang]]})

    files = {"words": "words.json", "sentences": "sentences.json", "units": "units.json", "story": "story.json",
             "tones": None, "script": None, "writing": "writing.json"}

    def write(name, payload):
        (out / name).write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n")

    write("words.json", {"schemaVersion": SCHEMA_VERSION, "words": words})
    write("sentences.json", {"schemaVersion": SCHEMA_VERSION, "sentences": sentences})
    write("units.json", {"schemaVersion": SCHEMA_VERSION, "units": units})
    write("story.json", {"schemaVersion": SCHEMA_VERSION, "chapters": chapters})
    write("writing.json", writing_prompts.payload())
    if lang == "zh":
        files["tones"] = "tones.json"
        write("tones.json", {"schemaVersion": SCHEMA_VERSION,
                             "tones": [{"id": t["id"], "name": t["name"], "nativeName": t["nativeName"], "mark": t["mark"],
                                        "description": t["description"], "contour": t["contour"],
                                        "exampleWordIDs": [by_script[e] for e in t["examples"] if e in by_script]}
                                       for t in D.ZH_TONES],
                             "minimalPairs": [{"id": f"mp-zh-{pid}", "items": [
                                 {"script": s, "romanization": nfc(r), "tone": t, "meaning": m} for s, r, t, m in items]}
                                 for pid, items in D.ZH_MINIMAL]})
    if lang in ("ru", "zh"):
        files["script"] = "script.json"
        rows = D.RU_SCRIPT if lang == "ru" else D.ZH_SCRIPT
        chars = []
        for cid, c, sound, hint in rows:
            chars.append({"id": f"ch-{lang}-{cid}", "character": c, "name": c if lang == "ru" else sound,
                          "kind": "letter" if lang == "ru" else "character", "consonantClass": None,
                          "sound": sound, "hint": hint})
        write("script.json", {"schemaVersion": SCHEMA_VERSION, "characters": chars})
    manifest = {
        "id": meta["id"], "schemaVersion": SCHEMA_VERSION, "version": PACK_VERSION, "language": lang,
        "languageName": meta["languageName"], "locale": meta["locale"], "sourceLanguage": "de",
        "romanization": meta["romanization"], "toneSystem": meta["toneSystem"], "hasTones": meta["hasTones"],
        "hasScript": meta["hasScript"], "scriptName": meta["scriptName"], "files": files, "reviewed": False,
    }
    write("manifest.json", manifest)
    print(f"{meta['id']}: {len(words)} Wörter, {len(sentences)} Sätze, {len(units)} Einheiten, "
          f"{sum(len(u['lessons']) for u in units)} Lektionen, {len(chapters)} Kapitel")


def write_index():
    """Content/index.json aus allen vorhandenen Packs (Reihenfolge: Thai, Russisch, Englisch, Chinesisch)."""
    flags = {"th": "🇹🇭", "ru": "🇷🇺", "en": "🇬🇧", "zh": "🇨🇳"}
    packs = []
    for manifest_path in sorted(CONTENT.glob("*/manifest.json")):
        m = json.loads(manifest_path.read_text())
        packs.append({"id": m["id"], "path": manifest_path.parent.name, "title": m["languageName"],
                      "flag": flags.get(m["language"], "🏳️")})
    packs.sort(key=lambda p: FLAG_ORDER.index(p["id"]) if p["id"] in FLAG_ORDER else 99)
    (CONTENT / "index.json").write_text(json.dumps(
        {"schemaVersion": SCHEMA_VERSION, "defaultPack": "th-de", "packs": packs}, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    for lang in ("ru", "en", "zh"):
        build(lang)
    write_index()
