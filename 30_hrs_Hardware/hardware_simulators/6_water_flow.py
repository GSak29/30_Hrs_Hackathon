import firebase_admin
from firebase_admin import credentials, db, firestore
import time
from datetime import datetime

# Authentication
cred_path = r"d:\30_hrs_hardwar\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"
if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

db_fs = firestore.client()

def main():
    print("=== 6. Water Flow & Daily Usage ===")
    try:
        flow_status_input = input("Enter water flow status (Low/Medium/High/Idle): ").strip()
        water_used_input = input("Enter total water flowed today (Liters): ")
        
        flow_status = flow_status_input.capitalize()
        water_used = float(water_used_input)
        
        # 1. Update RTDB
        rtdb_flow_status = db.reference('liveData/zone1/motor/water_flow_status')
        rtdb_daily_used = db.reference('liveData/zone1/motor/dailyWaterUsed')
        
        rtdb_flow_status.set(flow_status)
        rtdb_daily_used.set(water_used)
        
        # 2. Update Firestore
        now = datetime.now()
        today_str = now.strftime('%Y-%m-%d')
        
        doc_ref = db_fs.collection('dailyStats').document(today_str)
        doc_ref.set({
            'water_flowed_today': water_used,
            'totalWaterFlowed': water_used, # UI compatible field
            'date': today_str,
            'timestamp': int(time.time() * 1000)
        }, merge=True)
        
        print(f"\n[SUCCESS] Wrote Water Flow -> Status: {flow_status} | Daily Total: {water_used}L")
    except ValueError:
        print("\n[ERROR] Invalid input. Please enter numeric values where required.")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
