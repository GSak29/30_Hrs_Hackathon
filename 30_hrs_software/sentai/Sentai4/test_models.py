import joblib
import numpy as np

def fix_model(model):
    """Fix for scikit-learn version mismatch where multi_class attribute might be missing."""
    if hasattr(model, 'estimators_'): # For OneVsRestClassifier
        for est in model.estimators_:
            if not hasattr(est, 'multi_class'):
                est.multi_class = 'auto'
    elif not hasattr(model, 'multi_class'):
        model.multi_class = 'auto'
    return model

try:
    print("Loading models...")
    vectorizer = joblib.load("models/vectorizer.pkl")
    category_model = fix_model(joblib.load("models/category_model.pkl"))
    priority_model = fix_model(joblib.load("models/priority_model.pkl"))
    esc_model = fix_model(joblib.load("models/escalation_model.pkl"))
    resolution_model = fix_model(joblib.load("models/resolution_model.pkl"))
    intent_model = fix_model(joblib.load("models/intent_model.pkl"))
    intent_mlb = joblib.load("models/intent_mlb.pkl")

    test_text = "test ticket"
    vec = vectorizer.transform([test_text])
    
    print("Testing category_model.predict...")
    print(category_model.predict(vec))
    
    print("Testing priority_model.predict_proba...")
    print(priority_model.predict_proba(vec))
    
    print("Testing esc_model.predict_proba...")
    print(esc_model.predict_proba(vec))
    
    print("ALL MODELS LOADED AND WORKING IN BASIC TEST")
except Exception as e:
    print(f"ERROR: {e}")
    import traceback
    traceback.print_exc()
