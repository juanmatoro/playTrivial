"""Descarga preguntas de Open Trivia DB, las traduce al español con la Claude API
y genera el banco de preguntas que usan las apps de iOS y Android.

Pasos (cada uno guarda su resultado en data/ y se puede repetir):

    python opentdb_questions.py download    # data/opentdb_en.json
    python opentdb_questions.py translate   # data/questions_es_review.json (para revisar a mano)
      o bien, si se han traducido a mano en data/chunks/es_XX.json:
    python opentdb_questions.py merge       # data/questions_es_review.json
    python opentdb_questions.py export      # data/questions.json (el que se copia a las apps)

Las preguntas son de Open Trivia DB (https://opentdb.com), con licencia CC BY-SA 4.0.
"""

import argparse
import gzip
import json
import random
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

DATA_DIR = Path(__file__).parent / "data"
ENGLISH_FILE = DATA_DIR / "opentdb_en.json"
BATCH_ID_FILE = DATA_DIR / "batch_id.txt"
REVIEW_FILE = DATA_DIR / "questions_es_review.json"
EXPORT_FILE = DATA_DIR / "questions.json"
# Preguntas propias de la app: no se repiten en el banco exportado
LOCAL_REPOSITORY = Path(__file__).parents[2] / "playTrivial" / "Data" / "TrivialRepository.swift"

API = "https://opentdb.com"
# Open Trivia DB solo permite una petición cada 5 segundos por IP
REQUEST_DELAY_SECONDS = 5.5

# Id de nuestra categoría (el mismo en iOS y Android) -> categorías de Open Trivia DB
CATEGORY_MAP = {
    0: [22],          # Geografía: Geography
    1: [25, 10],      # Arte y Literatura: Art, Entertainment: Books
    2: [23],          # Historia: History
    3: [11, 12, 14],  # Entretenimiento: Film, Music, Television
    4: [17, 27],      # Ciencias y Naturaleza: Science & Nature, Animals
    5: [21],          # Deportes y Pasatiempos: Sports
}

MODEL = "claude-opus-5-5"
QUESTIONS_PER_REQUEST = 25


# MARK: - Descarga

def get_json(path, params):
    url = f"{API}/{path}?{urllib.parse.urlencode(params)}"
    with urllib.request.urlopen(url, timeout=30) as response:
        return json.load(response)


def download_category(opentdb_id, token):
    """Pide preguntas de 50 en 50 hasta que el token de sesión las ha devuelto todas."""
    questions = []
    amount = 50
    while True:
        time.sleep(REQUEST_DELAY_SECONDS)
        data = get_json("api.php", {
            "amount": amount, "category": opentdb_id, "type": "multiple",
            "encode": "url3986", "token": token,
        })
        code = data["response_code"]
        if code == 0:
            questions += data["results"]
        elif code in (1, 4) and amount > 1:
            # Quedan menos de las pedidas (la API responde 1 o 4 según el caso): se piden menos
            amount = max(1, amount // 2)
        elif code in (1, 4):
            return questions
        elif code == 5:
            time.sleep(REQUEST_DELAY_SECONDS)
        else:
            sys.exit(f"Open Trivia DB ha respondido con el código {code} en la categoría {opentdb_id}")


def download(_args):
    DATA_DIR.mkdir(exist_ok=True)
    token = get_json("api_token.php", {"command": "request"})["token"]
    questions = []
    seen_texts = set()
    for category, opentdb_ids in CATEGORY_MAP.items():
        for opentdb_id in opentdb_ids:
            results = download_category(opentdb_id, token)
            for result in results:
                text = urllib.parse.unquote(result["question"])
                if text in seen_texts:
                    continue
                seen_texts.add(text)
                questions.append({
                    "id": len(questions),
                    "category": category,
                    "opentdbCategory": opentdb_id,
                    "difficulty": result["difficulty"],
                    "question": text,
                    "correctAnswer": urllib.parse.unquote(result["correct_answer"]),
                    "incorrectAnswers": [urllib.parse.unquote(a) for a in result["incorrect_answers"]],
                })
            print(f"Categoría {opentdb_id}: {len(results)} preguntas")
    ENGLISH_FILE.write_text(json.dumps(questions, ensure_ascii=False, indent=1))
    print(f"{len(questions)} preguntas guardadas en {ENGLISH_FILE}")


# MARK: - Traducción

SYSTEM_PROMPT = """Traduces preguntas de un juego de trivial del inglés al español de España.

Para cada pregunta:
- Traduce la pregunta, la respuesta correcta y las 3 incorrectas, en el mismo orden.
- Usa español de España natural, con signos de apertura (¿ ¡) y comillas latinas « » para títulos de obras.
- Usa el nombre en español de personas, lugares, obras y conceptos cuando exista y sea el habitual en España (por ejemplo, «El Padrino», «Londres»). Si una película, serie o libro se conoce en España con su título original, déjalo así.
- Convierte unidades solo si la pregunta deja de tener sentido sin hacerlo; nunca cambies el valor de una respuesta.
- No añadas pistas ni cambies la dificultad.

Marca keep = false, y explica el motivo en reason, cuando la pregunta no funcione en español: juegos de palabras o preguntas sobre la lengua inglesa, respuestas que dejarían de ser correctas o quedarían ambiguas al traducirse, o datos que probablemente estén desactualizados. Si keep = true, deja reason vacío."""

TRANSLATION_SCHEMA = {
    "type": "object",
    "properties": {
        "translations": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "id": {"type": "integer"},
                    "question": {"type": "string"},
                    "correctAnswer": {"type": "string"},
                    "incorrectAnswers": {"type": "array", "items": {"type": "string"}},
                    "keep": {"type": "boolean"},
                    "reason": {"type": "string"},
                },
                "required": ["id", "question", "correctAnswer", "incorrectAnswers", "keep", "reason"],
                "additionalProperties": False,
            },
        },
    },
    "required": ["translations"],
    "additionalProperties": False,
}


def translation_request(chunk_index, chunk):
    from anthropic.types.message_create_params import MessageCreateParamsNonStreaming
    from anthropic.types.messages.batch_create_params import Request

    to_translate = [
        {key: q[key] for key in ("id", "question", "correctAnswer", "incorrectAnswers")}
        for q in chunk
    ]
    return Request(
        custom_id=f"chunk-{chunk_index}",
        params=MessageCreateParamsNonStreaming(
            model=MODEL,
            max_tokens=16000,
            system=SYSTEM_PROMPT,
            output_config={
                "effort": "medium",
                "format": {"type": "json_schema", "schema": TRANSLATION_SCHEMA},
            },
            messages=[{"role": "user", "content": json.dumps(to_translate, ensure_ascii=False)}],
        ),
    )


def translate(args):
    import anthropic

    english = json.loads(ENGLISH_FILE.read_text())
    if args.limit:
        english = english[:args.limit]
    client = anthropic.Anthropic()

    if BATCH_ID_FILE.exists():
        batch_id = BATCH_ID_FILE.read_text().strip()
        print(f"Se retoma el lote {batch_id}")
    else:
        chunks = [english[i:i + QUESTIONS_PER_REQUEST] for i in range(0, len(english), QUESTIONS_PER_REQUEST)]
        batch = client.messages.batches.create(
            requests=[translation_request(i, chunk) for i, chunk in enumerate(chunks)]
        )
        batch_id = batch.id
        BATCH_ID_FILE.write_text(batch_id)
        print(f"Lote {batch_id} creado con {len(chunks)} peticiones ({len(english)} preguntas)")

    while True:
        batch = client.messages.batches.retrieve(batch_id)
        if batch.processing_status == "ended":
            break
        print(f"En proceso: {batch.request_counts.processing} peticiones pendientes...")
        time.sleep(60)

    by_id = {q["id"]: q for q in english}
    reviewed = []
    failed_chunks = []
    for result in client.messages.batches.results(batch_id):
        if result.result.type != "succeeded":
            failed_chunks.append(f"{result.custom_id} ({result.result.type})")
            continue
        message = result.result.message
        if message.stop_reason != "end_turn":
            failed_chunks.append(f"{result.custom_id} (stop_reason {message.stop_reason})")
            continue
        text = next(block.text for block in message.content if block.type == "text")
        for t in json.loads(text)["translations"]:
            original = by_id.get(t["id"])
            if original is None or len(t["incorrectAnswers"]) != 3:
                failed_chunks.append(f"{result.custom_id} (pregunta {t['id']} mal formada)")
                continue
            reviewed.append({
                "id": t["id"],
                "category": original["category"],
                "difficulty": original["difficulty"],
                "question": t["question"],
                "correctAnswer": t["correctAnswer"],
                "incorrectAnswers": t["incorrectAnswers"],
                "keep": t["keep"],
                "reason": t["reason"],
                "original": original["question"],
                "originalCorrectAnswer": original["correctAnswer"],
            })

    reviewed.sort(key=lambda q: q["id"])
    REVIEW_FILE.write_text(json.dumps(reviewed, ensure_ascii=False, indent=1))
    discarded = sum(not q["keep"] for q in reviewed)
    print(f"{len(reviewed)} preguntas traducidas en {REVIEW_FILE} ({discarded} marcadas para descartar)")
    if failed_chunks:
        print("Peticiones con problemas (sus preguntas no están en el fichero):")
        for chunk in failed_chunks:
            print(f"  - {chunk}")
    BATCH_ID_FILE.unlink()


def merge(_args):
    """Junta las traducciones hechas a mano o por agentes (data/chunks/es_XX.json) en el fichero de revisión."""
    by_id = {q["id"]: q for q in json.loads(ENGLISH_FILE.read_text())}
    reviewed = []
    for path in sorted((DATA_DIR / "chunks").glob("es_*.json")):
        for t in json.loads(path.read_text()):
            original = by_id[t["id"]]
            if len(t["incorrectAnswers"]) != 3:
                sys.exit(f"{path.name}: la pregunta {t['id']} no tiene 3 respuestas incorrectas")
            reviewed.append({
                "id": t["id"],
                "category": original["category"],
                "difficulty": original["difficulty"],
                "question": t["question"],
                "correctAnswer": t["correctAnswer"],
                "incorrectAnswers": t["incorrectAnswers"],
                "keep": t["keep"],
                "reason": t["reason"],
                "original": original["question"],
                "originalCorrectAnswer": original["correctAnswer"],
            })
    missing = sorted(by_id.keys() - {q["id"] for q in reviewed})
    reviewed.sort(key=lambda q: q["id"])
    REVIEW_FILE.write_text(json.dumps(reviewed, ensure_ascii=False, indent=1))
    discarded = sum(not q["keep"] for q in reviewed)
    print(f"{len(reviewed)} preguntas en {REVIEW_FILE} ({discarded} marcadas para descartar)")
    if missing:
        print(f"Faltan {len(missing)} preguntas sin traducir: {missing[:20]}...")


# MARK: - Exportación

def export(_args):
    """Genera el JSON con el formato de Question de las apps: category, text, answers, correctAnswer."""
    reviewed = json.loads(REVIEW_FILE.read_text())
    rng = random.Random(42)  # mismo orden de respuestas en cada exportación
    # Las apps distinguen las preguntas por su texto (historial por jugador): no puede haber repetidas
    seen_texts = set(re.findall(r'text: "(.*?)",', LOCAL_REPOSITORY.read_text()))
    questions = []
    for q in reviewed:
        if not q["keep"] or q["question"] in seen_texts:
            continue
        seen_texts.add(q["question"])
        answers = [q["correctAnswer"]] + q["incorrectAnswers"]
        rng.shuffle(answers)
        questions.append({
            "category": q["category"],
            "text": q["question"],
            "answers": answers,
            "correctAnswer": answers.index(q["correctAnswer"]),
        })
    content = json.dumps(questions, ensure_ascii=False, separators=(",", ":")).encode()
    EXPORT_FILE.write_bytes(content)
    print(f"{len(questions)} preguntas en {EXPORT_FILE}")
    print_size(content)


def print_size(content):
    print(f"Tamaño: {len(content) / 1024:.0f} KB sin comprimir, "
          f"{len(gzip.compress(content)) / 1024:.0f} KB comprimido (aprox. lo que ocupa dentro del .ipa/.apk)")


def stats(_args):
    """Estima el tamaño del banco con las preguntas en inglés, antes de traducir."""
    english = json.loads(ENGLISH_FILE.read_text())
    by_category = {}
    for q in english:
        by_category[q["category"]] = by_category.get(q["category"], 0) + 1
    print(f"{len(english)} preguntas por categoría: {dict(sorted(by_category.items()))}")
    sample = [{"category": q["category"], "text": q["question"],
               "answers": [q["correctAnswer"]] + q["incorrectAnswers"], "correctAnswer": 0} for q in english]
    print_size(json.dumps(sample, ensure_ascii=False, separators=(",", ":")).encode())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(required=True)
    commands.add_parser("download", help="descarga las preguntas en inglés").set_defaults(run=download)
    translate_parser = commands.add_parser("translate", help="traduce con un lote de la Claude API")
    translate_parser.add_argument("--limit", type=int, help="traduce solo las N primeras (para probar)")
    translate_parser.set_defaults(run=translate)
    commands.add_parser("merge", help="junta las traducciones de data/chunks/es_XX.json").set_defaults(run=merge)
    commands.add_parser("export", help="genera el JSON para las apps").set_defaults(run=export)
    commands.add_parser("stats", help="cuenta preguntas y estima el tamaño").set_defaults(run=stats)
    parsed = parser.parse_args()
    parsed.run(parsed)
