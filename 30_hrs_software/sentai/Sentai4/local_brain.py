import os
import base64
import json
import uuid
from flask import Flask, request
import google.generativeai as genai
from googleapiclient.discovery import build
from google.oauth2.credentials import Credentials
from dotenv import load_dotenv

# Load Environment Variables
load_dotenv()
GENAI_API_KEY = os.getenv("GROQ_API_KEY") # We used Groq key before but user says Gemini
# If the user has a Gemini API key in .env, use it. Otherwise placeholder.
if not GENAI_API_KEY:
    GENAI_API_KEY = "YOUR_GEMINI_API_KEY"

# Setup Gemini 1.5 Flash
genai.configure(api_key=GENAI_API_KEY)
model = genai.GenerativeModel('gemini-1.5-flash')

app = Flask(__name__)

CATEGORIES = [
    'Account Suspension', 'Performance Issue', 'Subscription Cancellation',
    'Feature Request', 'Payment Problem', 'Security Concern',
    'Refund Request', 'Login Issue', 'Bug Report', 'Data Sync Issue', 'Default'
]

@app.route('/')
def status():
    return {
        "status": "online",
        "service": "Sentai Local Brain",
        "endpoint": "/webhook (POST only)"
    }, 200

def analyze_with_gemini(text):
    prompt = f"Categorize this ticket: '{text}'. Output JSON with category (from {CATEGORIES}), emotion_risk (high/medium/low risk), and payment_info (utr/status if applicable)."
    response = model.generate_content(prompt)
    try:
        raw = response.text.strip()
        if "```json" in raw:
            raw = raw.split("```json")[1].split("```")[0].strip()
        return json.loads(raw)
    except:
        return {"category": "Default", "emotion_risk": "medium risk"}

@app.route('/webhook', methods=['POST'])
def gmail_webhook():
    """
    Receives Pub/Sub push notification (via Ngrok).
    """
    data = request.get_json()
    if not data:
        return "No data", 400

    print(f"📩 Webhook received: {data}")
    
    # 1. Logic to fetch the email using Gmail API and historyId
    try:
        with open('token.json', 'r') as f:
            creds_data = json.load(f)
        creds = Credentials.from_authorized_user_info(creds_data)
        service = build('gmail', 'v1', credentials=creds)
        
        results = service.users().messages().list(userId='me', q='is:unread').execute()
        messages = results.get('messages', [])
        
        if not messages:
            return "No messages", 200

        msg_id = messages[0]['id']
        msg = service.users().messages().get(userId='me', id=msg_id).execute()
        
        # Extract metadata
        headers = msg['payload']['headers']
        sender = next(h['value'] for h in headers if h['name'] == 'From')
        body = base64.urlsafe_b64decode(msg['snippet']).decode('utf-8') 
        
        # 2. Intelligence Logic
        analysis = analyze_with_gemini(body)
        category = analysis.get("category", "Default")
        risk = analysis.get("emotion_risk", "medium risk")

        # 3. Process Ticket (Firebase write removed)
        ticket_id = f"TKT-{uuid.uuid4().hex[:6].upper()}"
        print(f"✅ Ticket {ticket_id} processed locally. (Firebase storage disabled)")
        print(f"   Sender: {sender}")
        print(f"   Category: {category}")
        print(f"   Risk: {risk}")
        
        # Mark as read
        service.users().messages().batchModify(userId='me', body={'ids': [msg_id], 'removeLabelIds': ['UNREAD']}).execute()
        
    except Exception as e:
        print(f"❌ Brain Webhook Error: {e}")
        return str(e), 500
    
    return "OK", 200

if __name__ == '__main__':
    # Running on port 5001 to avoid conflict with local UI (flask_app.py)
    app.run(port=5001)
