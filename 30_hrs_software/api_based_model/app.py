"""
app.py — Flask server for Sentai: Enterprise Conversational Intelligence Engine
Routes: / (UI), /upload (CSV processing), /download/<filename> (enriched CSV)
"""

import os
import uuid
from datetime import datetime

import pandas as pd
from flask import Flask, jsonify, render_template, request, send_from_directory
from dotenv import load_dotenv

from intelligence import TicketIntelligenceEngine

load_dotenv()

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 100 * 1024 * 1024  # 100 MB max upload

OUTPUT_DIR = os.path.join(os.path.dirname(__file__), "output")
os.makedirs(OUTPUT_DIR, exist_ok=True)


@app.route("/")
def index():
    """Render the upload UI."""
    return render_template("index.html")


@app.route("/upload", methods=["POST"])
def upload():
    """Accept a CSV file, process it through the intelligence engine,
    and return enriched results as JSON + downloadable CSV."""
    if "file" not in request.files:
        return jsonify({"error": "No file uploaded."}), 400

    file = request.files["file"]
    if file.filename == "" or not file.filename.lower().endswith(".csv"):
        return jsonify({"error": "Please upload a valid CSV file."}), 400

    try:
        df = pd.read_csv(file)
    except Exception as e:
        return jsonify({"error": f"Failed to read CSV: {str(e)}"}), 400

    # Validate required columns
    required = ["ticket_id", "issue_description"]
    missing = [c for c in required if c not in df.columns]
    if missing:
        return jsonify({"error": f"Missing required columns: {', '.join(missing)}"}), 400

    # Limit rows for speed (default 50, configurable via query param)
    limit = request.args.get("limit", default=50, type=int)
    limit = max(1, min(limit, len(df)))
    df_subset = df.head(limit).copy()

    # Process through intelligence engine
    try:
        engine = TicketIntelligenceEngine()
        enriched_df = engine.process(df_subset)
    except ValueError as e:
        return jsonify({"error": str(e)}), 500
    except Exception as e:
        return jsonify({"error": f"Intelligence processing failed: {str(e)}"}), 500

    # Save enriched CSV
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    out_filename = f"sentai_enriched_{timestamp}_{uuid.uuid4().hex[:6]}.csv"
    out_path = os.path.join(OUTPUT_DIR, out_filename)
    enriched_df.to_csv(out_path, index=False)

    # Build response summary
    total = len(enriched_df)
    high_risk = enriched_df[enriched_df["ai_risk_level"] == "High"]
    medium_risk = enriched_df[enriched_df["ai_risk_level"] == "Medium"]
    low_risk = enriched_df[enriched_df["ai_risk_level"] == "Low"]
    sentiment_flips = enriched_df[enriched_df["ai_sentiment_flip"] == True]

    # Build high-risk tickets list for the table
    high_risk_tickets = []
    for _, row in high_risk.iterrows():
        high_risk_tickets.append({
            "ticket_id": str(row.get("ticket_id", "")),
            "customer_name": str(row.get("customer_name", "")),
            "product": str(row.get("product", "")),
            "category": str(row.get("category", "")),
            "ai_priority_score": row.get("ai_priority_score", 0),
            "ai_sentiment": str(row.get("ai_sentiment", "")),
            "ai_sentiment_score": row.get("ai_sentiment_score", 0),
            "ai_sentiment_flip": bool(row.get("ai_sentiment_flip", False)),
            "ai_intent_labels": str(row.get("ai_intent_labels", "")),
            "ai_escalation_risk": row.get("ai_escalation_risk", 0),
            "ai_urgency_score": row.get("ai_urgency_score", 0),
            "ai_summary": str(row.get("ai_summary", "")),
            "ai_suggested_resolution": str(row.get("ai_suggested_resolution", "")),
            "ai_risk_level": str(row.get("ai_risk_level", "")),
        })

    return jsonify({
        "success": True,
        "download_url": f"/download/{out_filename}",
        "summary": {
            "total_processed": total,
            "high_risk": len(high_risk),
            "medium_risk": len(medium_risk),
            "low_risk": len(low_risk),
            "sentiment_flips": len(sentiment_flips),
        },
        "high_risk_tickets": high_risk_tickets,
    })


@app.route("/analyze-text", methods=["POST"])
def analyze_text():
    """Accept raw text input and analyze it as a single ticket."""
    data = request.get_json()
    if not data or not data.get("text", "").strip():
        return jsonify({"error": "No text provided."}), 400

    text = data["text"].strip()
    product = data.get("product", "N/A")
    category = data.get("category", "N/A")
    priority = data.get("priority", "Medium")
    customer_name = data.get("customer_name", "Anonymous")

    # Build a single-row DataFrame
    df = pd.DataFrame([{
        "ticket_id": f"TEXT-{uuid.uuid4().hex[:6].upper()}",
        "customer_name": customer_name,
        "product": product,
        "category": category,
        "issue_description": text,
        "priority": priority,
        "escalated": False,
        "sla_breached": False,
    }])

    try:
        engine = TicketIntelligenceEngine()
        enriched_df = engine.process(df)
    except ValueError as e:
        return jsonify({"error": str(e)}), 500
    except Exception as e:
        return jsonify({"error": f"Intelligence processing failed: {str(e)}"}), 500

    row = enriched_df.iloc[0]
    return jsonify({
        "success": True,
        "result": {
            "ticket_id": str(row.get("ticket_id", "")),
            "customer_name": str(row.get("customer_name", "")),
            "product": str(row.get("product", "")),
            "category": str(row.get("category", "")),
            "ai_intent_labels": str(row.get("ai_intent_labels", "")),
            "ai_sentiment": str(row.get("ai_sentiment", "")),
            "ai_sentiment_score": float(row.get("ai_sentiment_score", 0)),
            "ai_sentiment_flip": bool(row.get("ai_sentiment_flip", False)),
            "ai_urgency_score": float(row.get("ai_urgency_score", 0)),
            "ai_escalation_risk": float(row.get("ai_escalation_risk", 0)),
            "ai_priority_score": float(row.get("ai_priority_score", 0)),
            "ai_summary": str(row.get("ai_summary", "")),
            "ai_suggested_resolution": str(row.get("ai_suggested_resolution", "")),
            "ai_risk_level": str(row.get("ai_risk_level", "")),
        }
    })


@app.route("/download/<filename>")
def download(filename):
    """Serve the enriched CSV file for download."""
    return send_from_directory(OUTPUT_DIR, filename, as_attachment=True)


if __name__ == "__main__":
    app.run(debug=True, host="0.0.0.0", port=5000)
