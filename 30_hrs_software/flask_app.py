import os
import requests
from flask import Flask, render_template, request, flash

app = Flask(__name__)
app.secret_key = "super_secret_key"

# Updated to use port 8001
FASTAPI_URL = "http://127.0.0.1:8001/weight/predict"

@app.route("/", methods=["GET", "POST"])
def index():
    result = None
    if request.method == "POST":
        ticket_text = request.form.get("text", "").strip()
        if not ticket_text:
            flash("Please enter some text.", "error")
        else:
            try:
                # Send the input to the FastAPI backend via POST
                response = requests.post(FASTAPI_URL, json={"text": ticket_text})
                response.raise_for_status()
                # Parse JSON response
                result = response.json()
            except requests.exceptions.RequestException as e:
                flash(f"Failed to connect to FastAPI backend at {FASTAPI_URL}. Ensure uvicorn is running. Error: {e}", "error")
                
    return render_template("index.html", result=result, text_input=request.form.get("text", ""))

if __name__ == "__main__":
    # Run the Flask frontend on port 5000
    app.run(debug=True, host="0.0.0.0", port=5000)
