"""
intelligence.py — Enterprise Conversational Intelligence Module
Uses Groq (LLaMA 3.3 70B) to extract multi-dimensional NLP insights
from customer support ticket descriptions via batch processing.
"""

import json
import os
import time
from groq import Groq
import pandas as pd
from dotenv import load_dotenv

load_dotenv()

# ---------------------------------------------------------------------------
# Prompt template for batch processing
# ---------------------------------------------------------------------------
BATCH_PROMPT = """You are an enterprise-grade customer support intelligence engine.
Analyze each customer support ticket below and return a JSON array with one object per ticket.

Each object MUST have these exact keys:
- "ticket_index": the index number I provide
- "intent_labels": comma-separated multi-label intents (choose from: Billing, Technical, Account, Shipping, Returns, Churn Threat, Feedback, General Inquiry, Compliance, Escalation)
- "sentiment": one of "Positive", "Neutral", or "Negative"
- "sentiment_score": float from -1.0 (very negative) to 1.0 (very positive)
- "sentiment_flip": boolean — true if the text shows a conversation that started positive/neutral but turned negative
- "urgency_score": integer 0-100 representing how urgent the issue is
- "escalation_risk": float 0.0-1.0 representing the probability this needs escalation
- "summary": a concise 1-2 sentence summary of the core problem
- "suggested_resolution": a short, professional drafted email response (3-5 sentences max)

IMPORTANT RULES:
1. Return ONLY the raw JSON array. No markdown, no backticks, no explanation.
2. Ensure valid JSON. Use double quotes for strings.
3. Be precise and contextual in your analysis.

TICKETS:
{tickets_block}
"""


class TicketIntelligenceEngine:
    """Processes customer support tickets through Groq (LLaMA 3.3 70B) for
    multi-dimensional NLP intelligence extraction."""

    def __init__(self, api_key: str | None = None, batch_size: int = 5):
        self.api_key = api_key or os.getenv("GROQ_API_KEY")
        if not self.api_key:
            raise ValueError(
                "GROQ_API_KEY not found. Set it in .env or pass it directly."
            )
        self.client = Groq(api_key=self.api_key)
        self.model = "llama-3.3-70b-versatile"
        self.batch_size = batch_size

    # ------------------------------------------------------------------
    # Priority formula
    # ------------------------------------------------------------------
    @staticmethod
    def compute_priority(urgency: float, escalation_risk: float, sentiment_score: float) -> float:
        """
        Priority = (Urgency × 0.4) + (EscalationRisk × 100 × 0.4)
                   + ((1 - NormalizedSentiment) × 0.2 × 100)
        where NormalizedSentiment maps [-1, 1] → [0, 1]
        """
        norm_sentiment = (sentiment_score + 1.0) / 2.0  # map [-1,1] → [0,1]
        priority = (
            (urgency * 0.4)
            + (escalation_risk * 100 * 0.4)
            + ((1.0 - norm_sentiment) * 0.2 * 100)
        )
        return round(min(max(priority, 0), 100), 2)

    @staticmethod
    def risk_level(priority_score: float) -> str:
        if priority_score >= 70:
            return "High"
        elif priority_score >= 40:
            return "Medium"
        return "Low"

    # ------------------------------------------------------------------
    # Build the text block for a batch of tickets
    # ------------------------------------------------------------------
    @staticmethod
    def _build_tickets_block(batch: pd.DataFrame) -> str:
        lines = []
        for idx, row in batch.iterrows():
            desc = str(row.get("issue_description", ""))[:1000]  # cap length
            lines.append(
                f"[Ticket Index: {idx}]\n"
                f"Product: {row.get('product', 'N/A')}\n"
                f"Category: {row.get('category', 'N/A')}\n"
                f"Priority: {row.get('priority', 'N/A')}\n"
                f"Escalated: {row.get('escalated', 'N/A')}\n"
                f"SLA Breached: {row.get('sla_breached', 'N/A')}\n"
                f"Issue: {desc}\n"
            )
        return "\n---\n".join(lines)

    # ------------------------------------------------------------------
    # Call Groq for one batch
    # ------------------------------------------------------------------
    def _process_batch(self, batch: pd.DataFrame, retries: int = 2) -> list[dict]:
        tickets_block = self._build_tickets_block(batch)
        prompt = BATCH_PROMPT.format(tickets_block=tickets_block)

        for attempt in range(retries + 1):
            try:
                response = self.client.chat.completions.create(
                    model=self.model,
                    messages=[
                        {
                            "role": "system",
                            "content": "You are a JSON-only response bot. Return only valid JSON arrays. No markdown formatting."
                        },
                        {
                            "role": "user",
                            "content": prompt
                        }
                    ],
                    temperature=0.2,
                    max_tokens=4096,
                )
                text = response.choices[0].message.content.strip()
                # Strip markdown code fences if present
                if text.startswith("```"):
                    text = text.split("\n", 1)[1]
                if text.endswith("```"):
                    text = text.rsplit("```", 1)[0]
                text = text.strip()
                results = json.loads(text)
                if isinstance(results, list):
                    return results
            except Exception as e:
                print(f"[Intelligence] Batch attempt {attempt+1} failed: {e}")
                if attempt < retries:
                    time.sleep(1.5 * (attempt + 1))
        # Return empty defaults on total failure
        return [self._default_result(idx) for idx in batch.index]

    @staticmethod
    def _default_result(idx) -> dict:
        return {
            "ticket_index": idx,
            "intent_labels": "General Inquiry",
            "sentiment": "Neutral",
            "sentiment_score": 0.0,
            "sentiment_flip": False,
            "urgency_score": 50,
            "escalation_risk": 0.5,
            "summary": "Unable to analyze — API error.",
            "suggested_resolution": "We apologize for the inconvenience. Our team is reviewing your ticket and will respond shortly.",
        }

    # ------------------------------------------------------------------
    # Public: process entire DataFrame
    # ------------------------------------------------------------------
    def process(self, df: pd.DataFrame) -> pd.DataFrame:
        """Enrich the DataFrame with 10 AI intelligence columns."""
        all_results: dict[int, dict] = {}
        total = len(df)

        for start in range(0, total, self.batch_size):
            end = min(start + self.batch_size, total)
            batch = df.iloc[start:end]
            print(f"[Intelligence] Processing tickets {start+1}-{end} of {total}...")

            batch_results = self._process_batch(batch)

            # Map results back by index
            for i, result in enumerate(batch_results):
                actual_idx = batch.index[i] if i < len(batch) else None
                if actual_idx is not None:
                    all_results[actual_idx] = result

            # Respectful rate limiting for Groq free tier
            if end < total:
                time.sleep(1.0)

        # Build new columns
        ai_intent = []
        ai_sentiment = []
        ai_sentiment_score = []
        ai_sentiment_flip = []
        ai_urgency = []
        ai_escalation_risk = []
        ai_priority = []
        ai_summary = []
        ai_resolution = []
        ai_risk = []

        for idx in df.index:
            r = all_results.get(idx, self._default_result(idx))
            urgency = float(r.get("urgency_score", 50))
            esc_risk = float(r.get("escalation_risk", 0.5))
            sent_score = float(r.get("sentiment_score", 0.0))
            priority = self.compute_priority(urgency, esc_risk, sent_score)

            ai_intent.append(r.get("intent_labels", "General Inquiry"))
            ai_sentiment.append(r.get("sentiment", "Neutral"))
            ai_sentiment_score.append(sent_score)
            ai_sentiment_flip.append(bool(r.get("sentiment_flip", False)))
            ai_urgency.append(urgency)
            ai_escalation_risk.append(esc_risk)
            ai_priority.append(priority)
            ai_summary.append(r.get("summary", "N/A"))
            ai_resolution.append(r.get("suggested_resolution", "N/A"))
            ai_risk.append(self.risk_level(priority))

        df = df.copy()
        df["ai_intent_labels"] = ai_intent
        df["ai_sentiment"] = ai_sentiment
        df["ai_sentiment_score"] = ai_sentiment_score
        df["ai_sentiment_flip"] = ai_sentiment_flip
        df["ai_urgency_score"] = ai_urgency
        df["ai_escalation_risk"] = ai_escalation_risk
        df["ai_priority_score"] = ai_priority
        df["ai_summary"] = ai_summary
        df["ai_suggested_resolution"] = ai_resolution
        df["ai_risk_level"] = ai_risk

        return df
