import json
import urllib.request

db_url = "https://crop-care-10fe6-default-rtdb.firebaseio.com"

def update_path(path, data):
    url = f"{db_url}/{path}.json"
    print(f"Updating {url}...")
    req = urllib.request.Request(url, data=json.dumps(data).encode(), method='PUT')
    try:
        with urllib.request.urlopen(req) as f:
            print(f"Status: {f.status}, Response: {f.read().decode()}")
    except Exception as e:
        print(f"Error: {e}")

# 1. Update sensors
update_path("liveData/zone1/sensors", {
    "moisture1": 30,
    "moisture2": 35,
    "rainDetection": "No Rain",
    "waterLevel": 85.0,
    "location": "Erode Zone 1"
})

# 2. Update valve control
update_path("control/valveControl/valves", {
    "1": False,
    "2": False
})

print("Firebase update complete.")
