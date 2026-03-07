import os
import requests
import subprocess
import pandas as pd
import io
import time
from urllib.parse import urlparse
from tempfile import NamedTemporaryFile
from flask import Flask, render_template, request, flash, redirect, url_for, jsonify, session
from dotenv import load_dotenv
from deep_translator import GoogleTranslator
import firebase_admin
from firebase_admin import credentials, firestore
import functools

# Import local AI services
from services.priority_scoring import calculate_priority_score
from services.knowledge_builder import get_kb_suggestions

# Load environment variables
load_dotenv()

app = Flask(__name__)
app.secret_key = "super_secret_key"

# This URL points to the FastAPI app's endpoint
FASTAPI_URL = "http://127.0.0.1:8000/weight/predict"

# --------------------------------------------------------------------------
# Firebase Initialization
# --------------------------------------------------------------------------
# Path provided by user: d:\sentai\sentai\sentai-6a1ec-firebase-adminsdk-fbsvc-5987a22c48.json
FIREBASE_JSON_PATH = r"d:\sentai\sentai\sentai-6a1ec-firebase-adminsdk-fbsvc-5987a22c48.json"
try:
    if os.path.exists(FIREBASE_JSON_PATH):
        cred = credentials.Certificate(FIREBASE_JSON_PATH)
        firebase_admin.initialize_app(cred)
        db = firestore.client()
        print("🔥 Firebase initialized successfully.")
    else:
        print(f"⚠️ Firebase JSON not found at {FIREBASE_JSON_PATH}")
        db = None
except Exception as e:
    print(f"❌ Firebase Init Error: {e}")
    db = None


def get_predictions(text):
    if not text:
        return None
    try:
        response = requests.post(FASTAPI_URL, json={"text": text})
        response.raise_for_status()
        return response.json()
    except Exception as e:
        print(f"Prediction Error: {e}")
        return None

def send_via_node(recipient, content, category, email_type="resolution"):
    """Calls the Node.js mailer.js (The 'Super Mailer') via subprocess."""
    try:
        # Pass the email_type (alert or resolution) as the 4th argument
        cmd = ["node", "mailer.js", recipient, content, category, email_type]
        subprocess.Popen(cmd) 
        return True
    except Exception as e:
        print(f"Node Mailer Error: {e}")
        return False

@app.route("/", methods=["GET", "POST"])
def index():
    result = None
    ticket_text = request.form.get("text", request.args.get("text", "")).strip()
    if ticket_text and (request.method == "POST" or request.args.get("text")):
        if not ticket_text:
            flash("Please enter some text.", "error")
        else:
            result = get_predictions(ticket_text)
            if not result:
                flash("Failed to connect to FastAPI backend. Ensure uvicorn is running.", "error")
            else:
                category = result['predictions']['category']
                resolution = result['predictions']['resolution']
                sentiment_label = result.get('nlp_insights', {}).get('conversation_sentiment', '')
                
                # 1. Smart Priority Scoring (from Sentai5)
                smart_score, smart_level = calculate_priority_score(ticket_text, sentiment_label)
                
                # 2. Knowledge Base suggestions (from Sentai5)
                kb_suggestions = get_kb_suggestions(category)
                
                # Attach to results for the UI template
                result['smart_scoring'] = {
                    'score': smart_score,
                    'level': smart_level
                }
                result['kb_suggestions'] = kb_suggestions

                # Alert logic
                if result['predictions']['priority'] == 'High' or smart_level in ['High', 'Critical']:
                    send_via_node(
                        os.getenv('SMTP_USER'), 
                        f"High Priority Issue Detected: {result['ticket']}", 
                        category,
                        email_type="alert"
                    )
                    flash("AI detected a High Priority issue. Alert sent via Super Mailer.", "info")
                
    return render_template("index.html", result=result, text_input=ticket_text)

@app.route("/upload_csv", methods=["POST"])
def upload_csv():
    if 'file' not in request.files:
        flash("No file part", "error")
        return redirect(url_for("index"))
    
    file = request.files['file']
    if file.filename == '':
        flash("No selected file", "error")
        return redirect(url_for("index"))
    
    if file and file.filename.endswith('.csv'):
        try:
            stream = io.StringIO(file.stream.read().decode("UTF8"), newline=None)
            df = pd.read_csv(stream)
            
            # Look for common column names for ticket text
            text_col = None
            for col in ['ticket_text', 'text', 'message', 'body', 'content', 'Ticket Description', 'issue_description', 'product issue description']:
                if col in df.columns:
                    text_col = col
                    break
            
            if not text_col:
                flash(f"CSV must contain one of these columns: ticket_text, text, message, body, content, or product issue description. Found: {list(df.columns)}", "error")
                return redirect(url_for("index"))

            # Process top 10 rows to avoid timeout/heavy load in demo
            batch_limit = 10
            batch_results = []
            
            for idx, row in df.head(batch_limit).iterrows():
                text = str(row[text_col])
                prediction = get_predictions(text)
                if prediction:
                    # Enrich batch results with smart scoring for "perfect model"
                    sentiment_label = prediction.get('nlp_insights', {}).get('conversation_sentiment', '')
                    smart_score, smart_level = calculate_priority_score(text, sentiment_label)
                    prediction['smart_scoring'] = {'score': smart_score, 'level': smart_level}
                    
                    # Add original metadata from CSV if present
                    prediction['csv_metadata'] = {
                        'name': row.get('customer name', 'Unkown'),
                        'email': row.get('customer gmail id', 'N/A'),
                        'os': row.get('operating system', 'N/A'),
                        'id': row.get('ticket id', 'N/A')
                    }
                    batch_results.append(prediction)
                    

            
            # Sort batch results: Priority (Critical/High -> Medium -> Low) and Risk Score (high to low)
            priority_map = {'Critical': 4, 'High': 3, 'Medium': 2, 'Low': 1}
            
            def sort_key(x):
                # Use smart_level if available, otherwise predictions.priority
                p_level = x.get('smart_scoring', {}).get('level') or x.get('predictions', {}).get('priority', 'Low')
                p_val = priority_map.get(p_level, 0)
                risk = x.get('predictions', {}).get('risk_score', 0)
                return (p_val, risk)

            batch_results.sort(key=sort_key, reverse=True)
            
            return render_template("index.html", batch_results=batch_results)
            
        except Exception as e:
            flash(f"Error processing CSV: {e}", "error")
            return redirect(url_for("index"))
    
    flash("Invalid file format. Please upload a CSV.", "error")
    return redirect(url_for("index"))

@app.route("/send_resolution", methods=["POST"])
def send_resolution():
    recipient = request.form.get("recipient")
    resolution = request.form.get("resolution")
    category = request.form.get("category")
    original_text = request.form.get("ticket_text", "")
    
    if not recipient or not resolution:
        flash("Missing recipient or resolution text.", "error")
        return redirect(url_for("index"))

    success = send_via_node(recipient, resolution, category)
    if success:
        flash(f"Resolution successfully sent to {recipient} via Super Mailer.", "info")
        

    else:
        flash("Failed to trigger Super Mailer.", "error")
    
    # Re-fetch predictions so the user stays on the same page with results visible
    result = get_predictions(original_text)
    return render_template("index.html", result=result, text_input=original_text)
    
@app.route("/process_email", methods=["POST"])
def process_email():
    """Endpoint for the Gmail listener to push tickets for AI processing."""
    data = request.json
    if not data or 'message' not in data or 'sender' not in data:
        return {"status": "error", "message": "Invalid data"}, 400
    
    sender = data['sender']
    message = data['message']
    
    print(f"📥 Processing incoming email from {sender}...")
    
    # 1. Get AI Predictions
    result = get_predictions(message)
    if not result:
        return {"status": "error", "message": "AI prediction failed"}, 500
    
    category = result['predictions']['category']
    resolution = result['predictions']['resolution']
    priority = result['predictions']['priority']
    
    # 2. Automatically send the suggested resolution back to the customer
    print(f"📤 Sending automated resolution to {sender} via Super Mailer...")
    send_via_node(sender, resolution, category)
    
    # 3. If High Priority, notify the internal SMTP_USER (IT Desk)
    if priority == 'High':
        send_via_node(
            os.getenv('SMTP_USER'), 
            f"URGENT TICKET FROM {sender}: {message}", 
            category,
            email_type="alert"
        )
        print("🚨 High priority alert triggered for IT Desk.")

    return {
        "status": "success", 
        "category": category, 
        "priority": priority,
        "recipient": sender
    }

@app.route("/speech-to-text", methods=["POST"])
def speech_to_text():
    if "audio" not in request.files:
        return jsonify({"error": "No audio file"}), 400
    
    audio_file = request.files["audio"]
    
    # Save temporarily
    temp_audio = NamedTemporaryFile(delete=False, suffix=".wav")
    audio_file.save(temp_audio.name)
    temp_audio.close()
    
    headers = {"authorization": "ea6292b62d554f7ea732d7b8ce02eebd"}
    
    try:
        # Upload
        with open(temp_audio.name, "rb") as f:
            upload_resp = requests.post("https://api.assemblyai.com/v2/upload", headers=headers, data=f)
        
        if upload_resp.status_code != 200:
            return jsonify({"error": "Audio upload failed"}), 500
        
        audio_url = upload_resp.json()["upload_url"]
        
        # Transcribe
        json_data = {
            "audio_url": audio_url,
            "language_detection": True,
            "speech_models": ["universal-3-pro", "universal-2"]
        }
        transcript_resp = requests.post("https://api.assemblyai.com/v2/transcript", headers=headers, json=json_data)
        transcript_id = transcript_resp.json()["id"]
        
        # Poll
        while True:
            polling_resp = requests.get(f"https://api.assemblyai.com/v2/transcript/{transcript_id}", headers=headers)
            polling_data = polling_resp.json()
            if polling_data["status"] == "completed":
                text = polling_data["text"]
                lang = polling_data.get("language_code", "en")
                
                # If not English, translate
                if lang != "en":
                    text = GoogleTranslator(source='auto', target='en').translate(text)
                    
                return jsonify({"text": text})
            elif polling_data["status"] == "error":
                return jsonify({"error": polling_data["error"]}), 500
            
            time.sleep(1)
            
    finally:
        os.unlink(temp_audio.name)

@app.route("/image-to-text", methods=["POST"])
def image_to_text():
    if "image" not in request.files:
        return jsonify({"error": "No image file"}), 400
    
    image_file = request.files["image"]
    
    headers = {"x-api-key": "a4a-Ta2hFNC92IuK1lP8ou436bO4PQB3R3fp"}
    url = "https://api4ai.cloud/ocr/v1/results"
    
    try:
        files = {"image": (image_file.filename, image_file.stream, image_file.mimetype)}
        response = requests.post(url, headers=headers, files=files)
        
        if response.status_code != 200:
            return jsonify({"error": "OCR failed"}), 500
            
        json_res = response.json()
        extracted_text = ""
        results = json_res.get("results", [])
        if results:
            entities = results[0].get("entities", [])
            for entity in entities:
                objects = entity.get("objects", [])
                for obj in objects:
                    if "entities" in obj:
                        for sub_ent in obj["entities"]:
                            if sub_ent.get("kind") == "text":
                                extracted_text += sub_ent.get("text", "") + " "
                    elif entity.get("kind") == "text":
                        extracted_text += entity.get("text", "") + " "
        
        if not extracted_text:
            text_lines = []
            for result in results:
                for entity in result.get("entities", []):
                    for obj in entity.get("objects", []):
                        for sub in obj.get("entities", []):
                            if sub.get("kind") == "text":
                                text_lines.append(sub.get("value", ""))
            extracted_text = " ".join(text_lines)
            
        if not extracted_text.strip():
            for r in results:
                for e in r.get("entities", []):
                    if "objects" in e:
                        for o in e["objects"]:
                            for s in o.get("entities", []):
                                if s.get("kind") == "text":
                                    extracted_text += s.get("value", "") + " "
                    if e.get("kind") == "text":
                        extracted_text += e.get("value", "") + " "
                        
        extracted_text = extracted_text.strip()
        
        if extracted_text:
            extracted_text = GoogleTranslator(source='auto', target='en').translate(extracted_text)
            
        return jsonify({"text": extracted_text})
        
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/tickets_raised")
def tickets_raised():
    """
    Fetches tickets from 'trash' collection, processes them with AI if not already in 'appeals',
    and displays them sorted by risk score and priority.
    """
    if not db:
        flash("Firebase is not initialized.", "error")
        return redirect(url_for("index"))

    # 1. Fetch data from trash
    try:
        trash_docs = db.collection("trash").stream()
        for doc in trash_docs:
            data = doc.to_dict()
            doc_id = doc.id
            ticket_id = data.get("ticket_id") or data.get("ticket id") or doc_id

            # Check if already processed in 'appeals'
            # We use ticket_id as a reference to avoid duplicates
            existing = db.collection("appeals").where("ticket_id", "==", ticket_id).limit(1).get()
            if not existing:
                # Process with AI
                issue_text = data.get("issue_description") or data.get("product issue description") or ""
                if issue_text:
                    prediction = get_predictions(issue_text)
                    if prediction:
                        category = prediction['predictions']['category']
                        resolution = prediction['predictions']['resolution']
                        sentiment_label = prediction.get('nlp_insights', {}).get('conversation_sentiment', '')
                        
                        smart_score, smart_level = calculate_priority_score(issue_text, sentiment_label)
                        
                        # Prepare enriched data
                        enriched_data = {
                            "ticket_id": ticket_id,
                            "customer_name": data.get("customer_name") or data.get("customer name", "Unknown"),
                            "customer_email": data.get("customer_email") or data.get("customer gmail id", "N/A"),
                            "issue_description": issue_text,
                            "category": category,
                            "suggested_resolution": resolution,
                            "priority": prediction['predictions']['priority'],
                            "risk_score": prediction['predictions']['risk_score'],
                            "smart_priority_score": smart_score,
                            "smart_priority_level": smart_level,
                            "timestamp": firestore.SERVER_TIMESTAMP
                        }
                        # Save to appeals
                        db.collection("appeals").add(enriched_data)
                        print(f"✅ Processed and saved ticket {ticket_id} to appeals.")

    except Exception as e:
        flash(f"Error processing trash tickets: {e}", "error")

    # 2. Fetch all from appeals for display
    processed_tickets = []
    try:
        appeals_docs = db.collection("appeals").stream()
        for doc in appeals_docs:
            t = doc.to_dict()
            t['id'] = doc.id
            processed_tickets.append(t)
    except Exception as e:
        flash(f"Error fetching appeals: {e}", "error")

    # 3. Sort by risk score (descending) and priority
    priority_map = {'Critical': 4, 'High': 3, 'Medium': 2, 'Low': 1}
    processed_tickets.sort(key=lambda x: (
        x.get('risk_score', 0), 
        priority_map.get(x.get('priority', 'Low'), 0)
    ), reverse=True)

    return render_template("tickets_raised.html", tickets=processed_tickets)

if __name__ == "__main__":
    app.run(debug=True, host="0.0.0.0", port=5000)
