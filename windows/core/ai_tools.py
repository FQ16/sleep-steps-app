# -*- coding: utf-8 -*-
"""ذكاء ENE المدمج داخل ENERGY: يعمل فورًا عند أول فتح.

كل أدوات الذكاء هنا مدمجة في التطبيق نفسه وتعمل على الجهاز مباشرة:
تلخيص استخلاصي، نقاط رئيسية، تعاريف، أسئلة من النص، شرح مبسط
ومفصل، إعادة صياغة بقواعد لغوية، تصحيح إملائي وترقيمي، صياغة
بريد وعناوين وإكمال كتابة من محتوى النص، تصنيف وتسمية، بحث
دلالي خفيف، محادثة استخلاصية عن ملف، وفهم طلب عربي وإنجليزي
وتوجيهه للأدوات وتنفيذه. لا تحميل ولا تثبيت ولا إعداد ولا خادم،
ولا يرفع أي ملف أو نص إلى أي سحابة أبدًا.
"""
import math, re, shutil
from collections import Counter
from pathlib import Path

from .common import out_path, result, require_file
from .preset_tools import read_document_text, write_document

APP_NAME = "ENERGY"
ASSISTANT_NAME = "ENE"

def _write(out_dir, slug, content, message=None, extra=None):
    p = out_path(out_dir, slug + ".txt")
    p.write_text(str(content), encoding="utf-8")
    return result([p], message if message is not None else str(content)[:600], extra or {})

# ------------------------------------------- ENE مدمج يعمل الآن، صفر إعداد
def ai_status_text(lang="ar"):
    if lang == "en":
        return "Your personal assistant is built in and ready now."
    return "مساعدك الشخصي مدمج ويعمل الآن"

GUIDE_AR = """ENE
مساعدك الشخصي
مدمج داخل التطبيق ويعمل الآن.

لا تحتاج تحميل أي شيء ولا تثبيت ولا إعداد خادم.
افتح التطبيق واطلب من مساعدك مباشرة، وكل شيء يبقى على جهازك.

ما يفعله مساعدك الشخصي فورًا:
التلخيص، النقاط الرئيسية، التعاريف، أسئلة الاختبار والبطاقات،
الشرح المبسط والمفصل، إعادة الصياغة بأنماط، التصحيح اللغوي،
صياغة البريد، أفكار العناوين، إكمال الكتابة، التصنيف والتسمية
الذكية، كشف المكررات بالمعنى، البحث الدلالي في مكتبتك،
المحادثة عن ملفك من داخل نصه، وفهم طلبك وتنفيذه بالأدوات.

ملفاتك ونصوصك لا ترفع إلى أي سحابة أبدًا.
"""

GUIDE_EN = """ENE
Your personal assistant
Built into the app and working now.

Nothing to download, install, or configure. Open the app and ask
your assistant directly. Everything stays on your device.

What your personal assistant does immediately:
summaries, key points, definitions, quiz questions and flashcards,
simple and detailed explanations, rewriting in several tones,
language correction, email drafting, title ideas, writing
continuation, smart classification and naming, meaning duplicates,
semantic search in your library, chatting about your file from its
own text, and understanding your request and executing it.

Your files and texts are never uploaded to any cloud.
"""

def ene_guide(out_dir, lang="ar", slug="ai-guide"):
    text = GUIDE_EN if lang == "en" else GUIDE_AR
    return _write(out_dir, slug, text, text[:600], {"value": text})

def ene_status_tool(out_dir, slug="ai-status"):
    text = ai_status_text("ar") + "\n" + ai_status_text("en") + "\n\n" + GUIDE_AR
    return _write(out_dir, slug, text, ai_status_text("ar"),
                  {"available": True, "engine": "built-in", "value": text})

# ------------------------------------------------------- معالجة نص مدمجة
STOPWORDS = set("""في من إلى على عن أن إن ما لا لم لن هو هي كان كانت يكون تكون هذا هذه ذلك تلك
التي الذي ما مع عند لدى بين غير كل أي بعد قبل عند لدى نحو دون لدى له لها به بها فيه فيها
منه منها عليه عليها إليه إليها وأما أو ثم بل لكن حتى إذا لو لولا كي لكي حتى منذ مذ
the a an and or of to in on for with is are was were be been it its this that these those
as at by from not no yes if then than so such into over under between about""".split())

def sentences_of(text):
    parts = re.split(r"(?<=[.!؟?\n])\s+", str(text))
    return [p.strip(" \t\r\n-•") for p in parts if len(p.strip()) > 12]

def words_of(text):
    return [w.lower() for w in re.findall(r"[\w\u0600-\u06FF]+", str(text))
            if len(w) > 2 and w.lower() not in STOPWORDS]

def _ranked_sentences(text):
    sents = sentences_of(text)
    if not sents:
        raise ValueError("النص قصير جدًا أو فارغ")
    freq = Counter(words_of(text))
    if not freq:
        return sents
    top = max(freq.values())
    scored = []
    for i, s in enumerate(sents):
        ws = words_of(s)
        score = sum(freq[w] / top for w in ws) / max(1, len(ws) ** 0.6)
        if i == 0:
            score *= 1.25
        scored.append((score, i, s))
    return scored

def summarize_text(text, ratio=0.3, max_sentences=12):
    scored = _ranked_sentences(text)
    if isinstance(scored[0], str):
        return "\n".join(scored)
    count = max(1, min(max_sentences, round(len(scored) * ratio)))
    chosen = sorted(sorted(scored, reverse=True)[:count], key=lambda x: x[1])
    return "\n".join(s for _, _, s in chosen)

def key_points_text(text, count=7):
    scored = _ranked_sentences(text)
    if isinstance(scored[0], str):
        return scored[:count]
    chosen = sorted(scored, reverse=True)[:count]
    return [s for _, _, s in sorted(chosen, key=lambda x: x[1])]

def definitions_text(text):
    found = []
    patterns = [
        r"([^.!؟?\n]{2,60}?)\s+(?:هو|هي|يعني|تعني|عبارة عن|يقصد به|يقصد بها)\s+([^.!؟?\n]{8,200})",
        r"([^.!؟?\n]{2,60}?)\s*[:：]\s*([^.!؟?\n]{8,200})",
        r"([A-Za-z][A-Za-z ]{1,50}?)\s+(?:is|means|refers to)\s+([^.!?\n]{8,200})",
    ]
    for pat in patterns:
        for term, definition in re.findall(pat, str(text)):
            term = term.strip(" -•\t")
            if 1 < len(term) < 70 and len(definition.strip()) > 8:
                found.append((term, definition.strip()))
    seen, rows = set(), []
    for term, definition in found:
        key = term.lower()
        if key not in seen:
            seen.add(key)
            rows.append(f"{term}: {definition}")
    return rows

def quiz_text(text, count=8, kind="cloze"):
    sents = [s for s in sentences_of(text) if len(words_of(s)) >= 5]
    if not sents:
        raise ValueError("النص قصير ولا يكفي لتوليد أسئلة")
    freq = Counter(words_of(text))
    rows = []
    answers = []
    for i, sent in enumerate(sents[:count * 2]):
        if len(rows) >= count:
            break
        candidates = [w for w in re.findall(r"[\w\u0600-\u06FF]{4,}", sent)
                      if w.lower() not in STOPWORDS]
        if not candidates:
            continue
        target = max(candidates, key=lambda w: freq.get(w.lower(), 0))
        if kind == "cloze":
            q = re.sub(re.escape(target), "........", sent, count=1)
            rows.append(f"س{len(rows)+1}. أكمل الفراغ: {q}")
            answers.append(f"ج{len(answers)+1}. {target}")
        elif kind == "mcq":
            distractors = [w for w, _ in freq.most_common(30)
                           if w != target.lower() and len(w) >= 4][:3]
            options = distractors + [target]
            options.sort(key=lambda w: (len(w), w))
            q = re.sub(re.escape(target), "........", sent, count=1)
            rows.append(f"س{len(rows)+1}. اختر الكلمة المناسبة: {q}\n"
                        + "\n".join(f"   {chr(0x627 + j)}) {opt}" for j, opt in enumerate(options)))
            answers.append(f"ج{len(answers)+1}. {target}")
        elif kind == "true_false":
            rows.append(f"س{len(rows)+1}. صح أم خطأ: {sent}")
            answers.append(f"ج{len(answers)+1}. صح كما ورد في النص")
        elif kind == "flashcard":
            rows.append(f"بطاقة {len(rows)+1}\nالوجه: ما المقصود في: {sent[:120]}؟\nالظهر: {sent}")
            answers.append("")
    if not rows:
        raise ValueError("تعذر توليد أسئلة من هذا النص")
    body = "\n\n".join(rows)
    if any(answers):
        body += "\n\nمفتاح الإجابات\n" + "\n".join(a for a in answers if a)
    return body

def simplify_text(text):
    sents = sentences_of(text)
    rows = []
    for s in sents:
        parts = re.split(r"[،,؛;]", s)
        for part in parts:
            part = part.strip()
            if len(part) > 8:
                rows.append("- " + part)
    defs = definitions_text(text)
    out = "الشرح المبسط نقطة نقطة:\n" + "\n".join(rows[:40])
    if defs:
        out += "\n\nمصطلحات مهمة:\n" + "\n".join("- " + d for d in defs[:12])
    return out

CATEGORY_KEYWORDS = {
    "محاضرات ودراسة": ["محاضرة", "مقرر", "اختبار", "جامعة", "طالب", "درس", "شرح", "lecture", "exam", "course"],
    "عمل وإدارة": ["اجتماع", "مشروع", "عميل", "فريق", "مهام", "تقرير", "meeting", "project", "client"],
    "مال ومحاسبة": ["فاتورة", "مبلغ", "ضريبة", "راتب", "ميزانية", "invoice", "budget", "payment"],
    "تقنية وبرمجة": ["برنامج", "كود", "خادم", "بيانات", "تطبيق", "software", "code", "server", "data"],
    "صحة": ["طبيب", "مريض", "دواء", "علاج", "صحة", "doctor", "patient", "health"],
    "قانون": ["عقد", "قانون", "محكمة", "اتفاقية", "contract", "law", "court"],
    "تسويق": ["تسويق", "إعلان", "علامة", "جمهور", "حملة", "marketing", "campaign", "brand"],
    "سفر": ["رحلة", "فندق", "طيران", "سفر", "hotel", "flight", "travel"],
    "شخصي": ["عائلة", "منزل", "أصدقاء", "family", "home"],
}

def classify_text(text):
    low = str(text).lower()
    scores = {}
    for cat, keys in CATEGORY_KEYWORDS.items():
        scores[cat] = sum(low.count(k.lower()) for k in keys)
    best = max(scores, key=scores.get)
    if scores[best] == 0:
        return "عام", scores
    return best, scores

def smart_title(text, max_words=6):
    freq = Counter(words_of(text))
    sents = sentences_of(text)
    if sents and len(sents[0].split()) <= 12:
        candidate = re.sub(r"[.!؟?]+$", "", sents[0].strip())
        if len(candidate) >= 8:
            return candidate[:80]
    top = [w for w, _ in freq.most_common(max_words)]
    return " ".join(top) if top else "ملف دون عنوان"

def organize_ocr_text(text):
    lines = [re.sub(r"\s+", " ", l).strip() for l in str(text).splitlines()]
    rows = []
    for line in lines:
        if not line:
            continue
        if len(line) < 60 and (line.endswith(":") or line.isupper() or
                               re.match(r"^(الفصل|الباب|المحور|العنوان|chapter|section)\b", line, re.I)):
            rows.append("\n## " + line.rstrip(":"))
        else:
            rows.append(line)
    body = "\n".join(rows).strip()
    return "# نص منظم من صورة\n\n" + body

# ------------------------------------------------------------ أدوات مدمجة
def ai_text_tool(kind, text, out_dir, slug="ai", count=7, ratio=0.3):
    if not str(text).strip():
        raise ValueError("اكتب النص أو اختر ملفًا")
    if kind == "summarize":
        body = "الملخص:\n" + summarize_text(text, ratio=ratio, max_sentences=int(count) + 5)
    elif kind == "key_points":
        body = "النقاط الرئيسية:\n" + "\n".join("- " + s for s in key_points_text(text, int(count)))
    elif kind == "definitions":
        rows = definitions_text(text)
        body = "التعاريف المستخرجة:\n" + ("\n".join("- " + r for r in rows)
                                         if rows else "لم يتم العثور على تعاريف صريحة في النص")
    elif kind == "quiz_cloze":
        body = quiz_text(text, int(count), "cloze")
    elif kind == "quiz_mcq":
        body = quiz_text(text, int(count), "mcq")
    elif kind == "quiz_true_false":
        body = quiz_text(text, int(count), "true_false")
    elif kind == "flashcards":
        body = quiz_text(text, int(count), "flashcard")
    elif kind == "simplify":
        body = simplify_text(text)
    elif kind == "classify":
        cat, scores = classify_text(text)
        body = f"التصنيف المقترح: {cat}\n\nدرجات التصنيفات:\n" + "\n".join(
            f"- {k}: {v}" for k, v in sorted(scores.items(), key=lambda x: -x[1]))
    elif kind == "smart_title":
        body = "العنوان المقترح:\n" + smart_title(text)
    elif kind == "organize_ocr":
        body = organize_ocr_text(text)
    elif kind == "keywords":
        freq = Counter(words_of(text))
        body = "الكلمات المفتاحية:\n" + "\n".join(f"- {w} ({c})" for w, c in freq.most_common(int(count)))
    elif kind == "outline":
        points = key_points_text(text, int(count))
        body = "مخطط المحتوى:\n" + "\n".join(f"{i}. {s}" for i, s in enumerate(points, 1))
    elif kind == "study_notes":
        body = ("ملخص:\n" + summarize_text(text, ratio=0.35) +
                "\n\nنقاط رئيسية:\n" + "\n".join("- " + s for s in key_points_text(text, 7)))
        defs = definitions_text(text)
        if defs:
            body += "\n\nتعاريف:\n" + "\n".join("- " + d for d in defs[:10])
        try:
            body += "\n\nأسئلة مراجعة:\n" + quiz_text(text, 5, "cloze")
        except ValueError:
            pass
    else:
        raise ValueError("أداة ذكاء غير معروفة")
    return _write(out_dir, slug, body, body[:600], {"value": body})

def ai_file_tool(kind, file, out_dir, slug="ai-file", count=7, ratio=0.3):
    text = read_document_text(file)
    if not text.strip():
        raise ValueError("لا يوجد نص قابل للقراءة في هذا الملف")
    return ai_text_tool(kind, text, out_dir, slug=slug, count=count, ratio=ratio)

def ai_chat_about_file(question, file, out_dir, slug="ai-chat"):
    """محادثة عن ملف: إجابة مدمجة استخلاصية من نص الملف نفسه."""
    text = read_document_text(file)
    if not text.strip():
        raise ValueError("لا يوجد نص قابل للقراءة في هذا الملف")
    q_words = set(words_of(question))
    sents = sentences_of(text)
    scored = []
    for s in sents:
        overlap = len(q_words & set(words_of(s)))
        scored.append((overlap, s))
    scored.sort(key=lambda x: -x[0])
    best = [s for score, s in scored[:4] if score > 0]
    if best:
        answer = ("من داخل ملفك، أقرب ما يجيب عن سؤالك:\n" + "\n".join("- " + s for s in best)
                  + "\n\nهذه إجابة ENE المدمجة من نص ملفك نفسه.")
    else:
        answer = ("لم أجد في الملف ما يطابق سؤالك مباشرة. هذا ملخصه:\n"
                  + summarize_text(text, ratio=0.25)
                  + "\n\nجرّب سؤالًا بكلمات من الملف نفسه لأقرب إجابة.")
    return _write(out_dir, slug, answer, answer[:600], {"value": answer, "engine": "built-in"})

def _tfidf_vectors(docs):
    tokenized = [Counter(words_of(d)) for d in docs]
    df = Counter()
    for counter in tokenized:
        for w in counter:
            df[w] += 1
    n = max(1, len(docs))
    vectors = []
    for counter in tokenized:
        vec = {}
        total = max(1, sum(counter.values()))
        for w, c in counter.items():
            vec[w] = (c / total) * (math.log((n + 1) / (df[w] + 1)) + 1)
        norm = math.sqrt(sum(v * v for v in vec.values())) or 1
        vectors.append({w: v / norm for w, v in vec.items()})
    return vectors

def _cosine(a, b):
    if len(a) > len(b):
        a, b = b, a
    return sum(v * b.get(w, 0) for w, v in a.items())

def semantic_search(folder, query, out_dir, slug="semantic-search", top=10):
    root = Path(folder)
    if not root.is_dir():
        raise ValueError("اختر مجلد مكتبتك")
    exts = {".txt", ".md", ".pdf", ".docx", ".xlsx", ".pptx", ".csv", ".html", ".json"}
    files = [p for p in sorted(root.rglob("*")) if p.is_file() and p.suffix.lower() in exts][:400]
    if not files:
        raise ValueError("لا توجد ملفات نصية أو مستندات في هذا المجلد")
    docs, kept = [], []
    for p in files:
        try:
            text = read_document_text(str(p))
        except Exception:
            continue
        if text.strip():
            docs.append(text); kept.append(p)
    if not docs:
        raise ValueError("تعذرت قراءة ملفات المجلد")
    vectors = _tfidf_vectors(docs + [str(query)])
    qvec = vectors[-1]
    scored = sorted(((_cosine(qvec, v), kept[i]) for i, v in enumerate(vectors[:-1])),
                    key=lambda x: -x[0])
    rows = [f"نتائج البحث الدلالي عن: {query}", ""]
    hits = [(s, p) for s, p in scored if s > 0.01][:int(top)]
    if not hits:
        rows.append("لا نتائج قريبة بالمعنى، جرّب كلمات أخرى")
    for score, p in hits:
        rows.append(f"- {p.name}  (تشابه {score:.2f})")
        rows.append(f"  {p}")
    body = "\n".join(rows)
    return _write(out_dir, slug, body, body[:600],
                  {"hits": [str(p) for _, p in hits]})

def meaning_duplicates(folder, out_dir, slug="meaning-dupes", threshold=0.75):
    root = Path(folder)
    if not root.is_dir():
        raise ValueError("اختر المجلد")
    exts = {".txt", ".md", ".pdf", ".docx", ".csv", ".html"}
    files = [p for p in sorted(root.rglob("*")) if p.is_file() and p.suffix.lower() in exts][:200]
    docs, kept = [], []
    for p in files:
        try:
            text = read_document_text(str(p))
        except Exception:
            continue
        if len(text.strip()) > 40:
            docs.append(text); kept.append(p)
    if len(docs) < 2:
        raise ValueError("يحتاج المجلد ملفين نصيين على الأقل")
    vectors = _tfidf_vectors(docs)
    pairs = []
    for i in range(len(docs)):
        for j in range(i + 1, len(docs)):
            score = _cosine(vectors[i], vectors[j])
            if score >= float(threshold):
                pairs.append((score, kept[i].name, kept[j].name))
    pairs.sort(reverse=True)
    rows = [f"أزواج متشابهة بالمعنى فوق {threshold}: {len(pairs)}", ""]
    rows += [f"- {a}  يشبه  {b}  (تشابه {s:.2f})" for s, a, b in pairs[:60]]
    if not pairs:
        rows.append("لا مكررات بالمعنى فوق الحد المختار")
    body = "\n".join(rows)
    return _write(out_dir, slug, body, body[:600], {"pairs": len(pairs)})

def smart_rename_ai(files, out_dir, slug="smart-names", apply_copy=True):
    if not files:
        raise ValueError("اختر الملفات")
    rows, outs = [], []
    for f in files:
        src = require_file(f)
        try:
            text = read_document_text(str(src))
            title = smart_title(text) if text.strip() else src.stem
            category, _ = classify_text(text) if text.strip() else ("عام", {})
        except Exception:
            title, category = src.stem, "عام"
        safe = re.sub(r'[\\/:*?"<>|]', "-", title).strip()[:70] or src.stem
        new_name = f"{category} - {safe}{src.suffix}"
        rows.append(f"{src.name}  ←  {new_name}")
        if apply_copy:
            target = out_path(out_dir, new_name)
            shutil.copy2(src, target)
            outs.append(target)
    report = _write(out_dir, slug, "\n".join(rows), "\n".join(rows[:8]))
    return result(outs + report["outputs"], f"اقترحت أسماء ذكية لعدد {len(files)} ملف ونسختها بها")

def smart_classify_folder(folder, out_dir, slug="classified"):
    root = Path(folder)
    if not root.is_dir():
        raise ValueError("اختر المجلد")
    dest = Path(out_dir) / slug
    dest.mkdir(parents=True, exist_ok=True)
    outs, counts = [], Counter()
    for p in sorted(root.rglob("*")):
        if not p.is_file():
            continue
        try:
            text = read_document_text(str(p))
            category, _ = classify_text(text) if text.strip() else ("عام", {})
        except Exception:
            category = "عام"
        target_dir = dest / category
        target_dir.mkdir(parents=True, exist_ok=True)
        target = out_path(str(target_dir), p.name)
        shutil.copy2(p, target)
        outs.append(target); counts[category] += 1
    if not outs:
        raise ValueError("لا توجد ملفات في المجلد")
    summary = "، ".join(f"{k}: {v}" for k, v in counts.most_common())
    return result(outs, f"صنفت {len(outs)} ملف حسب المعنى. {summary}")

# -------------------------------------- كتابة مدمجة: صياغة وتصحيح وبريد
_COLLOQUIAL = {
    "ابي": "أرغب", "أبي": "أرغب", "ابغى": "أرغب", "أبغى": "أرغب",
    "عشان": "لأن", "علشان": "لأن", "كذا": "هكذا", "الحين": "الآن",
    "وش": "ما", "يبي": "يريد", "يبغى": "يريد", "مرة": "جدًا",
    "وايد": "كثيرًا", "زين": "جيد", "مو": "ليس", "موب": "ليس",
    "لازم": "يجب", "خلاص": "انتهى", "بعدين": "لاحقًا", "الحين": "الآن",
}
_SYNONYMS = {
    "جدا": "للغاية", "جدًا": "للغاية", "كبير": "ضخم", "صغير": "محدود",
    "سريع": "عاجل", "مهم": "محوري", "جيد": "ممتاز", "استخدام": "توظيف",
    "عمل": "إنجاز", "قال": "ذكر", "يريد": "يرغب", "يحتاج": "يتطلب",
    "very": "extremely", "big": "large", "good": "excellent",
    "important": "essential", "use": "apply", "make": "create",
    "help": "support", "show": "present", "get": "obtain",
}
_SPELLING = {
    "انشاء الله": "إن شاء الله", "لاكن": "لكن", "هاذا": "هذا",
    "ذالك": "ذلك", "هذهي": "هذه", "ايضا": "أيضًا", "أيضا": "أيضًا",
    "جدا": "جدًا", "شكرا": "شكرًا", "مرحبا": "مرحبًا", "اهلا": "أهلًا",
    "أهلا": "أهلًا", "ارجو": "أرجو", "اذا": "إذا", "الى": "إلى",
    "teh": "the", "recieve": "receive", "adress": "address",
    "seperate": "separate", "occured": "occurred", "enviroment": "environment",
    "goverment": "government", "writting": "writing", "langage": "language",
    "definately": "definitely", "accomodate": "accommodate",
}

def _is_arabic(text):
    return len(re.findall(r"[\u0600-\u06FF]", str(text))) >= len(re.findall(r"[A-Za-z]", str(text)))

def _clean_spacing(text):
    out = re.sub(r"[ \t]+", " ", str(text))
    out = re.sub(r"\s+([،,.!؟?؛;:])", r"\1", out)
    out = re.sub(r"([،,؛;:])(?=\S)", r"\1 ", out)
    out = re.sub(r"([.!؟?])(?=[^\s.!؟?])", r"\1 ", out)
    out = re.sub(r"\n{3,}", "\n\n", out)
    return out.strip()

def _swap_words(text, mapping):
    def repl(m):
        word = m.group(0)
        new = mapping.get(word) or mapping.get(word.lower())
        if not new:
            return word
        return new.capitalize() if word[:1].isupper() else new
    return re.sub(r"[\w\u0600-\u06FF]+", repl, str(text))

def _ensure_end(text):
    text = text.strip()
    if text and text[-1] not in ".!؟?…":
        text += "." if _is_arabic(text) else "."
    return text

def correct_text(text):
    """تصحيح مدمج: إملاء شائع وترقيم ومسافات وتكرار، مع عد التعديلات."""
    original = str(text).strip()
    if not original:
        raise ValueError("اكتب النص")
    fixed = original
    changes = 0
    for wrong, right in sorted(_SPELLING.items(), key=lambda kv: -len(kv[0])):
        fixed, n = re.subn(r"(?<!\w)" + re.escape(wrong) + r"(?!\w)", right, fixed,
                           flags=re.I)
        changes += n
    deduped = re.sub(r"\b([\w\u0600-\u06FF]+)(\s+\1\b)+", r"\1", fixed, flags=re.I)
    if deduped != fixed:
        changes += 1
        fixed = deduped
    spaced = _clean_spacing(fixed)
    if spaced != fixed:
        changes += 1
        fixed = spaced
    if not _is_arabic(fixed):
        capped = re.sub(r"(^|[.!?]\s+)([a-z])",
                        lambda m: m.group(1) + m.group(2).upper(), fixed)
        if capped != fixed:
            changes += 1
            fixed = capped
    ended = _ensure_end(fixed)
    if ended != fixed:
        changes += 1
        fixed = ended
    return fixed, changes

def rewrite_text(text, tone="رسمية"):
    """إعادة صياغة مدمجة بقواعد لغوية حقيقية تختلف باختلاف النمط."""
    raw = _clean_spacing(text)
    if not raw:
        raise ValueError("اكتب النص")
    ar = _is_arabic(raw)
    formal = _ensure_end(_swap_words(_swap_words(raw, _COLLOQUIAL), _SYNONYMS))
    if tone == "رسمية":
        return formal
    if tone == "احترافية":
        points = key_points_text(raw, 5) if len(sentences_of(raw)) > 2 else []
        body = formal
        if points:
            head = "أبرز النقاط:" if ar else "Key points:"
            body += "\n\n" + head + "\n" + "\n".join("- " + _ensure_end(p) for p in points)
        return body
    if tone == "ودودة":
        opening = "يسعدني أن أشاركك هذا: " if ar else "Happy to share this with you: "
        closing = "\n\nأخبرني إن احتجت أي تفاصيل إضافية." if ar else "\n\nLet me know if you need anything else."
        return opening + _ensure_end(_swap_words(raw, _COLLOQUIAL)) + closing
    if tone == "مختصرة":
        filler = ["في الحقيقة", "بشكل عام", "من الجدير بالذكر أن", "كما هو معروف",
                  "في الواقع", "actually", "basically", "in fact", "as we know"]
        short = raw
        for word in filler:
            short = re.sub(re.escape(word) + r"\s*", "", short, flags=re.I)
        if len(sentences_of(short)) > 3:
            short = summarize_text(short, ratio=0.45, max_sentences=6)
        return _ensure_end(_clean_spacing(short))
    if tone == "مفصلة":
        head = "شرح مفصل:" if ar else "Detailed version:"
        body = head + "\n" + formal
        points = key_points_text(raw, 6) if len(sentences_of(raw)) > 1 else []
        if points:
            body += ("\n\nالنقاط الجوهرية:\n" if ar else "\n\nCore points:\n") + \
                    "\n".join("- " + _ensure_end(p) for p in points)
        defs = definitions_text(raw)
        if defs:
            body += ("\n\nمصطلحات:\n" if ar else "\n\nTerms:\n") + \
                    "\n".join("- " + d for d in defs[:8])
        return body
    if tone == "تسويقية":
        title = smart_title(raw)
        points = key_points_text(raw, 4) if len(sentences_of(raw)) > 1 else [raw]
        cta = "ابدأ الآن واستمتع بالنتيجة." if ar else "Start now and enjoy the result."
        return title + "\n\n" + "\n".join("• " + _ensure_end(p) for p in points) + "\n\n" + cta
    if tone == "أكاديمية":
        intro = "مقدمة:\n" if ar else "Introduction:\n"
        points_head = "\n\nالعرض:\n" if ar else "\n\nDiscussion:\n"
        concl = "\n\nخلاصة:\n" if ar else "\n\nConclusion:\n"
        points = key_points_text(raw, 6) if len(sentences_of(raw)) > 1 else [raw]
        summary = summarize_text(raw, ratio=0.3, max_sentences=4) \
            if len(sentences_of(raw)) > 2 else raw
        return (intro + formal + points_head +
                "\n".join("- " + _ensure_end(p) for p in points) +
                concl + _ensure_end(summary))
    if tone == "بسيطة":
        return simplify_text(_swap_words(raw, _COLLOQUIAL))
    return formal

def explain_deep_text(text):
    ar = _is_arabic(text)
    parts = []
    parts.append(("الخلاصة:\n" if ar else "Summary:\n") +
                 summarize_text(text, ratio=0.35, max_sentences=8))
    points = key_points_text(text, 8)
    parts.append(("النقاط الجوهرية:\n" if ar else "Core points:\n") +
                 "\n".join("- " + _ensure_end(p) for p in points))
    defs = definitions_text(text)
    if defs:
        parts.append(("المصطلحات والتعاريف:\n" if ar else "Terms and definitions:\n") +
                     "\n".join("- " + d for d in defs[:12]))
    freq = Counter(words_of(text))
    if freq:
        parts.append(("الكلمات المفتاحية: " if ar else "Keywords: ") +
                     "، ".join(w for w, _ in freq.most_common(10)))
    try:
        parts.append(("أسئلة للتحقق من الفهم:\n" if ar else "Check your understanding:\n") +
                     quiz_text(text, 4, "cloze"))
    except ValueError:
        pass
    return "\n\n".join(parts)

def email_draft_text(notes):
    raw = str(notes).strip()
    if not raw:
        raise ValueError("اكتب نقاط البريد")
    ar = _is_arabic(raw)
    lines = [l.strip(" -•\t") for l in raw.splitlines() if l.strip()]
    subject = smart_title(raw)
    if ar:
        body_lines = lines[1:] if len(lines) > 1 and len(lines[0]) < 70 else lines
        body = "\n".join(_ensure_end(l) for l in body_lines)
        return (f"الموضوع: {subject}\n\nتحية طيبة وبعد،\n\n{body}\n\n"
                "أشكر لكم حسن تعاونكم، وأتطلع إلى ردكم.\n\nمع خالص التحية")
    body_lines = lines[1:] if len(lines) > 1 and len(lines[0]) < 70 else lines
    body = "\n".join(_ensure_end(l) for l in body_lines)
    return (f"Subject: {subject}\n\nHello,\n\n{body}\n\n"
            "Thank you for your time. I look forward to your reply.\n\nBest regards")

def title_ideas_text(text):
    raw = str(text).strip()
    if not raw:
        raise ValueError("اكتب المحتوى")
    ar = _is_arabic(raw)
    freq = Counter(words_of(raw))
    keys = [w for w, _ in freq.most_common(6)] or [smart_title(raw)]
    base = smart_title(raw)
    first = keys[0]
    second = keys[1] if len(keys) > 1 else first
    if ar:
        ideas = [base, f"كل ما تحتاج معرفته عن {first}",
                 f"{first} و{second}: دليل عملي",
                 f"كيف تفهم {first} ببساطة",
                 f"أهم نقاط {first}",
                 f"{first} من البداية إلى الإتقان",
                 f"أسرار {first} التي لا يعرفها كثيرون",
                 f"دليلك المختصر إلى {second}",
                 f"لماذا يهمك {first} اليوم؟",
                 f"{first}: شرح منظم بالنقاط"]
    else:
        ideas = [base, f"Everything you need to know about {first}",
                 f"{first} and {second}: a practical guide",
                 f"How to understand {first} simply",
                 f"The key points of {first}",
                 f"{first} from basics to mastery",
                 f"{first} secrets few people know",
                 f"Your short guide to {second}",
                 f"Why {first} matters today",
                 f"{first}: explained in clear points"]
    seen, rows = set(), []
    for idea in ideas:
        if idea.lower() not in seen:
            seen.add(idea.lower())
            rows.append(f"{len(rows) + 1}. {idea}")
    return "\n".join(rows)

def continue_writing_text(text):
    raw = _clean_spacing(text)
    if not raw:
        raise ValueError("اكتب بداية النص")
    ar = _is_arabic(raw)
    freq = Counter(words_of(raw))
    keys = [w for w, _ in freq.most_common(4)]
    points = key_points_text(raw, 3) if len(sentences_of(raw)) > 1 else []
    if ar:
        focus = " و".join(keys[:2]) if keys else "هذا الموضوع"
        para1 = (f"وعند التعمق أكثر في {focus} تتضح الصورة بشكل أكبر، "
                 "إذ ترتبط العناصر ببعضها وتؤثر كل خطوة في التي تليها، "
                 "ولهذا يستحق الموضوع أن يقرأ بتركيز وأن تربط نقاطه معًا.")
        para2 = ("وفي المحصلة، تبقى الفكرة الأساسية ثابتة: فهم الأساسيات "
                 "جيدًا هو الطريق الأقصر إلى نتيجة صحيحة، وكل تفصيل إضافي "
                 "يبني على ما قبله ويقرب الصورة من الاكتمال.")
        if points:
            para1 += " وأبرز ما يدعم ذلك: " + _ensure_end(points[0])
        return raw + "\n\n" + para1 + "\n\n" + para2
    focus = " and ".join(keys[:2]) if keys else "this topic"
    para1 = (f"Looking deeper into {focus}, the picture becomes clearer: "
             "each element connects to the next, and every step shapes the "
             "one after it, which is why the topic rewards focused reading.")
    para2 = ("In the end, the core idea stays the same: understanding the "
             "basics well is the shortest path to a sound result, and each "
             "extra detail builds on the one before it.")
    if points:
        para1 += " The strongest support for this is: " + _ensure_end(points[0])
    return raw + "\n\n" + para1 + "\n\n" + para2

def builtin_tool(kind, text, out_dir, slug="ai-builtin", tone="رسمية"):
    """كل أزرار ذكاء ENE الظاهرة تعمل هنا فورًا دون أي إعداد."""
    if not str(text).strip():
        raise ValueError("اكتب النص أو الطلب")
    if kind == "rewrite":
        answer = rewrite_text(text, tone=tone)
    elif kind == "correct":
        fixed, changes = correct_text(text)
        note = (f"\n\nتم إجراء {changes} تعديل لغوي وترقيمي."
                if _is_arabic(text) else
                f"\n\nMade {changes} language and punctuation fix(es).")
        answer = fixed + note
    elif kind == "explain_simple":
        answer = simplify_text(text)
    elif kind == "explain_deep":
        answer = explain_deep_text(text)
    elif kind == "summarize_model":
        answer = ("ملخص منظم:\n" + summarize_text(text, ratio=0.3, max_sentences=10) +
                  "\n\nالنقاط الرئيسية:\n" +
                  "\n".join("- " + s for s in key_points_text(text, 7)))
    elif kind == "chat":
        assistant = ENEAssistant()
        outcome = assistant.handle(str(text), out_dir=out_dir)
        answer = outcome["reply"]
        if outcome.get("result") is not None:
            return outcome["result"]
    elif kind == "email_draft":
        answer = email_draft_text(text)
    elif kind == "title_ideas":
        answer = title_ideas_text(text)
    elif kind == "continue_writing":
        answer = continue_writing_text(text)
    else:
        raise ValueError("أداة ذكاء غير معروفة")
    return _write(out_dir, slug, answer, answer[:600],
                  {"value": answer, "engine": "built-in"})


# ---------------------------------------------------------- فهم الطلب وتنفيذه
INTENT_RULES = [
    # (النية، كلمات عربية وإنجليزية، أداة، وصف الخطة)
    ("compress_pdf", ["اضغط المستند", "ضغط مستند", "صغر حجم المستند", "compress pdf", "shrink pdf"], "pdf_compress"),
    ("compress_image", ["اضغط الصورة", "ضغط صورة", "صغر الصورة", "compress image", "shrink image"], "img_compress"),
    ("compress_video", ["اضغط المقطع", "ضغط مقطع", "صغر المقطع", "compress video"], "med_compress"),
    ("images_to_pdf", ["صور إلى مستند", "حول الصور لمستند", "اجمع الصور", "images to pdf", "photos to pdf"], "images_to_pdf"),
    ("merge_pdf", ["ادمج المستندات", "دمج مستندات", "اجمع المستندات", "merge pdf"], "pdf_merge"),
    ("split_pdf", ["قسم المستند", "تقسيم مستند", "split pdf"], "pdf_split_each"),
    ("extract_text", ["استخرج النص", "طلع النص", "extract text"], "pdf_extract_text"),
    ("pdf_to_images", ["حول المستند لصور", "مستند إلى صور", "pdf to images"], "pdf_to_images"),
    ("extract_audio", ["استخرج الصوت", "طلع الصوت", "extract audio"], "med_extract_audio"),
    ("mute_video", ["اكتم الصوت", "شيل الصوت", "remove audio", "mute"], "med_mute"),
    ("gif", ["صورة متحركة", "حوله لمتحركة", "make gif", "to gif"], "med_gif"),
    ("zip_files", ["اضغط الملفات", "اجمعها في أرشيف", "zip files", "archive files"], "zip_create"),
    ("extract_archive", ["فك الضغط", "افتح الأرشيف", "extract archive", "unzip"], "archive_extract"),
    ("hash_file", ["بصمة الملف", "تحقق من الملف", "file hash", "checksum"], "file_hash"),
    ("summarize", ["لخص", "تلخيص", "ملخص", "summarize", "summary"], "ai_summarize_file"),
    ("key_points", ["النقاط الرئيسية", "أهم النقاط", "key points"], "ai_key_points_file"),
    ("definitions", ["التعاريف", "استخرج التعاريف", "definitions"], "ai_definitions_file"),
    ("quiz", ["أسئلة اختبار", "اعمل أسئلة", "اختبرني", "quiz", "exam questions"], "ai_quiz_file"),
    ("simplify", ["اشرح ببساطة", "بسط", "شرح مبسط", "explain simply", "simplify"], "ai_simplify_file"),
    ("rewrite", ["أعد الصياغة", "صياغة", "rewrite", "rephrase"], "ai_rewrite"),
    ("correct", ["صحح", "تصحيح", "correct", "proofread"], "ai_correct"),
    ("rename_smart", ["سم الملفات", "تسمية ذكية", "أعد تسمية", "rename smart", "smart rename"], "ai_smart_rename"),
    ("classify", ["صنف", "تصنيف", "رتب حسب المعنى", "classify", "organize by meaning"], "ai_classify_folder"),
    ("duplicates", ["المكررات", "احذف المكرر", "دور مكررات", "duplicates"], "file_dupes"),
    ("organize", ["نظم المجلد", "رتب الملفات", "organize folder"], "file_organize"),
    ("convert_image", ["حول الصورة", "تحويل صورة", "convert image"], "img_convert"),
    ("convert_video", ["حول المقطع", "تحويل مقطع", "convert video"], "med_convert"),
    ("word_to_pdf", ["وورد إلى مستند", "word to pdf"], "word_to_pdf"),
    ("pdf_to_word", ["مستند إلى وورد", "pdf to word"], "pdf_to_word"),
    ("qr", ["رمز سريع", "اعمل رمز", "qr code", "make qr"], "qr_make"),
    ("password", ["كلمة مرور قوية", "ولد كلمة مرور", "generate password"], "password_gen"),
    ("delete_files", ["احذف الملفات", "حذف الملفات", "delete files"], "file_trash"),
]

FORMAT_WORDS = {
    "jpg": ["jpg", "jpeg", "جي بي جي"], "png": ["png", "بي ان جي"],
    "webp": ["webp"], "mp4": ["mp4"], "mp3": ["mp3"], "wav": ["wav"],
    "pdf": ["pdf"], "docx": ["docx", "وورد"], "xlsx": ["xlsx", "اكسل"],
    "txt": ["txt", "نصي"], "gif": ["gif"], "mkv": ["mkv"], "webm": ["webm"],
}

def _detect_format(text):
    low = str(text).lower()
    for fmt, words in FORMAT_WORDS.items():
        if any(w in low for w in words):
            return fmt
    return ""

def _detect_number(text):
    m = re.search(r"\d+(?:\.\d+)?", str(text))
    return float(m.group()) if m else None

def _strip_command(raw):
    """إزالة فعل الطلب من أول النص حتى تعمل الصياغة على المحتوى نفسه."""
    text = re.sub(r"^\s*(أعد الصياغة|اعد الصياغة|إعادة صياغة|صياغة|صحح|تصحيح|rewrite|rephrase|correct|proofread)\s*[:：]?\s*",
                  "", str(raw), flags=re.I)
    return text.strip() or str(raw).strip()

def parse_request(text, files=None):
    """فهم طلب بلغة طبيعية وتحويله إلى خطة أداة ومعلمات."""
    raw = str(text).strip()
    low = raw.lower()
    files = list(files or [])
    for intent, keywords, tool_id in INTENT_RULES:
        if any(k.lower() in low for k in keywords):
            kwargs = {}
            fmt = _detect_format(raw)
            number = _detect_number(raw)
            if tool_id in ("img_convert", "med_convert") and fmt:
                kwargs["fmt"] = fmt
            if tool_id == "pdf_compress":
                kwargs["level"] = "strong" if any(w in low for w in ["أكثر", "اكثر", "قوي", "more", "strong"]) else "medium"
            if tool_id == "img_compress":
                kwargs["quality"] = int(number) if number and 5 <= number <= 100 else 70
            if tool_id in ("ai_rewrite", "ai_correct"):
                kwargs["text"] = _strip_command(raw)
            if tool_id == "qr_make":
                kwargs["text"] = raw
            destructive = intent in ("delete_files", "duplicates")
            return {"intent": intent, "tool_id": tool_id, "kwargs": kwargs,
                    "files": files, "destructive": destructive,
                    "needs_confirm": destructive,
                    "understood": True, "request": raw}
    # فعل عام مع نوع ملف مرفق: اضغط هذا، لخص هذا، حول هذا
    if files:
        ext = Path(files[0]).suffix.lower()
        verb_map = []
        if any(w in low for w in ["اضغط", "صغر", "compress", "shrink"]):
            verb_map = [(".pdf", "compress_pdf", "pdf_compress"),
                        ((".jpg", ".jpeg", ".png", ".webp"), "compress_image", "img_compress"),
                        ((".mp4", ".mkv", ".mov", ".webm"), "compress_video", "med_compress")]
        elif any(w in low for w in ["لخص", "summarize"]):
            verb_map = [((".pdf", ".docx", ".txt", ".md"), "summarize", "ai_summarize_file")]
        elif any(w in low for w in ["استخرج النص", "extract text"]):
            verb_map = [(".pdf", "extract_text", "pdf_extract_text")]
        for exts, intent, tool_id in verb_map:
            if ext in exts:
                return {"intent": intent, "tool_id": tool_id, "kwargs": {},
                        "files": files, "destructive": False,
                        "needs_confirm": False, "understood": True, "request": raw}
    # طلب تحويل عام مع صيغة مذكورة وملف مرفق
    fmt = _detect_format(raw)
    if fmt and files and any(w in low for w in ["حول", "حوّل", "convert", "to "]):
        ext = Path(files[0]).suffix.lower()
        if ext in (".jpg", ".jpeg", ".png", ".webp", ".bmp", ".tiff", ".gif") and fmt in ("jpg", "png", "webp", "gif"):
            return {"intent": "convert_image", "tool_id": "img_convert",
                    "kwargs": {"fmt": fmt}, "files": files, "destructive": False,
                    "needs_confirm": False, "understood": True, "request": raw}
        if ext in (".mp4", ".mkv", ".mov", ".avi", ".webm") and fmt in ("mp4", "mkv", "webm", "mp3"):
            tool = "med_extract_audio" if fmt == "mp3" else "med_convert"
            return {"intent": "convert_video", "tool_id": tool,
                    "kwargs": {"fmt": fmt}, "files": files, "destructive": False,
                    "needs_confirm": False, "understood": True, "request": raw}
    return {"intent": "", "tool_id": "", "kwargs": {}, "files": files,
            "destructive": False, "needs_confirm": False,
            "understood": False, "request": raw}

def plan_text(plan, lang="ar"):
    from .registry import tool_by_id
    tool = tool_by_id(plan.get("tool_id", ""))
    title = tool.title_for(lang) if tool else plan.get("tool_id", "")
    files = plan.get("files") or []
    if lang == "en":
        lines = [f"{ASSISTANT_NAME} plan:", f"1. Open tool: {title}"]
        if files:
            lines.append(f"2. Use {len(files)} attached file(s)")
        if plan.get("kwargs"):
            lines.append("3. Settings from your request: "
                         + ", ".join(f"{k}={v}" for k, v in plan["kwargs"].items()))
        if plan.get("needs_confirm"):
            lines.append("This can delete or move files, so your confirmation is required first.")
        return "\n".join(lines)
    lines = [f"خطة {ASSISTANT_NAME}:", f"١. فتح أداة: {title}"]
    if files:
        lines.append(f"٢. استخدام {len(files)} ملف مرفق")
    if plan.get("kwargs"):
        lines.append("٣. إعدادات من طلبك: "
                     + "، ".join(f"{k}={v}" for k, v in plan["kwargs"].items()))
    if plan.get("needs_confirm"):
        lines.append("تنبيه: هذا قد يحذف أو ينقل ملفات، ولن ينفذ إلا بتأكيدك الصريح.")
    return "\n".join(lines)

def execute_plan(plan, out_dir):
    from .registry import tool_by_id
    tool = tool_by_id(plan["tool_id"])
    if tool is None:
        raise ValueError("الأداة المطلوبة غير موجودة")
    kwargs = {}
    files = plan.get("files") or []
    for param in tool.params:
        name, kind = param["name"], param["kind"]
        if name in plan.get("kwargs", {}):
            kwargs[name] = plan["kwargs"][name]
        elif kind == "files":
            kwargs[name] = files
        elif kind == "file":
            kwargs[name] = files[0] if files else ""
        elif kind == "dir":
            kwargs[name] = str(Path(files[0]).parent) if files else ""
        else:
            kwargs[name] = param["default"]
    import inspect
    if "out_dir" in inspect.signature(tool.func).parameters:
        kwargs["out_dir"] = out_dir
    return tool.func(**kwargs)

def next_step_suggestions(outputs, lang="ar"):
    exts = {Path(o).suffix.lower() for o in outputs or []}
    if lang == "en":
        if ".pdf" in exts:
            return ["Compress it more", "Extract its text", "Summarize it", "Convert it to images"]
        if exts & {".jpg", ".png", ".webp"}:
            return ["Convert it to PDF", "Compress it", "Resize it"]
        if exts & {".mp4", ".mkv", ".webm"}:
            return ["Extract its audio", "Make a GIF", "Compress it more"]
        return ["Zip the result", "Rename it smartly"]
    if ".pdf" in exts:
        return ["اضغطه أكثر", "استخرج نصه", "لخصه لي", "حوله لصور"]
    if exts & {".jpg", ".jpeg", ".png", ".webp"}:
        return ["حوله لمستند", "اضغطه أكثر", "غير مقاسه"]
    if exts & {".mp4", ".mkv", ".webm", ".mov"}:
        return ["استخرج صوته", "حوله لصورة متحركة", "اضغطه أكثر"]
    if exts & {".mp3", ".wav", ".m4a"}:
        return ["قص الصوت", "وازن مستوى الصوت"]
    return ["اجمع النتيجة في أرشيف", "سمها تسمية ذكية"]

class ENEAssistant:
    """محادثة جلسة واحدة: ذاكرة، متابعات، تأكيد قبل الحذف، وتراجع."""

    def __init__(self):
        self.history = []
        self.last_files = []
        self.last_outputs = []
        self.last_plan = None
        self.pending_plan = None

    def handle(self, text, files=None, out_dir=".", confirm=False, lang="ar"):
        files = list(files or [])
        if files:
            self.last_files = files
        raw = str(text).strip()
        low = raw.lower()
        # تأكيد خطة معلقة
        if self.pending_plan and (confirm or low in ("نعم", "أكد", "اكد", "نفذ", "yes", "confirm", "ok")):
            plan = self.pending_plan
            self.pending_plan = None
            return self._run(plan, out_dir, lang)
        if self.pending_plan and low in ("لا", "إلغاء", "الغاء", "cancel", "no"):
            self.pending_plan = None
            reply = "ألغيت العملية ولم يمس أي ملف." if lang == "ar" else "Cancelled. No file was touched."
            self.history.append((raw, reply))
            return {"reply": reply, "plan": None, "result": None,
                    "needs_confirm": False, "suggestions": []}
        # محادثة عامة مدمجة: تحية وقدرات وشكر
        smalltalk = None
        if low.strip(" .!؟?") in ("مرحبا", "هلا", "السلام عليكم", "صباح الخير",
                                  "مساء الخير", "hello", "hi", "hey"):
            smalltalk = ("هلا بك، أنا ENE مدمج داخل ENERGY وأعمل الآن. "
                         "قل لي وش تبي: أضغط ملفًا، ألخص مستندًا، أحول صورة، "
                         "أعيد صياغة نص، أو أرتب مجلدك."
                         if lang == "ar" else
                         "Hello, I am ENE, built into ENERGY and ready now. "
                         "Tell me what you need: compress a file, summarize a "
                         "document, convert an image, rewrite text, or organize a folder.")
        elif any(w in low for w in ["من أنت", "من انت", "وش تقدر", "ماذا تستطيع",
                                    "who are you", "what can you do"]):
            smalltalk = (GUIDE_AR if lang == "ar" else GUIDE_EN)
        elif low.strip(" .!؟?") in ("شكرا", "شكرًا", "يعطيك العافية", "thanks", "thank you"):
            smalltalk = ("العفو، أنا جاهز لطلبك التالي." if lang == "ar"
                         else "You are welcome. I am ready for your next request.")
        if smalltalk:
            self.history.append((raw, smalltalk))
            return {"reply": smalltalk, "plan": None, "result": None,
                    "needs_confirm": False,
                    "suggestions": ["اضغط هذا المستند", "لخص الملف المرفق",
                                    "ولد كلمة مرور قوية"] if lang == "ar" else
                                   ["Compress this PDF", "Summarize the attached file",
                                    "Generate a strong password"]}
        # متابعات على آخر نتيجة
        followup = self._followup_plan(raw, lang)
        if followup:
            return self._maybe_confirm(followup, out_dir, lang, confirm)
        plan = parse_request(raw, self.last_files)
        if not plan["understood"]:
            if any(w in low for w in ["ترجم", "ترجمة", "translate"]):
                reply = ("الترجمة بين اللغات ليست ضمن ذكاء ENE المدمج الحالي، "
                         "ولا أرفع نصك لأي خدمة خارجية. أقدر ألخصه أو أشرحه "
                         "أو أصححه أو أعيد صياغته فورًا إن أردت."
                         if lang == "ar" else
                         "Translation between languages is not part of built-in "
                         "ENE yet, and I never upload your text anywhere. I can "
                         "summarize, explain, correct, or rewrite it right now.")
                self.history.append((raw, reply))
                return {"reply": reply, "plan": plan, "result": None,
                        "needs_confirm": False,
                        "suggestions": ["لخصه لي", "اشرحه ببساطة"] if lang == "ar"
                        else ["Summarize it", "Explain it simply"]}
            if any(w in low for w in ["فرغ الصوت", "تفريغ", "حول الصوت لنص", "transcribe"]):
                reply = ("تفريغ الصوت إلى نص ليس ضمن ذكاء ENE المدمج الحالي، "
                         "ولا أرفع صوتك لأي خدمة خارجية. أقدر أستخرج صوت "
                         "المقطع أو أقصه أو أوازن مستواه فورًا."
                         if lang == "ar" else
                         "Speech transcription is not part of built-in ENE yet, "
                         "and I never upload your audio anywhere. I can extract, "
                         "trim, or normalize the audio right now.")
                self.history.append((raw, reply))
                return {"reply": reply, "plan": plan, "result": None,
                        "needs_confirm": False,
                        "suggestions": ["استخرج صوته", "وازن مستوى الصوت"] if lang == "ar"
                        else ["Extract its audio", "Normalize its volume"]}
            if self.last_files:
                try:
                    r = ai_chat_about_file(raw, self.last_files[0], out_dir, slug="ene-chat")
                    reply = r["message"]
                    self.history.append((raw, reply))
                    return {"reply": reply, "plan": None, "result": r,
                            "needs_confirm": False,
                            "suggestions": next_step_suggestions(r["outputs"], lang)}
                except Exception:
                    pass
            reply = ("لم أفهم طلبك تمامًا بعد. جرّب صياغة مثل: اضغط هذا المستند، "
                     "أو لخص الملف، أو حول الصورة لمستند، مع إرفاق الملف."
                     if lang == "ar" else
                     "I did not fully understand yet. Try: compress this PDF, "
                     "summarize the file, or convert the image to PDF, with a file attached.")
            self.history.append((raw, reply))
            return {"reply": reply, "plan": plan, "result": None,
                    "needs_confirm": False, "suggestions": []}
        return self._maybe_confirm(plan, out_dir, lang, confirm)

    def _followup_plan(self, raw, lang):
        low = raw.lower()
        base_files = self.last_outputs or self.last_files
        if not base_files:
            return None
        if any(w in low for w in ["اضغطه أكثر", "اضغطه اكثر", "صغره أكثر", "compress more", "smaller"]):
            ext = Path(base_files[0]).suffix.lower()
            if ext == ".pdf":
                return {"intent": "compress_pdf", "tool_id": "pdf_compress",
                        "kwargs": {"level": "extreme"}, "files": base_files,
                        "destructive": False, "needs_confirm": False,
                        "understood": True, "request": raw}
            if ext in (".jpg", ".jpeg", ".png", ".webp"):
                return {"intent": "compress_image", "tool_id": "img_compress",
                        "kwargs": {"quality": 45}, "files": base_files,
                        "destructive": False, "needs_confirm": False,
                        "understood": True, "request": raw}
            if ext in (".mp4", ".mkv", ".webm", ".mov"):
                return {"intent": "compress_video", "tool_id": "med_compress",
                        "kwargs": {"level": "strong"}, "files": base_files,
                        "destructive": False, "needs_confirm": False,
                        "understood": True, "request": raw}
        if any(w in low for w in ["حوله لصورة", "حوله لصور", "to image", "to images"]):
            return {"intent": "pdf_to_images", "tool_id": "pdf_to_images",
                    "kwargs": {"fmt": "jpg", "dpi": 150}, "files": base_files,
                    "destructive": False, "needs_confirm": False,
                    "understood": True, "request": raw}
        if any(w in low for w in ["حوله لمستند", "to pdf"]):
            return {"intent": "images_to_pdf", "tool_id": "images_to_pdf",
                    "kwargs": {}, "files": base_files, "destructive": False,
                    "needs_confirm": False, "understood": True, "request": raw}
        if any(w in low for w in ["لخصه", "summarize it"]):
            return {"intent": "summarize", "tool_id": "ai_summarize_file",
                    "kwargs": {}, "files": base_files, "destructive": False,
                    "needs_confirm": False, "understood": True, "request": raw}
        if any(w in low for w in ["استخرج نصه", "extract its text"]):
            return {"intent": "extract_text", "tool_id": "pdf_extract_text",
                    "kwargs": {}, "files": base_files, "destructive": False,
                    "needs_confirm": False, "understood": True, "request": raw}
        return None

    def _maybe_confirm(self, plan, out_dir, lang, confirm):
        if plan.get("needs_confirm") and not confirm:
            self.pending_plan = plan
            reply = plan_text(plan, lang) + ("\n\nهل أؤكد التنفيذ؟ اكتب نعم للتنفيذ أو لا للإلغاء."
                                             if lang == "ar" else
                                             "\n\nConfirm? Type yes to run or no to cancel.")
            self.history.append((plan["request"], reply))
            return {"reply": reply, "plan": plan, "result": None,
                    "needs_confirm": True, "suggestions": []}
        return self._run(plan, out_dir, lang)

    def _run(self, plan, out_dir, lang):
        plan_msg = plan_text(plan, lang)
        try:
            result_obj = execute_plan(plan, out_dir)
        except Exception as exc:
            reply = plan_msg + "\n\n" + (
                f"تعذر التنفيذ: {exc}\nأرفق الملف المطلوب ثم أعد الطلب، "
                "وسأنفذه فورًا." if lang == "ar" else
                f"Could not run it: {exc}\nAttach the needed file and ask "
                "again, and I will do it right away.")
            self.history.append((plan["request"], reply))
            return {"reply": reply, "plan": plan, "result": None,
                    "needs_confirm": False, "suggestions": []}
        self.last_plan = plan
        self.last_outputs = list(result_obj.get("outputs", []))
        reply = plan_msg + "\n\n" + result_obj.get("message", "")
        self.history.append((plan["request"], reply))
        return {"reply": reply, "plan": plan, "result": result_obj,
                "needs_confirm": False,
                "suggestions": next_step_suggestions(self.last_outputs, lang)}

    def undo_last(self):
        removed = 0
        for o in self.last_outputs:
            p = Path(o)
            if p.is_file():
                p.unlink(); removed += 1
        self.last_outputs = []
        return removed
