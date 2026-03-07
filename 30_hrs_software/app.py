import re
import joblib
import logging
import traceback
import sys
import os
from fastapi import FastAPI, Request
import numpy as np
import sklearn
from sklearn.linear_model import LogisticRegression
from sklearn.multiclass import OneVsRestClassifier

# Set up logging
logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
file_handler = logging.FileHandler('backend_runtime.log')
file_handler.setFormatter(logging.Formatter('%(asctime)s - %(levelname)s - %(message)s'))
logger = logging.getLogger(__name__)
logger.addHandler(file_handler)

logger.info(f"App starting. Python: {sys.version}, Sklearn: {sklearn.__version__}")

# -----------------------
# Text Cleaning
# -----------------------
def clean_text(text):
    text = str(text).lower()
    text = re.sub(r'[^a-zA-Z ]', '', text)
    return text

# -----------------------
# Model Patching for Compatibility
# -----------------------
def patch_model(obj):
    """Recursively patch scikit-learn models for version compatibility."""
    if obj is None: return None
    if isinstance(obj, LogisticRegression):
        if not hasattr(obj, 'multi_class'):
            logger.info(f"Patching multi_class for {type(obj).__name__}")
            obj.multi_class = 'auto'
    elif isinstance(obj, OneVsRestClassifier):
        if hasattr(obj, 'estimators_'):
            for est in obj.estimators_: patch_model(est)
        if hasattr(obj, 'estimator'): patch_model(obj.estimator)
    elif hasattr(obj, '__dict__'):
        for attr, value in obj.__dict__.items():
            if not attr.startswith('__'): patch_model(value)
    elif isinstance(obj, list):
        for item in obj: patch_model(item)
    elif isinstance(obj, dict):
        for val in obj.values(): patch_model(val)
    return obj

# Initialize models
models = {}

# -----------------------
# Load ML Models
# -----------------------
def load_models():
    global models
    model_files = {
        "vectorizer": "models/vectorizer.pkl",
        "advanced_vectorizer": "models/advanced_vectorizer.pkl",
        "category": "models/category_model.pkl",
        "priority": "models/priority_model.pkl",
        "esc": "models/escalation_model.pkl",
        "resolution": "models/resolution_model.pkl",
        "intent": "models/intent_model.pkl",
        "intent_mlb": "models/intent_mlb.pkl",
        "churn": "models/churn_model.pkl",
        "complexity": "models/complexity_model.pkl",
        "root_cause": "models/root_cause_model.pkl",
        "satisfaction": "models/satisfaction_model.pkl",
        "sla": "models/sla_model.pkl",
        "res_time": "models/resolution_time_model.pkl",
        "rc_clusters": "models/root_cause_clusters.pkl",
        "ticket_clusters": "models/ticket_clusters.pkl"
    }
    
    for key, path in model_files.items():
        if os.path.exists(path):
            try:
                logger.info(f"Loading {key}...")
                obj = joblib.load(path)
                if "_model" in path or "_mlb" not in path: # MLB is just a label binarizer
                    obj = patch_model(obj)
                models[key] = obj
            except Exception as e:
                logger.warning(f"Failed to load {key}: {e}")
        else:
            logger.warning(f"File not found: {path}")

# Load at startup
load_models()

# -----------------------
# Prediction Functions
# -----------------------
def analyze_advanced(text):
    # Use advanced vectorizer if available, fallback to standard
    vec_obj = models.get("advanced_vectorizer") or models.get("vectorizer")
    if vec_obj is None:
        return {"error": "No vectorizer loaded"}
    
    clean = clean_text(text)
    vec = vec_obj.transform([clean])
    
    res = {}
    
# Helper for discrete predictions
    def safe_p(m_key, default):
        m = models.get(m_key)
        if not m: 
            return default
        try:
            val = m.predict(vec)[0]
            # Convert numpy types to native python types for JSON serialization
            if hasattr(val, "item"):
                val = val.item()
            logger.info(f"  {m_key}: {val}")
            return val
        except Exception as e:
            logger.warning(f"  {m_key} error: {e}")
            return default

    logger.info("Starting model predictions...")
    
    # Core Predictions
    res["category"] = safe_p("category", "N/A")
    res["priority"] = safe_p("priority", "Medium")
    res["resolution"] = safe_p("resolution", "Reviewing ticket...")
    res["intent"] = safe_p("intent", "General Support")
    
    # New Model Predictions
    res["churn_risk"] = safe_p("churn", "Low")
    res["complexity"] = safe_p("complexity", "Medium")
    res["root_cause"] = safe_p("root_cause", "Pending Analysis")
    res["predicted_satisfaction"] = safe_p("satisfaction", "Neutral")
    res["sla_compliance"] = safe_p("sla", "Low Risk")
    res["estimated_hours"] = str(safe_p("res_time", "Unknown"))
    
    # Clusters
    res["root_cause_cluster"] = safe_p("rc_clusters", "N/A")
    res["ticket_cluster"] = safe_p("ticket_clusters", "N/A")

    # Intent Labels (Multi-label parsing)
    try:
        if "intent" in models and "intent_mlb" in models:
            i_preds = models["intent"].predict(vec)
            labels = list(models["intent_mlb"].inverse_transform(i_preds)[0])
            # Convert labels to string if they are numpy types
            res["intents"] = [l.item() if hasattr(l, "item") else l for l in labels] if labels else ["General"]
        else:
            res["intents"] = [res["intent"]]
    except Exception as e:
        logger.warning(f"  intents error: {e}")
        res["intents"] = ["General"]

    # Escalation
    try:
        esc_m = models.get("esc")
        if esc_m and hasattr(esc_m, 'predict_proba'):
            p = esc_m.predict_proba(vec)[0]
            risk = float(p[1] if len(p) > 1 else p[0])
            res["escalation_risk"] = round(risk * 100, 1)
            res["escalation"] = "Yes" if risk > 0.5 else "No"
        else:
            res["escalation_risk"] = 50.0
            res["escalation"] = "No"
    except Exception as e:
        logger.warning(f"  escalation error: {e}")
        res["escalation_risk"] = 0.0
        res["escalation"] = "No"

    # Composite Scores
    res["urgency_score"] = 50.0 
    res["risk_score"] = round((float(res.get("escalation_risk", 50)) + 50) / 2, 1)
    
    logger.info("Predictions complete.")
    return res

# -----------------------
# FastAPI App
# -----------------------
app = FastAPI()

@app.get("/")
@app.get("/health")
def health():
    return {
        "status": "ok", 
        "models_count": len(models),
        "loaded_models": list(models.keys())
    }

@app.post("/weight/predict")
async def analyze_ticket(request: Request):
    try:
        body = await request.json()
        input_text = body.get("text", "Test")
        logger.info(f"Predict req: {input_text[:20]}...")
        preds = analyze_advanced(input_text)
        
        # If analyze_advanced failed and returned error dict
        if "error" in preds:
            return preds, 400

        return {
            "ticket": input_text,
            "predictions": preds,
            "nlp_insights": {
                "sentiment": {"label": "NEUTRAL", "score": 0.5},
                "summary": str(preds.get("resolution", "N/A")),
                "churn_risk": str(preds.get("churn_risk", "Low")),
                "complexity": str(preds.get("complexity", "Medium"))
            }
        }
    except Exception as e:
        logger.error(f"Endpoint Error: {e}")
        logger.error(traceback.format_exc())
        return {"error": str(e)}, 500
