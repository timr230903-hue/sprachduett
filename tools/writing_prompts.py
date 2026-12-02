"""Schreibaufgaben (für alle Sprachen gleich). Der Partner korrigiert in der App."""

PROMPTS = [
    ("w-a1-1", "A1", "Stell dich vor", "Schreib 3–4 Sätze: Wie heißt du, woher kommst du, was machst du gern?",
     ["Name", "Herkunft", "ein Hobby"]),
    ("w-a1-2", "A1", "Meine Familie", "Beschreibe deine Familie in einigen kurzen Sätzen.", ["Eltern", "Geschwister", "Wer wohnt wo?"]),
    ("w-a1-3", "A1", "Mein Lieblingsessen", "Was isst und trinkst du gern? Was magst du nicht?", ["lecker", "scharf", "süß"]),
    ("w-a2-1", "A2", "Mein letztes Wochenende", "Was hast du letztes Wochenende gemacht? Benutze Vergangenheitsformen.",
     ["gestern", "schon", "mit wem?"]),
    ("w-a2-2", "A2", "Ein Date planen", "Lade deinen Partner zu einem Date ein: wann, wo, was macht ihr?", ["Uhrzeit", "Ort", "Idee"]),
    ("w-a2-3", "A2", "Meine Stadt", "Beschreibe deine Stadt und vergleiche sie mit einer anderen.", ["größer als", "schöner", "am besten"]),
    ("w-b1-1", "B1", "Meine schönste Reise", "Erzähl von deiner schönsten Reise: wohin, mit wem, was war besonders?",
     ["weil", "danach", "am Ende"]),
    ("w-b1-2", "B1", "Was ich an dir mag", "Schreib deinem Partner, was du an ihm oder ihr besonders magst – und warum.",
     ["ich denke", "weil", "für immer"]),
    ("w-b1-3", "B1", "Stadt oder Land?", "Wo möchtest du später wohnen? Begründe deine Meinung.", ["einerseits", "aber", "deshalb"]),
]


def payload():
    return {"schemaVersion": 1, "prompts": [
        {"id": i, "level": lvl, "title": t, "prompt": p, "hints": h} for i, lvl, t, p, h in PROMPTS]}
