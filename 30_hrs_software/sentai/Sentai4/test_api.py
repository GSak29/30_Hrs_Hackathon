import requests
import json

url = "http://127.0.0.1:8000/weight/predict"
payload = {"text": "My MacOS system is crashing when I try to login. This is terrible!"}
headers = {"Content-Type": "application/json"}

try:
    print(f"Sending request to {url}...")
    response = requests.post(url, json=payload, headers=headers)
    print(f"Status: {response.status_code}")
    if response.ok:
        res = response.json()
        print(f"Detected Category: {res['predictions']['category']}")
        print(f"Detected Priority: {res['predictions']['priority']}")
        print(json.dumps(res, indent=4))
except Exception as e:
    print(f"Error: {e}")
