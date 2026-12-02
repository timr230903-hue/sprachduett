"""Kursstruktur Thai: Stufen, Schrift-Kurs (A0), neue A2/B1-Einheiten, Tipps je Einheit, Dialoge.

Alles "reviewed": false – bitte muttersprachlich prüfen.
"""

# Stufe je bestehender Einheit
LEVELS = {
    "u01": "A1", "u02": "A1", "u03": "A1", "u04": "A1", "u05": "A1", "u06": "A1", "u07": "A1", "u08": "A1", "u09": "A1",
    "u10": "A2", "u11": "A2", "u12": "A2", "u13": "A2", "u14": "A2", "u15": "A2",
}

GOALS = {
    "u01": "Ich kann grüßen, danken und mich entschuldigen.",
    "u02": "Ich kann sagen, wer ich bin und woher ich komme.",
    "u03": "Ich kann zählen und Preise verstehen.",
    "u04": "Ich kann im Restaurant bestellen.",
    "u05": "Ich kann über meine Familie sprechen.",
    "u06": "Ich kann sagen, wie es mir geht.",
    "u07": "Ich kann nach dem Weg fragen und Taxi fahren.",
    "u08": "Ich kann meinem Partner liebe Dinge sagen.",
    "u09": "Ich kann auf dem Markt handeln.",
    "u10": "Ich kann Uhrzeit, Tage und Monate nennen.",
    "u11": "Ich kann Streetfood und Getränke bestellen.",
    "u12": "Ich kann ein Hotel buchen und Ausflüge planen.",
    "u13": "Ich kann über meinen Alltag sprechen.",
    "u14": "Ich kann in der Apotheke und im Notfall zurechtkommen.",
    "u15": "Ich höre und spreche die fünf Töne sicher.",
    "u16": "Ich kann über Vergangenes und Zukünftiges sprechen.",
    "u17": "Ich kann Dinge vergleichen und beschreiben.",
    "u18": "Ich kann Pläne machen und Verabredungen verschieben.",
    "u19": "Ich kann erzählen, begründen und meine Meinung sagen.",
}


def ex(script, roman, meaning):
    return {"script": script, "romanization": roman, "meaning": meaning}


TIPS = {
    "u01": ("Höflich mit ครับ und ค่ะ", "Thai hat Höflichkeitspartikel am Satzende. Männer sagen ครับ khráp, Frauen ค่ะ khâ (Aussage) und คะ khá (Frage). Ohne Partikel klingt man schnell schroff.",
            [ex("สวัสดีครับ", "sà-wàt-dii khráp", "Hallo (Mann)"), ex("ขอบคุณค่ะ", "khɔ̀ɔp-khun khâ", "Danke (Frau)")]),
    "u02": ("Ich ist nicht gleich ich", "Männer sagen ผม phǒm, Frauen meist ฉัน chǎn. Das Verb ändert sich nie – es gibt keine Konjugation. Oft lässt man das Pronomen ganz weg.",
            [ex("ผมชื่อเบน", "phǒm chʉ̂ʉ ben", "Ich heiße Ben."), ex("มาจากเยอรมนี", "maa jàak yəə-rá-má-nii", "(Ich) komme aus Deutschland.")]),
    "u03": ("Zahl + Zählwort", "Nach einer Zahl kommt ein Zählwort: Menschen คน khon, Gläser แก้ว gɛ̂ɛo, Flaschen ขวด khùat. Reihenfolge: Ding – Zahl – Zählwort.",
            [ex("น้ำสองขวด", "náam sɔ̌ɔng khùat", "zwei Flaschen Wasser"), ex("สามคน", "sǎam khon", "drei Personen")]),
    "u04": ("Bestellen mit เอา und ขอ", "เอา ao heißt „nehmen“, ขอ khɔ̌ɔ ist die höfliche Bitte „ich hätte gern“. Mit ไม่ mâi vor dem Adjektiv verneinst du: ไม่เผ็ด – nicht scharf.",
            [ex("ขอเมนูหน่อย", "khɔ̌ɔ mee-nuu nɔ̀i", "Die Karte bitte."), ex("เอาไม่เผ็ด", "ao mâi phèt", "Bitte nicht scharf.")]),
    "u05": ("Älter oder jünger?", "Geschwister unterscheidet man nach dem Alter: พี่ phîi (älter) und น้อง nɔ́ɔng (jünger). Diese Wörter benutzt man auch als freundliche Anrede.",
            [ex("พี่สาว", "phîi-sǎao", "ältere Schwester"), ex("น้องชาย", "nɔ́ɔng-chaai", "jüngerer Bruder")]),
    "u06": ("Gefühle mit ใจ", "Viele Gefühlswörter enthalten ใจ jai, das Herz: ดีใจ (gutes Herz = froh), เสียใจ (kaputtes Herz = traurig). Adjektive stehen ohne „sein“ direkt hinter dem Subjekt.",
            [ex("ฉันดีใจ", "chǎn dii-jai", "Ich bin froh."), ex("เขาเหนื่อย", "khǎo nʉ̀ai", "Er ist müde.")]),
    "u07": ("Fragen mit ไหม und ที่ไหน", "Ja/Nein-Fragen enden auf ไหม mǎi. Fragewörter stehen am Satzende: อยู่ที่ไหน – „ist wo?“.",
            [ex("ไกลไหม", "glai mǎi", "Ist es weit?"), ex("ห้องน้ำอยู่ที่ไหน", "hɔ̂ɔng-náam yùu thîi-nǎi", "Wo ist die Toilette?")]),
    "u08": ("Weich klingen mit นะ", "นะ ná am Satzende macht Sätze weich und liebevoll – perfekt unter Paaren. Kosenamen: ที่รัก thîi-rák (Schatz).",
            [ex("คิดถึงนะ", "khít-thʉ̌ng ná", "Ich vermisse dich."), ex("ฝันดีนะ", "fǎn-dii ná", "Träum süß.")]),
    "u09": ("Handeln mit Lächeln", "Beim Handeln hilft ลดหน่อยได้ไหม – „geht etwas günstiger?“. ไป bpai nach einem Adjektiv heißt „zu“: แพงไป – zu teuer.",
            [ex("แพงไป", "phɛɛng bpai", "zu teuer"), ex("ลดหน่อยได้ไหม", "lót nɔ̀i dâai mǎi", "Geht etwas Rabatt?")]),
    "u10": ("Die Thai-Uhr", "Thai zählt die Stunden in Tagesabschnitten: โมงเช้า morgens, บ่ายโมง nachmittags, โมงเย็น abends. Wochentage beginnen alle mit วัน wan.",
            [ex("แปดโมงเช้า", "bpɛ̀ɛt moong châao", "acht Uhr morgens"), ex("วันเสาร์", "wan-sǎo", "Samstag")]),
    "u11": ("Wie süß darf's sein?", "Getränke sind in Thailand oft sehr süß. หวานน้อย wǎan nɔ́ɔi heißt „wenig süß“, ไม่ใส่น้ำแข็ง „ohne Eis“.",
            [ex("ชาเย็นหวานน้อย", "chaa-yen wǎan nɔ́ɔi", "Thai-Eistee, wenig süß")]),
    "u12": ("Orte und Richtung", "ที่ thîi heißt „an, in“. อยู่ yùu bedeutet „sich befinden“: Das Hotel อยู่ใกล้ ist nah.",
            [ex("โรงแรมอยู่ใกล้", "roong-rɛɛm yùu glâi", "Das Hotel ist in der Nähe.")]),
    "u13": ("Verb an Verb", "Thai reiht Verben einfach aneinander: ไปซื้อ – gehen kaufen, มากิน – kommen essen. Bitten macht ช่วย … หน่อย höflich.",
            [ex("ช่วยปิดไฟหน่อย", "chûai bpìt fai nɔ̀i", "Mach bitte das Licht aus.")]),
    "u14": ("Schmerzen beschreiben", "ปวด bpùat + Körperteil = Schmerzen: ปวดหัว Kopfschmerzen, ปวดท้อง Bauchschmerzen. เจ็บ jèp heißt „tut weh“ (Verletzung).",
            [ex("ปวดท้อง", "bpùat thɔ́ɔng", "Bauchschmerzen")]),
    "u15": ("Fünf Töne, fünf Bedeutungen", "Dieselbe Silbe bedeutet je nach Ton etwas völlig anderes: ไม้ máai Holz, ใหม่ mài neu, ไม่ mâi nicht. Hör genau hin und übertreib die Tonkurve beim Üben ruhig.",
            [ex("ไม้ใหม่ไม่ไหม้", "máai mài mâi mâi", "Neues Holz brennt nicht.")]),
    "u16": ("Zeit ohne Konjugation", "Thai-Verben ändern sich nie. Die Zeit zeigen kleine Wörter: แล้ว lɛ́ɛo (schon, abgeschlossen) am Ende, จะ jà (wird) vor dem Verb, กำลัง gam-lang (gerade dabei) vor dem Verb, เคย khəəi (schon einmal).",
            [ex("กินแล้ว", "gin lɛ́ɛo", "(habe) schon gegessen"), ex("จะไป", "jà bpai", "werde gehen"), ex("กำลังทำ", "gam-lang tham", "bin gerade dabei")]),
    "u17": ("Vergleichen mit กว่า und ที่สุด", "Adjektiv + กว่า gwàa = „mehr … als“, Adjektiv + ที่สุด thîi-sùt = „am …-sten“. เหมือน mʉ̌an bedeutet „wie, gleich“.",
            [ex("ใหญ่กว่า", "yài gwàa", "größer als"), ex("อร่อยที่สุด", "à-rɔ̀i thîi-sùt", "am leckersten")]),
    "u18": ("Müssen, sollen, möchten", "ต้อง dtɔ̂ng (müssen), ควร khuan (sollten) und อยาก yàak (möchten) stehen vor dem Verb. ได้ไหม dâai mǎi am Ende macht eine höfliche Bitte daraus.",
            [ex("ต้องไป", "dtɔ̂ng bpai", "muss gehen"), ex("เลื่อนได้ไหม", "lʉ̂an dâai mǎi", "Können wir verschieben?")]),
    "u19": ("Sätze verbinden", "เพราะ phrɔ́ (weil), ถ้า … ก็ thâa … gɔ̂ɔ (wenn … dann), แต่ dtɛ̀ɛ (aber) und เลย ləəi (deshalb) machen aus kurzen Sätzen eine Erzählung. คิดว่า khít-wâa leitet deine Meinung ein.",
            [ex("ถ้าฝนตกก็อยู่บ้าน", "thâa fǒn-dtòk gɔ̂ɔ yùu bâan", "Wenn es regnet, bleiben wir zu Hause.")]),
    "a0-1": ("Mittelklasse-Konsonanten", "Thai-Konsonanten gehören zu drei Klassen. Die Klasse bestimmt zusammen mit Vokal und Tonzeichen den Ton. Mittelklasse ohne Tonzeichen: Mittelton. Jeder Konsonant hat ein Merkwort, z. B. ก ไก่ – „g wie Huhn“.",
             [ex("ก", "gɔɔ gài", "g – Huhn"), ex("ป", "bpɔɔ bplaa", "bp – Fisch")]),
    "a0-2": ("Hochklasse-Konsonanten", "Hochklasse-Konsonanten ohne Tonzeichen ergeben in offenen Silben den steigenden Ton – wie in ขา khǎa (Bein).",
             [ex("ข", "khɔ̌ɔ khài", "kh – Ei"), ex("ส", "sɔ̌ɔ sʉ̌a", "s – Tiger")]),
    "a0-3": ("Tiefklasse-Konsonanten", "Die größte Gruppe. Ohne Tonzeichen meist Mittelton (offene Silbe). Viele Laute gibt es doppelt – einmal hoch, einmal tief – mit verschiedenen Tonregeln.",
             [ex("ค", "khɔɔ khwaai", "kh – Büffel"), ex("ม", "mɔɔ máa", "m – Pferd")]),
    "a0-5": ("Vokale rund um den Konsonanten", "Thai-Vokale stehen vor, über, unter oder hinter dem Konsonanten – gesprochen wird trotzdem immer Konsonant zuerst. เ steht davor, wird aber danach gesprochen.",
             [ex("มา", "maa", "kommen"), ex("ไป", "bpai", "gehen")]),
    "a0-6": ("Tonzeichen", "Vier Tonzeichen stehen über dem Konsonanten. Welchen Ton sie ergeben, hängt von der Konsonantenklasse ab: ่ mái èek bei Tiefklasse → fallend, bei Mittelklasse → tief.",
             [ex("ไม่", "mâi", "nicht (fallend)"), ex("ไม้", "máai", "Holz (hoch)")]),
}

# Schrift-Kurs (A0): Lektionen aus script.json (IDs)
SCRIPT_LESSONS = [
    ("a0-1", "Mittelklasse", ["ch-ko", "ch-jo", "ch-do", "ch-dto", "ch-bo", "ch-bpo", "ch-o"]),
    ("a0-2", "Hochklasse", ["ch-kho", "ch-tho", "ch-pho", "ch-fo", "ch-sosuea", "ch-ho"]),
    ("a0-3", "Tiefklasse I", ["ch-khokhwai", "ch-ngo", "ch-cho", "ch-so", "ch-thothahan", "ch-no"]),
    ("a0-4", "Tiefklasse II", ["ch-phophan", "ch-fofan", "ch-mo", "ch-yo", "ch-ro", "ch-lo", "ch-wo"]),
    ("a0-5", "Vokale", ["ch-aa", "ch-ii", "ch-uu", "ch-ee", "ch-ae", "ch-oo", "ch-ai", "ch-am"]),
    ("a0-6", "Tonzeichen", ["ch-maiek", "ch-maitho", "ch-maitri", "ch-maijattawa"]),
]

# Neue Einheiten (A2/B1): id, Stufe, Titel, Untertitel, Symbol, Farbe, Lektionen, Wörter, Sätze
NEW_UNITS = [
    ("u16", "A2", "Gestern & morgen", "Zeit mit แล้ว, จะ, กำลัง", "clock.arrow.circlepath", "lagoon",
     ["Schon & noch nicht", "Werden", "Gerade dabei", "Früher & bald"], [
        ("แล้ว", "lɛ́ɛo", "schon, bereits (abgeschlossen)"),
        ("จะ", "jà", "werden (Zukunft)"),
        ("กำลัง", "gam-lang", "gerade dabei (Verlaufsform)"),
        ("ยังไม่", "yang mâi", "noch nicht"),
        ("เพิ่ง", "phə̂ng", "gerade erst"),
        ("อาทิตย์หน้า", "aa-thít nâa", "nächste Woche"),
        ("อาทิตย์ที่แล้ว", "aa-thít thîi lɛ́ɛo", "letzte Woche"),
        ("ปีหน้า", "bpii nâa", "nächstes Jahr"),
        ("เมื่อก่อน", "mʉ̂a-gɔ̀ɔn", "früher"),
        ("เรียน", "rian", "lernen, studieren"),
        ("เร็วๆนี้", "reo reo níi", "bald"),
    ], [
        ("ผม|กิน|ข้าว|แล้ว", "phǒm gin khâao lɛ́ɛo", "Ich habe schon gegessen. (Mann spricht)"),
        ("พรุ่งนี้|เรา|จะ|ไป|ทะเล", "phrûng-níi rao jà bpai thá-lee", "Morgen fahren wir ans Meer."),
        ("เขา|กำลัง|ทำอาหาร", "khǎo gam-lang tham-aa-hǎan", "Er kocht gerade."),
        ("ฉัน|ยัง|ไม่|เคย|ไป|เชียงใหม่", "chǎn yang mâi khəəi bpai chiang-mài", "Ich war noch nie in Chiang Mai."),
        ("เพิ่ง|ตื่น", "phə̂ng dtʉ̀ʉn", "Ich bin gerade erst aufgewacht."),
        ("อาทิตย์หน้า|จะ|เรียน|ภาษาไทย", "aa-thít-nâa jà rian phaa-sǎa-thai", "Nächste Woche lerne ich Thai."),
    ]),
    ("u17", "A2", "Vergleichen", "Größer, besser, am schönsten", "chart.bar.fill", "orchid",
     ["Mehr als", "Am meisten", "Gleich & anders", "Beschreiben"], [
        ("กว่า", "gwàa", "als (Vergleich)"),
        ("ที่สุด", "thîi-sùt", "am meisten, am …-sten"),
        ("เหมือน", "mʉ̌an", "wie, gleich wie"),
        ("ต่าง", "dtàang", "anders, verschieden"),
        ("เท่ากัน", "thâo-gan", "gleich viel"),
        ("ดีกว่า", "dii gwàa", "besser"),
        ("น่าสนใจ", "nâa-sǒn-jai", "interessant"),
        ("ดอกไม้", "dɔ̀ɔk-máai", "Blume"),
        ("ภาษาอังกฤษ", "phaa-sǎa ang-grìt", "Englisch (Sprache)"),
        ("สูง", "sǔung", "groß (Körper), hoch"),
    ], [
        ("กรุงเทพ|ใหญ่|กว่า|เชียงใหม่", "grung-thêep yài gwàa chiang-mài", "Bangkok ist größer als Chiang Mai."),
        ("ส้มตำ|อร่อย|ที่สุด", "sôm-dtàm à-rɔ̀i thîi-sùt", "Som Tam ist am leckersten."),
        ("เธอ|สวย|เหมือน|ดอกไม้", "thəə sǔai mʉ̌an dɔ̀ɔk-máai", "Du bist schön wie eine Blume."),
        ("ภาษาไทย|ยาก|กว่า|ภาษาอังกฤษ", "phaa-sǎa-thai yâak gwàa phaa-sǎa-ang-grìt", "Thai ist schwerer als Englisch."),
        ("อันนี้|ดีกว่า", "an-níi dii-gwàa", "Das hier ist besser."),
        ("ฉัน|ชอบ|ทะเล|ที่สุด", "chǎn chɔ̂ɔp thá-lee thîi-sùt", "Ich mag das Meer am liebsten."),
    ]),
    ("u18", "A2", "Pläne & Verabredungen", "Müssen, sollen, verschieben", "calendar", "coral",
     ["Zeit haben", "Müssen & sollen", "Verabreden", "Verschieben"], [
        ("ต้อง", "dtɔ̂ng", "müssen"),
        ("ควร", "khuan", "sollte"),
        ("นัด", "nát", "sich verabreden, Termin"),
        ("ยกเลิก", "yók-lə̂ək", "absagen"),
        ("เลื่อน", "lʉ̂an", "verschieben"),
        ("วางแผน", "waang-phɛ̌ɛn", "planen"),
        ("พัก", "phák", "Pause machen, sich ausruhen"),
        ("บ้าง", "bâang", "ein bisschen, mal"),
        ("เสาร์นี้", "sǎo níi", "diesen Samstag"),
    ], [
        ("เสาร์นี้|ว่าง|ไหม", "sǎo-níi wâang mǎi", "Hast du diesen Samstag Zeit?"),
        ("เรา|ต้อง|ไป|สนามบิน|เช้า", "rao dtɔ̂ng bpai sà-naam-bin châao", "Wir müssen früh zum Flughafen."),
        ("อยาก|จะ|ไป|ดูหนัง", "yàak jà bpai duu-nǎng", "Ich möchte gern einen Film schauen."),
        ("นัด|กัน|กี่|โมง", "nát gan gìi moong", "Um wie viel Uhr treffen wir uns?"),
        ("ขอ|เลื่อน|เป็น|พรุ่งนี้|ได้ไหม", "khɔ̌ɔ lʉ̂an bpen phrûng-níi dâai-mǎi", "Können wir es auf morgen verschieben?"),
        ("เรา|ควร|พัก|บ้าง", "rao khuan phák bâang", "Wir sollten mal eine Pause machen."),
    ]),
    ("u19", "B1", "Erzählen & Meinung", "Weil, wenn, aber, deshalb", "text.bubble.fill", "deepblue",
     ["Ich denke …", "Weil & deshalb", "Wenn … dann", "Erzählen"], [
        ("คิดว่า", "khít-wâa", "denken, dass; finden"),
        ("เพราะ", "phrɔ́", "weil"),
        ("ถ้า", "thâa", "wenn, falls"),
        ("ก็", "gɔ̂ɔ", "dann, auch"),
        ("แต่", "dtɛ̀ɛ", "aber"),
        ("เลย", "ləəi", "deshalb; wirklich"),
        ("อาจจะ", "àat-jà", "vielleicht"),
        ("แน่นอน", "nɛ̂ɛ-nɔɔn", "natürlich, sicher"),
        ("ประสบการณ์", "bprà-sòp-gaan", "Erfahrung"),
        ("เล่า", "lâo", "erzählen"),
        ("เรื่อง", "rʉ̂ang", "Geschichte, Thema"),
        ("ความคิดเห็น", "khwaam-khít-hěn", "Meinung"),
    ], [
        ("ฉัน|คิดว่า|ภาษาไทย|สนุก", "chǎn khít-wâa phaa-sǎa-thai sà-nùk", "Ich finde, Thai macht Spaß."),
        ("ผม|เรียน|ภาษาไทย|เพราะ|รัก|คุณ", "phǒm rian phaa-sǎa-thai phrɔ́ rák khun", "Ich lerne Thai, weil ich dich liebe."),
        ("ถ้า|ฝนตก|เรา|ก็|อยู่|บ้าน", "thâa fǒn-dtòk rao gɔ̂ɔ yùu bâan", "Wenn es regnet, bleiben wir zu Hause."),
        ("เมื่อวาน|เหนื่อย|มาก|เลย|นอน|เร็ว", "mʉ̂a-waan nʉ̀ai mâak ləəi nɔɔn reo", "Gestern war ich sehr müde, deshalb bin ich früh schlafen gegangen."),
        ("อาจจะ|ไป|พรุ่งนี้", "àat-jà bpai phrûng-níi", "Vielleicht gehen wir morgen."),
        ("เล่า|เรื่อง|ให้|ฟัง|หน่อย", "lâo rʉ̂ang hâi fang nɔ̀i", "Erzähl mir mal eine Geschichte."),
    ]),
]

# Dialoge: Einheit → Szene aus dem Altbestand (tools/legacy/thai_v1.json)
DIALOGUES = {
    "u01": "begruessung", "u02": "kennenlernen", "u03": "souvenir", "u04": "restaurant", "u07": "taxi",
    "u08": "verabredung", "u09": "markt", "u10": "bahn", "u11": "streetfood", "u12": "hotel",
    "u13": "fruehstueck", "u14": "apotheke", "u15": "ausflug", "u16": "cafe", "u17": "groesse", "u18": "weg",
}

DIALOGUE_FIXES = {"phaeng": "phɛɛng", "kâao-sìp": "gâao-sìp"}
