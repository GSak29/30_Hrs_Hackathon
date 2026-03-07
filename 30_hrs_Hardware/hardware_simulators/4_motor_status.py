import firebase_admin
from firebase_admin import credentials, db

# Authentication
cred_path = r"d:\30_hrs_hardwar\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"
if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

def main():
    print("=== 4. Motor Status (Realtime Database) ===")
    try:
        status_input = input("Enter motor status (ON/OFF): ").strip().upper()
        
        if status_input not in ['ON', 'OFF']:
            print("\n[ERROR] Please enter exactly 'ON' or 'OFF'.")
            return
            
        # Write to Realtime Database
        ref = db.reference('liveData/zone1/motor/status')
        ref.set(status_input)
        
        print(f"\n[SUCCESS] Wrote Motor Status -> {status_input}")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
