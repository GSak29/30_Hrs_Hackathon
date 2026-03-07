import firebase_admin
from firebase_admin import credentials, firestore, db
import json

# Use the absolute path to your service account JSON file
cred_path = r"d:\30_hrs_Hardware\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"

if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

def fetch_realtime_data():
    print("--- Fetching Realtime Database Data ---")
    try:
        # Fetch everything from the root node
        ref = db.reference('/')
        data = ref.get()
        print(json.dumps(data, indent=4))
        return data
    except Exception as e:
        print(f"[ERROR] Realtime Database fetch failed: {e}")
        return None

def fetch_firestore_data():
    print("--- Fetching Firestore Data ---")
    try:
        db_fs = firestore.client()
        # Get all collections at the root level
        collections = db_fs.collections()
        fs_data = {}
        
        for collection in collections:
            fs_data[collection.id] = {}
            for doc in collection.stream():
                fs_data[collection.id][doc.id] = doc.to_dict()
                
        # Use default=str because some Firestore fields (like Timestamps) aren't JSON serializable directly
        print(json.dumps(fs_data, indent=4, default=str))
        return fs_data
    except Exception as e:
        print(f"[ERROR] Firestore fetch failed: {e}")
        return None

def main():
    rtdb_data = fetch_realtime_data()
    print("\n" + "="*50 + "\n")
    fs_data = fetch_firestore_data()

    # Save to a local JSON file for easy viewing
    output_filename = "fetched_firebase_data.json"
    try:
        with open(output_filename, "w", encoding="utf-8") as f:
            json.dump({
                "realtime_database": rtdb_data,
                "firestore": fs_data
            }, f, indent=4, default=str)
        print(f"\n[SUCCESS] All data successfully saved to '{output_filename}'")
    except Exception as e:
        print(f"\n[ERROR] Failed to save data to file: {e}")

if __name__ == "__main__":
    main()
