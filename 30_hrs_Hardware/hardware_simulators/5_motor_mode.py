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
    print("=== 5. Motor Mode (Realtime Database) ===")
    try:
        mode_input = input("Enter motor mode (AUTO/MANUAL): ").strip().upper()
        
        if mode_input == 'AUTO':
            mode_input = 'Auto'
        elif mode_input == 'MANUAL':
            mode_input = 'Manual'
        else:
            print("\n[ERROR] Please enter 'AUTO' or 'MANUAL'.")
            return
            
        # Write to Realtime Database
        ref = db.reference('control/motorMode')
        ref.set(mode_input)
        
        print(f"\n[SUCCESS] Wrote Motor Mode -> {mode_input}")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
