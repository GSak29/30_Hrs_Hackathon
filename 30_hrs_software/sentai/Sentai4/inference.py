import joblib
import re
import os

def clean_text(text):
    """Same preprocessing used during training"""
    text = str(text).lower()
    text = re.sub(r'[^a-zA-Z ]', '', text)
    return text

def predict_ticket(text):
    # Ensure the model paths are correct relative to the script location (project root)
    base_dir = os.path.dirname(os.path.abspath(__file__))
    model_dir = os.path.join(base_dir, "models")
    
    try:
        # Load the models
        vectorizer = joblib.load(os.path.join(model_dir, "vectorizer.pkl"))
        category_model = joblib.load(os.path.join(model_dir, "category_model.pkl"))
        priority_model = joblib.load(os.path.join(model_dir, "priority_model.pkl"))
    except FileNotFoundError as e:
        print(f"Error loading models: {e}")
        return None

    # Process the text
    cleaned_text = clean_text(text)
    
    # Convert text to features
    vec = vectorizer.transform([cleaned_text])
    
    # Output inference classes
    category = category_model.predict(vec)[0]
    priority = priority_model.predict(vec)[0]
    
    return {
        "original_text": text,
        "cleaned_text": cleaned_text,
        "category": category,
        "priority": priority
    }

if __name__ == "__main__":
    print("--- ML Inference Pipeline Test ---")
    
    test_tickets = [
        "My account was hacked and someone stole my card!",
        "Can you add dark mode to the software?",
        "My payment failed and I am losing money!"
    ]
    
    for ticket in test_tickets:
        result = predict_ticket(ticket)
        if result:
            print(f"\nTicket: '{result['original_text']}'")
            print(f" Cleaned:  '{result['cleaned_text']}'")
            print(f" Category: {result['category']}")
            print(f" Priority: {result['priority']}")
