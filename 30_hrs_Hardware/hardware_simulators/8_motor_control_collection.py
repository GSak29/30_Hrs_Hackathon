import firebase_admin
from firebase_admin import credentials, db, firestore
import time

# Authentication
cred_path = r"d:\30_hrs_hardwar\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"
if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

db_fs = firestore.client()

def main():
    print("=== 8. Motor Control Collection ===")
    try:
        status_input = input("Enter motor status details (ON/OFF): ").strip().upper()
        
        if status_input not in ['ON', 'OFF']:
            print("\n[ERROR] Please enter exactly 'ON' or 'OFF'.")
            return
            
        # 1. Update Realtime Database exactly so the Dashboard can read them
        ref = db.reference('liveData/zone1/motor/status')
        ref.set(status_input)
        
        # 2. Store the data in a Firestore collection
        db_fs.collection('motor_status').add({
            'motor_status': status_input,
            'timestamp': int(time.time() * 1000)
        })
        
        print(f"\n[SUCCESS] Wrote Motor Control -> {status_input} (Synced to RTDB & Firestore)")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
