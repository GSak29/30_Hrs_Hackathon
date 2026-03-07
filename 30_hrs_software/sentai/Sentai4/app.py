import os
import re
import json
import joblib
import numpy as np
from dotenv import load_dotenv
from groq import Groq
from fastapi import FastAPI
from pydantic import BaseModel

# Load environment variables
load_dotenv()
GROQ_API_KEY = os.getenv("GROQ_API_KEY")
groq_client = Groq(api_key=GROQ_API_KEY)

from transformers import pipeline

# -----------------------
# Text Cleaning
# -----------------------
def clean_text(text):
    text = str(text).lower()
    text = re.sub(r'[^a-zA-Z ]', '', text)
    return text

# -----------------------
# Load ML Models
# -----------------------
def fix_model(model):
    """Fix for scikit-learn version mismatch where multi_class attribute might be missing."""
    if hasattr(model, 'estimators_'): # For OneVsRestClassifier
        for est in model.estimators_:
            if not hasattr(est, 'multi_class'):
                est.multi_class = 'auto'
    elif not hasattr(model, 'multi_class'):
        model.multi_class = 'auto'
    return model

vectorizer = joblib.load("models/vectorizer.pkl")
category_model = fix_model(joblib.load("models/category_model.pkl"))
priority_model = fix_model(joblib.load("models/priority_model.pkl"))
esc_model = fix_model(joblib.load("models/escalation_model.pkl"))
resolution_model = fix_model(joblib.load("models/resolution_model.pkl"))
intent_model = fix_model(joblib.load("models/intent_model.pkl"))
intent_mlb = joblib.load("models/intent_mlb.pkl")

# -----------------------
# HuggingFace Models
# -----------------------
sentiment_model = pipeline("sentiment-analysis")
emotion_model = pipeline(
    "text-classification",
    model="j-hartmann/emotion-english-distilroberta-base"
)

# -----------------------
# LLM Logic for Category & Priority
# -----------------------
CATEGORIES = [
    'Account Suspension', 'Performance Issue', 'Subscription Cancellation', 
    'Feature Request', 'Payment Problem', 'Security Concern', 
    'Refund Request', 'Login Issue', 'Bug Report', 'Data Sync Issue'
]

def get_groq_enrichment(text, sentiment_label, emotion_label):
    """
    Calls Groq to determine strictly supervised Category and Priority.
    Rules:
    1. Priority Low: if payment is success or positive sentiment.
    2. Priority High: if sub or payment denied/cancel or negative emotion (esp. OS/software).
    3. Category: Strict list, priority to 'Payment Problem' if both sub/payment exist.
    """
    prompt = f"""
    Analyze the following support ticket text and determine the 'category' and 'priority'.
    
    TICKET TEXT: "{text}"
    PRE-DETECTED SENTIMENT: {sentiment_label}
    PRE-DETECTED EMOTION: {emotion_label}
    
    STRICT CATEGORIES:
    {CATEGORIES}
    
    RULES:
    - CATEGORY: If both 'subscription' and 'payment' are mentioned, prioritize 'Payment Problem'. 
    - PRIORITY: 
        - Set to 'Low' if payment is successful OR if the sentiment/context is positive.
        - Set to 'High' if subscription or payment is denied, cancelled, OR if the emotion is negative (especially for OS/Software related issues).
        - Otherwise, use 'Medium'.
    
    Output ONLY in valid JSON format:
    {{
        "category": "category_name",
        "priority": "High/Medium/Low"
    }}
    """
    
    try:
        response = groq_client.chat.completions.create(
            model="llama-3.3-70b-versatile",
            messages=[
                {"role": "system", "content": "You are a ticket classification expert. Return ONLY JSON."},
                {"role": "user", "content": prompt}
            ],
            response_format={"type": "json_object"}
        )
        data = json.loads(response.choices[0].message.content)
        
        # Validation
        if data.get("category") not in CATEGORIES:
            # Simple fallback search
            for cat in CATEGORIES:
                if cat.lower() in text.lower():
                    data["category"] = cat
                    break
            else:
                data["category"] = "Feature Request" # default fallback
        
        # Priority mapping fix (ensure it remains within common labels if needed)
        if data.get("priority") not in ["High", "Medium", "Low", "Urgent"]:
            data["priority"] = "Medium"

        return data
    except Exception as e:
        import traceback
        print(f"Groq API Error: {e}")
        traceback.print_exc()
        return None

# -----------------------
# Prediction Functions
# -----------------------
def analyze_advanced(text):
    clean = clean_text(text)
    vec = vectorizer.transform([clean])
    
    category = category_model.predict(vec)[0]
    priority = priority_model.predict(vec)[0]
    
    # Escalation risk
    esc_proba = esc_model.predict_proba(vec)[0]
    # It outputs [proba_0, proba_1] for boolean targets
    escalation_risk = float(esc_proba[1] if len(esc_proba) > 1 else esc_proba[0])
    escalation_text = "Yes" if escalation_risk > 0.5 else "No"
    
    # Intent detection
    intent_preds = intent_model.predict(vec)
    intents = list(intent_mlb.inverse_transform(intent_preds)[0])
    if not intents:
        intents = ["General Support"]
        
    # Resolution suggestion
    resolution = resolution_model.predict(vec)[0]
    
    # Priority handling (High/Urgent parsing for urgency score)
    try:
        priority_idx_urgent = list(priority_model.classes_).index("Urgent")
        urgency_score = float(priority_model.predict_proba(vec)[0][priority_idx_urgent])
    except ValueError:
        urgency_score = 0.5

    # Simple Risk Score based on escalation and urgency
    risk_score = round((escalation_risk + urgency_score) / 2 * 100, 1)

    return {
        "category": category,
        "priority": priority,
        "escalation": escalation_text,
        "escalation_risk": round(escalation_risk * 100, 1),
        "intents": intents,
        "resolution": resolution,
        "risk_score": risk_score,
        "urgency_score": round(urgency_score * 100, 1)
    }

def detect_sentiment(text):
    return sentiment_model(text)[0]

def detect_emotion(text):
    return emotion_model(text)[0]

def summarize_text(text):
    """
    Summarizes the ticket text using Groq API for a card display.
    """
    try:
        response = groq_client.chat.completions.create(
            model="llama-3.3-70b-versatile",
            messages=[
                {"role": "system", "content": "You are a support assistant. Summarize the following ticket issue in one short, clear, and professional sentence (maximum 15 words) for a dashboard card. Do not use quotes or prefixes like 'Summary:'."},
                {"role": "user", "content": text}
            ],
            max_tokens=50
        )
        return response.choices[0].message.content.strip().replace('"', '')
    except Exception as e:
        print(f"Groq Summarization Error: {e}")
        # Basic fallback to first part of text
        return f"{text[:80]}..."

# -----------------------
# FastAPI App
# -----------------------
app = FastAPI()

class Ticket(BaseModel):
    text: str

@app.post("/weight/predict")
def analyze_ticket(ticket: Ticket):
    text = ticket.text
    
    advanced_preds = analyze_advanced(text)
    sentiment = detect_sentiment(text)
    emotion = detect_emotion(text)
    summary = summarize_text(text)

    # Calculate overall sentiment score mapped to -1 to 1 based on positive/negative
    s_label = sentiment['label'].upper()
    s_score = sentiment['score'] if s_label == 'POSITIVE' else -sentiment['score']
    e_label = emotion['label']

    # ---------------------------------------------------------
    # Override with Groq Intelligence for Category and Priority
    # ---------------------------------------------------------
    groq_data = get_groq_enrichment(text, s_label, e_label)
    if groq_data:
        advanced_preds["category"] = groq_data.get("category", advanced_preds["category"])
        advanced_preds["priority"] = groq_data.get("priority", advanced_preds["priority"])

    return {
        "ticket": text,
        "predictions": advanced_preds,
        "nlp_insights": {
            "sentiment": sentiment,
            "sentiment_score": s_score,
            "conversation_sentiment": s_label, 
            "emotion": emotion,
            "summary": summary
        }
    }