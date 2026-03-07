import pandas as pd
import numpy as np
import re
import joblib
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.decomposition import NMF
from sklearn.preprocessing import MultiLabelBinarizer
from sklearn.multiclass import OneVsRestClassifier
import os
import random

print("Loading dataset...")
df = pd.read_csv("dataset/customer_support_tickets_200k.csv")

def clean_text(text):
    text = str(text).lower()
    text = re.sub(r'[^a-zA-Z ]', '', text)
    return text

print("Cleaning text...")
df['clean_text'] = df['issue_description'].astype(str).apply(clean_text)

# We want more robust vocabulary to fix mismatches like "my payment not completed"
print("Vectorizing...")
vectorizer = TfidfVectorizer(max_features=25000, stop_words='english', ngram_range=(1, 3))
X = vectorizer.fit_transform(df['clean_text'])

print("Training Category Model...")
category_model = LogisticRegression(max_iter=1000, n_jobs=-1, C=1.5)
category_model.fit(X, df['category'])

print("Training Priority Model...")
priority_model = LogisticRegression(max_iter=1000, n_jobs=-1)
priority_model.fit(X, df['priority'])

print("Training Escalation Risk Model...")
# Use escalated 'Yes' or 'No' mapped to boolean, output as proba
escalation_model = LogisticRegression(max_iter=1000, n_jobs=-1)
df['escalated_bool'] = df['escalated'].map({'Yes': 1, 'No': 0})
escalation_model.fit(X, df['escalated_bool'])

print("Training Suggested Resolution Model...")
resolution_model = LogisticRegression(max_iter=1000, n_jobs=-1)
resolution_model.fit(X, df['resolution_notes'])

print("Training Multi-label Intent Detector...")
# Synthetic intent multi-labels generation directly from category properties
intent_mapping = {
    'Payment Problem': ['Billing', 'Finance', 'Transaction'],
    'Login Issue': ['Account', 'Security', 'Access'],
    'Feature Request': ['Feedback', 'Product', 'Enhancement'],
    'Bug Report': ['Technical', 'Software', 'Support'],
    'Data Sync Issue': ['Technical', 'Data', 'Systems'],
    'Account Suspension': ['Account', 'Compliance', 'Security'],
    'Subscription Cancellation': ['Billing', 'Account', 'Churn-Risk'],
    'Refund Request': ['Billing', 'Finance', 'Customer-Service'],
    'Security Concern': ['Security', 'Privacy', 'Urgent'],
    'Performance Issue': ['Technical', 'Software', 'Infrastructure']
}

intents = []
for cat in df['category']:
    if pd.isna(cat) or cat not in intent_mapping:
         intents.append(['General'])
    else:
         choices = intent_mapping[cat]
         # pick 1 or 2 random labels for the intent so model learns combinations
         n_labels = random.choice([1, 2, 3])
         intents.append(random.sample(choices, min(n_labels, len(choices))))

mlb = MultiLabelBinarizer()
Y_intents = mlb.fit_transform(intents)
intent_model = OneVsRestClassifier(LogisticRegression(max_iter=1000, n_jobs=-1))
intent_model.fit(X, Y_intents)

print("Training Root Cause Clustering Model (NMF Topic Modeling)...")
root_cause_model = NMF(n_components=10, random_state=42, max_iter=200)
root_cause_model.fit(X)

print("Saving models...")
os.makedirs("models", exist_ok=True)
joblib.dump(vectorizer, "models/vectorizer.pkl")
joblib.dump(category_model, "models/category_model.pkl")
joblib.dump(priority_model, "models/priority_model.pkl")
joblib.dump(escalation_model, "models/escalation_model.pkl")
joblib.dump(resolution_model, "models/resolution_model.pkl")

joblib.dump(intent_model, "models/intent_model.pkl")
joblib.dump(mlb, "models/intent_mlb.pkl")
joblib.dump(root_cause_model, "models/root_cause_model.pkl")

print("All advanced features modeled and saved successfully.")
