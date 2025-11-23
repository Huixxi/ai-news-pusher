"""Automated AI news collector that merges multiple sources into a single digest."""
from __future__ import annotations

import asyncio
import datetime as dt
import importlib
import os
from dataclasses import dataclass
from typing import Iterable, List, Optional

import httpx
from bs4 import BeautifulSoup
from dotenv import load_dotenv
from openai import AsyncOpenAI
from pydantic import BaseModel

try:  # Optional dependency, documented in requirements.txt
    feedparser = importlib.import_module("feedparser")
except ImportError as exc:  # pragma: no cover - surfaces during setup
    raise ImportError("Missing dependency feedparser. Run `pip install -r backend/requirements.txt`.") from exc

load_dotenv()

OPENAI_API_KEY = os.getenv("OPENAI_API_KEY")
SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_SERVICE_KEY")
DIGEST_TABLE = os.getenv("SUPABASE_TABLE", "ai_news_digest")
DIGEST_API_BASE = os.getenv("DIGEST_API_BASE")

HUGGING_FACE_RSS = "https://huggingface.co/blog/feed/rss"
OPENAI_RSS = "https://openai.com/blog/rss"
ANTHROPIC_RSS = "https://www.anthropic.com/news/rss.xml"
DEEPSEEK_RSS = "https://deepseek.com/blog/rss"
PWC_TRENDING = "https://paperswithcode.com/papers?format=rss"
SEMIA_RSS = "https://semianalysis.substack.com/feed"


@dataclass(slots=True)
class RawStory:
    id: str
    title: str
    summary: str
    link: str
    published_at: dt.datetime
    source: str
    category: str
    tags: list[str]


class DigestItem(BaseModel):
    id: str
    title: str
    summary: str
    url: str
    category: str
    publishedAt: dt.datetime
    tags: list[str]
    sourceName: str
    impactScore: float


async def fetch_rss(url: str, category: str, tags: list[str]) -> List[RawStory]:
    parsed = feedparser.parse(url)
    stories: List[RawStory] = []
    for entry in parsed.entries[:10]:
        published_parsed = entry.get("published_parsed")
        published_at = dt.datetime(*published_parsed[:6], tzinfo=dt.timezone.utc) if published_parsed else dt.datetime.now(dt.timezone.utc)
        summary = BeautifulSoup(entry.get("summary", ""), "lxml").text.strip()
        stories.append(
            RawStory(
                id=entry.get("id", entry.link),
                title=entry.title,
                summary=summary,
                link=entry.link,
                published_at=published_at,
                source=url,
                category=category,
                tags=tags,
            )
        )
    return stories


async def fetch_hf_models() -> List[RawStory]:
    url = "https://huggingface.co/api/models?sort=downloads&direction=-1&limit=8"
    async with httpx.AsyncClient(timeout=15) as client:
        response = await client.get(url)
        response.raise_for_status()
        data = response.json()
    now = dt.datetime.now(dt.timezone.utc)
    stories: List[RawStory] = []
    for model in data:
        stories.append(
            RawStory(
                id=f"hf-{model['id']}",
                title=f"Hugging Face 模型：{model['id']}",
                summary=model.get("cardData", {}).get("short_description", ""),
                link=f"https://huggingface.co/{model['id']}",
                published_at=now,
                source="HuggingFace",
                category="Open-Source Breakthroughs",
                tags=["HuggingFace", model.get("pipeline_tag", "model")],
            )
        )
    return stories


async def summarize_with_llm(stories: Iterable[RawStory]) -> list[DigestItem]:
    if not OPENAI_API_KEY:
        return [baseline_story_to_digest(story) for story in stories]

    client = AsyncOpenAI(api_key=OPENAI_API_KEY)
    tasks = []
    for story in stories:
        prompt = (
            "请把下面的新闻压缩成 2 句话, 保留技术细节和数字。\n"
            f"标题: {story.title}\n摘要: {story.summary}\n"
        )
        tasks.append(_call_openai(client, prompt, story))
    return await asyncio.gather(*tasks)


async def _call_openai(client: AsyncOpenAI, prompt: str, story: RawStory) -> DigestItem:
    completion = await client.responses.create(
        model="gpt-4.1-mini",
        input=prompt,
        temperature=0.3,
    )
    summary = completion.output[0].content[0].text if completion.output else story.summary
    return baseline_story_to_digest(story, summary)


def baseline_story_to_digest(story: RawStory, override_summary: Optional[str] = None) -> DigestItem:
    impact = _estimate_impact(story)
    return DigestItem(
        id=story.id,
        title=story.title,
        summary=override_summary or story.summary,
        url=story.link,
        category=story.category,
        publishedAt=story.published_at,
        tags=story.tags,
        sourceName=story.source,
        impactScore=impact,
    )


def _estimate_impact(story: RawStory) -> float:
    base = 0.6
    if any(token in story.title.lower() for token in ["gpt", "mistral", "blackwell", "llama", "deepseek"]):
        base += 0.25
    if "release" in story.title.lower() or "发布" in story.title:
        base += 0.1
    return min(base, 0.99)


async def persist(items: list[DigestItem]) -> None:
    if DIGEST_API_BASE:
        await _persist_via_ingress(items)
    elif SUPABASE_URL and SUPABASE_KEY:
        await _persist_via_supabase(items)
    else:
        raise RuntimeError("No persistence layer configured")


async def _persist_via_ingress(items: list[DigestItem]) -> None:
    async with httpx.AsyncClient(timeout=15) as client:
        response = await client.post(
            f"{DIGEST_API_BASE}/ingest",
            json=[item.model_dump(by_alias=True) for item in items],
            headers={"Authorization": f"Bearer {SUPABASE_KEY}"} if SUPABASE_KEY else None,
        )
        response.raise_for_status()


async def _persist_via_supabase(items: list[DigestItem]) -> None:
    try:
        supabase_module = importlib.import_module("supabase")
    except ImportError as exc:  # pragma: no cover
        raise ImportError("Missing dependency supabase. Run `pip install -r backend/requirements.txt`.") from exc

    create_client = getattr(supabase_module, "create_client")
    client = create_client(SUPABASE_URL, SUPABASE_KEY)
    payload = [item.model_dump(by_alias=True) for item in items]
    client.table(DIGEST_TABLE).upsert(payload, on_conflict="id").execute()


async def main() -> None:
    rss_tasks = [
        fetch_rss(OPENAI_RSS, "Flagship Labs", ["OpenAI", "Frontier"]),
        fetch_rss(ANTHROPIC_RSS, "Flagship Labs", ["Anthropic"]),
        fetch_rss(DEEPSEEK_RSS, "Flagship Labs", ["DeepSeek"]),
        fetch_rss(HUGGING_FACE_RSS, "Open-Source Breakthroughs", ["HuggingFace"]),
        fetch_rss(SEMIA_RSS, "AI Hardware / Chips", ["Semiconductor"]),
        fetch_rss(PWC_TRENDING, "SOTA Benchmarks", ["PapersWithCode"]),
    ]
    extra_tasks = [fetch_hf_models()]

    all_stories = await asyncio.gather(*rss_tasks, *extra_tasks)
    flattened = _deduplicate([story for bucket in all_stories for story in bucket])
    summarized = await summarize_with_llm(flattened)
    await persist(summarized)


def _deduplicate(stories: Iterable[RawStory]) -> list[RawStory]:
    seen: set[str] = set()
    unique: list[RawStory] = []
    for story in sorted(stories, key=lambda s: s.published_at, reverse=True):
        if story.id in seen:
            continue
        seen.add(story.id)
        unique.append(story)
    return unique


if __name__ == "__main__":
    asyncio.run(main())
