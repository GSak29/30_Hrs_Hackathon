import os
import json

DATA_FILE = "data/knowledge_base.json"

def init_kb():
    if not os.path.exists("data"):
        os.makedirs("data")
    if not os.path.exists(DATA_FILE):
        with open(DATA_FILE, "w") as f:
            json.dump([], f)

def build_knowledge_base(ticket_text, category, resolution):
    init_kb()
    
    with open(DATA_FILE, "r") as f:
        kb = json.load(f)
        
    for entry in kb:
        # Check if identical question already exists
        if ticket_text.strip().lower() == entry["question"].strip().lower():
            return entry
            
    new_entry = {
        "question": ticket_text,
        "answer": resolution,
        "category": category
    }
    kb.append(new_entry)
    
    with open(DATA_FILE, "w") as f:
        json.dump(kb, f, indent=4)
        
    return new_entry

def get_kb_suggestions(category):
    init_kb()
    suggestions = []
    with open(DATA_FILE, "r") as f:
        kb = json.load(f)
        
    for entry in kb:
        if entry["category"] == category:
            suggestions.append(entry)
            
    return suggestions[:5] # Limit to top 5 suggestions
