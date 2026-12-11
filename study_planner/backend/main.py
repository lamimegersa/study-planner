"""
Optional Study Planner AI Backend (FastAPI + LlamaIndex + Ollama/OpenAI).
Indexes the local bundled Study Planner JSON lessons and executes simple
plan-agent intent detection alongside RAG answers.

Run:
  pip install -r requirements.txt
  uvicorn main:app --reload --port 8000
"""

from __future__ import annotations

import json
import os
from pathlib import Path
from typing import Any

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

try:
    from llama_index.core import Document, VectorStoreIndex, Settings as LlamaSettings
    from llama_index.llms.ollama import Ollama
    from llama_index.embeddings.ollama import OllamaEmbedding
    LLAMA_AVAILABLE = True
except Exception:
    LLAMA_AVAILABLE = False

app = FastAPI(title="Study Planner RAG + Plan Agent API", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

DATA_DIR = Path(__file__).resolve().parent.parent / "assets" / "data" / "learn"


class AskRequest(BaseModel):
    query: str
    plans: list[dict[str, Any]] = []


def _load_lesson_docs() -> list[dict[str, str]]:
    docs: list[dict[str, str]] = []
    if not DATA_DIR.exists():
        return docs
    for path in sorted(DATA_DIR.glob("*.json")):
        try:
            payload = json.loads(path.read_text(encoding="utf-8"))
        except Exception:
            continue
        tech = payload.get("technology", path.stem)
        for mod in payload.get("modules", []):
            sections_text = "\n".join(
                f"{s.get('heading', '')}: {s.get('content', '')}" for s in mod.get("sections", [])
            )
            docs.append(
                {
                    "language": tech,
                    "moduleId": mod.get("id", ""),
                    "title": mod.get("title", ""),
                    "text": f"{tech} - {mod.get('title', '')}\n{sections_text}",
                }
            )
    return docs


LESSON_DOCS = _load_lesson_docs()
VECTOR_INDEX = None

if LLAMA_AVAILABLE and LESSON_DOCS and os.getenv("ENABLE_OLLAMA_RAG", "false").lower() == "true":
    try:
        model_name = os.getenv("OLLAMA_MODEL", "llama3.2")
        LlamaSettings.llm = Ollama(model=model_name, request_timeout=60.0)
        LlamaSettings.embed_model = OllamaEmbedding(model_name=os.getenv("OLLAMA_EMBED", "nomic-embed-text"))
        llama_docs = [
            Document(
                text=d["text"],
                metadata={"language": d["language"], "moduleId": d["moduleId"], "title": d["title"]},
            )
            for d in LESSON_DOCS
        ]
        VECTOR_INDEX = VectorStoreIndex.from_documents(llama_docs)
    except Exception:
        VECTOR_INDEX = None


@app.get("/health")
def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "documentsIndexed": len(LESSON_DOCS),
        "llamaIndexVectorActive": VECTOR_INDEX is not None,
    }


@app.post("/ask")
def ask(req: AskRequest) -> dict[str, Any]:
    q = req.query.strip()
    lower = q.lower()

    # Simple Plan Agent Actions
    if any(k in lower for k in ("reschedule", "missed", "behind")):
        target = next((p for p in req.plans if p.get("status") == "active"), req.plans[0] if req.plans else None)
        if target:
            return {
                "answer": f"Got it — I have rescheduled remaining unfinished modules in \"{target.get('name')}\" across your remaining days.",
                "action": {"type": "reschedule", "planId": target.get("id"), "summary": f"Rescheduled {target.get('name')}"},
                "citations": [],
            }

    if "pause" in lower and req.plans:
        target = next((p for p in req.plans if p.get("status") == "active"), req.plans[0])
        return {
            "answer": f"Paused \"{target.get('name')}\".",
            "action": {"type": "pause", "planId": target.get("id"), "summary": f"Paused {target.get('name')}"},
            "citations": [],
        }

    # LlamaIndex vector RAG when Ollama is active
    if VECTOR_INDEX is not None:
        engine = VECTOR_INDEX.as_query_engine(similarity_top_k=3)
        response = engine.query(q)
        citations = [
            {
                "language": node.metadata.get("language", ""),
                "moduleId": node.metadata.get("moduleId", ""),
                "title": node.metadata.get("title", ""),
                "snippet": node.get_content()[:200],
            }
            for node in response.source_nodes
        ]
        return {"answer": str(response), "action": None, "citations": citations}

    # Lightweight keyword fallback inside Python API if Ollama isn't running locally
    tokens = {t for t in lower.split() if len(t) > 2}
    scored = []
    for d in LESSON_DOCS:
        hay = d["text"].lower()
        score = sum(3 if t in d["title"].lower() else (1 if t in hay else 0) for t in tokens)
        if score > 0:
            scored.append((score, d))
    scored.sort(key=lambda x: x[0], reverse=True)
    top = [item[1] for item in scored[:3]]
    if not top:
        return {
            "answer": "No matching lesson found. Try asking about functions, classes, async/await, or rescheduling.",
            "action": None,
            "citations": [],
        }
    return {
        "answer": f"From {top[0]['language']} — {top[0]['title']}: {top[0]['text'][:280]}...",
        "action": None,
        "citations": [
            {
                "language": c["language"],
                "moduleId": c["moduleId"],
                "title": c["title"],
                "snippet": c["text"][:180],
            }
            for c in top
        ],
    }
